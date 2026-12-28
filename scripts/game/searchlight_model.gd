extends "res://scripts/game/clockjaw_model.gd"
## The Searchlight: an old army searchlight that walks on six long insect legs and drags its cable behind it (the designer's idea, 28 December
## 2026). Its lamp is its eye, with metal lids. Everything's held the way Clockjaw's is (`show_at`, `head_at`,
## `look`, `dark`), so the same brain can move it; the legs step three at a time, like a beetle's.

const LEG_A := 5.4                 # from the body up to the knee
const LEG_B := 7.2                 # and down to the ground
const TRIPOD := [0, 3, 4]          # these three step together, and then the other three (0 left front, 1 right front, 2 left middle...)
const BIG := 1.3                   # the body, against the legs
const EYE := 1.65                  # how high the lamp hangs in its fork
const LINKS := 17                  # the cable
const LINK := 0.8
const OLIVE := Color(0.19, 0.2, 0.105)
const SHELL := Color(0.06, 0.052, 0.045)

var _lid := 0.0                    # 0 = wide open, 1 = shut
var _bite := 0.0
var _rope := PackedVector3Array()
var _rope_was := PackedVector3Array()
var _cable: MultiMeshInstance3D
var _spill: OmniLight3D           # what falls on its own legs


func _ready() -> void:
	for i in 2:
		_feet.append({"at": Vector3.INF, "from": Vector3.ZERO, "to": Vector3.ZERO, "k": 1.0, "time": 0.6})
	_part("Hub", "Sl_hub")
	_part("Fork", "Sl_fork", _b["Hub"])
	_part("Head", "Sl_drum", _b["Fork"])
	(_b["Fork"] as Node3D).position = Vector3(0, 0.3, 0)
	(_b["Head"] as Node3D).position = Vector3(0, EYE, 0)
	for e: Array in [["LidT", "Sl_lid"], ["LidB", "Sl_lid"], ["JawL", "Sl_jaw"], ["JawR", "Sl_jaw"]]:
		_part(e[0], e[1], _b["Head"])
	(_b["LidB"] as Node3D).scale = Vector3(1, -1, 1)
	(_b["JawR"] as Node3D).scale = Vector3(-1, 1, 1)
	for i in 6:
		_part("Thigh%d" % i, "Sl_thigh")
		_part("Shin%d" % i, "Sl_shin")
		_part(_claw(i), "Sl_claw")
	_part("Plug", "Sl_plug")
	_make_lamp()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var b := Kit.MM.MB.new()
	b.dirt = 0.0
	b.raw(Color(0.028, 0.026, 0.026), 0.6)
	b.cyl(Vector3(0, 0.5, 0), Vector3(0, -0.5, 0), 0.075, 7)
	mm.mesh = b.commit("cable")
	mm.mesh.surface_set_material(0, Kit.creature_material())
	mm.instance_count = LINKS - 1
	_cable = MultiMeshInstance3D.new()
	_cable.name = "Cable"
	_cable.multimesh = mm
	_cable.top_level = true
	_cable.custom_aabb = AABB(Vector3(-22, -14, -22), Vector3(44, 28, 44))
	add_child(_cable)


static func _claw(i: int) -> String:
	return "HandR" if i == 1 else "Claw%d" % i          # (the right front one is the one that grabs: death.gd holds on to it)


func _make_lamp() -> void:
	_beam = SpotLight3D.new()
	_beam.light_color = Color(0.93, 0.96, 1.0)
	_beam.light_energy = 16.0
	_beam.spot_range = 62.0
	_beam.spot_angle = 17.0
	_beam.spot_attenuation = 0.7
	_beam.light_volumetric_fog_energy = 4.5
	_beam.shadow_enabled = Settings.shadows >= 1
	(_b["Head"] as Node3D).add_child(_beam)
	_beam.position = Vector3(0, 0, -1.75)
	_glass = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 0.5
	_glass.mesh = sm
	_glass_mat = StandardMaterial3D.new()
	_glass_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_glass.material_override = _glass_mat
	_glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_glass.rotation.x = PI * 0.5
	_glass.position = Vector3(0, 0, -0.52)
	(_b["Head"] as Node3D).add_child(_glass)
	_spill = OmniLight3D.new()
	_spill.omni_range = 11.0
	_spill.omni_attenuation = 1.3
	_spill.shadow_enabled = false
	_spill.light_volumetric_fog_energy = 0.6
	(_b["Head"] as Node3D).add_child(_spill)
	_spill.position = Vector3(0, 0.2, -2.3)


