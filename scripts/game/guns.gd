extends RefCounted
## What you hold, made to be looked at from close up: pistol, shotgun, machine pistol, rifle, harpoon gun, axe, and the
## gloved hands on them. Forward is -Z, up is +Y. The sights are at the heights player._show_hands expects (`line`).
## Textures (steel, wood, leather...) are shaders/gun.gdshader. How others look with a gun is War Front's (people.gd).

const Kit := preload("res://scripts/game/kit.gd")
const STEEL := 0.1
const WOOD := 0.2
const PLASTIC := 0.3
const LEATHER := 0.4
const CLOTH := 0.5
const BRASS := 0.6
const BARE := 0.7
const ROPE := 0.8
const PAINT := 0.9
const IDS := ["pistol", "shotgun", "smg", "rifle", "harpoon", "axe"]

static var _mat: ShaderMaterial
static var _meshes := {}


static func material() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = preload("res://shaders/gun.gdshader")
	return _mat


## One of them, as a node with a "Gun" in it; meta "muzzle" is where the bullets come out.
static func build(id: String) -> Node3D:
	var n := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.name = "Gun"
	var e := _mesh(id)
	mi.mesh = e[0]
	n.add_child(mi)
	n.set_meta("muzzle", e[1])
	return n


static func hands(id: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "Hands"
	mi.mesh = _mesh("hands_" + id)[0]
	return mi


static func _mesh(key: String) -> Array:
	if not _meshes.has(key):
		var b := Kit.MM.MB.new()
		b.dirt_top = 100000.0                 # (here "dirt" is how worn the edges are, the same all over)
		var muzzle := Vector3.ZERO
		if key.begins_with("hands_"):
			_hands(b, key.substr(6))
		else:
			match key:
				"pistol": muzzle = _pistol(b)
				"shotgun": muzzle = _shotgun(b)
				"smg": muzzle = _smg(b)
				"rifle": muzzle = _rifle(b)
				"harpoon": muzzle = _harpoon(b)
				"crossbow": muzzle = _crossbow(b)
				"flamer": muzzle = _flamer(b)
				"pick": muzzle = _axe(b, true)
				"camera": muzzle = _camera(b)
				_: muzzle = _axe(b)
		var m := b.commit(key)
		for i in m.get_surface_count():
			m.surface_set_material(i, material())
		_meshes[key] = [m, muzzle]
	return _meshes[key]


# ---------------------------------------------------------------- tools
static func _m(b, kind: float, c: Color, rough := 0.45, metal := 0.0, wear := 1.0, glow := 0.0) -> void:
	b.raw(c, rough, metal, glow)
	b.col.a = kind
	b.dirt = wear


static func _steel(b, shade := 0.16, wear := 1.0) -> void:
	_m(b, STEEL, Color(shade, shade * 1.02, shade * 1.08), 0.38, 0.82, wear)


static func _dark(b) -> void:
	_m(b, PLASTIC, Color(0.012, 0.012, 0.012), 0.95, 0.0, 0.0)


static func _wood(b, c := Color(0.42, 0.23, 0.11)) -> void:
	_m(b, WOOD, c, 0.42, 0.0, 1.0)


## A barrel you can look down.
static func _barrel(b, a: Vector3, c: Vector3, r: float, bore: float, segs := 18) -> void:
	var l := a.distance_to(c)
	b.lathe_on(a, (c - a).normalized(), PackedVector2Array([Vector2(r, 0.0), Vector2(r, l - r * 0.18), Vector2(r * 0.86, l), Vector2(bore, l), Vector2(bore, l - 0.03)]), segs)
	var s: Array = b.state()
	_dark(b)
	b.cyl(a.lerp(c, 1.0 - 0.029 / l), a.lerp(c, 1.0 - 0.028 / l), bore, segs)
	b.restore(s)


## A row of dark slots.
static func _slots(b, from: Vector3, step: Vector3, n: int, size: Vector3) -> void:
	var s: Array = b.state()
	_dark(b)
	for i in n:
		b.box(from + step * i, size)
	b.restore(s)


## A bent rod through these points.
static func _rod(b, pts: Array, r: float, segs := 8) -> void:
	for i in pts.size() - 1:
		b.cyl(pts[i], pts[i + 1], r, segs, false)
	for q: Vector3 in pts:
		b.sphere(q, r, segs, 4)


static func _screw(b, p: Vector3, side: float, r := 0.0042) -> void:
	var s: Array = b.state()
	_steel(b, 0.3)
	b.cyl(p, p + Vector3(side * 0.0016, 0, 0), r, 12)
	_dark(b)
	b.box(p + Vector3(side * 0.0017, 0, 0), Vector3(0.0004, r * 0.34, r * 1.7))
	b.restore(s)


## A trigger, and the bow round it, under the point `o`.
static func _trigger(b, o: Vector3, long := 0.062, deep := 0.034) -> void:
	_steel(b, 0.13)
	_rod(b, [o + Vector3(0, 0, -long * 0.5), o + Vector3(0, -deep * 0.72, -long * 0.5), o + Vector3(0, -deep, -long * 0.28), o + Vector3(0, -deep, long * 0.18), o + Vector3(0, -deep * 0.55, long * 0.5)], 0.0032)
	_steel(b, 0.3)
	_rod(b, [o + Vector3(0, 0.002, 0.004), o + Vector3(0, -deep * 0.35, -0.002), o + Vector3(0, -deep * 0.72, -0.006)], 0.0034, 6)


## A pistol grip: panels, and a cap. o: its top.
static func _grip(b, o: Vector3, tilt: float, long: float, wide: float, deep: float, kind := PLASTIC, c := Color(0.06, 0.058, 0.055)) -> void:
	b.push_at(o, Basis(Vector3.RIGHT, tilt))
	_m(b, STEEL, Color(0.12, 0.12, 0.13), 0.4, 0.8)
	b.bbox(Vector3(0, -long * 0.5, 0), Vector3(wide * 0.72, long, deep), 0.006)
	_m(b, kind, c, 0.55 if kind == PLASTIC else 0.42)
	for s: float in [-1.0, 1.0]:
		b.bbox(Vector3(s * wide * 0.36, -long * 0.5, 0.001), Vector3(wide * 0.34, long * 0.88, deep * 0.86), 0.005)
		_screw(b, Vector3(s * wide * 0.53, -long * 0.16, 0.002), s, 0.0036)
		_screw(b, Vector3(s * wide * 0.53, -long * 0.82, 0.002), s, 0.0036)
		_m(b, kind, c * 0.7, 0.7)
		for i in 7:                              # ridges to hold on to
			b.bbox(Vector3(s * wide * 0.53, -long * (0.27 + 0.075 * i), 0.002), Vector3(0.0022, 0.0034, deep * 0.74), 0.0008)
		_m(b, kind, c, 0.55 if kind == PLASTIC else 0.42)
	_steel(b, 0.1)
	b.bbox(Vector3(0, -long - 0.003, 0.002), Vector3(wide * 0.95, 0.01, deep * 1.08), 0.003)
	b.pop()


# ---------------------------------------------------------------- the guns
static func _pistol(b) -> Vector3:
	_steel(b, 0.17)                               # the slide
	b.bbox(Vector3(0, 0.073, -0.062), Vector3(0.031, 0.034, 0.214), 0.0055)
	b.bbox(Vector3(0, 0.0905, -0.062), Vector3(0.017, 0.004, 0.2), 0.0015)
	for s: float in [-1.0, 1.0]:
		_slots(b, Vector3(s * 0.0155, 0.073, 0.038), Vector3(0, 0, -0.0062), 7, Vector3(0.0012, 0.026, 0.0026))
		_slots(b, Vector3(s * 0.0155, 0.073, -0.128), Vector3(0, 0, -0.0062), 4, Vector3(0.0012, 0.024, 0.0026))
		_slots(b, Vector3(s * 0.0152, 0.0565, -0.062), Vector3.ZERO, 1, Vector3(0.0012, 0.0014, 0.2))
	_dark(b)                                      # where the shells come out, with the barrel shining in it
	b.box(Vector3(0.0085, 0.0862, -0.055), Vector3(0.0155, 0.0102, 0.043))
	_m(b, BARE, Color(0.55, 0.54, 0.52), 0.3, 0.95)
	b.bbox(Vector3(0.0072, 0.0855, -0.055), Vector3(0.0155, 0.0105, 0.04), 0.002)
	_barrel(b, Vector3(0, 0.0735, -0.15), Vector3(0, 0.0735, -0.1785), 0.0088, 0.0056, 16)
	_steel(b, 0.2)
	b.cyl(Vector3(0, 0.0595, -0.15), Vector3(0, 0.0595, -0.1705), 0.0055, 12)
	_steel(b, 0.1)                                # the frame
	b.bbox(Vector3(0, 0.0445, -0.052), Vector3(0.026, 0.024, 0.186), 0.004)
	b.bbox(Vector3(0, 0.032, -0.1), Vector3(0.021, 0.013, 0.08), 0.003)
	_slots(b, Vector3(0, 0.0258, -0.085), Vector3(0, 0, -0.011), 4, Vector3(0.0225, 0.003, 0.0035))
	_grip(b, Vector3(0, 0.036, 0.022), -0.24, 0.112, 0.033, 0.046, WOOD, Color(0.33, 0.16, 0.075))
	_trigger(b, Vector3(0, 0.032, -0.022), 0.052, 0.03)
	_steel(b, 0.28)                               # the hammer, the catches
	b.push_at(Vector3(0, 0.069, 0.05), Basis(Vector3.RIGHT, -0.55))
	b.bbox(Vector3(0, 0.006, 0), Vector3(0.0085, 0.021, 0.0075), 0.002)
	b.sphere(Vector3(0, 0.017, 0.002), 0.0052, 10, 6)
	b.pop()
	b.bbox(Vector3(-0.0145, 0.05, 0.012), Vector3(0.0045, 0.0055, 0.026), 0.0014)
	b.bbox(Vector3(-0.0145, 0.049, -0.03), Vector3(0.004, 0.005, 0.03), 0.0014)
	b.cyl(Vector3(0.013, 0.047, -0.045), Vector3(0.0165, 0.047, -0.045), 0.0036, 10)
	_steel(b, 0.08)                               # sights: a notch, and a post with an orange dot
	for s: float in [-1.0, 1.0]:
		b.bbox(Vector3(s * 0.0068, 0.0958, 0.036), Vector3(0.0066, 0.0095, 0.008), 0.0012)
	b.bbox(Vector3(0, 0.0918, 0.036), Vector3(0.02, 0.0035, 0.008), 0.0008)
	b.bbox(Vector3(0, 0.0952, -0.156), Vector3(0.0042, 0.0098, 0.0085), 0.001)
	_m(b, 0.0, Color(1.0, 0.36, 0.05), 0.5, 0.0, 0.0, 0.1)
	b.sphere(Vector3(0, 0.0968, -0.1512), 0.0017, 8, 5)
	return Vector3(0, 0.0735, -0.18)


static func _shotgun(b) -> Vector3:
	_steel(b, 0.2)                                # the receiver, with a bit of engraving
	b.bbox(Vector3(0, 0.052, 0.0), Vector3(0.042, 0.074, 0.225), 0.009)
	for s: float in [-1.0, 1.0]:
		_slots(b, Vector3(s * 0.0212, 0.078, 0.0), Vector3.ZERO, 1, Vector3(0.0008, 0.0012, 0.19))
		_slots(b, Vector3(s * 0.0212, 0.03, 0.0), Vector3.ZERO, 1, Vector3(0.0008, 0.0012, 0.19))
		for i in 3:
			_screw(b, Vector3(s * 0.0208, 0.036, -0.08 + 0.08 * i), s)
	_dark(b)
	b.box(Vector3(0.0192, 0.062, -0.03), Vector3(0.005, 0.024, 0.075))
	_m(b, BARE, Color(0.5, 0.49, 0.47), 0.3, 0.95)
	b.bbox(Vector3(0.018, 0.062, -0.022), Vector3(0.005, 0.02, 0.056), 0.002)
	_dark(b)
	b.box(Vector3(0, 0.0145, -0.045), Vector3(0.024, 0.004, 0.085))
	_steel(b, 0.15)                               # the barrel with its rib, and the tube the shells go in
	_barrel(b, Vector3(0, 0.07, -0.1), Vector3(0, 0.07, -0.68), 0.0148, 0.0105, 22)
	b.bbox(Vector3(0, 0.0875, -0.385), Vector3(0.0075, 0.003, 0.55), 0.0008)
	for i in 12:
		b.box(Vector3(0, 0.085, -0.135 - i * 0.045), Vector3(0.0035, 0.004, 0.006))
	b.cyl(Vector3(0, 0.036, -0.1), Vector3(0, 0.036, -0.585), 0.0138, 18)
	_steel(b, 0.3)
	b.lathe_on(Vector3(0, 0.036, -0.585), Vector3.FORWARD, PackedVector2Array([Vector2(0.0155, 0.0), Vector2(0.0155, 0.016), Vector2(0.012, 0.022), Vector2(0.0, 0.023)]), 18)
	b.bbox(Vector3(0, 0.053, -0.6), Vector3(0.026, 0.05, 0.014), 0.004)
	_m(b, BRASS, Color(0.85, 0.62, 0.25), 0.3, 0.95, 0.0, 0.02)
	b.sphere(Vector3(0, 0.0925, -0.662), 0.0032, 10, 6)
	_wood(b)                                      # the pump: grooves all along it
	var prof := PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.019, 0.0), Vector2(0.0245, 0.006)])
	for i in 9:
		var z := 0.014 + i * 0.017
		prof.append_array(PackedVector2Array([Vector2(0.0255, z), Vector2(0.0255, z + 0.008), Vector2(0.0225, z + 0.0105), Vector2(0.0225, z + 0.0145)]))
	prof.append_array(PackedVector2Array([Vector2(0.0245, 0.172), Vector2(0.019, 0.178), Vector2(0.0, 0.178)]))
	b.lathe_on(Vector3(0, 0.036, -0.25), Vector3.FORWARD, prof, 20)
	b.push_at(Vector3(0, 0.05, 0.108), Basis(Vector3.RIGHT, 0.17))          # the stock
	b.loft([_oval(0.019, 0.03, 0.0, 0.0), _oval(0.016, 0.024, -0.012, 0.05), _oval(0.0175, 0.034, -0.026, 0.13), _oval(0.0205, 0.05, -0.034, 0.23), _oval(0.021, 0.058, -0.038, 0.3)], true, true, true)
	_m(b, PLASTIC, Color(0.1, 0.045, 0.03), 0.9)
	b.loft([_oval(0.0212, 0.0585, -0.038, 0.3), _oval(0.0212, 0.0585, -0.038, 0.322)], true, true, true)
	b.pop()
	_wood(b)
	b.push_at(Vector3(0, 0.016, 0.1), Basis(Vector3.RIGHT, -0.62))
	b.bbox(Vector3(0, -0.03, 0.0), Vector3(0.033, 0.085, 0.042), 0.013)
	b.pop()
	_trigger(b, Vector3(0, 0.017, 0.045), 0.07, 0.036)
	for i in 5:                                   # spare shells on its side
		var z := -0.062 + i * 0.026
		_m(b, PLASTIC, Color(0.5, 0.045, 0.03), 0.45, 0.0, 0.0)
		b.cyl(Vector3(-0.031, 0.034, z), Vector3(-0.031, 0.072, z), 0.0098, 14)
		_m(b, BRASS, Color(0.85, 0.6, 0.24), 0.3, 0.95, 0.0)
		b.cyl(Vector3(-0.031, 0.021, z), Vector3(-0.031, 0.036, z), 0.0101, 14)
	_m(b, LEATHER, Color(0.17, 0.1, 0.055), 0.7)
	b.bbox(Vector3(-0.031, 0.05, -0.01), Vector3(0.0235, 0.014, 0.135), 0.003)
	return Vector3(0, 0.07, -0.69)


