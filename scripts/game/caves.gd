extends Node3D
## The caves: three small ones, and the old mine far out on the map. In the forest you only see their mouths (rocks with a hole);
## what's inside is far to the west, like the dead city is to the east, so nothing out there can hear or reach you.
## A cave is a list of tunnels and rooms (_tun). From those come: _s (how far inside you are), _f (the floor), _h (how high it is),
## one number for every metre; the rock wall you see and bump into (rocks.gd); and where creatures can walk (grid, wide).
## Everything here has its own dice: the forest stays exactly as it was, also one that was saved before there were caves.

const GD := preload("res://scripts/data/game_data.gd")
const Rocks := preload("res://scripts/game/rocks.gd")
const Look := preload("res://scripts/game/cave_look.gd")
const ORIGIN := Vector3(-1660, 0, -118)
const W := 330                    # metres: how much room there is for all of them together
const D := 238
const WATER := -25.35             # how high the lake is
const NAMES := ["Drip Cave", "Lantern Cave", "Singing Cave", "The Old Mine"]
const BIG := 3
const TINT := [Color(0.86, 0.97, 1.08), Color(1.1, 0.96, 0.8), Color(0.98, 0.9, 1.08), Color(1.0, 0.94, 0.88)]

var rng := RandomNumberGenerator.new()
var caves: Array = []             # {i, name, door (its mouth in the forest), yaw (the way out of it), e (Vector2: where you come in), way (Vector2: inwards), lo, hi, spots, ores}
var ores: Array = []              # {cave, pos, yaw, what, size, stone (it's really a stone man)}
var lamps: Array = []             # {pos, col, far, power, kind}
var things: Array = []            # stalagmites and boulders: {pos, r, h, kind, yaw}
var rail := PackedVector3Array()  # the mine's railway, every metre (world)
var lockers: Array = []           # {pos, yaw}
var pillars: Array = []           # the big crystals in the hall: {pos, r, h}
var hall := Vector3.ZERO          # the middle of the crystal hall
var hall_r := 25.0
var island := Vector3.ZERO
var landings: Array = []          # where you get in and out of a boat: {pos (on land), boat (on the water), yaw}
var cage := Vector3.ZERO          # the old mine lift, down in the hall ...
var cage_top := Vector3.ZERO      # ... and up by the entrance
var dirt: Array = []              # rocks round the mouths, for the plants: [Vector2, r]
var grid := AStarGrid2D.new()     # where a creature can walk (1 m squares, local)
var wide := AStarGrid2D.new()     # ... and where the big machine fits
var _s := PackedFloat32Array()
var _f := PackedFloat32Array()
var _h := PackedFloat32Array()
var _blobs: Array = []            # [a, b (Vector3: x, floor, z), ra, rb, ha, hb, bias, rough]
var _n2 := FastNoiseLite.new()
var _n3 := FastNoiseLite.new()
var _mat: ShaderMaterial
var _mossy: ShaderMaterial
var gem: ShaderMaterial           # what crystals are made of
var look: Look


## Is this down in a cave?
static func here(p: Vector3) -> bool:
	return p.x < -800.0


static func local(p: Vector3) -> Vector2:
	return Vector2(p.x - ORIGIN.x, p.z - ORIGIN.z)


func world(p: Vector2, up := 0.0) -> Vector3:
	return Vector3(p.x + ORIGIN.x, floor_at(p) + up, p.y + ORIGIN.z)


func build(sd: int, forest: Node3D, avoid: Array) -> void:
	name = "Caves"
	rng.seed = sd * 23 + 9
	_n2.seed = sd * 3 + 17
	_n2.frequency = 0.09
	_n2.fractal_octaves = 2
	_n3.seed = sd * 7 + 5
	_n3.frequency = 0.17
	_n3.fractal_octaves = 2
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://shaders/cave.gdshader")
	_mat.set_shader_parameter("noise_tex", forest._noise_picture(FastNoiseLite.TYPE_VALUE, 0.125, 1))
	_mat.set_shader_parameter("fbm_tex", forest._noise_picture(FastNoiseLite.TYPE_VALUE, 0.0625, 4))
	_mossy = _mat.duplicate()
	_mossy.set_shader_parameter("moss", 1.0)
	_mossy.set_shader_parameter("glitter", 0.0)
	gem = ShaderMaterial.new()
	gem.shader = preload("res://shaders/crystal.gdshader")
	gem.set_shader_parameter("noise_tex", _mat.get_shader_parameter("noise_tex"))
	_sites(forest, sd, avoid)
	for c: Dictionary in caves:
		if c["i"] == BIG:
			_mine(c)
		else:
			_small(c)
	_measure()
	_furnish()
	_grids()
	look = Look.new()
	add_child(look)
	look.start(self)
	for c: Dictionary in caves:
		look.mouth(c, forest)


