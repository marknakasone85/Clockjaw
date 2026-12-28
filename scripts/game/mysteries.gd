extends Node3D
## Strange things hidden in the forest (the missions send you to look for them): five old clocks up on trees, a tiny door in a tree,
## something that fell out of the sky, and seven standing stones with drawings on them. With its own dice, like the caves: the forest
## stays as it was. What's been found is in st["myst"] (the host: missions.gd).

const GD := preload("res://scripts/data/game_data.gd")
const Kit := preload("res://scripts/game/kit.gd")
const Look := preload("res://scripts/game/cave_look.gd")
const Flesh := preload("res://scripts/game/flesh.gd")
const DOOR_FROM := 23.4           # the tiny door's open round midnight
const DOOR_UNTIL := 0.8

var clocks: Array = []            # {tree, at (its face), yaw, high, live (it's still ticking), node}
var door := {}                    # {tree, at, yaw}
var stones := Vector3.ZERO
var ufo := Vector3.ZERO
var strange := Vector3.ZERO       # the stone with the drawing nobody knows
var _hands: Array = []            # the live clock's hands
var _door: Node3D
var _door_light: OmniLight3D
var _ufo_light: OmniLight3D
var _t := 0.0
var _open := 0.0
var _tock := 0.0


func build(w: Node3D, sd: int, avoid: Array) -> void:
	name = "Mysteries"
	var r := RandomNumberGenerator.new()
	r.seed = sd * 29 + 13
	var ok := func(p: Vector2, gap: float) -> bool:
		return w.room(p, gap) and w.strip_gap(p) > 14.0 + gap and p.distance_to(Vector2(w.hidden.x, w.hidden.z)) > 16.0 + gap and not avoid.any(func(a: Vector2) -> bool: return a.distance_to(p) < 9.0 + gap) \
			and w.caves.caves.all(func(c: Dictionary) -> bool: return Vector2(c["door"].x, c["door"].z).distance_to(p) > 15.0 + gap) and w.trucks.all(func(e: Dictionary) -> bool: return Vector2(e["pos"].x, e["pos"].z).distance_to(p) > 9.0 + gap)
	# two open places: for the stones, and for what fell down
	for k in 2:
		var best := INF
		var got := Vector3.ZERO
		for i in 1300:
			var p := Vector2(r.randf_range(-190, 190), r.randf_range(-190, 190))
			if p.length() < 75.0 or not ok.call(p, 7.0) or w.road_gap(p) < 16.0 or (k == 1 and p.distance_to(Vector2(stones.x, stones.z)) < 90.0):
				continue
			var at := Vector3(p.x, w.ground(p.x, p.y), p.y)
			var bad: float = w.trees_near(at, 6.4).size() * 3.0 + w.scrap_spots.filter(func(s: Vector3) -> bool: return s.distance_to(at) < 6.5).size() * 6.0
			for a in 8:
				bad += absf(w.ground(at.x + cos(a * 0.785) * 4.6, at.z + sin(a * 0.785) * 4.6) - at.y) * (0.5 if k == 0 else 0.2)
			if bad < best:
				best = bad
				got = at
		if k == 0:
			stones = got
		else:
			ufo = got
	# clocks: on good straight trees, far from each other
	var tries := 0
	while clocks.size() < 5 and tries < 4000:
		tries += 1
		var id: int = r.randi() % w.tree_pos.size()
		var t: Vector3 = w.tree_pos[id]
		var p := Vector2(t.x, t.z)
		if w.tree_kind[id] > 3 or w.tree_size[id] < 0.95 or p.length() < 34.0 or p.length() > 190.0 or not ok.call(p, 1.0) or p.distance_to(Vector2(stones.x, stones.z)) < 24.0 or p.distance_to(Vector2(ufo.x, ufo.z)) < 24.0:
			continue
		if clocks.any(func(c: Dictionary) -> bool: return Vector2(w.tree_pos[c["tree"]].x, w.tree_pos[c["tree"]].z).distance_to(p) < 62.0):
			continue
		clocks.append({"tree": id, "yaw": r.randf() * TAU, "high": r.randf_range(2.1, 2.7), "live": clocks.size() == 3})
	tries = 0
	while door.is_empty() and tries < 5000:
		tries += 1
		var id: int = r.randi() % w.tree_pos.size()
		var t: Vector3 = w.tree_pos[id]
		var p := Vector2(t.x, t.z)
		if w.tree_kind[id] > 3 or w.tree_size[id] < (1.15 if tries < 3000 else 0.9) or p.length() < 60.0 or p.length() > 185.0 or not ok.call(p, 1.0) or w.road_gap(p) < 18.0 or clocks.any(func(c: Dictionary) -> bool: return c["tree"] == id):
			continue
		var yaw := r.randf() * TAU
		var out := Vector3(-sin(yaw), 0, -cos(yaw))
		if absf(w.ground(t.x + out.x * 1.5, t.z + out.z * 1.5) - t.y) < 0.4 and w.trees_near(t + out * 2.2, 1.6).is_empty():
			door = {"tree": id, "yaw": yaw}
	for c: Dictionary in clocks:
		_clock(w, c)
	_make_door(w)
	_make_stones(w)
	_make_ufo(w)


