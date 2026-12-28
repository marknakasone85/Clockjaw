extends Node3D
## What the dead city looks like. city.gd says where things are; this makes them, and gives city.gd the boxes you bump into.
## Walls are flat with a clever paint (shaders/facade.gdshader); roofs, shops and the rest are built like the camps in the forest.

const GD := preload("res://scripts/data/game_data.gd")
const Kit := preload("res://scripts/game/kit.gd")
const CarModels := preload("res://scripts/game/car_models.gd")
const FLOOR := 3.4
const GREY := Color(0.3, 0.29, 0.27)
const RUST := Color(0.3, 0.15, 0.08)
const WOOD := Color(0.36, 0.26, 0.17)
const SAID := ["OFF THE STREET BEFORE DARK", "THEY CAN'T CLIMB", "BURN THEM", "ROOFS = SAFE", "HE SLEEPS IN THE SQUARE", "MAMA, WE'RE ON THE ROOF"]

var city: Node3D
var walls: MeshInstance3D
var street: ShaderMaterial
var facade: ShaderMaterial
var fires: Array = []
var _v := PackedVector3Array()
var _n := PackedVector3Array()
var _uv := PackedVector2Array()
var _uv2 := PackedVector2Array()
var _c := PackedColorArray()
var _chunks: Array = []           # Transform3D
var _lamps: Array = []
var _car: Node3D
var _r := RandomNumberGenerator.new()
var _said := 0
var _tops: RefCounted             # every roof in one piece: they're there from any distance (from high up, a house without one looks hollow)


func start() -> void:
	name = "Look"
	position = city.ORIGIN
	_r.seed = 7 + int(city.rng.seed) % 9973
	_tops = Kit.new(self, "Roofs")
	var pic: ImageTexture = (load("res://scripts/game/world.gd") as GDScript).call("_noise_picture", FastNoiseLite.TYPE_VALUE, 0.125, 1)
	facade = ShaderMaterial.new()
	facade.shader = preload("res://shaders/facade.gdshader")
	facade.set_shader_parameter("noise_tex", pic)
	street = ShaderMaterial.new()
	street.shader = preload("res://shaders/street.gdshader")
	street.set_shader_parameter("noise_tex", pic)
	var g := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(1300, 1300)
	pm.subdivide_width = 24
	pm.subdivide_depth = 24
	g.mesh = pm
	g.material_override = street
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(g)
	var b := StaticBody3D.new()
	b.collision_layer = 1
	b.collision_mask = 0
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(400, 4, 400)
	cs.shape = sh
	cs.position.y = -2.0
	b.add_child(cs)
	add_child(b)


## One flat bit of wall from a to b (local), looking to the right of the way from a to b... the shader draws the rest.
func _wall(a: Vector2, b: Vector2, y0: float, y1: float, h: Dictionary, ruin := false, top := -1.0, off := 0.0) -> void:
	var l := a.distance_to(b)
	var d := (b - a) / l
	var n := Vector3(-d.y, 0, d.x)
	var c := Color(h["seed"], fmod(float(h["seed"]) * 7.31, 1.0), 1.0 if ruin else 0.0)
	var q := [Vector3(a.x, y0, a.y), Vector3(b.x, y0, b.y), Vector3(b.x, y1, b.y), Vector3(a.x, y1, a.y)]
	var u := [Vector2(off, y0), Vector2(off + l, y0), Vector2(off + l, y1), Vector2(off, y1)]
	for i: int in [0, 2, 1, 0, 3, 2]:
		_v.append(q[i])
		_n.append(n)
		_uv.append(u[i])
		_uv2.append(Vector2(top if top > 0.0 else y1, 0))
		_c.append(c)


## The two ends of a side, so its wall looks outwards.
static func _ends(lo: Vector2, hi: Vector2, side: String) -> Array:
	match side:
		"-x": return [Vector2(lo.x, lo.y), Vector2(lo.x, hi.y)]
		"+x": return [Vector2(hi.x, hi.y), Vector2(hi.x, lo.y)]
		"-z": return [Vector2(hi.x, lo.y), Vector2(lo.x, lo.y)]
	return [Vector2(lo.x, hi.y), Vector2(hi.x, hi.y)]


func house(h: Dictionary) -> void:
	match h["kind"]:
		"roof", "loft": _standing(h)
		"ruin": _ruin(h)
		"rubble": _rubble(h)
		"gas": _gas(h)
		"wall": _outside(h)


func _outside(h: Dictionary) -> void:
	var lo: Vector2 = h["lo"]
	var hi: Vector2 = h["hi"]
	for s: String in ["-x", "+x", "-z", "+z"]:
		var e := _ends(lo, hi, s)
		_wall(e[0], e[1], 0.0, h["h"], h, float(h["seed"]) > 0.55)
	var m := (lo + hi) * 0.5
	_lid(h, float(h["seed"]) > 0.55)
	for i in 3:
		_heap(Vector3(m.x, 0, m.y) + Vector3(_r.randf_range(-1, 1) * (hi.x - lo.x) * 0.5, 0, _r.randf_range(-1, 1) * (hi.y - lo.y) * 0.5), 1.6, 5)