# ---------------------------------------------------------------- where the mouths are
## Rocks among the trees, far from the camps and the track. One of them near the end of old tire tracks; the mine far out.
func _sites(forest: Node3D, _sd: int, avoid: Array) -> void:
	var ends: Array = forest.trucks.filter(func(e: Dictionary) -> bool: return e["what"] == "load")
	for i in [BIG, 0, 1, 2]:
		var best := INF
		var got := {}
		for tries in 1500:
			var p := Vector2(rng.randf_range(-196, 196), rng.randf_range(-196, 196))
			var yaw := rng.randf() * TAU
			if i == 0 and not ends.is_empty():             # (somebody drove out here to get to it)
				var q: Vector3 = ends[tries % ends.size()]["pos"]
				p = Vector2(q.x, q.z) + Vector2.from_angle(yaw) * rng.randf_range(11.0, 24.0)
				yaw = rng.randf() * TAU
			var far := p.length()
			if far < (138.0 if i == BIG else 52.0) or maxf(absf(p.x), absf(p.y)) > 200.0 or not forest.room(p, 8.0) or forest.strip_gap(p) < 24.0:
				continue
			if Vector2(forest.hidden.x, forest.hidden.z).distance_to(p) < 22.0 or caves.any(func(c: Dictionary) -> bool: return Vector2(c["door"].x, c["door"].z).distance_to(p) < 62.0):
				continue
			if forest.trucks.any(func(e: Dictionary) -> bool: return Vector2(e["pos"].x, e["pos"].z).distance_to(p) < 10.5 or Vector2(e.get("driver", e["pos"]).x, e.get("driver", e["pos"]).z).distance_to(p) < 10.0):
				continue
			if avoid.any(func(a: Vector2) -> bool: return a.distance_to(p) < 13.0) or forest.scrap_spots.any(func(s: Vector3) -> bool: return Vector2(s.x, s.z).distance_to(p) < 7.0):
				continue
			var out := Vector2(-sin(yaw), -cos(yaw))
			var bad := 0.0
			for k in 8:                                    # the way in must be free (no trees, nothing's driven through)
				var q := p + out * (k - 3.0)
				bad += forest.trees_near(Vector3(q.x, 0, q.y), 2.2).size() * 4.0
				for l in 5:
					bad += 2.0 if forest._lanes.has(Vector2i(((q + out.orthogonal() * (l - 2.0) * 1.2) * 2.0).floor())) else 0.0
			bad += forest.trees_near(Vector3(p.x - out.x * 3.6, 0, p.y - out.y * 3.6), 3.4).size() * 1.5
			var g: float = forest.ground(p.x, p.y)
			bad += absf(forest.ground(p.x + out.x * 4.0, p.y + out.y * 4.0) - g) * 1.2 + absf(forest.ground(p.x - out.x * 4.0, p.y - out.y * 4.0) - g) * 1.4 + absf(forest.ground(p.x + out.y * 3.0, p.y - out.x * 3.0) - forest.ground(p.x - out.y * 3.0, p.y + out.x * 3.0)) * 0.8
			bad += maxf(0.0, 40.0 - forest.road_gap(p)) * 0.02
			if bad < best:
				best = bad
				got = {"i": i, "name": NAMES[i], "door": Vector3(p.x, g, p.y), "yaw": yaw, "ores": [], "spots": []}
		caves.append(got)
	caves.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["i"] < b["i"])


# ---------------------------------------------------------------- tunnels and rooms
## A tunnel from a to b (x, floor, z), or a room (a = b). r: half its width; h: how high. bias: whose floor wins where two meet.
func _tun(a: Vector3, b: Vector3, ra: float, rb: float, ha: float, hb: float, bias := 0.0, rough := 1.0) -> void:
	_blobs.append([a, b, ra, rb, ha, hb, bias, rough])


func _room(a: Vector3, r: float, h: float, bias := 0.0, rough := 1.0) -> void:
	_tun(a, a, r, r, h, h, bias, rough)


