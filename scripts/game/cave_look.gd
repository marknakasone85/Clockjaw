extends Node3D
## What the caves look like: the rocks round their mouths, ore, stalagmites, crystals, lamps, the lake, the railway and what the
## miners left behind. caves.gd says where everything is; this makes it (once) and keeps it alive (tick).

const Kit := preload("res://scripts/game/kit.gd")
const Flesh := preload("res://scripts/game/flesh.gd")
const Rocks := preload("res://scripts/game/rocks.gd")
const METAL := {"copper": Color(0.8, 0.36, 0.16), "silver": Color(0.78, 0.82, 0.88), "gold": Color(1.0, 0.7, 0.16), "crystal": Color(0.62, 0.42, 1.0)}
const WOOD := Color(0.3, 0.21, 0.13)
const OLD := Color(0.24, 0.17, 0.11)
const RUST := Color(0.3, 0.16, 0.09)

var caves: Node3D
var ore_nodes: Array = []         # index -> Node3D (or null when it's been mined)
var boats: Array = []             # the boats waiting at the landings
var carts: Array = []             # and the mine carts at both stations
var power := 0.0                  # the mine's lamps: 0 = old and weak, 1 = the machine's off, and the light's back on
var alarm := 0.0                  # 1 = the machine's awake: they go red
var _days: Array = []             # [quad's material, light] at every way out
var _lights: Array = []           # [light, how strong, its colour, kind, own number]
var _water: ShaderMaterial
var _wakes := [Vector4.ZERO, Vector4.ZERO, Vector4.ZERO, Vector4.ZERO]
var _bulb: Array = []
var _t := 0.0
var _roots: Array = []            # one node for each cave, so only the one you're in is drawn
static var _ore_mesh := {}
static var _mesh := {}


func start(c: Node3D) -> void:
	caves = c
	for i in 4:
		var n := Node3D.new()
		n.name = "Cave%d" % i
		add_child(n)
		_roots.append(n)
	for i in caves.ores.size():
		_make_ore(i)
	_standing()
	_hanging()
	for e: Dictionary in caves.lamps:
		_lamp(e)
	for i in 4:
		_way_out(caves.caves[i])
	_lake()
	_railway()
	_stations()
	_hall()
	for l: Dictionary in caves.landings:
		_dock(l)


static func _fresh(n: String) -> Variant:
	var b := Kit.MM.MB.new()
	b.dirt = 0.0
	return b


static func _done(b, n: String, mat: Material = null) -> ArrayMesh:
	var m: ArrayMesh = b.commit(n)
	for i in m.get_surface_count():
		m.surface_set_material(i, mat if mat else Kit.material())
	return m


# ---------------------------------------------------------------- ore
## A lump of rock with veins in it. kind: copper, silver, gold; crystal is a bunch of crystals.
static func ore_mesh(kind: String) -> ArrayMesh:
	if _ore_mesh.has(kind):
		return _ore_mesh[kind]
	var b = _fresh("Ore")
	var metal: Color = METAL[kind]
	var r := RandomNumberGenerator.new()
	r.seed = kind.length() * 7 + 3
	if kind == "crystal":
		b.raw(Color(0.13, 0.12, 0.14), 0.9)
		b.col.a = 0.8
		for i in 5:
			b.sphere(Vector3(r.randf_range(-0.25, 0.25), 0.02, r.randf_range(-0.25, 0.25)), r.randf_range(0.16, 0.26), 8, 5, Vector3(1.2, 0.7, 1.1))
		for i in 11:
			var a := TAU * i / 11.0 + r.randf() * 0.5
			var lean := r.randf_range(0.1, 0.75)
			var d := Vector3(cos(a) * lean, 1.0, sin(a) * lean).normalized()
			prism(b, Vector3(cos(a), 0.0, sin(a)) * lean * 0.24, d, r.randf_range(0.35, 0.95) * (1.15 - lean * 0.6), r.randf_range(0.045, 0.1), metal, 0.42)
	else:
		var sd := float(kind.length())
		var vein := func(d: Vector3) -> float:
			var q := d * 3.1 + Vector3(sd, sd * 2.0, 1.0)
			return absf(sin(q.x * 1.7 + sin(q.y * 2.1) * 1.3) + sin(q.z * 1.9 + q.y * 1.4)) * 0.6
		var shape := func(d: Vector3) -> float:
			return 1.0 + 0.16 * sin(d.x * 4.1 + sd) * sin(d.y * 3.7 + 1.0) + 0.1 * sin(d.z * 7.3 + d.y * 5.0 + sd) - 0.05 * smoothstep(0.2, 0.0, vein.call(d))
		var paint := func(d: Vector3, _far: float) -> Color:
			var k := smoothstep(0.2, 0.07, vein.call(d))
			var c := Color(0.2, 0.18, 0.165).lerp(metal, k)
			c.a = 0.8 if k < 0.4 else 0.0
			return c
		b.prm = Color(0.62, 0.35, 0.0, 0.0)
		Flesh.sculpt(b, Vector3(0, 0.3, 0), Vector3(0.52, 0.5, 0.48), shape, paint, 34, 22)
		b.raw(metal, 0.22, 0.9, 0.1)
		for i in 26:                                       # nuggets, where the veins come out
			var d := Vector3(r.randfn(), absf(r.randfn()) * 0.8 - 0.1, r.randfn()).normalized()
			for t in 6:
				if vein.call(d) < 0.12:
					break
				d = (d + Vector3(r.randf_range(-0.2, 0.2), r.randf_range(-0.2, 0.2), r.randf_range(-0.2, 0.2))).normalized()
			if vein.call(d) < 0.2:
				b.sphere(Vector3(0, 0.3, 0) + d * Vector3(0.52, 0.5, 0.48) * float(shape.call(d)), r.randf_range(0.03, 0.065), 6, 4, Vector3(1.2, 0.8, 1.0))
	_ore_mesh[kind] = _done(b, "Ore")
	return _ore_mesh[kind]


## A six-sided crystal with a point.
static func prism(b, at: Vector3, d: Vector3, l: float, r: float, c: Color, glow := 0.3) -> void:
	b.raw(c, 0.12, 0.1, glow)
	b.cyl(at - d * r, at + d * l * 0.78, r, 6, false, r * 0.92)
	b.raw(c.lightened(0.25), 0.1, 0.1, glow * 1.25)
	b.cyl(at + d * l * 0.78, at + d * l, r * 0.92, 6, false, 0.002)