## A ring for a stock: half as wide, half as high, how low, how far back.
static func _oval(w: float, h: float, y: float, z: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in 18:
		var a := TAU * i / 18.0
		out.append(Vector3(cos(a) * w, y + sin(a) * h * 0.92, z))
	return out


static func _smg(b) -> Vector3:
	_steel(b, 0.14)                               # a pressed steel box
	b.bbox(Vector3(0, 0.055, -0.075), Vector3(0.042, 0.066, 0.262), 0.008)
	b.bbox(Vector3(0, 0.0905, -0.075), Vector3(0.024, 0.007, 0.25), 0.002)
	_slots(b, Vector3(0, 0.0945, 0.03), Vector3(0, 0, -0.0125), 17, Vector3(0.0245, 0.0028, 0.005))
	for s: float in [-1.0, 1.0]:
		_steel(b, 0.17)
		b.bbox(Vector3(s * 0.0212, 0.053, -0.06), Vector3(0.0018, 0.011, 0.2), 0.0006)
		for i in 3:
			_screw(b, Vector3(s * 0.0208, 0.034, 0.03 - 0.075 * i), s, 0.0038)
	_dark(b)
	b.box(Vector3(0.0202, 0.071, -0.075), Vector3(0.003, 0.016, 0.05))
	_m(b, BARE, Color(0.52, 0.51, 0.49), 0.3, 0.95)
	b.bbox(Vector3(0.0195, 0.071, -0.069), Vector3(0.003, 0.012, 0.036), 0.001)
	b.cyl(Vector3(-0.02, 0.074, -0.13), Vector3(-0.043, 0.074, -0.13), 0.0048, 10)
	b.sphere(Vector3(-0.044, 0.074, -0.13), 0.0072, 10, 6)
	_steel(b, 0.12)                               # a barrel in a jacket full of holes
	_barrel(b, Vector3(0, 0.058, -0.2), Vector3(0, 0.058, -0.42), 0.0205, 0.0062, 20)
	for ring in 5:
		for i in 6:
			var a := TAU * (i + 0.5 * (ring % 2)) / 6.0
			var o := Vector3(cos(a), sin(a), 0)
			var p := Vector3(0, 0.058, -0.235 - ring * 0.034)
			_dark(b)
			b.cyl(p + o * 0.019, p + o * 0.0211, 0.0056, 9)
	_grip(b, Vector3(0, 0.024, 0.03), -0.2, 0.1, 0.034, 0.045)
	_trigger(b, Vector3(0, 0.023, -0.022), 0.058, 0.032)
	_steel(b, 0.13)                               # a long straight magazine
	b.push_at(Vector3(0, 0.02, -0.1), Basis(Vector3.RIGHT, 0.05))
	b.bbox(Vector3(0, -0.012, 0), Vector3(0.034, 0.034, 0.048), 0.005)
	b.bbox(Vector3(0, -0.09, 0), Vector3(0.023, 0.15, 0.036), 0.004)
	for i in 5:
		for s: float in [-1.0, 1.0]:
			b.bbox(Vector3(s * 0.0118, -0.05 - i * 0.022, 0), Vector3(0.0012, 0.005, 0.028), 0.0004)
	b.bbox(Vector3(0, -0.168, 0), Vector3(0.028, 0.008, 0.042), 0.002)
	b.pop()
	_steel(b, 0.2)                                # a wire stock
	for s: float in [-1.0, 1.0]:
		_rod(b, [Vector3(s * 0.018, 0.045, 0.05), Vector3(s * 0.018, 0.045, 0.2), Vector3(s * 0.018, -0.012, 0.225)], 0.0042)
	_rod(b, [Vector3(-0.018, -0.012, 0.225), Vector3(0.018, -0.012, 0.225)], 0.0042)
	_steel(b, 0.1)                                # tall sights
	for s: float in [-1.0, 1.0]:
		b.bbox(Vector3(s * 0.0085, 0.11, 0.03), Vector3(0.005, 0.032, 0.012), 0.0014)
	b.bbox(Vector3(0, 0.1, 0.03), Vector3(0.022, 0.016, 0.012), 0.002)
	b.bbox(Vector3(0, 0.097, -0.385), Vector3(0.012, 0.04, 0.014), 0.003)
	b.bbox(Vector3(0, 0.12, -0.385), Vector3(0.0036, 0.012, 0.007), 0.0008)
	_m(b, LEATHER, Color(0.2, 0.12, 0.06), 0.75)          # tape round the jacket, to hold it by
	b.lathe_on(Vector3(0, 0.058, -0.205), Vector3.FORWARD, PackedVector2Array([Vector2(0.021, 0.0), Vector2(0.0232, 0.001), Vector2(0.0232, 0.014), Vector2(0.0222, 0.0155), Vector2(0.0234, 0.017), Vector2(0.0234, 0.03), Vector2(0.021, 0.031)]), 18)
	return Vector3(0, 0.058, -0.43)


static func _rifle(b) -> Vector3:
	_steel(b, 0.15)
	b.bbox(Vector3(0, 0.05, -0.02), Vector3(0.042, 0.058, 0.3), 0.006)
	_steel(b, 0.18)                               # the cover, with ribs across it
	b.lathe_on(Vector3(0, 0.076, 0.11), Vector3.FORWARD, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.017, 0.002), Vector2(0.0205, 0.01), Vector2(0.0205, 0.225), Vector2(0.0, 0.226)]), 18)
	for i in 5:
		b.lathe_on(Vector3(0, 0.076, 0.075 - i * 0.034), Vector3.FORWARD, PackedVector2Array([Vector2(0.02, 0.0), Vector2(0.0222, 0.002), Vector2(0.0222, 0.006), Vector2(0.02, 0.008)]), 18)
	for s: float in [-1.0, 1.0]:
		_steel(b, 0.13)
		b.bbox(Vector3(s * 0.0215, 0.045, -0.075), Vector3(0.0018, 0.018, 0.06), 0.0008)
		for q: Vector2 in [Vector2(0.03, 0.075), Vector2(0.03, -0.01), Vector2(0.06, -0.13)]:
			_screw(b, Vector3(s * 0.0208, q.x, q.y), s, 0.0045)
	_dark(b)
	b.box(Vector3(0.0195, 0.0705, -0.035), Vector3(0.006, 0.014, 0.075))
	_m(b, BARE, Color(0.52, 0.51, 0.49), 0.3, 0.95)          # the bolt and its handle
	b.bbox(Vector3(0.018, 0.0705, -0.03), Vector3(0.006, 0.0125, 0.055), 0.002)
	_rod(b, [Vector3(0.02, 0.07, -0.05), Vector3(0.045, 0.073, -0.052)], 0.005)
	b.sphere(Vector3(0.047, 0.073, -0.052), 0.0072, 10, 6)
	_steel(b, 0.16)
	b.push_at(Vector3(0.0215, 0.045, 0.045), Basis(Vector3.RIGHT, 0.12))
	b.bbox(Vector3.ZERO, Vector3(0.0022, 0.009, 0.075), 0.0008)
	b.pop()
	_wood(b, Color(0.46, 0.22, 0.09))             # wooden furniture
	b.loft([_oval(0.0235, 0.026, 0.046, -0.175), _oval(0.0265, 0.029, 0.045, -0.2), _oval(0.0265, 0.028, 0.046, -0.36), _oval(0.021, 0.022, 0.048, -0.385)], true, true, true)
	b.loft([_oval(0.0165, 0.017, 0.086, -0.185), _oval(0.0175, 0.018, 0.086, -0.2), _oval(0.0165, 0.016, 0.086, -0.345), _oval(0.014, 0.013, 0.086, -0.355)], true, true, true)
	for s: float in [-1.0, 1.0]:
		_slots(b, Vector3(s * 0.0258, 0.05, -0.23), Vector3(0, 0, -0.045), 3, Vector3(0.0022, 0.006, 0.03))
	b.push_at(Vector3(0, 0.048, 0.13), Basis(Vector3.RIGHT, 0.1))
	b.loft([_oval(0.019, 0.028, 0.0, 0.0), _oval(0.0175, 0.026, -0.006, 0.04), _oval(0.018, 0.037, -0.02, 0.13), _oval(0.02, 0.054, -0.032, 0.235), _oval(0.02, 0.058, -0.034, 0.255)], true, true, true)
	_steel(b, 0.2)
	b.loft([_oval(0.0205, 0.0585, -0.034, 0.255), _oval(0.0205, 0.0585, -0.034, 0.262)], true, true, true)
	b.pop()
	_grip(b, Vector3(0, 0.024, 0.088), -0.36, 0.1, 0.034, 0.044, WOOD, Color(0.42, 0.2, 0.085))
	_trigger(b, Vector3(0, 0.022, 0.035), 0.07, 0.036)
	_steel(b, 0.2)                                # a curved magazine
	var last := Vector3(0, 0.024, -0.075)
	for i in 6:
		var a := 0.12 + i * 0.115
		var d := Vector3(0, -cos(a), -sin(a)) * 0.029
		b.push_at(last + d * 0.5, Basis(Vector3.RIGHT, a))
		b.bbox(Vector3.ZERO, Vector3(0.026, 0.033, 0.058), 0.004)
		for s: float in [-1.0, 1.0]:
			b.bbox(Vector3(s * 0.0132, 0, 0), Vector3(0.0014, 0.031, 0.011), 0.0005)
		b.pop()
		last += d
	_steel(b, 0.13)                               # barrel, gas tube, front sight, and a slanted brake
	_barrel(b, Vector3(0, 0.055, -0.38), Vector3(0, 0.055, -0.665), 0.0098, 0.0052, 18)
	b.cyl(Vector3(0, 0.086, -0.35), Vector3(0, 0.086, -0.46), 0.0085, 14)
	b.bbox(Vector3(0, 0.071, -0.465), Vector3(0.021, 0.042, 0.028), 0.005)
	b.bbox(Vector3(0, 0.068, -0.6), Vector3(0.019, 0.036, 0.024), 0.005)
	for s: float in [-1.0, 1.0]:
		b.bbox(Vector3(s * 0.0095, 0.104, -0.6), Vector3(0.004, 0.04, 0.02), 0.0014)
	b.bbox(Vector3(0, 0.107, -0.6), Vector3(0.0032, 0.036, 0.0046), 0.0008)
	_barrel(b, Vector3(0, 0.055, -0.655), Vector3(0, 0.055, -0.71), 0.0135, 0.0062, 16)
	for s: float in [-1.0, 1.0]:
		_slots(b, Vector3(s * 0.0125, 0.058, -0.675), Vector3(0, 0, -0.012), 2, Vector3(0.004, 0.009, 0.0055))
	b.bbox(Vector3(0, 0.105, -0.155), Vector3(0.021, 0.02, 0.05), 0.003)
	for s: float in [-1.0, 1.0]:                  # the back sight
		b.bbox(Vector3(s * 0.0072, 0.12, -0.14), Vector3(0.0062, 0.013, 0.009), 0.0012)
	_m(b, CLOTH, Color(0.2, 0.19, 0.13), 0.95)            # a strap, wound round and tied
	b.lathe_on(Vector3(0, 0.049, -0.385), Vector3.FORWARD, PackedVector2Array([Vector2(0.014, 0.0), Vector2(0.0205, 0.001), Vector2(0.0205, 0.018), Vector2(0.014, 0.019)]), 14)
	return Vector3(0, 0.055, -0.715)