func _small(c: Dictionary) -> void:
	var i: int = c["i"]
	var o := Vector2(i * 68.0, 4.0)
	c["lo"] = o
	c["hi"] = o + Vector2(66, 64)
	c["e"] = o + Vector2(7, 32)
	c["way"] = Vector2(1, 0)
	var at := func(x: float, y: float, z: float) -> Vector3: return Vector3(o.x + x, y, o.y + z)
	var a: Vector3 = at.call(20.0, -1.6, 32.0 + rng.randf_range(-5, 5))
	var m: Vector3 = at.call(37.0, -4.2, 32.0 + rng.randf_range(-4, 4))
	_tun(at.call(4.6, 0, 32), at.call(12, -0.4, 32), 2.3, 2.3, 3.1, 3.2, 0.0, 0.5)
	_tun(at.call(12, -0.4, 32), a, 2.3, 2.4, 3.1, 3.5, 1.4)
	_room(a, 4.6, 4.6)
	_tun(a, m, 2.4, 2.7, 3.4, 4.0, 1.4)
	_room(m, rng.randf_range(8.0, 9.5), rng.randf_range(6.5, 8.5))
	c["spots"].append(Vector2(m.x, m.z))
	var side: Array = []
	var turn := rng.randf_range(-0.25, 0.25)
	for k: float in [-1.75, 1.75, 0.0]:
		var w := k + turn
		var far := rng.randf_range(15.0, 18.0)
		var y := -5.4 - rng.randf_range(0.0, 2.6)
		var r := rng.randf_range(4.4, 6.0)
		var q := Vector3(clampf(m.x + cos(w) * far, o.x + 9, o.x + 58), y, clampf(m.z + sin(w) * far, o.y + 8, o.y + 56))
		_tun(m, q, 2.6, 2.4, 3.8, 3.2, 1.4)
		_room(q, r, rng.randf_range(4.2, 6.0))
		side.append(q)
		c["spots"].append(Vector2(q.x, q.z))
	if rng.randf() < 0.6:                                  # a low crawl from one side room to another
		_tun(side[2], side[rng.randi() % 2], 2.1, 2.1, 3.0, 3.0, 1.0)
	if i == 0:                                             # (Drip Cave has a pool: just deep enough to splash in)
		_room(Vector3(m.x + 3.0, m.y - 0.5, m.z), 3.2, 6.0, 1.4)


func _mine(c: Dictionary) -> void:
	c["lo"] = Vector2(0, 74)
	c["hi"] = Vector2(W - 2, D - 2)
	c["e"] = Vector2(9, 155)
	c["way"] = Vector2(1, 0)
	_tun(Vector3(4.8, 0, 155), Vector3(38, -1, 155), 2.5, 2.7, 3.5, 3.9, 0.6, 0.4)
	_room(Vector3(44, -1, 155), 11.0, 7.5, 0.0, 0.3)
	_tun(Vector3(44, -1, 148), Vector3(44, -1, 137), 2.2, 2.2, 3.2, 3.2, 0.0, 0.3)
	_room(Vector3(44, -1, 135), 5.4, 4.2, 0.0, 0.3)
	cage_top = Vector3(44, -1, 131.6)
	var p: Array = [Vector3(38, -1, 158), Vector3(56, -1, 157), Vector3(70, -2, 150), Vector3(86, -5, 138), Vector3(104, -9, 120), Vector3(126, -12, 106), Vector3(150, -14, 100), Vector3(172, -15, 108), Vector3(188, -16, 124), Vector3(196, -17, 144), Vector3(188, -18, 164),
		Vector3(170, -19, 174), Vector3(150, -20, 180), Vector3(138, -21.5, 196), Vector3(150, -22.5, 211), Vector3(174, -23, 217), Vector3(200, -23.5, 213), Vector3(222, -24, 202), Vector3(236, -24, 189), Vector3(243, -24, 180)]
	var line := PackedVector3Array()
	for i in p.size() - 1:
		var a: Vector3 = p[i]
		var b: Vector3 = p[i + 1]
		var n := ceili(a.distance_to(b) / 2.0)
		for k in n:
			line.append(a.cubic_interpolate(b, p[maxi(i - 1, 0)], p[mini(i + 2, p.size() - 1)], float(k) / n))
	line.append(p[-1])
	for i in line.size() - 1:
		if i % 3 == 0:                                      # (a tunnel round the railway, wider here and there)
			var r := 2.35 + 0.5 * absf(sin(i * 0.37))
			_tun(line[i], line[mini(i + 3, line.size() - 1)], r, r, 3.4 + 0.5 * sin(i * 0.21), 3.4, 0.6, 0.25)
	var pit := Vector3(194, -23, 134)
	_room(pit, 15.5, 15.0, 1.6)
	_tun(Vector3(176, -15.2, 110), Vector3(203, -19.5, 116), 2.6, 2.4, 4.0, 5.0, 3.4, 0.3)
	_tun(Vector3(203, -19.5, 116), Vector3(206, -23, 130), 2.4, 2.4, 6.0, 8.0, 3.4, 0.3)
	_tun(Vector3(187, -23, 142), Vector3(177, -21, 157), 2.6, 2.4, 6.0, 4.6, 3.4, 0.3)
	_tun(Vector3(177, -21, 157), Vector3(170, -19, 173), 2.4, 2.6, 4.6, 3.8, 1.6, 0.3)
	# places where they dug
	for e: Array in [[Vector3(104, -9, 120), Vector3(114, -9.4, 137), 5.6], [Vector3(150, -14, 100), Vector3(153, -14.4, 83), 5.4], [Vector3(200, -23.5, 213), Vector3(213, -23.8, 227), 4.6]]:
		_tun(e[0], e[1], 2.4, 2.4, 3.3, 3.3, 1.0)
		_room(e[1], e[2], 4.8)
		c["spots"].append(Vector2(e[1].x, e[1].z))
	c["spots"].append(Vector2(pit.x + 4, pit.z + 3))
	_room(Vector3(240, -24, 184), 10.0, 7.0, 0.6, 0.3)
	# the lake
	for e: Array in [[Vector3(284, -30.4, 152), 26.0], [Vector3(300, -30.4, 168), 20.0], [Vector3(297, -30.0, 134), 19.0]]:
		_room(e[0], e[1], 19.0)
	_tun(Vector3(247, -24, 179), Vector3(264, -24.7, 169), 4.2, 3.6, 7.0, 10.0, 4.0, 0.3)
	_room(Vector3(290, -25.9, 151), 10.5, 15.0, 2.2, 1.0)
	_room(Vector3(290, -24.1, 151), 6.8, 14.0, 4.6, 0.9)
	_room(Vector3(295, -24.7, 119), 5.0, 8.0, 4.0, 0.3)
	_tun(Vector3(295, -24.7, 119), Vector3(287, -25.2, 105), 3.6, 2.4, 6.0, 3.6, 1.5, 0.4)
	_tun(Vector3(287, -25.2, 105), Vector3(256, -26.9, 98), 2.4, 3.0, 3.6, 4.6, 0.8, 0.4)
	_room(Vector3(240, -27, 100), hall_r, 18.0, 0.0, 0.5)
	_tun(Vector3(218, -27, 92), Vector3(208, -27, 88), 2.6, 3.4, 4.6, 4.0, 0.0, 0.3)
	_room(Vector3(207, -27, 88), 4.0, 4.4, 0.0, 0.3)
	hall = Vector3(240, -27, 100)
	island = Vector3(290, -24.35, 151)
	cage = Vector3(204.6, -27, 87)
	# the railway, every metre
	var left := 0.0
	for i in line.size() - 1:
		var a := line[i]
		var b := line[i + 1]
		var l := a.distance_to(b)
		while left < l:
			rail.append(a.lerp(b, left / l) + ORIGIN + Vector3(0, 0.12, 0))
			left += 1.0
		left -= l
	landings = [{"pos": Vector2(262.5, 169.8), "boat": Vector2(268.5, 165.8)}, {"pos": Vector2(286.4, 153.4), "boat": Vector2(279.4, 157.4)}, {"pos": Vector2(294.6, 121.5), "boat": Vector2(293.4, 129.0)}]


