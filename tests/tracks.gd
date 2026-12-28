extends "res://tests/base.gd"
## Footprints, tire tracks, the loads they lead to, and the drivers who've crashed.

const Prints := preload("res://scripts/game/prints.gd")

## Does something this wide (half) fit along this line?
func clear(line: PackedVector3Array, wide: float) -> float:
	var least := 99.0
	for at: Vector3 in line:
		for id: int in game.world.trees_near(at, 3.0):
			least = minf(least, Vector2(game.world.tree_pos[id].x - at.x, game.world.tree_pos[id].z - at.z).length() - float(game.world.trunk(id)) - wide)
	return least


func run() -> void:
	seed(int(Settings.arg("seed")))
	Profile.data["book"] = {}
	var me: Node3D = game.me
	var v: Dictionary = game.my()
	var w: Node3D = game.world
	var pr: Node3D = game.prints
	# where they are
	var loads: Array = range(w.trucks.size()).filter(func(i: int) -> bool: return w.trucks[i]["what"] == "load")
	var crashes: Array = range(w.trucks.size()).filter(func(i: int) -> bool: return w.trucks[i]["what"] == "crash")
	check("three trucks (one at the airstrip) and a motorbike with something in them, and places to crash", loads.size() == 4 and crashes.size() >= 5, [loads.size(), crashes.size()])
	var bad_: Array = []
	for i in w.trucks.size():
		var e: Dictionary = w.trucks[i]
		var l: PackedVector3Array = e["trail"]
		if w.road_gap(Vector2(l[0].x, l[0].z)) > 1.5 or Prints.long(l) < 18.0:
			bad_.append([i, "doesn't start at the road", w.road_gap(Vector2(l[0].x, l[0].z)), Prints.long(l)])
		if clear(l, 0.35 if e["kind"] == "bike" else 0.8) < 0.0:
			bad_.append([i, "goes through a tree", clear(l, 0.8)])
		if e["what"] == "crash" and (e["driver"] == Vector3.INF or absf((e["driver"] as Vector3).y - w.ground(e["driver"].x, e["driver"].z)) > 0.1):
			bad_.append([i, "no driver"])
	check("every trail starts at the road and goes between the trees", bad_.is_empty(), bad_)
	var again: Array = Prints.plan(w, int(Settings.arg("seed")))
	check("the same forest has them in the same places", again.size() == w.trucks.size() and range(again.size()).all(func(i: int) -> bool: return again[i]["pos"] == w.trucks[i]["pos"] and again[i]["driver"] == w.trucks[i]["driver"]))
	check("one crash to begin with, and not far away", game.st["crash"].size() == 1 and (w.trucks[game.st["crash"].keys()[0]]["pos"] as Vector3).length() < 125.0, game.st["crash"])
	# along the tracks to a load
	var i0: int = loads[0]
	var e0: Dictionary = w.trucks[i0]
	var line: PackedVector3Array = e0["trail"]
	put(w.on_ground(line[6]) + Vector3(0, 0.1, 0))
	await wait(1.0)
	check("you notice them", pr.near_trail == i0 and pr.seen.has(i0), pr.near_trail)
	var say: Array = game.hud._advice(v, me)
	check("and the screen says to follow them, the right way", str(say[0]).contains("TIRE") and (say[3] as Vector3).distance_to(e0["pos"]) < line[6].distance_to(e0["pos"]), say)
	for k in range(6, line.size(), 6):          # (walk along them)
		put(w.on_ground(line[k]) + Vector3(0, 0.1, 0))
		await wait(0.07)
	var back: Vector3 = e0["pos"] + Vector3(0, 0, 3.6).rotated(Vector3.UP, e0["yaw"])
	put(w.on_ground(back) + Vector3(0, 0.1, 0))
	await wait(0.8)
	look_at((e0["pos"] as Vector3) + Vector3(0, 1.0, 1.5).rotated(Vector3.UP, e0["yaw"]))
	await wait(0.1)
	check("E takes the scrap", me.target.get("kind", "") == "load", me.target)
	await press("use")
	check("a good pile of it", v["pack"]["scrap"] == 30 and i0 in game.st["loads"], v["pack"]["scrap"])
	await wait(0.6)
	check("only once", me.target.get("kind", "") != "load" and pr.near_trail != i0)
	# somebody who's hurt
	var c: int = game.st["crash"].keys()[0]
	var ec: Dictionary = w.trucks[c]
	var seat: Vector3 = ec["driver"]
	var front := Vector3(-sin(ec["dyaw"]), 0, -cos(ec["dyaw"]))
	put(w.on_ground(seat + front * 1.9) + Vector3(0, 0.1, 0))
	await wait(0.7)
	check("the driver's sitting there", pr.drivers.has(c) and pr.drivers[c][0].visible and pr.drivers[c][0]._sit > 0.9, pr.drivers.get(c))
	say = game.hud._advice(v, me)
	check("the screen says what they need", str(say[0]).contains("HURT"), say)
	look_at(seat + Vector3(0, 0.6, 0) + front * 0.25)
	v["pack"]["medikit"] = 0
	await wait(0.1)
	check("not without a medikit", me.target.get("kind", "") == "driver" and me.target["long"] == "" and str(me.target["text"]).contains("medikit"), me.target)
	game.do("driver", c)
	check("(really)", int(game.st["crash"][c]["s"]) == 0)
	v["pack"]["medikit"] = 1
	v["pack"]["scrap"] = 0
	await wait(0.1)
	Input.action_press("use")
	await wait(3.0)
	Input.action_release("use")
	check("hold E: you've helped", int(game.st["crash"][c]["s"]) == 1 and game.st["helped"] == 1, game.st["crash"])
	var gave: Array = [v["pack"]["scrap"], v["pack"]["medikit"]]
	check("and you get 15 scrap or a medikit", gave == [15, 0] or gave == [0, 1], gave)
	put(w.on_ground(seat + front * 1.9 + front.cross(Vector3.UP) * 3.0) + Vector3(0, 0.1, 0))
	await wait(6.0)
	var who: Array = pr.drivers[c]
	check("the driver gets up and walks off", float(who[2]) > 5.0 and who[0]._sit < 0.05, [who[2], who[0]._sit])
	var mine := 0
	for f: Variant in pr._who:
		if f != null and f[0] == "driver":
			mine += 1
	check("leaving footprints", mine >= 5, mine)
	who[2] = Prints.long(who[1]) - 6.0
	var t: float = await until(func() -> bool: return int(game.st["crash"][c]["s"]) == 2, 9.0)
	await wait(0.2)
	check("as far as the elevator", t >= 0.0 and not pr.drivers.has(c), t)
	# every driver can be got to, and helped
	var no_: Array = []
	var had: Dictionary = game.st["crash"].duplicate(true)
	for i: int in crashes:
		game.st["crash"][i] = {"s": 0, "day": 1}
	await wait(0.3)
	v["pack"]["medikit"] = 1
	for i: int in crashes:
		var e: Dictionary = w.trucks[i]
		var f := Vector3(-sin(e["dyaw"]), 0, -cos(e["dyaw"]))
		var ok := 0
		for turn: float in [-0.7, 0.0, 0.7]:
			put(w.on_ground((e["driver"] as Vector3) + f.rotated(Vector3.UP, turn) * 1.8) + Vector3(0, 0.12, 0))
			await wait(0.25)
			look_at((e["driver"] as Vector3) + Vector3(0, 0.6, 0))
			await wait(0.1)
			if me.target.get("kind", "") == "driver" and not me.test_move(me.global_transform, Vector3(0, 0.05, 0)):
				ok += 1
		var q := PhysicsPointQueryParameters3D.new()          # (and isn't sitting inside the truck)
		q.position = (e["driver"] as Vector3) + Vector3(0, 0.55, 0)
		q.collision_mask = 1
		if ok < 2 or not me.get_world_3d().direct_space_state.intersect_point(q, 1).is_empty():
			no_.append([i, e["lie"], ok, "by the truck" if (e["steps"] as PackedVector3Array).is_empty() else "by a tree"])
	check("every driver can be reached", no_.is_empty(), no_)
	game.st["crash"] = had
	await wait(0.2)
	# both rewards turn up
	var got := {}
	for k in 40:
		game.st["crash"][c] = {"s": 0, "day": 1}
		v["pack"]["medikit"] = 1
		v["pack"]["scrap"] = 0
		put(w.on_ground(seat + front * 1.9))
		game.do("driver", c)
		got["scrap" if v["pack"]["scrap"] == 15 else ("medikit" if v["pack"]["medikit"] == 1 else "?")] = true
	check("it's a surprise which", got.has("scrap") and got.has("medikit") and not got.has("?"), got)
	game.st["crash"][c] = {"s": 2, "day": 1}
	# another crash, some days later
	put(spot(0, 9))
	game.st["hour"] = 5.99
	await wait(0.4)
	check("no new one the very next day", game.st["crash"].size() == 1, game.st["crash"])
	game.st["hour"] = 5.99
	await wait(0.4)
	check("but there is after two", game.st["crash"].size() == 2 and game.st["crash"].values().any(func(x: Dictionary) -> bool: return x["s"] == 0), game.st["crash"])
	for k in 14:
		for x: Dictionary in game.st["crash"].values():
			x["s"] = 2
			x["day"] = int(x["day"]) - 2
		game.st["hour"] = 5.99
		await wait(0.2)
	check("and so on, for as long as you last", game.st["crash"].values().any(func(x: Dictionary) -> bool: return x["s"] == 0) and game.st["crash"].size() <= crashes.size(), game.st["crash"])
	await wait(0.2)
	check("a truck for each", game.st["crash"].keys().all(func(i: int) -> bool: return pr.trucks.has(i)))
	check("nothing gets built on top of one", game.cant_build("hut", w.trucks[loads[2]]["pos"], 0.0, -1) != "", game.cant_build("hut", w.trucks[loads[2]]["pos"], 0.0, -1))
	# whose feet
	var n: int = pr._next[0]
	put(spot(0, 60))
	await wait(0.4)
	Input.action_press("forward")
	for k in 6:                                 # (another way if there's a tree)
		me.yaw = 1.2 + k * 1.1
		await wait(1.0)
	Input.action_release("forward")
	check("you leave footprints", pr._next[0] - n >= 8, pr._next[0] - n)
	var at: Vector3 = w.on_ground(me.global_position + Vector3(14, 0, 0))
	var stag: Node3D = game.spawn_foe("bonehowl", at + Vector3(0, 0.1, 0))
	await wait(6.0)
	var claws: Array = pr._who.filter(func(f: Variant) -> bool: return f != null and f[0] == "bonehowl")
	check("so do creatures, each their own", claws.size() >= 4 and int(claws[0][3]) == Prints.SHAPES["bonehowl"][0], claws.size())
	game.remove_foe(stag)
	await wait(6.5)
	if not claws.is_empty():
		put(claws[claws.size() - 1][1] + Vector3(0.5, 0.2, 0))
		await wait(0.9)
		check("and you notice them, but not whose they are", pr._told.has("bonehowl") and str(game.hud._note[0]).contains("claws"), game.hud._note)
	var s: Node3D = game.spawn_foe("clockjaw", w.on_ground(Vector3(60, 0, 80)))
	s.goal = w.on_ground(Vector3(100, 0, 80))
	s.wait = 0.0
	await wait(8.0)
	check("Clockjaw leaves two different ones", [6, 7].all(func(k: int) -> bool: return pr._who.any(func(f: Variant) -> bool: return f != null and int(f[3]) == k)))
	game.remove_foe(s)
	# saved
	game._save()
	var d: Dictionary = Profile.read_save()
	check("it's all in the save", d["st"]["loads"].has(i0) and d["st"]["crash"].size() == game.st["crash"].size() and d["st"]["helped"] == game.st["helped"])
	print("FACT trails: %s" % [w.trucks.map(func(e: Dictionary) -> String: return "%s %s %dm%s" % [e["what"], e["kind"], int(Prints.long(e["trail"])), "" if (e["steps"] as PackedVector3Array).is_empty() else " +%dm on foot" % int(Prints.long(e["steps"]))])])