func _make_ore(i: int) -> void:
	var o: Dictionary = caves.ores[i]
	var n := StaticBody3D.new()
	n.collision_layer = 1
	n.collision_mask = 0
	n.set_meta("ore", i)
	n.position = o["pos"]
	n.rotation.y = o["yaw"]
	var mi := MeshInstance3D.new()
	mi.mesh = ore_mesh(o["what"])
	if o["what"] == "crystal":
		mi.material_override = caves.gem
	mi.scale = Vector3.ONE * float(o["size"])
	mi.visibility_range_end = 60.0
	n.add_child(mi)
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 0.5 * float(o["size"])
	cs.shape = sh
	cs.position.y = 0.28 * float(o["size"])
	n.add_child(cs)
	_roots[o["cave"]].add_child(n)
	while ore_nodes.size() <= i:
		ore_nodes.append(null)
	ore_nodes[i] = n


## gone: the ones that have been mined (index -> true). Called now and then.
func show_ores(gone: Callable) -> void:
	for i in ore_nodes.size():
		var want: bool = not gone.call(i)
		if want and ore_nodes[i] == null:
			_make_ore(i)
		elif not want and ore_nodes[i] != null:
			ore_nodes[i].queue_free()
			ore_nodes[i] = null


# ---------------------------------------------------------------- stalagmites, stalactites, boulders
static func _spike(v: int) -> ArrayMesh:
	var key := "spike%d" % v
	if not _mesh.has(key):
		var b = _fresh("Spike")
		var rings: Array = []
		for i in 7:
			var k := i / 6.0
			var w := pow(1.0 - k, 0.8) * (1.0 + 0.16 * sin(k * 17.0 + v * 2.0)) + 0.03
			rings.append([Vector3(0.12 * sin(k * 3.0 + v), k, 0.1 * cos(k * 2.3 + v)) * Vector3(k, 1, k), w, w * 0.9])
		rings[0][1] *= 1.35
		rings[0][2] *= 1.35
		Flesh.limb(b, rings, Color.WHITE, 0.6, 0.14, v * 3.0 + 1.0, 10, 3)
		_mesh[key] = b.commit("Spike")
	return _mesh[key]


static func _boulder() -> ArrayMesh:
	if not _mesh.has("boulder"):
		var b = _fresh("Boulder")
		Flesh.sculpt(b, Vector3(0, 0.45, 0), Vector3(1.0, 0.85, 0.92), func(d: Vector3) -> float: return 1.0 + 0.14 * sin(d.x * 5.0 + 1.0) * sin(d.z * 4.0) + 0.09 * sin(d.y * 7.0 + d.x * 3.0), func(_d: Vector3, _f: float) -> Color: return Color(1, 1, 1, 0.5), 18, 12)
		_mesh["boulder"] = b.commit("Boulder")
	return _mesh["boulder"]


func _multi(mesh: Mesh, list: Array, root: Node3D, far: float, shadow := true) -> void:
	if list.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = list.size()
	var mid := Vector3.ZERO
	for t: Transform3D in list:
		mid += t.origin / list.size()
	for i in list.size():
		mm.set_instance_transform(i, Transform3D((list[i] as Transform3D).basis, (list[i] as Transform3D).origin - mid))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.position = mid
	mi.material_override = caves._mat
	mi.visibility_range_end = far
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)


func _standing() -> void:
	var bodies: Array = []
	for i in 4:
		var b := StaticBody3D.new()
		b.collision_layer = 1
		b.collision_mask = 0
		_roots[i].add_child(b)
		bodies.append(b)
	var by := {}
	for e: Dictionary in caves.things:
		var c: int = caves.cave_at(e["pos"])
		var v: int = int(float(e["yaw"]) * 10.0) % 3 if e["kind"] == "spike" else 3
		var q: Vector2 = caves.local(e["pos"])
		var key := [c, v, int(q.x / 40.0), int(q.y / 40.0)]
		if not by.has(key):
			by[key] = []
		var s := Vector3(e["r"], e["h"], e["r"]) if v < 3 else Vector3.ONE * float(e["r"])
		(by[key] as Array).append(Transform3D(Basis(Vector3.UP, e["yaw"]).scaled_local(s), e["pos"]))
		var cs := CollisionShape3D.new()
		var sh := CylinderShape3D.new()
		sh.radius = float(e["r"]) * (0.95 if v < 3 else 0.9)
		sh.height = float(e["h"])
		cs.shape = sh
		cs.position = e["pos"] + Vector3(0, float(e["h"]) * 0.5, 0)
		bodies[c].add_child(cs)
	for key: Array in by:
		_multi(_spike(key[1]) if key[1] < 3 else _boulder(), by[key], _roots[key[0]], 60.0)


## From the roof: they only look nice (the longest ones where it's highest).
func _hanging() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 77
	var by := {}
	for c: Dictionary in caves.caves:
		var lo: Vector2 = c["lo"]
		var hi: Vector2 = c["hi"]
		var n := 0
		for tries in 14000:
			if n >= (120 if c["i"] < 3 else 420):
				break
			var p := Vector2(r.randf_range(lo.x, hi.x), r.randf_range(lo.y, hi.y))
			if caves.inside(p) < 0.9:
				continue
			var room: float = caves._of(caves._h, p)
			var most: float = room - 2.7
			if most < 0.4 or (caves.rail_gap(p) < 2.2 and most < 2.0):
				continue
			var l := minf(most, r.randf_range(0.3, 1.5) * (1.0 + room * 0.08))
			var w := l * r.randf_range(0.09, 0.2)
			var key := [c["i"], n % 3, int(p.x / 40.0), int(p.y / 40.0)]
			if not by.has(key):
				by[key] = []
			var top: float = caves.ceiling_at(p) + 0.35
			(by[key] as Array).append(Transform3D(Basis(Vector3.RIGHT, PI) * Basis(Vector3.UP, r.randf() * TAU) * Basis.from_scale(Vector3(w, l + 0.35, w)), Vector3(p.x + caves.ORIGIN.x, top, p.y + caves.ORIGIN.z)))
			n += 1
	for key: Array in by:
		_multi(_spike(key[1]), by[key], _roots[key[0]], 55.0, false)