## The top of a house at the edge of the city. Nobody's meant to get up there, but you can see it from the high roofs, and somebody with a
## harpoon will: what you see is what you stand on. broken: the roof's come down a floor. With its own dice, so the city stays as it was.
func _lid(h: Dictionary, broken: bool) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = hash(float(h["seed"])) + 11
	var lo: Vector2 = h["lo"]
	var hi: Vector2 = h["hi"]
	var m := (lo + hi) * 0.5
	var s := hi - lo
	var y: float = float(h["h"]) - (2.5 if broken else 0.35)
	city._box(Vector3(m.x, y * 0.5, m.y), Vector3(s.x, y, s.y))
	var k := _tops
	k.mat(Color(0.19, 0.185, 0.175) if not broken else Color(0.21, 0.2, 0.18), "concrete", 0.95)
	k.look(Vector3(m.x, y - 0.1, m.y), Vector3(s.x - 0.06, 0.2, s.y - 0.06))
	if broken:                                                              # heaps of what came down, and beams sticking out of them
		var keep := _r
		_r = dice
		for i in 5:
			_heap(Vector3(m.x + dice.randf_range(-0.4, 0.4) * s.x, y, m.y + dice.randf_range(-0.4, 0.4) * s.y), 1.5, 8)
		_r = keep
		k.mat(RUST, "plain", 0.9, 0.2)
		for i in 5:
			var a := Vector3(m.x + dice.randf_range(-0.42, 0.42) * s.x, y - 0.1, m.y + dice.randf_range(-0.42, 0.42) * s.y)
			k.b.cyl(a, a + Vector3(dice.randf_range(-1.6, 1.6), dice.randf_range(0.7, 1.9), dice.randf_range(-1.6, 1.6)), 0.05, 5)
		return
	k.mat(GREY * 0.8, "concrete", 0.95)                                     # a rim all round
	for e: Array in [[Vector2(m.x, lo.y + 0.13), Vector2(s.x, 0.26)], [Vector2(m.x, hi.y - 0.13), Vector2(s.x, 0.26)], [Vector2(lo.x + 0.13, m.y), Vector2(0.26, s.y)], [Vector2(hi.x - 0.13, m.y), Vector2(0.26, s.y)]]:
		k.look(Vector3(e[0].x, y + 0.2, e[0].y), Vector3(e[1].x, 0.42, e[1].y))
	for i in 2 + dice.randi() % 2:                                          # and a stair hut, a chimney, an air conditioner
		var along := (float(i) + dice.randf_range(0.3, 0.7)) / 3.0 - 0.5
		var c := m + (Vector2(along * s.x * 0.8, dice.randf_range(-0.2, 0.2) * s.y) if s.x > s.y else Vector2(dice.randf_range(-0.2, 0.2) * s.x, along * s.y * 0.8))
		var size: Vector3 = [Vector3(2.4, 2.3, 2.8), Vector3(0.9, 1.7, 0.9), Vector3(1.6, 1.0, 1.2)][i % 3]
		k.mat([GREY, Color(0.26, 0.12, 0.08), Color(0.34, 0.34, 0.32)][i % 3], ["concrete", "brick", "metal"][i % 3], 0.9, [0.0, 0.0, 0.4][i % 3])
		k.look(Vector3(c.x, y + size.y * 0.5, c.y), size)
		city._box(Vector3(c.x, y + size.y * 0.5, c.y), size)


# ---------------------------------------------------------------- a house you can get up on
func _standing(h: Dictionary) -> void:
	var lo: Vector2 = h["lo"]
	var hi: Vector2 = h["hi"]
	var m := (lo + hi) * 0.5
	var tall: float = h["h"]
	var loft: float = h["loft"]
	var k := Kit.new(self, "House")
	k.b.dirt_top = 0.8
	var lad: String = h["ladder"]
	var top := loft if loft > 0.0 else tall
	# solid, except for the shop
	var front: String = h["front"]
	var body_lo := lo
	var body_hi := hi
	if front != "":
		var o: Vector2 = city.out_of(front)
		var side := o.orthogonal().abs()
		var deep := 6.4
		if o.x > 0.0: body_hi.x -= deep
		elif o.x < 0.0: body_lo.x += deep
		elif o.y > 0.0: body_hi.y -= deep
		else: body_lo.y += deep
		var mid: Vector2 = city.middle(h, front) - o * deep * 0.5
		var half := (hi - lo).dot(side) * 0.5
		var ow := o.abs()
		city._box(Vector3(mid.x, (FLOOR + top) * 0.5, mid.y), Vector3(ow.x * deep + side.x * half * 2.0, top - FLOOR, ow.y * deep + side.y * half * 2.0))
		for s: float in [-1.0, 1.0]:
			var w := mid + side * s * (half - 0.2)
			city._box(Vector3(w.x, FLOOR * 0.5, w.y), Vector3(ow.x * deep + side.x * 0.4, FLOOR, ow.y * deep + side.y * 0.4))
		_shop(k, h, mid, o, side, deep, half)
	var bm := (body_lo + body_hi) * 0.5
	city._box(Vector3(bm.x, top * 0.5, bm.y), Vector3(body_hi.x - body_lo.x, top, body_hi.y - body_lo.y))
	for s: String in ["-x", "+x", "-z", "+z"]:
		var e := _ends(lo, hi, s)
		_wall(e[0], e[1], FLOOR if s == front else 0.0, top if s == lad or loft <= 0.0 else tall, h, false, tall)
	# the roof
	_tops.mat(Color(0.19, 0.185, 0.175), "concrete", 0.95)
	_tops.look(Vector3(m.x, tall - 0.06, m.y), Vector3(hi.x - lo.x, 0.12, hi.y - lo.y))
	if loft > 0.0:
		_loft(k, h, m)
	var lo_: Vector2 = city.out_of(lad)
	var along := lo_.orthogonal()
	var off := ((hi - lo).dot(along.abs()) * 0.5 - 2.2) * (1.0 if float(h["seed"]) > 0.5 else -1.0)
	var foot: Vector2 = city.middle(h, lad) + along * off
	_ladder(k, foot, lo_, top)
	city.ladders.append({"pos": city.world(foot - lo_ * 0.2), "yaw": atan2(lo_.x, lo_.y), "high": top, "in": -1.0})
	k.mat(GREY * 0.8, "concrete", 0.95)                               # a low edge round the roof (you step over it)
	for s: String in ["-x", "+x", "-z", "+z"]:
		var e := _ends(lo, hi, s)
		var a: Vector2 = e[0]
		var b: Vector2 = e[1]
		var parts: Array = [[a, b]]
		if s == lad and loft <= 0.0:
			var d := (b - a).normalized()
			parts = [[a, foot - d * 0.6], [foot + d * 0.6, b]]
		for q: Array in parts:
			var c: Vector2 = ((q[0] as Vector2) + (q[1] as Vector2)) * 0.5
			var l := (q[1] as Vector2) - (q[0] as Vector2)
			if l.length() > 0.1:
				k.look(Vector3(c.x, tall + 0.1, c.y), Vector3(maxf(absf(l.x), 0.24), 0.24, maxf(absf(l.y), 0.24)))
	h["busy"] = []
	if loft <= 0.0:
		_on_top(k, h, m, foot)
	k.done().visibility_range_end = 230.0
	if _said < SAID.size() and h.get("first", false):
		_words("ROOFS = SAFE", city.middle(h, "-z") + Vector2(0, -0.03), 2.6, "-z", 0.5)
		_words("OFF THE STREET BEFORE DARK", city.middle(h, "-x") + Vector2(-0.03, 1.5), 2.4, "-x", 0.42)
		_said += 2


