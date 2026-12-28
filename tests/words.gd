extends "res://tests/base.gd"
## The words on the screen: the line at the top left holds still, the camera mission says how and where, and the keys have the names they have
## on this keyboard.

func run() -> void:
	var me: Node3D = game.me
	var v: Dictionary = game.my()
	# the keys of a German and a French keyboard
	Settings.args["keys"] = "de"
	Settings.name_keys()
	check("a German keyboard: Z and Y change places", Settings.keys("Goggles (Z). Y: mark a spot") == "Goggles (Y). Z: mark a spot", Settings.keys("Goggles (Z). Y: mark a spot"))
	check("and nothing else does", Settings.keys("YOU could buy a ZIP LINE. B, then 7. Hold C. IT'S MY SHOP") == "YOU could buy a ZIP LINE. B, then 7. Hold C. IT'S MY SHOP")
	Settings.args["keys"] = "fr"
	Settings.name_keys()
	check("a French one: W is Z, A is Q", Settings.keys("W rows, A and D steer") == "Z rows, Q and D steer" and Settings.keys("W and S choose how high") == "Z and S choose how high" and Settings.keys("A") == "Q", Settings.keys("W rows, A and D steer"))
	check("a box of ammo stays a box of ammo", Settings.keys("A box of ammo for every gun. M. Pistol 22 scrap") == "A box of ammo for every gun. M. Pistol 22 scrap", Settings.keys("A box of ammo for every gun. M. Pistol 22 scrap"))
	Settings.args.erase("keys")
	Settings.name_keys()
	check("this keyboard's names are there again", Settings.keys("Press Z") == ("Press %s" % Settings.key_names.get("Z", "Z")))
	# the line at the top left: right at the edge of the plane's place, a step in and a step out, over and over
	v["pack"]["wood"] = 0
	Profile.data["tried"]["shop"] = true
	var pl: Node3D = game.plane
	var flips := 0
	var last := ""
	var raw := 0
	var raw_last := ""
	for i in 60:
		var at: Vector3 = pl.global_position + Vector3(0, 0, 16.6 if i % 2 == 0 else 17.4)
		at.y = game.world.ground(at.x, at.z) + 0.1
		me.global_position = at
		me.velocity = Vector3.ZERO
		await wait(0.1)
		var a: String = str(game.hud.says(v, me)[0])
		if a != last:
			flips += 1
			last = a
		a = str(game.hud._advice(v, me)[0])
		if a != raw_last:
			raw += 1
			raw_last = a
	check("standing where two of them meet, it makes up its mind", flips <= 3, [flips, "without holding still: %d" % raw, last])
	put(pl.global_position + Vector3(0, 0, 60.0))
	await wait(1.4)
	check("and when you've really left, it says something else", not str(game.hud.says(v, me)[0]).contains("PLANE"), game.hud.says(v, me))
	# it sends you to the old truck for scrap, and doesn't change its mind on the way
	var truck: Dictionary = game.world.trucks[-1]
	if truck.has("strip"):
		v["pack"]["scrap"] = 0
		var goal: Vector3 = game.hud.back_of(truck)
		put(pl.global_position + (goal - pl.global_position).normalized() * 9.0)
		await wait(0.9)
		var from: Vector3 = me.global_position
		var wrong: Array = []
		for i in 24:
			put(game.world.on_ground(from.lerp(goal, i / 26.0)))
			await wait(0.15)
			var a: Array = game.hud.says(v, me)
			if not str(a[0]).contains("PLANE") or a.size() < 4 or (a[3] as Vector3).distance_to(goal) > 1.0:
				wrong.append([i, a[0]])
		check("all the way to the old truck it says the same (%d m)" % int(from.distance_to(goal)), wrong.is_empty(), wrong)
	# the camera mission
	game.st["jobs"]["on"] = ["snap"]
	v["guns"] = ["pistol", "camera"]
	var s: Node3D = game.spawn_foe("clockjaw", spot(me.global_position.x - 120.0 * signf(me.global_position.x), me.global_position.z, 0.0))
	s.wait = 999.0
	await wait(0.3)
	var h: Array = game.jobs.hint("snap", me)
	check("it says which key the camera is", str(h[0]).contains("Press %d for the camera" % (me.owned().find("camera") + 1)), h)
	check("and which way to go, but not right under him", h.size() > 1 and (h[1] as Vector3).distance_to(s.global_position) > 35.0 and (h[1] as Vector3).distance_to(me.global_position) < 100.0, h)
	me.take("camera")
	await wait(0.4)
	check("with the camera in your hand: how to use it", str(game.jobs.hint("snap", me)[0]).contains("click takes the picture"), game.jobs.hint("snap", me))
	await clear()


func clear() -> void:
	clear_foes()
	await wait(0.1)
