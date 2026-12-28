extends RefCounted
## The old airstrip: a short, bumpy dirt runway in the backwoods, with a tin shed, oil drums and a windsock. Where it is comes
## from the seed (plan(), with its own dice). The plane itself is plane.gd.
## Along the runway: metres from end a (where the plane stands) to end b. Across: metres to the right of it, looking at b.

const GD := preload("res://scripts/data/game_data.gd")
const Kit := preload("res://scripts/game/kit.gd")
const Ui := preload("res://scripts/game/ui.gd")
const EASE := 18.0                # the hills start again this far from it
const TIN := Color(0.3, 0.31, 0.3)
const RUST := Color(0.3, 0.15, 0.08)
const WOOD := Color(0.33, 0.25, 0.17)
const PLANE_AT := 14.0            # how far along it the plane stands
const SHED_AT := Vector2(20.0, 26.0)          # along, across (on the side where the apron is)
const TRUCK_AT := Vector2(38.0, 21.0)


# ---------------------------------------------------------------- where it is (the same on every computer)
## The flattest place there is for it, not too far from the track. {} if there's no room at all.
static func plan(w: Node3D, sd: int) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = sd * 13 + 7
	var best := {}
	var least := INF
	var l: float = GD.STRIP["long"]
	for i in 6000:
		var mid := Vector2(r.randf_range(-190, 190), r.randf_range(-190, 190))
		var u := Vector2.from_angle(r.randf() * TAU)
		var s := {"a": mid - u * l * 0.5, "b": mid + u * l * 0.5, "u": u, "v": Vector2(-u.y, u.x), "side": 1.0 if r.randf() < 0.5 else -1.0}
		if not _fits(w, s):
			continue
		var c := _cost(w, s)
		if c < least:
			least = c
			best = s
	if best.is_empty():
		return best
	best["shed"] = at(best, SHED_AT.x, SHED_AT.y * float(best["side"]))
	best["truck"] = at(best, TRUCK_AT.x, TRUCK_AT.y * float(best["side"]))
	var p := at(best, PLANE_AT, 0.0)
	best["plane"] = Vector3(p.x, height(best, p), p.y)
	best["yaw"] = atan2(-(best["u"] as Vector2).x, -(best["u"] as Vector2).y)
	w.places.append({"kind": "strip", "name": "Old Airstrip", "pos": p, "r": 10.0, "yaw": best["yaw"]})
	return best


static func at(s: Dictionary, along: float, across: float) -> Vector2:
	return (s["a"] as Vector2) + (s["u"] as Vector2) * along + (s["v"] as Vector2) * across


static func along(s: Dictionary, p: Vector2) -> float:
	return (p - (s["a"] as Vector2)).dot(s["u"])


static func across(s: Dictionary, p: Vector2) -> float:
	return (p - (s["a"] as Vector2)).dot(s["v"])


## How far outside the runway and the apron this is (0 = on one of them).
static func gap(s: Dictionary, p: Vector2) -> float:
	var x := along(s, p)
	var y := across(s, p)
	var half: float = GD.STRIP["half"]
	var d := Vector2(maxf(maxf(-x, x - float(GD.STRIP["long"])), 0.0), maxf(absf(y) - half, 0.0)).length()
	y *= float(s["side"])
	return minf(d, Vector2(maxf(maxf(4.0 - x, x - 46.0), 0.0), maxf(maxf(half - y, y - half - float(GD.STRIP["apron"])), 0.0)).length())


static func _fits(w: Node3D, s: Dictionary) -> bool:
	var l: float = GD.STRIP["long"]
	var far: float = GD.STRIP["over"]
	for p: Vector2 in [at(s, -far, 0), at(s, l + far, 0)]:
		if maxf(absf(p.x), absf(p.y)) > 214.0:
			return false
	for p: Vector2 in [s["a"], s["b"], at(s, 4.0, 35.0 * float(s["side"])), at(s, 46.0, 35.0 * float(s["side"]))]:
		if maxf(absf(p.x), absf(p.y)) > 200.0:
			return false
	if gap(s, Vector2.ZERO) < 55.0:
		return false
	for o: Dictionary in w.places:
		if gap(s, o["pos"]) < float(o["r"]) + (19.0 if o["kind"] != "wreck" else 8.0):
			return false
	for k in 16:
		if w.road_gap(at(s, k * 10.0, 0.0)) < float(GD.STRIP["half"]) + 9.0:
			return false
	for x: float in [4.0, 25.0, 46.0]:
		if w.road_gap(at(s, x, 35.0 * float(s["side"]))) < 9.0:
			return false
	return w.road_gap(at(s, TRUCK_AT.x, TRUCK_AT.y * float(s["side"]))) < 95.0