## From the list of tunnels: how far inside, the floor and the height, for every metre. And the rock round it.
func _measure() -> void:
	var t0 := Time.get_ticks_msec()
	_s.resize(W * D)
	_s.fill(-9.0)
	_f.resize(W * D)
	_f.fill(-60.0)
	_h.resize(W * D)
	_h.fill(3.0)
	var ww := PackedFloat32Array()
	ww.resize(W * D)
	var rough := PackedFloat32Array()
	rough.resize(W * D)
	var f := PackedFloat32Array()
	f.resize(W * D)
	var h := PackedFloat32Array()
	h.resize(W * D)
	for e: Array in _blobs:
		var a := Vector2(e[0].x, e[0].z)
		var ab := Vector2(e[1].x, e[1].z) - a
		var l2 := maxf(ab.length_squared(), 0.0001)
		var ra: float = e[2]
		var rb: float = e[3]
		var bias: float = e[6]
		var r := maxf(ra, rb) + 4.0
		for z in range(maxi(0, int(minf(a.y, a.y + ab.y) - r)), mini(D, int(maxf(a.y, a.y + ab.y) + r) + 1)):
			for x in range(maxi(0, int(minf(a.x, a.x + ab.x) - r)), mini(W, int(maxf(a.x, a.x + ab.x) + r) + 1)):
				var p := Vector2(x, z) - a
				var t := clampf(p.dot(ab) / l2, 0.0, 1.0)
				var d := lerpf(ra, rb, t) - (p - ab * t).length()
				if d < -4.0:
					continue
				var i := x + W * z
				_s[i] = maxf(_s[i], d)
				var k := exp(1.15 * minf(d, 2.6) + bias)
				ww[i] += k
				f[i] += k * lerpf(e[0].y, e[1].y, t)
				h[i] += k * lerpf(e[4], e[5], t)
				rough[i] += k * float(e[7])
	var low := PackedInt32Array()
	var high := PackedInt32Array()
	low.resize(W * D)
	high.resize(W * D)
	high.fill(-1)
	var top := 13                                           # the box goes from 40 m down to 12 m up
	var deep := 40
	var sy := top + deep
	var d := PackedFloat32Array()
	d.resize(W * D * sy)
	d.fill(-1.0)
	for z in D:
		for x in W:
			var i := x + W * z
			if ww[i] <= 0.0:
				continue
			var ro := rough[i] / ww[i]
			_s[i] = maxf(_s[i] + _n2.get_noise_2d(x, z) * 1.7 * ro + 0.1, (_s[i] - 0.7) * 1.2)          # (never so rough that a tunnel nearly shuts)
			_f[i] = f[i] / ww[i] + _n2.get_noise_2d(x * 1.7 + 300.0, z * 1.7) * 0.42 * ro
			_h[i] = h[i] / ww[i] * (1.0 + 0.45 * ro * _n2.get_noise_2d(x * 0.8, z * 0.8 + 500.0))
			var s := _s[i]
			if s < -1.6:
				continue
			var fl := _f[i] + 0.5 * pow(1.0 - clampf(s / 1.6, 0.0, 1.0), 2.0)
			_f[i] = fl
			var hh := _h[i]
			const R := 2.5
			var u := clampf((R - s) / R, 0.0, 1.7)
			var y0 := maxi(0, int(floorf(fl)) + deep - 2)
			var y1 := mini(sy - 1, int(fl + hh * 1.25) + deep + 3)
			low[i] = y0
			high[i] = y1
			for y in range(y0, y1 + 1):
				var up := y - deep - fl
				var v := up / hh
				var wall := (1.0 - sqrt(u * u + maxf(v, 0.0) * maxf(v, 0.0))) * R
				if up > 0.3 and wall < 2.0:
					wall += _n3.get_noise_3d(x, y, z) * (0.7 + 0.9 * ro) * clampf((up - 0.3) * 0.7, 0.0, 1.0) * clampf(minf(hh - 2.3, s) * 0.6, 0.22, 1.0)
				d[x + W * (y + sy * z)] = minf(up, wall)
	var t1 := Time.get_ticks_msec()
	var parts := Rocks.net(Vector3i(W, sy, D), d, low, high, ORIGIN + Vector3(0, -deep, 0), 1.0, _tint)
	var body := StaticBody3D.new()
	body.name = "Rock"
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	for e: Dictionary in parts:
		_put_rock(e, _mat, self, body)
	print("BUILD caves: %d ms, their rock %d ms, %d pieces" % [t1 - t0, Time.get_ticks_msec() - t1, parts.size()])