static func _harpoon(b) -> Vector3:
	_m(b, PAINT, Color(0.62, 0.43, 0.07), 0.5, 0.15)          # a fat yellow barrel, chipped
	b.lathe_on(Vector3(0, 0.06, 0.07), Vector3.FORWARD, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.026, 0.0), Vector2(0.034, 0.012), Vector2(0.034, 0.42), Vector2(0.034, 0.46)]), 24)
	_steel(b, 0.2)
	for z: float in [0.045, -0.115, -0.275]:
		b.lathe_on(Vector3(0, 0.06, z), Vector3.FORWARD, PackedVector2Array([Vector2(0.0335, 0.0), Vector2(0.0372, 0.002), Vector2(0.0372, 0.013), Vector2(0.0335, 0.015)]), 24)
		b.bbox(Vector3(0, 0.0985, z - 0.0075), Vector3(0.012, 0.009, 0.012), 0.002)
	b.lathe_on(Vector3(0, 0.06, -0.36), Vector3.FORWARD, PackedVector2Array([Vector2(0.034, 0.0), Vector2(0.0425, 0.004), Vector2(0.0425, 0.05), Vector2(0.038, 0.055), Vector2(0.028, 0.055), Vector2(0.028, 0.02)]), 24)
	_dark(b)
	b.cyl(Vector3(0, 0.06, -0.385), Vector3(0, 0.06, -0.386), 0.028, 20)
	_steel(b, 0.12)
	b.bbox(Vector3(0, 0.014, 0.02), Vector3(0.046, 0.05, 0.25), 0.008)
	for s: float in [-1.0, 1.0]:
		for i in 4:
			_screw(b, Vector3(s * 0.0228, 0.012, -0.075 + i * 0.06), s, 0.005)
	_grip(b, Vector3(0, -0.006, 0.066), -0.3, 0.108, 0.036, 0.046, PLASTIC, Color(0.07, 0.06, 0.05))
	_trigger(b, Vector3(0, -0.01, 0.012), 0.06, 0.034)
	_m(b, PAINT, Color(0.5, 0.06, 0.035), 0.42, 0.15)         # the gas bottle, with a gauge
	b.lathe_on(Vector3(0, -0.002, -0.115), Vector3.FORWARD, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.02, 0.003), Vector2(0.028, 0.02), Vector2(0.028, 0.17), Vector2(0.02, 0.195), Vector2(0.009, 0.2), Vector2(0.009, 0.215), Vector2(0.0, 0.216)]), 20)
	_steel(b, 0.25)
	_rod(b, [Vector3(0, -0.002, -0.328), Vector3(0, 0.02, -0.345), Vector3(0, 0.032, -0.345)], 0.0055)
	_m(b, BRASS, Color(0.8, 0.58, 0.24), 0.3, 0.95, 0.0)
	b.cyl(Vector3(-0.026, 0.004, -0.2), Vector3(-0.042, 0.008, -0.2), 0.0135, 16)
	_m(b, PLASTIC, Color(0.8, 0.79, 0.72), 0.3, 0.0, 0.0)
	b.cyl(Vector3(-0.042, 0.008, -0.2), Vector3(-0.0425, 0.0081, -0.2), 0.0115, 16)
	_m(b, PLASTIC, Color(0.7, 0.05, 0.03), 0.5, 0.0, 0.0)
	b.box(Vector3(-0.0432, 0.011, -0.198), Vector3(0.0006, 0.0085, 0.0013))
	_m(b, ROPE, Color(0.56, 0.46, 0.29), 0.95, 0.0, 0.0)      # the reel: rope in rings, between two plates with holes
	var prof := PackedVector2Array([Vector2(0.03, 0.0)])
	for i in 9:
		prof.append_array(PackedVector2Array([Vector2(0.051 + 0.002 * sin(i * 2.2), 0.001 + i * 0.0095), Vector2(0.056 + 0.002 * sin(i * 2.2), 0.0055 + i * 0.0095), Vector2(0.051 + 0.002 * sin(i * 2.2), 0.0096 + i * 0.0095)]))
	prof.append(Vector2(0.03, 0.087))
	b.lathe_on(Vector3(-0.0435, 0.02, 0.13), Vector3.RIGHT, prof, 22)
	for s: float in [-1.0, 1.0]:
		_steel(b, 0.17)
		b.cyl(Vector3(s * 0.0435, 0.02, 0.13), Vector3(s * 0.0485, 0.02, 0.13), 0.069, 28)
		for i in 6:
			var a := TAU * i / 6.0
			var p := Vector3(s * 0.0487, 0.02 + sin(a) * 0.043, 0.13 + cos(a) * 0.043)
			_dark(b)
			b.cyl(p, p + Vector3(s * 0.0004, 0, 0), 0.0112, 12)
			_steel(b, 0.17)
		_steel(b, 0.32)
		b.cyl(Vector3(s * 0.0485, 0.02, 0.13), Vector3(s * 0.055, 0.02, 0.13), 0.012, 14)
	_steel(b, 0.3)                                # the crank
	_rod(b, [Vector3(0.055, 0.02, 0.13), Vector3(0.06, 0.02, 0.13), Vector3(0.06, 0.062, 0.15)], 0.0046)
	_wood(b)
	b.cyl(Vector3(0.06, 0.062, 0.15), Vector3(0.088, 0.062, 0.15), 0.0085, 12)
	_m(b, ROPE, Color(0.56, 0.46, 0.29), 0.95, 0.0, 0.0)      # and the rope up to the hook
	_rod(b, [Vector3(0, 0.072, 0.115), Vector3(0, 0.103, 0.04), Vector3(0, 0.106, -0.28), Vector3(0, 0.075, -0.43)], 0.0045, 7)
	_m(b, BARE, Color(0.6, 0.6, 0.6), 0.26, 0.95)             # the hook: a barbed steel point
	b.cyl(Vector3(0, 0.06, -0.38), Vector3(0, 0.06, -0.555), 0.0092, 14)
	b.lathe_on(Vector3(0, 0.06, -0.545), Vector3.FORWARD, PackedVector2Array([Vector2(0.009, 0.0), Vector2(0.021, 0.008), Vector2(0.0165, 0.035), Vector2(0.0, 0.105)]), 10, false)
	for i in 3:
		var a := TAU * i / 3.0 + 0.5
		var o := Vector3(cos(a), sin(a), 0)
		_rod(b, [Vector3(0, 0.06, -0.572) + o * 0.012, Vector3(0, 0.06, -0.545) + o * 0.034], 0.0052, 7)
		b.cyl(Vector3(0, 0.06, -0.545) + o * 0.034, Vector3(0, 0.06, -0.5) + o * 0.047, 0.0052, 7, false, 0.0008)
	_steel(b, 0.1)                                # a ring to look through
	b.bbox(Vector3(0, 0.103, -0.375), Vector3(0.004, 0.012, 0.006), 0.001)
	return Vector3(0, 0.06, -0.62)


