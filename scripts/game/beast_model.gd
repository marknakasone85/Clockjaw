extends Node3D
## What the other creatures look like and how they move. Like Clockjaw, their feet are planted on the ground and only
## move by stepping, worked out on every computer. Three ways of being built:
##   two legs: copycat, watcher, bonehowl, bigfoot, grey     four legs: crawler, stag     eight: longlegs
## and two of their own: digger (half out of the ground, or a moving bulge), worm (a tunnel across the track).

signal stepped(i: int, at: Vector3)          # a foot has come down

const Kit := preload("res://scripts/game/kit.gd")
const ClockjawModel := preload("res://scripts/game/clockjaw_model.gd")
const Foliage := preload("res://scripts/game/foliage.gd")
const Flesh := preload("res://scripts/game/flesh.gd")
const Shapes := preload("res://scripts/game/shapes.gd")
const Rotten := preload("res://scripts/game/rotten.gd")

## hip: how high the hips are; thigh, shin, upper, fore: bones; torso: hips to shoulders; wide, hips: half the shoulders'
## and hips' width; stoop: how bent over it stands; r: how thick its legs and arms are
const TWO := {
	"copycat": {"hip": 0.98, "thigh": 0.52, "shin": 0.54, "torso": 0.58, "neck": 0.15, "upper": 0.46, "fore": 0.56, "wide": 0.2, "hips": 0.09, "stoop": 0.42, "r": [0.075, 0.05], "col": Color(0.6, 0.53, 0.47)},
	"watcher": {"hip": 1.25, "thigh": 0.66, "shin": 0.7, "torso": 0.68, "neck": 0.22, "upper": 0.66, "fore": 0.78, "wide": 0.19, "hips": 0.09, "stoop": 0.02, "r": [0.055, 0.035], "col": Color(0.86, 0.86, 0.83)},
	"bonehowl": {"hip": 1.42, "thigh": 0.76, "shin": 0.8, "torso": 0.86, "neck": 0.3, "upper": 0.68, "fore": 0.8, "wide": 0.32, "hips": 0.14, "stoop": 0.42, "r": [0.1, 0.055], "col": Color(0.27, 0.22, 0.18)},
	"bigfoot": {"hip": 1.12, "thigh": 0.6, "shin": 0.62, "torso": 0.94, "neck": 0.12, "upper": 0.62, "fore": 0.62, "wide": 0.46, "hips": 0.22, "stoop": 0.2, "r": [0.21, 0.16], "col": Color(0.27, 0.165, 0.09)},
	"stranger": {"hip": 0.93, "thigh": 0.46, "shin": 0.47, "torso": 0.5, "neck": 0.1, "upper": 0.3, "fore": 0.28, "wide": 0.19, "hips": 0.09, "stoop": 0.03, "r": [0.085, 0.05], "col": Color(0.7, 0.55, 0.45)},
	"driver": {"hip": 0.93, "thigh": 0.46, "shin": 0.47, "torso": 0.5, "neck": 0.1, "upper": 0.3, "fore": 0.28, "wide": 0.2, "hips": 0.09, "stoop": 0.08, "r": [0.088, 0.052], "col": Color(0.7, 0.55, 0.45)},          # (a real person)
	"driver2": {"hip": 0.9, "thigh": 0.45, "shin": 0.46, "torso": 0.48, "neck": 0.1, "upper": 0.29, "fore": 0.27, "wide": 0.18, "hips": 0.09, "stoop": 0.04, "r": [0.082, 0.048], "col": Color(0.7, 0.55, 0.45)},
	"driver3": {"hip": 0.95, "thigh": 0.47, "shin": 0.48, "torso": 0.52, "neck": 0.1, "upper": 0.31, "fore": 0.29, "wide": 0.21, "hips": 0.1, "stoop": 0.06, "r": [0.09, 0.054], "col": Color(0.7, 0.55, 0.45)},
	"zombie": {"hip": 0.92, "thigh": 0.46, "shin": 0.47, "torso": 0.5, "neck": 0.1, "upper": 0.3, "fore": 0.29, "wide": 0.19, "hips": 0.09, "stoop": 0.22, "r": [0.082, 0.047], "col": Color(0.4, 0.4, 0.3)},
	"zombie2": {"hip": 0.88, "thigh": 0.44, "shin": 0.45, "torso": 0.47, "neck": 0.1, "upper": 0.28, "fore": 0.28, "wide": 0.165, "hips": 0.09, "stoop": 0.12, "r": [0.076, 0.042], "col": Color(0.4, 0.4, 0.3)},
	"zombie3": {"hip": 0.98, "thigh": 0.49, "shin": 0.5, "torso": 0.54, "neck": 0.1, "upper": 0.32, "fore": 0.31, "wide": 0.21, "hips": 0.1, "stoop": 0.3, "r": [0.09, 0.052], "col": Color(0.4, 0.4, 0.3)},
	"giant": {"hip": 3.2, "thigh": 1.7, "shin": 1.75, "torso": 3.1, "neck": 0.3, "upper": 1.7, "fore": 2.0, "wide": 1.75, "hips": 0.95, "stoop": 0.24, "r": [0.72, 0.52], "col": Color(0.4, 0.37, 0.24)},
	"grey": {"hip": 0.64, "thigh": 0.34, "shin": 0.35, "torso": 0.38, "neck": 0.1, "upper": 0.3, "fore": 0.32, "wide": 0.13, "hips": 0.07, "stoop": 0.04, "r": [0.045, 0.028], "col": Color(0.5, 0.54, 0.52)},
}
const COAT := Color(0.46, 0.16, 0.07)          # the Stranger's clothes
const JEANS := Color(0.1, 0.13, 0.19)
const NICE := Color(0.7, 0.55, 0.45)
## high: the back's height; long: front legs to back legs; l1, l2: leg bones
const FOUR := {
	"crawler": {"high": 0.62, "long": 0.95, "l1": 0.5, "l2": 0.52, "wide": 0.42, "r": 0.055, "spider": true},
	"stag": {"high": 2.25, "long": 1.9, "l1": 1.15, "l2": 1.25, "wide": 0.3, "r": 0.12, "spider": false},
}
const LEG1 := 4.3                 # longlegs' bones
const LEG2 := 5.2

var kind := ""
var ground := Callable()
var high := 0.0                   # longlegs: how high its body is
var _b := {}                      # name -> MeshInstance3D
var _feet: Array = []
var _eyes: ShaderMaterial
var _t := 0.0
var _phase := 0.0
var _was := Vector3.INF
var _vel := Vector3.ZERO
var _swing := 0.0
var _down := 0.0
var _out := 0.0                   # digger: 0 under the ground, 1 out of it. worm: how far its mouth's shut
var _wind := 0.0
var _fall := Transform3D.IDENTITY
var _sit := 0.0                   # the driver: sitting on the ground (1) or up (0)
var _open := 0.0                  # the Stranger: how far its face is open
var _dirt: CPUParticles3D
var _saucer: Node3D

static var _meshes := {}


func setup(k: String, g: Callable) -> void:
	kind = k
	ground = g
	name = "Model"
	top_level = true
	_eyes = Kit.eye_material()
	_eyes.set_shader_parameter("col", {"bonehowl": Color(0.9, 0.95, 1.0), "stag": Color(0.5, 1.0, 0.55), "longlegs": Color(1.0, 0.12, 0.05), "worm": Color(1.0, 0.75, 0.2), "bigfoot": Color(1.0, 0.6, 0.15), "giant": Color(0.95, 0.8, 0.2)}.get(k, Color(1, 1, 1)))
	if TWO.has(k):
		for n: String in ["torso", "head"]:
			_part(n)
		for s: String in ["L", "R"]:
			for n: String in ["thigh", "shin", "upper", "fore"]:
				_part(n + s, n)
		if k == "stranger":
			for n: String in ["faceL", "faceR", "tongue"]:
				_part(n, n)
		_plant(2)
	elif FOUR.has(k):
		for n: String in ["body", "head"]:
			_part(n)
		for i in 4:
			_part("up%d" % i, "up")
			_part("low%d" % i, "low")
		_plant(4)
	elif k == "longlegs":
		_part("body")
		for i in 8:
			_part("up%d" % i, "up")
			_part("low%d" % i, "low")
		_plant(8)
	elif k == "digger":
		for n: String in ["mound", "body", "clawL", "clawR"]:
			_part(n)
		_dirt = CPUParticles3D.new()
		_dirt.amount = 26
		_dirt.lifetime = 0.8
		_dirt.direction = Vector3.UP
		_dirt.spread = 50.0
		_dirt.initial_velocity_min = 1.0
		_dirt.initial_velocity_max = 3.4
		_dirt.gravity = Vector3(0, -9.0, 0)
		_dirt.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		_dirt.emission_sphere_radius = 0.5
		var bm := SphereMesh.new()
		bm.radius = 0.04
		bm.height = 0.055
		bm.radial_segments = 6
		bm.rings = 3
		_dirt.mesh = bm
		var dm := StandardMaterial3D.new()
		dm.albedo_color = Color(0.16, 0.1, 0.06)
		_dirt.material_override = dm
		_dirt.top_level = true
		_dirt.emitting = false
		add_child(_dirt)
	elif k == "worm":
		_part("tube")
		var l := Label3D.new()                                   # (nice try)
		l.text = "SHORT CUT"
		l.font_size = 96
		l.outline_size = 0
		l.pixel_size = 0.0042
		l.modulate = Color(0.78, 0.72, 0.55)
		l.shaded = true
		l.double_sided = false
		l.position = Vector3(0, 4.42, -0.6)
		l.rotation = Vector3(0, PI, 0.05 * -1.0)
		(_b["tube"] as Node3D).add_child(l)
		for i in 14:
			_part("tooth%d" % i, "tooth")
	if _b.has("head") or k in ["longlegs", "worm"]:
		_add_eyes()


