extends RefCounted
## What people build: ladders, tree houses, huts, houses, bridges and zip lines. make() gives you one with its walls, bed
## and chest. A hut stands at the highest ground under it, door towards +z. A tree house and its ladder hang on a tree's own
## foot, ladder towards +z; how high its floor is (you choose) is b["high"], and a ladder is as tall as the house on its tree.

const GD := preload("res://scripts/data/game_data.gd")
const Kit := preload("res://scripts/game/kit.gd")
const Props := preload("res://scripts/game/props.gd")
const FLOOR := 0.14
const LADDER_Z := 0.46            # how far a ladder is from the middle of the trunk
const LOGS := Color(0.34, 0.235, 0.145)
const PLANK := Color(0.42, 0.3, 0.19)
const ROOF := Color(0.25, 0.19, 0.13)

## The sides of a tree house a bridge can leave from: which way, and how far along that side the gap is (past the bed, the
## chest and the hole in the floor).
const SIDES := {"+x": [Vector3(1, 0, 0), 0.0], "-x": [Vector3(-1, 0, 0), 1.05], "+z": [Vector3(0, 0, 1), 1.2], "-z": [Vector3(0, 0, -1), 0.0]}
const GATE := 0.56                # half as wide as the gap
const LANDING := 0.85             # a little platform outside each gap
const WALK := 0.56                # half as wide as the bridge

## Where things are inside: beds (where you lie, which way your feet point) and the chest.
const INSIDE := {
	"hut": {"beds": [[Vector3(-1.1, FLOOR, -0.65), 0.0]], "chest": Vector3(1.15, FLOOR, -1.25)},
	"house": {"beds": [[Vector3(-2.35, FLOOR, -1.05), 0.0], [Vector3(2.35, FLOOR, -1.05), 0.0]], "chest": Vector3(0.0, FLOOR, -1.85)},
	"treehouse": {"beds": [[Vector3(-1.4, 0, -0.75), 0.0]], "chest": Vector3(1.4, 0, -1.55)},          # (from its own floor)
	"bigtree": {"beds": [[Vector3(-2.38, 0, -1.83), 0.0], [Vector3(2.38, 0, -1.83), 0.0]], "chest": Vector3(-1.3, 0, 2.55)},
}


## How high the floor of a tree house is above the foot of its tree (a ladder: how high it goes).
static func high(b: Dictionary) -> float:
	return b.get("high", GD.TREE_FLOOR)


## A place inside a building (from INSIDE), in the world.
static func place(b: Dictionary, p: Vector3) -> Vector3:
	return world(b, p + Vector3(0, high(b) if GD.is_treehouse(b["kind"]) else 0.0, 0))


## tall: how high up the tree (a ladder or a tree house).
static func make(kind: String, solid := true, open: Array = [], tall := GD.TREE_FLOOR) -> Node3D:
	var root := Node3D.new()
	root.name = kind.capitalize()
	var k := Kit.new(root, "Walls")
	k.b.dirt_top = 0.6
	match kind:
		"ladder": _ladder(k, tall)
		"treehouse", "bigtree": _treehouse(k, open, tall, kind)
		"hut": _hut(k)
		"house": _house(k)
	k.done()
	if not solid:
		k.body.queue_free()
	elif kind != "ladder":
		_lantern(root, {"hut": Vector3(0.2, 1.95, 0.2), "house": Vector3(0, 2.1, 0), "treehouse": Vector3(0.9, tall + 1.8, 0.0), "bigtree": Vector3(1.1, tall + 1.9, 0.6)}[kind])
	return root


## The Swallower's head over the door (its mouth lights up a little).
static func hang_head(root: Node3D, kind: String) -> void:
	var n: Node3D = (load("res://scripts/game/swallower_model.gd") as GDScript).call("trophy")
	n.position = Vector3(0, 3.0 if kind == "hut" else 3.25, (GD.BUILD[kind]["half"] as Vector2).y + 0.75)
	root.add_child(n)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.4, 0.15)
	l.light_energy = 0.8
	l.omni_range = 5.0
	l.position = n.position + Vector3(0, 0, 0.9)
	l.distance_fade_enabled = true
	l.distance_fade_begin = 50.0
	root.add_child(l)


