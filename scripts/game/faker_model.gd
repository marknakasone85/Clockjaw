extends Node3D
## What a fake tree looks like: exactly one of the forest's own trees, until it wakes up. Then it stands up on its
## roots, a mouth splits open in the trunk, and two of its branches turn out to be arms.

const Kit := preload("res://scripts/game/kit.gd")
const Foliage := preload("res://scripts/game/foliage.gd")
const ClockjawModel := preload("res://scripts/game/clockjaw_model.gd")
const SIZE := 0.86
const LEG := 0.85
const ARM := 1.5

var ground := Callable()
var awake := 0.0
var _tree: MeshInstance3D
var _face: Node3D
var _eyes: ShaderMaterial
var _legs: Array = []             # {up, low, at, from, to, k}
var _arms: Array = []
var _t := 0.0
var _swing := 0.0
var _down := 0.0
var _was := Vector3.INF
var _vel := Vector3.ZERO

static var _meshes := {}


func setup(id: int, g: Callable) -> void:
	ground = g
	name = "Model"
	top_level = true
	_tree = MeshInstance3D.new()
	_tree.mesh = Foliage.tree([0, 1, 3, 2, 5][id % 5])
	_tree.scale = Vector3.ONE * SIZE
	add_child(_tree)
	_face = Node3D.new()
	add_child(_face)
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh("maw")
	_face.add_child(mi)
	_eyes = Kit.eye_material()
	_eyes.set_shader_parameter("col", Color(1.0, 0.5, 0.1))
	for s: float in [-1.0, 1.0]:
		var e := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.035
		sm.height = 0.07
		e.mesh = sm
		e.material_override = _eyes
		e.position = Vector3(s * 0.12, 0.42, -0.225)
		_face.add_child(e)
	_face.visible = false
	for i in 4:
		_legs.append({"up": _part("root"), "low": _part("root2"), "at": Vector3.INF, "from": Vector3.ZERO, "to": Vector3.ZERO, "k": 1.0})
	for i in 2:
		_arms.append({"up": _part("arm"), "low": _part("claw")})