func _plant(n: int) -> void:
	for i in n:
		_feet.append({"at": Vector3.INF, "from": Vector3.ZERO, "to": Vector3.ZERO, "k": 1.0})


func _part(n: String, mesh := "") -> void:
	var key := kind + "_" + (mesh if mesh != "" else n.rstrip("LR"))
	if not _meshes.has(key):
		var b := Kit.MM.MB.new()
		b.dirt = 0.0
		_shape(b, key.substr(kind.length() + 1))
		var m := b.commit(key)
		for i in m.get_surface_count():
			m.surface_set_material(i, Kit.creature_material())
		_meshes[key] = m
	var mi := MeshInstance3D.new()
	mi.name = n
	mi.mesh = _meshes[key]
	mi.top_level = true
	mi.extra_cull_margin = 2.0
	add_child(mi)
	_b[n] = mi


## Eyes that shine (not everybody's do).
func _add_eyes() -> void:
	var at: Array = {"bonehowl": [Vector3(-0.062, 0.135, -0.095), Vector3(0.062, 0.135, -0.095)], "stag": [Vector3(-0.1, 0.13, -0.165), Vector3(0.1, 0.13, -0.165)], "bigfoot": [Vector3(-0.055, 0.165, -0.186), Vector3(0.055, 0.165, -0.186)],
		"longlegs": [Vector3(-0.22, 0.1, -1.42), Vector3(0.22, 0.1, -1.42), Vector3(-0.1, 0.32, -1.38), Vector3(0.1, 0.32, -1.38), Vector3(-0.36, 0.3, -1.25), Vector3(0.36, 0.3, -1.25)],
		"worm": [Vector3(-1.5, 3.7, -0.62), Vector3(1.5, 3.7, -0.62)]}.get(kind, [])
	var r: float = {"bonehowl": 0.0075, "stag": 0.012, "bigfoot": 0.011, "longlegs": 0.075, "worm": 0.2}.get(kind, 0.02)
	for p: Vector3 in at:
		var mi := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = r
		sm.height = r * 2.0
		sm.radial_segments = 10
		sm.rings = 5
		mi.mesh = sm
		mi.material_override = _eyes
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = p
		(_b["head"] if _b.has("head") else (_b["body"] if _b.has("body") else _b["tube"])).add_child(mi)


# ---------------------------------------------------------------- shapes
static func _skin(b, c: Color, pattern := 0.7, rough := 0.85) -> void:
	b.raw(c, rough)
	b.col.a = pattern


static func _bone(b, k := 1.0) -> void:
	b.raw(Color(0.62 * k, 0.55 * k, 0.42 * k), 0.6)


## Branching antlers, growing up from o, out to one side.
static func _antler(b, o: Vector3, side: float, size: float) -> void:
	_bone(b, 0.75)
	var last := o
	var dir := Vector3(side * 0.75, 0.75, 0.15).normalized()
	for i in 6:
		var p := last + dir * size * 0.27
		b.cyl(last, p, 0.034 * size * (1.0 - i * 0.12), 6, false, 0.034 * size * (0.88 - i * 0.12))
		if i > 0:
			var tine := (Vector3(side * -0.1, 1.0, -0.65 + 0.25 * i) + dir * 0.4).normalized()
			b.cyl(p, p + tine * size * (0.36 - i * 0.03), 0.02 * size, 5, false, 0.003)
		last = p
		dir = (dir + Vector3(side * (0.12 if i < 3 else -0.35), 0.2, 0.1)).normalized()


static func _claws(b, at: Vector3, l: float, n: int, spread: float, dir := Vector3(0, -1, -0.35)) -> void:
	b.raw(Color(0.07, 0.055, 0.045), 0.35)
	for i in n:
		var x := (i - (n - 1) * 0.5) * spread
		b.cyl(at + Vector3(x, 0, 0), at + Vector3(x * 1.6, 0, 0) + dir.normalized() * l, 0.016 + l * 0.02, 5, false, 0.002)


## Shaggy hair all over a shape: tufts pointing down and out from points on it.
static func _fur(b, c: Color, pts: Array, l: float) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = pts.size()
	for e: Array in pts:
		b.raw(c * r.randf_range(0.65, 1.3), 0.98)
		var p: Vector3 = e[0]
		var o: Vector3 = e[1]
		b.cyl(p, p + (o * 0.55 + Vector3(r.randf_range(-0.2, 0.2), -1.0, r.randf_range(-0.2, 0.2))).normalized() * l * r.randf_range(0.7, 1.3), 0.045, 4, false, 0.004)


static func _tufts(c: Vector3, s: Vector3, n: int, sd: int) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = sd
	var out: Array = []
	for i in n:
		var d := Vector3(r.randfn(), r.randfn(), r.randfn()).normalized()
		out.append([c + d * s, (d / s).normalized()])
	return out


func _shape(b, part: String) -> void:
	if TWO.has(kind):
		_two_shape(b, part, TWO[kind])
	elif kind == "crawler":
		Shapes.crawler(b, part, FOUR[kind])
	elif kind == "stag":
		Shapes.stag(b, part, FOUR[kind])
	elif kind == "digger":
		Shapes.digger(b, part)
	else:
		call("_%s_shape" % kind, b, part)