static func _lantern(root: Node3D, at: Vector3) -> void:
	var l := Props.lantern()
	l.position = at
	root.add_child(l)
	for c in l.get_children():
		if c is OmniLight3D:
			(c as OmniLight3D).omni_range = 6.5
			(c as OmniLight3D).light_energy = 1.6
			(c as OmniLight3D).light_volumetric_fog_energy = 0.8
			(c as OmniLight3D).distance_fade_enabled = true
			(c as OmniLight3D).distance_fade_begin = 55.0


static func _bed(k: Kit, at: Vector3) -> void:
	k.mat(PLANK, "planks", 0.9)
	k.solid(at + Vector3(0, 0.17, 0), Vector3(0.88, 0.34, 1.95))
	k.mat(Color(0.5, 0.44, 0.34), "plain", 1.0)
	k.b.bbox(at + Vector3(0, 0.39, 0), Vector3(0.84, 0.14, 1.9), 0.05)
	k.mat(Color(0.35, 0.12, 0.1), "plain", 1.0)
	k.b.bbox(at + Vector3(0, 0.45, 0.3), Vector3(0.9, 0.1, 1.3), 0.04)
	k.mat(Color(0.7, 0.66, 0.56), "plain", 1.0)
	k.b.bbox(at + Vector3(0, 0.5, -0.72), Vector3(0.6, 0.12, 0.34), 0.05)


static func _chest(k: Kit, at: Vector3) -> void:
	k.mat(PLANK, "planks", 0.8)
	k.solid(at + Vector3(0, 0.23, 0), Vector3(0.86, 0.46, 0.5))
	k.b.raw(PLANK, 0.8)
	k.b.lathe_on(at + Vector3(-0.43, 0.44, 0), Vector3.RIGHT, PackedVector2Array([Vector2(0, 0), Vector2(0.25, 0), Vector2(0.25, 0.86), Vector2(0, 0.86)]), 14)
	k.mat(Color(0.2, 0.19, 0.18), "plain", 0.5, 0.6)
	for x: float in [-0.3, 0.3]:
		k.look(at + Vector3(x, 0.24, 0), Vector3(0.06, 0.49, 0.53))
	k.look(at + Vector3(0, 0.42, 0.26), Vector3(0.12, 0.14, 0.04))


## A wall of logs with holes: [from, to, bottom, top] along its length, like Kit.wall.
static func _log_wall(k: Kit, a: Vector2, e: Vector2, high: float, holes: Array = []) -> void:
	k.mat(LOGS, "siding", 0.95)
	k.wall(a, e, FLOOR, FLOOR + high, 0.13, holes)
	var d := (e - a).normalized()
	var l := a.distance_to(e)
	k.b.raw(LOGS, 0.95)
	var n := int(high / 0.24)
	for i in n:                                 # round logs over it, so it isn't flat
		var y := FLOOR + 0.12 + i * 0.24
		var spans: Array = [[0.0, l]]
		for h: Array in holes:
			if y > float(h[2]) - 0.02 and y < float(h[3]) + 0.02:
				var cut: Array = []
				for s: Array in spans:
					if h[0] > s[0]:
						cut.append([s[0], minf(s[1], h[0])])
					if h[1] < s[1]:
						cut.append([maxf(s[0], h[1]), s[1]])
				spans = cut
		for s: Array in spans:
			if float(s[1]) - float(s[0]) > 0.1:
				var p := a + d * float(s[0])
				var q := a + d * float(s[1])
				k.b.raw(LOGS * (0.82 + 0.3 * absf(sin(i * 2.7 + a.x))), 0.95)          # (no two logs quite the same)
				k.b.cyl(Vector3(p.x, y, p.y), Vector3(q.x, y, q.y), 0.115, 7)


static func _roof(k: Kit, hx: float, hz: float, y: float, rise: float) -> void:
	var a := atan2(rise, hx)
	var l := sqrt(hx * hx + rise * rise) + 0.45
	for s: float in [-1.0, 1.0]:
		var b := Basis(Vector3.BACK, -s * a)
		var mid := Vector3(s * (hx * 0.5 + 0.13), y + rise * 0.5 - 0.02, 0)
		k.mat(ROOF, "planks", 0.95)
		k.solid(mid, Vector3(l, 0.09, hz * 2.0 + 0.6), b)
		k.b.raw(Color(0.11, 0.16, 0.05), 1.0)
		for i in 5:                               # moss on the roof
			k.b.push_at(mid + b * Vector3((fmod(i * 0.37, 1.0) - 0.5) * l * 0.8, 0.05, (fmod(i * 0.61, 1.0) - 0.5) * hz * 1.8), b)
			k.b.sphere(Vector3.ZERO, 0.28, 8, 4, Vector3(1.4, 0.16, 1.1))
			k.b.pop()
	for z: float in [-hz, hz]:                    # the pointed ends
		k.mat(LOGS, "siding", 0.95)
		k.b.tri(Vector3(-hx, y, z), Vector3(hx, y, z), Vector3(0, y + rise, z), Vector3(0, 0, signf(z)))
		k.b.tri(Vector3(-hx, y, z * 0.985), Vector3(hx, y, z * 0.985), Vector3(0, y + rise, z * 0.985), Vector3(0, 0, -signf(z)))