## Is this tree one of ours? (The axe leaves it alone.)
func holds(tree: int) -> String:
	if door.get("tree", -1) == tree:
		return "There's a tiny door in it. Somebody lives here!"
	for c: Dictionary in clocks:
		if c["tree"] == tree:
			return "There's an old clock on this one. Leave it be."
	return ""


func _clock(w: Node3D, c: Dictionary) -> void:
	var t: Vector3 = w.tree_pos[c["tree"]]
	var rad: float = w.trunk_at(c["tree"], c["high"]) + 0.02
	var out := Vector3(-sin(c["yaw"]), 0, -cos(c["yaw"]))
	c["at"] = t + out * (rad + 0.1) + Vector3(0, c["high"], 0)
	var k := Kit.new(self, "Clock", c["at"], c["yaw"])
	k.body.queue_free()
	Look.clock(k.b, Vector3.ZERO, 0.3, 5.0, 59.0 if not c["live"] else 0.0, Color(0.17, 0.12, 0.07), Color(0.7, 0.65, 0.5), 0.03)
	k.b.raw(Color(0.13, 0.09, 0.05), 0.95)                 # roots of the tree have grown round it
	var r := RandomNumberGenerator.new()
	r.seed = int(c["tree"])
	for i in 7:
		var a := TAU * i / 7.0 + r.randf() * 0.4
		var o := Vector3(cos(a), sin(a), 0)
		Flesh.strand(k.b, [o * 0.27 + Vector3(0, 0, -0.03), o * 0.34 + Vector3(0, 0, -0.02), o * 0.4 + Vector3(0.05, 0.05, 0.09), o * 0.6 + Vector3(0.1, 0.1, 0.18)], 0.026, 0.012, 5)
	k.done(false).visibility_range_end = 70.0
	c["node"] = k.root
	if c["live"]:
		for e: Array in [[0.15, 0.026], [0.23, 0.017]]:        # its own hands, which move (backwards)
			var b = Look._fresh("Hand")
			b.raw(Color(0.05, 0.04, 0.035), 0.6)
			b.box(Vector3(0, float(e[0]) * 0.42, 0), Vector3(e[1], e[0], 0.008))
			var mi := MeshInstance3D.new()
			mi.mesh = Look._done(b, "Hand")
			mi.position = Vector3(0, 0, -0.034 - 0.006 * _hands.size())
			k.root.add_child(mi)
			_hands.append(mi)


