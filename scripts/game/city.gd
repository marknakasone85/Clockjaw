extends Node3D
## The destroyed city: streets, ruins, buildings with roofs you can get up on, and the square where the giant sleeps. It's in the
## same world as the forest, but 1600 m to the east, so everything with a place in it (huts, bags, people, saves) just works; HERE says
## which of the two a spot is in. Built from the seed with its own dice, the same on every computer. How it looks: city_look.gd.
## Streets are flat (y = 0). Blocks are 34 m wide with streets of 12 m between them, and the avenue in the middle is the runway.

const GD := preload("res://scripts/data/game_data.gd")
const Look := preload("res://scripts/game/city_look.gd")
const ORIGIN := Vector3(1600, 0, 0)
const COLS := [-76.0, -30.0, 30.0, 76.0]
const ROWS := [-92.0, -46.0, 0.0, 46.0, 92.0]
const BLOCK := 34.0
const HX := 105.0                 # half as wide, and half as long, as the part you can walk about in
const HZ := 121.0
const END := 138.0                # the avenue goes on a bit further
const SQUARE := Vector2(-30, -46) # the giant's
const RING := 9.5                 # the barrels go this far round the middle of it
const FLOOR := 3.4                # a storey

var rng := RandomNumberGenerator.new()
var houses: Array = []            # {lo, hi (Vector2, local), h, kind, front (the side with an open shop, or ""), loft (its floor's height, or 0), name}
var ladders: Array = []           # {pos, yaw, high, in}: up the outside of a house (player._climb)
var strip := {}                   # the avenue, as a runway (like airfield.gd's)
var junk: Array = []              # things to break up for wood: {pos, yaw, look}
var cans: Array = []              # Vector3: fuel cans
var traders: Array = []           # {pos, yaw, house}
var lost: Array = []              # people to rescue: {pos, yaw}
var arms := {}                    # "flamer", "crossbow" -> where it is
var ring: Array = []              # where the six barrels go
var scrap: Array = []
var grid := AStarGrid2D.new()     # where a zombie can walk (1 m squares, local)
var hot: Dictionary = {}           # squares too close to a burning drum
var wide := AStarGrid2D.new()     # and where the giant fits
var _bodies := {}
var _busy: Array = []             # [where (Vector2), how wide]: something's there already


## Is this spot in the city (or in the forest)?
static func here(p: Vector3) -> bool:
	return p.x > 800.0


static func local(p: Vector3) -> Vector2:
	return Vector2(p.x - ORIGIN.x, p.z)


static func world(p: Vector2, y := 0.0) -> Vector3:
	return Vector3(p.x + ORIGIN.x, y, p.y)


func build(sd: int) -> void:
	name = "City"
	rng.seed = sd * 19 + 3
	for g: AStarGrid2D in [grid, wide]:
		g.region = Rect2i(-int(HX) - 3, -int(END) - 3, int(HX) * 2 + 7, int(END) * 2 + 7)
		g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		g.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
		g.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
		g.jumping_enabled = true
		g.update()
		for e: Array in [[-HX - 3, -END - 3, 4, END * 2 + 7], [HX - 1, -END - 3, 5, END * 2 + 7], [-HX - 3, -END - 3, HX * 2 + 7, 5], [-HX - 3, END - 2, HX * 2 + 7, 6],
				[-HX - 3, -END - 3, HX - 10, END - HZ + 4], [13, -END - 3, HX - 8, END - HZ + 4], [-HX - 3, HZ - 1, HX - 10, END - HZ + 5], [13, HZ - 1, HX - 8, END - HZ + 5]]:
			g.fill_solid_region(Rect2i(int(e[0]), int(e[1]), int(e[2]), int(e[3])).intersection(g.region))
	strip = {"a": Vector2(ORIGIN.x, 78), "b": Vector2(ORIGIN.x, -72), "u": Vector2(0, -1), "v": Vector2(1, 0), "side": 1.0, "h0": 0.0, "h1": 0.0, "plane": Vector3(ORIGIN.x, 0, 64), "yaw": 0.0, "city": true}
	for i in 6:
		var a := TAU * (i + 0.5) / 6.0
		ring.append(world(SQUARE + Vector2(cos(a), sin(a)) * RING))
	_lots()
	_edges()
	var look := Look.new()
	look.city = self
	add_child(look)
	look.start()
	for h: Dictionary in houses:
		look.house(h)
	_streets(look)
	_things(look)
	look.finish()