func _words(t: String, at: Vector2, y: float, side: String, size: float) -> void:
	var l := Label3D.new()
	l.text = t
	l.font_size = 96
	l.pixel_size = size / 96.0
	l.modulate = Color(0.55, 0.06, 0.04) if _r.randf() < 0.6 else Color(0.62, 0.6, 0.55)
	l.outline_size = 0
	l.shaded = true
	l.double_sided = false
	l.position = Vector3(at.x, y, at.y)
	var o: Vector2 = city.out_of(side)
	l.rotation = Vector3(0, atan2(o.x, o.y), _r.randf_range(-0.05, 0.05))
	l.visibility_range_end = 60.0
	add_child(l)


func _ladder(k: Kit, foot: Vector2, o: Vector2, tall: float) -> void:
	var side := o.orthogonal()
	k.mat(Color(0.5, 0.36, 0.06), "metal", 0.6, 0.4)                    # yellow, so you find it
	for s: float in [-0.27, 0.27]:
		var p := foot + o * 0.26 + side * s
		k.b.cyl(Vector3(p.x, -0.1, p.y), Vector3(p.x, tall + 1.05, p.y), 0.032, 6)
		var q := foot - o * 0.5 + side * s
		k.b.cyl(Vector3(p.x, tall + 1.05, p.y), Vector3(q.x, tall + 1.05, q.y), 0.032, 6)
		k.b.cyl(Vector3(q.x, tall + 1.05, q.y), Vector3(q.x, tall, q.y), 0.032, 6)
		for y in range(1, int(tall), 3):
			k.b.cyl(Vector3(p.x, y, p.y), Vector3(p.x - o.x * 0.3, y, p.y - o.y * 0.3), 0.022, 5)
	for i in int(tall / 0.32) + 1:
		var a := foot + o * 0.26 - side * 0.27
		var b := foot + o * 0.26 + side * 0.27
		k.b.cyl(Vector3(a.x, 0.15 + i * 0.32, a.y), Vector3(b.x, 0.15 + i * 0.32, b.y), 0.02, 5)