func _make_door(w: Node3D) -> void:
	if door.is_empty():
		return
	var t: Vector3 = w.tree_pos[door["tree"]]
	var out := Vector3(-sin(door["yaw"]), 0, -cos(door["yaw"]))
	var rad: float = w.trunk_at(door["tree"], 0.35) + 0.03
	var at := t + out * rad
	at.y = maxf(w.ground(at.x, at.z), t.y) + 0.06
	door["at"] = at
	var k := Kit.new(self, "Door", at, door["yaw"])
	k.body.queue_free()
	k.b.dirt = 0.4
	k.b.raw(Color(0.24, 0.23, 0.22), 0.95)                 # a frame of pebbles, a step, a doormat, and a letter box
	for i in 13:
		var a := PI * i / 12.0
		k.b.sphere(Vector3(cos(a) * 0.19, 0.27 + sin(a) * 0.17, -0.005), 0.033, 7, 5)
	for s: float in [-1.0, 1.0]:
		for i in 4:
			k.b.sphere(Vector3(s * 0.19, 0.03 + i * 0.065, -0.005), 0.034, 7, 5)
	k.b.bbox(Vector3(0, -0.02, -0.12), Vector3(0.34, 0.05, 0.18), 0.015)
	k.b.raw(Color(0.33, 0.1, 0.07), 0.95)
	k.b.bbox(Vector3(0, 0.01, -0.13), Vector3(0.2, 0.012, 0.1), 0.004)
	k.b.raw(Color(1.0, 0.72, 0.3), 0.5, 0.0, 0.6)          # what's behind it
	k.b.box(Vector3(0, 0.2, 0.028), Vector3(0.3, 0.42, 0.01))
	k.b.raw(Color(0.95, 0.8, 0.45), 0.5, 0.0, 0.5)         # two mushrooms for lamps
	for s: float in [-1.0, 1.0]:
		k.b.sphere(Vector3(s * 0.31, 0.12, -0.08), 0.042, 8, 5, Vector3(1, 0.6, 1))
		k.b.cyl(Vector3(s * 0.31, -0.02, -0.08), Vector3(s * 0.31, 0.11, -0.08), 0.012, 6)
	k.done(false).visibility_range_end = 45.0
	_door = Node3D.new()
	_door.position = Vector3(-0.145, 0, -0.012)
	k.root.add_child(_door)
	var b = Look._fresh("TinyDoor")
	b.raw(Color(0.16, 0.3, 0.17), 0.7)
	b.box(Vector3(0.145, 0.14, 0), Vector3(0.29, 0.28, 0.02))
	for i in 8:                                            # (round at the top)
		var a0 := PI * i / 8.0
		var a1 := PI * (i + 1) / 8.0
		for z: float in [-0.01, 0.01]:
			b.tri(Vector3(0.145, 0.28, z), Vector3(0.145 + cos(a0) * 0.145, 0.28 + sin(a0) * 0.13, z), Vector3(0.145 + cos(a1) * 0.145, 0.28 + sin(a1) * 0.13, z), Vector3(0, 0, z))
	b.raw(Color(0.75, 0.55, 0.2), 0.25, 0.9)
	b.sphere(Vector3(0.25, 0.19, -0.018), 0.012, 8, 6)
	b.cyl(Vector3(0.145, 0.3, -0.009), Vector3(0.145, 0.3, -0.014), 0.035, 12)
	var mi := MeshInstance3D.new()
	mi.mesh = Look._done(b, "TinyDoor")
	mi.visibility_range_end = 45.0
	_door.add_child(mi)
	_door_light = OmniLight3D.new()
	_door_light.light_color = Color(1.0, 0.7, 0.32)
	_door_light.omni_range = 5.0
	_door_light.position = Vector3(0, 0.3, -0.35)
	_door_light.distance_fade_enabled = true
	_door_light.distance_fade_begin = 40.0
	k.root.add_child(_door_light)