# ---------------------------------------------------------------- what it's made of
static func _paint(b, k := 1.0) -> void:
	_rust(b, OLIVE * k, 0.75, 0.25)


static func _shell(b, k := 1.0) -> void:
	b.raw(SHELL * k, 0.38, 0.15)
	b.col.a = 0.8


## The turntable, a bit of the trailer it stood on, and the generator behind it, swollen up like a beetle.
static func _mesh_sl_hub(b) -> void:
	_iron(b, 0.7)
	b.cyl(Vector3(0, 0.02, 0), Vector3(0, 0.3, 0), 1.0, 26)
	_gear(b, Vector3(0, 0.1, 0), Vector3.UP, 1.22, 0.14, 30)
	_paint(b, 0.8)
	b.cyl(Vector3(0, -0.5, 0), Vector3(0, 0.02, 0), 0.72, 18, true, 1.05)
	for s: float in [-1.0, 1.0]:                          # the trailer's frame
		_paint(b)
		b.box(Vector3(s * 0.62, -0.1, 1.05), Vector3(0.16, 0.24, 3.3))
		_iron(b, 0.5)
		for i in 6:
			b.sphere(Vector3(s * 0.71, -0.1, -0.35 + i * 0.52), 0.04, 6, 4)
		_paint(b, 0.7)                                       # and a wheel each side that never touches the ground any more
		var hub := Vector3(s * 1.12, -0.42, 1.5)
		var ring: Array = []
		for i in 19:
			var a := TAU * i / 18.0
			ring.append(hub + Vector3(0, cos(a), sin(a)) * 0.62)
		b.raw(Color(0.03, 0.028, 0.027), 0.9)
		_line(b, ring, 0.1)
		_rust(b, RUST * 0.8)
		for i in 7:
			var a := TAU * i / 7.0
			b.cyl(hub, hub + Vector3(0, cos(a), sin(a)) * 0.6, 0.03, 5)
		b.cyl(hub - Vector3(s * 0.5, 0, 0), hub + Vector3(s * 0.08, 0, 0), 0.09, 8)
	var last := 0.62
	for i in 7:                                           # the generator: ribs like an abdomen, each one overlapping the next
		var k := i / 6.0
		var r := 1.12 * sin(PI * clampf(0.24 + k * 0.7, 0.0, 1.0)) + 0.06
		var z := 1.25 + i * 0.44
		if i % 2 == 0:
			_paint(b, 1.05 - 0.3 * k)
		else:
			_shell(b, 1.5)
		b.lathe_on(Vector3(0, 0.28 - 0.1 * k, z), Vector3.BACK, PackedVector2Array([Vector2(last * 0.92, 0.0), Vector2(r * 1.04, 0.07), Vector2(r, 0.46), Vector2(r * 0.8, 0.5)]), 20)
		last = r
	_shell(b)
	b.sphere(Vector3(0, 0.16, 4.3), 0.42, 12, 8, Vector3(1, 0.9, 1.2))          # where the cable comes out
	_iron(b, 0.5)
	for s: float in [-1.0, 1.0]:                          # slits it breathes through
		for i in 4:
			b.push_at(Vector3(s * 0.98, 0.3, 1.75 + i * 0.42), Basis(Vector3.BACK, -s * 0.35))
			b.box(Vector3.ZERO, Vector3(0.12, 0.5, 0.07))
			b.pop()
	_rust(b, RUST * 0.7)                                   # an exhaust, still smoking black
	_line(b, [Vector3(0.45, 1.05, 2.0), Vector3(0.52, 1.75, 2.15), Vector3(0.5, 2.05, 2.6)], 0.11)
	b.raw(Color(0.3, 0.05, 0.03), 0.5)                     # a petrol can that's still strapped on
	b.bbox(Vector3(-0.48, 1.22, 2.05), Vector3(0.34, 0.5, 0.2), 0.04)
	_shell(b, 1.2)
	for i in 6:                                           # where the legs go in
		var a := _side(i)
		b.sphere(Vector3(a.x, -0.05, a.y) * 1.0, 0.36, 10, 7)
	b.raw(Color(0.03, 0.028, 0.028), 0.6)
	for i in 7:                                           # loose wires hanging from its belly
		var a := i * 0.95
		var p := Vector3(cos(a) * 0.55, -0.35, sin(a) * 0.55 + 0.5)
		_line(b, [p, p + Vector3(0.1 * sin(i * 2.0), -0.5, 0.15), p + Vector3(0.2 * sin(i * 3.1), -0.9 - 0.4 * absf(sin(i * 1.7)), 0.05)], 0.03, 0.012)


