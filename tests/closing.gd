extends "res://tests/base.gd"
## The man in the mask shuts at night, and the elevator is no place to hide.

func run() -> void:
	var me: Node3D = game.me
	var v: Dictionary = game.my()
	v["pack"]["scrap"] = 50
	put(Vector3(0, -13.8, 5.3))
	game.st["lift_to"] = 1
	game.st["lift"] = 1.0
	game.st["hour"] = 18.98
	await wait(0.5)
	game.hud.open_shop()
	await until(func() -> bool: return game.st["hour"] > 19.05, 5.0)
	check("he says he's closing", game.hud._msgs.any(func(m: Array) -> bool: return str(m[0]).contains("closes in 30 seconds")), game.hud._msgs)
	check("you can still buy", not game.shut())
	check("the screen tells you to go up", str(game.hud._advice(v, me)[0]).contains("CLOSING"), game.hud._advice(v, me)[0])
	game.st["hour"] = 19.97
	var t: float = await until(func() -> bool: return me.global_position.y > -1.0, 6.0)
	check("at 20:00 you're thrown out", t >= 0.0 and game.shut(), [t, game.st["hour"]])
	await wait(0.4)
	check("onto the ground by the elevator", me.is_on_floor() and Vector2(me.global_position.x, me.global_position.z).length() < 14.0, me.global_position)
	check("and his shop's gone from your screen", game.hud.panel_kind == "" and not me.busy)
	await until(func() -> bool: return game.lift <= 0.0, 9.0)
	put(Vector3(0, 0.15, 0.3))
	await wait(0.4)
	game.do("lift")
	await wait(1.0)
	check("the button does nothing at night", game.lift == 0.0 and game.st["lift_to"] == 0, game.lift)
	check("the sign says closed", game.world.bunker._sign.text.begins_with("CLOSED"))
	# somebody lying hurt down there comes up too
	v["pack"]["medikit"] = 1
	put(Vector3(1, -13.8, 5))
	game.hurt_person(me, 999.0, Vector3.ZERO, "a test")
	t = await until(func() -> bool: return me.global_position.y > -1.0, 4.0)
	check("anybody hurt down there is brought up too", t >= 0.0 and v["dead"], me.global_position.y)
	fresh()
	# the cage isn't safe
	put(Vector3(0.9, 0.15, -0.4))
	var s: Node3D = game.spawn_foe("clockjaw", spot(-34, 6, 0.0))
	s.next_call = 999.0
	s.heard_at = me.global_position
	s._chase()
	t = await until(func() -> bool: return v["hp"] < 100.0, 14.0)
	check("Clockjaw reaches into the elevator", t >= 0.0, [t, s.global_position, s.mode])
	fresh()
	put(spot(60, 60))
	s.global_position = spot(20, -20, 0.0)
	s.swing = 0.0
	s.heard_at = Vector3.ZERO
	s.mode = Clockjaw.SEEK
	s.left = 0.0
	t = await until(func() -> bool: return s.mode == Clockjaw.SEARCH, 20.0)
	check("it looks round the elevator when it hears it", t >= 0.0, [s.mode, s.global_position])
	t = await until(func() -> bool: return s.mode == Clockjaw.WANDER, 20.0)
	check("and then goes away", t >= 0.0, s.mode)
	# in the morning he's open again
	game.st["hour"] = 5.99
	await wait(1.0)
	check("he opens again in the morning", not game.shut() and game.world.bunker._sign.text == "GUNS FOR SCRAP")
	put(Vector3(0, 0.15, 0.3))
	await wait(0.4)
	game.do("lift")
	t = await until(func() -> bool: return game.lift >= 1.0, 9.0)
	check("and the elevator runs", t >= 0.0)
