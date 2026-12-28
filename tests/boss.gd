extends "res://tests/climber.gd"
## The Swallower: it swallows you, you run from it, you harpoon it, climb it, chop it, and hang its head on a hut.

func rear() -> void:                      # make it come up next to you, and wait until it's standing there
	b.shake = 0
	b.leaps = 0
	b._be(Swallower.UNDER, 0.2)
	await until(func() -> bool: return b.mode == Swallower.REAR, 14.0)


func run() -> void:
	Profile.data["book"] = {}
	var me: Node3D = game.me
	var v: Dictionary = game.my()
	put(spot(60, 60))
	# its day
	game.st["day"] = 9
	game.st["hour"] = 8.0
	Settings.args.erase("no-foes")
	await wait(0.3)
	check("nothing on day 9", not game.boss_day() and game.boss() == null and not "harpoon" in v["guns"])
	game.st["day"] = 10
	await wait(0.3)
	check("on day 10 the man in the mask gives you a harpoon gun", "harpoon" in v["guns"], v["guns"])
	check("and the screen says something's coming", str(game.hud._advice(v, me)[0]).contains("COMING"), game.hud._advice(v, me)[0])
	var s: Node3D = game.spawn_foe("clockjaw", spot(75, 60, 0.0))
	s.heard_at = me.global_position
	s._chase()
	game.st["hour"] = 8.6
	await wait(0.2)
	b = game.boss()
	check("The Swallower comes", b != null, game.foes.size())
	check("even Clockjaw runs from it", s.mode != Clockjaw.CHASE, s.mode)
	check("it's in your book", game.hud.book.knows("swallower"))
	Settings.args["no-foes"] = "1"
	for uid: int in game.foes.keys():
		if game.foes[uid] != b:
			game.remove_foe(game.foes[uid])
	# swallowed
	var t: float = await until(func() -> bool: return b.mode == Swallower.WARN, 12.0)
	check("it finds you, and the ground bulges", t >= 0.0 and b.global_position.distance_to(me.global_position) < 6.0, [t, b.global_position.distance_to(me.global_position)])
	check("the screen says run", str(game.hud._advice(v, me)[0]).begins_with("RUN"), game.hud._advice(v, me)[0])
	t = await until(func() -> bool: return b.mode == Swallower.LEAP, 3.0)
	check("stand still and it swallows you", v["hp"] < 100.0 and v["hp"] > 50.0, v["hp"])
	await wait(0.3)
	check("and spits you out again", Vector2(me.global_position.x - b.global_position.x, me.global_position.z - b.global_position.z).length() > 5.0)
	var top := 0.0
	for i in 60:
		await wait(0.05)
		top = maxf(top, b.model.c[0].y - game.world.ground(b.model.c[0].x, b.model.c[0].z))
	check("it leaps over the treetops", top > 20.0, top)
	t = await until(func() -> bool: return b.mode == Swallower.UNDER, 8.0)
	check("and dives back in", t >= 0.0, b.mode)
	# run for it
	fresh()
	b.leaps = 2
	b.left = 0.0
	b.global_position = me.global_position + Vector3(3, 0, 0)
	await until(func() -> bool: return b.mode == Swallower.WARN, 6.0)
	var away: Vector3 = me.global_position - b.global_position
	me.yaw = atan2(-away.x, -away.z) if Vector2(away.x, away.z).length() > 0.3 else 0.0
	Input.action_press("forward")
	Input.action_press("sprint")
	await until(func() -> bool: return b.mode == Swallower.LEAP, 3.0)
	await wait(0.2)
	Input.action_release("forward")
	Input.action_release("sprint")
	check("run, and it misses you", v["hp"] == 100.0, v["hp"])
	# climbing it
	put(spot(60, 60))
	fresh()
	await rear()
	check("it comes up and stays up", b.mode == Swallower.REAR and b.model.c[0].y - b.global_position.y > 9.0, [b.mode, b.model.c[0].y - b.global_position.y])
	b.take_hit(500.0, me.global_position, 1)
	check("bullets bounce off", b.hp == b.max_hp and str(game.hud._note[0]).contains("bounces"), b.hp)
	b._slam_t = 99.0
	t = await hook_on()
	check("the harpoon pulls you onto it", t >= 0.0, [t, me.hook, b.mode])
	check("with the axe in your hands", me.held == "axe", me.held)
	b._shake_t = 99.0
	await press("fire", 0.5)
	check("you have to climb first", b.hp == b.max_hp, b.hp)
	me.grip["ang"] = 2.9
	me.grip["u"] = 5.0
	await wait(0.1)
	check("not from its belly", not me.at_spot())
	t = await climb()
	check("W climbs to the glowing spot", t > 0.4 and me.at_spot() and me.global_position.y - game.world.ground(me.global_position.x, me.global_position.z) > 7.0, [t, me.grip, me.global_position.y])
	check("the screen says chop", str(game.hud._advice(v, me)[0]).begins_with("CHOP"), game.hud._advice(v, me)[0])
	await press("fire", 1.4)
	check("chopping hurts it", b.hp < b.max_hp, b.hp)
	# hold on
	b._shake_t = 0.0
	await until(func() -> bool: return b.shake == 1, 2.0)
	Input.action_press("jump")
	await until(func() -> bool: return b.shake == 2, 3.0)
	await until(func() -> bool: return b.shake == 0, 4.0)
	Input.action_release("jump")
	check("hold Space and you stay on", me.clinging())
	b._shake_t = 0.0
	await until(func() -> bool: return b.shake == 2, 3.0)
	t = await until(func() -> bool: return not me.clinging(), 1.4)
	check("don't, and it throws you off", t >= 0.0, t)
	await until(func() -> bool: return me.is_on_floor(), 5.0)
	check("falling off doesn't hurt", v["hp"] == 100.0, v["hp"])
	# a third at a time
	b.left = 60.0
	b.shake = 0
	b._shake_t = 99.0
	b._slam_t = 99.0
	await hook_on()
	b._shake_t = 99.0
	await climb()
	Input.action_press("fire")
	t = await until(func() -> bool: return b.stage == 1, 12.0)
	Input.action_release("fire")
	check("after a third it dives, angrier", t >= 0.0 and b.mode == Swallower.SINK, [t, b.hp, b.mode])
	await wait(0.4)
	check("and you're thrown clear", not me.clinging() and me.global_position.y > game.world.ground(me.global_position.x, me.global_position.z) - 0.5)
	check("how hurt it is, is kept", absf(game.st["boss"]["hp"] - 0.667) < 0.01, game.st["boss"]["hp"])
	# its head comes down
	put(spot(60, 60))
	await rear()
	fresh()
	b.left = 30.0
	put(game.world.on_ground(b.global_position + Vector3(9, 0, 0)) + Vector3(0, 0.1, 0))
	b._slam_t = 0.0
	t = await until(func() -> bool: return b.mode == Swallower.SLAM, 3.0)
	await until(func() -> bool: return b.mode != Swallower.SLAM or v["hp"] < 100.0, 3.0)
	check("stand in front of it and its head comes down on you", v["hp"] < 100.0, [t, v["hp"]])
	# riding it over the trees
	fresh()
	b._be(Swallower.LEAP)
	b.prog = 24.0
	me.grip = {"uid": b.uid, "u": 9.0, "ang": 0.0, "t": 0.0, "slip": 0.0}
	await wait(1.2)
	check("hold on, and it takes you over the trees", me.clinging() and me.global_position.y - game.world.ground(me.global_position.x, me.global_position.z) > 12.0, me.global_position.y)
	t = await until(func() -> bool: return not me.clinging(), 7.0)
	check("you're thrown off before it goes under", t >= 0.0 and me.global_position.y > game.world.ground(me.global_position.x, me.global_position.z) - 0.5, t)
	# the end of it
	await until(func() -> bool: return me.is_on_floor(), 5.0)
	await rear()
	fresh()
	b.stage = 2
	b.hp = 9.0
	b.left = 60.0
	b._shake_t = 99.0
	b._slam_t = 99.0
	await hook_on()
	b._shake_t = 99.0
	await climb()
	Input.action_press("fire")
	t = await until(func() -> bool: return b.mode == Swallower.DYING, 6.0)
	Input.action_release("fire")
	check("the last chop", t >= 0.0, [b.hp, b.mode])
	t = await until(func() -> bool: return b.mode == Swallower.DEAD, 8.0)
	check("down it comes", t >= 0.0 and b.model.c[0].y - game.world.ground(b.model.c[0].x, b.model.c[0].z) < 4.0, b.model.c[0].y)
	check("you've got its head, and lots of scrap", game.st["heads"] == 1 and game.bags.size() >= 3, [game.st["heads"], game.bags.size()])
	check("it'll be back in 10 days", game.st["boss"]["due"] == 20 and not game.boss_day())
	check("its secret's in your book", game.hud.book.secret("swallower"))
	game.remove_foe(b)
	# its head on a hut
	var at := spot(40, 40, 0.0)
	var hut: int = game.add_build("hut", at, 0.0, -1)
	put(Builds.world(game.builds[hut], Vector3(0.45, 0.4, 3.4)))
	await wait(0.4)
	look_at(Builds.world(game.builds[hut], Vector3(0.45, 1.75, 2.05)))
	await wait(0.1)
	check("E at the door", me.target.get("kind", "") == "trophy", me.target)
	await press("use")
	await wait(0.2)
	check("hangs its head there", game.builds[hut].get("head", false) and game.st["heads"] == 0 and game.builds[hut]["node"].has_node("Head"))
	check("you're safe near it", game.scared(at + Vector3(20, 0, 0)) and not game.scared(at + Vector3(40, 0, 0)) and not game.reachable(me))
	var c: Node3D = game.spawn_foe("crawler", spot(at.x + 20, at.z, 0.1))
	s = game.spawn_foe("clockjaw", spot(at.x - 26, at.z, 0.0))
	s.heard_at = me.global_position
	s._chase()
	await wait(5.0)
	check("a crawler runs away from it", Vector2(c.global_position.x - at.x, c.global_position.z - at.z).length() > 28.0, c.global_position.distance_to(at))
	check("and so does Clockjaw", s.mode == Clockjaw.WANDER and Vector2(s.global_position.x - at.x, s.global_position.z - at.z).length() > 28.0, [s.mode, s.global_position.distance_to(at)])
	game._save()
	var d: Dictionary = Profile.read_save()
	check("it's saved", d["builds"][0][5] == true and d["st"]["boss"]["due"] == 20)
	Profile.data["book"] = {}
	Profile.save()