# ---------------------------------------------------------------- lamps
func _lamp(e: Dictionary) -> void:
	var root: Node3D = _roots[caves.cave_at(e["pos"])]
	var l := OmniLight3D.new()
	l.light_color = e["col"]
	l.light_energy = e["power"]
	l.omni_range = e["far"]
	l.omni_attenuation = 1.2
	l.light_specular = 0.4
	l.distance_fade_enabled = true
	l.distance_fade_begin = 46.0
	l.distance_fade_length = 16.0
	l.position = e["pos"]
	root.add_child(l)
	_lights.append([l, float(e["power"]), e["col"], e["kind"], _lights.size()])
	if e["kind"] == "none":
		return
	var k := Kit.new(root, "Lamp", e["pos"], e["yaw"])
	k.body.queue_free()
	var r := RandomNumberGenerator.new()
	r.seed = _lights.size()
	match e["kind"]:
		"shroom":
			for i in 9:
				var a := r.randf() * TAU
				var far := r.randf_range(0.0, 0.6)
				var at := Vector3(cos(a) * far, -0.38, sin(a) * far)
				var h := r.randf_range(0.12, 0.42) * (1.1 - far)
				var w := h * r.randf_range(0.35, 0.6)
				k.b.raw(Color(0.45, 0.6, 0.55), 0.7, 0.0, 0.08)
				k.b.cyl(at, at + Vector3(0.03, h, 0.0), w * 0.2, 6, false, w * 0.14)
				k.b.raw(Color(0.16, 0.75, 0.62), 0.4, 0.0, 0.42)
				k.b.sphere(at + Vector3(0.03, h, 0.0), w, 9, 6, Vector3(1.0, 0.55, 1.0))
		"crystal":
			for i in 6:
				var a := r.randf() * TAU
				var d := Vector3(cos(a) * 0.6, 1.0, sin(a) * 0.6).normalized()
				prism(k.b, Vector3(cos(a) * 0.12, -0.4, sin(a) * 0.12), d, r.randf_range(0.3, 0.7), r.randf_range(0.035, 0.075), e["col"], 0.4)
		"lantern":
			lantern(k.b, Vector3(0, -0.4, 0), e["col"])
		"bulb":
			k.mat(RUST, "plain", 0.6, 0.5)
			k.b.cyl(Vector3(0, 0.1, 0.12), Vector3(0, 0.1, 0.5), 0.025, 6)
			k.b.cyl(Vector3(0, 0.02, 0.1), Vector3(0, 0.12, 0.1), 0.07, 8)
			for i in 4:
				var a := TAU * i / 4.0
				k.b.cyl(Vector3(cos(a) * 0.065, 0.02, 0.1 + sin(a) * 0.065), Vector3(cos(a) * 0.05, -0.18, 0.1 + sin(a) * 0.05), 0.006, 4)
			k.glow(Color(1.0, 0.72, 0.36), 0.75)
			k.b.sphere(Vector3(0, -0.06, 0.1), 0.045, 8, 6)
		"hang":
			k.mat(Color(0.05, 0.05, 0.05), "plain", 0.7)
			k.b.cyl(Vector3(0, 0.12, 0), Vector3(0, 3.4, 0), 0.012, 4)
			k.mat(Color(0.12, 0.17, 0.14), "plain", 0.5, 0.4)
			k.b.cyl(Vector3(0, 0.02, 0), Vector3(0, 0.16, 0), 0.24, 12, false, 0.05)
			k.glow(Color(1.0, 0.76, 0.42), 0.8)
			k.b.sphere(Vector3(0, 0.0, 0), 0.06, 8, 6)
	var mi := k.done(false)
	if e["kind"] == "crystal":
		mi.material_override = caves.gem


static func lantern(b, at: Vector3, c: Color) -> void:
	b.raw(RUST, 0.6, 0.6)
	b.cyl(at, at + Vector3(0, 0.04, 0), 0.09, 8)
	b.cyl(at + Vector3(0, 0.24, 0), at + Vector3(0, 0.3, 0), 0.09, 8, false, 0.03)
	for i in 4:
		var a := TAU * i / 4.0
		b.cyl(at + Vector3(cos(a) * 0.075, 0.03, sin(a) * 0.075), at + Vector3(cos(a) * 0.075, 0.25, sin(a) * 0.075), 0.007, 4)
	b.raw(c, 0.4, 0.0, 0.75)
	b.sphere(at + Vector3(0, 0.12, 0), 0.045, 8, 6, Vector3(1, 1.5, 1))


# ---------------------------------------------------------------- the way out: daylight at the end of the tunnel
func _way_out(c: Dictionary) -> void:
	var e: Vector2 = c["e"]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.disable_fog = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var g := GradientTexture2D.new()
	var gr := Gradient.new()
	gr.set_color(0, Color(1, 1, 1, 1))
	gr.set_color(1, Color(1, 1, 1, 0))
	gr.add_point(0.62, Color(1, 1, 1, 0.92))
	g.gradient = gr
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(0.5, 0.0)
	m.albedo_texture = g
	var q := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(4.4, 4.2) if c["i"] < 3 else Vector2(6.4, 5.4)
	q.mesh = qm
	q.material_override = m
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	q.position = caves.world(e - Vector2(3.9 if c["i"] < 3 else 5.0, 0), 1.2 if c["i"] < 3 else 1.6)
	q.rotation.y = PI * 0.5
	_roots[c["i"]].add_child(q)
	var l := OmniLight3D.new()
	l.omni_range = 13.0
	l.position = q.position + Vector3(1.2, 0.6, 0)
	l.light_specular = 0.2
	_roots[c["i"]].add_child(l)
	_days.append([m, l])


# ---------------------------------------------------------------- the lake
func _lake() -> void:
	_water = ShaderMaterial.new()
	_water.shader = preload("res://shaders/lake.gdshader")
	_water.set_shader_parameter("noise_tex", caves._mat.get_shader_parameter("noise_tex"))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	for x in range(250, caves.W - 2, 2):
		for z in range(104, 200, 2):
			var any := false
			for o: Vector2 in [Vector2(0, 0), Vector2(2, 0), Vector2(0, 2), Vector2(2, 2), Vector2(1, 1)]:
				any = any or caves.wet(Vector2(x, z) + o)
			if any:
				for o: Vector2 in [Vector2(0, 0), Vector2(2, 0), Vector2(0, 2), Vector2(2, 0), Vector2(2, 2), Vector2(0, 2)]:
					st.add_vertex(Vector3(x + o.x + caves.ORIGIN.x, caves.WATER, z + o.y + caves.ORIGIN.z))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _water
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_roots[3].add_child(mi)