## The drawings: lines, in a square from -1 to 1.
const DRAWINGS := [
	# Clockjaw: a round face with two bells on top, on long thin legs
	[[[-0.3, 0.35], [-0.36, 0.55], [-0.2, 0.75], [0.0, 0.8], [0.2, 0.75], [0.36, 0.55], [0.3, 0.35], [0.1, 0.25], [-0.1, 0.25], [-0.3, 0.35]], [[-0.35, 0.72], [-0.42, 0.9], [-0.2, 0.92], [-0.18, 0.78]], [[0.35, 0.72], [0.42, 0.9], [0.2, 0.92], [0.18, 0.78]], [[0, 0.52], [0, 0.7]], [[0, 0.52], [0.14, 0.45]], [[0, 0.25], [0, -0.2], [-0.2, -0.95]], [[0, -0.2], [0.2, -0.95]], [[0, 0.1], [-0.5, -0.2], [-0.55, -0.6]], [[0, 0.1], [0.5, -0.2], [0.55, -0.6]]],
	# a tree with a face
	[[[0, -0.95], [0, 0.0]], [[-0.6, -0.1], [0, 0.95], [0.6, -0.1], [-0.6, -0.1]], [[-0.2, 0.2], [-0.08, 0.26]], [[0.2, 0.2], [0.08, 0.26]], [[-0.2, 0.02], [-0.1, 0.09], [0, 0.02], [0.1, 0.09], [0.2, 0.02]], [[0, -0.4], [-0.4, -0.75]], [[0, -0.4], [0.4, -0.75]]],
	# horns
	[[[-0.2, 0.0], [0, -0.55], [0.2, 0.0], [0.12, 0.15], [-0.12, 0.15], [-0.2, 0.0]], [[-0.1, 0.15], [-0.35, 0.5], [-0.3, 0.9]], [[-0.35, 0.5], [-0.65, 0.65]], [[0.1, 0.15], [0.35, 0.5], [0.3, 0.9]], [[0.35, 0.5], [0.65, 0.65]], [[-0.1, -0.05], [-0.04, -0.08]], [[0.1, -0.05], [0.04, -0.08]]],
	# eight legs
	[[[-0.22, 0.2], [0, 0.35], [0.22, 0.2], [0.18, 0.02], [-0.18, 0.02], [-0.22, 0.2]], [[-0.2, 0.2], [-0.6, 0.6], [-0.9, -0.9]], [[-0.2, 0.12], [-0.45, 0.4], [-0.6, -0.9]], [[-0.15, 0.05], [-0.28, 0.2], [-0.3, -0.9]], [[0.2, 0.2], [0.6, 0.6], [0.9, -0.9]], [[0.2, 0.12], [0.45, 0.4], [0.6, -0.9]], [[0.15, 0.05], [0.28, 0.2], [0.3, -0.9]]],
	# the one that swallows
	[[[-0.95, -0.7], [-0.6, -0.2], [-0.3, -0.7], [0.0, -0.1], [0.25, 0.4], [0.2, 0.8]], [[-0.7, -0.75], [-0.55, -0.45], [-0.3, -0.95], [0.2, -0.2], [0.5, 0.4], [0.75, 0.7]], [[0.2, 0.8], [0.35, 0.62], [0.45, 0.8], [0.55, 0.62], [0.75, 0.7]], [[-1.0, -0.8], [1.0, -0.8]]],
	# somebody with hollow eyes, holding hands with a child
	[[[-0.35, 0.5], [-0.45, 0.65], [-0.35, 0.82], [-0.2, 0.82], [-0.1, 0.65], [-0.2, 0.5], [-0.35, 0.5]], [[-0.27, 0.5], [-0.27, -0.2], [-0.4, -0.9]], [[-0.27, -0.2], [-0.12, -0.9]], [[-0.27, 0.3], [0.12, -0.1], [0.35, -0.2]], [[0.35, 0.05], [0.25, 0.15], [0.35, 0.28], [0.47, 0.15], [0.35, 0.05]], [[0.35, 0.05], [0.35, -0.45], [0.25, -0.9]], [[0.35, -0.45], [0.47, -0.9]]],
	# and the one nobody knows: a circle full of teeth, two lamps, on wheels, with roots
	[[[0.55, 0.0], [0.39, 0.39], [0.0, 0.55], [-0.39, 0.39], [-0.55, 0.0], [-0.39, -0.39], [0.0, -0.55], [0.39, -0.39], [0.55, 0.0]], [[0.3, 0.0], [0.05, 0.05], [0.0, 0.3], [-0.05, 0.05], [-0.3, 0.0], [-0.05, -0.05], [0.0, -0.3], [0.05, -0.05], [0.3, 0.0]], [[0.5, 0.22], [0.3, 0.15]], [[0.22, 0.5], [0.15, 0.3]], [[-0.22, 0.5], [-0.15, 0.3]], [[-0.5, 0.22], [-0.3, 0.15]], [[-0.5, -0.22], [-0.3, -0.15]], [[-0.22, -0.5], [-0.15, -0.3]], [[0.22, -0.5], [0.15, -0.3]], [[0.5, -0.22], [0.3, -0.15]],
		[[-0.4, 0.75], [-0.3, 0.85], [-0.2, 0.75], [-0.3, 0.65], [-0.4, 0.75]], [[0.4, 0.75], [0.3, 0.85], [0.2, 0.75], [0.3, 0.65], [0.4, 0.75]], [[-0.8, -0.65], [-0.8, -0.9], [0.8, -0.9], [0.8, -0.65], [-0.8, -0.65]], [[-0.5, 0.3], [-0.85, 0.5], [-0.75, 0.8], [-0.95, 0.95]], [[0.5, 0.3], [0.85, 0.5], [0.75, 0.8], [0.95, 0.95]]],
]