## Two arms that hold the lamp.
static func _mesh_sl_fork(b) -> void:
	_paint(b, 0.9)
	b.bbox(Vector3(0, 0.12, 0), Vector3(2.9, 0.26, 0.6), 0.05)
	for s: float in [-1.0, 1.0]:
		_paint(b)
		b.push_at(Vector3(s * 1.42, EYE * 0.52, 0.03), Basis.IDENTITY)
		b.bbox(Vector3.ZERO, Vector3(0.17, EYE * 1.05, 0.5), 0.05)
		b.pop()
		_iron(b, 0.8)
		b.cyl(Vector3(s * 1.2, EYE, 0), Vector3(s * 1.62, EYE, 0), 0.2, 14)
		_gear(b, Vector3(s * 1.56, EYE, 0), Vector3.RIGHT, 0.36, 0.1, 16)
		b.cyl(Vector3(s * 1.3, 0.2, 0.32), Vector3(s * 1.42, EYE * 0.8, 0.2), 0.05, 6)


## The lamp itself: a drum, ribs round its back, a rim full of bolts, wires over the glass like the facets of a fly's eye, and feelers.
static func _mesh_sl_drum(b) -> void:
	_paint(b)
	b.lathe_on(Vector3(0, 0, 0.8), Vector3.FORWARD, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.52, 0.03), Vector2(0.92, 0.24), Vector2(1.06, 0.6), Vector2(1.08, 1.32), Vector2(1.18, 1.36), Vector2(1.18, 1.54), Vector2(1.04, 1.54), Vector2(1.0, 1.28)]), 30)
	_iron(b, 0.6)
	for z: float in [0.42, 0.2, -0.05]:
		b.lathe_on(Vector3(0, 0, z), Vector3.FORWARD, PackedVector2Array([Vector2(1.02, 0.0), Vector2(1.13, 0.02), Vector2(1.13, 0.07), Vector2(1.02, 0.09)]), 26)
	for i in 18:
		var a := TAU * i / 18.0
		b.sphere(Vector3(cos(a) * 1.11, sin(a) * 1.11, -0.76), 0.05, 6, 4)
	_rust(b, RUST * 0.8)                                   # its chimney
	b.bbox(Vector3(0, 1.16, 0.28), Vector3(0.5, 0.34, 0.6), 0.04)
	for i in 3:
		b.cyl(Vector3(-0.14 + i * 0.14, 1.3, 0.28), Vector3(-0.14 + i * 0.14, 1.5, 0.3), 0.05, 7)
	b.raw(Color(0.02, 0.02, 0.022), 0.5, 0.4)              # the facets
	var h := 0.27
	for x in range(-4, 5):
		for y in range(-4, 5):
			var c := Vector2(x * h * 1.5, (y + (0.5 if x % 2 != 0 else 0.0)) * h * 1.732)
			if c.length() > 0.98:
				continue
			for e in 3:
				var p := c + Vector2.from_angle(e * PI / 3.0) * h
				var q := c + Vector2.from_angle((e + 1) * PI / 3.0) * h
				if p.length() < 1.02 and q.length() < 1.02:
					b.cyl(Vector3(p.x, p.y, -0.79 + 0.18 * p.length_squared()), Vector3(q.x, q.y, -0.79 + 0.18 * q.length_squared()), 0.015, 4, false)
	_shell(b, 1.3)
	for s: float in [-1.0, 1.0]:                          # feelers: two whip aerials
		_line(b, [Vector3(s * 0.4, 1.05, -0.45), Vector3(s * 0.75, 1.9, -0.75), Vector3(s * 1.15, 2.5, -0.5), Vector3(s * 1.5, 2.75, 0.1), Vector3(s * 1.7, 2.7, 0.75)], 0.045, 0.008)
	b.raw(Color(0.5, 0.48, 0.42), 0.5)                     # a row of little teeth under the glass
	for i in 11:
		var a := -PI * 0.5 + (i - 5) * 0.13
		var o := Vector3(cos(a), sin(a), 0)
		b.cyl(o * 1.12 + Vector3(0, 0, -0.72), o * 0.96 + Vector3(0, 0, -1.02), 0.055, 5, false, 0.005)


