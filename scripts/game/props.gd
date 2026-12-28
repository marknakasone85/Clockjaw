extends RefCounted
## Small things: gas masks, medikits, guns, the axe, the harpoon gun, dropped bags.

const Kit := preload("res://scripts/game/kit.gd")


static func _node(mb, n: String) -> Node3D:
	var root := Node3D.new()
	root.name = n
	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	mi.mesh = mb.commit(n)
	for i in mi.mesh.get_surface_count():
		mi.mesh.surface_set_material(i, Kit.material())
	root.add_child(mi)
	return root


static func gas_mask() -> Node3D:
	var b := Kit.MM.MB.new()
	b.dirt = 0.0
	b.raw(Color(0.1, 0.11, 0.09), 0.75)
	b.sphere(Vector3(0, 0, 0), 0.11, 14, 8, Vector3(0.85, 1.15, 0.75))
	b.raw(Color(0.3, 0.32, 0.26), 0.5, 0.3)
	b.cyl(Vector3(0, -0.07, -0.06), Vector3(0, -0.1, -0.16), 0.045, 12)
	for s: float in [-1.0, 1.0]:
		b.raw(Color(0.25, 0.26, 0.24), 0.4, 0.5)
		b.cyl(Vector3(s * 0.045, 0.03, -0.06), Vector3(s * 0.05, 0.03, -0.095), 0.037, 12)
		b.raw(Color(0.5, 0.55, 0.3), 0.1, 0.4)
		b.cyl(Vector3(s * 0.05, 0.03, -0.094), Vector3(s * 0.05, 0.03, -0.099), 0.03, 12)
	b.raw(Color(0.15, 0.14, 0.1), 0.9)
	b.box(Vector3(0, 0.15, 0.0), Vector3(0.02, 0.1, 0.01))
	return _node(b, "GasMask")


static func medikit() -> Node3D:
	var b := Kit.MM.MB.new()
	b.dirt = 0.0
	b.raw(Color(0.72, 0.1, 0.08), 0.6)
	b.bbox(Vector3.ZERO, Vector3(0.24, 0.17, 0.1), 0.02)
	b.raw(Color(0.92, 0.92, 0.88), 0.5)
	for s: float in [-1.0, 1.0]:
		b.box(Vector3(0, 0, s * 0.052), Vector3(0.1, 0.032, 0.004))
		b.box(Vector3(0, 0, s * 0.052), Vector3(0.032, 0.1, 0.0042))
	b.raw(Color(0.1, 0.1, 0.1), 0.7)
	b.box(Vector3(0, 0.1, 0), Vector3(0.09, 0.02, 0.02))
	return _node(b, "Medikit")


## A small glowing lamp, so traps and bags can be found in the fog. Meta "lamp" on the parent.
static func _lamp(n: Node3D, at: Vector3, c: Color, r := 0.04) -> void:
	var mi := MeshInstance3D.new()
	mi.name = "Lamp"
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 10
	sm.rings = 5
	mi.mesh = sm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = 3.0
	mi.material_override = m
	mi.position = at
	n.add_child(mi)
	var l := OmniLight3D.new()
	l.name = "Light"
	l.light_color = c
	l.light_energy = 0.5
	l.omni_range = 2.5
	l.position = at
	l.light_volumetric_fog_energy = 2.0
	l.distance_fade_enabled = true
	l.distance_fade_begin = 36.0
	n.add_child(l)


static func bag() -> Node3D:
	var b := Kit.MM.MB.new()
	b.dirt = 0.2
	b.raw(Color(0.3, 0.26, 0.16), 0.95)
	b.sphere(Vector3(0, 0.2, 0), 0.26, 12, 7, Vector3(1.2, 0.8, 0.85))
	b.raw(Color(0.16, 0.13, 0.08), 0.9)
	b.cyl(Vector3(-0.1, 0.38, 0), Vector3(0.1, 0.38, 0), 0.03, 8)
	b.box(Vector3(0, 0.22, 0.22), Vector3(0.2, 0.14, 0.04))
	var n := _node(b, "Bag")
	_lamp(n, Vector3(0, 0.46, 0), Color(1.0, 0.85, 0.5), 0.025)
	(n.get_node("Light") as OmniLight3D).light_energy = 0.18
	return n