func _make_stones(w: Node3D) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 4
	for i in 7:
		var a := TAU * i / 7.0 + 0.3
		var o := Vector3(cos(a), 0, sin(a)) * 4.7
		var at := stones + o
		at.y = w.ground(at.x, at.z)
		var k := Kit.new(self, "Stone%d" % i, at, atan2(o.x, o.z))          # (its face to the middle)
		k.b.dirt = 1.0
		var tall := r.randf_range(2.5, 3.2) + (0.4 if i == 6 else 0.0)
		k.b.prm = Color(0.95, 0.0, 0.0, 0.0)
		var sd := i * 2.7
		var rings: Array = []
		for j in 7:
			var u := j / 6.0
			rings.append([Vector3(0.06 * sin(sd + u * 3.0), -0.6 + u * (tall + 0.6), 0), lerpf(0.78, 0.5, u * u) * (1.0 + 0.05 * sin(sd + u * 9.0)) * (1.0 if j < 6 else 0.3), lerpf(0.36, 0.22, u) * (1.0 if j < 6 else 0.3)])
		var rock := Color(0.3, 0.3, 0.29) if i < 6 else Color(0.17, 0.16, 0.17)
		Flesh.limb(k.b, rings, rock, 0.8, 0.05, sd, 14, 3, func(_u: float, d: Vector3, v: Vector3) -> Color:
			var m := smoothstep(0.1, 0.8, sin(v.y * 3.0 + sd) * 0.4 + d.y + 0.3 * sin(v.x * 9.0))
			var c := rock.lerp(Color(0.13, 0.18, 0.06), m * 0.8)
			return Color(c.r, c.g, c.b, 0.8))
		k.collide(Vector3(0, tall * 0.5, 0), Vector3(1.25, tall, 0.55))
		if i == 6:
			strange = at + Vector3(0, tall * 0.6, 0) - Vector3(cos(a), 0, sin(a)) * 0.35
		k.b.raw(Color(0.85, 0.82, 0.72) if i < 6 else Color(0.95, 0.3, 0.14), 0.8, 0.0, 0.1 if i < 6 else 0.3)          # chalk (and one in red)
		for line: Array in DRAWINGS[i]:
			for j in line.size() - 1:
				var p := Vector3(-float(line[j][0]) * 0.36, tall * 0.58 + float(line[j][1]) * 0.62, -0.3)
				var q := Vector3(-float(line[j + 1][0]) * 0.36, tall * 0.58 + float(line[j + 1][1]) * 0.62, -0.3)
				k.b.cyl(p, q, 0.017, 5)
		k.done().visibility_range_end = 110.0