## A lid: half a metal eyelid, from the middle of the eye upwards.
static func _mesh_sl_lid(b) -> void:
	var at := func(u: float, v: float) -> Vector3:          # u across, v up from the middle
		var a := lerpf(-0.86, 0.86, u)
		var e := v * 1.02
		return Vector3(sin(a) * cos(e * 0.35), sin(e), -cos(a) * cos(e)) * 1.5
	for i in 10:
		for j in 5:
			_paint(b, 0.75 + 0.12 * (j % 2))
			b.quad(at.call(i / 10.0, j / 5.0), at.call((i + 1) / 10.0, j / 5.0), at.call((i + 1) / 10.0, (j + 1) / 5.0), at.call(i / 10.0, (j + 1) / 5.0), Vector3(0, 0.3, -1))
	_iron(b, 0.6)
	var rim: Array = []
	for i in 11:
		rim.append(at.call(i / 10.0, 0.0))
	_line(b, rim, 0.05)
	_shell(b, 1.2)
	for i in 6:                                           # lashes
		var p: Vector3 = at.call(0.12 + i * 0.152, 0.02)
		b.cyl(p, p * 1.16 + Vector3(0, -0.1, 0), 0.026, 4, false, 0.004)


## One side of its jaws (left): a curved tusk with a saw's edge.
static func _mesh_sl_jaw(b) -> void:
	_shell(b, 1.5)
	b.sphere(Vector3.ZERO, 0.2, 9, 6)
	var pts := [Vector3.ZERO, Vector3(-0.28, -0.28, -0.35), Vector3(-0.34, -0.42, -0.85), Vector3(-0.12, -0.42, -1.25), Vector3(0.24, -0.34, -1.42)]
	_line(b, pts, 0.15, 0.03)
	b.raw(Color(0.55, 0.52, 0.44), 0.45)
	for i in 5:
		var p: Vector3 = (pts[2] as Vector3).lerp(pts[3], i / 5.0) if i < 3 else (pts[3] as Vector3).lerp(pts[4], (i - 3) / 2.0)
		b.cyl(p, p + Vector3(0.24, 0.05, 0.0), 0.045, 5, false, 0.005)


## From the body up to the knee: army plates, one over the other, and spines along the back.
static func _mesh_sl_thigh(b) -> void:
	_shell(b, 1.3)
	b.sphere(Vector3.ZERO, 0.3, 10, 7)
	b.cyl(Vector3.ZERO, Vector3(0, -LEG_A, 0), 0.17, 9, false, 0.12)
	for i in 6:
		var y0 := -LEG_A * (0.07 + 0.145 * i)
		var r := lerpf(0.33, 0.2, i / 5.0)
		_paint(b, 0.8 + 0.3 * absf(sin(i * 1.9)))
		b.cyl(Vector3(0, y0, 0), Vector3(0, y0 - LEG_A * 0.155, 0), r, 10, true, r * 0.78)
		_iron(b, 0.5)
		for j in 4:
			var a := TAU * j / 4.0 + i
			b.sphere(Vector3(cos(a) * r * 0.98, y0 - 0.07, sin(a) * r * 0.98), 0.035, 5, 4)
		_shell(b, 1.4)
		b.cyl(Vector3(0, y0 - 0.3, r * 0.7), Vector3(0, y0 - 0.62, r * 0.7 + 0.42), 0.055, 5, false, 0.004)
	_shell(b, 1.4)
	b.sphere(Vector3(0, -LEG_A, 0), 0.24, 10, 7)
	b.raw(Color(0.03, 0.028, 0.028), 0.6)
	_line(b, [Vector3(0.25, -0.2, 0.1), Vector3(0.44, -LEG_A * 0.3, 0.16), Vector3(0.38, -LEG_A * 0.7, 0.14), Vector3(0.16, -LEG_A, 0.1)], 0.035)