## Something's moving in the water: rings round it. n: 0 to 3.
func wake(n: int, at: Vector3, hard: float) -> void:
	_wakes[n] = Vector4(at.x, at.z, hard, 0)


static func boat_mesh() -> ArrayMesh:
	if not _mesh.has("boat"):
		var b = _fresh("Boat")
		b.dirt = 0.6
		var half := func(z: float) -> float: return 0.62 * pow(maxf(0.0, 1.0 - pow(absf(z) / 1.75, 2.6)), 0.6) + 0.02          # (how wide it is there)
		for i in 14:
			var z0 := -1.7 + 3.4 * i / 14.0
			var z1 := -1.7 + 3.4 * (i + 1) / 14.0
			for s: float in [-1.0, 1.0]:
				var w0: float = half.call(z0)
				var w1: float = half.call(z1)
				b.raw(Color(0.23, 0.3, 0.29) if i % 5 != 2 else Color(0.27, 0.21, 0.14), 0.8)
				b.col.a = 0.4
				for k in 2:                               # outside, and inside
					var o := 0.0 if k == 0 else 0.05
					b.quad(Vector3(s * (w0 * 0.62 - o), -0.16 + o, z0), Vector3(s * (w1 * 0.62 - o), -0.16 + o, z1), Vector3(s * (w1 - o), 0.3, z1), Vector3(s * (w0 - o), 0.3, z0), Vector3(s if k == 0 else -s, 0.2, 0))
				b.raw(Color(0.36, 0.27, 0.17), 0.7)
				b.quad(Vector3(s * (w0 + 0.03), 0.31, z0), Vector3(s * (w1 + 0.03), 0.31, z1), Vector3(s * (w1 - 0.08), 0.31, z1), Vector3(s * (w0 - 0.08), 0.31, z0), Vector3.UP)
			b.raw(Color(0.2, 0.15, 0.1), 0.9)
			b.col.a = 0.4
			b.quad(Vector3(-half.call(z0) * 0.8, 0.06, z0), Vector3(half.call(z0) * 0.8, 0.06, z0), Vector3(half.call(z1) * 0.8, 0.06, z1), Vector3(-half.call(z1) * 0.8, 0.06, z1), Vector3.UP)          # (above the water, or the lake would be in it)
		b.raw(Color(0.33, 0.24, 0.15), 0.8)
		b.col.a = 0.4
		b.box(Vector3(0, 0.14, 0.35), Vector3(1.05, 0.04, 0.26))
		b.box(Vector3(0, 0.14, -0.85), Vector3(0.86, 0.04, 0.22))
		_mesh["boat"] = _done(b, "Boat")
	return _mesh["boat"]


static func oar_mesh() -> ArrayMesh:
	if not _mesh.has("oar"):
		var b = _fresh("Oar")
		b.raw(Color(0.36, 0.27, 0.17), 0.7)
		b.cyl(Vector3(-0.5, 0, 0), Vector3(1.15, 0, 0), 0.022, 6)
		b.box(Vector3(1.35, 0, 0), Vector3(0.5, 0.02, 0.15))
		_mesh["oar"] = _done(b, "Oar")
	return _mesh["oar"]


## A rowing boat with its oars, as a node: get_node("L") and ("R") are the oars.
static func boat_node() -> Node3D:
	var n := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = boat_mesh()
	n.add_child(mi)
	for s: float in [-1.0, 1.0]:
		var o := MeshInstance3D.new()
		o.name = "L" if s < 0.0 else "R"
		o.mesh = oar_mesh()
		o.position = Vector3(s * 0.58, 0.36, 0.05)
		o.rotation = Vector3(0, 0.0 if s > 0.0 else PI, 0) + Vector3(0, 1.25 * s, 0)
		n.add_child(o)
	return n


func _dock(l: Dictionary) -> void:
	var a: Vector3 = l["pos"]
	var b: Vector3 = l["boat"]
	var d := (b - a) * Vector3(1, 0, 1)
	var long := d.length() - 0.9
	var k := Kit.new(_roots[3], "Dock", Vector3(a.x, caves.WATER, a.z), atan2(-d.x, -d.z))
	k.mat(WOOD, "planks", 0.9)
	k.collide(Vector3(0, -1.0, -long * 0.5), Vector3(1.7, 2.6, long))          # (all the way down: nobody gets under it)
	for i in int(long / 0.3):
		k.look(Vector3(0.03 * sin(i * 2.1), 0.26 + 0.01 * sin(i * 5.0), -0.15 - i * 0.3), Vector3(1.7, 0.06, 0.26), Basis(Vector3.UP, 0.03 * sin(i * 3.0)))
	k.mat(OLD, "plain", 0.95)
	for i in 3:
		for s: float in [-0.8, 0.8]:
			var z := -0.3 - (long - 0.6) * i * 0.5
			k.b.cyl(Vector3(s, -4.0, z), Vector3(s, 0.62, z), 0.07, 7)
	k.done()
	var n := boat_node()
	n.position = b
	n.rotation.y = atan2(-d.x, -d.z) + PI * 0.5
	_roots[3].add_child(n)
	boats.append(n)


