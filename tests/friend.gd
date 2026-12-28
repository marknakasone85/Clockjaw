extends "res://tests/base.gd"
## Two players, the friend's side: everything here goes over the network.

func run() -> void:
	Profile.data["book"] = {}
	var me: Node3D = game.me
	check("you're in, and you see the host", await until(func() -> bool: return game.people_nodes.size() == 2 and game.vit.size() == 2, 10.0) >= 0.0)
	check("the same time of day", absf(game.st["hour"] - 12.0) < 1.0, game.st["hour"])
	check("the wood gets to you", await until(func() -> bool: return game.my()["pack"]["wood"] == 30, 5.0) >= 0.0, game.my()["pack"])
	# chop
	var tree := -1
	for id: int in game.world.trees_near(Vector3(0, 0, 40), 50.0):
		if game.world.holds(id) and game.world.trees_near(game.world.tree_pos[id], 3.4).size() == 1 and game.world.tree_pos[id].length() > 18.0:
			tree = id
			break
	var at: Vector3 = game.world.tree_pos[tree]
	put(spot(at.x, at.z + 1.7))
	await wait(0.6)
	look_at(at + Vector3(0, 1.3, 0))
	me.take("axe")
	await wait(0.3)
	Input.action_press("fire")
	check("the tree falls on your computer too", await until(func() -> bool: return game.world.cut.has(tree), 12.0) >= 0.0)
	Input.action_release("fire")
	# a ladder and a tree house on the next one
	var next := -1
	for id: int in game.world.trees_near(at, 40.0):
		if id != tree and game.world.holds(id) and game.world.trees_near(game.world.tree_pos[id], 3.0).size() == 1 and game.world.tree_pos[id].length() > 18.0:
			next = id
			break
	at = game.world.tree_pos[next]
	put(spot(at.x, at.z + 2.6))
	me.yaw = 0.0
	Input.action_press("forward")
	await wait(0.3)
	Input.action_release("forward")
	await wait(0.4)
	look_at(at + Vector3(0, 1.4, 0))
	await press("build")
	await press("slot1")
	await wait(0.2)
	await press("fire")
	check("your ladder's up", await until(func() -> bool: return game.on_tree(next).has("ladder"), 4.0) >= 0.0, me.build_why)
	await wait(0.6)
	await press("fire")
	check("and the tree house", await until(func() -> bool: return game.on_tree(next).has("treehouse"), 4.0) >= 0.0, me.build_why)
	check("you see Clockjaw", await until(func() -> bool: return game.foes.size() == 1, 8.0) >= 0.0)
	me.yaw = PI
	Input.action_press("sprint")
	Input.action_press("forward")
	var m: float = await until(func() -> bool: return game.foes.values().any(func(f: Node) -> bool: return f.mode == Clockjaw.CHASE), 8.0)
	Input.action_release("sprint")
	Input.action_release("forward")
	check("and it chases you when you run", m >= 0.0)
	check("the host goes down", await until(func() -> bool: return game.vit[1]["dead"], 12.0) >= 0.0)
	await wait(0.6)
	put(game.people_nodes[1].global_position + Vector3(-1.2, 0.1, 0))
	await wait(0.5)
	look_at(game.people_nodes[1].global_position + Vector3(0, 0.3, 0))
	await wait(0.2)
	check("E says revive", me.target.get("kind", "") == "revive", me.target)
	Input.action_press("use")
	var up: float = await until(func() -> bool: return not game.vit[1]["dead"], 8.0)
	Input.action_release("use")
	check("hold E and they're back up", up > 2.0, "%.1f s" % up)
	# the bike
	put(game.cars[2].global_transform * Vector3(-1.2, 0.3, 0))
	await wait(0.5)
	game.do("ride", 2)
	check("on the bike", await until(func() -> bool: return me.riding == 2, 4.0) >= 0.0)
	Input.action_press("forward")
	await wait(1.5)
	Input.action_release("forward")
	Input.action_press("back")
	await until(func() -> bool: return absf(game.cars[2].speed) < 0.6, 3.0)
	Input.action_release("back")
	game.do("leave")
	check("off the bike", await until(func() -> bool: return me.riding == 0, 4.0) >= 0.0)
	# the bunker
	put(Vector3(0, 0.15, 0.4))
	await wait(0.5)
	game.do("lift")
	await until(func() -> bool: return game.lift >= 0.999, 10.0)
	await wait(0.3)
	check("the elevator takes you down", absf(me.global_position.y + 13.9) < 0.4, me.global_position.y)
	put(Vector3(0, -13.8, 5.6))
	await wait(0.5)
	game.do("buy", 0)
	check("you get the harpoon gun", await until(func() -> bool: return "harpoon" in game.my()["guns"], 4.0) >= 0.0)
	game.do("upgrade", "rope")
	check("your upgrade arrives", await until(func() -> bool: return game.up(me.id, "rope") == 1, 4.0) >= 0.0, game.my()["ups"])
	game.do("mark", spot(50, 50, 0.0))
	put(spot(0, 24))
	await wait(0.6)
	me.take("harpoon")
	await wait(0.4)
	look_at(spot(14, 24, 0.0))
	await press("fire")
	check("the rope goes out", not me.hook.is_empty(), me.hook)
	await wait(1.0)
	await press("box")
	var kinds := {}
	var t2: float = await until(func() -> bool:
		kinds.clear()
		for f: Node3D in game.foes.values():
			kinds[f.kind] = f.get("model") != null
		return kinds.size() == GD.BEASTS.size(), 12.0)
	check("you see every kind of creature the host does", t2 >= 0.0 and kinds.values().all(func(x: bool) -> bool: return x), kinds)
	var zip := [0]
	check("a tall tree house with a zip line turns up", await until(func() -> bool:
		for id: int in game.builds:
			if game.builds[id].has("wire"):
				zip[0] = id
		return zip[0] != 0, 10.0) >= 0.0)
	var home: int = game.house_on(game.builds[zip[0]]["tree"])
	check("as high as the host built it", absf(Builds.high(game.builds[home]) - 11.0) < 0.01 and absf(Builds.high(game.builds[game.on_tree(game.builds[zip[0]]["tree"])["ladder"]]) - 11.0) < 0.01, Builds.high(game.builds[home]))
	put((game.builds[zip[0]]["ends"][0][0] as Vector3) + Vector3(0, 0.1, 0))
	await wait(0.6)
	me.start_zip(zip[0], 0)
	check("you ride it down", await until(func() -> bool: return me.zip.is_empty(), 14.0) >= 1.0)
	await wait(2.5)                           # (the host wants to see you arrive)
	var c: int = game.st["crash"].keys()[0]
	var e: Dictionary = game.world.trucks[c]
	check("there's been a crash", int(game.st["crash"][c]["s"]) == 0 and game.prints.trucks.has(c), game.st["crash"])
	put(game.world.on_ground((e["driver"] as Vector3) + Vector3(-sin(e["dyaw"]), 0, -cos(e["dyaw"])) * 1.8) + Vector3(0, 0.1, 0))
	await until(func() -> bool: return game.my()["pack"]["medikit"] == 1, 10.0)
	await wait(0.8)
	look_at((e["driver"] as Vector3) + Vector3(0, 0.6, 0))
	await wait(0.3)
	Input.action_press("use")
	check("you help the driver", await until(func() -> bool: return int(game.st["crash"][c]["s"]) == 1, 6.0) >= 0.0, me.target)
	Input.action_release("use")
	check("and see them walk away", await until(func() -> bool: return float(game.prints.drivers[c][2]) > 1.0, 6.0) >= 0.0)
	await wait(2.8)
	print("FRIEND %s" % summary())
	game.hud.book.open()
	check("your book opens, and the forest goes on", game.hud.book.visible and not get_tree().paused)
	check("you see how you died", await until(func() -> bool: return game.death != null and game.death.kind == "stag" and game.death.cam.current, 5.0) >= 0.0)
	check("everybody's down: it's over here too", await until(func() -> bool: return game.st["over"], 16.0) >= 0.0)
	check("and the scene's finished", game.death == null and game.me.cam.current)
	await wait(0.5)
	check("and the screen says so", game.hud.panel_kind == "over" and not game.hud.book.visible)
	var b: Dictionary = Profile.data["book"]
	check("what the others beat goes in your book too", int(b.get("crawler", {}).get("beat", 0)) == 1, b.get("crawler"))
	check("and what got you", int(b.get("stag", {}).get("down", 0)) == 1, b.get("stag"))
	check("but not what got them", b.values().filter(func(x: Dictionary) -> bool: return int(x["down"]) > 0).size() == 1, b.keys())