static func _base(k: Kit, hx: float, hz: float, door: float) -> void:
	k.mat(PLANK, "planks", 0.9)
	k.solid(Vector3(0, FLOOR - 0.1, 0), Vector3(hx * 2.0, 0.2, hz * 2.0))
	k.b.raw(LOGS, 0.95)
	for x: float in [-hx + 0.12, hx - 0.12]:
		for z: float in [-hz + 0.12, hz - 0.12]:
			k.b.cyl(Vector3(x, -1.9, z), Vector3(x, FLOOR - 0.1, z), 0.12, 8)
	# planks up to the door
	k.mat(PLANK, "planks", 0.9)
	k.solid(Vector3(door, -0.42, hz + 1.12), Vector3(1.15, 0.1, 2.55), Basis(Vector3.RIGHT, 0.46))


## On a steep slope those planks end in the air, higher than you can jump: some more, steeper ones, down to the ground.
## n: the hut or house, standing where it stands. ground: how high the ground is at (x, z).
static func more_planks(n: Node3D, kind: String, ground: Callable) -> void:
	var from := Vector3(0.45 if kind == "hut" else 0.0, -0.945, (GD.BUILD[kind]["half"] as Vector2).y + 2.24)          # (just over the end of the first ones: a lip of one centimetre stops you on a slope like this)
	var gap := func(p: Vector3) -> float:
		var most := -INF
		for s: float in [-0.55, 0.0, 0.55]:          # (both corners: the hill may slope sideways as well)
			var w := n.transform * (p + Vector3(s, 0, 0))
			most = maxf(most, w.y - float(ground.call(w.x, w.z)))
		return most
	if gap.call(from) < 0.05:
		return
	var down := Vector3(0, -sin(0.68), cos(0.68))
	var long := 0.3
	while long < 5.0 and gap.call(from + down * long) > -0.12:
		long += 0.1
	var k := Kit.new(n, "Planks")
	k.b.raw(LOGS, 0.95)
	for s: float in [-0.46, 0.46]:
		k.b.cyl(from + Vector3(s, -float(gap.call(from)) - 0.3, -0.1), from + Vector3(s, -0.06, -0.1), 0.07, 8)
	k.mat(PLANK, "planks", 0.9)
	k.solid(from + down * long * 0.5, Vector3(1.15, 0.1, long), Basis(Vector3.RIGHT, 0.68))
	k.done()


static func _hut(k: Kit) -> void:
	var h := 1.7
	_base(k, h, h, 0.45)
	_log_wall(k, Vector2(-h, h), Vector2(h, h), 2.2, [[1.6, 2.7, FLOOR, 2.12]])
	_log_wall(k, Vector2(-h, -h), Vector2(h, -h), 2.2)
	_log_wall(k, Vector2(-h, -h), Vector2(-h, h), 2.2, [[1.9, 2.6, 1.15, 1.75]])
	_log_wall(k, Vector2(h, -h), Vector2(h, h), 2.2, [[1.3, 2.1, 1.15, 1.75]])
	_roof(k, h, h, FLOOR + 2.2, 1.05)
	_bed(k, INSIDE["hut"]["beds"][0][0])
	_chest(k, INSIDE["hut"]["chest"])