# ---------------------------------------------------------------- the railway
func _railway() -> void:
	var rail: PackedVector3Array = caves.rail
	var o: Vector3 = caves.ORIGIN
	var beams: Array = []
	var k: Kit = null
	for i in rail.size() - 1:
		if i % 40 == 0:
			if k:
				k.done()
			k = Kit.new(_roots[3], "Rail%d" % i, rail[i])
			k.b.dirt = 0.4
		var a := rail[i] - k.root.position
		var c := rail[i + 1] - k.root.position
		var d := (c - a).normalized()
		var r := d.cross(Vector3.UP).normalized()
		k.mat(Color(0.35, 0.27, 0.22), "plain", 0.42, 0.75)
		for s: float in [-0.42, 0.42]:
			var bs := Basis(r, r.cross(d).normalized() * -1.0, -d)
			k.look((a + c) * 0.5 + r * s + Vector3(0, 0.09, 0), Vector3(0.05, 0.09, a.distance_to(c) + 0.05), Basis(r, d.cross(r) * -1.0, -d) if bs.determinant() < 0.0 else bs)
		beams.append(Transform3D(Basis(r, Vector3.UP, -d), rail[i] + Vector3(0, 0.0, 0)))
		var under: float = rail[i].y - caves.floor_at(caves.local(rail[i]))
		if under > 0.75:                                   # out over the pit: planks to walk on, and what holds them up
			k.mat(OLD, "planks", 0.95)
			k.solid((a + c) * 0.5 + Vector3(0, -0.12, 0), Vector3(1.9, 0.1, a.distance_to(c) + 0.04), Basis(r, d.cross(r) * -1.0, -d) if Basis(r, r.cross(d) * -1.0, -d).determinant() < 0.0 else Basis(r, r.cross(d) * -1.0, -d))
			if i % 4 == 0:
				k.mat(WOOD, "planks", 0.95)
				for s: float in [-1.0, 1.0]:
					var foot := a + r * s * (0.9 + under * 0.09)
					var low: float = caves.floor_at(caves.local(foot + k.root.position)) - k.root.position.y - 0.3
					k.b.cyl(a + r * s * 0.8 + Vector3(0, -0.12, 0), Vector3(foot.x, low, foot.z), 0.11, 7)
					for h in range(1, int(under / 2.4) + 1):
						var y := a.y - h * 2.4
						k.b.cyl(Vector3(a.x, y, a.z) + r * s * 1.05, Vector3(a.x, y + 2.0, a.z) - r * s * 0.95, 0.05, 5)
		elif i % 7 == 3 and i > 16 and i < rail.size() - 12:          # timber to hold the roof up
			var q: Vector2 = caves.local(rail[i])
			if caves.inside(q) > 1.7 and caves.inside(q) < 3.6 and caves._of(caves._h, q) < 5.0:
				k.mat(WOOD * (0.8 + 0.3 * sin(i * 1.7)), "planks", 0.95)
				var top := 2.85 + 0.12 * sin(i * 2.3)
				for s: float in [-1.0, 1.0]:
					k.b.cyl(a + r * s * 1.85 + Vector3(0, -0.4, 0), a + r * s * 1.62 + Vector3(0, top, 0), 0.12, 7)
				k.b.cyl(a - r * 1.95 + Vector3(0, top + 0.06, 0), a + r * 1.95 + Vector3(0, top + 0.02, 0), 0.13, 7)
	if k:
		k.done()
	var b = _fresh("Sleeper")
	b.raw(OLD, 0.95)
	b.col.a = 0.4
	b.box(Vector3(0, 0.0, 0), Vector3(1.35, 0.1, 0.22))
	var m := _done(b, "Sleeper")
	for i in range(0, beams.size(), 60):
		_multi(m, beams.slice(i, i + 60), _roots[3], 70.0, false)
		(_roots[3].get_child(_roots[3].get_child_count() - 1) as GeometryInstance3D).material_override = null
	# a buffer at each end, and a cart waiting
	for e in 2:
		var at := rail[0] if e == 0 else rail[-1]
		var d := (rail[1] - rail[0]) if e == 0 else (rail[-2] - rail[-1])
		var bk := Kit.new(_roots[3], "Buffer", at, atan2(-d.x, -d.z))
		bk.mat(WOOD, "planks", 0.9)
		bk.solid(Vector3(0, 0.6, 0.35), Vector3(1.7, 0.3, 0.3))
		for s: float in [-0.6, 0.6]:
			bk.solid(Vector3(s, 0.3, 0.55), Vector3(0.2, 0.9, 0.2))
		bk.done()
		var c := cart_node()
		c.position = at + d.normalized() * 2.2
		c.rotation.y = atan2(-d.x, -d.z)
		_roots[3].add_child(c)
		carts.append(c)


static func cart_node() -> Node3D:
	if not _mesh.has("cart"):
		var b = _fresh("Cart")
		b.dirt = 0.7
		b.raw(Color(0.27, 0.2, 0.16), 0.55, 0.6)
		b.col.a = 0.5
		var lo := 0.36
		var hi := 0.98
		for k in 2:                                       # a tub, wider at the top: outside, and inside
			var t := 0.05 * k
			var p := [Vector3(-0.42 + t, lo + t, -0.62 + t), Vector3(0.42 - t, lo + t, -0.62 + t), Vector3(0.42 - t, lo + t, 0.62 - t), Vector3(-0.42 + t, lo + t, 0.62 - t)]
			var q := [Vector3(-0.58 + t, hi, -0.82 + t), Vector3(0.58 - t, hi, -0.82 + t), Vector3(0.58 - t, hi, 0.82 - t), Vector3(-0.58 + t, hi, 0.82 - t)]
			for i in 4:
				var j := (i + 1) % 4
				var mid: Vector3 = (p[i] + p[j]) * 0.5 * Vector3(1, 0, 1)
				b.quad(p[i], p[j], q[j], q[i], mid * (1.0 if k == 0 else -1.0))
			b.quad(p[0], p[1], p[2], p[3], Vector3.DOWN if k == 0 else Vector3.UP)
		b.raw(Color(0.36, 0.3, 0.26), 0.4, 0.8)
		for i in 4:
			var c0: Vector3 = [Vector3(-0.58, hi, -0.82), Vector3(0.58, hi, -0.82), Vector3(0.58, hi, 0.82), Vector3(-0.58, hi, 0.82)][i]
			var c1: Vector3 = [Vector3(0.58, hi, -0.82), Vector3(0.58, hi, 0.82), Vector3(-0.58, hi, 0.82), Vector3(-0.58, hi, -0.82)][i]
			b.cyl(c0, c1, 0.035, 6)
		b.raw(Color(0.12, 0.11, 0.11), 0.5, 0.7)
		b.box(Vector3(0, 0.3, 0), Vector3(0.7, 0.1, 1.2))
		for z: float in [-0.42, 0.42]:
			for s: float in [-1.0, 1.0]:
				b.cyl(Vector3(s * 0.38, 0.16, z), Vector3(s * 0.46, 0.16, z), 0.16, 14)
		_mesh["cart"] = _done(b, "Cart")
	var n := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh["cart"]
	n.add_child(mi)
	return n


