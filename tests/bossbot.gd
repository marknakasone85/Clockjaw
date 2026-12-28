extends "res://tests/climber.gd"
## A robot fights The Swallower honestly, from the morning of day 10, with slow reactions (--react=seconds) and nothing
## upgraded: is it a fair fight? tests/bossbot.sh

func keys(on: Array) -> void:
	for a: String in ["forward", "sprint", "jump", "fire"]:
		if a in on:
			Input.action_press(a)
		else:
			Input.action_release(a)


func run() -> void:
	var me: Node3D = game.me
	var v: Dictionary = game.my()
	var react := float(Settings.arg("react", "0.7"))
	Settings.args.erase("no-foes")
	game.st["day"] = 10
	game.st["hour"] = 8.2
	put(spot(50, 60))
	v["pack"]["medikit"] = 3
	await until(func() -> bool: return game.boss() != null, 20.0)
	b = game.boss()
	var t := 0.0
	var since := 0.0                          # how long it's been doing what it's doing
	var was := -1
	var was_shake := 0
	var downs := 0
	var hits := 0
	var hp := 100.0
	var offs := 0
	var on := false
	var climbs := 0
	var run_yaw := 0.0
	while game.foes.has(b.uid) and b.mode != Swallower.DEAD and t < 330.0:
		await get_tree().physics_frame
		t += 1.0 / 60.0
		since += 1.0 / 60.0
		if b.mode != was or (b.shake != 0) != (was_shake != 0):
			since = 0.0
			run_yaw = randf() * TAU
			was = b.mode
			was_shake = b.shake
		if v["hp"] < hp - 1.0:
			hits += 1
		hp = v["hp"]
		if v["dead"]:
			downs += 1
			keys([])
			if v["pack"]["medikit"] <= 0:
				break
			await wait(2.0)
			t += 2.0
			await press("use")
			continue
		if v["hp"] < 45.0 and v["pack"]["medikit"] > 0:
			game.do("heal")
		if on and not me.clinging():
			offs += 1
		if me.clinging() and not on:
			climbs += 1
		if Settings.has_arg("talk"):
			if me.clinging() and not on:
				print("BOT %5.1f on it at u=%.1f, %.0f s left" % [t, me.grip["u"], b.left])
			elif on and not me.clinging():
				print("BOT %5.1f off: mode %d, shake %d (%.1f s), hp %.0f, left %.0f" % [t, b.mode, b.shake, since, b.hp, b.left])
			elif since == 0.0 and b.mode in [Swallower.REAR, Swallower.SINK, Swallower.WARN] and b.shake == 0 and not on:
				print("BOT %5.1f mode %d, %.0f m away" % [t, b.mode, Vector2(b.global_position.x - me.global_position.x, b.global_position.z - me.global_position.z).length()])
		on = me.clinging()
		if on:
			keys((["jump"] if b.shake > 0 and since > react * 0.7 else (["fire"] if me.at_spot() else ["forward"])))
			continue
		if not me.hook.is_empty():
			keys(["jump"] if me.hook["hang"] else [])
			continue
		if b.mode in [Swallower.REAR, Swallower.RISE] and since > react and b.model.c[0].y - b.global_position.y > 6.0:
			keys([])
			if me.held != "harpoon":
				me.take("harpoon")
			elif Engine.get_physics_frames() % 50 == 0:          # not a very good shot
				look_at(b.model.c[randi_range(5, 9)] + Vector3(randfn(0, 0.9), randfn(0, 0.9), randfn(0, 0.9)))
				await press("fire")
				if Settings.has_arg("talk"):
					print("BOT %5.1f shot: %s" % [t, "into it" if me.hook.has("foe") else ("a tree" if not me.hook.is_empty() else "nothing")])
				keys([])
		elif b.mode in [Swallower.WARN, Swallower.SLAM] and since > react:
			var at: Vector3 = b.global_position if b.mode == Swallower.WARN else game.st["boss"]["aim"]
			var away: Vector3 = (me.global_position - at) * Vector3(1, 0, 1)
			me.yaw = atan2(-away.x, -away.z) if away.length() > 0.4 else run_yaw
			keys(["forward", "sprint"] if away.length() < 14.0 else [])
		else:
			me.yaw = run_yaw
			keys(["forward"] if b.mode == Swallower.UNDER else [])
	keys([])
	print("FACT react=%.1f: %s in %d s (of 330), %d hits, %d times down, %d climbs, thrown off %d times, its health %d%%" % [react, "WON" if game.st["heads"] == 1 else "lost", t, hits, downs, climbs, offs, b.hp if is_instance_valid(b) else 0.0])