## How much earth would have to be moved. Works out how high each end is, too.
static func _cost(w: Node3D, s: Dictionary) -> float:
	var l: float = GD.STRIP["long"]
	var hs := PackedFloat32Array()
	var mean := 0.0
	for k in 16:
		var h := 0.0
		for y: float in [-9.0, 0.0, 9.0]:
			var p := at(s, k * 10.0, y)
			h += float(w._raw(p.x, p.y)) / 3.0
		hs.append(h)
		mean += h / 16.0
	var top := 0.0
	var under := 0.0
	for k in 16:
		top += (k * 10.0 - l * 0.5) * (hs[k] - mean)
		under += (k * 10.0 - l * 0.5) * (k * 10.0 - l * 0.5)
	var steep := clampf(top / under, -0.035, 0.035)
	s["h0"] = mean - steep * l * 0.5
	s["h1"] = mean + steep * l * 0.5
	var c := 0.0
	for k in 16:
		c += absf(hs[k] - lerpf(s["h0"], s["h1"], k / 15.0)) / 16.0
	for x: float in [8.0, 25.0, 42.0]:
		var p := at(s, x, 24.0 * float(s["side"]))
		c += absf(float(w._raw(p.x, p.y)) - lerpf(s["h0"], s["h1"], x / l)) / 6.0
	return c + float(w.road_gap(at(s, TRUCK_AT.x, TRUCK_AT.y * float(s["side"])))) * 0.012


## How high the runway is here.
static func height(s: Dictionary, p: Vector2) -> float:
	return lerpf(s["h0"], s["h1"], clampf(along(s, p) / float(GD.STRIP["long"]), 0.0, 1.0))


## The hills, made flat where the runway is.
static func level(s: Dictionary, p: Vector2, h: float) -> float:
	var d := gap(s, p)
	return h if d >= EASE else lerpf(height(s, p), h, smoothstep(0.0, EASE, maxf(d - 1.5, 0.0)))


## Would a tree here be in the way of a plane coming in or taking off?
static func in_the_way(s: Dictionary, p: Vector2) -> bool:
	var x := along(s, p)
	return absf(across(s, p)) < 10.5 and x > -float(GD.STRIP["over"]) and x < float(GD.STRIP["long"]) + float(GD.STRIP["over"])


## On the runway itself, or this close to it (less than 0: well inside it)?
static func on_runway(s: Dictionary, p: Vector2, more: float) -> bool:
	if s.is_empty():
		return false
	var x := along(s, p)
	return absf(across(s, p)) < float(GD.STRIP["half"]) + more and x > -4.0 - more and x < float(GD.STRIP["long"]) + 4.0 + more


## Where the wheels go there's no grass.
static func worn(s: Dictionary, p: Vector2) -> bool:
	var x := along(s, p)
	return absf(across(s, p)) < 4.3 + 2.0 * sin(x * 0.31) * sin(x * 0.13 + p.x) and x > -3.0 and x < float(GD.STRIP["long"]) + 3.0


# ---------------------------------------------------------------- what's there
static func build(w: Node3D) -> void:
	var s: Dictionary = w.strip
	_shed(w, s)
	_drums(w, s)
	_windsock(w, s)
	_edges(w, s)
	for e: Array in [[17.6, 25.6, 3.9], [20.0, 26.4, 3.9], [22.4, 25.6, 3.9], [29.5, 28.6, 2.9]]:          # no grass through the floor of the shed
		w._bare.append([at(s, e[0], float(e[1]) * float(s["side"])), e[2]])


static func _put(w: Node3D, s: Dictionary, along_: float, across_: float) -> Vector3:
	var p := at(s, along_, across_ * float(s["side"]))
	return Vector3(p.x, w.ground(p.x, p.y), p.y)


## Which way to turn something so its +z looks at the runway.
static func _to_runway(s: Dictionary) -> float:
	var d := -(s["v"] as Vector2) * float(s["side"])
	return atan2(d.x, d.y)


static func _far(k: Kit, dist: float) -> void:
	k.done().visibility_range_end = dist