# ---------------------------------------------------------------- what the miners left
## A round clock. h: hour, m: minutes; r: how big. It faces -Z.
static func clock(b, at: Vector3, r: float, h: float, m: float, case := Color(0.16, 0.12, 0.08), face := Color(0.72, 0.68, 0.54), glow := 0.02) -> void:
	b.raw(case, 0.5, 0.5)
	b.cyl(at + Vector3(0, 0, r * 0.34), at, r * 1.08, 24)
	b.raw(face, 0.6, 0.0, glow)
	b.cyl(at, at - Vector3(0, 0, r * 0.03), r * 0.97, 24)
	b.raw(Color(0.05, 0.04, 0.035), 0.6)
	for i in 12:
		var a := TAU * i / 12.0
		var o := Vector3(sin(a), cos(a), 0)
		b.push_at(at + o * r * 0.82 - Vector3(0, 0, r * 0.045), Basis(Vector3.BACK, -a))
		b.box(Vector3.ZERO, Vector3(r * (0.075 if i % 3 == 0 else 0.035), r * 0.17, r * 0.02))
		b.pop()
	for e: Array in [[TAU * (h + m / 60.0) / 12.0, 0.5, 0.085], [TAU * m / 60.0, 0.76, 0.055]]:
		b.push_at(at - Vector3(0, 0, r * 0.07), Basis(Vector3.FORWARD, e[0]))
		b.box(Vector3(0, r * float(e[1]) * 0.42, 0), Vector3(r * float(e[2]), r * float(e[1]), r * 0.02))
		b.pop()
	b.cyl(at, at - Vector3(0, 0, r * 0.1), r * 0.07, 10)


static func text(to: Node3D, s: String, at: Vector3, yaw: float, size: float, c: Color) -> Label3D:
	var l := Label3D.new()
	l.text = s
	l.font_size = 96
	l.outline_size = 0
	l.pixel_size = size / 96.0
	l.modulate = c
	l.shaded = true
	l.double_sided = false
	l.position = at
	l.rotation.y = yaw
	to.add_child(l)
	return l


func _stations() -> void:
	var o: Vector3 = caves.ORIGIN
	for e in 2:
		var p := Vector2(49.5, 149.6) if e == 0 else Vector2(233.5, 181.0)
		var to := Vector2(44, 156) if e == 0 else Vector2(241, 186)
		var at: Vector3 = caves.world(p)
		var yaw := atan2(-(to.x - p.x), -(to.y - p.y))
		var k := Kit.new(_roots[3], "Clock", at, yaw)
		k.mat(RUST, "plain", 0.55, 0.6)
		k.solid(Vector3(0, 1.4, 0), Vector3(0.14, 2.9, 0.14))
		clock(k.b, Vector3(0, 3.15, -0.1), 0.5, 5.0, 59.0, Color(0.2, 0.13, 0.08), Color(0.75, 0.7, 0.55), 0.09)
		k.mat(OLD, "planks", 0.9)
		k.look(Vector3(0, 2.28, -0.12), Vector3(1.9, 0.46, 0.06))
		text(k.root, "SHIFT ENDS AT 6:00", Vector3(0, 2.36, -0.16), PI, 0.17, Color(0.85, 0.78, 0.6))
		text(k.root, "nobody goes home before the bell", Vector3(0, 2.17, -0.16), PI, 0.085, Color(0.7, 0.62, 0.45))
		k.done()
	for l: Dictionary in caves.lockers:
		var k := Kit.new(_roots[3], "Lockers", l["pos"], l["yaw"])
		for i in 3:
			k.mat(Color(0.17, 0.23, 0.22) * (0.85 + 0.15 * i), "plain", 0.5, 0.5)
			k.solid(Vector3(-0.56 + i * 0.56, 0.95, 0), Vector3(0.54, 1.9, 0.5))
			k.mat(Color(0.06, 0.07, 0.07), "plain", 0.6)
			for j in 4:
				k.look(Vector3(-0.56 + i * 0.56, 1.5 + j * 0.06, -0.255), Vector3(0.26, 0.02, 0.01))
			k.look(Vector3(-0.36 + i * 0.56, 1.0, -0.26), Vector3(0.03, 0.12, 0.02))
		k.done()
	# crates, barrels and helmets on hooks
	var k := Kit.new(_roots[3], "Left", caves.world(Vector2(44, 155)))
	for e: Array in [[-6.5, -6.4, 0.7, 0.3], [-5.6, -6.9, 0.55, 0.9], [-6.2, -6.5, 0.5, 0.1], [6.8, 5.6, 0.8, 0.5], [7.3, 4.5, 0.6, 1.2]]:
		var y: float = caves.floor_at(Vector2(44 + e[0], 155 + e[1])) - k.root.position.y
		k.mat(WOOD, "planks", 0.9)
		k.solid(Vector3(e[0], y + float(e[2]) * 0.5 + (0.68 if e[3] == 0.1 else 0.0), e[1]), Vector3.ONE * float(e[2]), Basis(Vector3.UP, e[3]))
	k.done()
	for e in 2:                                            # the old lift: a cage at the bottom, and one at the top
		var at: Vector3 = caves.cage_top if e == 0 else caves.cage
		var to: Vector3 = caves.world(Vector2(44, 137)) if e == 0 else caves.world(Vector2(212, 90))
		var ck := Kit.new(_roots[3], "Cage", at, atan2(-(to.x - at.x), -(to.z - at.z)))
		ck.mat(RUST, "plain", 0.5, 0.65)
		ck.solid(Vector3(0, 0.02, 0), Vector3(1.9, 0.14, 1.9))
		ck.look(Vector3(0, 2.45, 0), Vector3(1.9, 0.1, 1.9))
		for x: float in [-0.9, 0.9]:
			for z: float in [-0.9, 0.9]:
				ck.look(Vector3(x, 1.2, z), Vector3(0.09, 2.5, 0.09))
		for i in 9:
			ck.look(Vector3(-0.9 + i * 0.225, 1.2, 0.9), Vector3(0.025, 2.4, 0.025))
			for x: float in [-0.9, 0.9]:
				ck.look(Vector3(x, 1.2, -0.9 + i * 0.225), Vector3(0.025, 2.4, 0.025))
		ck.collide(Vector3(0, 1.2, 0.92), Vector3(1.9, 2.4, 0.08))
		for x: float in [-0.92, 0.92]:
			ck.collide(Vector3(x, 1.2, 0), Vector3(0.08, 2.4, 1.9))
		ck.glow(Color(0.9, 0.12, 0.06), 0.35)
		ck.b.cyl(Vector3(0.0, 1.25, 0.86), Vector3(0.0, 1.25, 0.78), 0.09, 14)
		text(ck.root, "UP" if e == 1 else "DOWN", Vector3(0, 1.5, 0.84), 0.0 + PI, 0.16, Color(0.9, 0.8, 0.6))
		ck.done()