static func _house(k: Kit) -> void:
	var x := 3.0
	var z := 2.3
	_base(k, x, z, 0.0)
	_log_wall(k, Vector2(-x, z), Vector2(x, z), 2.35, [[2.42, 3.58, FLOOR, 2.16], [0.7, 1.6, 1.1, 1.85], [4.4, 5.3, 1.1, 1.85]])
	_log_wall(k, Vector2(-x, -z), Vector2(x, -z), 2.35, [[1.5, 2.3, 1.2, 1.85], [3.7, 4.5, 1.2, 1.85]])
	_log_wall(k, Vector2(-x, -z), Vector2(-x, z), 2.35, [[2.8, 3.7, 1.1, 1.85]])
	_log_wall(k, Vector2(x, -z), Vector2(x, z), 2.35, [[2.8, 3.7, 1.1, 1.85]])
	_roof(k, x, z, FLOOR + 2.35, 1.35)
	for b: Array in INSIDE["house"]["beds"]:
		_bed(k, b[0])
	_chest(k, INSIDE["house"]["chest"])
	k.mat(PLANK, "planks", 0.85)                  # a table with two stools
	k.solid(Vector3(-1.7, FLOOR + 0.38, 1.86), Vector3(1.0, 0.76, 0.7))          # (right up to the wall: there was a gap behind it you could get wedged in)
	for s: float in [-0.85, 0.85]:
		k.b.cyl(Vector3(-1.7 + s, FLOOR, 1.7), Vector3(-1.7 + s, FLOOR + 0.45, 1.7), 0.17, 9)
	k.mat(Color(0.3, 0.12, 0.09), "plain", 1.0)
	k.look(Vector3(0.3, FLOOR + 0.006, 0.2), Vector3(2.2, 0.012, 1.5))


static func _ladder(k: Kit, tall: float) -> void:
	k.b.dirt = 0.2
	k.b.raw(PLANK, 0.9)
	var top := tall + 0.05
	for s: float in [-1.0, 1.0]:
		k.b.cyl(Vector3(s * 0.25, -0.3, LADDER_Z), Vector3(s * 0.25, top, LADDER_Z), 0.035, 7)
	for i in int(top / 0.32) + 1:
		k.b.cyl(Vector3(-0.27, 0.1 + i * 0.32, LADDER_Z), Vector3(0.27, 0.1 + i * 0.32, LADDER_Z), 0.026, 6)
	k.b.raw(Color(0.5, 0.44, 0.3), 1.0)           # tied on with rope
	for i in int((tall - 0.9) / 2.0) + 1:
		var y := 0.9 + 2.0 * i
		for s: float in [-1.0, 1.0]:
			k.b.cyl(Vector3(s * 0.25, y, LADDER_Z), Vector3(s * 0.3, y, 0), 0.022, 5)