static func lantern() -> Node3D:
	var b := Kit.MM.MB.new()
	b.dirt = 0.0
	b.raw(Color(0.15, 0.14, 0.12), 0.5, 0.6)
	b.cyl(Vector3(0, -0.12, 0), Vector3(0, -0.09, 0), 0.06, 10)
	b.cyl(Vector3(0, 0.08, 0), Vector3(0, 0.11, 0), 0.06, 10, true, 0.03)
	for i in 4:
		var a := TAU * i / 4.0
		b.cyl(Vector3(cos(a) * 0.05, -0.1, sin(a) * 0.05), Vector3(cos(a) * 0.05, 0.1, sin(a) * 0.05), 0.005, 4)
	b.raw(Color(1.0, 0.7, 0.25), 0.3, 0.0, 0.8)
	b.sphere(Vector3(0, 0, 0), 0.04, 8, 5, Vector3(0.8, 1.3, 0.8))
	var n := _node(b, "Lantern")
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.68, 0.3)
	l.light_energy = 2.2
	l.omni_range = 8.0
	l.light_volumetric_fog_energy = 3.0
	n.add_child(l)
	return n


static func pistol(b) -> Vector3:
	b.dirt = 0.0
	b.raw(Color(0.07, 0.07, 0.075), 0.4, 0.5)
	b.bbox(Vector3(0, 0.07, -0.06), Vector3(0.034, 0.042, 0.21), 0.006)
	b.raw(Color(0.05, 0.05, 0.05), 0.7, 0.1)
	b.bbox(Vector3(0, 0.035, -0.05), Vector3(0.03, 0.03, 0.17), 0.005)
	b.push_at(Vector3(0, -0.025, 0.03), Basis(Vector3.RIGHT, -0.22))
	b.bbox(Vector3.ZERO, Vector3(0.032, 0.11, 0.05), 0.008)
	b.pop()
	b.box(Vector3(0, 0.095, -0.15), Vector3(0.005, 0.01, 0.008))
	return Vector3(0, 0.07, -0.18)


## A pump shotgun in the same style as War Front's guns. Returns where the muzzle is.
static func shotgun(b) -> Vector3:
	b.dirt = 0.0
	b.raw(Color(0.07, 0.07, 0.07), 0.45, 0.5)
	b.bbox(Vector3(0, 0.05, 0.0), Vector3(0.046, 0.08, 0.24), 0.01)
	b.cyl(Vector3(0, 0.07, -0.1), Vector3(0, 0.07, -0.66), 0.015, 10)
	b.cyl(Vector3(0, 0.035, -0.1), Vector3(0, 0.035, -0.58), 0.013, 10)
	b.box(Vector3(0, 0.092, -0.64), Vector3(0.006, 0.014, 0.01))
	b.raw(Color(0.3, 0.17, 0.08), 0.6)
	b.bbox(Vector3(0, 0.035, -0.34), Vector3(0.05, 0.045, 0.17), 0.015)
	b.push_at(Vector3(0, 0.015, 0.27), Basis(Vector3.RIGHT, 0.12))
	b.bbox(Vector3.ZERO, Vector3(0.042, 0.1, 0.32), 0.016)
	b.pop()
	b.push_at(Vector3(0, -0.03, 0.09), Basis(Vector3.RIGHT, -0.4))
	b.bbox(Vector3.ZERO, Vector3(0.036, 0.1, 0.045), 0.012)
	b.pop()
	return Vector3(0, 0.07, -0.68)


## The axe: held by the handle, the head out in front. Returns where the blade is.
static func axe(b) -> Vector3:
	b.dirt = 0.0
	b.raw(Color(0.46, 0.3, 0.16), 0.7)
	b.cyl(Vector3(0, -0.08, 0.14), Vector3(0, 0.09, -0.46), 0.017, 8)
	b.raw(Color(0.5, 0.09, 0.05), 0.5, 0.2)
	b.bbox(Vector3(0, 0.09, -0.46), Vector3(0.036, 0.075, 0.07), 0.008)
	b.raw(Color(0.62, 0.62, 0.62), 0.25, 0.9)
	b.plate(PackedVector3Array([Vector3(0, 0.055, -0.49), Vector3(0, -0.055, -0.475), Vector3(0, -0.085, -0.41), Vector3(0, 0.05, -0.432)]), 0.016)
	b.plate(PackedVector3Array([Vector3(0, -0.055, -0.475), Vector3(0, -0.075, -0.485), Vector3(0, -0.1, -0.4), Vector3(0, -0.085, -0.41)]), 0.005)
	return Vector3(0, 0.0, -0.46)


