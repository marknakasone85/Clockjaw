extends "res://tests/base.gd"
## A bad driver: drives a buggy and a bike through the trees flat out, bumps into everything, reverses, gets out, walks
## off, gets back in. Does the car ever get wedged for good, or the driver? tests/driver.sh

func keys(on: Array) -> void:
	for a: String in ["forward", "back", "left", "right", "sprint", "jump"]:
		if a in on:
			Input.action_press(a)
		else:
			Input.action_release(a)


func run() -> void:
	var me: Node3D = game.me
	var wedged: Array = []
	var stuck: Array = []
	var bumps := 0
	var outs := 0
	var total := 0.0
	seed(int(Settings.arg("seed")))
	for round_ in 10:
		var c: int = [1, 2][round_ % 2]
		var car: Node3D = game.cars[c]
		var a := randf() * TAU
		if round_ >= 2:                       # somewhere new each time: near a camp or a cabin, or in the thick of it
			var p: Dictionary = game.world.places[randi() % game.world.places.size()]
			var q := Vector2(p["pos"]) + Vector2.from_angle(a) * 14.0 if round_ % 3 != 0 else Vector2.from_angle(a) * randf_range(60, 200)
			for i in 60:
				if game.world.trees_near(Vector3(q.x, 0, q.y), 2.4).is_empty():
					break
				q += Vector2.from_angle(i * 2.4) * 0.8
			car.global_position = spot(clampf(q.x, -210, 210), clampf(q.y, -210, 210), 0.4)
			car.yaw = randf() * TAU
			car.vel = Vector3.ZERO
			car.speed = 0.0
			game.st["cars"][c]["pos"] = car.global_position
		put(car.global_position + Vector3(1.6, 0.4, 0))
		await wait(0.2)
		game.do("ride", c)
		await wait(0.3)
		if me.riding != c:
			continue
		var steer := ""
		var t := 0.0
		var still := 0.0
		var back := 0.0
		var from := car.global_position
		var here := from
		var since := 0.0
		while t < 34.0:
			await get_tree().physics_frame
			t += 1.0 / 60.0
			since += 1.0 / 60.0
			total += car.vel.length() / 60.0
			if randf() < 0.02:
				steer = ["left", "right", "", ""].pick_random()
			back -= 1.0 / 60.0
			still += 1.0 / 60.0
			if car.global_position.distance_to(here) > 0.5:
				here = car.global_position
				still = 0.0
			if still > 0.9:
				bumps += 1
				back = 1.8 if back < 0.0 else -1.0
				still = 0.0
				steer = ["left", "right"].pick_random()
			keys(["back" if back > 0.0 else "forward"] + ([steer] if steer != "" else []))
			if car.global_position.distance_to(from) > 2.0:
				from = car.global_position
				since = 0.0
			elif since > 14.0:
				wedged.append([car.kind, car.global_position.snapped(Vector3.ONE * 0.1)])
				break
		keys(["jump"])                        # brake, get out, and walk away
		await until(func() -> bool: return absf(car.speed) < 1.0, 6.0)
		keys([])
		game.do("leave")
		await wait(0.4)
		if me.riding != 0:
			stuck.append(["can't get out", car.global_position])
			continue
		outs += 1
		var at := me.global_position
		var ok := false
		for i in 14:
			me.yaw = i * 2.4
			keys(["forward"] + (["jump"] if i % 3 == 2 else []))
			await wait(0.8)
			if Vector2(me.global_position.x - at.x, me.global_position.z - at.z).length() > 1.7:
				ok = true
				break
		keys([])
		if not ok:
			stuck.append(["on foot", at.snapped(Vector3.ONE * 0.1), me.global_position.snapped(Vector3.ONE * 0.1)])
		if game.my()["dead"]:
			fresh()
		fresh()
	print("FACT seed %s: %.1f km driven, %d times stopped by something, %d times out of the car; wedged: %s; stuck: %s" % [Settings.arg("seed"), total / 1000.0, bumps, outs, wedged, stuck])
