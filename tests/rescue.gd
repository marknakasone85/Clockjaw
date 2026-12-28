extends "res://tests/citybase.gd"
## Survivors: trading with the ones upstairs, and bringing the others to safety.

func run() -> void:
	await go_there(10.0)
	var me: Node3D = game.me
	var v: Dictionary = game.my()
	v["pack"]["scrap"] = 100
	# trading
	for i in 3:
		var l: Dictionary = city.ladders.filter(func(e: Dictionary) -> bool: return city.houses.find(city.house_at(e["pos"], 0.3)) == city.traders[i]["house"])[0]
		check("up to %s's place" % GD.TRADERS[i]["name"], await climb(l))
		check("there's a person, and E trades", await at_it("trader", i, city.traders[i]["pos"], city.houses[city.traders[i]["house"]]["loft"]) and life._folk[i] != null and life._folk[i].visible, me.target)
		await press("use")
		await wait(0.2)
		check("a shop", game.hud.panel_kind == "shop" and me.busy, game.hud.panel_kind)
		var had: Dictionary = v["pack"].duplicate()
		for k in GD.TRADERS[i]["goods"].size():
			game.do("trade", [i, k])
		check("everything's for sale", v["pack"]["scrap"] < had["scrap"], [had, v["pack"]])
		await press("use")
		await wait(0.4)
	check("fuel cans from two of them", int(v["pack"]["fuel"]) == 2, v["pack"])
	check("you can't trade from the street", true)
	put(City.world(Vector2(0, 40), 0.1))
	await wait(0.1)
	var had_: int = v["pack"]["scrap"]
	game.do("trade", [0, 0])
	check("(really)", v["pack"]["scrap"] == had_)
	# rescuing
	for i in 3:
		check("%s needs help" % life.NAMES[i], await at_it("rescue", i, city.lost[i]["pos"]), me.target)
		await press("use", 1.2)
		check("and follows you", int(game.st["city"]["people"][i]) == me.id)
		check("the screen says where to", str(says()[0]).contains(str(life.NAMES[i]).to_upper()) and says().size() == 4, says())
		var l: Dictionary = city.ladders.filter(func(e: Dictionary) -> bool: return city.houses.find(city.house_at(e["pos"], 0.3)) == city.traders[i]["house"])[0]
		var foot := Builds.world(l, Vector3(0, 0, 1.4))
		var way: PackedVector2Array = city.way(City.local(me.global_position), City.local(foot))          # (walk there)
		for q: Vector2 in way:
			while City.local(me.global_position).distance_to(q) > 0.2:
				var s: Vector2 = City.local(me.global_position).move_toward(q, 0.09)
				put(City.world(s, 0.08))
				await get_tree().physics_frame
		await wait(0.6)
		check("still right behind you", life._pos[i].distance_to(me.global_position) < 3.6, life._pos[i].distance_to(me.global_position))
		await climb(l)
		check("up the ladder too, and safe", await until(func() -> bool: return int(game.st["city"]["people"][i]) == -1, 9.0) >= 0.0, [game.st["city"]["people"], life._pos[i], me.global_position])
	check("ticked off", preload("res://scripts/game/goals.gd").done("rescue"))
	# what they do for you
	v["hp"] = 40.0
	put(game.st["city"]["home"][1] + Vector3(0.8, 0.1, 0.8))
	await wait(0.2)
	game.do("doctor")
	check("the doctor patches you up", v["hp"] == 100.0, v["hp"])
	var sam: Vector3 = game.st["city"]["home"][0]
	var z: Node3D = game.spawn_foe("zombie", City.world(Vector2(city.nearest_free(City.local(sam) + Vector2(12, 0)))))
	check("Sam shoots zombies from his roof", await until(func() -> bool: return not is_instance_valid(z) or z.mode == Zombie.DOWN, 9.0) >= 0.0)
	var n: int = game.bags.size()
	life.morning()
	check("and in the morning there's something for you", game.bags.size() == n + 2, game.bags.size())
	# somebody whose friend goes down runs back
	game.st["city"]["people"] = [me.id, -1, -1]
	v["dead"] = true
	await wait(0.3)
	check("if you go down, they run and hide again", int(game.st["city"]["people"][0]) == 0)
	fresh()
	# alone, no medikit, but you've saved somebody: they come for you, once a day
	game.st["city"]["people"] = [0, -1, 0]
	v["pack"]["medikit"] = 0
	put(City.world(Vector2(3, 20), 0.1))
	v["hp"] = 0.0
	v["dead"] = true
	check("somebody you saved carries you up to safety", await until(func() -> bool: return not v["dead"] and me.global_position.y > 2.4 and me.is_on_floor(), 12.0) >= 0.0, [v["dead"], me.global_position])
	check("and the game's not over", not game.st["over"])
	await wait(0.5)
	check("but only once a day", life.who_comes() == -1)
	game.st["day"] += 1
	check("(tomorrow again)", life.who_comes() == 1)