## A tin shed, open at the front: a workbench, shelves, an engine in bits, and a sign on the roof.
static func _shed(w: Node3D, s: Dictionary) -> void:
	var k := Kit.new(w, "Shed", _put(w, s, SHED_AT.x, SHED_AT.y), _to_runway(s))
	k.b.dirt_top = 1.6
	k.mat(Color(0.35, 0.34, 0.32), "concrete", 0.95)
	k.solid(Vector3(0, -0.16, 0), Vector3(9.0, 0.44, 6.4))
	var f := 0.06
	k.mat(TIN, "metal", 0.75, 0.35)
	k.wall(Vector2(-4.4, -3.1), Vector2(4.4, -3.1), f, f + 2.7, 0.08, [[1.2, 2.4, 1.1, 1.9], [6.2, 7.4, 1.1, 1.9]])
	k.mat(Color(0.24, 0.27, 0.25), "metal", 0.75, 0.35)
	for x: float in [-4.4, 4.4]:
		k.wall(Vector2(x, -3.1), Vector2(x, 2.0), f, f + 2.75, 0.08)
	k.mat(WOOD, "planks", 0.95)
	for x: float in [-4.35, 0.0, 4.35]:
		k.solid(Vector3(x, 1.65, 3.0), Vector3(0.16, 3.2, 0.16))
	k.look(Vector3(0, 3.2, 3.0), Vector3(9.0, 0.2, 0.14))
	k.look(Vector3(0, 2.72, -3.0), Vector3(9.0, 0.16, 0.12))
	var tilt := Basis(Vector3.RIGHT, -0.083)
	k.mat(Color(0.33, 0.24, 0.19), "metal", 0.8, 0.3)
	k.solid(Vector3(0, 3.1, 0.1), Vector3(9.5, 0.06, 7.0), tilt)
	k.mat(RUST, "metal", 0.9, 0.2)                                    # newer sheets, and rustier ones
	k.look(Vector3(-2.6, 3.17, 0.6), Vector3(1.6, 0.04, 3.4), tilt)
	k.mat(Color(0.36, 0.37, 0.36), "metal", 0.7, 0.4)
	k.look(Vector3(1.9, 3.12, -1.2), Vector3(1.9, 0.04, 2.7), tilt * Basis(Vector3.UP, 0.05))
	# the workbench, with a vice, tins and a radio that hums to itself
	k.mat(WOOD * 0.85, "planks", 0.95)
	k.solid(Vector3(-2.4, 0.86, -2.6), Vector3(3.2, 0.08, 0.8))
	for x: float in [-3.8, -1.0]:
		k.look(Vector3(x, 0.45, -2.6), Vector3(0.1, 0.8, 0.7))
	k.look(Vector3(-2.4, 0.3, -2.6), Vector3(2.9, 0.05, 0.6))
	k.collide(Vector3(-2.4, 0.45, -2.6), Vector3(3.0, 0.8, 0.7))
	k.mat(Color(0.12, 0.2, 0.24), "plain", 0.5, 0.5)
	k.b.bbox(Vector3(-3.4, 1.0, -2.45), Vector3(0.16, 0.2, 0.34), 0.03)
	for i in 7:
		var c: Color = [Color(0.5, 0.12, 0.07), Color(0.55, 0.42, 0.1), Color(0.14, 0.26, 0.32), Color(0.4, 0.4, 0.38)][i % 4]
		k.mat(c, "plain", 0.5, 0.3)
		var o := Vector3(-2.9 + i * 0.24, 0.9, -2.75 + 0.12 * sin(i * 2.1))
		k.b.cyl(o, o + Vector3(0, 0.12 + 0.05 * (i % 3), 0), 0.05 + 0.012 * (i % 2), 10)
	k.mat(Color(0.2, 0.16, 0.11), "plain", 0.7)
	k.b.bbox(Vector3(-1.2, 1.0, -2.7), Vector3(0.4, 0.22, 0.18), 0.03)
	k.glow(Color(1.0, 0.62, 0.2), 0.6)
	k.b.box(Vector3(-1.2, 1.03, -2.606), Vector3(0.22, 0.04, 0.01))
	# shelves with boxes
	k.mat(WOOD, "planks", 0.95)
	for y: float in [0.5, 1.1, 1.7]:
		k.look(Vector3(2.9, y, -2.78), Vector3(2.4, 0.05, 0.5))
	for x: float in [1.7, 4.1]:
		k.look(Vector3(x, 0.95, -2.78), Vector3(0.07, 1.8, 0.5))
	k.collide(Vector3(2.9, 0.95, -2.78), Vector3(2.5, 1.8, 0.5))
	for i in 8:
		k.mat([Color(0.36, 0.28, 0.18), Color(0.2, 0.24, 0.2), Color(0.4, 0.2, 0.12)][i % 3], "plain", 0.9)
		k.b.push_at(Vector3(1.95 + (i % 4) * 0.58, [0.66, 1.26][i / 4], -2.76), Basis(Vector3.UP, 0.2 * sin(i * 3.0)))
		k.b.bbox(Vector3.ZERO, Vector3(0.4, 0.24 + 0.04 * (i % 2), 0.32), 0.02)
		k.b.pop()
	# an engine nobody finished, on a stand
	k.mat(Color(0.18, 0.18, 0.18), "plain", 0.6, 0.6)
	for e: Array in [[-0.5, -0.4], [0.5, -0.4], [-0.5, 0.4], [0.5, 0.4]]:
		k.b.cyl(Vector3(2.2 + e[0], 0.06, 0.2 + e[1]), Vector3(2.2 + e[0] * 0.5, 0.8, 0.2 + e[1] * 0.5), 0.03, 6)
	k.b.bbox(Vector3(2.2, 0.98, 0.2), Vector3(0.5, 0.36, 0.7), 0.05)
	k.mat(Color(0.34, 0.33, 0.31), "plain", 0.45, 0.7)
	for z: float in [-0.05, 0.2, 0.45]:
		for x: float in [-1.0, 1.0]:
			k.b.cyl(Vector3(2.2 + x * 0.2, 1.0, z), Vector3(2.2 + x * 0.56, 1.06, z), 0.1, 10)
			for i in 4:
				k.b.cyl(Vector3(2.2 + x * (0.28 + i * 0.07), 1.02, z), Vector3(2.2 + x * (0.3 + i * 0.07), 1.022, z), 0.125, 10)
	k.collide(Vector3(2.2, 0.6, 0.2), Vector3(1.0, 1.1, 1.0))
	# a propeller on the wall, and one side of another plane's tail leaning on the shed
	k.mat(Color(0.4, 0.3, 0.18), "plain", 0.5)
	k.b.push_at(Vector3(-1.0, 2.2, -3.02), Basis(Vector3.BACK, 0.12))
	k.b.bbox(Vector3.ZERO, Vector3(1.9, 0.15, 0.05), 0.02)
	k.b.pop()
	k.mat(Color(0.52, 0.5, 0.44), "plain", 0.6, 0.2)
	k.b.push_at(Vector3(4.75, 0.9, 0.4), Basis(Vector3.BACK, 0.2))
	k.b.stack_x(PackedVector2Array([Vector2(-0.9, -0.8), Vector2(0.95, -0.8), Vector2(1.05, 0.75), Vector2(0.4, 0.85)]), [[-0.05, 0.0], [0.05, 0.0]])
	k.b.pop()
	_far(k, 190.0)
	var l := OmniLight3D.new()                                       # one bulb that still works
	l.light_color = Color(1.0, 0.74, 0.42)
	l.light_energy = 1.6
	l.omni_range = 7.5
	l.position = Vector3(-0.8, 2.45, -0.6)
	l.distance_fade_enabled = true
	l.distance_fade_begin = 70.0
	k.root.add_child(l)
	var board := _board(["BACKWOODS AIR"], 5.6, 0.72)
	board.position = Vector3(0, 4.0, 3.2)
	board.rotation.x = -0.06
	k.root.add_child(board)