## The Stranger: a camper, by the look of the clothes. The face is the two halves of a lid (faceL, faceR, round their hinges
## by the ears) over a throat.
func _stranger_shape(b, part: String) -> void:
	var nice := kind.begins_with("driver")
	if nice and part == "head":
		_driver_head(b)
		return
	var coat: Color = COAT if not nice else {"driver": Color(0.1, 0.17, 0.24), "driver2": Color(0.3, 0.25, 0.1), "driver3": Color(0.15, 0.24, 0.13)}[kind]
	var jeans: Color = JEANS if not nice else {"driver": Color(0.16, 0.13, 0.095), "driver2": Color(0.09, 0.1, 0.15), "driver3": Color(0.13, 0.12, 0.11)}[kind]
	var flat := func(c: Color) -> Callable: return func(_d: Vector3, _far: float) -> Color: return Color(c.r, c.g, c.b, 0.0)
	b.prm = Color(0.9, 0.0, 0.0, 0.0)
	match part:
		"thigh":
			Flesh.limb(b, [[Vector3(0, 0.05, 0), 0.05, 0.06], [Vector3(0, 0, 0), 0.094, 0.1], [Vector3(0, -0.22, 0), 0.082, 0.09], [Vector3(0, -0.44, -0.005), 0.066, 0.072], [Vector3(0, -0.5, 0), 0.05, 0.05]], jeans, 0.0, 0.05, 2.0)
		"shin":
			Flesh.limb(b, [[Vector3(0, 0.04, 0), 0.05, 0.05], [Vector3(0, 0, 0), 0.066, 0.072], [Vector3(0, -0.16, 0.012), 0.066, 0.076], [Vector3(0, -0.36, 0), 0.062, 0.066], [Vector3(0, -0.4, 0), 0.055, 0.06]], jeans * 0.92, 0.0, 0.07, 5.0)
			b.prm = Color(0.6, 0.0, 0.0, 0.0)
			Flesh.limb(b, [[Vector3(0, -0.34, 0), 0.05, 0.055], [Vector3(0, -0.38, 0), 0.06, 0.066], [Vector3(0, -0.45, 0), 0.058, 0.07]], Color(0.16, 0.09, 0.05), 0.0, 0.03, 1.0)
			Flesh.limb(b, [[Vector3(0, -0.46, 0.09), 0.03, 0.03], [Vector3(0, -0.45, 0.06), 0.052, 0.045], [Vector3(0, -0.455, -0.05), 0.054, 0.045], [Vector3(0, -0.475, -0.14), 0.056, 0.034], [Vector3(0, -0.48, -0.2), 0.03, 0.02]], Color(0.16, 0.09, 0.05), 0.0, 0.02, 1.0)
			b.raw(Color(0.05, 0.045, 0.04), 0.9)
			b.bbox(Vector3(0, -0.505, -0.05), Vector3(0.11, 0.025, 0.29), 0.01)
		"upper":
			Flesh.limb(b, [[Vector3(0, 0.06, 0), 0.045, 0.05], [Vector3(0, 0.02, 0), 0.08, 0.082], [Vector3(0, -0.14, 0), 0.066, 0.07], [Vector3(0, -0.3, 0), 0.056, 0.06], [Vector3(0, -0.33, 0), 0.04, 0.04]], coat, 0.0, 0.07, 3.0)
		"fore":
			Flesh.limb(b, [[Vector3(0, 0.03, 0), 0.04, 0.04], [Vector3(0, 0, 0), 0.058, 0.06], [Vector3(0, -0.13, 0), 0.054, 0.056], [Vector3(0, -0.24, 0), 0.047, 0.047], [Vector3(0, -0.245, 0), 0.03, 0.03]], coat * 0.95, 0.0, 0.08, 7.0)
			Flesh.hand(b, Vector3(0, -0.24, 0), 0.042, 0.095, 0.0, NICE, NICE, 0.0)
		"torso":
			Flesh.limb(b, [[Vector3(0, -0.17, 0), 0.12, 0.09], [Vector3(0, -0.175, 0), 0.236, 0.165], [Vector3(0, -0.06, 0), 0.212, 0.148], [Vector3(0, 0.08, 0), 0.162, 0.12], [Vector3(0, 0.3, 0), 0.178, 0.125], [Vector3(0, 0.44, 0), 0.196, 0.115], [Vector3(0, 0.52, 0), 0.13, 0.09], [Vector3(0, 0.57, 0), 0.08, 0.075], [Vector3(0, 0.6, 0), 0.06, 0.06]], coat, 0.0, 0.05, 4.0, 16)
			b.raw(Color(0.6, 0.56, 0.4), 0.4, 0.5)             # the zip
			b.cyl(Vector3(0, -0.16, -0.168), Vector3(0, 0.05, -0.128), 0.006, 4)
			b.cyl(Vector3(0, 0.05, -0.126), Vector3(0, 0.42, -0.124), 0.006, 4)
			b.prm = Color(0.95, 0.0, 0.0, 0.0)
			Flesh.limb(b, [[Vector3(0, 0.5, 0), 0.1, 0.09], [Vector3(0, 0.56, 0), 0.098, 0.094], [Vector3(0, 0.61, 0.0), 0.082, 0.08], [Vector3(0, 0.6, 0), 0.05, 0.05]], Color(0.32, 0.3, 0.26), 0.0, 0.12, 9.0, 12)          # a scarf
			if nice:                                    # braces, a tool in the pocket, and it isn't all right down there
				b.raw(Color(0.3, 0.05, 0.03), 0.8)
				for s: float in [-1.0, 1.0]:
					Flesh.strand(b, [Vector3(s * 0.1, 0.5, 0.06), Vector3(s * 0.105, 0.5, -0.06), Vector3(s * 0.1, 0.3, -0.13), Vector3(s * 0.09, -0.02, -0.135)], 0.016, 0.016, 5)
				b.raw(Color(0.17, 0.012, 0.01), 0.3)
				b.sphere(Vector3(0.09, 0.1, -0.1), 0.055, 10, 6, Vector3(1.0, 1.3, 0.5))
				return
			b.raw(Color(0.12, 0.16, 0.09), 0.9)                 # a rucksack, with a rolled-up mat on top
			b.bbox(Vector3(0, 0.24, 0.2), Vector3(0.3, 0.44, 0.19), 0.06)
			b.bbox(Vector3(0, 0.16, 0.31), Vector3(0.22, 0.2, 0.07), 0.03)
			b.raw(Color(0.24, 0.28, 0.33), 0.95)
			b.cyl(Vector3(-0.21, 0.5, 0.2), Vector3(0.21, 0.5, 0.2), 0.07, 12)
			b.raw(Color(0.07, 0.08, 0.06), 0.9)
			for s: float in [-1.0, 1.0]:
				Flesh.strand(b, [Vector3(s * 0.12, 0.45, 0.12), Vector3(s * 0.125, 0.52, 0.02), Vector3(s * 0.12, 0.44, -0.105), Vector3(s * 0.13, 0.2, -0.125), Vector3(s * 0.16, 0.05, 0.03)], 0.02, 0.018, 5)
		"head":
			b.prm = Color(0.35, 0.0, 0.0, 0.0)
			Flesh.limb(b, [[Vector3(0, -0.12, 0.01), 0.05, 0.05], [Vector3(0, 0.0, 0.01), 0.052, 0.056], [Vector3(0, 0.06, 0.01), 0.05, 0.055]], NICE, 0.0, 0.02, 1.0, 9, 2)
			var hole := func(d: Vector3) -> float:            # the back of a head, and a throat where the front should be
				return lerpf(0.97, 0.34 + 0.04 * sin(d.y * 26.0), smoothstep(0.1, 0.5, -d.z) * smoothstep(-1.0, -0.86, -absf(d.y)))
			var gore := func(d: Vector3, _far: float) -> Color:
				var k := smoothstep(0.05, 0.3, -d.z)
				return Color(0.12, 0.07, 0.045, 0.0).lerp(Color(0.2, 0.012, 0.012, 0.0) * (1.0 - 0.75 * smoothstep(0.7, 1.0, -d.z)), k)
			Flesh.sculpt(b, Vector3(0, 0.13, 0), Vector3(0.1, 0.135, 0.118), hole, gore, 26, 18)
			b.prm = Color(0.97, 0.0, 0.0, 0.0)               # a woolly hat, pulled down
			Flesh.limb(b, [[Vector3(0, 0.318, 0.012), 0.004, 0.004], [Vector3(0, 0.31, 0.012), 0.045, 0.05], [Vector3(0, 0.27, 0.01), 0.096, 0.108], [Vector3(0, 0.215, 0.006), 0.111, 0.126], [Vector3(0, 0.185, 0.004), 0.112, 0.128], [Vector3(0, 0.186, 0.004), 0.07, 0.08]], Color(0.2, 0.27, 0.32), 0.0, 0.03, 6.0, 16)
			Flesh.limb(b, [[Vector3(0, 0.225, 0.004), 0.1, 0.11], [Vector3(0, 0.222, 0.004), 0.121, 0.136], [Vector3(0, 0.182, 0.002), 0.121, 0.137], [Vector3(0, 0.178, 0.002), 0.1, 0.11]], Color(0.26, 0.34, 0.4), 0.0, 0.04, 2.0, 18, 2)
			for i in 7:                                        # teeth down its throat, in rings
				_bone(b, 1.0)
				for s: float in [-1.0, 1.0]:
					var y := 0.055 + i * 0.024
					b.cyl(Vector3(s * 0.05, y, -0.045), Vector3(s * 0.022, y - 0.006, -0.068), 0.007, 4, false, 0.001)
		"faceL", "faceR":                                    # (from its hinge, by the ear)
			var s := -1.0 if part == "faceL" else 1.0
			var c := Vector3(-s * 0.085, 0.0, -0.0)
			var egg := Vector3(0.102, 0.138, 0.12)
			var none := func(d: Vector3) -> float:            # skin, where the eyes, the nose and the mouth should be
				return 1.0 - 0.055 * Flesh.near(d, s * 0.36, 0.16, 0.2, 0.13) + 0.045 * Flesh.near(d, 0.0, -0.08, 0.13, 0.26) - 0.02 * Flesh.near(d, 0.0, -0.48, 0.3, 0.07) + 0.02 * Flesh.near(d, 0.0, -0.8, 0.3, 0.16)
			b.prm = Color(0.42, 0.0, 0.0, 0.0)
			Flesh.patch(b, c, egg, 0.55, 2.95, 0.0, s * 1.75, none, func(d: Vector3, _far: float) -> Color:
				var k := NICE * (1.0 - 0.12 * Flesh.near(d, s * 0.36, 0.16, 0.24, 0.16)) * (1.0 - 0.35 * exp(-pow(d.x / 0.018, 2.0)))
				return Color(k.r, k.g, k.b, 0.0))
			b.prm = Color(0.38, 0.0, 0.0, 0.0)
			Flesh.patch(b, c, egg * 0.9, 0.55, 2.95, 0.0, s * 1.75, none, flat.call(Color(0.27, 0.02, 0.02)), true)
			for i in 15:                                     # and what it keeps along the edge
				var up := lerpf(0.72, 2.78, i / 14.0)
				var p := c + Vector3(-s * 0.002, cos(up), -sin(up)) * egg * 0.88
				b.raw(Color(0.3, 0.03, 0.03), 0.35)
				b.sphere(p, 0.011, 6, 4)
				_bone(b, 1.25)
				var l := 0.05 if i % 3 == 1 else 0.034
				b.cyl(p, p + Vector3(-s * 0.75, 0.05 * sin(i * 2.0), 0.55).normalized() * l, 0.0072, 5, false, 0.0008)
		"tongue":
			b.prm = Color(0.18, 0.0, 0.0, 0.0)
			Flesh.limb(b, [[Vector3(0, 0, 0), 0.02, 0.016], [Vector3(0, -0.015, -0.12), 0.026, 0.014], [Vector3(0.01, 0.01, -0.25), 0.02, 0.011], [Vector3(-0.01, 0.045, -0.36), 0.013, 0.008], [Vector3(0, 0.05, -0.42), 0.004, 0.003]], Color(0.38, 0.03, 0.04), 0.0, 0.1, 3.0, 8)


