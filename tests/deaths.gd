extends "res://tests/base.gd"
## The scenes of how you died: each one starts, runs to its end, says who it was, and gives you your eyes back.

const Death := preload("res://scripts/game/death.gd")

func run() -> void:
	var me: Node3D = game.me
	var v: Dictionary = game.my()
	var by := {"clockjaw": "Clockjaw", "faker": "a fake tree", "swallower": "The Swallower"}
	for k: String in GD.BEASTS:
		by[k] = GD.BEASTS[k]["by"]
	var one: Node3D = Death.new()
	check("there's a scene for every monster", by.keys().all(func(k: String) -> bool: return Death.LONG.has(k) and (one.has_method("_s_" + k) or Death.DeepDeath.LONG.has(k))))
	one.free()
	var bad_: Array = []
	var i := 0
	for k: String in by:
		i += 1
		put(spot(60.0 + 9.0 * (i % 5), 60.0 - 8.0 * (i / 5)))
		if GD.BEASTS.get(k, {}).get("cave", false):
			var caves: Node3D = game.world.caves
			put(caves.world(caves.caves[1]["spots"][0], 0.1) if not k in ["borer", "lurker"] else (caves.hall + Vector3(6, 0.1, 0) if k == "borer" else caves.landings[1]["boat"] + Vector3(-3, -1.0, 2)))
		v["pack"]["medikit"] = 0
		var f: Node3D = game.spawn_foe(k, spot(me.global_position.x + 3.0, me.global_position.z, 0.0)) if k != "swallower" else null
		if k == "lurker":
			f.global_position.y = me.global_position.y - 2.0
		if f:
			f.set("left", 99.0)
		await wait(0.1)
		game.hurt_person(me, 999.0, me.global_position + Vector3(3, 0, 0), by[k])
		await wait(0.15)
		var d: Node3D = game.death
		if d == null or d.kind != k or not d.cam.current or not game.killers.has(k):
			bad_.append([k, "no scene", game.killers])
			fresh()
			clear_foes()
			continue
		if f and is_instance_valid(f) and f.visible:
			bad_.append([k, "the real one's still in the picture"])
		var far := 0.0
		while game.death != null and d.t < d.length():
			await get_tree().physics_frame
			if is_instance_valid(d):
				far = maxf(far, d.cam.global_position.distance_to(d.at))
				if not d.cam.global_position.is_finite() or d.cam.global_position.y < game.world.ground(d.cam.global_position.x, d.cam.global_position.z) - 0.3:
					bad_.append([k, "the camera's under the ground at %.1f s" % d.t, d.cam.global_position])
					break
		if far > 40.0:
			bad_.append([k, "the camera's miles away", far])
		var t: float = await until(func() -> bool: return game.death == null, 9.0)
		if t < 0.0 or not me.cam.current:
			bad_.append([k, "it doesn't end", t])
		if f and is_instance_valid(f) and not f.visible:
			bad_.append([k, "the real one stays invisible"])
		clear_foes()
		fresh()
		game._over_t = 0.0
		game.hud.close_panel()          # (the end came at the same moment)
		me.busy = false
		await wait(0.1)
	check("%d scenes run from beginning to end" % by.size(), bad_.is_empty(), bad_)
	# a group
	put(spot(60, 60))
	for n in 3:
		game.spawn_foe("crawler", spot(61.5 + n * 0.8, 60.0))
	game.spawn_foe("bonehowl", spot(58, 60))
	game.hurt_person(me, 5.0, me.global_position, "the Bonehowl")
	game.hurt_person(me, 999.0, me.global_position + Vector3(1, 0, 0), "a crawler")
	await wait(0.2)
	check("a group is named as a group", GD.names_of(game.killers) == "3 Crawlers and the Bonehowl", GD.names_of(game.killers))
	check("and they're all in the scene", game.death != null and game.death.pack.size() >= 3, game.death.pack.size() if game.death else 0)
	await wait(1.0)
	await press("jump")
	await wait(0.1)
	check("Space skips it", game.death == null and me.cam.current and v["dead"])
	fresh()
	clear_foes()
	# back up in the middle of it
	v["pack"]["medikit"] = 1
	game.hurt_person(me, 999.0, me.global_position + Vector3(1, 0, 0), "a Grey")
	await wait(0.6)
	await press("use")
	await wait(0.2)
	check("a medikit brings you straight back", not v["dead"] and game.death == null and me.cam.current, v["dead"])
	fresh()
	Settings.deaths = false
	game.hurt_person(me, 999.0, me.global_position + Vector3(1, 0, 0), "Bigfoot")
	await wait(0.3)
	check("they can be switched off", game.death == null and v["dead"])
	fresh()
	Settings.deaths = true
	game.hurt_person(me, 999.0, me.global_position + Vector3(1, 0, 0), "a tree")
	await wait(0.3)
	check("driving into a tree isn't a monster", game.death == null and v["dead"])
	# the game isn't over until the scene is
	fresh()
	game._over_t = 0.0
	v["pack"]["medikit"] = 0
	game.hurt_person(me, 999.0, me.global_position + Vector3(1, 0, 0), "Clockjaw")
	await wait(6.0)
	check("the end waits for the scene", not game.st["over"] and game.death != null)
	var t: float = await until(func() -> bool: return game.st["over"], 8.0)
	await wait(0.3)
	check("then it's over, and says who got you", t >= 0.0 and game.death == null and game.hud.panel_kind == "over", t)