# ---------------------------------------------------------------- the crystal hall
func _hall() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 5
	for e: Dictionary in caves.pillars:
		var k := Kit.new(_roots[3], "Pillar", e["pos"], e["yaw"])
		k.body.set_meta("pillar", true)
		var w: float = e["r"]
		var h: float = e["h"]
		prism(k.b, Vector3.ZERO, Vector3(0.08, 1, 0.05).normalized(), h, w * 0.72, Color(0.42, 0.26, 0.86), 0.2)
		for i in 7:
			var a := TAU * i / 7.0 + r.randf()
			var d := Vector3(cos(a) * r.randf_range(0.2, 0.55), 1.0, sin(a) * r.randf_range(0.2, 0.55)).normalized()
			prism(k.b, Vector3(cos(a), 0, sin(a)) * w * 0.55, d, h * r.randf_range(0.25, 0.62), w * r.randf_range(0.2, 0.4), Color(0.5, 0.32, 0.95).lerp(Color(0.35, 0.5, 1.0), r.randf()), 0.24)
		var cs := CollisionShape3D.new()
		var sh := CylinderShape3D.new()
		sh.radius = w
		sh.height = h
		cs.shape = sh
		cs.position.y = h * 0.5
		k.body.add_child(cs)
		k.done().material_override = caves.gem


# ---------------------------------------------------------------- the mouths, out in the forest
## Rocks among the trees with a dark hole in them. The mine's has timber round it, a sign, and rails coming out.
func mouth(c: Dictionary, forest: Node3D) -> void:
	var big: bool = c["i"] == 3
	var root := Node3D.new()
	root.name = "Mouth%d" % c["i"]
	root.position = c["door"]
	root.rotation.y = c["yaw"]
	forest.add_child(root)
	var r := RandomNumberGenerator.new()
	r.seed = int(c["i"]) * 31 + int(c["door"].x) * 7
	var n3: FastNoiseLite = caves._n3
	var k := 1.3 if big else 1.0
	var rad := 2.0 if big else 1.42
	var blobs: Array = [[Vector3(0, 0.5, 3.2 * k), Vector3(4.2, 3.5, 4.0) * k]]
	for i in 7:                                            # boulders leaning against it
		var a := lerpf(-2.6, 2.6, i / 6.0) + PI * 0.5
		blobs.append([Vector3(cos(a) * 3.7 * k, 0.1, 3.2 * k + sin(a) * 3.3 * k), Vector3.ONE * r.randf_range(0.9, 1.7) * k])
	for s: float in [-1.0, 1.0]:
		blobs.append([Vector3(s * (rad + 1.0), 0.3, -0.2), Vector3(1.1, r.randf_range(1.0, 1.7), 1.2) * k])
	var seed_ := float(c["i"]) * 40.0
	var shape := func(p: Vector3) -> float:
		var d := 99.0
		for b: Array in blobs:
			var q: Vector3 = (p - b[0]) / b[1]
			d = minf(d, (q.length() - 1.0) * minf(b[1].x, b[1].y))
		d += n3.get_noise_3d(p.x * 2.2 + seed_, p.y * 2.2, p.z * 2.2) * 1.25 + n3.get_noise_3d(p.x * 0.8, p.y * 0.8 + seed_, p.z * 0.8) * 1.3
		var t := Vector2(p.x, (p.y - rad * 0.62) * 0.92).length()
		if p.z > 3.4 * k:
			t = maxf(t, rad + p.z - 3.4 * k)
		return maxf(d, rad - t + n3.get_noise_3d(p.x * 3.0, p.y * 3.0 + seed_, p.z * 3.0) * 0.3)
	var col := func(p: Vector3) -> Color:
		var dim := smoothstep(-0.6, 2.4 * k, p.z) * (1.0 - smoothstep(rad + 0.25, rad + 0.7, Vector2(p.x, p.y - rad * 0.6).length()))
		var g := lerpf(1.0, 0.02, dim)
		return Color(g, g, g, 0.35)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.set_meta("mouth", c["i"])
	root.add_child(body)
	for e: Dictionary in Rocks.lump(Vector3(-6.2, -2.4, -2.6) * k, Vector3(6.2, 5.4, 8.8) * k, 0.55, shape, col):
		caves._put_rock(e, caves._mossy, root, body)
	# the dark at the back of it, and on the ground
	var black := StandardMaterial3D.new()
	black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	black.albedo_color = Color.BLACK
	black.vertex_color_use_as_albedo = true
	black.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	black.cull_mode = BaseMaterial3D.CULL_DISABLED
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var g := func(x: float, z: float) -> Vector3:
		var w := root.transform * Vector3(x, 0, z)
		return Vector3(x, forest.ground(w.x, w.z) - root.position.y + 0.035, z)
	for i in 10:
		for j in 8:
			for q: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
				var x := lerpf(-rad - 0.5, rad + 0.5, (j + q.x) / 8.0)
				var z := lerpf(-1.4, 4.4 * k, (i + q.y) / 10.0)
				st.set_color(Color(0, 0, 0, smoothstep(-1.4, 1.9 * k, z)))
				st.add_vertex(g.call(x, z))
	for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		st.set_color(Color.BLACK)
		st.add_vertex(Vector3(q.x * (rad + 0.6), rad * 0.6 + q.y * (rad + 0.8), 2.7 * k))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = black
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	# cold air creeping out: if you look for it, that's how you find one
	var fog := CPUParticles3D.new()
	fog.amount = 9
	fog.lifetime = 7.0
	fog.preprocess = 6.0
	fog.direction = Vector3(0, 0.02, -1)
	fog.spread = 16.0
	fog.gravity = Vector3(0, -0.012, 0)
	fog.initial_velocity_min = 0.35
	fog.initial_velocity_max = 0.7
	fog.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	fog.emission_box_extents = Vector3(rad * 0.6, 0.2, 0.3)
	fog.scale_amount_min = 1.2
	fog.scale_amount_max = 2.6
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.75, 0.82, 0.86, 0.0))
	ramp.set_color(1, Color(0.75, 0.82, 0.86, 0.0))
	ramp.add_point(0.25, Color(0.6, 0.68, 0.74, 0.05))
	fog.color_ramp = ramp
	var qm := QuadMesh.new()
	qm.size = Vector2.ONE * 1.3
	fog.mesh = qm
	fog.material_override = mist()
	fog.position = Vector3(0, 0.45, 0.8)
	fog.visibility_range_end = 60.0
	root.add_child(fog)
	if big:
		_portal(root, rad, g)
	for a: float in [0.0, 2.2, 4.4]:                       # nothing grows in the way
		var w := root.transform * Vector3(0, 0, -a)
		forest._bare.append([Vector2(w.x, w.z), 2.1 * k])
	var w2 := root.transform * Vector3(0, 0, 3.2 * k)
	forest._bare.append([Vector2(w2.x, w2.z), 4.6 * k])


