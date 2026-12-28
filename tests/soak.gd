extends "res://tests/base.gd"
## A robot player walks about for eight minutes of game time with everything switched on: does anything break, and how
## often does Clockjaw come? --style=run runs everywhere, --style=sneak crouches near it.

func run() -> void:
	Settings.args.erase("no-foes")
	var me: Node3D = game.me
	var v: Dictionary = game.my()
	var run_it := Settings.arg("style") == "run"
	var chases := 0
	var hits := 0
	var downs := 0
	var woke := 0
	var near := 0.0
	var hp: float = v["hp"]
	var before := {}
	Input.action_press("forward")
	for i in 60 * 60 * 8:
		if i % 150 == 0:
			var goal: Vector3 = game.world.scrap_spots[(i / 1500) % game.world.scrap_spots.size()]
			var d := goal - me.global_position
			me.yaw = atan2(-d.x, -d.z) + randf_range(-0.5, 0.5)
		if i % 60 == 0:
			if run_it:
				Input.action_press("sprint")
			if i % 180 == 0:
				Input.action_press("jump")
			else:
				Input.action_release("jump")
		await get_tree().physics_frame
		var close := 999.0
		for f: Node3D in game.foes.values():
			if not is_instance_valid(f):
				continue
			if f.kind == "clockjaw":
				if f.mode == Clockjaw.CHASE and before.get(f.uid, 0) != Clockjaw.CHASE:
					chases += 1
				close = minf(close, f.global_position.distance_to(me.global_position))
			elif f.mode == Faker.WAKE and before.get(f.uid, 0) == 0:
				woke += 1
			before[f.uid] = f.mode
		near += 1.0 / 60.0 if close < 45.0 else 0.0
		if not run_it:
			if close < 45.0:
				Input.action_press("crouch")
			else:
				Input.action_release("crouch")
		if v["hp"] < hp - 5.0:
			hits += 1
		hp = v["hp"]
		if v["dead"]:
			downs += 1
			fresh()
			hp = 100.0
		game._over_t = 0.0
	Input.action_release("forward")
	print("FACT %s: day %d, %d chases, %d hits, %d times down, %d fake trees woke up, %.0f s near it, met %s" % ["running" if run_it else "sneaking", game.st["day"], chases, hits, downs, woke, near, ", ".join(game.st["met"].keys())])
	check("eight minutes and still going", not game.st["over"])
	check("nobody fell through the world", me.global_position.y > game.world.ground(me.global_position.x, me.global_position.z) - 1.0, me.global_position)
