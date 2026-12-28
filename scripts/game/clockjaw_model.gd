extends Node3D
## What Clockjaw looks like and how it moves. 13 m tall. His head is a broken alarm clock whose face splits open into a
## mouth; his neck is a spring; one side of him is rusty machine and the other is roots; there's a pendulum in his chest, a
## shaggy pelt on his shoulders, and rags and ropes from his hips. (All chosen by the designer, 24 December 2026.)
## The Searchlight (searchlight_model.gd) borrows its feet, its joints and its place in the game, and has another body.
## It walks upright, and drops on its hands to crawl (crawl 0..1). Feet and hands are planted on the ground and only
## move by stepping, so every computer works out its own steps (nothing here is sent over the network).
## Set `ground` (x, z -> height) and `keep_off` (a foot -> the same foot, moved off a tree) before the first show().

signal stomp(at: Vector3, heavy: float)
signal stepped(i: int, at: Vector3)          # which foot (0 left, 1 right; 2 and 3 are its hands)

const Kit := preload("res://scripts/game/kit.gd")
const THIGH := 3.35
const SHIN := 3.45
const UPPER := 3.0
const FORE := 3.3
const TORSO := 3.3
const NECK := 1.05

var ground := Callable()
var keep_off := Callable()
var crawl := 0.0
var look := 0.0                    # the Searchlight: which way the lamp points, to one side or the other (the host says)
var dark := false                  # ... and it's been shot out for a while
var head_at := Vector3.ZERO        # the middle of the clock (the sound comes from here)
var _b := {}                       # name -> Node3D
var _feet: Array = []              # leg L, leg R, hand L, hand R: {at, from, to, k, time}
var _phase := 0.0
var _t := 0.0
var _vel := Vector3.ZERO
var _was := Vector3.INF
var _look := 0.0
var _tilt := 0.0
var _open := 0.0                    # his mouth
var _spin := 0.0                    # the clock's hands
var _nod := Vector2.ZERO            # his head bobs about on its spring
var _nod_v := Vector2.ZERO
var _vel_was := Vector3.ZERO
var _drag := Vector3.ZERO           # the rags swing behind him
var _maw_lights: Array = []
var _beam: SpotLight3D
var _glass: MeshInstance3D
var _glass_mat: StandardMaterial3D

static var _meshes := {}


func _init() -> void:
	name = "Clockjaw"
	for i in 4:
		_feet.append({"at": Vector3.INF, "from": Vector3.ZERO, "to": Vector3.ZERO, "k": 1.0, "time": 0.6})


## Built when it goes into the tree.
func _ready() -> void:
	_part("Pelvis", "Pelvis")
	_part("Rags", "Rags")
	_part("Torso", "Torso")
	_part("Neck", "Neck")
	for n: String in ["Thigh", "Shin", "Foot", "Upper", "Fore", "Hand"]:
		_part(n + "L", "Root_" + n)
		_part(n + "R", "Iron_" + n)
	_part("Head", "Head")
	_make_clock()


## The bits of the clock that move, and the pendulum.
func _make_clock() -> void:
	var head: Node3D = _b["Head"]
	for e: Array in [["Jaw", "Jaw", Vector3(0, MID, HINGE)], ["Hour", "Hour", Vector3(0, MID + 0.12, -0.66)], ["Minute", "Minute", Vector3(0, MID + 0.12, -0.72)], ["Hammer", "Hammer", Vector3(0, MID + R - 0.05, -0.02)], ["Key0", "Key", Vector3(-0.55, MID + 0.35, 0.6)], ["Key1", "Key", Vector3(0.55, MID + 0.1, 0.6)]]:
		_part(e[0], e[1], head)
		(_b[e[0]] as Node3D).position = e[2]
	_part("Pendulum", "Pendulum", _b["Torso"])
	(_b["Pendulum"] as Node3D).position = Vector3(0, 2.35, -0.22)
	for i in 2:                                          # a glow deep in his throat, and in his chest
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.24, 0.08) if i == 0 else Color(1.0, 0.55, 0.2)
		l.light_energy = 0.0
		l.omni_range = 3.4 if i == 0 else 2.6
		l.light_volumetric_fog_energy = 4.0
		(head if i == 0 else _b["Torso"] as Node3D).add_child(l)
		l.position = Vector3(0, MID - 0.15, -0.35) if i == 0 else Vector3(0, 1.4, -0.1)
		_maw_lights.append(l)


func _part(n: String, mesh: String, on: Node3D = null) -> void:
	if not _meshes.has(mesh):
		var b := Kit.MM.MB.new()
		b.dirt = 0.0
		call("_mesh_" + mesh.to_lower(), b)
		var m := b.commit(mesh)
		for i in m.get_surface_count():
			m.surface_set_material(i, Kit.creature_material())
		_meshes[mesh] = m
	var mi := MeshInstance3D.new()
	mi.name = n
	mi.mesh = _meshes[mesh]
	mi.top_level = on == null
	mi.extra_cull_margin = 2.0
	(on if on else self as Node3D).add_child(mi)
	_b[n] = mi


# ---------------------------------------------------------------- what he's made of
const RUST := Color(0.34, 0.17, 0.09)
const IRON := Color(0.23, 0.225, 0.22)
const BRASS := Color(0.62, 0.42, 0.14)
const BARK := Color(0.27, 0.185, 0.115)
const FUR := Color(0.034, 0.029, 0.028)
const RAG := Color(0.36, 0.325, 0.27)
const ROPE := Color(0.42, 0.33, 0.2)
const RED := Color(0.5, 0.07, 0.045)


static func _rust(b, c := RUST, rough := 0.72, metal := 0.45) -> void:
	b.raw(c, rough, metal)
	b.col.a = 1.0


static func _iron(b, k := 1.0) -> void:
	b.raw(IRON * k, 0.5, 0.75)


static func _bark(b, k := 1.0) -> void:
	b.raw(BARK * k, 0.95)
	b.col.a = 0.8


## A cog. axis: what it turns round.
static func _gear(b, c: Vector3, axis: Vector3, r: float, thick: float, teeth := 14) -> void:
	axis = axis.normalized()
	b.cyl(c - axis * thick * 0.5, c + axis * thick * 0.5, r * 0.86, 20)
	var bs: Basis = Kit.MM.MB.basis_y(axis)
	for i in teeth:
		var a := TAU * i / teeth
		b.push_at(c + bs * (Vector3(cos(a), 0, sin(a)) * r * 0.92), bs * Basis(Vector3.UP, -a))
		b.box(Vector3.ZERO, Vector3(r * 0.24, thick * 0.92, r * 0.2))
		b.pop()


## A coil spring from a to c.
static func _coil(b, a: Vector3, c: Vector3, r: float, turns: float, wire: float, r2 := -1.0) -> void:
	if r2 < 0.0:
		r2 = r
	var bs: Basis = Kit.MM.MB.basis_y(c - a)
	var n := int(turns * 11.0)
	var last := Vector3.INF
	for i in n + 1:
		var k := i / float(n)
		var t := TAU * turns * k
		var p := a.lerp(c, k) + bs * (Vector3(cos(t), 0, sin(t)) * lerpf(r, r2, k))
		if last != Vector3.INF:
			b.cyl(last, p, wire, 6, false)
		last = p