## Somebody with a face: eyes, a nose, a beard, a cap, and a cut on the forehead.
func _driver_head(b) -> void:
	b.prm = Color(0.5, 0.0, 0.0, 0.0)
	Flesh.limb(b, [[Vector3(0, -0.12, 0.01), 0.05, 0.05], [Vector3(0, 0.0, 0.01), 0.055, 0.058], [Vector3(0, 0.07, 0.01), 0.052, 0.056]], NICE, 0.0, 0.02, 1.0, 9, 2)
	var shape := func(d: Vector3) -> float:
		var m := 1.0 - 0.1 * smoothstep(-0.2, -0.95, d.y)
		for s: float in [-1.0, 1.0]:
			m += -0.09 * Flesh.near(d, s * 0.36, 0.13, 0.17, 0.1) + 0.04 * Flesh.near(d, s * 0.55, -0.12, 0.2, 0.13)
		m += 0.05 * Flesh.near(d, 0.0, 0.3, 0.55, 0.08) + 0.09 * Flesh.near(d, 0.0, 0.04, 0.08, 0.18) + 0.17 * Flesh.near(d, 0.0, -0.12, 0.13, 0.09)
		return m + 0.05 * Flesh.near(d, 0.0, -0.6, 0.45, 0.3) - 0.05 * Flesh.near(d, 0.0, -0.42, 0.24, 0.03)
	var paint := func(d: Vector3, _far: float) -> Color:
		var k := NICE * (0.94 + 0.06 * sin(d.x * 31.0) * sin(d.y * 27.0))
		k = k.lerp(Color(0.5, 0.25, 0.2), 0.35 * Flesh.near(d, 0.0, -0.13, 0.2, 0.12))
		var beard := smoothstep(-0.24, -0.36, d.y + 0.16 * absf(d.x)) * smoothstep(0.35, 0.1, d.z)
		k = k.lerp(Color(0.12, 0.07, 0.04), 0.92 * maxf(beard, smoothstep(0.0, 0.18, d.z) * smoothstep(-0.5, -0.2, d.y)))
		k = k.lerp(Color(0.3, 0.1, 0.09), 0.8 * Flesh.near(d, 0.0, -0.42, 0.2, 0.035))
		k = k.lerp(Color(0.22, 0.012, 0.01), smoothstep(0.35, 0.7, Flesh.near(d, 0.42, 0.36, 0.13, 0.2)))
		return Color(k.r, k.g, k.b, 0.0)
	Flesh.sculpt(b, Vector3(0, 0.13, 0), Vector3(0.1, 0.137, 0.118), shape, paint, 34, 24)
	for s: float in [-1.0, 1.0]:
		var p := Vector3(s * 0.037, 0.148, -0.098)
		b.raw(Color(0.8, 0.77, 0.72), 0.15)
		b.sphere(p, 0.0125, 10, 6, Vector3(1.15, 0.7, 0.8))
		b.raw(Color(0.05, 0.035, 0.02), 0.1)
		b.sphere(p + Vector3(0, -0.001, -0.0075), 0.0055, 8, 5)
		b.raw(Color(0.1, 0.06, 0.035), 0.9)
		b.cyl(p + Vector3(-s * 0.014, 0.018, -0.006), p + Vector3(s * 0.018, 0.02, 0.004), 0.005, 5)
		b.raw(NICE * 0.95, 0.6)
		b.sphere(Vector3(s * 0.1, 0.13, 0.012), 0.024, 8, 5, Vector3(0.4, 1.2, 0.8))
	b.prm = Color(0.9, 0.0, 0.0, 0.0)                            # a cap, with its peak
	Flesh.limb(b, [[Vector3(0, 0.292, 0.012), 0.01, 0.01], [Vector3(0, 0.284, 0.012), 0.06, 0.07], [Vector3(0, 0.25, 0.01), 0.1, 0.112], [Vector3(0, 0.2, 0.006), 0.112, 0.127], [Vector3(0, 0.196, 0.006), 0.08, 0.09]], Color(0.33, 0.26, 0.1), 0.0, 0.02, 6.0, 16)
	b.raw(Color(0.24, 0.19, 0.08), 0.85)
	b.push_at(Vector3(0, 0.204, -0.13), Basis(Vector3.RIGHT, -0.2))
	b.sphere(Vector3.ZERO, 0.09, 14, 5, Vector3(0.95, 0.09, 0.95))
	b.pop()


func _two_shape(b, part: String, d: Dictionary) -> void:
	if kind == "stranger" or kind.begins_with("driver"):
		_stranger_shape(b, part)
	elif kind.begins_with("zombie") or kind == "giant":
		Rotten.shape(b, kind, part, d)
	elif kind != "bigfoot":
		Shapes.two(b, kind, part, d)
	else:
		_bigfoot_shape(b, part, d)


func _bigfoot_shape(b, part: String, d: Dictionary) -> void:
	var c: Color = d["col"]
	var r0: float = d["r"][0]
	var r1: float = d["r"][1]
	match part:
		"thigh", "shin", "upper", "fore":
			var l: float = d[part]
			var a := r0 if part in ["thigh"] else (r0 * 0.8 if part in ["shin", "upper"] else r1 * 1.25)
			var e := a * 0.72 if part != "fore" else r1
			_skin(b, c, 0.0)
			b.sphere(Vector3.ZERO, a * 1.08, 9, 6)
			b.cyl(Vector3.ZERO, Vector3(0, -l * 0.35, 0), a, 9, false, a * 1.05)
			b.cyl(Vector3(0, -l * 0.35, 0), Vector3(0, -l, 0), a * 1.05, 9, false, e)
			if part == "shin":
				b.sphere(Vector3(0, -l, -r0 * 0.9), r0 * 0.95, 9, 5, Vector3(0.9, 0.55, 2.2))
			elif part == "fore":
				Flesh.hand(b, Vector3(0, -l + 0.02, 0), 0.135, 0.2, 0.05, Color(0.16, 0.1, 0.07), Color(0.05, 0.04, 0.03), Flesh.HIDE)
			var pts: Array = []
			for i in 34:
				var an := i * 2.4
				pts.append([Vector3(cos(an) * a * 0.9, -l * (0.05 + 0.85 * i / 34.0), sin(an) * a * 0.9), Vector3(cos(an), 0, sin(an))])
			_fur(b, c, pts, 0.24)
		"torso":
			var t: float = d["torso"]
			_skin(b, c, 0.0)
			b.sphere(Vector3.ZERO, d["hips"] + r0 * 0.9, 11, 7, Vector3(1.15, 0.8, 0.85))
			b.sphere(Vector3(0, t * 0.32, 0), 0.4, 14, 9, Vector3(1.05, 1.15, 0.85))
			b.sphere(Vector3(0, t * 0.82, 0.02), 0.44, 14, 9, Vector3(1.3, 0.95, 0.85))
			_fur(b, c, _tufts(Vector3(0, t * 0.32, 0), Vector3(0.42, 0.45, 0.34), 150, 4) + _tufts(Vector3(0, t * 0.84, 0.02), Vector3(0.57, 0.42, 0.38), 200, 9), 0.27)
		"head":
			_bigfoot_head(b, c)


