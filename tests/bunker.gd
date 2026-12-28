extends "res://tests/base.gd"
## The elevator with the big red button, and the man in the mask.

func run() -> void:
	var me: Node3D = game.me
	var v: Dictionary = game.my()
	v["pack"]["scrap"] = 60
	# the button from the doorstep: it doesn't leave without you
	var left: Array = []
	for q: Vector3 in [Vector3(0.3, 0.1, 1.6), Vector3(-0.8, 0.1, 1.75), Vector3(0, 0.1, 1.95), Vector3(1.4, 0.1, 1.2)]:
		put(q)
		await wait(0.3)
		look_at(game.world.bunker.button_pos())
		await wait(0.12)
		await press("use")
		await wait(1.6)
		if int(game.st["lift_to"]) == 1 and (me.global_position.y > -0.8 or not me.is_on_floor()):
			left.append([q, me.global_position])
		if int(game.st["lift_to"]) != 1 and q.z < 1.9:
			left.append([q, "the button doesn't work from here", me.target])
		put(Vector3(0, 0.1, 9.0))
		game.st["lift_to"] = 0
		game.st["lift"] = 0.0
		await wait(1.0)
	check("press it from the doorstep and you still come along", left.is_empty(), left)
	put(Vector3(0, 0.1, 6.0))
	await wait(0.4)
	me.yaw = 0.0
	Input.action_press("forward")
	var t: float = await until(func() -> bool: return me.global_position.z < 0.2, 5.0)
	Input.action_release("forward")
	check("you can walk onto the elevator", t >= 0.0, me.global_position)
	await wait(0.4)
	look_at(game.world.bunker.button_pos())
	await wait(0.1)
	check("there's a big red button", me.target.get("kind", "") == "lift", me.target)
	await press("use")
	await wait(1.0)
	check("it goes down, with you on it", me.global_position.y < -0.1 and me.is_on_floor(), me.global_position.y)
	await press("use")
	await wait(0.2)
	check("pressing it again on the way doesn't turn it round", int(game.st["lift_to"]) == 1, game.st["lift_to"])
	t = await until(func() -> bool: return game.lift >= 1.0, 9.0)
	await wait(0.4)
	check("all the way to the bunker", t >= 0.0 and absf(me.global_position.y + 13.9) < 0.3, me.global_position.y)
	me.yaw = PI
	Input.action_press("forward")
	t = await until(func() -> bool: return me.global_position.z > 5.6, 4.0)
	Input.action_release("forward")
	check("you walk out into the room", t >= 0.0, me.global_position)
	await wait(0.4)
	look_at(preload("res://scripts/game/bunker.gd").SHOP)
	await wait(0.1)
	check("the man in the mask will trade", me.target.get("kind", "") == "shop", me.target)
	await press("use")
	check("his shop opens", game.hud.panel_kind == "shop")
	var harpoon := 0
	for i in GD.SHOP.size():
		if GD.SHOP[i][0] == "harpoon":
			harpoon = i
	game.do("buy", harpoon)
	await wait(0.2)
	check("scrap buys the harpoon gun", "harpoon" in v["guns"] and v["pack"]["scrap"] == 60 - int(GD.SHOP[harpoon][2]) and me.held == "harpoon", [v["guns"], v["pack"]["scrap"]])
	game.do("buy", harpoon)
	check("but only one", v["pack"]["scrap"] == 60 - int(GD.SHOP[harpoon][2]))
	for i in GD.SHOP.size():
		if GD.SHOP[i][0] in ["medikit", "ammo"]:
			game.do("buy", i)
	check("medikits and ammo", v["pack"]["medikit"] == 2 and v["ammo"]["pistol"] == 60, [v["pack"], v["ammo"]])
	v["pack"]["scrap"] = 1
	game.do("buy", 3)
	check("no scrap, no gun", not "rifle" in v["guns"])
	game.hud.close_panel()
	# back up
	me.yaw = 0.0
	Input.action_press("forward")
	await until(func() -> bool: return me.global_position.z < 0.2, 5.0)
	Input.action_release("forward")
	await wait(0.3)
	look_at(game.world.bunker.button_pos())
	await wait(0.1)
	await press("use")
	t = await until(func() -> bool: return game.lift <= 0.0, 9.0)
	await wait(0.4)
	check("and back up into the forest", t >= 0.0 and me.global_position.y > -0.2 and me.is_on_floor(), me.global_position.y)
	put(Vector3(0, 0.1, 5.5))
	game.do("lift", 1)
	await until(func() -> bool: return game.lift >= 1.0, 9.0)
	me.yaw = 0.0
	Input.action_press("forward")
	await wait(2.0)
	Input.action_release("forward")
	check("you can't fall down the hole when it's away", me.global_position.y > -0.3, me.global_position)
