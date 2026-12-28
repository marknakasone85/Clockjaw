extends "res://tests/base.gd"
## Is there anywhere you can't get out of? Drops a crowd of test people all over the forest (close together at the camps,
## cabins, wrecks, the mast, the elevator, the ring of stones and some huts, further apart everywhere else). Each one can do
## only what you can: walk, run, crouch and jump. Whoever's still within 5 m of where they landed after half a minute is trapped.
## tests/trapped.sh

const CROWD := 90
var _us := 0
var away := 5.0                   # this far from where you landed, and you're out (less in a cave: the rooms are small)
const Sites := preload("res://scripts/game/sites.gd")
const Airfield := preload("res://scripts/game/airfield.gd")

class Dummy extends CharacterBody3D:
	var from := Vector3.ZERO
	var where := ""
	var t := 0.0
	var head := 0.0
	var try_t := 0.0
	var mark := Vector3.ZERO
	var low := false
	var busy := false
	var fell := 0.0
	var shell := false                # put down inside a hollow rock, or half in its surface (so the game has to take them out)
	var sh: CapsuleShape3D

	func _init() -> void:
		collision_layer = 0
		collision_mask = 1 | 16
		floor_max_angle = deg_to_rad(52.0)
		floor_snap_length = 0.35
		var cs := CollisionShape3D.new()
		sh = CapsuleShape3D.new()
		sh.radius = 0.3
		sh.height = 1.75
		cs.shape = sh
		cs.position.y = 0.875
		add_child(cs)

	func drop(at: Vector3, w: String) -> void:
		global_position = at
		from = at
		where = w
		velocity = Vector3.ZERO
		t = 0.0
		try_t = 0.0
		fell = 0.0
		busy = true
		mark = at
		head = randf() * TAU
		stand()

	func stand() -> void:
		low = false
		sh.height = 1.75
		(get_child(0) as Node3D).position.y = 0.875

	func crouch() -> void:
		low = true
		sh.height = 1.1
		(get_child(0) as Node3D).position.y = 0.55


