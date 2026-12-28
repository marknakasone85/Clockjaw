extends RefCounted
## The places in the forest that people have left: camps, cabins, a radio mast, wrecked cars. Also the look of a heap
## of scrap.

const GD := preload("res://scripts/data/game_data.gd")
const Kit := preload("res://scripts/game/kit.gd")
const Props := preload("res://scripts/game/props.gd")
const CarModels := preload("res://scripts/game/car_models.gd")
const WOOD := Color(0.36, 0.26, 0.17)
const OLD := Color(0.27, 0.23, 0.18)

static var _scrap: Array = []


static func build_all(w: Node3D) -> void:
	for p: Dictionary in w.places:
		var at := Vector3(p["pos"].x, w.ground(p["pos"].x, p["pos"].y), p["pos"].y)
		match p["kind"]:
			"camp": _camp(w, at, p)
			"cabin": _cabin(w, at, p)
			"mast": _mast(w, at, p)
			"wreck": _wreck(w, at, p)


static func _far(k: Kit, dist := 110.0) -> void:
	k.done().visibility_range_end = dist


static func _camp(w: Node3D, at: Vector3, p: Dictionary) -> void:
	var k := Kit.new(w, "Camp", at, p["yaw"])
	k.b.dirt_top = 0.9
	var cloth: Array = [Color(0.42, 0.24, 0.1), Color(0.2, 0.27, 0.16), Color(0.22, 0.25, 0.33)]
	for i in 3:
		var a := TAU * i / 3.0 + 0.5
		var o := Vector3(cos(a) * 4.8, 0, sin(a) * 4.8)
		_tent(k, o, atan2(-o.x, -o.z) + PI, cloth[i], i == int(p["pos"].x) % 3)
	# the fire: a ring of stones, burnt logs, and logs to sit on
	k.mat(Color(0.33, 0.32, 0.3), "concrete", 0.95)
	for i in 9:
		var a := TAU * i / 9.0
		k.b.sphere(Vector3(cos(a) * 0.62, 0.06, sin(a) * 0.62), 0.15, 7, 4, Vector3(1.1, 0.75, 0.9))
	k.mat(Color(0.03, 0.027, 0.025), "plain", 1.0)
	k.b.cyl(Vector3(0, 0.005, 0), Vector3(0, 0.03, 0), 0.52, 12)
	for i in 4:
		var a := i * 0.85
		k.b.cyl(Vector3(cos(a), 0.05, sin(a)) * 0.42, Vector3(-cos(a) * 0.36, 0.2, -sin(a) * 0.36), 0.05, 6)
	k.mat(OLD, "planks", 0.95)
	for i in 2:
		var a := i * 2.4 + 1.6
		var o := Vector3(cos(a) * 1.75, 0.2, sin(a) * 1.75)
		var d := Vector3(-sin(a), 0, cos(a)) * 0.85
		k.b.cyl(o - d, o + d, 0.2, 9)
		k.collide(o, Vector3(0.4, 0.4, 1.7), Basis(Vector3.UP, atan2(d.x, d.z)))
	_crate(k, Vector3(2.7, 0, -1.7), 0.4)
	_crate(k, Vector3(3.0, 0, -0.9), 1.1)
	# claw marks of whatever came: a tent pole snapped, bags thrown about
	k.mat(Color(0.3, 0.12, 0.09), "plain", 0.9)
	k.b.sphere(Vector3(-2.2, 0.14, 1.6), 0.25, 9, 5, Vector3(1.5, 0.6, 0.8))
	k.mat(Color(0.14, 0.2, 0.25), "plain", 0.9)
	k.b.sphere(Vector3(-1.5, 0.12, 2.6), 0.24, 9, 5, Vector3(0.8, 0.55, 1.5))
	_far(k)