## A rope or a cable that hangs in a curve through these points.
static func _line(b, pts: Array, r: float, r2 := -1.0) -> void:
	for i in pts.size() - 1:
		var k := i / float(maxi(1, pts.size() - 1))
		var e := (i + 1) / float(maxi(1, pts.size() - 1))
		b.cyl(pts[i], pts[i + 1], lerpf(r, r2 if r2 >= 0.0 else r, k), 6, false, lerpf(r, r2 if r2 >= 0.0 else r, e))


## Long hair on a lump: c its middle, s its size, n hairs, l their length.
static func _shag(b, c: Vector3, s: Vector3, n: int, sd: int, l: float, thick := 0.07) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = sd
	for i in n:
		var d := Vector3(r.randfn(), r.randfn() * 0.8 + 0.1, r.randfn()).normalized()
		var p := c + d * s
		b.raw(FUR * r.randf_range(0.6, 1.9), 0.97)
		var hang := (d * Vector3(0.75, 0.15, 0.75) + Vector3(r.randf_range(-0.16, 0.16), -1.0, r.randf_range(-0.16, 0.16))).normalized()
		var m := p + hang * l * 0.5 * r.randf_range(0.7, 1.2)
		b.cyl(p, m, thick, 4, false, thick * 0.72)
		b.cyl(m, m + (hang + Vector3(0, -0.7, 0)).normalized() * l * 0.6 * r.randf_range(0.6, 1.3), thick * 0.72, 4, false, 0.004)


## A torn strip of cloth hanging from p, w wide, l long. out: which way it faces.
static func _rag(b, p: Vector3, out: Vector3, w: float, l: float, sd: int) -> void:
	out = (out * Vector3(1, 0, 1)).normalized()
	var x := out.cross(Vector3.UP).normalized()
	b.raw(RAG * (0.55 + 0.5 * absf(sin(sd * 1.7))), 1.0)
	var last_a := p - x * w * 0.5
	var last_c := p + x * w * 0.5
	for i in 6:
		var k := (i + 1) / 6.0
		var mid := p + Vector3(0, -l * k, 0) + out * (0.12 * sin(k * 5.0 + sd) + 0.05 * k) + x * 0.1 * sin(k * 3.0 + sd * 2.0)
		var half := w * 0.5 * (1.0 - 0.25 * k + 0.12 * sin(i * 2.3 + sd)) * (1.0 if i < 5 else 0.12)
		var a := mid - x * half
		var c := mid + x * half * (0.8 if i % 2 == 0 else 1.0)
		b.quad(last_a, last_c, c, a, out)
		last_a = a
		last_c = c


## A limb of machinery hanging down from its joint: a cog at the joint, a pipe, two rams, a spring and loose cables.
static func _iron_limb(b, l: float, r: float) -> void:
	_rust(b, BRASS * 0.7, 0.55, 0.7)
	_gear(b, Vector3.ZERO, Vector3.RIGHT, r * 1.75, r * 0.7, 16)
	_iron(b, 0.7)
	b.cyl(Vector3(-r * 0.85, 0, 0), Vector3(r * 0.85, 0, 0), r * 0.62, 14)
	var n := 6
	for i in n:                                          # the pipe, in plates that don't quite fit
		var y0 := l * (0.08 + 0.9 * i / n)
		var y1 := l * (0.08 + 0.9 * (i + 1) / n)
		var w := r * lerpf(1.0, 0.66, i / float(n)) * (1.0 + 0.09 * sin(i * 2.7))
		_rust(b, RUST * (0.75 + 0.5 * absf(sin(i * 1.9))))
		b.cyl(Vector3(0, -y0, 0), Vector3(0, -y1, 0), w, 14, true, w * 0.93)
		_iron(b, 0.55)
		b.cyl(Vector3(0, -y0 + 0.03, 0), Vector3(0, -y0 - 0.05, 0), w * 1.13, 14)
		for j in 5:
			var a := TAU * j / 5.0 + i
			b.sphere(Vector3(cos(a) * w * 1.13, -y0 - 0.01, sin(a) * w * 1.13), 0.028, 6, 4)
	for s: float in [-1.0, 1.0]:                         # rams at the sides: oily steel in a dark sleeve
		_iron(b, 0.5)
		b.cyl(Vector3(s * r * 1.25, -l * 0.1, r * 0.35), Vector3(s * r * 1.1, -l * 0.52, r * 0.3), r * 0.3, 10)
		b.raw(Color(0.55, 0.55, 0.54), 0.22, 0.95)
		b.cyl(Vector3(s * r * 1.1, -l * 0.5, r * 0.3), Vector3(s * r * 0.85, -l * 0.9, r * 0.2), r * 0.16, 8)
	_iron(b, 0.9)
	_coil(b, Vector3(0, -l * 0.56, 0), Vector3(0, -l * 0.84, 0), r * 1.12, 5.0, 0.03)
	b.raw(Color(0.03, 0.028, 0.028), 0.65)
	for i in 3:
		var a := i * 2.1 + 0.8
		var o := Vector3(cos(a), 0, sin(a)) * r
		_line(b, [o * 1.2 + Vector3(0, -l * 0.04, 0), o * 1.9 + Vector3(0, -l * 0.3, 0), o * 1.65 + Vector3(0, -l * 0.62, 0), o * 0.9 + Vector3(0, -l * 0.86, 0)], 0.034)


## A limb of roots, twisted round each other, with twigs, thorns and moss.
static func _root_limb(b, l: float, r: float, sd: int) -> void:
	var rnd := RandomNumberGenerator.new()
	rnd.seed = sd
	_bark(b, 0.8)
	b.sphere(Vector3.ZERO, r * 1.35, 11, 7)
	b.cyl(Vector3.ZERO, Vector3(0, -l, 0), r * 0.75, 9, false, r * 0.42)
	for k in 6:
		_bark(b, rnd.randf_range(0.6, 1.25))
		var a0 := TAU * k / 6.0
		var pts: Array = []
		for i in 9:
			var t := i / 8.0
			var a := a0 + t * 3.4 + 0.25 * sin(i * 1.7 + k)
			var w := r * lerpf(1.0, 0.55, t) * (1.0 + 0.16 * sin(i * 2.1 + k * 1.3))
			pts.append(Vector3(cos(a) * w, -l * t, sin(a) * w))
		_line(b, pts, r * 0.36, r * 0.22)
		for i: int in [2, 4, 6]:                         # twigs
			if rnd.randf() < 0.6:
				var p: Vector3 = pts[i]
				var d := (p * Vector3(1, 0, 1)).normalized()
				var q := p + (d + Vector3(0, rnd.randf_range(-0.6, 0.5), 0)).normalized() * rnd.randf_range(0.3, 0.65)
				b.cyl(p, q, 0.05, 5, false, 0.026)
				b.cyl(q, q + (d + Vector3(rnd.randf_range(-0.7, 0.7), rnd.randf_range(-0.8, 0.3), rnd.randf_range(-0.7, 0.7))).normalized() * 0.34, 0.026, 4, false, 0.004)
	b.raw(Color(0.1, 0.17, 0.045), 1.0)
	for i in 7:
		var a := rnd.randf() * TAU
		var t := rnd.randf_range(0.05, 0.9)
		b.sphere(Vector3(cos(a) * r * 0.95, -l * t, sin(a) * r * 0.95), 0.13, 7, 4, Vector3(1.3, 0.8, 1.3))


