extends "res://tests/base.gd"
## Can you walk into every hut and house you may build, also on the steepest ground? (The planks to the door used to end in the air.)


func run() -> void:
	seed(int(Settings.arg("seed")) + 9)
	var me: Node3D = game.me
	var shut: Array = []
	var steepest := 0.0
	var n := 0
	for i in 40:
		var kind: String = ["hut", "house"][i % 2]
		var h: Vector2 = GD.BUILD[kind]["half"]
		var door := 0.45 if kind == "hut" else 0.0
		var best := {}
		put(spot(0, 30))
		for k in 500:                             # the steepest of the places where the front is downhill
			var q := Vector3(randf_range(-210, 210), 0, randf_range(-210, 210))
			var y := randf() * TAU
			q.y = game.hut_height(kind, q, y)
			var f := q + Vector3(door, 0, h.y + 2.3).rotated(Vector3.UP, y)
			var drop: float = q.y - game.world.ground(f.x, f.z)
			if drop > float(best.get("drop", 0.9 if i % 4 < 3 else -9.0)) and game.cant_build(kind, q, y, -1) == "" and game.world.trees_near(q + Vector3(door, 0, h.y + 3.4).rotated(Vector3.UP, y), 2.2).is_empty():
				best = {"drop": drop, "q": q, "y": y}
				if i % 4 == 3:                    # (and some anywhere)
					break
		if best.is_empty():
			continue
		n += 1
		steepest = maxf(steepest, best["drop"])
		var id: int = game.add_build(kind, best["q"], best["y"], -1)
		await wait(0.1)
		var b: Dictionary = game.builds[id]
		var o := Builds.world(b, Vector3(door, 0, h.y + 5.2))
		put(spot(o.x, o.z))
		await wait(0.1)
		if Vector2(me.global_position.x - o.x, me.global_position.z - o.z).length() > 0.2:          # (something's standing there already)
			game.builds[id]["node"].queue_free()
			game.builds.erase(id)
			n -= 1
			continue
		var t := 0.0
		Input.action_press("forward")
		while t < 5.0 and not (Builds.inside(b, me.global_position) and Builds.local(b, me.global_position).z < h.y - 0.4):
			look_at(Builds.world(b, Vector3(door, 1.2, h.y + 2.0 if Builds.local(b, me.global_position).z > h.y + 2.4 else -0.4)))
			await get_tree().physics_frame
			t += 1.0 / 60.0
		Input.action_release("forward")
		if t < 5.0:                               # and out again, down the planks
			t = 0.0
			Input.action_press("forward")
			while t < 5.0 and Builds.local(b, me.global_position).z < h.y + 5.0:
				look_at(Builds.world(b, Vector3(door, 0.0, h.y + 7.0 if Builds.local(b, me.global_position).z > h.y - 0.6 else h.y + 1.0)))
				await get_tree().physics_frame
				t += 1.0 / 60.0
			Input.action_release("forward")
		if t >= 5.0:
			var hits: Array = range(me.get_slide_collision_count()).map(func(c: int) -> String:
				var e: KinematicCollision3D = me.get_slide_collision(c)
				return "%s/%s at %s, %d deg" % [(e.get_collider() as Node).get_parent().name, (e.get_collider() as Node).name, Builds.local(b, e.get_position()).snapped(Vector3.ONE * 0.01), rad_to_deg(e.get_angle())])
			shut.append([hits, kind, snappedf(best["drop"], 0.01), (best["q"] as Vector3).snapped(Vector3.ONE * 0.1), Builds.local(b, me.global_position).snapped(Vector3.ONE * 0.1)])
		game.builds[id]["node"].queue_free()
		game.builds.erase(id)
	check("you can walk into every one of them", shut.is_empty() and n >= 25, [shut.size(), n, shut.slice(0, 6)])
	print("FACT seed %s doors: %d of %d shut, the steepest %.1f m down" % [Settings.arg("seed"), shut.size(), n, steepest])