static func _tent(k: Kit, o: Vector3, yaw: float, c: Color, torn: bool) -> void:
	var b := Basis(Vector3.UP, yaw)
	k.b.push_at(o, b)
	k.mat(c, "plain", 0.95)
	var h := 1.35 if not torn else 0.75
	var sag := 0.0 if not torn else 0.3
	for s: float in [-1.0, 1.0]:
		var a := Vector3(s * 1.05, 0.0, -1.3)
		var d := Vector3(s * 1.05, 0.0, 1.3)
		var t0 := Vector3(sag * 0.5, h, -1.25)
		var m := Vector3(sag, h * (0.9 - sag), 0.0)
		var t1 := Vector3(-sag, h * (1.0 - sag), 1.25)
		var q := Vector3(s * 1.02, 0.0, 0.0)
		for f: Array in [[a, q, m, t0], [q, d, t1, m]]:
			k.b.quad(f[0], f[1], f[2], f[3], Vector3(s, 0.6, 0))
			k.b.quad(f[0] * 0.985, f[1] * 0.985, f[2] * 0.985, f[3] * 0.985, Vector3(-s, -0.6, 0))
	k.b.tri(Vector3(-1.05, 0, -1.3), Vector3(1.05, 0, -1.3), Vector3(sag * 0.5, h, -1.25), Vector3(0, 0, -1))
	if not torn:
		k.b.tri(Vector3(-1.05, 0, 1.3), Vector3(-0.3, 0, 1.45), Vector3(-sag, h, 1.25), Vector3(0, 0, 1))
	k.mat(Color(0.2, 0.2, 0.2), "plain", 0.6, 0.4)
	k.b.cyl(Vector3(0, 0, 1.28), Vector3(-sag, h, 1.28), 0.02, 6)
	k.b.pop()
	k.collide(o + b * Vector3(0, h * 0.4, -0.1), Vector3(1.2, h * 0.8, 2.3), b)


static func _crate(k: Kit, o: Vector3, yaw: float) -> void:
	var b := Basis(Vector3.UP, yaw)
	k.mat(WOOD, "planks", 0.9)
	k.solid(o + Vector3(0, 0.32, 0), Vector3(0.7, 0.62, 0.55), b)
	k.mat(OLD, "plain", 0.9)
	for y: float in [0.08, 0.58]:
		k.look(o + Vector3(0, y, 0), Vector3(0.74, 0.06, 0.59), b)


## Half fallen down: gaps in the walls, no door, and most of the roof on the floor.
static func _cabin(w: Node3D, at: Vector3, p: Dictionary) -> void:
	var k := Kit.new(w, "Cabin", at, p["yaw"])
	k.mat(OLD, "planks", 0.95)
	k.solid(Vector3(0, -0.24, 0), Vector3(6.4, 0.7, 5.0))
	k.mat(Color(0.3, 0.25, 0.19), "siding", 0.95)
	var f := 0.11
	k.wall(Vector2(-3.1, 2.4), Vector2(3.1, 2.4), f, f + 2.4, 0.14, [[1.0, 2.2, f, 2.2], [3.6, 4.7, 1.0, 1.9]])
	k.wall(Vector2(-3.1, -2.4), Vector2(3.1, -2.4), f, f + 2.4, 0.14, [[1.6, 2.8, 1.0, 1.9], [4.4, 6.2, 0.9, 9.0]])
	k.wall(Vector2(-3.1, -2.4), Vector2(-3.1, 2.4), f, f + 2.4, 0.14, [[1.9, 3.0, 1.0, 1.9]])
	k.wall(Vector2(3.1, -2.4), Vector2(3.1, 2.4), f, f + 2.4, 0.14, [[0.0, 1.7, 0.7, 9.0]])
	k.mat(Color(0.2, 0.19, 0.17), "metal", 0.8, 0.3)
	k.solid(Vector3(-1.5, 2.95, 1.25), Vector3(3.7, 0.06, 2.9), Basis(Vector3.RIGHT, 0.42))
	k.solid(Vector3(-1.9, 2.95, -1.25), Vector3(2.9, 0.06, 2.9), Basis(Vector3.RIGHT, -0.42))
	k.look(Vector3(1.6, 1.0, -0.9), Vector3(2.6, 0.06, 2.4), Basis(Vector3.BACK, -0.75) * Basis(Vector3.RIGHT, 0.2))
	k.collide(Vector3(1.6, 1.0, -0.9), Vector3(2.4, 0.1, 2.2), Basis(Vector3.BACK, -0.75) * Basis(Vector3.RIGHT, 0.2))
	k.mat(OLD, "planks", 0.95)
	for x: float in [-3.0, -0.2]:
		k.look(Vector3(x, 3.5, 0), Vector3(0.1, 0.14, 0.4))
	k.look(Vector3(-1.6, 3.52, 0), Vector3(3.2, 0.12, 0.12))
	k.solid(Vector3(-2.4, 0.5, -1.7), Vector3(1.1, 0.75, 0.6))              # a table
	k.mat(Color(0.32, 0.3, 0.28), "metal", 0.6, 0.4)
	k.solid(Vector3(2.5, 0.6, 1.8), Vector3(0.6, 1.0, 0.6))                 # a stove
	k.b.cyl(Vector3(2.5, 1.1, 1.8), Vector3(2.5, 3.4, 1.8), 0.08, 9)
	# the step up
	k.mat(OLD, "planks", 0.95)
	k.solid(Vector3(-1.5, -0.08, 3.0), Vector3(1.4, 0.06, 1.3), Basis(Vector3.RIGHT, 0.2))
	_far(k)