func _put_rock(e: Dictionary, mat: Material, to: Node3D, body: StaticBody3D) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = e["mesh"]
	mi.material_override = mat
	to.add_child(mi)
	var cs := CollisionShape3D.new()
	var sh := ConcavePolygonShape3D.new()
	sh.set_faces(e["faces"])
	sh.backface_collision = true
	cs.shape = sh
	body.add_child(cs)


func _tint(v: Vector3) -> Color:
	var p := local(v)
	var c := cave_at(v)
	var k: Color = TINT[c] if c >= 0 else Color.WHITE
	var wet := 0.45
	if c == 0:
		wet = 0.95
	elif c == BIG:
		wet = clampf((p.x - 215.0) / 30.0, 0.12, 0.8)
		var far := Vector2(hall.x, hall.z).distance_to(p)
		k = k.lerp(Color(0.86, 0.82, 1.2), clampf(1.4 - far / 26.0, 0.0, 1.0))
	return Color(k.r, k.g, k.b, wet)


# ---------------------------------------------------------------- asking about it
## Which cave this is in (-1 = none).
func cave_at(p: Vector3) -> int:
	if not here(p):
		return -1
	var q := local(p)
	return BIG if q.y > 72.0 else clampi(int(q.x / 68.0), 0, 2)


## Within r metres of the rocks round a cave's mouth, or right in front of it (out in the forest)?
func at_mouth(p: Vector3, r: float) -> bool:
	for c: Dictionary in caves:
		var out := Vector3(-sin(c["yaw"]), 0, -cos(c["yaw"]))
		for k: float in [3.2, -2.5]:
			var q: Vector3 = c["door"] - out * k
			if Vector2(q.x - p.x, q.z - p.z).length() < r + (5.4 if k > 0.0 else 2.6) * (1.3 if c["i"] == BIG else 1.0):
				return true
	return false


## Inside the solid part of the rocks round a mouth? They're hollow shells: nobody can walk in, but anything that's put down
## somewhere (a rescue, somebody spat out) could land in one, and there's no way out. From in there, the first thing over
## your head is the back of the rock's surface.
func in_rock(p: Vector3) -> bool:
	if here(p) or not at_mouth(p, 3.0):
		return false
	var from := p + Vector3(0, 0.5, 0)
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3(0, 14.0, 0), 1)
	var space := get_world_3d().direct_space_state
	q.hit_back_faces = true
	var any := space.intersect_ray(q)
	if any.is_empty() or not (any["collider"] as Node).has_meta("mouth"):
		return false
	q.hit_back_faces = false
	var front := space.intersect_ray(q)
	return front.is_empty() or front["position"].y > any["position"].y + 0.02


func _of(a: PackedFloat32Array, p: Vector2) -> float:
	var x := clampf(p.x, 0.0, W - 1.001)
	var z := clampf(p.y, 0.0, D - 1.001)
	var i := int(x)
	var j := int(z)
	x -= i
	z -= j
	var k := i + W * j
	return lerpf(lerpf(a[k], a[k + 1], x), lerpf(a[k + W], a[k + W + 1], x), z)