# ---------------------------------------------------------------- the parts (left: roots; right: machine)
static func _mesh_pelvis(b) -> void:
	_rust(b)
	b.bbox(Vector3(0, 0.02, 0), Vector3(1.25, 0.6, 0.85), 0.12)
	_iron(b, 0.7)
	b.cyl(Vector3(-0.8, -0.05, 0), Vector3(0.8, -0.05, 0), 0.26, 14)
	_rust(b, BRASS * 0.8, 0.5, 0.75)
	_gear(b, Vector3(0.1, 0.05, -0.46), Vector3.BACK, 0.34, 0.12, 13)
	b.raw(ROPE, 1.0)                                     # rope wound round and round his middle
	for i in 5:
		var pts: Array = []
		for j in 19:
			var a := TAU * j / 18.0
			pts.append(Vector3(cos(a) * (0.86 + 0.03 * sin(i * 2.0)), 0.3 - i * 0.115 + 0.05 * sin(a * 2.0 + i), sin(a) * (0.62 + 0.02 * i)))
		_line(b, pts, 0.055)


## Torn cloth and ropes, hanging from his hips and dragging along behind (they swing by themselves).
static func _mesh_rags(b) -> void:
	for i in 17:
		var a := TAU * i / 17.0
		var o := Vector3(cos(a), 0, sin(a))
		_rag(b, Vector3(o.x * 0.84, 0.12 - 0.1 * (i % 3), o.z * 0.6), o, 0.42 + 0.14 * sin(i * 1.3), 1.5 + 1.1 * absf(sin(i * 2.7)) + (0.9 if o.z > 0.3 else 0.0), i)
	b.raw(ROPE * 0.85, 1.0)
	for i in 6:
		var a := 0.5 + i * 0.95
		var o := Vector3(cos(a) * 0.8, 0.0, sin(a) * 0.58)
		var pts: Array = [o]
		for j in 9:
			pts.append(o + Vector3(cos(a) * 0.07 * j + 0.09 * sin(j * 1.4 + i), -0.56 * (j + 1), sin(a) * 0.05 * j + 0.12 * j * 0.4))
		_line(b, pts, 0.05, 0.04)
		b.sphere(pts[-1], 0.1, 7, 5)                     # a knot, with frayed ends
		for j in 4:
			b.cyl(pts[-1], (pts[-1] as Vector3) + Vector3(0.12 * cos(j * 1.6), -0.3, 0.12 * sin(j * 1.6)), 0.022, 4, false, 0.004)


## A cage of rusty ribs with clockwork in it, and a great shaggy pelt over the shoulders. From the hips up (+Y); front -Z.
static func _mesh_torso(b) -> void:
	_iron(b, 0.6)
	b.bbox(Vector3(0, 1.5, 0.52), Vector3(0.34, 3.1, 0.2), 0.05)          # a girder for a spine
	for i in 8:
		b.cyl(Vector3(-0.23, 0.25 + i * 0.38, 0.55), Vector3(0.23, 0.25 + i * 0.38, 0.55), 0.045, 7)
	for i in 8:                                          # the ribs: hoops of bent iron, not one of them straight
		var y := 0.28 + i * 0.32
		var w := 0.74 + 0.42 * sin(PI * clampf((y + 0.2) / 3.4, 0.0, 1.0))
		var gap := 0.34 if i in [2, 3, 4] else 0.0          # some are broken open at the front
		_rust(b, RUST * (0.7 + 0.5 * absf(sin(i * 2.3))))
		var pts: Array = []
		for j in 25:
			var a := -PI * 0.5 + gap + (TAU - gap * 2.0) * j / 24.0
			pts.append(Vector3(cos(a) * w, y + 0.05 * sin(a * 3.0 + i), sin(a) * w * 0.7))
		_line(b, pts, 0.07)
	_iron(b, 0.8)
	for i in 9:                                          # bars up and down
		var a := PI * (0.08 + 0.84 * i / 8.0)
		_line(b, [Vector3(cos(a) * 0.72, 0.1, sin(a) * 0.5), Vector3(cos(a) * 1.1, 1.4, sin(a) * 0.77), Vector3(cos(a) * 0.95, 2.6, sin(a) * 0.66)], 0.035)
	_rust(b, BRASS * 0.75, 0.45, 0.8)                    # the works
	_gear(b, Vector3(0.32, 1.95, 0.14), Vector3.BACK, 0.46, 0.12, 18)
	_gear(b, Vector3(-0.36, 1.72, 0.2), Vector3.BACK, 0.34, 0.1, 14)
	_gear(b, Vector3(-0.12, 2.32, 0.1), Vector3.BACK, 0.3, 0.12, 12)
	_gear(b, Vector3(0.42, 1.22, 0.22), Vector3.BACK, 0.26, 0.1, 11)
	_iron(b, 1.1)
	_coil(b, Vector3(-0.42, 0.35, 0.1), Vector3(-0.36, 1.35, 0.12), 0.15, 9.0, 0.028)
	b.raw(Color(0.03, 0.028, 0.028), 0.6)
	for i in 5:
		var s := -1.0 if i % 2 == 0 else 1.0
		_line(b, [Vector3(s * 0.2, 0.05, 0.2), Vector3(s * (0.6 + 0.05 * i), 0.7, -0.1 * i + 0.2), Vector3(s * 0.45, 1.5, 0.3), Vector3(s * 0.7, 2.5, 0.1)], 0.04)
	_bark(b, 0.9)                                        # roots have got in from the left
	for i in 5:
		_line(b, [Vector3(-1.3, 2.7 - i * 0.12, 0.1), Vector3(-1.05, 2.0 - i * 0.25, -0.25 + 0.14 * i), Vector3(-0.85, 1.2 - i * 0.12, -0.4 + 0.2 * i), Vector3(-0.35 - 0.08 * i, 0.5, -0.42 + 0.12 * i)], 0.1, 0.035)
	_rust(b, RUST * 0.8)                                 # the shoulders
	b.cyl(Vector3(-1.25, 2.95, 0.02), Vector3(1.25, 2.95, 0.02), 0.36, 14)
	_iron(b, 0.6)
	b.cyl(Vector3(0, 2.8, 0.0), Vector3(0, 3.42, -0.06), 0.42, 16, true, 0.34)
	b.raw(FUR, 0.98)
	b.sphere(Vector3(-0.95, 3.02, 0.12), 0.68, 13, 8, Vector3(1.15, 0.72, 0.95))
	b.sphere(Vector3(0.95, 3.02, 0.12), 0.68, 13, 8, Vector3(1.15, 0.72, 0.95))
	b.sphere(Vector3(0, 2.86, 0.36), 0.8, 13, 8, Vector3(1.2, 0.8, 0.62))
	_shag(b, Vector3(-1.0, 2.98, 0.1), Vector3(0.74, 0.46, 0.62), 330, 3, 1.35, 0.085)
	_shag(b, Vector3(1.0, 2.98, 0.1), Vector3(0.74, 0.46, 0.62), 330, 5, 1.35, 0.085)
	_shag(b, Vector3(0, 2.75, 0.42), Vector3(1.05, 0.62, 0.42), 420, 7, 1.7, 0.09)