## Wood, a steel bow across the front, and a bolt in the groove. Silent.
static func _crossbow(b) -> Vector3:
	_wood(b)
	b.bbox(Vector3(0, 0.03, -0.1), Vector3(0.042, 0.05, 0.62), 0.012)
	b.bbox(Vector3(0, 0.0, 0.24), Vector3(0.036, 0.095, 0.16), 0.014)
	_grip(b, Vector3(0, -0.006, 0.066), -0.3, 0.108, 0.036, 0.046, WOOD, Color(0.3, 0.17, 0.09))
	_trigger(b, Vector3(0, -0.01, 0.012), 0.06, 0.034)
	_steel(b, 0.12)
	for s: float in [-1.0, 1.0]:
		_rod(b, [Vector3(0, 0.04, -0.4), Vector3(s * 0.13, 0.042, -0.385), Vector3(s * 0.24, 0.044, -0.33), Vector3(s * 0.29, 0.046, -0.27)], 0.0095)
	b.bbox(Vector3(0, 0.04, -0.4), Vector3(0.06, 0.044, 0.03), 0.006)
	for z: float in [0.02, 0.14]:                              # rings for the sights
		b.bbox(Vector3(0, 0.082, z), Vector3(0.012, 0.05, 0.02), 0.003)
	_rod(b, [Vector3(0, 0.11, -0.02), Vector3(0, 0.11, 0.18)], 0.017)
	_m(b, ROPE, Color(0.6, 0.55, 0.42), 0.8)
	for s: float in [-1.0, 1.0]:
		_rod(b, [Vector3(s * 0.29, 0.046, -0.27), Vector3(0, 0.06, -0.04)], 0.0028, 5)
	_steel(b, 0.4)
	_rod(b, [Vector3(0, 0.063, -0.04), Vector3(0, 0.063, -0.44)], 0.005)
	b.cyl(Vector3(0, 0.063, -0.44), Vector3(0, 0.063, -0.485), 0.01, 8, true, 0.001)
	_m(b, PAINT, Color(0.5, 0.06, 0.035), 0.6)
	for a in 3:
		b.push_at(Vector3(0, 0.063, -0.07), Basis(Vector3.BACK, a * TAU / 3.0))
		b.box(Vector3(0, 0.011, 0), Vector3(0.0016, 0.018, 0.05))
		b.pop()
	return Vector3(0, 0.063, -0.49)