## How high the floor is here (local). -60 in the solid rock.
func floor_at(p: Vector2) -> float:
	var i := clampi(int(roundf(p.x)), 0, W - 1) + W * clampi(int(roundf(p.y)), 0, D - 1)
	return _of(_f, p) if _s[i] > -1.0 else _f[i]


func ceiling_at(p: Vector2) -> float:
	var s := _of(_s, p)
	var u := clampf((2.5 - s) / 2.5, 0.0, 0.98)
	return floor_at(p) + _of(_h, p) * sqrt(1.0 - u * u)


## How far this is from the rock (more than 0: you're in the cave).
func inside(p: Vector2) -> float:
	return _of(_s, p)


## On (or in) the lake?
func wet(p: Vector2) -> bool:
	return (p.distance_to(Vector2(284, 152)) < 29.0 or p.distance_to(Vector2(300, 168)) < 23.0 or p.distance_to(Vector2(297, 134)) < 22.0) and floor_at(p) < WATER - 0.15 and inside(p) > -0.8


# ---------------------------------------------------------------- walking about
func _grids() -> void:
	for g: AStarGrid2D in [grid, wide]:
		g.region = Rect2i(0, 0, W, D)
		g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		g.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
		g.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
		g.jumping_enabled = true
		g.update()
		g.fill_solid_region(g.region)
	for z in range(1, D - 1):
		for x in range(1, W - 1):
			var i := x + W * z
			if _s[i] < 0.75 or wet(Vector2(x, z)) and _f[i] < WATER - 0.35:
				continue
			var up := maxf(absf(_f[i + 1] - _f[i - 1]), absf(_f[i + W] - _f[i - W])) * 0.5
			if up < 1.0:
				grid.set_point_solid(Vector2i(x, z), false)
			if _s[i] > 3.2 and Vector2(x, z).distance_to(local(hall)) < hall_r + 3.0:
				wide.set_point_solid(Vector2i(x, z), false)
	for e: Dictionary in things + pillars:
		if float(e["h"]) > 0.35:
			block(local(e["pos"]), float(e["r"]) + 0.35)
	for o: Dictionary in ores:
		block(local(o["pos"]), 0.55)
	for e: Dictionary in pillars:
		_block(wide, local(e["pos"]), float(e["r"]) + 2.0)


func block(p: Vector2, r: float) -> void:
	_block(grid, p, r)


func _block(g: AStarGrid2D, p: Vector2, r: float) -> void:
	for x in range(int(floorf(p.x - r)), int(ceilf(p.x + r)) + 1):
		for z in range(int(floorf(p.y - r)), int(ceilf(p.y + r)) + 1):
			if g.is_in_bounds(x, z) and Vector2(x, z).distance_to(p) < r:
				g.set_point_solid(Vector2i(x, z))


func open_at(p: Vector2, big := false) -> bool:
	var c := Vector2i(p.round())
	var g := wide if big else grid
	return g.is_in_boundsv(c) and not g.is_point_solid(c)


## Nothing in the way on a straight line from here to there (local)?
func clear(a: Vector2, b: Vector2, big := false) -> bool:
	var n := ceili(a.distance_to(b) / 0.6)
	for i in range(1, n + 1):
		if not open_at(a.lerp(b, float(i) / n), big):
			return false
	return true


## Could you see from here to there? (Rock's in the way; stalagmites and slopes aren't.)
func sees(a: Vector2, b: Vector2) -> bool:
	var n := ceili(a.distance_to(b) / 0.8)
	for i in range(1, n):
		if inside(a.lerp(b, float(i) / n)) < 0.15:
			return false
	return true


func way(a: Vector2, b: Vector2, big := false) -> PackedVector2Array:
	var g := wide if big else grid
	var from := nearest_free(a, big)
	var to := nearest_free(b, big)
	if from == Vector2i(9999, 0) or to == Vector2i(9999, 0):
		return PackedVector2Array()
	return g.get_point_path(from, to, true)


func nearest_free(p: Vector2, big := false) -> Vector2i:
	var g := wide if big else grid
	var c := Vector2i(p.round())
	for r in 26:
		var best := Vector2i(9999, 0)
		var d := INF
		for x in range(-r, r + 1):
			for z in range(-r, r + 1):
				if maxi(absi(x), absi(z)) != r:
					continue
				var q := c + Vector2i(x, z)
				if g.is_in_boundsv(q) and not g.is_point_solid(q) and Vector2(q).distance_to(p) < d:
					d = Vector2(q).distance_to(p)
					best = q
		if best.x != 9999:
			return best
	return Vector2i(9999, 0)


