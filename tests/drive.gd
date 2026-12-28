extends "res://tests/base.gd"
## The buggy and the bike.

func run() -> void:
	var me: Node3D = game.me
	for id: int in [1, 2]:
		var c: Node3D = game.cars[id]
		put(c.global_transform * Vector3(-1.5, 0.3, 0))
		await wait(0.5)
		look_at(c.side_of(me.cam.global_position))
		await wait(0.1)
		check("E gets you on the %s" % c.kind, me.target.get("kind", "") == "car", me.target)
		await press("use")
		await wait(0.3)
		check("you're driving", me.riding == id and me.seat == 0, [me.riding, me.seat])
		var from := c.global_position
		Input.action_press("forward")
		await wait(1.6)
		check("off it goes", c.global_position.distance_to(from) > 5.0, "%.1f m, %.1f m/s" % [c.global_position.distance_to(from), c.speed])
		var g: float = game.world.ground(c.global_position.x, c.global_position.z)
		check("along the ground, not through it", absf(c.global_position.y - g) < 0.7, c.global_position.y - g)
		Input.action_release("forward")
		Input.action_press("back")
		await until(func() -> bool: return absf(c.speed) < 0.6, 3.0)
		Input.action_release("back")
		await wait(0.2)
		await press("use")
		await wait(0.4)
		check("E gets you off", me.riding == 0 and me.global_position.y > game.world.ground(me.global_position.x, me.global_position.z) - 0.3, me.global_position)
	var s: Node3D = game.spawn_foe("clockjaw", spot(me.global_position.x + 55.0, me.global_position.z, 0.0))
	s.wait = 999.0
	var c2: Node3D = game.cars[2]
	put(c2.global_transform * Vector3(-1.2, 0.3, 0))
	game.do("ride", 2)
	await wait(0.2)
	Input.action_press("forward")
	var t: float = await until(func() -> bool: return s.mode != Clockjaw.WANDER, 4.0)
	Input.action_release("forward")
	check("Clockjaw hears the engine from far away", t >= 0.0, s.mode)
	check("nobody's stuck", c2.global_position.y > game.world.ground(c2.global_position.x, c2.global_position.z) - 0.4)