static func _treehouse(k: Kit, open: Array, y: float, kind: String) -> void:
	var h: float = GD.BUILD[kind]["room"]
	var big := kind == "bigtree"
	k.b.dirt = 0.0
	# the floor, with a hole for the ladder in front of the trunk
	k.mat(PLANK, "planks", 0.9)
	var beside := (h + 0.54) * 0.5
	for f: Array in [[Vector3(0, 0, (0.32 - h) * 0.5), Vector3(h * 2.0, 0.16, h + 0.32)], [Vector3(-beside, 0, 0.82), Vector3(h - 0.54, 0.16, 1.0)], [Vector3(beside, 0, 0.82), Vector3(h - 0.54, 0.16, 1.0)], [Vector3(0, 0, (1.32 + h) * 0.5), Vector3(h * 2.0, 0.16, h - 1.32)]]:
		k.solid((f[0] as Vector3) + Vector3(0, y - 0.08, 0), f[1])
	k.b.raw(LOGS, 0.95)
	var o := h * 0.7
	for s: float in [-1.0, 1.0]:                  # beams and struts to the trunk
		k.b.cyl(Vector3(s * 0.62, y - 0.22, -h), Vector3(s * 0.62, y - 0.22, h), 0.085, 7)
		k.b.cyl(Vector3(-h, y - 0.22, s * o), Vector3(h, y - 0.22, s * o), 0.07, 7)
		if big:
			k.b.cyl(Vector3(s * o, y - 0.3, -h), Vector3(s * o, y - 0.3, h), 0.085, 7)
		for z: float in [-o, o]:
			k.b.cyl(Vector3(0, y - o * 1.5, 0), Vector3(s * o, y - 0.25, z), 0.09 if big else 0.065, 6)
	# half walls all round, corner posts and a roof
	for side: String in SIDES:                    # (a gap in the ones that have a bridge)
		var along := Vector3(0, 0, 1) if side[1] == "x" else Vector3(1, 0, 0)
		var out: Vector3 = SIDES[side][0]
		var spans: Array = [[-h, h]]
		if side in open:
			var c: float = SIDES[side][1]
			spans = [[-h, c - GATE], [c + GATE, h]]
		for e: Array in spans:
			var a := out * h + along * float(e[0])
			var d := out * h + along * float(e[1])
			var l := a.distance_to(d)
			if l < 0.12:
				continue
			k.mat(LOGS, "siding", 0.95)
			k.solid((a + d) * 0.5 + Vector3(0, y + 0.46, 0), Vector3(0.1, 0.92, l) if side[1] == "x" else Vector3(l, 0.92, 0.1))
			k.b.raw(LOGS, 0.95)
			k.b.cyl(a + Vector3(0, y + 0.94, 0), d + Vector3(0, y + 0.94, 0), 0.06, 7)
			if side in open:                      # a post at each side of the gap
				for q: Vector3 in [a, d]:
					if absf(q.dot(along)) < h - 0.05:
						k.b.cyl(q + Vector3(0, y - 0.1, 0), q + Vector3(0, y + 1.25, 0), 0.07, 8)
	for s: float in [-1.0, 1.0]:
		k.b.raw(LOGS, 0.95)
		for z: float in ([-h, h] if not big else [-h, -1.4, h]):
			k.b.cyl(Vector3(s * h, y - 0.2, z), Vector3(s * h, y + 2.25, z), 0.085, 8)
	_roof(k, h, h, y + 2.2, 0.95 if not big else 1.25)
	var up := Vector3(0, y, 0)
	for b: Array in INSIDE[kind]["beds"]:
		_bed(k, (b[0] as Vector3) + up)
	_chest(k, (INSIDE[kind]["chest"] as Vector3) + up)
	if big:
		_chest(k, (INSIDE[kind]["chest"] as Vector3) + up - Vector3(0.88, 0, 0))          # (twice the room: it's one big store)
		k.mat(PLANK, "planks", 0.85)              # a table in the corner, with a mug and a candle on it
		k.solid(up + Vector3(2.45, 0.38, 2.45), Vector3(0.8, 0.76, 0.8))
		k.b.raw(Color(0.5, 0.16, 0.12), 0.6)
		k.b.cyl(up + Vector3(2.3, 0.76, 2.5), up + Vector3(2.3, 0.87, 2.5), 0.045, 9)
		k.b.raw(Color(0.8, 0.76, 0.62), 0.8)
		k.b.cyl(up + Vector3(2.62, 0.76, 2.35), up + Vector3(2.62, 0.92, 2.35), 0.03, 8)
		k.mat(Color(0.3, 0.12, 0.09), "plain", 1.0)
		k.look(up + Vector3(0, 0.006, -1.5), Vector3(1.9, 0.012, 1.9))


# ---------------------------------------------------------------- bridges
## The best way across from one tree house to another. used: the sides that have a bridge already. Returns
## {sides: [a's, b's], line: [points along the middle of it, in the world]}, or {} if they can't face each other.
static func across(a: Dictionary, b: Dictionary, used_a: Array, used_b: Array) -> Dictionary:
	var best := {}
	var least := INF
	for sa: String in SIDES:
		for sb: String in SIDES:
			if sa in used_a or sb in used_b:
				continue
			var p := gate(a, sa)
			var q := gate(b, sb)
			var na := (SIDES[sa][0] as Vector3).rotated(Vector3.UP, a["yaw"])
			var nb := (SIDES[sb][0] as Vector3).rotated(Vector3.UP, b["yaw"])
			var p1 := p + na * LANDING
			var q1 := q + nb * LANDING
			var d := q1 - p1
			var f := Vector3(d.x, 0, d.z).normalized()
			var turn := minf(f.dot(na), -f.dot(nb))
			if d.length() < 0.6 or turn < 0.42:          # (it would run along the wall)
				continue
			if d.length() + (1.0 - turn) * 3.0 < least:
				least = d.length() + (1.0 - turn) * 3.0
				var pts := PackedVector3Array([p, p1])
				var n := maxi(2, ceili(d.length() / 0.85))
				for i in range(1, n):
					var k := i / float(n)
					pts.append(p1.lerp(q1, k) - Vector3(0, 4.0 * k * (1.0 - k) * minf(0.6, d.length() * 0.035), 0))
				pts.append_array(PackedVector3Array([q1, q]))
				best = {"sides": [sa, sb], "line": pts}
	return best