## Two bottles of fuel, a pipe, and a little flame at the end that never goes out.
static func _flamer(b) -> Vector3:
	_m(b, PAINT, Color(0.24, 0.27, 0.13), 0.55, 0.2)
	for s: float in [-1.0, 1.0]:
		b.lathe_on(Vector3(s * 0.036, -0.012, 0.16), Vector3.FORWARD, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.026, 0.004), Vector2(0.034, 0.03), Vector2(0.034, 0.2), Vector2(0.026, 0.225), Vector2(0.01, 0.23), Vector2(0.0, 0.23)]), 18)
	_steel(b, 0.15)
	b.bbox(Vector3(0, 0.035, 0.0), Vector3(0.05, 0.045, 0.24), 0.008)
	_barrel(b, Vector3(0, 0.05, -0.1), Vector3(0, 0.05, -0.52), 0.017, 0.012)
	b.lathe_on(Vector3(0, 0.05, -0.5), Vector3.FORWARD, PackedVector2Array([Vector2(0.018, 0.0), Vector2(0.03, 0.01), Vector2(0.034, 0.07), Vector2(0.03, 0.075), Vector2(0.024, 0.03)]), 18)
	_slots(b, Vector3(0, 0.082, -0.2), Vector3(0, 0, -0.045), 5, Vector3(0.012, 0.004, 0.024))
	_grip(b, Vector3(0, -0.006, 0.066), -0.3, 0.108, 0.036, 0.046, PLASTIC, Color(0.07, 0.06, 0.05))
	_trigger(b, Vector3(0, -0.01, 0.012), 0.06, 0.034)
	_wood(b)
	b.bbox(Vector3(0, 0.012, -0.215), Vector3(0.04, 0.036, 0.15), 0.012)
	_m(b, BRASS, Color(0.8, 0.58, 0.24), 0.3, 0.95, 0.0)
	_rod(b, [Vector3(0.03, 0.012, -0.07), Vector3(0.045, 0.06, -0.12), Vector3(0.03, 0.082, -0.3), Vector3(0.0, 0.092, -0.52), Vector3(0.0, 0.085, -0.57)], 0.0045)
	_m(b, PAINT, Color(1.0, 0.5, 0.1), 0.4, 0.0, 0.0, 3.0)
	b.sphere(Vector3(0, 0.086, -0.585), 0.008, 8, 5, Vector3(0.8, 0.9, 1.7))
	return Vector3(0, 0.05, -0.6)


