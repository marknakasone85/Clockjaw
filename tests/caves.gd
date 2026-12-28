extends "res://tests/cavebase.gd"
## The caves: in and out of them, every place you can reach, digging, selling, and nothing from the forest gets at you there.


func run() -> void:
	begin()
	var me: Node3D = game.me
	var v: Dictionary = game.my()
	check("four caves", caves.caves.size() == 4 and caves.caves.all(func(c: Dictionary) -> bool: return not c.is_empty()))
	for c: Dictionary in caves.caves:
		var d: Vector3 = c["door"]
		print("      %s at %s, %d m from the elevator, %d m from the track" % [c["name"], d.snapped(Vector3.ONE), d.length(), game.world.road_gap(Vector2(d.x, d.z))])
	check("the mine's far out", caves.caves[3]["door"].length() > 135.0)
	# in and out of each, on foot
	for i in 4:
		var c: Dictionary = caves.caves[i]
		var out := Vector3(-sin(c["yaw"]), 0, -cos(c["yaw"]))
		put(game.world.on_ground(c["door"] + out * 5.5) + Vector3(0, 0.1, 0))
		me.yaw = wrapf(c["yaw"] + PI, -PI, PI)
		me.pitch = 0.0
		await wait(1.1)
		Input.action_press("forward")
		var t: float = await until(func() -> bool: return Caves.here(me.global_position), 9.0)
		check("you can walk into %s" % c["name"], t >= 0.0, [t, me.global_position])
		await wait(1.5)
		Input.action_release("forward")
		check("... and on, into the dark", Caves.here(me.global_position) and Caves.local(me.global_position).x > c["e"].x + 1.0 and me.is_on_floor(), Caves.local(me.global_position) - c["e"])
		check("... it's been found", game.st["deep"]["found"].has(i))
		me.yaw = PI * 0.5
		Input.action_press("forward")
		t = await until(func() -> bool: return not Caves.here(me.global_position), 9.0)
		await wait(0.6)
		Input.action_release("forward")
		check("... and out again", t >= 0.0 and me.global_position.distance_to(c["door"]) < 9.0, [t, me.global_position - c["door"]])
	# everything in them can be reached on foot (or by boat)
	for i in 4:
		var c: Dictionary = caves.caves[i]
		var from := Vector2(caves.nearest_free(c["e"] + c["way"] * 2.0))
		var bad: Array = []
		for s: Vector2 in c["spots"]:
			if caves.way(from, s).is_empty() or caves.way(from, s)[-1].distance_to(s) > 7.0:
				bad.append(s)
		for o: int in c["ores"]:
			var p := Caves.local(caves.ores[o]["pos"])
			var w := caves.way(from, p)
			if (w.is_empty() or w[-1].distance_to(p) > 3.2) and p.distance_to(Caves.local(caves.island)) > 14.0 and p.distance_to(Caves.local(caves.hall)) > 30.0:
				bad.append(caves.ores[o]["what"])
		check("%s: you can get to everything" % c["name"], bad.is_empty(), bad)
		print("      %d rocks with ore: %s" % [c["ores"].size(), c["ores"].map(func(o: int) -> String: return caves.ores[o]["what"][0] + ("!" if caves.ores[o]["stone"] else ""))])
	# digging
	inside(caves.caves[0]["e"] + Vector2(3, 0))
	await wait(0.3)
	clear_foes()
	var first: int = caves.caves[0]["ores"][0]
	check("E on a rock says you need a pickaxe", await at_it("ore", first, caves.ores[first]["pos"] + Vector3(0, 0.35, 0)) and str(me.target["text"]).contains("pickaxe"), me.target)
	v["guns"].append("pick")
	v["pack"]["scrap"] = 0
	var n := await dig(first)
	check("a few hits and it's empty", n > 0 and deep.pieces(v) == GD.ORES[caves.ores[first]["what"]]["gives"], [n, v["ore"]])
	check("the rock's gone", caves.look.ore_nodes[first] == null)
	var all := 0
	for o: int in caves.caves[0]["ores"].slice(1, 4):
		all += int(await dig(o) > 0)
	check("and the next ones", all == 3, [all, v["ore"]])
	# selling
	var worth: int = deep.worth(v)
	put(Bunker.SHOP + Vector3(0, -1.0, -2.2))
	game.do("sellore")
	await wait(0.2)
	check("the man in the mask buys it", v["pack"]["scrap"] == worth and deep.pieces(v) == 0 and worth > 8, [worth, v["pack"]["scrap"]])
	# a full bag
	inside(caves.caves[0]["e"] + Vector2(3, 0))
	v["ore"] = {"copper": 16}
	var o4: int = caves.caves[0]["ores"][4]
	await at_it("ore", o4, caves.ores[o4]["pos"] + Vector3(0, 0.35, 0))
	game.do("mine", o4)
	await wait(0.2)
	check("a full bag: nothing's lost", not deep.gone(o4) and deep.pieces(v) == 16)
	v["ore"] = {}
	# nothing in the forest knows you're here
	var s: Node3D = game.spawn_foe("clockjaw", game.world.on_ground(caves.caves[0]["door"] + Vector3(60, 0, 0)))
	for i in 10:
		game.noise("run", me.global_position, me.id)
	check("Clockjaw can't hear you run down here", s.mode == 0, s.mode)
	s.global_position = game.world.on_ground(caves.caves[0]["door"] + Vector3(12, 0, 0))
	game.noise("mine", me.global_position, me.id)
	check("but close to the mouth he can hear a pickaxe", s.mode != 0, s.mode)
	clear_foes()
	check("no building down here", game.cant_build("hut", me.global_position, 0.0, -1) != "" and game.cant_build("hut", caves.caves[0]["door"], 0.0, -1) != "")
	# new ore in the morning, and saving
	game.do("cave", 0)
	var had: int = game.st["deep"]["ore"].size()
	put(spot(10, 20))
	await wait(16.0)
	for i in 8:
		deep.morning()
	check("there's new ore after a while", game.st["deep"]["ore"].size() < had, [had, game.st["deep"]["ore"].size()])
	game._save()
	var d := Profile.read_save()
	check("the caves are in the save", d["st"]["deep"]["found"].size() == 4 and d.has("avoid"))
	await get_tree().process_frame