## The pendulum, swinging in his chest: its pivot at the top.
static func _mesh_pendulum(b) -> void:
	_rust(b, BRASS * 0.8, 0.35, 0.85)
	b.cyl(Vector3(0, 0, 0), Vector3(0, -1.35, 0), 0.035, 7)
	b.lathe_on(Vector3(0, -1.5, 0.06), Vector3.FORWARD, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.3, 0.0), Vector2(0.36, 0.04), Vector2(0.36, 0.08), Vector2(0.28, 0.13), Vector2(0.0, 0.16)]), 24)


## A spring for a neck, with cables through it.
static func _mesh_neck(b) -> void:
	_iron(b, 0.9)
	_coil(b, Vector3(0, -0.12, 0), Vector3(0, NECK + 0.1, 0), 0.4, 5.5, 0.075, 0.34)
	b.raw(Color(0.03, 0.028, 0.028), 0.65)
	for i in 4:
		var a := i * 1.6
		_line(b, [Vector3(cos(a) * 0.2, -0.2, sin(a) * 0.2), Vector3(cos(a + 0.7) * 0.24, NECK * 0.5, sin(a + 0.7) * 0.24), Vector3(cos(a + 1.3) * 0.16, NECK + 0.2, sin(a + 1.3) * 0.16)], 0.05)
	b.raw(RED * 0.8, 0.5)
	_line(b, [Vector3(0.1, -0.2, -0.1), Vector3(-0.12, NECK * 0.5, -0.16), Vector3(0.05, NECK + 0.2, 0)], 0.045)


const R := 1.5                      # the clock
const MID := 1.62                   # how high its middle is over the neck

## A patch with smooth corners: normals (in any order of turning) and, if you like, a colour for each corner.
static func _soft(b, p: Array, n: Array, c: Array = []) -> void:
	for t: Array in [[0, 1, 2], [0, 2, 3]]:
		var v: Array = [p[t[0]], p[t[1]], p[t[2]]]
		var turn: Vector3 = ((v[1] as Vector3) - (v[0] as Vector3)).cross((v[2] as Vector3) - (v[0] as Vector3))
		if turn.length_squared() < 1e-12:
			continue
		var o: Array = t if turn.dot(n[t[0]] + n[t[1]] + n[t[2]]) < 0.0 else [t[0], t[2], t[1]]
		for i: int in o:
			if not c.is_empty():
				b.col = c[i]
			b._vert(b.xf * (p[i] as Vector3), (b._nb * (n[i] as Vector3)).normalized(), p[i])
		b.tris += 1


## Half of the clock's face, cut off along a crooked line: up = 1 the top, -1 the bottom.
static func _half_face(b, up: float) -> void:
	b.raw(Color.WHITE, 0.42, 0.0, 0.014)                  # (it glows a little: at night it's all you see of him)
	const ACROSS := 48
	const DOWN := 10
	var at := func(i: int, j: int) -> Vector3:            # i along the crooked split (like broken china), j from there to the rim
		var x := lerpf(-1.0, 1.0, i / float(ACROSS)) * R * 0.88
		var jag := 0.1 * (absf(fmod(i, 8.0) - 4.0) / 2.0 - 1.0) * (1.0 - absf(x) * 0.25)
		var a := PI - PI * i / float(ACROSS)
		var o := Vector3(x, jag, 0).lerp(Vector3(cos(a), up * sin(a), 0) * R * 0.88, j / float(DOWN))
		return Vector3(o.x, o.y, -0.5 - 0.09 * (1.0 - pow(Vector2(o.x, o.y).length() / R, 2.0)))
	var stain := func(p: Vector3) -> Color:               # yellowed; dirty and burnt towards the edge and along the split
		var e := smoothstep(0.45, 0.9, Vector2(p.x, p.y).length() / R)
		var m := smoothstep(0.4, 0.0, absf(p.y))
		var spot := 0.5 + 0.5 * sin(p.x * 3.1 + 1.7 * sin(p.y * 2.3 + up)) * sin(p.y * 3.7 + 1.3 * sin(p.x * 2.9))
		var c := Color(0.84, 0.77, 0.56).lerp(Color(0.44, 0.29, 0.15), clampf(e * 0.55 + m * 0.5 + spot * 0.22 - 0.06, 0.0, 0.85))
		return Color(c.r, c.g, c.b, 0.0)
	for i in ACROSS:
		for j in DOWN:
			var p := [at.call(i, j), at.call(i + 1, j), at.call(i + 1, j + 1), at.call(i, j + 1)]
			var n: Array = []
			var c: Array = []
			for v: Vector3 in p:
				n.append(Vector3(v.x * 0.12, v.y * 0.12, -1.0).normalized())
				c.append(stain.call(v))
			_soft(b, p, n, c)
	b.raw(Color(0.045, 0.035, 0.03), 0.6)                  # numbers, and a mark for each minute
	var roman := ["XII", "I", "II", "III", "IIII", "V", "VI", "VII", "VIII", "IX", "X", "XI"]
	for i in 12:
		var a := TAU * i / 12.0
		var o := Vector3(-sin(a), cos(a), 0)               # (seen from the front, -Z)
		if o.y * up < -0.02 or (absf(o.y) < 0.02 and up < 0.0):
			continue
		var c := o * R * 0.68 + Vector3(0, 0.0 if absf(o.y) > 0.05 else 0.16, -0.565)
		_numeral(b, roman[i], c, 0.27)
	for i in 60:
		var a := TAU * i / 60.0
		var o := Vector3(-sin(a), cos(a), 0)
		if o.y * up < 0.06:
			continue
		var l := 0.1 if i % 5 == 0 else 0.05
		b.cyl(o * (R * 0.85 - l) + Vector3(0, 0, -0.535), o * R * 0.85 + Vector3(0, 0, -0.528), 0.017 if i % 5 == 0 else 0.009, 4, false)
	for i in 5:                                          # cracks running up from the split
		var x := -0.9 + i * 0.44
		var p := Vector3(x, up * 0.08, -0.578)
		for j in 4:
			var e := p + Vector3(0.09 * sin(i * 3.1 + j * 2.0), up * 0.15, 0.004)
			b.cyl(p, e, 0.011, 4, false, 0.006)
			p = e


## I, V and X out of strokes, seen from the front.
static func _numeral(b, s: String, c: Vector3, h: float) -> void:
	var w := 0.0
	var wide := {"I": 0.075, "V": 0.16, "X": 0.16}
	for ch in s:
		w += wide[ch]
	var x := c.x + w * 0.5                                 # (left to right for somebody looking at him: +X to -X)
	for ch in s:
		x -= wide[ch] * 0.5
		match ch:
			"I": b.cyl(Vector3(x, c.y - h * 0.5, c.z), Vector3(x, c.y + h * 0.5, c.z), 0.021, 4)
			"V":
				b.cyl(Vector3(x + 0.055, c.y + h * 0.5, c.z), Vector3(x, c.y - h * 0.5, c.z), 0.023, 4)
				b.cyl(Vector3(x - 0.055, c.y + h * 0.5, c.z), Vector3(x, c.y - h * 0.5, c.z), 0.014, 4)
			"X":
				b.cyl(Vector3(x + 0.06, c.y + h * 0.5, c.z), Vector3(x - 0.06, c.y - h * 0.5, c.z), 0.023, 4)
				b.cyl(Vector3(x - 0.06, c.y + h * 0.5, c.z), Vector3(x + 0.06, c.y - h * 0.5, c.z), 0.014, 4)
		x -= wide[ch] * 0.5