## The middle of a gap in the wall, in the world.
static func gate(b: Dictionary, side: String) -> Vector3:
	var h: float = GD.BUILD[b["kind"]]["room"]
	var o: Vector3 = (SIDES[side][0] as Vector3) * (h + 0.05) + (Vector3(0, 0, 1) if side[1] == "x" else Vector3(1, 0, 0)) * float(SIDES[side][1])
	return world(b, o + Vector3(0, high(b), 0))


## Planks on two ropes, with ropes to hold on to. at: where the node will stand.
static func bridge(line: PackedVector3Array, at: Vector3, solid := true) -> Node3D:
	var root := Node3D.new()
	root.name = "Bridge"
	var k := Kit.new(root, "Walls")
	k.b.dirt = 0.0
	var rope := Color(0.46, 0.39, 0.26)
	var n := 0
	for i in line.size() - 1:
		var a := line[i] - at
		var e := line[i + 1] - at
		var d := e - a
		var l := d.length()
		var z := d.normalized()
		var x := Vector3.UP.cross(z).normalized()
		var bs := Basis(x, z.cross(x), z)
		var flat := i == 0 or i == line.size() - 2
		k.collide((a + e) * 0.5 - bs.y * 0.06, Vector3(WALK * 2.0 + (0.2 if flat else 0.06), 0.12, l + 0.14), bs, false)
		var m := maxi(1, int(l / 0.27))
		for j in m:                               # boards, no two quite straight
			n += 1
			k.mat(PLANK * (0.72 + 0.45 * absf(sin(n * 2.7))), "planks", 0.92)
			var o := a + d * ((j + 0.5) / m) + Vector3(0, 0.012 * sin(n * 1.9) - 0.03, 0)
			k.look(o, Vector3(WALK * 2.0 + 0.1 + 0.09 * sin(n * 3.7), 0.05, l / m * 0.82), bs * Basis(Vector3.UP, 0.05 * sin(n * 5.1)) * Basis(Vector3.BACK, 0.03 * sin(n * 1.3)))
		for s: float in [-1.0, 1.0]:
			k.collide((a + e) * 0.5 + x * s * (WALK + 0.03) + Vector3(0, 0.5, 0), Vector3(0.05, 1.0, l + 0.02), bs, false)
			k.b.raw(rope, 1.0)
			var u := x * s * (WALK + 0.03)
			var sag := Vector3(0, -0.03, 0)
			for up: float in [0.0, 0.98]:
				k.b.cyl(a + u + Vector3(0, up - 0.05, 0), (a + e) * 0.5 + u + Vector3(0, up - 0.05, 0) + sag, 0.024 if up > 0.5 else 0.03, 6)
				k.b.cyl((a + e) * 0.5 + u + Vector3(0, up - 0.05, 0) + sag, e + u + Vector3(0, up - 0.05, 0), 0.024 if up > 0.5 else 0.03, 6)
			k.b.cyl(a + u, a + u + Vector3(0, 0.95, 0), 0.014 if not flat else 0.045, 5)
			k.b.cyl(a + u + Vector3(0, 0.02, 0), e + u + Vector3(0, 0.92, 0), 0.011, 5)
	k.done()
	if not solid:
		k.body.queue_free()
	return root


# ---------------------------------------------------------------- zip lines
const OUT := 0.95                 # how far the platform sticks out of the wall
const WIRE := 2.15                # how high over the platform the wire is
const POST := 2.35                # and over the ground, at the other end

