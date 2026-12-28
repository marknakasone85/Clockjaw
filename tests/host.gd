extends "res://tests/base.gd"
## Two players, the host's side (tests/together.sh runs it with friend.gd in a second copy of the game).

func run() -> void:
	game.st["hour"] = 12.0
	var came: float = await until(func() -> bool: return game._ready_peers.size() == 1, 25.0)
	check("a friend joins", came >= 0.0, "%.1f s" % came)
	if came < 0.0:
		return
	var pal: int = game._ready_peers.keys()[0]
	var p: Node3D = game.people_nodes[pal]
	var v: Dictionary = game.vit[pal]
	check("their name shows", Net.player_name(pal) == "Pal", Net.player_name(pal))
	v["pack"]["wood"] = 30
	v["pack"]["scrap"] = 40
	v["pack"]["medikit"] = 1
	check("they chop down a tree", await until(func() -> bool: return game.world.cut.size() == 1, 20.0) >= 0.0)
	check("and get the wood", v["pack"]["wood"] >= 35, v["pack"]["wood"])
	check("you see them walk", await until(func() -> bool: return p.moving.length() > 2.0, 10.0) >= 0.0)
	check("they put a ladder and a tree house up", await until(func() -> bool: return game.builds.size() == 2, 15.0) >= 0.0, game.builds.size())
	var s: Node3D = game.spawn_foe("clockjaw", spot(p.global_position.x + 26, p.global_position.z, 0.0))
	s.wait = 999.0
	s.next_call = 999.0
	check("their running wakes Clockjaw", await until(func() -> bool: return s.mode == Clockjaw.CHASE, 15.0) >= 0.0, s.mode)
	await wait(1.0)
	game.remove_foe(s)
	# you go down, they bring you back
	put(spot(6, 14))
	await wait(0.3)
	game.hurt_person(game.me, 999.0, Vector3.ZERO, "a test")
	check("you go down, and the game goes on", game.my()["dead"] and not game.st["over"])
	check("they revive you with a medikit", await until(func() -> bool: return not game.my()["dead"], 20.0) >= 0.0, game.my()["hp"])
	check("the medikit's used up", v["pack"]["medikit"] == 0)
	check("they drive off on the bike", await until(func() -> bool: return absf(game.cars[2].speed) > 3.0, 20.0) >= 0.0)
	check("and get off again", await until(func() -> bool: return p.riding == 0, 12.0) >= 0.0)
	check("they buy the harpoon gun down in the bunker", await until(func() -> bool: return "harpoon" in v["guns"], 30.0) >= 0.0, v["guns"])
	check("and you see their rope", await until(func() -> bool: return p._rope_at != null, 20.0) >= 0.0)
	await wait(1.5)
	check("they upgraded something", v["ups"].get("rope", 0) == 1, v["ups"])
	check("you see their mark on the map", v["mark"] != Vector3.ZERO, v["mark"])
	check("they threw a noise box", await until(func() -> bool: return game.things.size() == 1, 6.0) >= 0.0, game.things)
	var i := 0
	for k: String in GD.BEASTS:                  # one of each, a long way off, standing still
		var f: Node3D = game.spawn_foe(k, spot(-150.0 + 25.0 * (i % 6), 130.0 + 20.0 * (i / 6), 0.1))
		f.set("left", 999.0)
		f.set("wait", 999.0)
		f.set("leaving", false)
		i += 1
	# a high tree house with a zip line down to the ground
	var th := -1
	for id: int in game.world.trees_near(Vector3(60, 0, 60), 60.0):
		if game.world.highest(id) >= 11.0 and game.world.holds(id) and game.on_tree(id).is_empty() and game.cant_build("bigtree", game.world.tree_pos[id], 0.9, id, 11.0) == "":
			th = id
			break
	game.add_build("ladder", game.world.tree_pos[th], 0.9, th)
	var home: int = game.add_build("bigtree", game.world.tree_pos[th], 0.9, th, {"scrap": 7}, [], 11.0)
	var line := 0
	for k in 60:
		var end: Vector3 = game.world.on_ground(game.world.tree_pos[th] + Vector3(26.0, 0, 0).rotated(Vector3.UP, k * 0.41))
		var plan: Dictionary = game.plan_zip(home, 0, end)
		if plan["why"] == "" and (plan["clear"] as Array).is_empty():
			line = game.add_build("zip", (plan["wire"][0] + plan["wire"][-1]) * 0.5, 0.0, th, {}, [-1, plan["sides"][0], "", end])
			break
	check("a big tree house and a zip line for them", line != 0)
	check("you see them ride it", await until(func() -> bool: return p.zipping(), 14.0) >= 0.0)
	check("with the motor over their head", p._trolley != null and p._trolley.visible)
	check("and get down at the other end", await until(func() -> bool: return not p.zipping() and p.global_position.distance_to(game.builds[line]["to"][3]) < 4.0, 14.0) >= 0.0, p.global_position)
	v["pack"]["medikit"] = 1
	check("they find somebody who's crashed, and help", await until(func() -> bool: return int(game.st["helped"]) == 1, 14.0) >= 0.0 and game.st["crash"].values()[0]["s"] == 1, game.st["crash"])
	check("the driver walks off on your screen too", await until(func() -> bool: return float(game.prints.drivers.values()[0][2]) > 1.0, 6.0) >= 0.0)
	await wait(2.5)
	print("HOST   %s" % summary())
	await wait(1.0)
	for f: Node3D in game.foes.values():
		if f.kind == "crawler":
			f.take_hit(999.0, f.global_position, 1)
	game.hurt_person(p, 999.0, Vector3.ZERO, "the Stag")
	game.hurt_person(game.me, 999.0, Vector3.ZERO, "a test")
	check("when everybody's down, it's over", await until(func() -> bool: return game.st["over"], 14.0) >= 0.0)
	await wait(2.0)
