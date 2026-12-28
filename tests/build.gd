extends "res://tests/base.gd"
## Building by hand: a ladder, climbing it, a tree house, a hut, the chest and the bed.

func run() -> void:
	var me: Node3D = game.me
	var v: Dictionary = game.my()
	v["pack"]["wood"] = 40
	var tree := -1
	for id: int in game.world.trees_near(Vector3(0, 0, 45), 60.0):
		var q: Vector3 = game.world.tree_pos[id]
		if game.world.holds(id) and game.world.trees_near(q, 3.6).size() == 1 and q.length() > 20.0 and game.world.slope(q.x, q.z).y > 0.985:
			tree = id
			break
	var at: Vector3 = game.world.tree_pos[tree]
	put(spot(at.x + 0.3, at.z + 3.0))
	await wait(0.5)
	look_at(at + Vector3(0, 1.4, 0))
	await press("build")
	check("B starts building", me.building != "", me.building)
	await press("slot2")
	await wait(0.2)
	check("a tree house needs a ladder first", me.building == "treehouse" and me.build_why.contains("ladder"), me.build_why)
	await press("slot1")
	await wait(0.2)
	check("a ladder can go here", me.building == "ladder" and me.build_why == "", me.build_why)
	await press("fire")
	await wait(0.3)
	check("click builds it", game.on_tree(tree).has("ladder") and v["pack"]["wood"] == 37, [game.on_tree(tree), v["pack"]["wood"]])
	check("next up: the tree house, on the same tree", me.building == "treehouse" and me.build_why == "", [me.building, me.build_why])
	await wait(0.5)
	await press("fire")
	await wait(0.3)
	check("the tree house is up", game.on_tree(tree).has("treehouse") and v["pack"]["wood"] == 23, [game.on_tree(tree), v["pack"]["wood"]])
	check("then you stop building", me.building == "")
	# up the ladder
	var lad: Dictionary = game.builds[game.on_tree(tree)["ladder"]]
	put(Builds.world(lad, Vector3(0, 0.3, 1.5)))
	await wait(0.4)
	me.yaw = lad["yaw"]
	me.pitch = 0.2
	Input.action_press("forward")
	await wait(1.0)
	check("W climbs", me.climbing != 0 and me.global_position.y > at.y + 1.0, me.global_position.y - at.y)
	var t: float = await until(func() -> bool: return me.is_on_floor() and me.global_position.y > at.y + GD.TREE_FLOOR - 0.2, 6.0)
	Input.action_release("forward")
	check("all the way up into the tree house", t >= 0.0, Builds.local(lad, me.global_position))
	await wait(0.6)
	check("and you stay there", game.shelter_at(me.global_position) == game.on_tree(tree)["treehouse"], Builds.local(lad, me.global_position))
	# down again: back into the hole, holding S
	me.yaw = lad["yaw"]
	Input.action_press("forward")
	await wait(1.4)
	check("walk into the hole and W takes you down", me.global_position.y < at.y + GD.TREE_FLOOR - 1.0, me.global_position.y - at.y)
	Input.action_release("forward")
	Input.action_press("back")
	me.pitch = 0.0
	t = await until(func() -> bool: return me.global_position.y < at.y + 1.2, 6.0)
	Input.action_release("back")
	check("S takes you down the rest of the way", t >= 0.0, Builds.local(lad, me.global_position))
	check("you can't chop a tree with a house in it", true)
	game.do("chop", tree)
	await wait(0.2)
	check("(really)", not game.world.cut.has(tree))
	# a hut, by hand
	v["pack"]["wood"] = 30
	var found := false
	for i in 400:
		var a := i * 0.7
		put(spot(cos(a) * (18.0 + i * 0.12), sin(a) * (18.0 + i * 0.12)))
		me.yaw = a
		me.pitch = 0.0
		if game.cant_build("hut", me.global_position + Vector3(-sin(a), 0, -cos(a)) * 4.6, a, -1) == "":
			await wait(0.4)
			await press("build")
			await press("slot3")
			await wait(0.2)
			if me.build_why == "":
				found = true
				break
			await press("build")
	check("somewhere flat for a hut", found, me.build_why)
	await press("fire")
	await wait(0.4)
	var hut := 0
	for id: int in game.builds:
		if game.builds[id]["kind"] == "hut":
			hut = id
	check("click, and there's a hut", hut != 0 and v["pack"]["wood"] == 20, v["pack"]["wood"])
	put(Builds.world(game.builds[hut], Vector3(0.6, 0.3, -0.1)))
	await wait(0.6)
	look_at(Builds.world(game.builds[hut], Vector3(1.15, 0.6, -1.25)))
	await wait(0.1)
	check("E opens the chest", me.target.get("kind", "") == "chest", me.target)
	await press("use")
	check("it's open", game.hud.panel_kind == "chest")
	game.do("chest", [hut, "wood", 10])
	await wait(0.2)
	check("wood goes in", game.builds[hut]["store"]["wood"] == 10 and v["pack"]["wood"] == 10, game.builds[hut]["store"])
	game.do("chest", [hut, "wood", -4])
	check("and comes out", game.builds[hut]["store"]["wood"] == 6 and v["pack"]["wood"] == 14)
	game.hud.close_panel()
	# the bed
	look_at(Builds.world(game.builds[hut], Vector3(-1.1, 0.6, -0.4)))
	await wait(0.1)
	check("E on the bed", me.target.get("kind", "") == "bed", me.target)
	await press("use")
	check("you can't sleep in the middle of the day", v["bed"] == 0)
	game.st["hour"] = 21.0
	v["hp"] = 30.0
	await wait(0.1)
	await press("use")
	check("but you can at night", v["bed"] == hut, v["bed"])
	t = await until(func() -> bool: return game.st["day"] == 2, 14.0)
	check("the night goes by", t > 3.0, "%.1f s" % t)
	await wait(0.3)
	check("you wake up in the morning, all better", v["bed"] == 0 and v["hp"] == 100.0 and not game.is_night(), [v["bed"], v["hp"], game.st["hour"]])
	check("and the game has saved itself", Profile.has_save() and Profile.read_save()["builds"].size() == 3, Profile.read_save().get("builds", []).size())