## The best way for a wire from tree house a to tree house c, or (c empty) to this spot on the ground. used: the sides that
## have a bridge or a wire already. Returns {sides: [a's, c's], wire: [points along it], ends: [[where you stand, the way
## in] for each end]}, or {} if no side faces it.
static func zip_way(a: Dictionary, c: Dictionary, end: Vector3, used_a: Array, used_c: Array) -> Dictionary:
	var best := {}
	var least := INF
	for sa: String in SIDES:
		if sa in used_a:
			continue
		var p := gate(a, sa)
		var na := (SIDES[sa][0] as Vector3).rotated(Vector3.UP, a["yaw"])
		var p1 := p + na * (OUT - 0.1) + Vector3(0, WIRE, 0)
		for sc: String in (SIDES.keys() if not c.is_empty() else [""]):
			if sc in used_c:
				continue
			var q := end
			var nc := Vector3.ZERO
			var q1 := end + Vector3(0, POST, 0)
			if sc != "":
				q = gate(c, sc)
				nc = (SIDES[sc][0] as Vector3).rotated(Vector3.UP, c["yaw"])
				q1 = q + nc * (OUT - 0.1) + Vector3(0, WIRE, 0)
			var d := q1 - p1
			var f := Vector3(d.x, 0, d.z).normalized()
			var turn := f.dot(na) if sc == "" else minf(f.dot(na), -f.dot(nc))
			if turn < 0.3 or d.length() + (1.0 - turn) * 6.0 >= least:
				continue
			least = d.length() + (1.0 - turn) * 6.0
			var pts := PackedVector3Array()
			var n := maxi(4, ceili(d.length() / 2.2))
			for i in n + 1:
				var k := i / float(n)
				pts.append(p1.lerp(q1, k) - Vector3(0, 4.0 * k * (1.0 - k) * minf(1.1, d.length() * 0.016), 0))
			best = {"sides": [sa, sc], "wire": pts, "ends": [[p + na * 0.5, p - na * 0.8], [q + nc * 0.5, q - nc * 0.8] if sc != "" else [end - f * 1.1, end - f * 1.1]]}
	return best


static func wire_long(wire: PackedVector3Array) -> float:
	var l := 0.0
	for i in wire.size() - 1:
		l += wire[i].distance_to(wire[i + 1])
	return l


## The point this many metres along a wire.
static func along(wire: PackedVector3Array, s: float) -> Vector3:
	for i in wire.size() - 1:
		var l := wire[i].distance_to(wire[i + 1])
		if s <= l:
			return wire[i].lerp(wire[i + 1], maxf(s, 0.0) / l)
		s -= l
	return wire[wire.size() - 1]


## The little motor that runs along the wire, with a bar to hang from. It hangs from (0, 0, 0), the wire along z.
static func trolley(k: Kit, at: Vector3, bs: Basis) -> void:
	k.b.push_at(at, bs)
	k.mat(Color(0.5, 0.1, 0.06), "metal", 0.55, 0.5)
	k.b.bbox(Vector3(0.0, -0.16, 0), Vector3(0.16, 0.2, 0.3), 0.03)
	k.b.raw(Color(0.12, 0.12, 0.12), 0.5, 0.7)
	for z: float in [-0.1, 0.1]:
		k.b.cyl(Vector3(-0.03, 0.03, z), Vector3(0.03, 0.03, z), 0.065, 10)
	k.b.cyl(Vector3(0.08, -0.13, 0.08), Vector3(0.19, -0.13, 0.08), 0.03, 7)          # its exhaust
	k.b.cyl(Vector3(0, -0.24, 0), Vector3(0, -0.4, 0), 0.02, 6)
	k.b.raw(Color(0.33, 0.24, 0.15), 0.95)
	k.b.cyl(Vector3(-0.3, -0.41, 0), Vector3(0.3, -0.41, 0), 0.025, 8)
	k.b.pop()


static func trolley_node() -> Node3D:
	var root := Node3D.new()
	var k := Kit.new(root, "Trolley")
	k.b.dirt = 0.0
	trolley(k, Vector3.ZERO, Basis.IDENTITY)
	k.done(false)
	k.body.queue_free()
	return root


