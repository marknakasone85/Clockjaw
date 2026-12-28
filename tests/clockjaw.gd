extends "res://tests/base.gd"
## Clockjaw hears you, chases you, loses you, and nothing hurts it.

func run() -> void:
	var me: Node3D = game.me
	var v: Dictionary = game.my()
	put(spot(60, 60))
	await wait(0.3)
	var s: Node3D = game.spawn_foe("clockjaw", spot(60, 38, 0.0))
	s.wait = 999.0
	s.next_call = 999.0
	s.next_voice = 999.0
	await wait(2.0)
	check("stand still right by it and it doesn't know you're there", s.mode == Clockjaw.WANDER, s.mode)
	Input.action_press("crouch")
	Input.action_press("forward")
	me.yaw = PI * 0.5
	await wait(2.0)
	Input.action_release("forward")
	check("sneaking past works", s.mode == Clockjaw.WANDER, s.mode)
	Input.action_release("crouch")
	await wait(0.3)
	Input.action_press("sprint")
	Input.action_press("forward")
	me.yaw = 0.0 if me.global_position.z < s.global_position.z else PI
	var t: float = await until(func() -> bool: return s.mode == Clockjaw.CHASE, 2.0)
	check("run near it and it comes for you", t >= 0.0, "%.1f s, mode %d" % [t, s.mode])
	await wait(1.2)
	check("on its hands", s.model.crawl > 0.8, s.model.crawl)
	check("fast", s.speed_now > GD.SPRINT, s.speed_now)
	t = await until(func() -> bool: return v["hp"] < 100.0, 12.0)
	check("keep running in the open and it gets you", t >= 0.0, "%.1f s, hp %d" % [t, v["hp"]])
	check("but one hit isn't the end", not v["dead"], v["hp"])
	Input.action_release("sprint")
	Input.action_release("forward")
	# make a noise, then get away quietly: it goes to the noise, not to you
	fresh()
	put(spot(-60, 60))
	s.global_position = spot(-60, 88, 0.0)
	s.mode = Clockjaw.WANDER
	s.wait = 999.0
	s.swing = 0.0
	await wait(0.5)
	game.noise("run", me.global_position, 1)
	check("it heard that", s.mode == Clockjaw.CHASE, s.mode)
	var from := me.global_position
	put(spot(-71, 60))
	Input.action_press("crouch")
	var close := 99.0
	for i in 60 * 16:
		await get_tree().physics_frame
		close = minf(close, Vector2(s.global_position.x - from.x, s.global_position.z - from.z).length())
		if s.mode == Clockjaw.WANDER:
			break
	Input.action_release("crouch")
	check("it went to where the noise was", close < 4.0, "%.1f m" % close)
	check("it searched, gave up and left", s.mode == Clockjaw.WANDER, s.mode)
	check("and never found you", v["hp"] == 100.0, v["hp"])
	# first it ticks, then it says WAKE UP, then the alarm goes off
	fresh()
	put(spot(60, 60))
	s.global_position = spot(60, 38, 0.0)
	s.mode = Clockjaw.WANDER
	s.wait = 999.0
	s._woke = -60.0
	await wait(0.4)
	check("it ticks along", s.flags & 4 == 0, s.flags)
	game.noise("walk", s.global_position + Vector3(4, 0, 0), 1)
	await wait(0.2)
	check("it hears something, and the ticking stops", s.mode == Clockjaw.LISTEN and s.flags & 4 != 0, [s.mode, s.flags])
	await wait(0.5)
	check("it says WAKE UP, and you can read it too", s.t - s._woke < 1.0 and game.hud._shout == "WAKE UP" and game.hud._shout_t > 0.0, [s.t - s._woke, game.hud._shout])
	s.mode = Clockjaw.WANDER
	s.wait = 999.0
	s._woke = -60.0
	game.noise("run", s.global_position + Vector3(4, 0, 0), 1)
	await wait(0.3)
	check("a loud noise: WAKE UP first, and the alarm after it", s.mode == Clockjaw.CHASE and s.t - s._woke < 1.0 and s._alarm_in > 0.0, [s.mode, s.t - s._woke, s._alarm_in])
	await wait(0.8)
	check("then the alarm goes off", s._alarm_in <= 0.0 and s.model._open > 0.2, [s._alarm_in, s.model._open])
	# nothing hurts it
	fresh()
	s.global_position = spot(-60, 90, 0.0)
	s.mode = Clockjaw.WANDER
	put(spot(-60, 62))
	await wait(0.4)
	var hp: float = s.hp
	s.take_hit(9999.0, me.global_position, 1)
	check("nothing hurts it", s.hp == hp and game.foes.has(s.uid))
	# it can't hear you down in the bunker
	s.mode = Clockjaw.WANDER
	s.wait = 999.0
	s.global_position = spot(20, 0, 0.0)
	put(Vector3(0, -13.8, 5))
	game.noise("gun", me.global_position, 1)
	await wait(0.2)
	check("it can't hear you in the bunker", s.mode == Clockjaw.WANDER, s.mode)
	check("a new one joins every 3 days", GD.clockjaws(1) == 1 and GD.clockjaws(3) == 1 and GD.clockjaws(4) == 2 and GD.clockjaws(7) == 3)