func _bigfoot_head(b, c: Color) -> void:
	_skin(b, c, 0.0)
	b.sphere(Vector3(0, 0.17, 0.02), 0.2, 13, 9, Vector3(0.92, 1.2, 1.0))
	b.prm = Color(0.6, 0.0, 0.0, 0.0)                           # a bare, dark face, with heavy brows and too many teeth
	var face := func(d: Vector3) -> float:
		return 1.0 - 0.2 * (Flesh.near(d, 0.4, 0.2, 0.17, 0.12) + Flesh.near(d, -0.4, 0.2, 0.17, 0.12)) + 0.13 * Flesh.near(d, 0.0, 0.44, 0.7, 0.1) + 0.16 * Flesh.near(d, 0.0, -0.08, 0.24, 0.13) \
			+ 0.12 * Flesh.near(d, 0.0, -0.45, 0.55, 0.28) - 0.2 * Flesh.near(d, 0.0, -0.45, 0.5, 0.055)
	Flesh.sculpt(b, Vector3(0, 0.13, -0.07), Vector3(0.14, 0.16, 0.15), face, func(d: Vector3, far: float) -> Color:
		var k := Color(0.2, 0.135, 0.1) * lerpf(0.25, 1.15, smoothstep(0.8, 1.02, far))
		return Color(k.r, k.g, k.b, Flesh.HIDE if d.z < 0.2 else 0.0), 26, 18)
	_bone(b, 1.0)
	for i in 8:
		var x := (i - 3.5) * 0.019
		var z := -0.225 + 0.9 * x * x * 6.0
		b.cyl(Vector3(x, 0.077, z), Vector3(x, 0.057 - (0.016 if i in [1, 6] else 0.0), z - 0.004), 0.009, 5, false, 0.004)
		b.cyl(Vector3(x, 0.034, z + 0.004), Vector3(x, 0.054 + (0.02 if i in [0, 7] else 0.0), z), 0.008, 5, false, 0.003)
	var pts := _tufts(Vector3(0, 0.18, 0.04), Vector3(0.19, 0.24, 0.2), 120, 6).filter(func(e: Array) -> bool: return e[0].z > -0.08 or e[0].y > 0.33 or e[0].y < 0.0)
	_fur(b, c, pts, 0.2)


func _longlegs_shape(b, part: String) -> void:
	var c := Color(0.13, 0.105, 0.095)
	match part:
		"up":
			_skin(b, c)
			b.sphere(Vector3.ZERO, 0.24, 9, 6)
			b.cyl(Vector3.ZERO, Vector3(0, -LEG1, 0), 0.2, 9, false, 0.11)
			var pts: Array = []
			for i in 34:
				pts.append([Vector3(cos(i * 2.4) * 0.15, -LEG1 * i / 34.0, sin(i * 2.4) * 0.15), Vector3(cos(i * 2.4), 0.6, sin(i * 2.4))])
			_fur(b, c * 1.5, pts, 0.28)
		"low":
			_skin(b, c)
			b.sphere(Vector3.ZERO, 0.15, 8, 5)
			b.cyl(Vector3.ZERO, Vector3(0, -LEG2, 0), 0.1, 8, false, 0.035)
			_claws(b, Vector3(0, -LEG2, 0), 0.24, 2, 0.07)
		"body":
			_skin(b, c)
			b.sphere(Vector3(0, 0.25, 1.3), 1.15, 16, 11, Vector3(0.95, 0.9, 1.3))
			b.sphere(Vector3(0, 0, -0.5), 0.72, 14, 9, Vector3(1.05, 0.75, 1.15))
			b.sphere(Vector3(0, 0.08, -1.15), 0.4, 12, 8, Vector3(1.15, 0.85, 0.95))
			_fur(b, c * 1.6, _tufts(Vector3(0, 0.25, 1.3), Vector3(1.08, 1.02, 1.48), 230, 5), 0.42)
			b.raw(Color(0.4, 0.06, 0.03), 0.4)                    # a mark like a skull on its back
			b.sphere(Vector3(0, 1.17, 1.15), 0.42, 12, 6, Vector3(1.0, 0.2, 1.0))
			b.sphere(Vector3(0, 1.14, 1.68), 0.24, 10, 5, Vector3(1.0, 0.25, 1.0))
			b.raw(Color(0.05, 0.035, 0.03), 0.25)
			for s: float in [-1.0, 1.0]:                          # fangs
				b.cyl(Vector3(s * 0.17, -0.12, -1.42), Vector3(s * 0.2, -0.45, -1.62), 0.09, 8, true, 0.06)
				b.cyl(Vector3(s * 0.2, -0.45, -1.62), Vector3(s * 0.08, -0.88, -1.45), 0.06, 8, false, 0.004)


## The worm lies along +Z from its mouth (at 0, facing -Z), sinking into the ground at the tail. Its mouth is as big as a tunnel.
## The Fake Tunnel: an old stone mouth of a tunnel in a mossy hump of earth, with ivy, two lamps and a sign.
func _worm_shape(b, part: String) -> void:
	match part:
		"tube":
			var r := RandomNumberGenerator.new()
			r.seed = 1908
			var stone := Color(0.4, 0.39, 0.35)
			var mid := Vector3(0, 1.2, 0)
			for i in 26:                                           # the hump behind it: earth over bricks, going down into the ground
				var z := i * 0.95
				var r0 := 2.8 * (1.0 - pow(i / 26.0, 2.6)) + 0.25
				var sink := -0.35 - pow(i / 26.0, 2.0) * 3.4
				var c := Vector3(0.7 * sin(z * 0.16) * minf(z * 0.12, 1.0), 1.55 + sink, z)
				b.raw(Color(0.3, 0.13, 0.09) * (0.85 if i % 4 == 0 else 1.0), 0.95)
				b.col.a = 0.2
				b.lathe_on(c, Vector3.BACK, PackedVector2Array([Vector2(r0 * 0.97, 0.0), Vector2(r0 * 1.02, 0.2), Vector2(r0 * 1.02, 0.85), Vector2(r0 * 0.97, 0.98)]), 22)
				if i > 0:
					for j in 5:                                        # earth and moss on top
						var a := lerpf(0.5, PI - 0.5, (j + 0.5 * (i % 2)) / 4.5)
						b.raw((Color(0.14, 0.17, 0.06) if r.randf() < 0.65 else Color(0.2, 0.13, 0.075)) * r.randf_range(0.75, 1.2), 1.0)
						b.sphere(c + Vector3(cos(a) * r0 * 0.98, sin(a) * r0 * 0.98, r.randf_range(-0.2, 0.2)), r.randf_range(0.6, 0.95), 9, 5, Vector3(1.25, 0.5, 1.25))
			b.raw(Color(0.17, 0.06, 0.045), 0.6)                    # the inside: bricks, and then it isn't bricks any more
			for i in 7:
				var r1 := 2.45 - i * 0.24
				b.raw(Color(0.17, 0.085, 0.06).lerp(Color(0.24, 0.025, 0.025), i / 6.0), lerpf(0.9, 0.2, i / 6.0))
				b.col.a = 0.2 if i < 3 else 0.0
				b.lathe_on(Vector3(0, 1.2 - i * 0.12, 0.1 + i * 1.0), Vector3.BACK, PackedVector2Array([Vector2(r1, 0.0), Vector2(r1 - 0.16, 0.5), Vector2(r1 - 0.24, 1.0)]), 22)
			b.raw(Color(0.02, 0.004, 0.004), 0.9)
			b.cyl(Vector3(0, 0.6, 6.9), Vector3(0, 0.6, 7.0), 1.3, 16)
			for i in 19:                                           # the arch: big wedges of stone, not one of them straight
				var a := lerpf(-0.42, PI + 0.42, i / 18.0)
				var key := i == 9
				b.raw(stone * r.randf_range(0.75, 1.15), 0.95)
				b.col.a = 0.8
				b.push_at(mid + Vector3(cos(a), sin(a), 0) * (2.78 if not key else 2.9), Basis(Vector3.BACK, a - PI * 0.5 + r.randf_range(-0.03, 0.03)))
				b.bbox(Vector3(0, 0, -0.1), Vector3(0.52 if not key else 0.66, 0.72 if not key else 1.0, 0.75 if not key else 0.95), 0.05)
				b.pop()
			b.raw(stone * 0.42, 1.0)                                # the wall round it: a dark back, and blocks on that
			b.col.a = 0.8
			for i in 20:                                           # (what's left of a square once the arch is cut out of it)
				var a0 := lerpf(-0.45, PI + 0.45, i / 20.0)
				var a1 := lerpf(-0.45, PI + 0.45, (i + 1) / 20.0)
				var o := func(a: float) -> Vector3:
					var k := minf(3.55 / maxf(absf(cos(a)), 0.001), (3.45 if sin(a) > 0.0 else 1.3) / maxf(absf(sin(a)), 0.001))
					return mid + Vector3(cos(a) * k, sin(a) * k, 0.2)
				b.quad(mid + Vector3(cos(a0) * 2.6, sin(a0) * 2.6, 0.2), mid + Vector3(cos(a1) * 2.6, sin(a1) * 2.6, 0.2), o.call(a1), o.call(a0), Vector3.FORWARD)
			for y in 10:
				for x in 11:
					var q := Vector3((x - 5) * 0.68 + (0.34 if y % 2 == 0 else 0.0), 0.22 + y * 0.45, 0.14)
					if absf(q.x) > 3.6 or Vector2(q.x - mid.x, q.y - mid.y).length() < 3.0 or (y > 8 and r.randf() < 0.4):
						continue
					b.raw(stone * r.randf_range(0.6, 1.05), 0.95)
					b.col.a = 0.8
					b.bbox(q + Vector3(0, 0, r.randf_range(-0.06, 0.06)), Vector3(0.67, 0.44, 0.6), 0.03)
			for x in 6:                                            # a row of flat stones on top, one missing
				if x == 4:
					continue
				b.raw(stone * r.randf_range(0.85, 1.15), 0.95)
				b.col.a = 0.8
				b.bbox(Vector3((x - 2.5) * 1.2, 4.78, 0.1), Vector3(1.14, 0.24, 0.85), 0.05)
			b.raw(Color(0.13, 0.075, 0.05), 0.7, 0.5)               # two old lamps on brackets
			for s: float in [-1.0, 1.0]:
				var l := Vector3(s * 1.5, 3.7, -0.62)
				b.cyl(l + Vector3(0, 0.5, 0.5), l + Vector3(0, 0.5, 0), 0.05, 6)
				b.cyl(l + Vector3(0, 0.5, 0), l + Vector3(0, 0.3, 0), 0.04, 6)
				b.cyl(l + Vector3(0, 0.3, 0), l + Vector3(0, 0.42, 0), 0.3, 8, true, 0.06)
				b.cyl(l + Vector3(0, -0.34, 0), l + Vector3(0, -0.27, 0), 0.2, 8)
				for j in 4:
					var a := TAU * (j + 0.5) / 4.0
					b.cyl(l + Vector3(cos(a) * 0.22, 0.3, sin(a) * 0.22), l + Vector3(cos(a) * 0.18, -0.3, sin(a) * 0.18), 0.022, 4)
			b.raw(Color(0.27, 0.18, 0.1), 0.95)                     # the sign's board, hanging a bit crooked
			b.col.a = 0.4
			b.push_at(Vector3(0, 4.42, -0.55), Basis(Vector3.BACK, 0.05))
			b.bbox(Vector3.ZERO, Vector3(2.3, 0.56, 0.08), 0.02)
			b.pop()
			for i in 26:                                           # ivy
				var x := r.randf_range(-3.4, 3.4)
				var y0 := 4.75
				var l := r.randf_range(0.5, 1.7) * (1.0 if absf(x) > 1.4 else 0.35)
				b.raw(Color(0.07, 0.12, 0.035) * r.randf_range(0.7, 1.3), 0.9)
				b.cyl(Vector3(x, y0, -0.32), Vector3(x + 0.1, y0 - l, -0.36), 0.025, 4, false, 0.01)
				for j in int(l * 7.0):
					b.sphere(Vector3(x + 0.1 * j / (l * 7.0) + r.randf_range(-0.12, 0.12), y0 - j / 7.0, -0.4 + r.randf_range(-0.05, 0.05)), 0.11, 5, 3, Vector3(1.1, 0.9, 0.35))
		"tooth":                                                   # one tooth, down its -Y
			_bone(b, 1.05)
			b.cyl(Vector3(0, 0.15, 0), Vector3(0, -0.45, 0), 0.17, 8, true, 0.12)
			b.cyl(Vector3(0, -0.45, 0), Vector3(0, -1.15, -0.1), 0.12, 8, false, 0.01)