## Half of the clock's case: a red tin drum, chipped and rusty.
static func _half_case(b, up: float) -> void:
	var prof: Array = [[R * 0.9, -0.62], [R * 1.02, -0.6], [R * 1.04, -0.5], [R, -0.42], [R, 0.42], [R * 0.93, 0.56], [R * 0.6, 0.66], [0.0, 0.68]]
	for i in 16:
		var a0 := PI * i / 16.0
		var a1 := PI * (i + 1) / 16.0
		for j in prof.size() - 1:
			if j < 3:
				_rust(b, BRASS * 0.85, 0.4, 0.8)
			else:
				b.raw(RED * 1.1, 0.4, 0.3)
				b.col.a = 1.0
			var p := func(a: float, e: Array) -> Vector3: return Vector3(cos(a) * float(e[0]), up * (sin(a) * float(e[0]) + 0.03), e[1])
			var lean := Vector2(float(prof[j + 1][1]) - float(prof[j][1]), float(prof[j][0]) - float(prof[j + 1][0])).normalized()          # (out, back)
			var n0 := Vector3(cos(a0) * lean.x, up * sin(a0) * lean.x, lean.y)
			var n1 := Vector3(cos(a1) * lean.x, up * sin(a1) * lean.x, lean.y)
			_soft(b, [p.call(a0, prof[j]), p.call(a1, prof[j]), p.call(a1, prof[j + 1]), p.call(a0, prof[j + 1])], [n0, n1, n1, n0])


## Teeth along the split: up = 1 the top row, hanging down.
static func _teeth(b, up: float) -> void:
	b.raw(Color(0.33, 0.045, 0.04), 0.25)                  # gums
	for i in 15:
		var x := lerpf(-1.0, 1.0, i / 14.0) * R * 0.84
		b.sphere(Vector3(x, up * 0.13, -0.42 + 0.1 * absf(x) / R), 0.12, 8, 5, Vector3(1.0, 0.75, 1.0))
	for row in 2:
		for i in 14 - row * 2:
			var n := 13.0 - row * 2.0
			var x := lerpf(-1.0, 1.0, i / n) * R * (0.82 - row * 0.12)
			var l := (0.38 + 0.17 * absf(sin(i * 2.3 + row + up))) * (1.0 - 0.35 * pow(absf(x) / R, 2.0))
			b.raw(Color(0.74, 0.65, 0.42) * (0.8 + 0.25 * absf(sin(i * 1.3))), 0.35)
			var o := Vector3(x, up * 0.12, -0.46 + row * 0.26 + 0.1 * absf(x) / R)
			b.cyl(o, o + Vector3(0.03 * sin(i * 3.0), -up * l, 0.03), 0.078, 7, false, 0.006)


## The top half: case, face, teeth, the two bells, a handle, and the dark behind.
static func _mesh_head(b) -> void:
	b.push_at(Vector3(0, MID, 0), Basis.IDENTITY)
	_half_case(b, 1.0)
	_half_face(b, 1.0)
	_teeth(b, 1.0)
	b.raw(Color(0.1, 0.012, 0.01), 0.35)                   # the roof of his mouth
	b.sphere(Vector3(0, 0.22, 0.05), 1.0, 16, 8, Vector3(1.3, 0.7, 0.55))
	for s: float in [-1.0, 1.0]:                         # bells, dented, with a bolt on top
		var d := Vector3(s * 0.6, 1.0, 0.0).normalized()
		_iron(b, 0.7)
		b.cyl(d * R * 0.96, d * (R + 0.42), 0.09, 9)
		_rust(b, BRASS * (1.15 if s > 0.0 else 0.95), 0.3, 0.9)
		b.lathe_on(d * (R + 0.3), d, PackedVector2Array([Vector2(0.66, 0.0), Vector2(0.72, 0.03), Vector2(0.7, 0.13), Vector2(0.56, 0.36), Vector2(0.32, 0.5), Vector2(0.0, 0.55)]), 24)
		b.raw(Color(0.05, 0.035, 0.02), 0.8)
		b.cyl(d * (R + 0.31), d * (R + 0.33), 0.64, 24)
		_iron(b, 0.8)
		b.sphere(d * (R + 0.87), 0.1, 9, 6)
	_iron(b, 0.75)                                       # the handle he'd be carried by
	var arc: Array = []
	for i in 13:
		var a := PI * i / 12.0
		arc.append(Vector3(cos(a) * 1.22 + 0.05 * sin(i * 1.9), 2.0 + sin(a) * 0.75 - 0.1 * sin(a * 2.0), 0.0))
	_line(b, arc, 0.075)
	b.raw(Color(0.03, 0.028, 0.028), 0.6)                  # springs and wires hanging out at the back
	for i in 6:
		var x := -0.8 + i * 0.32
		_line(b, [Vector3(x, 0.3, 0.62), Vector3(x * 1.2, -0.3, 1.0), Vector3(x, -0.95 - 0.2 * (i % 2), 0.95), Vector3(x * 0.7, -1.5 - 0.3 * (i % 3), 0.5)], 0.032)
	_iron(b, 1.1)
	_coil(b, Vector3(0.95, 0.4, 0.5), Vector3(1.55, -0.55, 0.62), 0.13, 8.0, 0.022)
	b.pop()


## The bottom half: his jaw. Its hinge is at the back of the clock, in the middle.
static func _mesh_jaw(b) -> void:
	b.push_at(Vector3(0, 0, -HINGE), Basis.IDENTITY)
	_half_case(b, -1.0)
	_half_face(b, -1.0)
	_teeth(b, -1.0)
	b.raw(Color(0.12, 0.014, 0.012), 0.3)
	b.sphere(Vector3(0, -0.3, 0.02), 0.95, 16, 8, Vector3(1.32, 0.6, 0.55))
	b.raw(Color(0.42, 0.075, 0.07), 0.25)                  # a tongue
	for i in 5:
		b.sphere(Vector3(0.05 * sin(i * 1.2), 0.1 - 0.01 * i * i, 0.25 - i * 0.17), 0.3 - 0.028 * i, 11, 6, Vector3(1.0, 0.42, 1.0))
	_iron(b, 0.7)
	for s: float in [-1.0, 1.0]:                         # little feet, as if he'd stood on a bedside table
		b.cyl(Vector3(s * 0.85, -R * 0.8, -0.1), Vector3(s * 1.08, -R - 0.32, -0.12), 0.1, 9, true, 0.07)
		b.sphere(Vector3(s * 1.08, -R - 0.33, -0.12), 0.13, 9, 6)
	b.raw(Color(0.02, 0.016, 0.014), 0.25)                 # oil, running down
	for e: Array in [[-0.98, 0.45, 0.035], [-0.9, 0.2, 0.025], [0.35, 0.3, 0.03], [1.2, 0.42, 0.04], [1.13, 0.2, 0.025]]:
		b.cyl(Vector3(e[0], -0.02, -0.6), Vector3(float(e[0]) * 0.97, -0.05 - float(e[1]), -0.585), e[2], 6, false, float(e[2]) * 0.4)
	b.pop()


const HINGE := 0.45

static func _mesh_hour(b) -> void:
	b.raw(Color(0.03, 0.025, 0.025), 0.4, 0.6)
	b.cyl(Vector3(0, -0.18, 0), Vector3(0, 0.55, 0), 0.05, 6)
	b.cyl(Vector3(0, 0.5, 0), Vector3(0, 0.82, 0), 0.15, 4, true, 0.004)
	b.cyl(Vector3(0, 0, 0.05), Vector3(0, 0, -0.06), 0.13, 14)