## A painted board with words on it.
static func _board(lines: Array, wide: float, tall: float, arrow := 0.0) -> Node3D:
	var n := Node3D.new()
	var k := Kit.new(n, "Board")
	k.mat(Color(0.5, 0.47, 0.38), "planks", 0.9)
	if arrow == 0.0:
		k.look(Vector3.ZERO, Vector3(wide, tall, 0.06))
	else:                                                             # (one end is a point)
		k.b.stack_z(PackedVector2Array([Vector2(-arrow * wide * 0.5, -tall * 0.5), Vector2(arrow * wide * 0.36, -tall * 0.5), Vector2(arrow * wide * 0.56, 0), Vector2(arrow * wide * 0.36, tall * 0.5), Vector2(-arrow * wide * 0.5, tall * 0.5)]), [[-0.03, 0.0], [0.03, 0.0]])
	k.done().visibility_range_end = 130.0
	for i in lines.size():
		var t := Label3D.new()
		t.text = lines[i]
		t.font_size = 96
		t.pixel_size = tall * 0.0072 / lines.size()
		t.modulate = Color(0.42, 0.08, 0.05)
		t.outline_size = 0
		t.shaded = true
		t.double_sided = false
		t.position = Vector3(-arrow * 0.06 * wide, tall * (0.5 - (i + 0.5) / lines.size()), 0.036)
		t.visibility_range_end = 80.0
		n.add_child(t)
	return n