## From the knee down: black shell, thin, bowed a little, with bristles.
static func _mesh_sl_shin(b) -> void:
	var pts: Array = []
	for i in 10:
		var k := i / 9.0
		pts.append(Vector3(0, -LEG_B * k, 0.42 * sin(PI * k)))
	_shell(b, 1.2)
	_line(b, pts, 0.17, 0.065)
	for i in 5:
		_shell(b, 1.8)
		b.sphere(pts[1 + i * 2] if i < 4 else pts[9], lerpf(0.2, 0.1, i / 4.0), 8, 5)
	for i in 15:
		var k := 0.1 + i * 0.058
		var a := i * 2.1
		var p := Vector3(0, -LEG_B * k, 0.42 * sin(PI * k))
		_shell(b, 1.1)
		b.cyl(p, p + Vector3(cos(a) * 0.3, -0.34, sin(a) * 0.3 + 0.1), 0.03, 4, false, 0.003)


## Its foot: a round plate from an army tripod, with a spike and two hooks grown through it.
static func _mesh_sl_claw(b) -> void:
	_iron(b, 0.7)
	b.cyl(Vector3(0, -0.3, 0), Vector3(0, -0.4, 0), 0.4, 14)
	_shell(b, 1.4)
	b.cyl(Vector3(0, 0.1, 0), Vector3(0, -0.34, 0), 0.1, 8, false, 0.16)
	b.cyl(Vector3(0, -0.36, 0), Vector3(0, -0.75, 0), 0.09, 6, false, 0.004)
	for s: float in [-1.0, 1.0]:
		_line(b, [Vector3(s * 0.2, -0.3, -0.2), Vector3(s * 0.34, -0.26, -0.55), Vector3(s * 0.26, -0.5, -0.82)], 0.08, 0.008)


static func _mesh_sl_plug(b) -> void:
	b.raw(Color(0.05, 0.045, 0.045), 0.6)
	b.cyl(Vector3(0, 0.1, 0), Vector3(0, -0.35, 0), 0.17, 12)
	b.cyl(Vector3(0, -0.35, 0), Vector3(0, -0.45, 0), 0.23, 12)
	b.raw(BRASS, 0.35, 0.8)
	for i in 3:
		var a := TAU * i / 3.0
		b.cyl(Vector3(cos(a) * 0.1, -0.45, sin(a) * 0.1), Vector3(cos(a) * 0.1, -0.72, sin(a) * 0.1), 0.03, 6)


# ---------------------------------------------------------------- moving
## Which way a leg goes out from the body: x to the right, y backwards.
static func _side(i: int) -> Vector2:
	var a: float = [0.62, 1.52, 2.4][i / 2]
	return Vector2(sin(a) * (-1.0 if i % 2 == 0 else 1.0), -cos(a))