static func _mesh_minute(b) -> void:
	b.raw(Color(0.03, 0.025, 0.025), 0.4, 0.6)
	b.cyl(Vector3(0, -0.28, 0), Vector3(0, 0.85, 0), 0.036, 6)
	b.cyl(Vector3(0, 0.8, 0), Vector3(0, 1.16, 0), 0.1, 4, true, 0.004)
	b.raw(RED, 0.4)
	b.cyl(Vector3(0, 0, 0.02), Vector3(0, 0, -0.07), 0.075, 12)


## The hammer between the bells.
static func _mesh_hammer(b) -> void:
	_iron(b, 0.9)
	b.cyl(Vector3(0, 0, 0), Vector3(0, 0.72, 0), 0.05, 8)
	b.bbox(Vector3(0, 0.76, 0), Vector3(0.42, 0.24, 0.24), 0.05)


## A key to wind him up, in his back.
static func _mesh_key(b) -> void:
	_rust(b, BRASS, 0.4, 0.85)
	b.cyl(Vector3(0, 0, 0), Vector3(0, 0, 0.4), 0.075, 10)
	for s: float in [-1.0, 1.0]:
		b.lathe_on(Vector3(s * 0.27, 0, 0.36), Vector3.BACK, PackedVector2Array([Vector2(0.12, 0.0), Vector2(0.25, 0.0), Vector2(0.25, 0.09), Vector2(0.12, 0.09), Vector2(0.12, 0.0)]), 16)


static func _mesh_iron_thigh(b) -> void:
	_iron_limb(b, THIGH, 0.34)


static func _mesh_iron_shin(b) -> void:
	_iron_limb(b, SHIN, 0.29)
	for i in 5:                                          # rags tied round it
		_rag(b, Vector3(cos(i * 1.3) * 0.34, -0.5 - 0.1 * i, sin(i * 1.3) * 0.34), Vector3(cos(i * 1.3), 0, sin(i * 1.3)), 0.34, 0.9, i + 20)


## A press for a foot: a great iron plate with claws, the sole at y = -0.32.
static func _mesh_iron_foot(b) -> void:
	_rust(b, BRASS * 0.7, 0.5, 0.75)
	_gear(b, Vector3(0, 0, 0), Vector3.RIGHT, 0.4, 0.34, 13)
	_rust(b)
	b.bbox(Vector3(0, -0.2, -0.35), Vector3(0.95, 0.24, 1.7), 0.07)
	_iron(b, 0.8)
	for i in 6:
		b.sphere(Vector3(-0.36 if i % 2 == 0 else 0.36, -0.07, 0.25 - 0.55 * (i / 2)), 0.06, 7, 4)
	for i in 3:
		var x := (i - 1) * 0.33
		b.cyl(Vector3(x, -0.18, -1.15), Vector3(x * 1.15, -0.12, -1.42), 0.13, 8)
		b.cyl(Vector3(x * 1.15, -0.12, -1.42), Vector3(x * 1.25, -0.33, -1.78), 0.11, 7, false, 0.01)


static func _mesh_iron_upper(b) -> void:
	_iron_limb(b, UPPER, 0.28)


static func _mesh_iron_fore(b) -> void:
	_iron_limb(b, FORE, 0.25)
	b.raw(ROPE, 1.0)
	for i in 6:
		var pts: Array = []
		for j in 13:
			var a := TAU * j / 12.0
			pts.append(Vector3(cos(a) * 0.27, -1.0 - i * 0.09 + 0.03 * sin(a + i), sin(a) * 0.27))
		_line(b, pts, 0.045)


## A grabber: three jointed iron fingers and a thumb, down its -Y, palm to -Z.
static func _mesh_iron_hand(b) -> void:
	_rust(b, BRASS * 0.7, 0.5, 0.75)
	_gear(b, Vector3(0, -0.06, 0), Vector3.UP, 0.4, 0.16, 14)
	_rust(b)
	b.bbox(Vector3(0, -0.34, 0), Vector3(0.72, 0.46, 0.36), 0.07)
	for i in 4:
		var th := i == 3
		var a := Vector3((i - 1) * 0.27 if not th else 0.44, -0.56 if not th else -0.3, 0)
		var d := Vector3((i - 1) * 0.2 if not th else 0.85, -1.0, -0.05).normalized()
		var l := 0.62 if not th else 0.42
		var c := a + d * l
		var e := c + (d + Vector3(0, 0, -0.55)).normalized() * l
		_iron(b, 0.75)
		b.cyl(a, c, 0.105, 8)
		_rust(b, BRASS * 0.75, 0.45, 0.8)
		b.cyl(c - Vector3(0.1, 0, 0), c + Vector3(0.1, 0, 0), 0.13, 12)
		_iron(b, 0.9)
		b.cyl(c, e, 0.09, 8)
		b.raw(Color(0.5, 0.49, 0.47), 0.3, 0.9)
		b.cyl(e, e + (d + Vector3(0, 0, -1.1)).normalized() * 0.5, 0.085, 7, false, 0.006)


static func _mesh_root_thigh(b) -> void:
	_root_limb(b, THIGH, 0.38, 11)
	for i in 6:
		_rag(b, Vector3(cos(i * 1.1) * 0.42, -0.2 - 0.12 * i, sin(i * 1.1) * 0.42), Vector3(cos(i * 1.1), 0, sin(i * 1.1)), 0.4, 1.1, i + 40)


static func _mesh_root_shin(b) -> void:
	_root_limb(b, SHIN, 0.32, 23)


## A foot like the bottom of a tree: roots going out every way, the sole at y = -0.32.
static func _mesh_root_foot(b) -> void:
	_bark(b)
	b.sphere(Vector3(0, -0.02, 0), 0.36, 11, 7, Vector3(1.0, 0.9, 1.0))
	for i in 8:
		var a := TAU * i / 8.0 - PI * 0.5
		var l := 1.5 if absf(wrapf(a + PI * 0.5, -PI, PI)) < 0.9 else 0.85
		var o := Vector3(cos(a), 0, sin(a))
		_bark(b, 0.7 + 0.4 * absf(sin(i * 2.1)))
		_line(b, [o * 0.15 + Vector3(0, 0.05, 0), o * l * 0.45 + Vector3(0, -0.06, 0), o * l * 0.8 + Vector3(0.08 * sin(i * 3.0), -0.22, 0.08 * cos(i * 3.0)), o * l + Vector3(0.15 * sin(i * 2.0), -0.36, 0.15 * cos(i * 2.0))], 0.19, 0.03)


static func _mesh_root_upper(b) -> void:
	_root_limb(b, UPPER, 0.31, 37)


static func _mesh_root_fore(b) -> void:
	_root_limb(b, FORE, 0.26, 53)