## Things on a roof, all near its corners: there has to be room for a hut in the middle.
func _on_top(k: Kit, h: Dictionary, m: Vector2, foot: Vector2) -> void:
	var half := ((h["hi"] - h["lo"]) as Vector2) * 0.5
	var y: float = h["h"]
	var n := 0
	for s: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		var c := m + s * (half - Vector2(1.7, 1.7))
		if c.distance_to(foot) < 4.5 or _r.randf() < 0.25 or n > 2:
			continue
		var at := Vector3(c.x, y, c.y)
		n += 1
		match _r.randi() % 3:
			0:                                                              # an air conditioner
				k.mat(Color(0.34, 0.34, 0.32), "metal", 0.7, 0.4)
				k.look(at + Vector3(0, 0.5, 0), Vector3(1.5, 0.9, 1.1))
				k.mat(Color(0.06, 0.06, 0.06), "plain", 0.9)
				k.b.cyl(at + Vector3(0, 0.95, 0), at + Vector3(0, 0.98, 0), 0.42, 14)
				city._box(at + Vector3(0, 0.48, 0), Vector3(1.5, 0.96, 1.1))
				h["busy"].append([c, 1.1])
			1:                                                              # a tank of water on legs
				k.mat(WOOD * 0.8, "planks", 0.95)
				k.b.cyl(at + Vector3(0, 1.5, 0), at + Vector3(0, 3.3, 0), 1.1, 14)
				k.b.cyl(at + Vector3(0, 3.3, 0), at + Vector3(0, 4.0, 0), 1.2, 14, true, 0.05)
				k.mat(RUST, "metal", 0.8, 0.3)
				for i in 4:
					var o := Vector3([-0.7, 0.7, 0.7, -0.7][i], 0, [-0.7, -0.7, 0.7, 0.7][i])
					k.b.cyl(at + o, at + o + Vector3(0, 1.6, 0), 0.06, 6)
				city._box(at + Vector3(0, 1.65, 0), Vector3(1.8, 3.3, 1.8))
				h["busy"].append([c, 1.5])
			_:                                                              # a chimney and an aerial
				k.mat(Color(0.26, 0.12, 0.08), "brick", 0.95)
				k.look(at + Vector3(0, 0.8, 0), Vector3(0.9, 1.6, 0.9))
				k.mat(Color(0.2, 0.2, 0.2), "plain", 0.5, 0.6)
				k.b.cyl(at + Vector3(0.7, 0, 0.2), at + Vector3(0.75, 3.4, 0.2), 0.025, 5)
				for i in 4:
					k.b.cyl(at + Vector3(0.3, 2.3 + i * 0.28, 0.2), at + Vector3(1.2, 2.3 + i * 0.28, 0.2), 0.012, 4)
				city._box(at + Vector3(0, 0.8, 0), Vector3(0.9, 1.6, 0.9))
				h["busy"].append([c, 0.9])


## An open shop: its window's gone, and there are still a few things on the shelves.
func _shop(k: Kit, h: Dictionary, mid: Vector2, o: Vector2, side: Vector2, deep: float, half: float) -> void:
	var at := func(out_: float, along: float, y: float) -> Vector3:
		var p := mid + o * out_ + side * along
		return Vector3(p.x, y, p.y)
	var size := func(so: float, ss: float, y: float) -> Vector3: return Vector3(absf(o.x) * so + side.x * ss, y, absf(o.y) * so + side.y * ss)
	k.mat(Color(0.26, 0.25, 0.21), "tiles", 0.8)
	k.look(at.call(0.0, 0.0, 0.01), size.call(deep, half * 2.0, 0.03))
	k.mat(Color(0.36, 0.33, 0.26), "plain", 0.95)
	k.look(at.call(-deep * 0.5 + 0.03, 0.0, FLOOR * 0.5), size.call(0.06, half * 2.0, FLOOR))
	for s: float in [-1.0, 1.0]:
		k.look(at.call(0.0, s * (half - 0.21), FLOOR * 0.5), size.call(deep, 0.42, FLOOR))
	k.mat(Color(0.2, 0.19, 0.175), "plain", 0.95)
	k.look(at.call(0.0, 0.0, FLOOR + 0.02), size.call(deep, half * 2.0, 0.06))
	k.mat(Color(0.15, 0.09, 0.05), "planks", 0.9)
	k.look(at.call(deep * 0.5 - 0.02, 0.0, FLOOR - 0.2), size.call(0.2, half * 2.0, 0.42))
	for s: float in [-0.6, 0.6]:                                         # shelves on the back wall, and a counter
		for y: float in [0.6, 1.2, 1.8]:
			k.mat(WOOD * 0.8, "planks", 0.9)
			k.look(at.call(-deep * 0.5 + 0.35, s * half, y), size.call(0.5, half * 0.6, 0.05))
			for i in 4:
				if _r.randf() < 0.5:
					k.mat([Color(0.45, 0.13, 0.08), Color(0.14, 0.26, 0.34), Color(0.42, 0.36, 0.2), Color(0.2, 0.3, 0.16)][_r.randi() % 4], "plain", 0.8)
					k.look(at.call(-deep * 0.5 + 0.35, s * half + (i - 1.5) * half * 0.14, y + 0.15), size.call(0.2, 0.2, 0.22))
		city._box(at.call(-deep * 0.5 + 0.35, s * half, 1.0), size.call(0.55, half * 0.62, 2.0))
	var sign_ := Label3D.new()
	sign_.text = h["name"]
	sign_.font_size = 96
	sign_.pixel_size = 0.0075
	sign_.modulate = Color(0.75, 0.62, 0.35)
	sign_.outline_size = 0
	sign_.shaded = true
	sign_.double_sided = false
	sign_.position = at.call(deep * 0.5 + 0.12, 0.0, FLOOR - 0.2)
	sign_.rotation.y = atan2(o.x, o.y)
	sign_.visibility_range_end = 90.0
	add_child(sign_)