func show_at(pos: Vector3, yaw: float, st: Dictionary, delta: float) -> void:
	_t += delta
	delta = maxf(delta, 0.0001)
	if _was == Vector3.INF or _was.distance_to(pos) > 12.0:
		_was = pos
		_rope.clear()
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
	_phase = fmod(_phase + delta * (0.6 + speed * 0.8), TAU)
	var calling: bool = st.get("call", false)
	var crush: float = st.get("crush", 0.0)
	var attack: float = st.get("attack", 0.0)
	# the feet, three at a time
	var low := 0.0
	for i in 6:
		var o := _side(i)
		var out := r * o.x - f * o.y
		_step6(i, pos + out * lerpf(4.7, 6.2, c) + _vel * lerpf(0.42, 0.2, c), c, speed, delta)
		low += _at(i).y / 6.0
	# the body hangs between them
	var high := lerpf(7.3 + 0.16 * sin(_t * 0.9), 3.5 + 0.14 * sin(_phase * 2.0), c) + (0.9 if calling else 0.0) * (1.0 - c * 0.5)
	var hub := Vector3(pos.x, low + high, pos.z) + r * 0.16 * sin(_phase) - f * 0.5 * sin(clampf(attack, 0.0, 1.0) * PI)
	var up := (Vector3.UP + f * (0.05 + 0.1 * c) + r * 0.035 * sin(_phase) - f * (0.2 if calling else 0.0)).normalized()
	_aim(_b["Hub"], hub, hub - up, f)
	(_b["Hub"] as Node3D).scale = Vector3.ONE * BIG
	# the eye: it swings from side to side, blinks, and shuts when it's been shot out
	_look = lerpf(_look, look, clampf(delta * 6.0, 0.0, 1.0))
	var shake := 0.05 * sin(_t * 61.0) if calling else 0.0
	(_b["Fork"] as Node3D).rotation.y = _look + shake
	(_b["Head"] as Node3D).rotation.x = lerpf(-0.3, -0.16, c) + shake * 0.7 + (0.22 if calling else 0.0)
	var blink := 1.0 if fmod(_t, 5.3) < 0.13 else 0.0
	_lid = lerpf(_lid, 1.0 if dark else (blink if c < 0.5 else 0.0), clampf(delta * (22.0 if blink > 0.0 or _lid > 0.5 else 9.0), 0.0, 1.0))
	(_b["LidT"] as Node3D).rotation.x = (1.0 - _lid) * 1.15
	(_b["LidB"] as Node3D).rotation.x = -(1.0 - _lid) * 1.15
	_bite = lerpf(_bite, 1.0 if calling or attack > 0.0 else (0.35 + 0.35 * sin(_t * 9.0) if c > 0.4 else 0.1 + 0.08 * sin(_t * 1.6)), clampf(delta * 9.0, 0.0, 1.0))
	for s: float in [-1.0, 1.0]:
		var j: Node3D = _b["JawL" if s < 0.0 else "JawR"]
		j.position = Vector3(s * 0.62, -1.02, -0.55)
		j.rotation = Vector3(0.1 - 0.3 * _bite, -s * 0.5 * _bite, 0)
	var on := (1.0 if sin(_t * 47.0) * sin(_t * 5.3) < 0.93 else 0.3) * clampf(1.0 - _lid * 1.3, 0.0, 1.0)
	_beam.light_energy = move_toward(_beam.light_energy, lerpf(16.0, 22.0, crawl) * on, delta * 140.0)
	_beam.light_color = Color(0.93, 0.96, 1.0).lerp(Color(1.0, 0.45, 0.3), crawl * 0.8)
	_beam.visible = _beam.light_energy > 0.1
	_spill.light_energy = _beam.light_energy * 0.085
	_spill.light_color = _beam.light_color
	_spill.visible = _beam.visible
	_glass_mat.albedo_color = Color(0.93, 0.96, 1.0).lerp(Color(1.0, 0.5, 0.35), crawl * 0.8) * (0.04 + _beam.light_energy * 0.085)
	head_at = (_b["Head"] as Node3D).global_position
	# the legs
	for i in 6:
		var o := _side(i)
		var out := r * o.x - f * o.y
		var a := hub + out * BIG - up * 0.05
		var foot := _at(i) + Vector3(0, 0.4, 0)
		var grab := 0.0
		if i == 1 and crush > 0.0:                       # up it goes, over the roof, and down
			var cat: Vector3 = st["crush_at"]
			var k := clampf(crush / 0.62, 0.0, 1.0)
			var over := cat + Vector3(0, 7.0, 0)
			foot = foot.lerp(over, k * k * (3.0 - 2.0 * k)) if crush < 0.62 else over.lerp(cat + Vector3(0, 0.6, 0), pow(clampf((crush - 0.62) / 0.13, 0.0, 1.0), 2.0))
		elif i == 1 and attack > 0.0:
			grab = sin(clampf(attack * 1.15, 0.0, 1.0) * PI)
			foot = foot.lerp((st["attack_at"] as Vector3) + Vector3(0, 0.6, 0), grab)
		var j := ik(a, foot, LEG_A, LEG_B, Vector3.UP * 1.6 + out * 0.55)
		_aim(_b["Thigh%d" % i], a, j[0], out)
		_aim(_b["Shin%d" % i], j[0], j[1], -out)
		_aim(_b[_claw(i)], j[1], j[1] + Vector3.DOWN.slerp(((j[1] - j[0]) as Vector3).normalized(), maxf(grab, 0.25)), out)
	_drag_cable((_b["Hub"] as Node3D).global_transform * Vector3(0, 0.12, 4.75), -f, delta)