## The harpoon gun: a fat barrel with a barbed hook in it, a gas bottle and a reel of rope.
static func harpoon(b) -> Vector3:
	b.dirt = 0.0
	b.raw(Color(0.5, 0.38, 0.1), 0.5, 0.4)
	b.cyl(Vector3(0, 0.06, 0.06), Vector3(0, 0.06, -0.4), 0.033, 12)
	b.raw(Color(0.1, 0.1, 0.1), 0.6, 0.3)
	b.cyl(Vector3(0, 0.06, -0.36), Vector3(0, 0.06, -0.41), 0.042, 12)
	b.bbox(Vector3(0, 0.01, 0.02), Vector3(0.05, 0.07, 0.26), 0.01)
	b.push_at(Vector3(0, -0.06, 0.08), Basis(Vector3.RIGHT, -0.3))
	b.bbox(Vector3.ZERO, Vector3(0.034, 0.11, 0.048), 0.01)
	b.pop()
	b.raw(Color(0.55, 0.12, 0.08), 0.35, 0.4)
	b.cyl(Vector3(0, 0.0, -0.12), Vector3(0, 0.0, -0.32), 0.028, 12)
	b.raw(Color(0.5, 0.44, 0.3), 0.95)
	b.cyl(Vector3(-0.045, 0.02, 0.11), Vector3(0.045, 0.02, 0.11), 0.055, 14)
	b.raw(Color(0.16, 0.16, 0.16), 0.4, 0.6)
	for s: float in [-1.0, 1.0]:
		b.cyl(Vector3(s * 0.045, 0.02, 0.11), Vector3(s * 0.052, 0.02, 0.11), 0.07, 14)
	b.raw(Color(0.66, 0.66, 0.68), 0.25, 0.9)
	b.cyl(Vector3(0, 0.06, -0.38), Vector3(0, 0.06, -0.56), 0.009, 8)
	b.cyl(Vector3(0, 0.06, -0.54), Vector3(0, 0.06, -0.64), 0.021, 8, true, 0.001)
	for i in 3:
		var a := TAU * i / 3.0
		b.cyl(Vector3(0, 0.06, -0.57), Vector3(cos(a) * 0.045, 0.06 + sin(a) * 0.045, -0.51), 0.006, 5, true, 0.002)
	return Vector3(0, 0.06, -0.6)


static func hook() -> Node3D:
	var b := Kit.MM.MB.new()
	b.dirt = 0.0
	b.raw(Color(0.6, 0.6, 0.62), 0.25, 0.9)
	b.cyl(Vector3(0, 0, 0.3), Vector3(0, 0, 0), 0.014, 8)
	b.cyl(Vector3(0, 0, 0.04), Vector3(0, 0, -0.12), 0.035, 8, true, 0.001)
	return _node(b, "Hook")


## A noise box: an old radio with a speaker, taped to a battery.
static func noise_box() -> Node3D:
	var b := Kit.MM.MB.new()
	b.dirt = 0.2
	b.raw(Color(0.55, 0.42, 0.12), 0.6, 0.2)
	b.bbox(Vector3(0, 0.12, 0), Vector3(0.34, 0.22, 0.17), 0.025)
	b.raw(Color(0.06, 0.06, 0.06), 0.8)
	b.cyl(Vector3(-0.07, 0.12, -0.08), Vector3(-0.07, 0.12, -0.1), 0.075, 14)
	b.box(Vector3(0.09, 0.15, -0.09), Vector3(0.09, 0.05, 0.01))
	b.raw(Color(0.6, 0.6, 0.6), 0.3, 0.8)
	b.cyl(Vector3(0.13, 0.22, 0), Vector3(0.24, 0.52, 0.03), 0.006, 5)
	var n := _node(b, "NoiseBox")
	_lamp(n, Vector3(0.09, 0.25, -0.05), Color(1.0, 0.2, 0.08), 0.022)
	return n


static func flare() -> Node3D:
	var b := Kit.MM.MB.new()
	b.dirt = 0.0
	b.raw(Color(0.65, 0.12, 0.08), 0.7)
	b.cyl(Vector3(0, 0.03, -0.12), Vector3(0, 0.03, 0.1), 0.017, 8)
	b.raw(Color(1.0, 0.35, 0.2), 0.2, 0.0, 1.0)
	b.sphere(Vector3(0, 0.03, 0.12), 0.024, 8, 5)
	var n := _node(b, "Flare")
	var l := OmniLight3D.new()
	l.name = "Light"
	l.light_color = Color(1.0, 0.25, 0.13)
	l.light_energy = 5.0
	l.omni_range = 16.0
	l.light_volumetric_fog_energy = 3.0
	l.position = Vector3(0, 0.35, 0.12)
	n.add_child(l)
	return n