func run() -> void:
	seed(5)
	var w: Node3D = game.world
	put(spot(0, 30))
	var drops: Array = []                     # [where, what it is, height]
	var mouths: Array = w.caves.caves.map(func(c: Dictionary) -> Dictionary: return {"kind": "mouth", "name": c["name"], "pos": Vector2(c["door"].x + sin(c["yaw"]) * 2.4, c["door"].z + cos(c["yaw"]) * 2.4), "r": 8.0})
	mouths += [{"kind": "stones", "name": "The painted stones", "pos": Vector2(w.myst.stones.x, w.myst.stones.z), "r": 6.5}, {"kind": "ufo", "name": "What fell down", "pos": Vector2(w.myst.ufo.x, w.myst.ufo.z), "r": 5.5}]
	for p: Dictionary in w.places + mouths + [{"kind": "stones", "name": "The ring of stones", "pos": Vector2(w.hidden.x, w.hidden.z), "r": 6.0}, {"kind": "elevator", "name": "The elevator", "pos": Vector2(0, 0), "r": 5.0}]:
		var r := float(p["r"]) + 1.0
		var n := int(r / 0.8)
		for i in range(-n, n + 1):
			for j in range(-n, n + 1):
				var o := Vector2(i, j) * 0.8 + Vector2(randf_range(-0.3, 0.3), randf_range(-0.3, 0.3))
				if o.length() < r:
					drops.append([Vector2(p["pos"]) + o, p["name"], 0.4 if (i + j) % 2 == 0 else 5.5])
	if Settings.has_arg("mouth"):             # only the rocks round the caves' mouths, and closely
		drops = []
		for p: Dictionary in mouths.slice(0, 4):
			for i in range(-24, 25):
				for j in range(-24, 25):
					var o := Vector2(i, j) * 0.4 + Vector2(randf_range(-0.15, 0.15), randf_range(-0.15, 0.15))
					if o.length() < 9.6:
						drops.append([Vector2(p["pos"]) + o, p["name"], [0.1, 6.5, 0.9][posmod(i + 2 * j, 3)]])
		await _drop_them(drops, [], [])
		return
	printerr("AT the huts: %d ms" % Time.get_ticks_msec())
	# huts and houses, inside, on top and round about; on the steepest ground they're allowed on, too
	var made: Array = []
	for kind: String in ["hut", "house", "hut", "house", "hut", "hut"]:
		for i in 4000:
			var r := 18.0 + i * 0.03 if made.size() < 2 else randf_range(30.0, 200.0)
			var q := Vector3(cos(i * 0.7), 0, sin(i * 0.7)) * r
			var y := 0.4 if made.size() < 2 else randf() * TAU
			if game.cant_build(kind, q, y, -1) != "":
				continue
			q.y = game.hut_height(kind, q, y)
			if made.size() >= 2 and i < 3000:     # (a steep one, if there's one to be found)
				var h: Vector2 = GD.BUILD[kind]["half"]
				var front := q + Vector3(0, 0, h.y + 2.4).rotated(Vector3.UP, y)
				if q.y - float(w.ground(front.x, front.z)) < 0.9:
					continue
			var id: int = game.add_build(kind, q, y, -1)
			made.append(id)
			for a in range(-6, 7):
				for b in range(-6, 7):
					var o := Vector3(a * 0.7, 0, b * 0.7).rotated(Vector3.UP, y)
					drops.append([Vector2(q.x + o.x, q.z + o.z), kind, 1.4 if (a + b) % 2 == 0 else 6.0])
			break
	printerr("AT the trees: %d ms" % Time.get_ticks_msec())
	var trees := 0
	for id in range(0, w.tree_pos.size(), 97):
		if w.holds(id) and trees < 3 and Vector2(w.tree_pos[id].x, w.tree_pos[id].z).length() < 200.0:
			trees += 1
			game.add_build("ladder", w.tree_pos[id], 0.7, id)
			game.add_build("treehouse", w.tree_pos[id], 0.7, id)
			for a in range(-4, 5):
				for b in range(-4, 5):
					drops.append([Vector2(w.tree_pos[id].x + a * 0.5, w.tree_pos[id].z + b * 0.5), "tree house", GD.TREE_FLOOR + (0.4 if (a + b) % 2 == 0 else 4.0)])
	# tree houses at every height, small and big, each with a zip line down to the ground: on its platform, in the house, round
	# the post, and letting go half way
	var zips := 0
	for id in range(5, w.tree_pos.size(), 61):
		if zips >= 8 or not w.holds(id) or Vector2(w.tree_pos[id].x, w.tree_pos[id].z).length() > 195.0 or Vector2(w.tree_pos[id].x, w.tree_pos[id].z).length() < 40.0 or not game.on_tree(id).is_empty():
			continue
		var kind := "bigtree" if zips % 2 == 0 else "treehouse"
		var high: float = [3.0, 3.0, 4.5, 6.4, 9.0, 14.0, 14.0, 5.0][zips]
		high = minf(high, w.highest(id))
		var yw := randf() * TAU
		if game.cant_build(kind, w.tree_pos[id], yw, id, high) != "":
			continue
		game.add_build("ladder", w.tree_pos[id], yw, id)
		var home: int = game.add_build(kind, w.tree_pos[id], yw, id, {}, [], high)
		for i in 40:
			var end: Vector3 = w.on_ground(w.tree_pos[id] + Vector3(randf_range(14.0, 45.0), 0, 0).rotated(Vector3.UP, randf() * TAU))
			var plan: Dictionary = game.plan_zip(home, 0, end)
			if plan["why"] != "":
				continue
			for t: int in plan["clear"]:
				w.fell(t, Vector3.ZERO)
			var l: PackedVector3Array = plan["wire"]
			game.add_build("zip", (l[0] + l[l.size() - 1]) * 0.5, 0.0, id, {}, [-1, plan["sides"][0], "", end])
			for k in 30:
				var q := Builds.along(l, Builds.wire_long(l) * k / 29.0)
				drops.append([Vector2(q.x, q.z) + Vector2.from_angle(randf() * TAU) * 0.2, "zip line", q.y - 2.0 - float(w.ground(q.x, q.z))])
			for a in range(-3, 4):
				for b in range(-3, 4):
					drops.append([Vector2(end.x + a * 0.3, end.z + b * 0.3), "zip post", 0.4])
			break
		var far := 7 if kind == "bigtree" else 5
		for a in range(-far, far + 1):
			for b in range(-far, far + 1):
				var q := Vector2(w.tree_pos[id].x + a * 0.5, w.tree_pos[id].z + b * 0.5)
				drops.append([q, "%s at %.1f m" % [kind, high], w.tree_pos[id].y - float(w.ground(q.x, q.y)) + high + (0.4 if (a + b) % 2 == 0 else 4.2)])
		zips += 1
	printerr("AT the trucks: %d ms" % Time.get_ticks_msec())
	# the trucks, on their wheels, their sides and their roofs, all of them at once
	for i in w.trucks.size():
		if w.trucks[i]["what"] == "crash":
			game.st["crash"][i] = {"s": 0, "day": 1}
		var q: Vector3 = w.trucks[i]["pos"]
		for a in range(-6, 7):
			for b in range(-6, 7):
				drops.append([Vector2(q.x + a * 0.6, q.z + b * 0.6), "truck (%s)" % w.trucks[i]["lie"], 0.4 if (a + b) % 2 == 0 else 3.0])
	# the airstrip: in and round the shed, the drums, the fuel tank and the truck (the plane's one of the places above)
	if not w.strip.is_empty():
		for a in 48:
			for b in 31:
				var q: Vector2 = Airfield.at(w.strip, 4.0 + a * 0.9 + randf_range(-0.3, 0.3), (9.0 + b * 0.9 + randf_range(-0.3, 0.3)) * float(w.strip["side"]))
				drops.append([q, "airstrip", 0.4 if (a + b) % 2 == 0 else 4.2])
	# the dead city (--city: only there): every street, shop, ruin and roof, the bus, the cars, the survivors' places
	if Settings.has_arg("city"):
		drops.clear()
		var city: Node3D = w.city
		for h: Dictionary in city.houses:
			if h["kind"] == "wall":
				continue
			var x: float = h["lo"].x - 1.0
			while x < h["hi"].x + 1.0:
				var z: float = h["lo"].y - 1.0
				while z < h["hi"].y + 1.0:
					var q := Vector2(x + 1600.0 + randf_range(-0.4, 0.4), z + randf_range(-0.4, 0.4))
					drops.append([q, h["kind"], 0.4 if h["kind"] in ["ruin", "rubble", "gas"] else float(h["h"]) + 0.4])
					if h["loft"] > 0.0:
						drops.append([q, "loft", float(h["loft"]) + 0.4])
					if h["front"] != "" and (city.middle(h, h["front"]) - (q - Vector2(1600, 0))).dot(city.out_of(h["front"])) < 5.9 and (city.middle(h, h["front"]) - (q - Vector2(1600, 0))).dot(city.out_of(h["front"])) > 0.0:
						drops.append([q, "shop " + h["name"], 0.4])
					z += 1.7
				x += 1.7
		var sx := -103.0
		while sx < 104.0:
			var sz := -118.0
			while sz < 119.0:
				var q := Vector2(sx + randf_range(-1, 1), sz + randf_range(-1, 1))
				if city.house_at(Vector3(q.x + 1600.0, 0, q.y), 0.4).is_empty():
					drops.append([q + Vector2(1600, 0), "street", 0.4])
				sz += 3.0
			sx += 3.0
		game.st["city"]["ring"] = [1, 1, 1, 1, 1, 1]
		for r: Vector3 in city.ring:
			for i in 9:
				drops.append([Vector2(r.x, r.z) + Vector2.from_angle(i * 0.7) * (0.4 + 0.1 * i), "barrel", 0.4])
	# down in the caves (--cave: only there): every metre and a half of floor, and from up high as well
	if Settings.has_arg("cave"):
		away = 2.6
		drops.clear()
		var c: Node3D = w.caves
		var cx := 1.0
		while cx < c.W - 1.0:
			var cz := 1.0
			while cz < c.D - 1.0:
				var q := Vector2(cx + randf_range(-0.5, 0.5), cz + randf_range(-0.5, 0.5))
				if c.inside(q) > 0.35 and not (q.x > 252.0 and c.floor_at(q) < c.WATER - 0.2 and q.y > 104.0):
					drops.append([Vector2(q.x + c.ORIGIN.x, q.y + c.ORIGIN.z), "cave", 0.4 if randf() < 0.8 else minf(3.5, maxf(0.4, c._of(c._h, q) - 2.6))])
				cz += 2.2
			cx += 2.2
		for i in range(0, c.rail.size(), 3):
			drops.append([Vector2(c.rail[i].x, c.rail[i].z), "rails", c.rail[i].y - c.floor_at(Vector2(c.rail[i].x - c.ORIGIN.x, c.rail[i].z - c.ORIGIN.z)) + 0.4])
		for e: Dictionary in c.things + c.pillars + c.ores:
			for i in 2:
				var q := Vector2(e["pos"].x, e["pos"].z) + Vector2.from_angle(randf() * TAU) * randf_range(0.0, 1.1)
				if c.inside(Vector2(q.x - c.ORIGIN.x, q.y - c.ORIGIN.z)) > 0.35 and not c.wet(Vector2(q.x - c.ORIGIN.x, q.y - c.ORIGIN.z)):
					drops.append([q, "a rock", randf_range(0.4, 2.6)])
	# the Fake Tunnel across the track: its sides are solid
	for road: Array in (w.roads.slice(0, 3) if not Settings.has_arg("city") and not Settings.has_arg("cave") else []):
		var m: Vector2 = (road[0] as Vector2).lerp(road[1], 0.5)
		if m.length() > 50.0 and absf(m.x) < 190.0 and absf(m.y) < 190.0:
			var way := ((road[1] as Vector2) - (road[0] as Vector2)).normalized()
			var f: Node3D = game.spawn_foe("worm", w.on_ground(Vector3(m.x, 0, m.y)))
			f.yaw = atan2(-way.x, -way.y)
			f.left = 9999.0
			for a in range(-5, 6):
				for b in range(-3, 22):
					var o := Vector3(a * 0.8, 0, b * 0.8).rotated(Vector3.UP, f.yaw)
					drops.append([Vector2(m.x + o.x, m.y + o.z), "worm", 0.4 if (a + b) % 2 == 0 else 6.5])
	printerr("AT the doors: %d drops, %d ms so far" % [drops.size(), Time.get_ticks_msec()])
	await wait(0.3)
	# can you get INTO every hut? Somebody walks straight at each door.
	var shut: Array = []
	for id: int in made:
		var b: Dictionary = game.builds[id]
		var d := Dummy.new()
		game.add_child(d)
		var h: Vector2 = GD.BUILD[b["kind"]]["half"]
		var door := 0.45 if b["kind"] == "hut" else 0.0
		var ok := false
		for way: float in [0.0, 0.5, -0.5]:
			var from := Builds.world(b, Vector3(door + way * 2.0, 0, h.y + 4.2))
			d.drop(Vector3(from.x, w.ground(from.x, from.z) + 0.1, from.z), "door")
			for i in 420:
				await get_tree().physics_frame
				var l := Builds.local(b, d.global_position)
				var to := Builds.world(b, Vector3(door, 0, h.y + 2.5 if l.z > h.y + 2.7 else 0.0))
				d.head = atan2(-(to.x - d.global_position.x), -(to.z - d.global_position.z))
				d.try_t = 0.0
				_move(d, 1.0 / 60.0)
				if Builds.inside(b, d.global_position) and l.z < h.y - 0.4 and l.y > 0.0:
					ok = true
					break
			if ok:
				break
		if not ok:
			shut.append([b["kind"], (b["pos"] as Vector3).snapped(Vector3.ONE * 0.1), snappedf(b["yaw"], 0.01), Builds.local(b, d.global_position).snapped(Vector3.ONE * 0.1)])
		d.queue_free()
	if not shut.is_empty():
		print("TRAP can't get into: %s" % [shut])
	if Settings.has_arg("trap"):              # (a real trap, to see that it's noticed: four walls with no door)
		var k = preload("res://scripts/game/kit.gd").new(game, "Trap", spot(60, 60, 0.0))
		for s: Array in [[Vector3(1.2, 1.5, 0), Vector3(0.2, 6, 2.6)], [Vector3(-1.2, 1.5, 0), Vector3(0.2, 6, 2.6)], [Vector3(0, 1.5, 1.2), Vector3(2.6, 6, 0.2)], [Vector3(0, 1.5, -1.2), Vector3(2.6, 6, 0.2)]]:
			k.collide(s[0], s[1])
		for i in 5:
			drops.append([Vector2(60 + 0.2 * i - 0.4, 60), "four walls", 0.5])
	for c: int in (game.cars if not Settings.has_arg("city") and not Settings.has_arg("cave") else {}):
		var q: Vector3 = game.cars[c].global_position
		for i in 16:
			drops.append([Vector2(q.x, q.z) + Vector2.from_angle(i * TAU / 16.0) * (0.6 + 0.35 * (i % 5)), "vehicle", 1.0])
	var step := float(Settings.arg("step", "7"))
	var x := -GD.EDGE + 1.0
	while x < GD.EDGE and not Settings.has_arg("city") and not Settings.has_arg("cave"):
		var z := -GD.EDGE + 1.0
		while z < GD.EDGE:
			drops.append([Vector2(clampf(x + randf_range(-3, 3), -GD.EDGE, GD.EDGE), clampf(z + randf_range(-3, 3), -GD.EDGE, GD.EDGE)), "forest", 0.4])
			z += step
		x += step
	await _drop_them(drops, made, shut)