## A steel mast with dead radio dishes on it, and a red light that still blinks.
static func _mast(w: Node3D, at: Vector3, p: Dictionary) -> void:
	var k := Kit.new(w, "Mast", at, p["yaw"])
	k.b.dirt_top = 2.0
	k.mat(Color(0.42, 0.42, 0.4), "concrete", 0.95)
	k.solid(Vector3(0, 0.1, 0), Vector3(3.4, 0.5, 3.4))
	k.mat(Color(0.36, 0.2, 0.13), "plain", 0.8, 0.4)
	var tall := 27.0
	for i in 4:
		var c := Vector3([-1, 1, 1, -1][i], 0, [-1, -1, 1, 1][i])
		k.b.cyl(c * 1.2, Vector3(c.x * 0.22, tall, c.z * 0.22), 0.07, 6)
		k.collide(c * 1.1 + Vector3(0, 1.4, 0), Vector3(0.2, 2.6, 0.2))
	for j in 13:
		var y0 := j * tall / 13.0
		var y1 := (j + 1) * tall / 13.0
		var r0 := lerpf(1.2, 0.22, y0 / tall)
		var r1 := lerpf(1.2, 0.22, y1 / tall)
		for i in 4:
			var c0 := Vector3([-1, 1, 1, -1][i], 0, [-1, -1, 1, 1][i])
			var c1 := Vector3([-1, 1, 1, -1][(i + 1) % 4], 0, [-1, -1, 1, 1][(i + 1) % 4])
			k.b.cyl(c0 * r0 + Vector3(0, y0, 0), c1 * r1 + Vector3(0, y1, 0), 0.03, 4, false)
			k.b.cyl(c0 * r1 + Vector3(0, y1, 0), c1 * r1 + Vector3(0, y1, 0), 0.03, 4, false)
	k.mat(Color(0.45, 0.44, 0.38), "plain", 0.7, 0.3)
	for e: Array in [[14.0, 0.4], [14.6, 2.6], [15.2, 4.4]]:
		var d := Vector3(cos(e[1]), 0, sin(e[1]))
		k.b.lathe_on(Vector3(0, e[0], 0) + d * 0.7, d, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.3, 0.05), Vector2(0.62, 0.22), Vector2(0.72, 0.34), Vector2(0.7, 0.36), Vector2(0.3, 0.12), Vector2(0.05, 0.1), Vector2(0.04, 0.5), Vector2(0.0, 0.52)]), 16)
	k.mat(Color(0.4, 0.42, 0.36), "metal", 0.7, 0.4)
	k.solid(Vector3(2.4, 0.9, 0.4), Vector3(0.8, 1.7, 1.2))
	_far(k, 220.0)
	var l := OmniLight3D.new()
	l.name = "Blink"
	l.light_color = Color(1.0, 0.1, 0.06)
	l.light_energy = 4.0
	l.omni_range = 14.0
	l.position = Vector3(0, tall + 0.3, 0)
	k.root.add_child(l)
	var tw := l.create_tween().set_loops()
	tw.tween_property(l, "light_energy", 5.0, 0.15)
	tw.tween_interval(0.5)
	tw.tween_property(l, "light_energy", 0.0, 0.5)
	tw.tween_interval(1.4)