static var _mist: StandardMaterial3D

## A soft puff of mist.
static func mist() -> StandardMaterial3D:
	if _mist == null:
		_mist = StandardMaterial3D.new()
		_mist.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mist.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		_mist.billboard_keep_scale = true
		_mist.vertex_color_use_as_albedo = true
		_mist.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
		_mist.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mist.proximity_fade_enabled = true
		_mist.proximity_fade_distance = 0.6
		var g := GradientTexture2D.new()
		var gr := Gradient.new()
		gr.set_color(0, Color(1, 1, 1, 1))
		gr.set_color(1, Color(1, 1, 1, 0))
		g.gradient = gr
		g.fill = GradientTexture2D.FILL_RADIAL
		g.fill_from = Vector2(0.5, 0.5)
		g.fill_to = Vector2(0.5, 0.02)
		_mist.albedo_texture = g
	return _mist


func _portal(root: Node3D, rad: float, ground: Callable) -> void:
	var k := Kit.new(root, "Portal")
	k.b.dirt = 1.0
	k.mat(WOOD, "planks", 0.95)
	var h := rad * 1.62
	for s: float in [-1.0, 1.0]:
		k.solid(Vector3(s * (rad + 0.02), h * 0.5 - 0.3, -1.25), Vector3(0.34, h + 0.6, 0.34), Basis(Vector3.BACK, s * 0.05))
		k.look(Vector3(s * (rad - 0.5), h - 0.42, -1.25), Vector3(1.25, 0.16, 0.16), Basis(Vector3.BACK, -s * 0.75))
	k.solid(Vector3(0, h + 0.1, -1.25), Vector3(rad * 2.0 + 1.1, 0.36, 0.38), Basis(Vector3.BACK, 0.02))
	k.look(Vector3(0.1, h + 0.62, -1.32), Vector3(2.5, 0.62, 0.07), Basis(Vector3.BACK, -0.05))
	text(k.root, "THE OLD MINE", Vector3(0.1, h + 0.7, -1.38), PI, 0.25, Color(0.86, 0.8, 0.62)).rotation.z = 0.05
	text(k.root, "closed: the shift never ended", Vector3(0.1, h + 0.45, -1.38), PI, 0.11, Color(0.75, 0.67, 0.48)).rotation.z = 0.05
	k.mat(Color(0.35, 0.27, 0.22), "plain", 0.5, 0.7)
	for i in 9:                                            # rails, coming out and going nowhere
		var z := 1.6 - i * 0.9
		var a: Vector3 = ground.call(0.0, z)
		var b: Vector3 = ground.call(0.0, z - 0.9)
		for s: float in [-0.42, 0.42]:
			k.b.cyl(a + Vector3(s, 0.1, 0), b + Vector3(s + (0.1 * (i - 5) if i > 5 else 0.0), 0.1, 0), 0.03, 4)
	k.mat(OLD, "planks", 0.95)
	for i in 10:
		k.look((ground.call(0.0, 1.4 - i * 0.85) as Vector3) + Vector3(0, 0.02, 0), Vector3(1.3, 0.09, 0.2), Basis(Vector3.UP, 0.06 * sin(i * 3.0)))
	k.done()
	var c := cart_node()                                   # one that's fallen over
	var at: Vector3 = ground.call(2.6, -4.6)
	c.position = at + Vector3(0, 0.52, 0)
	c.rotation = Vector3(0.05, 0.6, 1.5)
	root.add_child(c)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(1.3, 1.2, 1.7)
	cs.shape = sh
	cs.position = Vector3(0, 0.55, 0)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.add_child(cs)
	c.add_child(body)


# ---------------------------------------------------------------- every frame, while you're down there
func tick(delta: float, eye: Vector3, day: float, _hour: float) -> void:
	_t += delta
	var c: int = caves.cave_at(eye)
	for i in 4:
		_roots[i].visible = i == c
	for e: Array in _days:
		(e[0] as StandardMaterial3D).albedo_color = Color(0.03, 0.045, 0.07).lerp(Color(0.62, 0.72, 0.74), day)
		(e[1] as OmniLight3D).light_color = Color(0.35, 0.5, 0.8).lerp(Color(0.85, 0.95, 0.95), day)
		(e[1] as OmniLight3D).light_energy = lerpf(0.12, 1.5, day)
	for e: Array in _lights:
		var l: OmniLight3D = e[0]
		if e[3] in ["bulb", "hang"]:
			var n: int = e[4]
			var f := 1.0
			if power < 0.5:                                # old wires: they flicker, and some have given up
				f = 0.0 if n % 5 == 3 else (1.0 if sin(_t * 1.7 + n * 2.1) + sin(_t * 23.0 + n) * 0.4 > -0.75 else 0.15)
			l.light_energy = float(e[1]) * f * lerpf(1.0, 1.7, power)
			l.light_color = (e[2] as Color).lerp(Color(1.0, 0.1, 0.04), alarm * (0.6 + 0.4 * sin(_t * 5.0)))
	if _water:
		_water.set_shader_parameter("wake", _wakes)
	for i in boats.size():
		(boats[i] as Node3D).position.y = caves.WATER + 0.03 * sin(_t * 1.1 + i * 2.0)
		(boats[i] as Node3D).rotation.z = 0.025 * sin(_t * 0.9 + i)