## Drops them all, a crowd at a time, and says who can't get away.
func _drop_them(drops: Array, made: Array, shut: Array) -> void:
	var w: Node3D = game.world
	var rocks := 0
	drops = drops.filter(func(e: Array) -> bool: return not in_mouth(e[0]))          # (walk in there and you're in the cave)
	printerr("AT the crowd: %d ms so far" % Time.get_ticks_msec())
	await wait(0.5)
	var crowd: Array = []
	for i in CROWD:
		var d := Dummy.new()
		game.add_child(d)
		crowd.append(d)
	var all := drops.size()
	var bad: Array = []
	var slow := 0
	var said := 0
	while not drops.is_empty() or crowd.any(func(d: Dummy) -> bool: return d.busy):
		await get_tree().physics_frame
		said += 1
		if said % 1200 == 0:
			printerr("AT %d s: %d of %d still to go, %d to look at again (%d us a step)" % [said / 60, drops.size(), all, bad.size(), _us / (1200 * CROWD)])
			_us = 0
		for d: Dummy in crowd:
			if not d.busy:
				if drops.is_empty():
					continue
				var e: Array = drops.pop_back()
				d.drop(Vector3(e[0].x, w.ground(e[0].x, e[0].y) + float(e[2]), e[0].y), e[1])
				d.shell = w.caves.in_rock(d.global_position) or d.test_move(d.global_transform, Vector3.ZERO)
			var us := Time.get_ticks_usec()
			_move(d, 1.0 / 60.0)
			_us += Time.get_ticks_usec() - us
			if said == 1 or said == 30:
				printerr("AT step %d: %d us at %s" % [said, Time.get_ticks_usec() - us, d.global_position]) if d == crowd[0] else null
			var g: float = w.ground(d.global_position.x, d.global_position.z)
			if d.global_position.y < g - 1.0 and not Bunker.inside(d.global_position) and (absf(d.global_position.x) > 2.2 or absf(d.global_position.z) > 2.2):
				d.global_position.y = g + 0.2          # (the same rescue as player.gd)
				d.fell += 1.0
			if d.global_position.x < -800.0 and w.caves.inside(w.caves.local(d.global_position)) < -0.9:          # (this one as well)
				var free: Vector2i = w.caves.nearest_free(w.caves.local(d.global_position))
				d.global_position = w.caves.world(Vector2(free), 0.1) if free.x < 9000 else d.from + Vector3(0, 0.3, 0)
				d.velocity = Vector3.ZERO
				d.fell += 0.5
			if in_mouth(Vector2(d.global_position.x, d.global_position.z)):
				d.busy = false
				continue
			if (said + d.get_index()) % 30 == 0 and w.caves.in_rock(d.global_position):          # (and this: out of a hollow rock)
				if not d.shell:               # (nobody should get in by themselves, or be taken away from outside)
					print("TRAP walked into a rock at %s, dropped at %s" % [d.global_position.snapped(Vector3.ONE * 0.01), d.from.snapped(Vector3.ONE * 0.01)])
				d.shell = false
				d.global_position = game.free_spot(d.global_position, 0.42, 2.4, 18.0) + Vector3(0, 0.08, 0)
				d.velocity = Vector3.ZERO
				d.from = d.global_position
				d.t = 0.0
				d.fell += 1.0
				rocks += 1
			if Vector2(d.global_position.x - d.from.x, d.global_position.z - d.from.z).length() > away and d.is_on_floor():
				d.busy = false
				if d.t > 12.0:
					slow += 1
				if d.fell > 3.0:
					bad.append([d.where, d.from, d.global_position, "keeps falling through the ground"])
			elif d.t > 30.0:
				d.busy = false
				bad.append([d.where, d.from, d.global_position, "TRAPPED"])
	print("LOOK %d drops done, %d to look at again %s" % [all, bad.size(), bad.map(func(b: Array) -> String: return "%s %s" % [b[0], (b[2] as Vector3).snapped(Vector3.ONE * 0.1)]).slice(0, 12)])
	# the second look: ten more people where each of those was, with more time (a door can be hard to find in the dark)
	var real: Array = []
	for b: Array in bad:
		var at: Vector3 = b[2]
		for i in 10:
			crowd[i].drop(at + Vector3(0, 0.05, 0), b[0])
			crowd[i].head = i * TAU / 10.0
		var out := 0
		var t := 0.0
		while out == 0 and t < (75.0 if away > 3.0 else 25.0):
			await get_tree().physics_frame
			t += 1.0 / 60.0
			for i in 10:
				_move(crowd[i], 1.0 / 60.0)
				if Vector2(crowd[i].global_position.x - at.x, crowd[i].global_position.z - at.z).length() > away and crowd[i].is_on_floor():
					out += 1
		for i in 10:
			crowd[i].busy = false
		if out == 0:
			real.append(b)
	for b: Array in real.slice(0, 12):
		for id: int in game.builds:
			var l := Builds.local(game.builds[id], b[2])
			if absf(l.x) < 4.5 and absf(l.z) < 4.5:
				b[0] = "%s at %s (landed at %s)" % [game.builds[id]["kind"], l.snapped(Vector3.ONE * 0.05), Builds.local(game.builds[id], b[1]).snapped(Vector3.ONE * 0.05)]
		for f: Node3D in game.foes.values():
			var l: Vector3 = (b[2] - f.global_position).rotated(Vector3.UP, -f.yaw)
			if l.length() < 24.0:
				b[0] = "worm at %s, tree %.1f m away" % [l.snapped(Vector3.ONE * 0.05), (w.tree_pos[w.nearest_tree(b[2], 9.0)] - b[2]).length() if w.nearest_tree(b[2], 9.0) >= 0 else 99.0]
		print("TRAP %s: %s, dropped at %s, now %s" % [b[0], b[3], (b[1] as Vector3).snapped(Vector3.ONE * 0.1), (b[2] as Vector3).snapped(Vector3.ONE * 0.1)])
	print("FACT seed %s: %d dropped, %d real traps (%d needed a second look, %d took more than 12 s, %d taken out of a hollow rock), %d of %d doors work" % [Settings.arg("seed"), all, real.size(), bad.size(), slow, rocks, made.size() - shut.size(), made.size()])