static func _wreck(w: Node3D, at: Vector3, p: Dictionary) -> void:
	var m := CarModels.wreck()
	w.add_child(m)
	m.position = at + Vector3(0, -0.08, 0)
	var up: Vector3 = w.slope(at.x, at.z)
	m.basis = Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, p["yaw"]) * Basis(Vector3.BACK, 0.07)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(1.76, 1.4, 4.2)
	cs.shape = sh
	cs.position.y = 0.75
	body.add_child(cs)
	m.add_child(body)


# ---------------------------------------------------------------- scrap
## A heap of scrap (three kinds), with a glint on it so you can spot it.
static func scrap(i: int) -> Node3D:
	if _scrap.is_empty():
		for v in 3:
			var r := RandomNumberGenerator.new()
			r.seed = 40 + v
			var b := Kit.MM.MB.new()
			b.dirt = 0.5
			b.dirt_top = 0.5
			for j in 9:
				var c: Color = [Color(0.36, 0.2, 0.12), Color(0.45, 0.45, 0.46), Color(0.3, 0.32, 0.34), Color(0.5, 0.38, 0.16)][r.randi() % 4]
				b.raw(c, r.randf_range(0.35, 0.7), 0.65)
				b.col.a = 0.5 if j % 3 == 0 else 0.0
				var o := Vector3(r.randf_range(-0.36, 0.36), r.randf_range(0.03, 0.24), r.randf_range(-0.36, 0.36))
				b.push_at(o, Basis.from_euler(Vector3(r.randf_range(-0.6, 0.6), r.randf() * TAU, r.randf_range(-0.6, 0.6))))
				match j % 4:
					0: b.box(Vector3.ZERO, Vector3(r.randf_range(0.3, 0.55), 0.015, r.randf_range(0.2, 0.4)))
					1: b.cyl(Vector3(-0.3, 0, 0), Vector3(0.3, 0, 0), 0.03, 7)
					2: b.lathe(PackedVector2Array([Vector2(0.06, -0.03), Vector2(0.15, -0.03), Vector2(0.15, 0.03), Vector2(0.06, 0.03), Vector2(0.06, -0.03)]), 11, false)
					_: b.bbox(Vector3.ZERO, Vector3(0.2, 0.14, 0.16), 0.02)
				b.pop()
			var m := b.commit("scrap")
			for s in m.get_surface_count():
				m.surface_set_material(s, Kit.material())
			_scrap.append(m)
	var mi := MeshInstance3D.new()
	mi.mesh = _scrap[i % 3]
	mi.visibility_range_end = 60.0
	mi.rotation.y = i * 1.7
	var g := MeshInstance3D.new()
	g.name = "Glint"
	g.mesh = _glint_mesh()
	g.position.y = 0.5
	g.visibility_range_end = 26.0
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.add_child(g)
	return mi


static var _glint: QuadMesh
static func _glint_mesh() -> QuadMesh:
	if _glint == null:
		_glint = QuadMesh.new()
		_glint.size = Vector2(0.34, 0.34)
		var m := ShaderMaterial.new()
		var sh := Shader.new()
		sh.code = """shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled;
varying float ph;
void vertex() {
	ph = MODEL_MATRIX[3].x * 1.7 + MODEL_MATRIX[3].z;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
void fragment() {
	vec2 p = UV - 0.5;
	float star = max(0.0, 1.0 - 26.0 * abs(p.x * p.y) * 8.0 - length(p) * 2.1);
	float tw = pow(max(0.0, sin(TIME * 1.9 + ph)), 10.0);
	ALBEDO = vec3(1.0, 0.86, 0.5) * star * tw;
	ALPHA = star * tw;
}"""
		m.shader = sh
		_glint.material = m
	return _glint