## The wire, a platform at each tree house it goes to, and a post if it comes down to the ground. way: from zip_way.
static func zip(way: Dictionary, at: Vector3, solid := true) -> Node3D:
	var root := Node3D.new()
	root.name = "Zip"
	var k := Kit.new(root, "Walls")
	k.b.dirt = 0.0
	var wire: PackedVector3Array = way["wire"]
	k.b.raw(Color(0.16, 0.16, 0.17), 0.45, 0.6)
	for i in wire.size() - 1:
		k.b.cyl(wire[i] - at, wire[i + 1] - at, 0.02, 5)
	for i in 2:
		var top := (wire[0] if i == 0 else wire[wire.size() - 1]) - at
		var next := (wire[1] if i == 0 else wire[wire.size() - 2]) - at
		var z := ((next - top) * Vector3(1, 0, 1)).normalized()
		var run := Basis(Vector3.UP.cross(z), Vector3.UP, z)
		trolley(k, top + (next - top).normalized() * 0.3, run)
		if way["sides"][i] == "":             # a post in the ground, held up by two others
			k.mat(LOGS, "siding", 0.95)
			var foot := top - Vector3(0, POST, 0)
			k.b.cyl(foot - Vector3(0, 0.5, 0), top + Vector3(0, 0.3, 0), 0.12, 9)
			k.collide(foot + Vector3(0, 1.3, 0), Vector3(0.22, 2.7, 0.22), run, false)
			for s: float in [-1.0, 1.0]:
				k.b.cyl(foot + run * Vector3(s * 0.75, -0.4, -0.95), foot + Vector3(0, 1.8, 0), 0.07, 7)
			k.b.raw(Color(0.3, 0.3, 0.29), 1.0)
			for j in 6:
				k.b.sphere(foot + Vector3(cos(j * 1.05), 0.02, sin(j * 1.05)) * Vector3(0.27, 1, 0.27), 0.13 + 0.03 * sin(j * 2.3), 6, 4)
			continue
		var ends: Array = way["ends"][i]
		var out := (((ends[0] as Vector3) - (ends[1] as Vector3)) * Vector3(1, 0, 1)).normalized()
		var bs := Basis(Vector3.UP.cross(out), Vector3.UP, out)
		var gate_ := (ends[0] as Vector3) - out * 0.5 - at
		k.mat(PLANK, "planks", 0.9)
		k.solid(gate_ + out * OUT * 0.5 - Vector3(0, 0.06, 0), Vector3(WALK * 2.0 + 0.2, 0.12, OUT + 0.1), bs)
		k.b.raw(LOGS, 0.95)
		for s: float in [-1.0, 1.0]:
			var u: Vector3 = bs.x * s * (WALK + 0.07)
			k.b.cyl(gate_ + u + out * OUT - Vector3(0, 0.15, 0), gate_ + u + out * OUT + Vector3(0, WIRE + 0.22, 0), 0.065, 8)
			k.b.cyl(gate_ + u + Vector3(0, 0.95, 0), gate_ + u + out * OUT + Vector3(0, 0.95, 0), 0.045, 7)
			k.b.cyl(gate_ + u - Vector3(0, 1.0, 0), gate_ + u + out * OUT - Vector3(0, 0.1, 0), 0.055, 6)          # holds the platform up
			k.collide(gate_ + u + out * OUT * 0.5 + Vector3(0, 0.5, 0), Vector3(0.06, 1.0, OUT), bs, false)
		k.b.cyl(gate_ + out * OUT - bs.x * 0.85 + Vector3(0, WIRE + 0.12, 0), gate_ + out * OUT + bs.x * 0.85 + Vector3(0, WIRE + 0.12, 0), 0.07, 8)
	k.done()
	if not solid:
		k.body.queue_free()
	return root


# ---------------------------------------------------------------- where is it, and are you in it?
static func local(b: Dictionary, p: Vector3) -> Vector3:
	return (p - (b["pos"] as Vector3)).rotated(Vector3.UP, -float(b["yaw"]))


static func world(b: Dictionary, p: Vector3) -> Vector3:
	return (b["pos"] as Vector3) + p.rotated(Vector3.UP, float(b["yaw"]))


## Is this point inside it, safe from Clockjaw?
static func inside(b: Dictionary, p: Vector3) -> bool:
	var l := local(b, p)
	match b["kind"]:
		"treehouse", "bigtree":
			var h: float = float(GD.BUILD[b["kind"]]["room"]) + 0.25
			return absf(l.x) < h and absf(l.z) < h and l.y > high(b) - 0.5 and l.y < high(b) + 3.2
		"hut", "house":
			var h: Vector2 = GD.BUILD[b["kind"]]["half"]
			return absf(l.x) < h.x + 0.1 and absf(l.z) < h.y + 0.1 and l.y > -0.6 and l.y < 3.4
		"bridge", "rbridge":
			var line: PackedVector3Array = b.get("line", PackedVector3Array())
			for i in line.size() - 1:
				var q := Geometry2D.get_closest_point_to_segment(Vector2(p.x, p.z), Vector2(line[i].x, line[i].z), Vector2(line[i + 1].x, line[i + 1].z))
				if q.distance_to(Vector2(p.x, p.z)) < WALK + 0.3 and p.y > minf(line[i].y, line[i + 1].y) - 0.6 and p.y < maxf(line[i].y, line[i + 1].y) + 2.6:
					return true
	return false