## The top floor, open on one side: somebody lives here.
func _loft(k: Kit, h: Dictionary, m: Vector2) -> void:
	var lo: Vector2 = h["lo"]
	var hi: Vector2 = h["hi"]
	var y: float = h["loft"]
	var tall: float = h["h"]
	var o: Vector2 = city.out_of(h["ladder"])
	k.mat(Color(0.33, 0.24, 0.15), "planks", 0.9)
	k.look(Vector3(m.x, y - 0.05, m.y), Vector3(hi.x - lo.x, 0.12, hi.y - lo.y))
	city._box(Vector3(m.x, tall - 0.15, m.y), Vector3(hi.x - lo.x, 0.3, hi.y - lo.y))
	k.mat(Color(0.37, 0.33, 0.25), "plain", 0.95)
	for s: String in ["-x", "+x", "-z", "+z"]:
		if s == h["ladder"]:
			continue
		var e := _ends(lo, hi, s)
		var c: Vector2 = ((e[0] as Vector2) + (e[1] as Vector2)) * 0.5 - (city.out_of(s) as Vector2) * 0.16
		var l := (e[1] as Vector2) - (e[0] as Vector2)
		k.look(Vector3(c.x, (y + tall) * 0.5, c.y), Vector3(maxf(absf(l.x), 0.3), tall - y, maxf(absf(l.y), 0.3)))
		city._box(Vector3(c.x, (y + tall) * 0.5, c.y), Vector3(maxf(absf(l.x), 0.3), tall - y, maxf(absf(l.y), 0.3)))
	k.mat(Color(0.22, 0.21, 0.195), "concrete", 0.95)
	for s: float in [-1.0, 1.0]:                                          # what holds the ceiling up on the open side
		var p: Vector2 = city.middle(h, h["ladder"]) - o * 0.3 + o.orthogonal() * s * 5.9
		if absf(p.x - m.x) < (hi.x - lo.x) * 0.5 and absf(p.y - m.y) < (hi.y - lo.y) * 0.5:
			k.look(Vector3(p.x, (y + tall) * 0.5, p.y), Vector3(0.35, tall - y, 0.35))
			city._box(Vector3(p.x, (y + tall) * 0.5, p.y), Vector3(0.35, tall - y, 0.35))
	# a table to trade over, mattresses, boxes, blankets on a line, and lamps
	var side := o.orthogonal()
	var t := m - o * 0.3
	k.mat(WOOD, "planks", 0.9)
	k.look(Vector3(t.x, y + 0.86, t.y), Vector3(absf(side.x) * 2.4 + absf(o.x) * 0.8, 0.08, absf(side.y) * 2.4 + absf(o.y) * 0.8))
	k.look(Vector3(t.x, y + 0.43, t.y), Vector3(absf(side.x) * 2.2 + absf(o.x) * 0.6, 0.8, absf(side.y) * 2.2 + absf(o.y) * 0.6))
	city._box(Vector3(t.x, y + 0.45, t.y), Vector3(absf(side.x) * 2.4 + absf(o.x) * 0.8, 0.9, absf(side.y) * 2.4 + absf(o.y) * 0.8))
	for i in 5:
		var q := t + side * (i - 2) * 0.42 + o * _r.randf_range(-0.15, 0.15)
		k.mat([Color(0.5, 0.12, 0.08), Color(0.16, 0.3, 0.18), Color(0.55, 0.44, 0.14), Color(0.14, 0.24, 0.36), Color(0.4, 0.4, 0.38)][i], "plain", 0.6, 0.2)
		k.b.bbox(Vector3(q.x, y + 1.0, q.y), Vector3(0.18, 0.2 + 0.08 * (i % 2), 0.18), 0.02)
	for i in 3:
		var q := m - o * (4.6) + side * (i - 1) * 3.4
		k.mat([Color(0.32, 0.2, 0.18), Color(0.2, 0.26, 0.3), Color(0.33, 0.31, 0.22)][i], "plain", 1.0)
		k.b.bbox(Vector3(q.x, y + 0.14, q.y), Vector3(absf(side.x) * 0.95 + absf(o.x) * 2.0, 0.24, absf(side.y) * 0.95 + absf(o.y) * 2.0), 0.06)
	for s: float in [-1.0, 1.0]:
		var q := m + o * 1.6 + side * s * 2.4
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.68, 0.34)
		l.light_energy = 3.2
		l.omni_range = 12.0
		l.position = Vector3(q.x, tall - 0.8, q.y)
		l.distance_fade_enabled = true
		l.distance_fade_begin = 90.0
		add_child(l)
		k.glow(Color(1.0, 0.62, 0.25), 0.8)
		k.b.sphere(l.position, 0.09, 8, 6)
		k.mat(Color(0.05, 0.05, 0.05), "plain")
		k.b.cyl(l.position, l.position + Vector3(0, 0.5, 0), 0.01, 4)