# ---------------------------------------------------------------- the hidden place
## Thirteen standing stones, one for every creature, round an old chest.
static func hidden(w: Node3D, at: Vector3) -> Node3D:
	var k := Kit.new(w, "Hidden", at, 0.4)
	k.b.dirt_top = 0.8
	for i in 13:
		var a := TAU * i / 13.0
		var o := Vector3(cos(a), 0, sin(a)) * 4.1
		var tall := 1.9 + 0.55 * sin(i * 2.3)
		var b := Basis(Vector3.UP, -a + 0.2 * sin(i * 1.7)) * Basis(Vector3.BACK, 0.09 * sin(i * 3.1))
		k.mat(Color(0.31, 0.32, 0.31) * (0.85 + 0.2 * absf(sin(i * 1.3))), "concrete", 0.95)
		k.b.push_at(o + Vector3(0, tall * 0.5 - 0.5, 0), b)
		k.b.bbox(Vector3.ZERO, Vector3(0.42, tall + 1.0, 0.72), 0.13)
		k.b.pop()
		k.collide(o + Vector3(0, tall * 0.5, 0), Vector3(0.42, tall, 0.72), b)
		k.mat(Color(0.12, 0.17, 0.05), "plain", 1.0)               # moss
		k.b.push_at(o + Vector3(0, tall - 0.06, 0), b)
		k.b.sphere(Vector3.ZERO, 0.3, 8, 4, Vector3(0.8, 0.3, 1.2))
		k.b.pop()
		k.glow(Color(0.35, 0.85, 0.6), 0.55)                       # two little eyes scratched in it, looking inwards
		for s: float in [-0.1, 0.1]:
			k.b.push_at(o * 0.944 + Vector3(0, tall * 0.68, 0), b)
			k.b.sphere(Vector3(0, 0, s), 0.036, 7, 4)
			k.b.pop()
	k.mat(Color(0.3, 0.3, 0.29), "concrete", 0.95)                 # the slab, and the chest on it
	k.b.cyl(Vector3(0, -0.4, 0), Vector3(0, 0.22, 0), 1.35, 13)
	k.collide(Vector3(0, 0.0, 0), Vector3(2.0, 0.44, 2.0))
	k.mat(Color(0.23, 0.13, 0.07), "planks", 0.7)
	k.solid(Vector3(0, 0.5, 0), Vector3(1.1, 0.56, 0.68))
	k.b.raw(Color(0.23, 0.13, 0.07), 0.7)
	k.b.lathe_on(Vector3(-0.55, 0.76, 0), Vector3.RIGHT, PackedVector2Array([Vector2(0, 0), Vector2(0.34, 0), Vector2(0.34, 1.1), Vector2(0, 1.1)]), 16)
	k.b.raw(Color(0.8, 0.56, 0.16), 0.3, 0.8)
	for x: float in [-0.42, 0.0, 0.42]:
		k.b.lathe_on(Vector3(x - 0.04, 0.76, 0), Vector3.RIGHT, PackedVector2Array([Vector2(0, 0), Vector2(0.355, 0), Vector2(0.355, 0.08), Vector2(0, 0.08)]), 16)
		k.look(Vector3(x, 0.5, 0), Vector3(0.08, 0.57, 0.71))
	k.look(Vector3(0, 0.72, 0.36), Vector3(0.17, 0.2, 0.05))
	var mi := k.done()
	mi.visibility_range_end = 120.0
	var l := OmniLight3D.new()
	l.light_color = Color(0.45, 1.0, 0.75)
	l.light_energy = 0.7
	l.omni_range = 6.5
	l.position = Vector3(0, 1.9, 0)
	l.distance_fade_enabled = true
	l.distance_fade_begin = 60.0
	k.root.add_child(l)
	return k.root