func _make_ufo(w: Node3D) -> void:
	var at := ufo + Vector3(0, 0.25, 0)
	var k := Kit.new(self, "Ufo", at, 0.8)
	k.root.rotation = Vector3(0.3, 0.8, 0.16)              # nose down in the ground
	k.b.dirt = 1.4
	k.mat(Color(0.33, 0.36, 0.37), "plain", 0.26, 0.85)
	k.b.lathe_on(Vector3(0, -0.5, 0), Vector3.UP, PackedVector2Array([Vector2(0.0, 0.0), Vector2(1.5, 0.05), Vector2(2.7, 0.42), Vector2(3.1, 0.62), Vector2(2.75, 0.8), Vector2(1.7, 1.05), Vector2(1.25, 1.1)]), 40)
	k.mat(Color(0.14, 0.16, 0.17), "plain", 0.15, 0.7)     # a dome, cracked open
	k.b.lathe_on(Vector3(0, 0.56, 0), Vector3.UP, PackedVector2Array([Vector2(1.25, 0.0), Vector2(1.18, 0.34), Vector2(0.86, 0.68), Vector2(0.42, 0.86), Vector2(0.0, 0.92)]), 30)
	for i in 14:
		var a := TAU * i / 14.0
		if i % 4 == 2:
			k.glow(Color(0.25, 1.0, 0.75), 0.7)
		else:
			k.mat(Color(0.06, 0.08, 0.08), "plain", 0.3)
		k.b.sphere(Vector3(cos(a) * 2.92, 0.13, sin(a) * 2.92), 0.12, 8, 6)
	k.mat(Color(0.05, 0.05, 0.05), "plain", 0.9)           # torn open on one side; something's glowing in there
	k.look(Vector3(-0.2, 0.45, 2.05), Vector3(1.25, 0.5, 0.8), Basis(Vector3.RIGHT, 0.35))
	k.glow(Color(0.3, 1.0, 0.8), 0.8)
	k.b.sphere(Vector3(-0.2, 0.6, 2.2), 0.2, 12, 8)
	k.done().visibility_range_end = 130.0
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = 2.95
	sh.height = 0.9
	cs.shape = sh
	cs.position.y = 0.05
	k.body.add_child(cs)
	var cd := CollisionShape3D.new()
	var sp := SphereShape3D.new()
	sp.radius = 1.35
	cd.shape = sp
	cd.position.y = 0.4
	k.body.add_child(cd)
	_ufo_light = OmniLight3D.new()
	_ufo_light.light_color = Color(0.3, 1.0, 0.78)
	_ufo_light.omni_range = 9.0
	_ufo_light.position = Vector3(-0.2, 1.1, 2.7)
	k.root.add_child(_ufo_light)
	k.root.set_meta("core", true)


## Where you take the thing that's glowing in it.
func core() -> Vector3:
	return ufo + Vector3(0, 0.25, 0) + Basis.from_euler(Vector3(0.3, 0.8, 0.16)) * Vector3(-0.2, 0.65, 2.3)


static func open_now(hour: float) -> bool:
	return hour >= DOOR_FROM or hour < DOOR_UNTIL


# ---------------------------------------------------------------- every frame
func tick(delta: float, eye: Vector3, hour: float, night: bool, taken: bool) -> void:
	_t += delta
	if eye.x < -800.0 or eye.x > 800.0:
		return
	for c: Dictionary in clocks:
		if not c["live"]:
			continue
		var far: float = eye.distance_to(c["at"])
		if far < 30.0:
			var back := fposmod(-_t * 6.0, 720.0)            # (the wrong way round)
			_hands[0].rotation.z = -TAU * back / 720.0
			_hands[1].rotation.z = -TAU * back / 60.0
			_tock -= delta
			if _tock <= 0.0:
				_tock = 1.0
				Sfx.play3d("tock", c["at"], 1.0, 1.0 if int(_t) % 2 == 0 else 0.85)
	if _door:
		var on := open_now(hour)
		if on and _open <= 0.0 and eye.distance_to(door["at"]) < 40.0:
			Sfx.play3d("tiny_bell", door["at"], 2.0)
		_open = move_toward(_open, 1.0 if on else 0.0, delta * 0.7)
		_door.rotation.y = -1.9 * smoothstep(0.0, 1.0, _open)
		_door_light.light_energy = 0.12 * float(night) + 1.7 * _open
	var hum := 0.5 + 0.5 * sin(_t * 1.6)
	_ufo_light.light_energy = (0.5 + 0.9 * hum) * (0.25 if taken else 1.0)
	if eye.distance_to(ufo) < 45.0:
		Sfx.loop3d("ufo", "ufo_hum", ufo + Vector3.UP, -10.0 if taken else 0.0)