# ---------------------------------------------------------------- moving
func _high(p: Vector3) -> float:
	return ground.call(p.x, p.z)


func _put(n: String, a: Vector3, c: Vector3, front: Vector3) -> void:
	ClockjawModel._aim(_b[n], a, c, front)
	if _down > 0.0:
		(_b[n] as Node3D).global_transform = _fall * (_b[n] as Node3D).global_transform


## st: speed, run (bool), swing (bool: it's hitting), special (bool), wind (bool: about to), down (bool), still (bool: a statue)
func show_at(pos: Vector3, yaw: float, st: Dictionary, delta: float) -> void:
	delta = maxf(delta, 0.0001)
	if _was == Vector3.INF or _was.distance_to(pos) > 10.0:
		_was = pos
		for f: Dictionary in _feet:
			f["at"] = Vector3.INF
	if st.get("still", false) and _down <= 0.0 and _t > 0.0:          # not a muscle
		_was = pos
		return
	_t += delta
	_vel = _vel.lerp((pos - _was) / delta * Vector3(1, 0, 1), clampf(delta * 9.0, 0.0, 1.0))
	_was = pos
	if st.get("swing", false) and _swing <= 0.0:
		_swing = 0.001
	if _swing > 0.0:
		_swing += delta / 0.55
		if _swing >= 1.0:
			_swing = 0.0
	_wind = move_toward(_wind, 1.0 if st.get("wind", false) else 0.0, delta * 2.5)
	if st.get("down", false):
		_down = minf(1.0, _down + delta / (0.7 if kind != "giant" else 1.3))
	elif kind == "giant":                         # (he gets up again)
		_down = maxf(0.0, _down - delta / 1.6)
	var f := Vector3(-sin(yaw), 0, -cos(yaw))
	var r := Vector3(cos(yaw), 0, -sin(yaw))
	if _down > 0.0:
		var b := Basis(f, 1.45 * _down * _down) if kind != "giant" else Basis(r, 1.42 * _down * _down)          # (the giant falls on his back)
		_fall = Transform3D(b, pos - b * pos + (Vector3(0, -0.6 * maxf(0.0, _down - 0.9), 0) if kind != "giant" else Vector3(0, 1.1, 0) * _down))
	_eyes.set_shader_parameter("power", (1.0 if kind != "worm" or st.get("special", false) else 0.0) * (1.0 - _down))
	if TWO.has(kind):
		_two(pos, f, r, st, delta)
	elif FOUR.has(kind):
		_four(pos, f, r, st, delta)
	elif kind == "longlegs":
		_eight(pos, f, r, st, delta)
	elif kind == "digger":
		_dig(pos, yaw, f, r, st, delta)
	else:
		_worm(pos, yaw, st, delta)


func _step(i: int, want: Vector3, far: float, time: float, lift: float, others: Array, delta: float) -> Vector3:
	var e: Dictionary = _feet[i]
	want.y = _high(want)
	if e["at"] == Vector3.INF:
		e["at"] = want
		e["k"] = 1.0
	if float(e["k"]) < 1.0:
		e["k"] = float(e["k"]) + delta / time
		if e["k"] >= 1.0:
			e["at"] = e["to"]
			stepped.emit(i, e["at"])
	elif (e["at"] as Vector3).distance_to(want) > far and others.all(func(o: int) -> bool: return float(_feet[o]["k"]) >= 0.8):
		e["from"] = e["at"]
		var to := want + _vel * time * 0.7
		to.y = _high(to)
		e["to"] = to
		e["k"] = 0.0
	if float(e["k"]) >= 1.0:
		return e["at"]
	return (e["from"] as Vector3).lerp(e["to"], e["k"]) + Vector3(0, sin(float(e["k"]) * PI) * lift, 0)