func _part(n: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh(n)
	mi.top_level = true
	mi.visible = false
	add_child(mi)
	return mi


static func _mesh(n: String) -> ArrayMesh:
	if _meshes.has(n):
		return _meshes[n]
	var b := Kit.MM.MB.new()
	b.dirt = 0.0
	b.raw(Foliage.BARK, 0.97)
	match n:
		"root":
			b.cyl(Vector3.ZERO, Vector3(0, -LEG, 0), 0.13, 7, true, 0.09)
			b.sphere(Vector3(0, -LEG, 0), 0.11, 7, 4)
		"root2":
			b.cyl(Vector3.ZERO, Vector3(0, -LEG, 0), 0.09, 7, true, 0.03)
			for i in 3:
				b.cyl(Vector3(0, -LEG + 0.1, 0), Vector3(cos(i * 2.1) * 0.2, -LEG - 0.04, sin(i * 2.1) * 0.2), 0.035, 5, false, 0.006)
		"arm":
			b.cyl(Vector3(0, 0.1, 0), Vector3(0, -ARM, 0), 0.1, 7, true, 0.06)
			b.cyl(Vector3(0, -0.6, 0), Vector3(0.25, -0.35, 0.12), 0.04, 5, false, 0.006)
			b.sphere(Vector3(0, -ARM, 0), 0.075, 7, 4)
		"claw":
			b.cyl(Vector3.ZERO, Vector3(0, -ARM * 0.7, 0), 0.06, 7, true, 0.045)
			for i in 5:
				var x := (i - 2) * 0.09
				b.cyl(Vector3(0, -ARM * 0.68, 0), Vector3(x * 1.8, -ARM * 0.9, 0.03), 0.026, 5, false, 0.018)
				b.cyl(Vector3(x * 1.8, -ARM * 0.9, 0.03), Vector3(x * 2.0, -ARM * 1.12, -0.12), 0.018, 5, false, 0.002)
		"maw":
			b.raw(Color(0.42, 0.035, 0.025), 0.3)
			b.sphere(Vector3(0, 0, -0.16), 0.17, 12, 8, Vector3(0.95, 1.75, 0.55))
			b.raw(Color(0.7, 0.56, 0.36), 0.8)
			for i in 9:                               # splinters for teeth
				var a := PI * (i + 0.5) / 9.0
				for s: float in [-1.0, 1.0]:
					var o := Vector3(cos(a) * 0.165, s * sin(a) * 0.29, -0.2 - 0.04 * sin(a))
					b.cyl(o, Vector3(o.x * 0.45, o.y * 0.42, -0.29), 0.022, 4, false, 0.002)
			b.raw(Color(0.02, 0.015, 0.012), 0.9)
			for s: float in [-1.0, 1.0]:
				b.sphere(Vector3(s * 0.12, 0.42, -0.19), 0.062, 8, 5, Vector3(1.0, 1.3, 0.6))
	var m := b.commit(n)
	for i in m.get_surface_count():
		m.surface_set_material(i, Foliage.bark() if n != "maw" else Kit.material())
	_meshes[n] = m
	return m


## st: awake, swing (it's hitting), speed, down
func show_at(pos: Vector3, yaw: float, st: Dictionary, delta: float) -> void:
	_t += delta
	awake = move_toward(awake, 1.0 if st["awake"] else 0.0, delta * 1.9)
	if _was == Vector3.INF:
		_was = pos
	_vel = _vel.lerp((pos - _was) / maxf(delta, 0.001) * Vector3(1, 0, 1), clampf(delta * 8.0, 0.0, 1.0))
	_was = pos
	if st["down"]:
		_down = minf(1.0, _down + delta / 1.5)
	if st["swing"] and _swing <= 0.0:
		_swing = 0.001
	if _swing > 0.0:
		_swing += delta / 0.6
		if _swing >= 1.0:
			_swing = 0.0
	var up := awake * awake * (3.0 - 2.0 * awake)
	var f := Vector3(-sin(yaw), 0, -cos(yaw))
	var r := Vector3(cos(yaw), 0, -sin(yaw))
	var walk := minf(_vel.length() * 0.35, 1.0)
	var lean := Vector3(0.09 * sin(_t * 9.0) * walk - 0.1 * up * walk, 0, 0.07 * sin(_t * 6.3) * maxf(walk, 0.3 * up))
	var b := Basis(Vector3.UP, yaw) * Basis.from_euler(lean)
	if _down > 0.0:
		b = Basis(r, -1.45 * _down * _down) * b
	var base := pos + Vector3(0, -0.05 + 0.72 * up * (1.0 - _down) - 0.8 * maxf(0.0, _down - 0.98), 0)
	_tree.global_transform = Transform3D(b.scaled(Vector3.ONE * SIZE), base)
	_face.visible = up > 0.02
	_face.global_transform = Transform3D(b.scaled(Vector3(1.0, 0.2 + 0.8 * up + 0.12 * sin(_t * 11.0) * up, 1.0)), base + b * Vector3(0, 1.75, 0))
	_eyes.set_shader_parameter("power", up * (1.0 - _down))
	for i in 4:
		var l: Dictionary = _legs[i]
		(l["up"] as Node3D).visible = up > 0.02 and _down <= 0.0
		(l["low"] as Node3D).visible = up > 0.02 and _down <= 0.0
		if up <= 0.02:
			l["at"] = Vector3.INF
			continue
		var a := yaw + PI * 0.25 + i * PI * 0.5
		var out := Vector3(cos(a), 0, sin(a))
		var want := pos + out * 0.95 + _vel * 0.12
		want.y = ground.call(want.x, want.z)
		if l["at"] == Vector3.INF:
			l["at"] = want
		if float(l["k"]) < 1.0:
			l["k"] = float(l["k"]) + delta / 0.16
			if l["k"] >= 1.0:
				l["at"] = l["to"]
		elif (l["at"] as Vector3).distance_to(want) > 0.55 and float(_legs[(i + 1) % 4]["k"]) >= 1.0:
			l["from"] = l["at"]
			l["to"] = want + _vel * 0.12
			l["k"] = 0.0
		var foot: Vector3 = l["at"]
		if float(l["k"]) < 1.0:
			foot = (l["from"] as Vector3).lerp(l["to"], l["k"]) + Vector3(0, sin(float(l["k"]) * PI) * 0.35, 0)
		var top := base + out * 0.16 + Vector3(0, 0.22, 0)
		var j := ClockjawModel.ik(top, foot, LEG, LEG, Vector3.UP + out * 0.8)
		ClockjawModel._aim(l["up"], top, j[0], f)
		ClockjawModel._aim(l["low"], j[0], j[1], f)
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		var e: Dictionary = _arms[i]
		(e["up"] as Node3D).visible = up > 0.02 and _down <= 0.0
		(e["low"] as Node3D).visible = up > 0.02 and _down <= 0.0
		if up <= 0.02:
			continue
		var top := base + b * Vector3(s * 0.2, 2.15, 0)
		var sw := sin(clampf(_swing, 0.0, 1.0) * PI) if (i == 1) == (fmod(_t, 2.0) < 1.0) or _swing > 0.0 else 0.0
		var hand := top + r * s * (0.95 - 0.6 * sw) + f * (0.9 + 1.1 * sw + 0.2 * sin(_t * 7.0 + i * 2.0)) + Vector3(0, 0.35 - 1.1 * sw + 0.2 * sin(_t * 5.0 + i), 0)
		hand = top.lerp(hand, 0.25 + 0.75 * up)
		var j := ClockjawModel.ik(top, hand, ARM, ARM, Vector3.UP * 0.8 + r * s)
		ClockjawModel._aim(e["up"], top, j[0], f)
		ClockjawModel._aim(e["low"], j[0], j[1], f)