# ---------------------------------------------------------------- ruins
## Four walls with bits missing, what's left of the floors, and rubble inside. There's a way in on two sides at least.
func _ruin(h: Dictionary) -> void:
	var lo: Vector2 = h["lo"]
	var hi: Vector2 = h["hi"]
	var m := (lo + hi) * 0.5
	var tall: float = h["h"]
	var k := Kit.new(self, "Ruin")
	k.b.dirt_top = 2.0
	var corner := {}                                                       # how high it still is at each corner
	for c: Vector2 in [lo, Vector2(hi.x, lo.y), hi, Vector2(lo.x, hi.y)]:
		corner[c] = tall * _r.randf_range(0.25, 1.0)
	var gaps: Array = ["-x", "+x", "-z", "+z"]
	gaps.shuffle() if false else null
	var first := _r.randi() % 4
	for i in 4:
		var s: String = gaps[i]
		var e := _ends(lo, hi, s)
		var a: Vector2 = e[0]
		var b: Vector2 = e[1]
		var n := roundi(a.distance_to(b) / 2.6)
		var gap := _r.randi_range(1, n - 2) if i == first or i == (first + 1 + _r.randi() % 3) % 4 or _r.randf() < 0.5 else -1
		for j in n:
			if j == gap or (j == gap + 1 and n > 7 and gap >= 0):
				_heap(Vector3(a.lerp(b, (j + 0.5) / n).x, 0, a.lerp(b, (j + 0.5) / n).y), 0.9, 4)
				continue
			var p := a.lerp(b, float(j) / n)
			var q := a.lerp(b, float(j + 1) / n)
			var u := (j + 0.5) / n
			var y := lerpf(corner[_key(corner, a)], corner[_key(corner, b)], u) * _r.randf_range(0.62, 1.15)
			y = clampf(y, 2.4, tall)
			_wall(p, q, 0.0, y, h, true, y, a.distance_to(p))
			var o: Vector2 = city.out_of(s)
			_wall(q - o * 0.34, p - o * 0.34, 0.0, y, h, true, y, a.distance_to(p))
			var c := (p + q) * 0.5 - o * 0.17
			var l := q - p
			city._box(Vector3(c.x, (y - 0.5) * 0.5, c.y), Vector3(maxf(absf(l.x), 0.36), y - 0.5, maxf(absf(l.y), 0.36)))
	k.mat(Color(0.24, 0.23, 0.21), "concrete", 0.95)
	var back: Vector2 = city.out_of(["-x", "+x", "-z", "+z"][_r.randi() % 4])
	var full := hi - lo
	var stands := INF                                                       # (only as high as the wall they hang on)
	for c: Vector2 in corner:
		if (c - m).dot(back) > 0.0:
			stands = minf(stands, float(corner[c]) * 0.62)
	for f in range(1, 9):                                                    # floors that haven't quite come down
		if f * FLOOR > stands or _r.randf() < 0.2:
			continue
		var deep := _r.randf_range(2.0, full.dot(back.abs()) * 0.5)
		var c := m + back * (full.dot(back.abs()) * 0.5 - 0.4 - deep * 0.5)
		var side := back.orthogonal().abs()
		var wide := full.dot(side) - 0.8
		var s := Vector3(back.abs().x * deep + side.x * wide, 0.26, back.abs().y * deep + side.y * wide)
		k.look(Vector3(c.x, f * FLOOR, c.y), s, Basis(Vector3(side.x, 0, side.y), 0.0))
		city._box(Vector3(c.x, f * FLOOR, c.y), s)
		k.mat(RUST, "plain", 0.9, 0.2)
		for i in 6:                                                            # iron sticking out of the edge
			var e := c - back * deep * 0.5 + side * _r.randf_range(-0.45, 0.45) * wide
			k.b.cyl(Vector3(e.x, f * FLOOR, e.y), Vector3(e.x - back.x * _r.randf_range(0.5, 1.4), f * FLOOR + _r.randf_range(-0.7, 0.3), e.y - back.y * _r.randf_range(0.5, 1.4)), 0.016, 4)
		k.mat(Color(0.24, 0.23, 0.21), "concrete", 0.95)
	k.done().visibility_range_end = 200.0
	for i in 5:
		_heap(Vector3(m.x + _r.randf_range(-0.36, 0.36) * full.x, 0, m.y + _r.randf_range(-0.36, 0.36) * full.y), 1.7, 9)


static func _key(d: Dictionary, p: Vector2) -> Vector2:
	for k: Vector2 in d:
		if k.distance_to(p) < 0.1:
			return k
	return d.keys()[0]


## Bits of wall and concrete lying in a heap (only for looks: you walk through the small ones).
func _heap(at: Vector3, r: float, n: int) -> void:
	for i in n:
		var a := _r.randf() * TAU
		var d := _r.randf() * r
		var s := _r.randf_range(0.14, 0.5) * (1.3 - d / r * 0.6)
		_chunks.append(Transform3D(Basis.from_euler(Vector3(_r.randf_range(-0.6, 0.6), _r.randf() * TAU, _r.randf_range(-0.6, 0.6))).scaled(Vector3(s * _r.randf_range(0.8, 2.0), s * _r.randf_range(0.4, 0.9), s * _r.randf_range(0.7, 1.4))), at + Vector3(cos(a) * d, s * 0.18, sin(a) * d)))


## A house that's come right down: a hill of rubble you can walk over.
func _rubble(h: Dictionary) -> void:
	var m: Vector2 = ((h["lo"] as Vector2) + (h["hi"] as Vector2)) * 0.5
	var half := ((h["hi"] - h["lo"]) as Vector2) * 0.5
	var pts := PackedVector3Array()
	for ring: Array in [[1.0, -0.2], [0.8, 0.9], [0.5, 1.9], [0.22, 2.4]]:
		for i in 12:
			var a := TAU * i / 12.0
			pts.append(Vector3(cos(a) * half.x * float(ring[0]) * 0.9, ring[1], sin(a) * half.y * float(ring[0]) * 0.9))
	var b := StaticBody3D.new()
	b.collision_layer = 1
	b.collision_mask = 0
	b.position = Vector3(m.x, 0, m.y)
	add_child(b)
	var cs := CollisionShape3D.new()
	var sh := ConvexPolygonShape3D.new()
	sh.points = pts
	cs.shape = sh
	b.add_child(cs)
	city._block(m, half * 0.62)
	var k := Kit.new(self, "Rubble")
	k.mat(Color(0.2, 0.17, 0.14), "concrete", 1.0)
	var rings: Array = []
	for q: Array in [[1.02, -0.25], [0.8, 0.8], [0.5, 1.8], [0.2, 2.3]]:
		var row := PackedVector3Array()
		for i in 12:
			var a := TAU * i / 12.0
			row.append(Vector3(m.x + cos(a) * half.x * float(q[0]) * 0.9, float(q[1]) + 0.12 * sin(i * 2.7), m.y + sin(a) * half.y * float(q[0]) * 0.9))
		rings.append(row)
	k.b.loft(rings, false, true)
	k.done().visibility_range_end = 200.0
	for i in 60:
		var a := _r.randf() * TAU
		var d := sqrt(_r.randf()) * 0.95
		var y := 2.4 * (1.0 - smoothstep(0.15, 1.0, d))
		_heap(Vector3(m.x + cos(a) * half.x * d, y, m.y + sin(a) * half.y * d), 0.6, 2)