func _two(pos: Vector3, f: Vector3, r: Vector3, st: Dictionary, delta: float) -> void:
	var d: Dictionary = TWO[kind]
	var sp := _vel.length()
	var hot: bool = st.get("run", false)
	_phase = fmod(_phase + delta * (1.0 + sp * 1.7 / float(d["hip"])), TAU)
	var mv := clampf(sp / 2.0, 0.0, 1.0)
	var hip: float = d["hip"]
	var feet: Array = []
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		feet.append(_step(i, pos + r * s * (float(d["hips"]) + 0.03) + _vel * 0.12, 0.12 + sp * 0.09 * hip, clampf(0.4 - sp * 0.035, 0.15, 0.4), 0.16 * hip, [1 - i], delta))
	var stoop: float = float(d["stoop"]) + (0.38 if hot else 0.1) * mv + 0.25 * _wind
	var sw := sin(clampf(_swing, 0.0, 1.0) * PI)
	var spine := (Vector3.UP + f * (stoop + 0.35 * sw) + r * 0.05 * sin(_phase)).normalized()
	var hips := pos + Vector3(0, hip * (0.95 - 0.1 * mv - 0.06 * _wind) + 0.04 * hip * absf(sin(_phase)) * mv + 0.012 * sin(_t * 1.6), 0)
	if kind == "giant" or kind.begins_with("driver"):          # on the ground, leaning back, legs out in front
		_sit = move_toward(_sit, 1.0 if st.get("sit", false) else 0.0, delta * (0.8 if _t > 0.3 else 99.0))
		var e := _sit * _sit * (3.0 - 2.0 * _sit)
		var big := float(d["hip"]) / 0.93
		hips = hips.lerp(pos + Vector3(0, (0.13 + 0.006 * sin(_t * 2.2)) * big * (1.0 if big < 2.0 else 1.9), 0), e)
		spine = spine.slerp((Vector3.UP - f * 0.2 + r * 0.07).normalized(), e)
		for i in 2:
			var s := -1.0 if i == 0 else 1.0
			var out := pos + (f * (0.84 if i == 0 else 0.62) + r * s * (0.17 if big < 2.0 else 0.5)) * big
			out.y = _high(out) + 0.02 * big
			feet[i] = (feet[i] as Vector3).lerp(out, e)
	var chest := hips + spine * float(d["torso"])
	_put("torso", hips, hips - spine, f)
	var nod := 0.12 * sin(_t * 0.8) + 0.2 * sw
	var look := (f + r * (0.35 * sin(_t * 0.6) * (1.0 - mv) if not hot else 0.0)).normalized()
	if st.get("special", false) and kind in ["copycat", "bonehowl", "bigfoot"]:          # calling: head thrown back
		nod = -0.55 + 0.06 * sin(_t * 30.0)
	var jerk := 0.0                               # a twitch of the head, now and then
	if kind in ["copycat", "bonehowl", "watcher"] and sin(_t * 1.3) * sin(_t * 2.1 + 1.0) > 0.62:
		jerk = 0.3 * signf(sin(_t * 0.9)) + 0.12 * sin(_t * 43.0)
	var top := chest + (spine + Vector3.UP * 0.6).normalized() * float(d["neck"])
	if kind == "stranger":
		_open = move_toward(_open, 1.0 if st.get("wind", false) else 0.0, delta * 1.5)
		look = f
		nod = 0.05 * sin(_t * 0.8) - 0.22 * _open + 0.3 * sw
		top += r * 0.012 * sin(_t * 31.0) * _open
	_put("head", top, top - (Vector3.UP + look * nod + r * jerk).normalized(), look)
	if kind == "stranger":
		_face_open()
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		var lr := "L" if i == 0 else "R"
		var a := hips + r * s * float(d["hips"]) - Vector3(0, 0.02, 0)
		var j := ClockjawModel.ik(a, (feet[i] as Vector3) + Vector3(0, float(d["r"][0]) * 0.5, 0), d["thigh"], d["shin"], f + r * s * 0.12)
		_put("thigh" + lr, a, j[0], f)
		_put("shin" + lr, j[0], j[1], f)
		var sh := chest + r * s * float(d["wide"]) - spine * 0.03
		var l: float = float(d["upper"]) + float(d["fore"])
		var swing := sin(_phase + (0.0 if i == 0 else PI)) * mv
		var hand := sh + Vector3.DOWN * l * 0.9 + f * (0.12 + 0.4 * swing) * l + r * s * 0.12
		if kind.begins_with("zombie") and not hot:          # one arm half up, the other hanging
			hand = hand.lerp(sh + (f * 0.8 + Vector3.DOWN * (0.45 + 0.1 * sin(_t * 1.7 + i))) * l * 0.85, 0.75 if i == 0 else 0.25)
		if hot:                                    # reaching for you
			hand = sh + (f * 0.85 + Vector3.DOWN * (0.25 + 0.12 * sin(_t * 9.0 + i * 2.0)) + r * s * 0.18) * l * 0.88
		if _sit > 0.0:                             # one hand on the bad place, the other in the lap (or waving)
			var rest := (hips + f * 0.13 + Vector3(0, 0.17, 0) + r * 0.1) if i == 0 else (hips + f * 0.3 + r * 0.24 + Vector3(0, 0.03, 0))
			if kind == "giant":                        # both hands on the ground beside him
				rest = pos + r * s * 3.0 + f * 0.7 + Vector3(0, 0.45, 0)
			hand = hand.lerp(rest, _sit)
		if (kind == "stranger" or kind.begins_with("driver")) and i == 1 and st.get("special", false):          # "Over here!"
			hand = sh + (Vector3.UP * 0.86 + r * (0.32 + 0.34 * sin(_t * 8.5)) + f * 0.12) * l * 0.94
		if kind == "grey" and (st.get("wind", false) or st.get("special", false)) and i == 1:
			hand = sh + (f + Vector3.DOWN * 0.1) * l * 0.9
		if _wind > 0.0 and kind in ["bigfoot", "bonehowl"]:
			hand = hand.lerp(sh + (Vector3.UP * 0.75 + r * s * 0.7) * l * 0.9, _wind)
		if _swing > 0.0 and (i == 1 or big_arms()):
			var up := sh + (Vector3.UP * 0.8 + f * 0.4) * l * 0.9
			var low := sh + (f * 0.95 + Vector3.DOWN * 0.55) * l * 0.92
			hand = up.lerp(low, smoothstep(0.25, 0.55, _swing)) if _swing < 0.75 else low.lerp(hand, (_swing - 0.75) * 4.0)
		var k := ClockjawModel.ik(sh, hand, d["upper"], d["fore"], -f * 0.8 + r * s * 0.7 + Vector3.DOWN * 0.2)
		_put("upper" + lr, sh, k[0], f)
		_put("fore" + lr, k[0], k[1], f)
	if kind == "grey":
		_grey_things(pos, st, f, delta)


## Its face: two halves, on hinges by its ears.
func _face_open() -> void:
	var h: Transform3D = (_b["head"] as Node3D).global_transform
	var e := _open * _open * (3.0 - 2.0 * _open)
	var chew := 0.09 * sin(_t * 19.0) * e
	for s: float in [-1.0, 1.0]:
		var bs := Basis(Vector3.UP, -s * (1.75 * e + chew)).scaled(Vector3.ONE * (1.0 + 0.4 * e))
		(_b["faceL" if s < 0.0 else "faceR"] as Node3D).global_transform = h * Transform3D(bs, Vector3(s * 0.085, 0.13, 0.0))
	var lick := Basis(Vector3.UP, 0.35 * sin(_t * 5.0)) * Basis(Vector3.RIGHT, 0.2 * sin(_t * 7.3))
	(_b["tongue"] as Node3D).global_transform = h * Transform3D(lick.scaled(Vector3(1, 1, maxf(0.02, e))), Vector3(0, 0.1, -0.02))
	(_b["tongue"] as Node3D).visible = e > 0.03


func big_arms() -> bool:
	return kind in ["bigfoot", "giant"]


func _four(pos: Vector3, f: Vector3, r: Vector3, st: Dictionary, delta: float) -> void:
	var d: Dictionary = FOUR[kind]
	var sp := _vel.length()
	var stag := kind == "stag"
	_phase = fmod(_phase + delta * (1.0 + sp * (0.75 if stag else 2.2)), TAU)
	var mv := clampf(sp / 3.0, 0.0, 1.0)
	var half: float = float(d["long"]) * 0.5
	var feet: Array = []
	for i in 4:
		var s := -1.0 if i % 2 == 0 else 1.0
		var front := 1.0 if i < 2 else -1.0
		feet.append(_step(i, pos + r * s * float(d["wide"]) + f * front * half + _vel * 0.1, 0.14 + sp * 0.075 * (1.6 if stag else 1.0), clampf(0.34 - sp * 0.018, 0.12, 0.34), 0.5 if stag else 0.16, [[1, 2], [0, 3], [3, 0], [2, 1]][i], delta))
	var fy: float = ((feet[0] as Vector3).y + (feet[1] as Vector3).y) * 0.5
	var by: float = ((feet[2] as Vector3).y + (feet[3] as Vector3).y) * 0.5
	var h: float = float(d["high"]) * (0.92 + 0.05 * absf(sin(_phase)) * mv - 0.12 * _wind * (1.0 if stag else 0.4))
	var sw := sin(clampf(_swing, 0.0, 1.0) * PI)
	var mid := Vector3(pos.x, maxf((fy + by) * 0.5, pos.y - 0.4) + h, pos.z) + f * 0.45 * sw * (0.6 if stag else 1.0)
	var tilt := (f * float(d["long"]) + Vector3(0, clampf(fy - by, -1.0, 1.0) - 0.3 * _wind + 0.12 * sin(_phase) * mv, 0)).normalized()
	var body: Node3D = _b["body"]
	var side := tilt.cross(Vector3.UP).normalized()
	body.global_transform = Transform3D(Basis(side, side.cross(tilt), -tilt), mid)
	if _down > 0.0:
		body.global_transform = _fall * body.global_transform
	var up := side.cross(tilt)
	var charge: bool = st.get("special", false)
	var neck := mid + tilt * (1.62 if stag else 0.62) + up * ((0.95 if not charge else 0.45) - 0.35 * _wind if stag else 0.1)
	var hd := (f + Vector3.DOWN * ((0.15 + 0.75 * _wind + (0.6 if charge else 0.0)) if stag else 0.1 - 0.3 * sw) + r * 0.25 * sin(_t * 0.7) * (1.0 - mv)).normalized()
	_put("head", neck, neck - (up + hd * 0.1).normalized(), hd)
	for i in 4:
		var s := -1.0 if i % 2 == 0 else 1.0
		var front := 1.0 if i < 2 else -1.0
		var a := mid + side * s * float(d["wide"]) * (0.75 if stag else 0.45) + tilt * front * half * (0.95 if stag else 0.85) - up * (0.1 if stag else 0.02)
		var foot: Vector3 = feet[i]
		if i < 2 and _wind > 0.0 and stag and i == int(_t * 1.5) % 2:          # pawing the ground
			foot += Vector3(0, 0.35 * absf(sin(_t * 8.0)), 0) - f * 0.3 * sin(_t * 8.0)
		var pole: Vector3 = (Vector3.UP * 1.1 + r * s * 0.9) if d["spider"] else (f if i < 2 else -f)
		var j := ClockjawModel.ik(a, foot, d["l1"], d["l2"], pole)
		_put("up%d" % i, a, j[0], f)
		_put("low%d" % i, j[0], j[1], f)