## The camera the man in the mask lends you: an old folding one, with a flash on top.
static func _camera(b) -> Vector3:
	_m(b, LEATHER, Color(0.055, 0.045, 0.04), 0.62)
	b.bbox(Vector3(0, 0.0, 0), Vector3(0.158, 0.098, 0.052), 0.008)
	_m(b, BRASS, Color(0.62, 0.45, 0.2), 0.3, 0.9)
	b.bbox(Vector3(0, 0.055, 0), Vector3(0.15, 0.018, 0.046), 0.005)
	b.bbox(Vector3(0, -0.051, 0), Vector3(0.15, 0.008, 0.046), 0.003)
	_dark(b)
	b.bbox(Vector3(0, 0.074, -0.002), Vector3(0.04, 0.024, 0.036), 0.004)
	_m(b, LEATHER, Color(0.09, 0.05, 0.03), 0.8)              # bellows
	for i in 5:
		b.lathe_on(Vector3(0, 0.0, -0.026 - i * 0.009), Vector3(0, 0, -1), PackedVector2Array([Vector2(0.036 - i * 0.0018, 0.0), Vector2(0.042 - i * 0.002, 0.0045), Vector2(0.035 - i * 0.0018, 0.009)]), 20)
	_m(b, BRASS, Color(0.62, 0.45, 0.2), 0.26, 0.9)
	b.lathe_on(Vector3(0, 0, -0.068), Vector3(0, 0, -1), PackedVector2Array([Vector2(0.034, 0.0), Vector2(0.034, 0.012), Vector2(0.024, 0.015), Vector2(0.024, 0.004)]), 24)
	_m(b, PLASTIC, Color(0.02, 0.03, 0.06), 0.04, 0.0, 0.0)
	b.sphere(Vector3(0, 0, -0.07), 0.022, 16, 8, Vector3(1, 1, 0.4))
	_m(b, STEEL, Color(0.7, 0.71, 0.73), 0.16, 0.95)          # the flash: a bright dish on a stalk
	b.cyl(Vector3(0.062, 0.05, 0), Vector3(0.062, 0.115, 0), 0.006, 10)
	b.lathe_on(Vector3(0.062, 0.128, 0.012), Vector3(0, 0, -1), PackedVector2Array([Vector2(0.008, 0.0), Vector2(0.03, 0.012), Vector2(0.041, 0.028), Vector2(0.039, 0.028), Vector2(0.028, 0.014), Vector2(0.004, 0.006)]), 24)
	_m(b, PLASTIC, Color(0.9, 0.92, 1.0), 0.2, 0.0, 0.0, 0.25)
	b.sphere(Vector3(0.062, 0.128, -0.004), 0.011, 10, 7)
	return Vector3(0.062, 0.128, -0.03)