## The cable: a chain that hangs from its back end and is pulled along over the ground.
func _drag_cable(from: Vector3, back: Vector3, delta: float) -> void:
	if _rope.is_empty():
		for i in LINKS:
			var p := from + back * LINK * i * 0.8
			p.y = maxf(from.y - LINK * i, _high(p) + 0.08)
			_rope.append(p)
		_rope_was = _rope.duplicate()
	var dt := minf(delta, 0.033)
	for i in range(1, LINKS):
		var p := _rope[i]
		var g := _high(p) + 0.08
		var lies := p.y <= g + 0.05
		_rope[i] = p + (p - _rope_was[i]) * (0.55 if lies else 0.985) + Vector3(0, -9.8 * dt * dt, 0)
		_rope_was[i] = p
	for k in 5:
		_rope[0] = from
		for i in LINKS - 1:
			var d := _rope[i + 1] - _rope[i]
			var l := maxf(d.length(), 0.001)
			var fix := d * ((l - LINK) / l)
			if i == 0:
				_rope[1] -= fix
			else:
				_rope[i] += fix * 0.5
				_rope[i + 1] -= fix * 0.5
	for i in range(1, LINKS):
		_rope[i].y = maxf(_rope[i].y, _high(_rope[i]) + 0.08)
	_cable.global_transform = Transform3D(Basis.IDENTITY, from)
	for i in LINKS - 1:
		var a := _rope[i]
		var d := _rope[i + 1] - a
		var y := -d.normalized() if d.length() > 0.001 else Vector3.UP
		var x := y.cross(Vector3.RIGHT if absf(y.x) < 0.9 else Vector3.BACK).normalized()
		_cable.multimesh.set_instance_transform(i, Transform3D(Basis(x, y * (d.length() + 0.05), x.cross(y)), a + d * 0.5 - from))
	_aim(_b["Plug"], _rope[LINKS - 1], _rope[LINKS - 1] * 2.0 - _rope[LINKS - 2], Vector3.UP + back * 0.1)


func _at(i: int) -> Vector3:
	var f: Dictionary = _feet[i]
	var k: float = f["k"]
	if k >= 1.0:
		return f["at"]
	var e := k * k * (3.0 - 2.0 * k)
	return (f["from"] as Vector3).lerp(f["to"], e) + Vector3(0, sin(k * PI) * lerpf(1.7, 1.0, crawl), 0)


func _step6(i: int, want: Vector3, c: float, speed: float, delta: float) -> void:
	var f: Dictionary = _feet[i]
	if f["at"] == Vector3.INF:
		f["at"] = Vector3(want.x, _high(want), want.z)
		f["k"] = 1.0
	if f["k"] < 1.0:
		f["k"] = f["k"] + delta / f["time"]
		if f["k"] >= 1.0:
			f["at"] = f["to"]
			stepped.emit(i, f["at"])
			if i in [0, 1]:                      # (one thud for each three)
				stomp.emit(f["at"], 0.5)
		return
	for o in 6:                                  # the other three have to be down, or nearly
		if (o in TRIPOD) != (i in TRIPOD) and float(_feet[o]["k"]) < lerpf(1.0, 0.7, c):
			return
	if Vector2(want.x - f["at"].x, want.z - f["at"].z).length() > lerpf(0.7 + speed * 0.3, 1.2, c):
		f["from"] = f["at"]
		f["time"] = lerpf(clampf(0.85 - speed * 0.07, 0.4, 0.85), 0.2, c)
		var to := want + _vel * float(f["time"]) * 0.8
		if keep_off.is_valid():
			to = keep_off.call(to)
		to.y = _high(to)
		f["to"] = to
		f["k"] = 0.0