# ---------------------------------------------------------------- what's in them
## A place against the wall of a round-ish room at p (local), about r wide: somewhere for ore.
func _by_wall(p: Vector2, r: float, tries := 60) -> Vector2:
	for i in tries:
		var a := rng.randf() * TAU
		for k in range(4, int(r * 2.6)):
			var q := p + Vector2.from_angle(a) * k * 0.5
			var s := inside(q)
			if s < 1.5 and s > 0.55 and not ores.any(func(o: Dictionary) -> bool: return local(o["pos"]).distance_to(q) < 2.6) and not things.any(func(e: Dictionary) -> bool: return local(e["pos"]).distance_to(q) < float(e["r"]) + 1.0) and rail_gap(q) > 2.0 and not _on_path(q, 1.7):
				return q
			if s <= 0.55:
				break
	return Vector2.INF


## How far from the middle of the railway (local).
func rail_gap(p: Vector2) -> float:
	var best := 999.0
	if p.y > 72.0:
		for i in range(0, rail.size(), 2):
			best = minf(best, local(rail[i]).distance_to(p))
	return best


func _ore(c: int, p: Vector2, what: String, size := 1.0, stone := false) -> void:
	if p == Vector2.INF:
		return
	var e := {"cave": c, "pos": world(p, -0.06), "yaw": rng.randf() * TAU, "what": what, "size": size * rng.randf_range(0.9, 1.15), "stone": stone}
	caves[c]["ores"].append(ores.size())
	ores.append(e)


func _furnish() -> void:
	hall = world(Vector2(hall.x, hall.z))
	island = world(Vector2(island.x, island.z))
	cage = world(Vector2(cage.x, cage.z))
	cage_top = world(Vector2(cage_top.x, cage_top.z))
	for l: Dictionary in landings:
		l["boat"] = Vector3(l["boat"].x + ORIGIN.x, WATER, l["boat"].y + ORIGIN.z)
		l["pos"] = world(l["pos"])
	for c: Dictionary in caves:
		if c["i"] == BIG:
			continue
		var i: int = c["i"]
		var spots: Array = c["spots"]
		var list: Array = ["copper", "copper", "copper", "silver", "copper", "silver", "silver", "gold", "copper"]
		if i == 2:
			list = ["silver", "copper", "silver", "copper", "gold", "silver", "gold"]
		for k in list.size():
			var s: Vector2 = spots[[1, 2, 3, 1, 2, 3, 0, 3, 0][k]]
			_ore(i, _by_wall(s, 10.0), list[k])
		if i == 2:                                        # (two of these aren't what they look like)
			for k in 2:
				_ore(i, _by_wall(spots[k * 2 + 1], 10.0), "gold", 1.25, true)
		_scatter(c, 26, 9)
		for s: Vector2 in spots:
			_glow(i, s)
	_mine_things()


## Stalagmites and boulders standing about, and thin ones hanging from the roof (those are only for looks).
func _scatter(c: Dictionary, many: int, rocks: int) -> void:
	var lo: Vector2 = c["lo"]
	var hi: Vector2 = c["hi"]
	var e: Vector2 = c["e"]
	var got := 0
	for tries in many * 60:
		if got >= many + rocks:
			break
		var p := Vector2(rng.randf_range(lo.x, hi.x), rng.randf_range(lo.y, hi.y))
		var s := inside(p)
		if s < 0.5 or p.distance_to(e) < 9.0 or rail_gap(p) < 2.6 or wet(p) or floor_at(p) < WATER + 0.2 and p.x > 252.0:
			continue
		if c["i"] == BIG and _in_use(p):
			continue
		var boulder := got >= many
		var r := rng.randf_range(0.16, 0.42) if not boulder else rng.randf_range(0.3, 0.62)
		# (never so that it nearly shuts a tunnel: room to walk past on one side at least)
		if _on_path(p, r + 1.25) or things.any(func(o: Dictionary) -> bool: return local(o["pos"]).distance_to(p) < float(o["r"]) + r + 1.5) or ores.any(func(o: Dictionary) -> bool: return local(o["pos"]).distance_to(p) < 1.9):
			continue
		things.append({"pos": world(p, -0.12), "r": r, "h": rng.randf_range(0.8, 2.6) * (0.6 + r) if not boulder else r * 1.3, "kind": "rock" if boulder else "spike", "yaw": rng.randf() * TAU})
		got += 1


## Where people have to get by: the landings, the lockers, the old lift, and beside the carts.
func _in_use(p: Vector2) -> bool:
	for l: Dictionary in landings:
		if p.distance_to(Geometry2D.get_closest_point_to_segment(p, local(l["pos"]) + (local(l["pos"]) - local(l["boat"])).normalized() * 2.5, local(l["boat"]))) < 2.3:
			return true
	for q: Vector3 in [cage, cage_top] + lockers.map(func(e: Dictionary) -> Vector3: return e["pos"]):
		if p.distance_to(local(q)) < 3.2:
			return true
	return p.distance_to(local(rail[2])) < 4.0 or p.distance_to(local(rail[-3])) < 4.0