## A hand of branches: five long crooked fingers with thorns.
static func _mesh_root_hand(b) -> void:
	_bark(b)
	b.sphere(Vector3(0, -0.22, 0), 0.31, 10, 7, Vector3(1.05, 1.2, 0.6))
	for i in 5:
		var th := i == 4
		var a := Vector3((i - 1.5) * 0.16 if not th else -0.3, -0.42 if not th else -0.15, 0)
		var d := Vector3((i - 1.5) * 0.24 if not th else -0.8, -1.0, -0.08).normalized()
		var l := [0.7, 0.86, 0.8, 0.64, 0.5][i] as float
		_bark(b, 0.75 + 0.35 * absf(sin(i * 1.9)))
		var c := a + d * l + Vector3(0.06 * sin(i * 2.0), 0, 0.04)
		var e := c + (d + Vector3(0.12 * sin(i * 3.0), 0, -0.5)).normalized() * l * 0.9
		_line(b, [a, c, e, e + (d + Vector3(0, 0, -1.0)).normalized() * 0.42], 0.085, 0.012)
		for j in 3:
			var p := a.lerp(c, 0.35 + 0.3 * j) if j < 2 else c.lerp(e, 0.5)
			b.cyl(p, p + Vector3(0.1 * (1.0 if j % 2 == 0 else -1.0), -0.05, 0.09), 0.026, 4, false, 0.003)
	b.raw(Color(0.1, 0.17, 0.045), 1.0)
	b.sphere(Vector3(0.05, -0.12, 0.17), 0.18, 8, 5, Vector3(1.3, 0.9, 0.5))


# ---------------------------------------------------------------- moving
## Where the middle joint goes: from a to t with two bones, bending towards pole. Returns [joint, end].
static func ik(a: Vector3, t: Vector3, l1: float, l2: float, pole: Vector3) -> Array:
	var d := t - a
	var r := clampf(d.length(), absf(l1 - l2) + 0.05, l1 + l2 - 0.02)
	var u := d.normalized() if d.length() > 0.001 else Vector3.DOWN
	var x := (l1 * l1 - l2 * l2 + r * r) / (2.0 * r)
	var h := sqrt(maxf(0.0, l1 * l1 - x * x))
	var p := pole - u * pole.dot(u)
	p = p.normalized() if p.length() > 0.001 else u.cross(Vector3.RIGHT).normalized()
	return [a + u * x + p * h, a + u * r]


## Point a part's -Y from a to c, its front (-Z) towards `front`.
static func _aim(n: Node3D, a: Vector3, c: Vector3, front: Vector3) -> void:
	var y := (a - c).normalized()
	var z := -(front - y * front.dot(y))
	z = z.normalized() if z.length() > 0.001 else y.cross(Vector3.RIGHT).normalized()
	n.global_transform = Transform3D(Basis(y.cross(z), y, z), a)


func _high(p: Vector3) -> float:
	return ground.call(p.x, p.z) if ground.is_valid() else 0.0


## st: speed (m/s), crawl (bool), attack (0..1) and attack_at, crush (0..1) and crush_at, call (bool), listen (bool)
func show_at(pos: Vector3, yaw: float, st: Dictionary, delta: float) -> void:
	_t += delta
	delta = maxf(delta, 0.0001)
	if _was == Vector3.INF or _was.distance_to(pos) > 12.0:
		_was = pos
		for f: Dictionary in _feet:
			f["at"] = Vector3.INF
	_vel = _vel.lerp((pos - _was) / delta, clampf(delta * 6.0, 0.0, 1.0))
	_vel.y = 0.0
	_was = pos
	crawl = move_toward(crawl, 1.0 if st.get("crawl", false) else 0.0, delta * 1.7)
	var c := crawl * crawl * (3.0 - 2.0 * crawl)
	var f := Vector3(-sin(yaw), 0, -cos(yaw))
	var r := Vector3(cos(yaw), 0, -sin(yaw))
	var speed := _vel.length()
	_phase = fmod(_phase + delta * (0.5 + speed * 0.62), TAU)
	var calling: bool = st.get("call", false)
	var listening: bool = st.get("listen", false)
	var crush: float = st.get("crush", 0.0)
	var attack: float = st.get("attack", 0.0)
	var breathe := sin(_t * 0.9)
	# where the feet and hands would like to be
	for i in 4:
		var s := -1.0 if i % 2 == 0 else 1.0
		var want: Vector3
		if i < 2:
			want = pos + r * s * lerpf(0.86, 1.8, c) - f * lerpf(0.0, 2.5, c) + _vel * lerpf(0.42, 0.16, c)
		else:
			want = pos + r * s * 1.95 + f * 3.0 + _vel * 0.17
		_step(_feet[i], i, want, c, speed, delta)
	# the body follows the feet
	var low := (_foot(0).y + _foot(1).y) * 0.5
	var hip_h := lerpf(6.25 + 0.1 * breathe - 0.12 * absf(sin(_phase)) * minf(speed, 1.0), 2.7 + 0.18 * sin(_phase * 2.0), c)
	var sway := r * sin(_phase) * lerpf(0.22, 0.3, c) * minf(speed * 0.5, 1.0)
	var hips := Vector3(pos.x, low + hip_h, pos.z) - f * 1.7 * c + sway
	if crush > 0.0:
		hips += -r * 0.5 * sin(crush * PI) + f * 0.4 * sin(crush * PI)
	var up_dir := (Vector3.UP + f * (0.1 + 0.05 * breathe) + (f * 0.35 if attack > 0.0 else Vector3.ZERO) * sin(attack * PI)).normalized()
	if calling:
		up_dir = (Vector3.UP - f * 0.12 * (1.0 - c)).normalized()
	var spine := up_dir.slerp((f * 0.95 + Vector3.UP * (0.2 + 0.05 * sin(_phase * 2.0)) + r * 0.12 * sin(_phase)).normalized(), c)
	var chest := hips + spine * TORSO
	var front := f.slerp(Vector3.DOWN, c * 0.92)
	_aim(_b["Pelvis"], hips, hips - spine, front)
	_aim(_b["Torso"], hips, hips - spine, front)
	_drag = _drag.lerp(_vel * 0.085, clampf(delta * 2.2, 0.0, 1.0))
	_aim(_b["Rags"], hips, hips + (Vector3.DOWN - _drag + r * 0.05 * sin(_t * 1.3) + f * 0.04 * sin(_t * 0.9)).normalized(), f)
	# the neck and head: it turns to listen, and shakes when it screams
	_look = lerpf(_look, (0.75 * sin(_t * 1.1)) if listening else 0.22 * sin(_t * 0.37), clampf(delta * 3.0, 0.0, 1.0))
	_tilt = lerpf(_tilt, (0.5 * sin(_t * 0.7 + 1.0)) if listening else 0.12 * sin(_t * 0.5), clampf(delta * 2.5, 0.0, 1.0))
	var shake := Vector3(sin(_t * 67.0), sin(_t * 53.0), sin(_t * 71.0)) * (0.05 if calling else 0.0)
	var jolt := (_vel - _vel_was) / delta                 # (a spring: it's always a bit behind the rest of him)
	_vel_was = _vel
	_nod_v += (-_nod * 95.0 - _nod_v * 5.0 - Vector2(jolt.dot(r), jolt.dot(f)).limit_length(30.0) * 0.32) * minf(delta, 0.03)
	_nod = (_nod + _nod_v * minf(delta, 0.03)).limit_length(0.5)
	var neck := (Vector3.UP * lerpf(1.0, 0.72, c) + f * lerpf(0.24, 0.8, c) + r * (_tilt * 0.8 + _nod.x) + f * _nod.y + shake).normalized()
	if calling:
		neck = (neck - f * 0.25).normalized()
	var top := chest + spine * 0.12
	_aim(_b["Neck"], top, top - neck, f)
	var hd := top + neck * NECK
	var hf := f.rotated(Vector3.UP, _look)
	_aim(_b["Head"], hd, hd - (neck + r * _tilt * 0.5).normalized(), hf)
	head_at = hd + (neck + r * _tilt * 0.5).normalized() * MID
	_clockwork(calling, listening, c, attack, 1.0 if calling else (c if st.get("mad", true) else 0.12 * c), delta)
	# legs
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		var lr := "L" if i == 0 else "R"
		var a := hips + r * s * 0.66 - spine * 0.1
		var foot := _foot(i) + Vector3(0, 0.32, 0)
		if crush > 0.0 and i == 1:                       # up it goes, over the roof, and down
			var cat: Vector3 = st["crush_at"]
			var k := clampf(crush / 0.62, 0.0, 1.0)
			var over := cat + Vector3(0, 6.0, 0)
			foot = foot.lerp(over, k * k * (3.0 - 2.0 * k)) if crush < 0.62 else over.lerp(cat + Vector3(0, 0.5, 0), pow(clampf((crush - 0.62) / 0.13, 0.0, 1.0), 2.0))
		var j := ik(a, foot, THIGH, SHIN, (f + r * s * 0.15).slerp((Vector3.UP + r * s * 1.1 - f * 0.1).normalized(), c * 0.98))
		_aim(_b["Thigh" + lr], a, j[0], f)
		_aim(_b["Shin" + lr], j[0], j[1], f)
		var lift: float = sin(clampf(float(_feet[i]["k"]), 0.0, 1.0) * PI) * 0.5
		_aim(_b["Foot" + lr], j[1], j[1] - (Vector3.UP + f * lift).normalized(), (f + r * s * lerpf(0.15, 0.5, c)))
	# arms: hanging and swinging, or down on the ground
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		var lr := "L" if i == 0 else "R"
		var a := chest + r * s * 1.32 - spine * 0.36
		var sw := sin(_phase + (0.0 if i == 0 else PI)) * minf(speed * 0.45, 1.0)
		var hang := a + Vector3.DOWN * (5.75 + 0.1 * sin(_t * 0.8 + i)) + f * (0.55 + 1.3 * sw) + r * s * 0.5
		if calling:
			hang = a + Vector3.DOWN * 4.7 + r * s * 2.6 - f * 0.6
		elif listening:
			hang += r * s * 0.5 + f * 0.5
		var hand := hang.lerp(_foot(i + 2) + Vector3(0, 0.62, 0), c)
		if attack > 0.0 and i == 1:
			hand = hand.lerp((st["attack_at"] as Vector3) + Vector3(0, 0.6, 0), sin(clampf(attack * 1.15, 0.0, 1.0) * PI))
		var j := ik(a, hand, UPPER, FORE, (-f + r * s * 0.5).slerp((Vector3.UP * 1.2 + r * s * 0.7 - f * 0.25).normalized(), c * 0.98))
		_aim(_b["Upper" + lr], a, j[0], f)
		_aim(_b["Fore" + lr], j[0], j[1], f)
		var flat := (Vector3.DOWN * 0.45 + f).normalized()
		_aim(_b["Hand" + lr], j[1], j[1] + ((j[1] - j[0]) as Vector3).normalized().slerp(flat, c * 0.85), (f + r * -s * 0.6).slerp(Vector3.DOWN, c * 0.9))