## Drums, a tank of fuel on legs, and a heap of old tyres.
static func _drums(w: Node3D, s: Dictionary) -> void:
	var k := Kit.new(w, "Drums", _put(w, s, 29.5, 28.0), _to_runway(s))
	k.b.dirt_top = 0.8
	for i in 6:
		var o := Vector3([-2.0, -1.35, -1.75, -0.65, 0.4, 1.0][i], 0, [0.2, 0.5, 0.85, 0.1, 0.9, 0.35][i])
		k.mat([Color(0.42, 0.1, 0.06), Color(0.1, 0.2, 0.32), RUST, Color(0.4, 0.3, 0.06), RUST, Color(0.14, 0.24, 0.16)][i], "plain", 0.65, 0.35)
		if i == 4:                                                       # one's rolled over
			k.b.cyl(o + Vector3(-0.44, 0.29, 0), o + Vector3(0.44, 0.29, 0.1), 0.29, 16)
			k.collide(o + Vector3(0, 0.29, 0), Vector3(0.88, 0.56, 0.6))
			continue
		k.b.cyl(o, o + Vector3(0, 0.88, 0), 0.29, 16)
		for y: float in [0.02, 0.3, 0.58, 0.86]:
			k.b.cyl(o + Vector3(0, y - 0.012, 0), o + Vector3(0, y + 0.012, 0), 0.302, 16)
		k.collide(o + Vector3(0, 0.44, 0), Vector3(0.5, 0.88, 0.5))
	k.mat(Color(0.4, 0.4, 0.37), "metal", 0.6, 0.4)                    # the fuel tank
	k.b.lathe_on(Vector3(-1.5, 2.3, -1.6), Vector3.RIGHT, PackedVector2Array([Vector2(0, 0), Vector2(0.5, 0.05), Vector2(0.62, 0.2), Vector2(0.62, 2.2), Vector2(0.5, 2.35), Vector2(0, 2.4)]), 18)
	k.mat(WOOD, "planks", 0.95)
	for x: float in [-1.2, 0.6]:
		for z: float in [-2.1, -1.1]:
			k.solid(Vector3(x, 0.85, z), Vector3(0.13, 1.9, 0.13))
		k.look(Vector3(x, 1.68, -1.6), Vector3(0.12, 0.14, 1.3))
	k.collide(Vector3(-0.3, 2.3, -1.6), Vector3(2.4, 1.2, 1.2))
	k.mat(Color(0.05, 0.05, 0.05), "plain", 0.9)
	var last := Vector3(-0.3, 1.7, -1.5)
	for i in 9:                                                       # and its hose
		var q := Vector3(-0.3 + 0.08 * i, maxf(0.05, 1.7 - i * 0.32), -1.5 + 0.13 * i + 0.2 * sin(i * 1.1))
		k.b.cyl(last, q, 0.03, 6)
		last = q
	for i in 5:                                                       # tyres
		var o := Vector3(2.6 + (0.62 if i == 4 else 0.04 * sin(i * 2.0)), 0.11 + (i % 4) * 0.2 if i < 4 else 0.11, 0.2 + (0.5 if i == 4 else 0.04 * cos(i * 3.0)))
		k.b.lathe_on(o - Vector3(0, 0.1, 0), Vector3.UP, PackedVector2Array([Vector2(0.17, 0.02), Vector2(0.3, 0.0), Vector2(0.36, 0.05), Vector2(0.36, 0.15), Vector2(0.3, 0.2), Vector2(0.17, 0.18), Vector2(0.17, 0.02)]), 16)
	k.collide(Vector3(2.6, 0.4, 0.2), Vector3(0.62, 0.8, 0.62))
	_far(k, 120.0)