func _eight(pos: Vector3, f: Vector3, r: Vector3, st: Dictionary, delta: float) -> void:
	var sp := _vel.length()
	_phase = fmod(_phase + delta * (0.7 + sp * 0.8), TAU)
	high = lerpf(high if high > 0.0 else 4.6, 8.4 if st.get("special", false) else 4.4 + 0.25 * sin(_phase), clampf(delta * 1.5, 0.0, 1.0))
	var sw := sin(clampf(_swing, 0.0, 1.0) * PI)
	var mid := pos + Vector3(0, high, 0) + r * 0.25 * sin(_phase) + f * (0.9 * sw)
	var body: Node3D = _b["body"]
	var tilt := (f + Vector3(0, -0.25 * sw + 0.06 * sin(_t * 1.3), 0)).normalized()
	var side := tilt.cross(Vector3.UP).normalized()
	body.global_transform = Transform3D(Basis(side, side.cross(tilt), -tilt), mid)
	if _down > 0.0:
		body.global_transform = _fall * body.global_transform
	for i in 8:
		var s := -1.0 if i % 2 == 0 else 1.0
		var row := i / 2
		var a := 0.55 + row * 0.62                  # angle from straight ahead
		var out := (f * cos(a) + r * s * sin(a)).normalized()
		var reach: float = 5.4 if not st.get("special", false) else 3.3
		var foot := _step(i, pos + out * reach + _vel * 0.2, 0.9 + sp * 0.12, clampf(0.55 - sp * 0.05, 0.25, 0.55), 1.7, [(i + 2) % 8, i ^ 1], delta)
		if sw > 0.0 and i == 0:                     # the front legs stab
			foot = foot.lerp(pos + f * 3.4 + Vector3(0, high - 3.4 if st.get("special", false) else 0.4, 0) - r * 0.3, sw)
		elif sw > 0.0 and i == 1:
			foot = foot.lerp(pos + f * 3.2 + Vector3(0, high - 2.4 if st.get("special", false) else 1.6, 0) + r * 0.4, sw)
		var root := mid + out * 0.55 + tilt * (0.5 - row * 0.2)
		var j := ClockjawModel.ik(root, foot, LEG1, LEG2, Vector3.UP * 1.5 + out * 0.7)
		_put("up%d" % i, root, j[0], f)
		_put("low%d" % i, j[0], j[1], f)


func _dig(pos: Vector3, yaw: float, f: Vector3, r: Vector3, st: Dictionary, delta: float) -> void:
	var under: bool = st.get("still_under", true)
	_out = move_toward(_out, 0.0 if under else 1.0, delta * (4.5 if not under else 1.8))
	var e := _out * _out * (3.0 - 2.0 * _out)
	var mound: Node3D = _b["mound"]
	var bulge := 0.55 + 0.75 * _wind + 0.12 * sin(_t * 23.0) * (1.0 if _vel.length() > 0.5 or _wind > 0.0 else 0.0)
	mound.global_transform = Transform3D(Basis(Vector3.UP, _t * 0.0 + yaw).scaled(Vector3(1.0 + 0.5 * e, bulge * (1.0 - 0.35 * e), 1.0 + 0.5 * e)), pos)
	_dirt.global_position = pos + Vector3(0, 0.1, 0)
	_dirt.emitting = (_vel.length() > 0.8 and under) or _wind > 0.0 or (_out > 0.02 and _out < 0.98)
	var sw := sin(clampf(_swing, 0.0, 1.0) * PI)
	var up := (Vector3.UP + f * (0.12 + 0.5 * sw) + r * 0.12 * sin(_t * 2.1)).normalized()
	var base := pos + Vector3(0, -2.9 * (1.0 - e) + 0.35, 0)
	for n: String in ["body", "clawL", "clawR"]:
		(_b[n] as Node3D).visible = _out > 0.02 and _down < 0.98
	_put("body", base, base - up, f)
	for s: float in [-1.0, 1.0]:
		var a := base + up * 0.85 + r * s * 0.5
		var hand := a + (r * s * 0.55 + f * (0.7 + 0.6 * sw) + Vector3.DOWN * (0.35 - 1.1 * (1.0 - sw) * float(_swing > 0.0) + 0.15 * sin(_t * 4.0 + s)))
		_put("clawL" if s < 0.0 else "clawR", a, hand, f)


func _worm(pos: Vector3, yaw: float, st: Dictionary, delta: float) -> void:
	_out = move_toward(_out, 1.0 if st.get("special", false) else 0.0, delta * (4.0 if st.get("special", false) else 1.4))
	var sink := -5.5 * _down
	var b := Basis(Vector3.UP, yaw)
	var up: Vector3 = Vector3.UP
	var breathe := 1.0 + 0.012 * sin(_t * 1.1)
	var base := pos + Vector3(0, sink, 0) + b * Vector3(0, 0, -0.9 * _out)
	(_b["tube"] as Node3D).global_transform = Transform3D(b.scaled(Vector3.ONE * breathe), base)
	for i in 14:                                   # its teeth lie flat (you don't see them) until it bites
		var a := TAU * i / 14.0
		var o := Vector3(cos(a) * 2.35, 1.2 + sin(a) * 2.35, 0.25)
		var fold := Vector3(cos(a) * 0.15, sin(a) * 0.15, 1.0)
		var bite := Vector3(-cos(a), -sin(a), -0.15)
		var to: Vector3 = fold.lerp(bite, _out).normalized()
		ClockjawModel._aim(_b["tooth%d" % i], base + b * o, base + b * (o + to), b * up)


## A grey's zapper, and the saucer hanging over the leader.
func _grey_things(pos: Vector3, st: Dictionary, f: Vector3, delta: float) -> void:
	if st.get("saucer", false) and _saucer == null:
		_saucer = _make_saucer()
		add_child(_saucer)
		_saucer.global_position = pos + Vector3(0, 60, 0)
	if _saucer:
		var want := pos + Vector3(3.0 * sin(_t * 0.4), 17.0 + 0.5 * sin(_t * 1.1), 3.0 * cos(_t * 0.33)) - f * 4.0
		if not st.get("saucer", false):
			want += Vector3(0, 120, 0)
		_saucer.global_position = _saucer.global_position.lerp(want, clampf(delta * 0.7, 0.0, 1.0))
		_saucer.rotation = Vector3(0.05 * sin(_t * 1.3), _t * 0.6, 0.05 * cos(_t * 1.1))


static func _make_saucer() -> Node3D:
	var n := Node3D.new()
	n.name = "Saucer"
	n.top_level = true
	var b := Kit.MM.MB.new()
	b.dirt = 0.0
	b.raw(Color(0.42, 0.44, 0.46), 0.22, 0.9)
	b.lathe(PackedVector2Array([Vector2(0, -0.5), Vector2(1.7, -0.45), Vector2(4.4, 0.0), Vector2(4.5, 0.12), Vector2(2.3, 0.6), Vector2(1.7, 0.72)]), 34)
	b.raw(Color(0.35, 0.7, 0.62), 0.08, 0.2, 0.12)
	b.lathe(PackedVector2Array([Vector2(1.7, 0.7), Vector2(1.5, 1.35), Vector2(0.85, 1.8), Vector2(0, 1.95)]), 26)
	for i in 14:
		var a := TAU * i / 14.0
		b.lamp(Color(0.4, 1.0, 0.7) if i % 2 == 0 else Color(1.0, 0.85, 0.4), 1.0)
		b.sphere(Vector3(cos(a) * 3.75, -0.12, sin(a) * 3.75), 0.17, 8, 5)
	b.lamp(Color(0.7, 1.0, 0.9), 1.0)
	b.cyl(Vector3(0, -0.5, 0), Vector3(0, -0.56, 0), 1.0, 22)
	var mi := MeshInstance3D.new()
	mi.mesh = b.commit("saucer")
	mi.mesh.surface_set_material(0, Kit.material())
	n.add_child(mi)
	var l := SpotLight3D.new()
	l.light_color = Color(0.6, 1.0, 0.85)
	l.light_energy = 14.0
	l.spot_range = 26.0
	l.spot_angle = 17.0
	l.light_volumetric_fog_energy = 5.0
	l.rotation.x = -PI * 0.5
	l.position.y = -0.7
	n.add_child(l)
	return n