## The petrol station: a roof on four legs, two pumps, and some cans still full.
func _gas(h: Dictionary) -> void:
	var m: Vector2 = ((h["lo"] as Vector2) + (h["hi"] as Vector2)) * 0.5
	var k := Kit.new(self, "Gas")
	k.b.dirt_top = 1.2
	k.mat(Color(0.5, 0.14, 0.08), "metal", 0.6, 0.3)
	k.look(Vector3(m.x, 4.9, m.y), Vector3(10.4, 0.5, 8.0), Basis(Vector3.BACK, 0.035))
	city._box(Vector3(m.x, 4.9, m.y), Vector3(10.4, 0.5, 8.0))
	k.mat(Color(0.42, 0.41, 0.38), "metal", 0.6, 0.3)
	for x: float in [-4.2, 4.2]:
		for z: float in [-3.0, 3.0]:
			k.look(Vector3(m.x + x, 2.4, m.y + z), Vector3(0.3, 4.8, 0.3))
			city._box(Vector3(m.x + x, 2.4, m.y + z), Vector3(0.3, 4.8, 0.3))
	for x: float in [-1.6, 1.6]:
		k.mat(Color(0.5, 0.42, 0.12), "metal", 0.6, 0.3)
		k.look(Vector3(m.x + x, 0.8, m.y), Vector3(0.7, 1.6, 0.5))
		city._box(Vector3(m.x + x, 0.8, m.y), Vector3(0.7, 1.6, 0.5))
		k.mat(Color(0.05, 0.06, 0.06), "plain", 0.3)
		k.look(Vector3(m.x + x, 1.3, m.y + 0.26), Vector3(0.46, 0.3, 0.02))
	k.done().visibility_range_end = 200.0
	_words("GAS", m + Vector2(0, 4.05), 4.88, "+z", 0.62)


# ---------------------------------------------------------------- in the streets
func car(p: Vector2, yaw: float, _i: int) -> void:
	if _car == null:
		_car = CarModels.wreck()
	var c := _car.duplicate() as Node3D
	c.position = Vector3(p.x, -0.06, p.y)
	c.rotation = Vector3(0, yaw, _r.randf_range(-0.05, 0.05))
	_ranges(c)
	add_child(c)


static func _ranges(n: Node) -> void:
	if n is GeometryInstance3D:
		(n as GeometryInstance3D).visibility_range_end = 120.0
	for c in n.get_children():
		_ranges(c)


func big(what: String, p: Vector2, yaw: float) -> void:
	var k := Kit.new(self, what.capitalize(), Vector3(p.x, 0, p.y), yaw)
	k.b.dirt_top = 1.6
	if what == "bus":
		k.mat(Color(0.5, 0.36, 0.08), "metal", 0.6, 0.25)
		k.look(Vector3(0, 0.95, 0), Vector3(2.5, 1.1, 10.4))
		k.look(Vector3(0, 2.8, 0), Vector3(2.5, 0.24, 10.4))
		for z in 8:
			for s: float in [-1.22, 1.22]:
				k.look(Vector3(s, 2.1, -4.9 + z * 1.4), Vector3(0.07, 1.3, 0.16))
		k.mat(Color(0.05, 0.055, 0.06), "plain", 0.2, 0.3)
		k.look(Vector3(0, 2.05, 0), Vector3(2.38, 1.2, 10.2))
		k.mat(RUST, "plain", 0.95)
		k.look(Vector3(1.26, 0.9, 1.0), Vector3(0.02, 0.7, 2.4))
	else:
		k.mat(Color(0.14, 0.17, 0.09), "metal", 0.8, 0.2)
		k.look(Vector3(0, 0.9, 0.9), Vector3(2.4, 0.5, 5.2))
		k.look(Vector3(0, 1.35, -2.4), Vector3(2.2, 1.4, 1.6))
		k.look(Vector3(0, 0.95, -3.3), Vector3(2.0, 0.7, 0.7))
		k.mat(Color(0.2, 0.21, 0.12), "plain", 1.0)
		for z: float in [-0.9, 1.0, 2.9]:
			k.look(Vector3(0, 2.32, z), Vector3(2.4, 0.08, 1.7))
		for s: float in [-1.18, 1.18]:
			k.look(Vector3(s, 1.75, 1.0), Vector3(0.05, 1.2, 4.9))
	k.mat(Color(0.03, 0.03, 0.03), "plain", 0.95)
	for z: float in ([-3.4, 3.2] if what == "bus" else [-2.5, 0.8, 2.4]):
		for s: float in [-1.05, 1.05]:
			k.b.cyl(Vector3(s - 0.16, 0.46, z), Vector3(s + 0.16, 0.46, z), 0.46, 14)
	k.done().visibility_range_end = 160.0
	k.body.queue_free()