static func _pick_head(b) -> void:
	_m(b, STEEL, Color(0.2, 0.2, 0.21), 0.4, 0.85)
	b.bbox(Vector3(0, 0.0, 0), Vector3(0.036, 0.05, 0.056), 0.006)
	for e: Array in [[1.0, 0.235, 0.0], [-1.0, 0.2, 1.0]]:       # down: a long point. up: a flat chisel
		var last := Vector3(0, -0.02 * float(e[0]), 0)
		for i in 7:
			var k := (i + 1) / 7.0
			var p := Vector3(0, -float(e[0]) * (0.02 + float(e[1]) * k), 0.055 * k * k)
			var r := lerpf(0.0155, 0.002 if e[2] == 0.0 else 0.008, k)
			_m(b, STEEL if i < 5 else BARE, Color(0.2, 0.2, 0.21) if i < 5 else Color(0.6, 0.6, 0.6), 0.36 if i < 5 else 0.22, 0.88)
			if e[2] == 0.0:
				b.cyl(last, p, lerpf(0.0155, 0.002, float(i) / 7.0), 8, false, r)
			else:
				b.push_at((last + p) * 0.5, Basis(Vector3.RIGHT, -0.5 * k))
				b.bbox(Vector3.ZERO, Vector3(0.026 + 0.024 * k, last.distance_to(p) + 0.004, 0.024 * (1.0 - 0.75 * k)), 0.002)
				b.pop()
			last = p


static func _axe(b, pick := false) -> Vector3:
	var a := Vector3(0, -0.085, 0.16)
	var e := Vector3(0, 0.094, -0.478)
	var d := (e - a).normalized()
	var u := d.cross(Vector3.RIGHT).normalized()
	if u.y < 0.0:
		u = -u
	_wood(b, Color(0.55, 0.36, 0.18))             # the handle: an oval, with a swell at the end so it can't slip
	var rings: Array = []
	for r: Array in [[0.0, 0.0165, 0.021, -0.004], [0.03, 0.0175, 0.024, -0.005], [0.08, 0.0135, 0.0185, 0.0], [0.28, 0.0125, 0.018, 0.0035], [0.48, 0.0125, 0.0185, 0.002], [0.66, 0.0115, 0.0195, 0.0]]:
		var ring := PackedVector3Array()
		for i in 16:
			var t := TAU * i / 16.0
			ring.append(a + d * float(r[0]) + Vector3.RIGHT * cos(t) * float(r[1]) + u * (sin(t) * float(r[2]) + float(r[3])))
		rings.append(ring)
	b.loft(rings, true, true, true)
	_m(b, LEATHER, Color(0.2, 0.105, 0.05), 0.72)         # leather wound round it where you hold it
	for i in 11:
		var o := a + d * (0.075 + i * 0.0135) + u * 0.001
		b.lathe_on(o, (d + Vector3(0.12, 0, 0)).normalized(), PackedVector2Array([Vector2(0.0155, 0.0), Vector2(0.0205, 0.002), Vector2(0.0205, 0.0115), Vector2(0.0155, 0.0135)]), 14)
	b.push_at(a + d * 0.622, Basis(Vector3.RIGHT, u, -d) if true else Basis.IDENTITY)
	if pick:
		_pick_head(b)
		b.pop()
		return Vector3(0, 0.0, -0.46)
	# (now +Y is up out of the handle's back, -Z on along it: the blade goes down, the poll up)
	_m(b, PAINT, Color(0.46, 0.05, 0.03), 0.45, 0.2)          # the head: red, chipped, thick at the eye and thin at the edge
	var side := func(y: float, half: float, z0: float, z1: float) -> PackedVector3Array:
		return PackedVector3Array([Vector3(-half, y, z0), Vector3(half, y, z0), Vector3(half, y, z1), Vector3(-half, y, z1)])
	b.loft([side.call(0.05, 0.0165, 0.026, -0.03), side.call(0.028, 0.0185, 0.03, -0.034), side.call(-0.02, 0.0185, 0.03, -0.034), side.call(-0.055, 0.0115, 0.036, -0.042), side.call(-0.088, 0.0072, 0.05, -0.058)])
	_m(b, BARE, Color(0.62, 0.62, 0.61), 0.24, 0.95)          # ground bright towards the edge
	b.loft([side.call(-0.088, 0.0072, 0.05, -0.058), side.call(-0.112, 0.0042, 0.062, -0.071), side.call(-0.13, 0.0006, 0.069, -0.078)])
	b.bbox(Vector3(0, 0.054, -0.002), Vector3(0.031, 0.009, 0.053), 0.003)
	_wood(b, Color(0.4, 0.25, 0.12))
	b.bbox(Vector3(0, 0.004, -0.037), Vector3(0.02, 0.03, 0.007), 0.002)
	b.pop()
	return Vector3(0, 0.0, -0.46)


# ---------------------------------------------------------------- hands
const GLOVE := Color(0.15, 0.095, 0.055)