## A windsock on a pole: you see it over the bushes from a long way off.
static func _windsock(w: Node3D, s: Dictionary) -> void:
	var k := Kit.new(w, "Windsock", _put(w, s, 50.0, 13.4))
	k.mat(Color(0.5, 0.48, 0.44), "plain", 0.6, 0.4)
	k.b.cyl(Vector3(0, -0.3, 0), Vector3(0, 6.4, 0), 0.055, 9)
	k.collide(Vector3(0, 1.5, 0), Vector3(0.14, 3.2, 0.14))
	_far(k, 200.0)
	var sock := Kit.new(k.root, "Sock", Vector3(0, 6.2, 0))
	for i in 5:
		sock.mat(Color(0.75, 0.2, 0.05) if i % 2 == 0 else Color(0.78, 0.75, 0.68), "plain", 0.95)
		sock.b.push_at(Vector3(0.12 + i * 0.4, -0.03 * i * i, 0), Basis(Vector3.BACK, -0.06 - 0.05 * i))
		sock.b.cyl(Vector3.ZERO, Vector3(0.42, 0, 0), 0.25 - i * 0.03, 12, false, 0.22 - i * 0.03)
		sock.b.pop()
	_far(sock, 200.0)
	var tw := sock.root.create_tween().set_loops()
	tw.tween_property(sock.root, "rotation", Vector3(0, 0.5, -0.1), 2.6).set_trans(Tween.TRANS_SINE)
	tw.tween_property(sock.root, "rotation", Vector3(0, 0.05, -0.32), 2.1).set_trans(Tween.TRANS_SINE)
	tw.tween_property(sock.root, "rotation", Vector3(0, 0.3, -0.02), 1.7).set_trans(Tween.TRANS_SINE)


## White stones and half-buried tyres along both sides, so a pilot can see where it is.
static func _edges(w: Node3D, s: Dictionary) -> void:
	var k := Kit.new(w, "Edges", Vector3.ZERO)
	var r := RandomNumberGenerator.new()
	r.seed = 77
	for i in 11:
		for y: float in [-1.0, 1.0]:
			if r.randf() < 0.14:                                         # (somebody's taken this one)
				continue
			var p := at(s, 1.0 + i * 14.8, y * 9.6)
			var o := Vector3(p.x, w.ground(p.x, p.y), p.y)
			k.mat(Color(0.62, 0.61, 0.57), "plain", 0.9)
			if i % 3 == 1:
				k.b.push_at(o, Basis(Vector3.UP, r.randf() * TAU))
				k.b.lathe_on(Vector3(0, 0, -0.09), Vector3.BACK, PackedVector2Array([Vector2(0.2, 0.02), Vector2(0.32, 0.0), Vector2(0.37, 0.05), Vector2(0.37, 0.13), Vector2(0.32, 0.18), Vector2(0.2, 0.16), Vector2(0.2, 0.02)]), 16)
				k.b.pop()
			else:
				k.b.push_at(o, Basis(Vector3.UP, r.randf() * TAU))
				k.b.sphere(Vector3(0, 0.07, 0), 0.24, 8, 5, Vector3(1.2, 0.7, 0.9))
				k.b.pop()
	var mi := k.done()
	mi.visibility_range_end = 0.0


## The sign at the side of the track, where the tire tracks to the airstrip leave it.
static func signpost(w: Node3D, trail: PackedVector3Array) -> void:
	var way := ((trail[mini(12, trail.size() - 1)] - trail[0]) * Vector3(1, 0, 1)).normalized()
	var side := Vector3(-way.z, 0, way.x)
	var o := Vector3.ZERO
	for d: float in [3.0, -3.0, 3.6, -3.6, 4.4, -4.4]:                 # beside the tracks, where there's no tree
		o = w.on_ground(trail[mini(7, trail.size() - 1)] + side * d)
		if w.trees_near(o, 1.1).is_empty() and w.road_gap(Vector2(o.x, o.z)) > 2.4:
			break
	var n := Node3D.new()
	n.name = "Signpost"
	w.add_child(n)
	n.position = o
	var k := Kit.new(n, "Post")
	k.mat(WOOD, "planks", 0.95)
	k.solid(Vector3(0, 0.9, 0), Vector3(0.12, 2.3, 0.12))
	k.done().visibility_range_end = 110.0
	# you see it from the road: the front looks back at it, and the arrow points along the tracks
	n.rotation.y = atan2(-way.x, -way.z) + 0.9
	var right := Vector3(cos(n.rotation.y), 0, -sin(n.rotation.y))
	var b := _board(["AIRSTRIP"], 1.7, 0.42, 1.0 if right.dot(way) > 0.0 else -1.0)
	b.position = Vector3(0, 1.75, 0.1)
	b.rotation.z = 0.04
	n.add_child(b)