## Far enough into a cave's mouth to be inside the cave (cave_life._doors)?
func in_mouth(p: Vector2) -> bool:
	for c: Dictionary in game.world.caves.caves:
		if Vector2(c["door"].x, c["door"].z).distance_to(p) < 6.5:
			var l: Vector3 = (Vector3(p.x, 0, p.y) - Vector3(c["door"].x, 0, c["door"].z)).rotated(Vector3.UP, -c["yaw"])
			var k := 1.3 if c["i"] == 3 else 1.0
			if l.z > 1.15 * k and l.z < 4.0 * k and absf(l.x) < 1.6 * k:
				return true
	return false


## Somebody trying to get away from here: any way, and another way if that doesn't work, jumping and crouching too.
func _move(d: Dummy, delta: float) -> void:
	d.t += delta
	d.try_t += delta
	if d.try_t > 0.8:
		if d.global_position.distance_to(d.mark) < 0.7:
			d.head = randf() * TAU
			if d.low:
				d.stand()
				if d.test_move(d.global_transform, Vector3.ZERO):          # (there's a roof on their head)
					d.crouch()
			elif randf() < 0.25:
				d.crouch()
		d.mark = d.global_position
		d.try_t = 0.0
	var speed := 1.6 if d.low else 6.3
	d.velocity.x = lerpf(d.velocity.x, -sin(d.head) * speed, 0.2 if d.is_on_floor() else 0.04)
	d.velocity.z = lerpf(d.velocity.z, -cos(d.head) * speed, 0.2 if d.is_on_floor() else 0.04)
	if d.is_on_floor():
		d.velocity.y = 4.8 if d.is_on_wall() and not d.low and randf() < 0.2 else 0.0
	else:
		d.velocity.y -= 14.0 * delta
	d.move_and_slide()