## A gloved fist round something. o: the middle of the grip; ax: along it (towards the thumb); palm: which side the palm's on;
## g: how thick the grip is; turn: which way the fingers go round (+1 or -1); elbow: where the arm comes from.
static func _fist(b, o: Vector3, ax: Vector3, palm: Vector3, g: float, turn: float, elbow: Vector3, point := false) -> void:
	ax = ax.normalized()
	var u := (palm - ax * palm.dot(ax)).normalized()
	var v := ax.cross(u) * turn
	var at := func(deg: float, up: float, r: float) -> Vector3:
		var t := deg_to_rad(deg)
		return o + ax * up + (u * cos(t) + v * sin(t)) * r
	_m(b, LEATHER, GLOVE, 0.68)
	b.push_at(o + u * (g + 0.013), Basis(v, ax, v.cross(ax)))          # the palm and the back of the hand
	b.sphere(Vector3(0.004, 0, 0), 0.042, 16, 10, Vector3(0.95, 1.05, 0.46))
	b.pop()
	b.sphere(at.call(-32.0, 0.018, g + 0.013), 0.021, 12, 8, Vector3(1, 1.1, 1))
	for j in 4:
		var up := (1.5 - j) * 0.0212
		var fat: float = [0.0108, 0.0112, 0.0108, 0.0096][j]
		var stops: Array = [28.0, 72.0, 122.0, [172.0, 178.0, 172.0, 158.0][j]]
		if j == 0 and point:                      # the first finger, along the side by the trigger
			stops = [28.0, 58.0, 76.0, 88.0]
			up += 0.012
		var pts: Array = []
		for q in stops.size():
			pts.append(at.call(stops[q], up + (0.006 * q if j == 0 and point else 0.0), g + fat * 0.92 + (0.004 if q == 1 else 0.0)))
		_m(b, LEATHER, GLOVE * (1.0 if j % 2 == 0 else 0.93), 0.68)
		for q in pts.size() - 1:
			b.cyl(pts[q], pts[q + 1], fat, 12, false, fat * 0.95)
		for q in pts.size():
			b.sphere(pts[q], fat * (1.07 if q in [1, 2] else 0.98), 12, 8)
		_m(b, LEATHER, GLOVE * 0.62, 0.8)         # a pad over the knuckle
		b.push_at(at.call(34.0, up, g + fat * 1.75), Basis(v.rotated(ax, deg_to_rad(34.0) * turn), ax, v.rotated(ax, deg_to_rad(34.0) * turn).cross(ax)))
		b.sphere(Vector3.ZERO, 0.0098, 10, 6, Vector3(1.15, 0.92, 0.5))
		b.pop()
	_m(b, LEATHER, GLOVE, 0.68)
	var th: Array = [at.call(-34.0, 0.026, g + 0.016), at.call(-68.0, 0.041, g + 0.014), at.call(-108.0, 0.047, g + 0.0125)]
	b.cyl(th[0], th[1], 0.0142, 12, false, 0.0125)
	b.cyl(th[1], th[2], 0.0125, 12, false, 0.0112)
	for q in 3:
		b.sphere(th[q], [0.0148, 0.0128, 0.0114][q], 12, 8)
	# the wrist, a strap with a buckle, and a sleeve with folds in it
	var w := o + u * (g + 0.021) - ax * 0.018
	var d := (elbow - w).normalized()
	b.cyl(w, w + d * 0.062, 0.029, 16, false, 0.0275)
	b.sphere(w, 0.03, 14, 9)
	_m(b, LEATHER, GLOVE * 0.55, 0.6)
	b.lathe_on(w + d * 0.03, d, PackedVector2Array([Vector2(0.027, 0.0), Vector2(0.0312, 0.0015), Vector2(0.0312, 0.0165), Vector2(0.027, 0.018)]), 18)
	_m(b, LEATHER, GLOVE * 1.1, 0.72)             # the cuff
	b.lathe_on(w + d * 0.05, d, PackedVector2Array([Vector2(0.027, 0.0), Vector2(0.0335, 0.004), Vector2(0.0365, 0.034), Vector2(0.0345, 0.038), Vector2(0.03, 0.036)]), 18)
	_m(b, CLOTH, Color(0.2, 0.22, 0.155), 0.96)
	var l := w.distance_to(elbow)
	var prof := PackedVector2Array([Vector2(0.03, 0.072)])
	var n := 15
	for i in n:
		var k := i / float(n - 1)
		prof.append(Vector2(lerpf(0.036, 0.06, k) + 0.0036 * sin(i * 2.35) * (1.0 - 0.5 * k), lerpf(0.075, l, k)))
	b.lathe_on(w, d, prof, 18)


static func _hands(b, id: String) -> void:
	var right := Vector3(0.13, -0.29, 0.36)       # where your elbows are
	var left := Vector3(-0.27, -0.35, 0.2)
	var up := func(tilt: float) -> Vector3: return Basis(Vector3.RIGHT, tilt) * Vector3.UP
	match id:
		"pistol":
			_fist(b, Vector3(0, -0.017, 0.034), up.call(-0.24), Vector3(0.62, 0, 0.78), 0.02, 1.0, right, true)
			_fist(b, Vector3(0.002, -0.033, 0.03), up.call(-0.24), Vector3(-0.9, 0, 0.42), 0.038, -1.0, left)
		"shotgun":
			_fist(b, Vector3(0, 0.0, 0.118), up.call(-0.62), Vector3(0.62, 0, 0.78), 0.02, 1.0, right + Vector3(0, 0, 0.08), true)
			_fist(b, Vector3(0, 0.036, -0.335), Vector3(0, 0, -1), Vector3(-0.35, -0.94, 0), 0.026, -1.0, left)
		"smg":
			_fist(b, Vector3(0, -0.028, 0.04), up.call(-0.2), Vector3(0.62, 0, 0.78), 0.021, 1.0, right, true)
			_fist(b, Vector3(0, 0.054, -0.222), Vector3(0, 0, -1), Vector3(-0.35, -0.94, 0), 0.0235, -1.0, left)
		"rifle":
			_fist(b, Vector3(0, -0.028, 0.107), up.call(-0.36), Vector3(0.62, 0, 0.78), 0.021, 1.0, right + Vector3(0, 0, 0.06), true)
			_fist(b, Vector3(0, 0.046, -0.285), Vector3(0, 0, -1), Vector3(-0.35, -0.94, 0), 0.028, -1.0, left)
		"harpoon", "crossbow", "flamer":
			_fist(b, Vector3(0, -0.062, 0.083), up.call(-0.3), Vector3(0.62, 0, 0.78), 0.022, 1.0, right + Vector3(0, -0.03, 0.03), true)
			_fist(b, Vector3(0, -0.002, -0.215), Vector3(0, 0, -1), Vector3(-0.35, -0.94, 0), 0.029, -1.0, left)
		"camera":
			_fist(b, Vector3(0.082, -0.006, 0.004), Vector3(0, 1, 0), Vector3(0.9, 0, 0.44), 0.012, 1.0, right + Vector3(0.02, 0, 0), true)
			_fist(b, Vector3(-0.082, -0.012, 0.004), Vector3(0, 1, 0), Vector3(-0.9, 0, 0.44), 0.012, -1.0, left)
		_:                                        # the axe: both hands round the handle
			var d := Vector3(0, 0.179, -0.638).normalized()
			_fist(b, Vector3(0, -0.085, 0.16) + d * 0.075, d, Vector3(0.75, -0.66, 0), 0.0195, 1.0, right + Vector3(0, -0.02, 0.06))
			_fist(b, Vector3(0, -0.085, 0.16) + d * 0.285, d, Vector3(-0.8, -0.6, 0), 0.0165, -1.0, left)