## A fire in an old drum: somebody was here. (Zombies keep away from it.)
func fire(p: Vector2) -> void:
	var at := Vector3(p.x, 0, p.y)
	var k := Kit.new(self, "Drum", at)
	k.mat(RUST, "metal", 0.9, 0.3)
	k.b.cyl(Vector3.ZERO, Vector3(0, 0.9, 0), 0.3, 14)
	k.glow(Color(1.0, 0.45, 0.1), 2.0)
	k.b.cyl(Vector3(0, 0.9, 0), Vector3(0, 0.92, 0), 0.26, 12)
	k.done().visibility_range_end = 120.0
	k.body.queue_free()
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.5, 0.18)
	l.light_energy = 5.0
	l.omni_range = 15.0
	l.position = at + Vector3(0, 1.7, 0)
	l.distance_fade_enabled = true
	l.distance_fade_begin = 80.0
	add_child(l)
	var tw := l.create_tween().set_loops()
	for i in 5:
		tw.tween_property(l, "light_energy", 3.6 + 2.6 * fmod(i * 0.618, 1.0), 0.09 + 0.05 * (i % 3))
	fires.append(at)


# ---------------------------------------------------------------- put it all together
func finish() -> void:
	_tops.done()
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = _v
	a[Mesh.ARRAY_NORMAL] = _n
	a[Mesh.ARRAY_TEX_UV] = _uv
	a[Mesh.ARRAY_TEX_UV2] = _uv2
	a[Mesh.ARRAY_COLOR] = _c
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	walls = MeshInstance3D.new()
	walls.mesh = m
	walls.material_override = facade
	add_child(walls)
	for i in 26:                                                          # street lamps, most of them bent
		var z := -112.0 + i * 9.0
		_lamps.append(Transform3D(Basis(Vector3.UP, PI * 0.5 if i % 2 == 0 else -PI * 0.5) * Basis(Vector3.BACK, _r.randf_range(-0.22, 0.22)), Vector3(12.4 if i % 2 == 0 else -12.4, 0, z)))
	var k := Kit.new(self, "Lamp")
	k.mat(Color(0.15, 0.16, 0.15), "plain", 0.6, 0.5)
	k.b.cyl(Vector3(0, -0.2, 0), Vector3(0, 6.0, 0), 0.07, 7, false, 0.045)
	k.b.cyl(Vector3(0, 6.0, 0), Vector3(0, 6.5, -1.5), 0.04, 6, false)
	k.b.bbox(Vector3(0, 6.46, -1.7), Vector3(0.2, 0.1, 0.5), 0.03)
	_many(k.b.commit("lamp"), _lamps, 150.0)
	k.root.queue_free()
	var c := Kit.new(self, "Chunk")
	c.mat(Color(0.27, 0.255, 0.235), "concrete", 0.98)
	c.b.bbox(Vector3.ZERO, Vector3.ONE, 0.16)
	_many(c.b.commit("chunk"), _chunks, 90.0)
	c.root.queue_free()
	var far: Array = []                                                    # the rest of the city, all round: you only see it through the haze
	for i in 260:
		var p := Vector2.from_angle(_r.randf() * TAU) * _r.randf_range(140.0, 420.0)
		if absf(p.x) < 128.0 and absf(p.y) < 145.0:
			continue
		var y := _r.randf_range(8.0, 34.0)
		far.append(Transform3D(Basis(Vector3.UP, _r.randi_range(0, 3) * PI * 0.5).scaled(Vector3(_r.randf_range(10, 24), y, _r.randf_range(10, 24))), Vector3(p.x, y * 0.5 - 1.0, p.y)))
	var f := Kit.new(self, "Far")
	f.mat(Color(0.13, 0.12, 0.11), "brick", 1.0)
	f.b.box(Vector3.ZERO, Vector3.ONE)
	_many(f.b.commit("far"), far, 0.0)
	f.root.queue_free()
	for h: Dictionary in city.houses:                                      # what people have painted on the walls
		if _said >= SAID.size():
			break
		if h["kind"] == "roof" and not h.get("first", false) and _r.randf() < 0.45:
			var s: String = city._outer(h)[0]
			if s != h["front"] and s != h["ladder"]:
				_words(SAID[[1, 2, 4, 5, 1, 2][_said % 6]], (city.middle(h, s) as Vector2) + (city.out_of(s) as Vector2) * 0.03, 2.3, s, 0.6)
				_said += 1
	if _car:
		_car.free()
	_v.clear()
	_n.clear()
	_uv.clear()
	_uv2.clear()
	_c.clear()


func _many(mesh: ArrayMesh, at: Array, far: float) -> void:
	for i in mesh.get_surface_count():
		mesh.surface_set_material(i, Kit.material())
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = at.size()
	for i in at.size():
		mm.set_instance_transform(i, at[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	if far > 0.0 and at.size() < 60:
		mi.visibility_range_end = 0.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if far > 0.0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