## The clock: it ticks along by itself, stops dead when he's listening, and goes mad when he's after you.
func _clockwork(calling: bool, listening: bool, c: float, attack: float, mad: float, delta: float) -> void:
	var want := 0.13 + 0.03 * sin(_t * 1.1)               # (never quite shut: you can see the teeth)
	if calling:
		want = 0.92 + 0.08 * sin(_t * 38.0)
	elif attack > 0.0:
		want = 1.0
	elif c > 0.4:                                         # snapping as he comes
		want = 0.34 + 0.3 * absf(sin(_t * 5.5))
	_open = lerpf(_open, want, clampf(delta * (14.0 if mad > 0.4 else 5.0), 0.0, 1.0))
	(_b["Jaw"] as Node3D).rotation.x = -0.95 * _open
	_spin += delta * (lerpf(0.0 if listening else 0.1, 13.0, mad))
	var tick := floorf(_t * 2.0) / 2.0 + clampf((fmod(_t * 2.0, 1.0)) * 6.0, 0.0, 1.0) * 0.5          # (a jump every half second)
	(_b["Minute"] as Node3D).rotation.z = 0.5 + _spin + (0.0 if listening else tick * 0.1047)
	(_b["Hour"] as Node3D).rotation.z = -1.1 - _spin * 0.6
	(_b["Hammer"] as Node3D).rotation.z = 0.42 * sin(_t * 120.0) * mad if mad > 0.3 else 0.0
	for i in 2:
		(_b["Key%d" % i] as Node3D).rotation.z = (_t * 0.5 + _spin * 0.8) * (1.0 if i == 0 else -1.0)
	(_b["Pendulum"] as Node3D).rotation.z = 0.0 if listening else (0.34 * sin(_t * PI) if mad < 0.4 else 0.5 * sin(_t * 9.0))
	(_maw_lights[0] as OmniLight3D).light_energy = 2.4 * smoothstep(0.15, 0.7, _open)
	(_maw_lights[1] as OmniLight3D).light_energy = move_toward((_maw_lights[1] as OmniLight3D).light_energy, 0.5 + 1.6 * mad, delta * 3.0)


func _foot(i: int) -> Vector3:
	var f: Dictionary = _feet[i]
	var k: float = f["k"]
	if k >= 1.0:
		return f["at"]
	var e := k * k * (3.0 - 2.0 * k)
	return (f["from"] as Vector3).lerp(f["to"], e) + Vector3(0, sin(k * PI) * lerpf(1.25, 0.85, crawl), 0)


func _step(f: Dictionary, i: int, want: Vector3, c: float, speed: float, delta: float) -> void:
	if f["at"] == Vector3.INF:
		f["at"] = Vector3(want.x, _high(want), want.z)
		f["k"] = 1.0
	if f["k"] < 1.0:
		f["k"] = f["k"] + delta / f["time"]
		if f["k"] >= 1.0:
			f["at"] = f["to"]
			stepped.emit(i, f["at"])
			if i < 2 or c > 0.5:
				stomp.emit(f["at"], 1.0 if c < 0.5 else 0.6)
		return
	# hands only step while it crawls; the other foot (or the pair across from it) must be down
	if i >= 2 and c < 0.25:
		f["at"] = Vector3(want.x, _high(want), want.z)
		return
	var other: int = [1, 0, 3, 2][i]
	if float(_feet[other]["k"]) < (1.0 if c < 0.5 else 0.45):
		return
	var gap := Vector2(want.x - f["at"].x, want.z - f["at"].z).length()
	if gap > lerpf(0.55 + speed * 0.42, 1.15, c):
		f["from"] = f["at"]
		f["time"] = lerpf(clampf(1.15 - speed * 0.11, 0.5, 1.1), 0.24, c)
		var to := want + _vel * float(f["time"]) * 0.75
		if keep_off.is_valid():
			to = keep_off.call(to)
		to.y = _high(to)
		f["to"] = to
		f["k"] = 0.0