## On the way from one room to the next? (Nothing may stand there.)
func _on_path(p: Vector2, r: float) -> bool:
	for e: Array in _blobs:
		if e[0] != e[1] and float(e[2]) < 4.5 and p.distance_to(Geometry2D.get_closest_point_to_segment(p, Vector2(e[0].x, e[0].z), Vector2(e[1].x, e[1].z))) < r:
			return true
	return false


## Mushrooms that shine a little (or crystals, in the Singing Cave).
func _glow(i: int, at: Vector2) -> void:
	for k in 2:
		var p := _by_wall(at, 11.0, 20)
		if p != Vector2.INF:
			lamps.append({"pos": world(p, 0.35), "col": [Color(0.25, 0.9, 0.75), Color(1.0, 0.62, 0.25), Color(0.7, 0.45, 1.0)][i], "far": 7.5, "power": 0.75, "kind": ["shroom", "lantern", "crystal"][i], "yaw": rng.randf() * TAU})


func _mine_things() -> void:
	var c: Dictionary = caves[BIG]
	lockers = [{"pos": world(Vector2(39.9, 136.5)), "yaw": -PI * 0.5}, {"pos": world(Vector2(246.8, 189.5)), "yaw": PI * 0.75}]
	var spots: Array = c["spots"]
	for e: Array in [[spots[0], ["silver", "gold", "silver"]], [spots[1], ["silver", "silver", "gold"]], [spots[2], ["gold", "gold", "silver"]], [spots[3], ["gold", "silver", "gold", "crystal"]]]:
		for w: String in e[1]:
			_ore(BIG, _by_wall(e[0], 17.0), w)
	_ore(BIG, _by_wall(spots[1], 9.0), "gold", 1.25, true)
	_ore(BIG, _by_wall(spots[3], 17.0), "gold", 1.3, true)
	for k in 5:                                             # the island: out in the open
		var a := TAU * k / 5.0 + 0.6
		_ore(BIG, local(island) + Vector2(cos(a), sin(a)) * (2.6 if k % 2 == 0 else 3.6), ["crystal", "gold", "crystal", "gold", "crystal"][k])
	# the crystal hall: big crystals to hide behind, and small ones worth a fortune round the edge
	var h := local(hall)
	for k in 7:
		var a := TAU * k / 7.0 + 0.45
		var p := h + Vector2(cos(a), sin(a)) * (13.5 if k % 2 == 0 else 9.5)
		if p.distance_to(h + Vector2(24, 1)) < 8.0:
			continue
		pillars.append({"pos": world(p, -0.3), "r": rng.randf_range(0.95, 1.3), "h": rng.randf_range(5.0, 7.5), "yaw": rng.randf() * TAU})
	for k in 11:
		var a := TAU * k / 11.0 + 0.2
		for far in range(30, 14, -1):
			var p := h + Vector2.from_angle(a) * far
			var s := inside(p)
			if s > 0.9 and s < 2.6 and p.distance_to(local(cage)) > 8.0 and p.distance_to(h + Vector2(25, -1)) > 6.0:
				_ore(BIG, p, "crystal", 1.1)
				break
	_scatter(c, 60, 24)
	for i in range(14, rail.size() - 8, 24):                # old lamps along the railway
		var side := (rail[i + 1] - rail[i]).cross(Vector3.UP).normalized() * (1.0 if (i / 24) % 2 == 0 else -1.0)
		var p := local(rail[i] + side * 1.9)
		lamps.append({"pos": Vector3(rail[i].x + side.x * 1.75, floor_at(p) + 2.15, rail[i].z + side.z * 1.75), "col": Color(1.0, 0.66, 0.3), "far": 9.0, "power": 0.9, "kind": "bulb", "yaw": atan2(side.x, side.z)})
	for p: Vector2 in [Vector2(44, 160), Vector2(40, 149), Vector2(44, 134), Vector2(240, 188), Vector2(236, 180), Vector2(258, 171), Vector2(207, 90)]:
		lamps.append({"pos": Vector3(p.x + ORIGIN.x, minf(floor_at(p) + 4.2, ceiling_at(p) - 0.6), p.y + ORIGIN.z), "col": Color(1.0, 0.7, 0.36), "far": 13.0, "power": 1.2, "kind": "hang", "yaw": 0.0})
	for k in 5:                                             # and what shines in the lake and the hall
		lamps.append({"pos": Vector3(island.x + [0.0, -14.0, 8.0, 17.0, -4.0][k], WATER - 1.0 if k > 0 else island.y + 1.2, island.z + [0.0, 6.0, -16.0, 9.0, 17.0][k]), "col": Color(0.2, 0.75, 1.0), "far": 17.0, "power": 1.1, "kind": "none", "yaw": 0.0})
	for e: Dictionary in pillars:
		lamps.append({"pos": e["pos"] + Vector3(0, 2.4, 0), "col": Color(0.6, 0.42, 1.0), "far": 19.0, "power": 1.5, "kind": "none", "yaw": 0.0})