# ---------------------------------------------------------------- where everything stands
func _lots() -> void:
	var all: Array = []
	for cx: float in COLS:
		for cz: float in ROWS:
			if Vector2(cx, cz) == SQUARE:
				continue
			var o := Vector2(cx, cz) - Vector2.ONE * 15.5
			var way := rng.randi() % 4
			var cut: Array = []
			match way:
				0: cut = [[0, 0, 14, 31], [17, 0, 14, 31]]
				1: cut = [[0, 0, 31, 14], [0, 17, 31, 14]]
				2: cut = [[0, 0, 14, 14], [17, 0, 14, 14], [0, 17, 14, 14], [17, 17, 14, 14]]
				_: cut = [[0, 0, 31, 14], [0, 17, 14, 14], [17, 17, 14, 14]]
			for e: Array in cut:
				all.append({"lo": o + Vector2(e[0], e[1]), "hi": o + Vector2(e[0] + e[2], e[1] + e[3]), "h": 10.0, "kind": "", "front": "", "loft": 0.0, "name": "", "seed": rng.randf(), "block": Vector2(cx, cz)})
	# the first one: low, right by the place where you land, with its ladder on the avenue
	var near := func(p: Vector2) -> Dictionary:
		var best: Dictionary = {}
		var d := INF
		for h: Dictionary in all:
			var q: Vector2 = (h["lo"] + h["hi"]) * 0.5
			if h["kind"] == "" and p.distance_to(q) < d:
				d = p.distance_to(q)
				best = h
		return best
	var first: Dictionary = near.call(Vector2(20, 52))
	first.merge({"kind": "roof", "h": 6.8, "front": "", "ladder": "-x", "first": true}, true)
	# people live in three of them, far apart
	for p: Vector2 in [Vector2(-22, 34), Vector2(76, -20), Vector2(-76, 60)]:
		var h: Dictionary = near.call(p)
		h.merge({"kind": "loft", "loft": FLOOR * (2 + rng.randi() % 2)}, true)
		h["h"] = float(h["loft"]) + FLOOR + 0.3
	var gas: Dictionary = near.call(Vector2(76, 46) if rng.randf() < 0.5 else Vector2(30, -92))
	gas.merge({"kind": "gas", "h": 0.0}, true)
	var left := all.filter(func(h: Dictionary) -> bool: return h["kind"] == "")
	for i in range(left.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var t: Variant = left[i]
		left[i] = left[j]
		left[j] = t
	for i in left.size():
		var h: Dictionary = left[i]
		var u := float(i) / left.size()
		if u < 0.5:
			h["kind"] = "roof"
			h["h"] = FLOOR * [2, 3, 3, 4, 4, 5, 6][rng.randi() % 7] + 0.3
		elif u < 0.9:
			h["kind"] = "ruin"
			h["h"] = FLOOR * rng.randi_range(3, 7)
		else:
			h["kind"] = "rubble"
			h["h"] = 0.0
	var shops := 0
	for h: Dictionary in all:
		var outer := _outer(h)
		if h["kind"] in ["roof", "loft"] and not h.has("ladder"):
			h["ladder"] = outer[rng.randi() % outer.size()]
		if h["kind"] == "roof" and not h.get("first", false) and shops < 9:          # an open shop on the ground floor, on another side than its ladder
			var could := outer.filter(func(s: String) -> bool: return s != h["ladder"])
			if not could.is_empty():
				h["front"] = could[rng.randi() % could.size()]
				h["name"] = ["DINER", "PHARMACY", "TOOLS", "SPORTS", "MARKET", "BOOKS", "TOYS", "RADIO", "BAKERY"][shops]
				shops += 1
	houses = all


## The sides of a lot that look at a street (not into the alley).
func _outer(h: Dictionary) -> Array:
	var out: Array = []
	var b: Vector2 = h["block"]
	if absf(h["lo"].x - (b.x - 15.5)) < 0.1: out.append("-x")
	if absf(h["hi"].x - (b.x + 15.5)) < 0.1: out.append("+x")
	if absf(h["lo"].y - (b.y - 15.5)) < 0.1: out.append("-z")
	if absf(h["hi"].y - (b.y + 15.5)) < 0.1: out.append("+z")
	return out


## Which way a side looks, and the middle of it (local).
static func out_of(side: String) -> Vector2:
	return {"-x": Vector2(-1, 0), "+x": Vector2(1, 0), "-z": Vector2(0, -1), "+z": Vector2(0, 1)}[side]


static func middle(h: Dictionary, side: String) -> Vector2:
	var m: Vector2 = (h["lo"] + h["hi"]) * 0.5
	return m + out_of(side) * ((h["hi"] - h["lo"]) as Vector2) * 0.5


## You can't get out of the city: tall ruins all round, and walls nobody can see.
func _edges() -> void:
	for e: Array in [[Vector2(HX + 9, 0), Vector2(2, 300)], [Vector2(-HX - 9, 0), Vector2(2, 300)], [Vector2(0, END + 3), Vector2(240, 2)], [Vector2(0, -END - 3), Vector2(240, 2)]]:
		_box(Vector3(e[0].x, 40, e[0].y), Vector3(e[1].x, 80, e[1].y), "edge")
	for s: float in [-1.0, 1.0]:
		var z := -HZ + 4.0
		while z < HZ - 6.0:
			var l := rng.randf_range(15.0, 27.0)
			_outside(Vector2(s * (HX + 4.5), minf(z + l * 0.5, HZ - l * 0.5)), Vector2(8.6, l - 0.6))
			z += l
		var x := 15.0
		while x < HX + 6.0:
			var l := rng.randf_range(15.0, 27.0)
			for sx: float in [-1.0, 1.0]:
				_outside(Vector2(sx * (x + l * 0.5), s * (HZ + 5.5)), Vector2(l - 0.6, 10.0))
			x += l
	for s: float in [-1.0, 1.0]:                   # and the four corners: no nook that only you can get into
		for t: float in [-1.0, 1.0]:
			_outside(Vector2(s * (HX + 4.4), t * (HZ - 3.2)), Vector2(9.2, 8.0))


func _outside(m: Vector2, s: Vector2) -> void:
	houses.append({"lo": m - s * 0.5, "hi": m + s * 0.5, "h": FLOOR * rng.randi_range(3, 8), "kind": "wall", "front": "", "loft": 0.0, "name": "", "seed": rng.randf(), "block": Vector2.INF})


# ---------------------------------------------------------------- what you bump into
## A solid box (local, axis-aligned). It's on the zombies' map too if it stands in the way of somebody walking.
func _box(c: Vector3, s: Vector3, part := "block") -> void:
	var key := "%s_%d_%d" % [part, floori(c.x / 46.0), floori(c.z / 46.0)]
	if not _bodies.has(key):
		var b := StaticBody3D.new()
		b.name = key
		b.collision_layer = 1
		b.collision_mask = 0
		b.position = ORIGIN
		add_child(b)
		_bodies[key] = b
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = s
	cs.shape = sh
	cs.position = c
	(_bodies[key] as Node).add_child(cs)
	if c.y - s.y * 0.5 < 1.6 and c.y + s.y * 0.5 > 0.4 and part != "edge":
		_block(Vector2(c.x, c.z), Vector2(s.x, s.z) * 0.5)


func _block(m: Vector2, half: Vector2) -> void:
	for e: Array in [[grid, 0.42], [wide, 1.9]]:
		var lo := (m - half - Vector2.ONE * float(e[1])).ceil()
		var hi := (m + half + Vector2.ONE * float(e[1])).floor()
		if hi.x >= lo.x and hi.y >= lo.y:
			(e[0] as AStarGrid2D).fill_solid_region(Rect2i(Vector2i(lo), Vector2i(hi - lo) + Vector2i.ONE).intersection((e[0] as AStarGrid2D).region))


## Something turned (a car): a box you bump into, and all the squares under it.
func turned(m: Vector2, yaw: float, s: Vector3, y := 0.0) -> void:
	var b := StaticBody3D.new()
	b.collision_layer = 1
	b.collision_mask = 0
	b.position = world(m, y)
	b.rotation.y = yaw
	add_child(b)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = s
	cs.shape = sh
	cs.position.y = s.y * 0.5
	b.add_child(cs)
	for e: Array in [[grid, 0.45], [wide, 1.6]]:
		var r := Vector2(s.x, s.z).length() * 0.5 + float(e[1])
		for x in range(floori(m.x - r), ceili(m.x + r) + 1):
			for z in range(floori(m.y - r), ceili(m.y + r) + 1):
				var l := (Vector2(x, z) - m).rotated(yaw)
				if absf(l.x) < s.x * 0.5 + float(e[1]) and absf(l.y) < s.z * 0.5 + float(e[1]) and (e[0] as AStarGrid2D).is_in_boundsv(Vector2i(x, z)):
					(e[0] as AStarGrid2D).set_point_solid(Vector2i(x, z))
	_busy.append([m, Vector2(s.x, s.z).length() * 0.5])


## Is there room for something this wide here (local)?
func room(p: Vector2, r: float) -> bool:
	for e: Array in _busy:
		if p.distance_to(e[0]) < r + float(e[1]):
			return false
	for l: Dictionary in ladders:
		if p.distance_to(local(l["pos"])) < r + 1.6:
			return false
	for h: Dictionary in houses:
		if p.x > h["lo"].x - r and p.x < h["hi"].x + r and p.y > h["lo"].y - r and p.y < h["hi"].y + r:
			return false
	return absf(p.x) < HX - r and absf(p.y) < HZ - r


# ---------------------------------------------------------------- the streets
func _streets(look: Look) -> void:
	for i in 400:                                 # wrecks: down the middle of the streets, never in the way of the plane
		if i > 60 and _busy.size() > 30:
			break
		var up := rng.randf() < 0.5
		var p := Vector2([-99.0, -53.0, 53.0, 99.0][rng.randi() % 4] + rng.randf_range(-2.4, 2.4), rng.randf_range(-112, 112)) if up else Vector2(rng.randf_range(-98, 98), [-115.0, -69.0, -23.0, 23.0, 69.0, 115.0][rng.randi() % 6] + rng.randf_range(-2.4, 2.4))
		if absf(p.x) < 13.5:
			p.x = (10.6 + rng.randf() * 0.8) * signf(p.x + 0.01)
			up = true
		if not room(p, 3.4) or p.distance_to(SQUARE) < 22.0 or p.distance_to(Vector2(0, 64)) < 14.0:
			continue
		var yaw := (0.0 if up else PI * 0.5) + rng.randf_range(-0.35, 0.35) + (PI if rng.randf() < 0.5 else 0.0)
		look.car(p, yaw, i)
		turned(p, yaw, Vector3(1.8, 1.45, 4.3))
	for e: Array in [["bus", Vector2(53, rng.randf_range(-80, -30)), 0.1], ["army", Vector2(rng.randf_range(-92, -60), 23), PI * 0.5 + 0.12]]:          # a bus with somebody on top of it, and an army truck
		var p: Vector2 = e[1]
		for i in 60:
			if room(p, 5.8):
				break
			p += Vector2(0, 3.0) if e[0] == "bus" else Vector2(3.0, 0)
		look.big(e[0], p, e[2])
		turned(p, e[2], Vector3(2.5, 2.9, 10.5) if e[0] == "bus" else Vector3(2.4, 2.4, 7.0))
		if e[0] == "army":
			arms["flamer"] = world(p + Vector2(0, 4.6).rotated(-float(e[2])))          # at its back
		else:
			lost.append({"pos": world(p + Vector2(2.5, 0).rotated(-float(e[2]))), "yaw": e[2], "name": "Sam"})


## Everything you can pick up, break up or talk to.
func _things(look: Look) -> void:
	for h: Dictionary in houses:
		var m: Vector2 = (h["lo"] + h["hi"]) * 0.5
		if h["front"] != "":                       # in the shop
			var o := out_of(h["front"])
			var in_ := middle(h, h["front"]) - o * 3.2
			var side := o.orthogonal()
			junk.append({"pos": world(in_ + side * 3.4 - o * 1.6), "yaw": atan2(o.x, o.y), "look": rng.randi() % 3})
			if h["name"] == "SPORTS":
				arms["crossbow"] = world(in_ - side * 2.0 - o * 2.4, 0.95)
			elif h["name"] == "PHARMACY":
				lost.append({"pos": world(in_ - side * 2.6 - o * 1.6), "yaw": atan2(-o.x, -o.y), "name": "Doctor Ada"})
			elif h["name"] in ["TOOLS", "MARKET", "TOYS"]:
				cans.append(world(in_ - side * 2.4))
			scrap.append(world(in_ + side * 0.6 + o * 0.4))
		if h["kind"] == "roof":
			var a := m + Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * ((h["hi"] - h["lo"]) as Vector2) * 0.36
			junk.append({"pos": world(a, h["h"]), "yaw": rng.randf() * TAU, "look": rng.randi() % 3})
			if rng.randf() < 0.5:
				scrap.append(world(m - (a - m), h["h"]))
			if h.get("first", false):                # (enough wood for a whole hut up here)
				junk.append({"pos": world(m + (a - m).orthogonal().normalized() * minf((h["hi"].x - h["lo"].x), (h["hi"].y - h["lo"].y)) * 0.34, h["h"]), "yaw": 0.7, "look": 1})
		elif h["kind"] == "loft":
			var o := out_of(h["ladder"])
			traders.append({"pos": world(m - o * 1.5, h["loft"]), "yaw": atan2(-o.x, -o.y), "house": houses.find(h)})
		elif h["kind"] == "gas":
			for i in 3:
				cans.append(world(m + Vector2(-3.6 + i * 1.1, 4.6)))
		elif h["kind"] == "ruin" and lost.size() < 3 and h["lo"].x < 0.0:
			lost.append({"pos": world(m + Vector2(1.5, 1.0)), "yaw": rng.randf() * TAU, "name": "Marcus"})
	if not arms.has("crossbow"):
		arms["crossbow"] = world(open_spot(Vector2(40, 0), 1.0))
	for i in 9 - cans.size():                      # the other cans stand about in the streets
		cans.append(world(open_spot(Vector2(rng.randf_range(-95, 95), rng.randf_range(-110, 110)), 1.0)))
	while lost.size() < 3:
		lost.append({"pos": world(open_spot(Vector2(rng.randf_range(-90, -40), rng.randf_range(20, 100)), 1.2)), "yaw": 0.0, "name": "Marcus"})
	for p: Vector2 in [Vector2(-16, 62), Vector2(16, -20), Vector2(-53, 23), Vector2(53, 69), Vector2(-99, -69), Vector2(53, -92), Vector2(0, -112)]:
		var q := open_spot(p, 1.2)
		look.fire(q)
		for x in range(-4, 5):                     # (zombies go round it)
			for z in range(-4, 5):
				var c := Vector2i(q.round()) + Vector2i(x, z)
				if Vector2(c).distance_to(q) < 3.7 and grid.is_in_boundsv(c):
					hot[c] = true
					grid.set_point_weight_scale(c, 14.0)
		_box(Vector3(q.x, 0.46, q.y), Vector3(0.56, 0.92, 0.56))
	for i in 10:
		junk.append({"pos": world(open_spot(Vector2(rng.randf_range(-95, 95), rng.randf_range(-110, 110)), 1.5)), "yaw": rng.randf() * TAU, "look": rng.randi() % 3})
	while scrap.size() < 44:
		scrap.append(world(open_spot(Vector2(rng.randf_range(-100, 100), rng.randf_range(-116, 116)), 0.8)))
	for e: Dictionary in junk:                     # (everybody goes round the old furniture)
		if e["pos"].y < 0.5:
			for x in range(-2, 3):
				for z in range(-2, 3):
					var c := Vector2i(local(e["pos"]).round()) + Vector2i(x, z)
					var l := (Vector2(c) - local(e["pos"])).rotated(e["yaw"])
					if absf(l.x) < 1.1 and absf(l.y) < 0.8 and grid.is_in_boundsv(c):
						grid.set_point_solid(c)


## The nearest open bit of street to this (local). With this generator's own dice, so only while the city's being built.
func open_spot(p: Vector2, r: float) -> Vector2:
	for i in 500:
		var q := p + Vector2.from_angle(rng.randf() * TAU) * (i * 0.12)
		if absf(q.x) > 7.5 and room(q, r) and q.distance_to(SQUARE) > 15.0 and open_at(q):
			_busy.append([q, r * 0.6])
			return q
	return Vector2(9, 40)


# ---------------------------------------------------------------- walking about
func open_at(p: Vector2, big := false) -> bool:
	var c := Vector2i(p.round())
	var g := wide if big else grid
	return g.is_in_boundsv(c) and not g.is_point_solid(c)


## Nothing in the way on a straight line from here to there (local)?
func clear(a: Vector2, b: Vector2, big := false, cool := false) -> bool:
	var n := ceili(a.distance_to(b) / 0.6)
	for i in range(1, n + 1):
		if not open_at(a.lerp(b, float(i) / n), big) or cool and i < n and hot.has(Vector2i(a.lerp(b, float(i) / n).round())):
			return false
	return true


## The way from here to there through the streets (local points), or as near as it gets. Empty: there isn't one.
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
	for r in 14:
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


## The house whose footprint this is in ({} = none: a street).
func house_at(p: Vector3, more := 0.0) -> Dictionary:
	var q := local(p)
	for h: Dictionary in houses:
		if q.x > h["lo"].x - more and q.x < h["hi"].x + more and q.y > h["lo"].y - more and q.y < h["hi"].y + more:
			return h
	return {}


## The house whose roof (or upstairs flat) you're on, or {}.
func on_roof(p: Vector3) -> Dictionary:
	var h := house_at(p, 0.2)
	if not h.is_empty() and h["kind"] in ["roof", "loft"] and (p.y > float(h["h"]) - 0.7 or (h["loft"] > 0.0 and p.y > float(h["loft"]) - 0.7)):
		return h
	return {}


## Up where no zombie can get at you?
static func high_up(p: Vector3) -> bool:
	return p.y > 2.4
