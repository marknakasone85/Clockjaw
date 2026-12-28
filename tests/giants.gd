extends "res://tests/base.gd"
## The big creatures: the Searchlight, Long Legs, the Stag and the Fake Tunnel.
const Beast := preload("res://scripts/game/beast.gd")


func clear() -> void:
	for uid: int in game.foes.keys():
		game.remove_foe(game.foes[uid])
	fresh()
	await wait(0.1)


func run() -> void:
	var me: Node3D = game.me
	var v: Dictionary = game.my()
	game.st["hour"] = 23.0
	# the Searchlight: over the open clearing by the elevator, where nothing's in the way
	put(Vector3(3.5, 0.1, 9.0))
	var l: Node3D = game.spawn_foe("searchlight", spot(3.5, -12, 0.0))
	l.wait = 999.0
	l.yaw = 0.0
	await wait(0.6)
	Input.action_press("sprint")
	Input.action_press("forward")
	me.yaw = PI * 0.5
	await wait(0.4)
	Input.action_release("sprint")
	Input.action_release("forward")
	game.noise("gun", me.global_position, me.id)
	await wait(0.3)
	check("the Searchlight is deaf", l.mode == Clockjaw.WANDER, l.mode)
	put(Vector3(3.5, 0.1, 9.0))
	l.yaw = PI
	var t: float = await until(func() -> bool: return l.mode == Clockjaw.CHASE, 14.0)
	check("but it sees you in its light", t >= 0.0, [l.mode, l.seen_t])
	check("you've met it", game.st["met"].has("searchlight"))
	l.take_hit(20.0, me.global_position, 1, true)
	await wait(0.2)
	check("shoot the lamp and it's blind", l.blind > 5.0 and l.mode != Clockjaw.CHASE and l.flags & 16 != 0, [l.blind, l.mode])
	await clear()
	# long legs
	var tree := -1
	for id: int in game.world.trees_near(Vector3(40, 0, 60), 50.0):
		if game.world.holds(id):
			tree = id
			break
	var th: int = game.add_build("treehouse", game.world.tree_pos[tree], 0.0, tree)
	put(Builds.world(game.builds[th], Vector3(1.0, GD.TREE_FLOOR + 0.2, 0.3)))
	await wait(0.4)
	var tp: Vector3 = game.world.tree_pos[tree]
	var g: Node3D = game.spawn_foe("longlegs", spot(tp.x + 22, tp.z, 0.0))
	t = await until(func() -> bool: return v["hp"] < 100.0, 14.0)
	check("Long Legs reaches into the tree house", t >= 0.0, [v["hp"], g.mode, g.global_position.distance_to(tp)])
	check("standing up tall to do it", g.mode == Beast.SPECIAL and g.model.high > 6.0, [g.mode, g.model.high])
	for i in 5:
		g.take_hit(40.0, me.global_position, 1)
	check("hurt it enough and it goes", g.mode == Beast.BACK, g.mode)
	fresh()
	var hp := Vector3.ZERO
	for i in 3000:
		var a := i * 0.7
		var q := Vector3(-50 + cos(a) * i * 0.03, 0, 60 + sin(a) * i * 0.03)
		if game.cant_build("hut", q, 0.0, -1) == "":
			hp = q
			break
	hp.y = game.hut_height("hut", hp, 0.0)
	var hut: int = game.add_build("hut", hp, 0.0, -1)
	put(Builds.world(game.builds[hut], Vector3(0.4, 0.3, 0.4)))
	g.global_position = spot(hp.x + 12, hp.z, 0.0)
	g.mode = Beast.CALM
	g.goal = g.global_position
	await wait(5.0)
	check("but it can't get you in a hut", v["hp"] == 100.0, v["hp"])
	await clear()
	# the stag
	game.st["hour"] = 12.0
	put(Vector3(5.5, 0.1, 8.5))
	var s: Node3D = game.spawn_foe("stag", spot(-13, 9.5, 0.0))
	s.goal = s.global_position
	t = await until(func() -> bool: return s.mode == Beast.WIND, 4.0)
	check("the Stag sees you and lowers its head", t >= 0.0, s.mode)
	t = await until(func() -> bool: return s.mode == Beast.SPECIAL, 3.0)
	check("then it charges", t > 0.8, "%.1f s" % t)
	t = await until(func() -> bool: return v["hp"] < 100.0, 3.0)
	check("stand there and it hits you hard", t >= 0.0 and v["hp"] < 75.0, v["hp"])
	await until(func() -> bool: return s.mode == Beast.CALM, 6.0)
	fresh()
	put(Vector3(5.5, 0.1, 8.5))
	s.global_position = spot(-13, 9.5, 0.0)
	s.goal = s.global_position
	s.left = 0.0
	await until(func() -> bool: return s.mode == Beast.SPECIAL, 6.0)
	put(Vector3(5.5, 0.1, 13.5))
	var before: int = game.world.cut.size()
	await until(func() -> bool: return s.mode == Beast.BACK, 6.0)
	check("jump aside and it misses", v["hp"] == 100.0, v["hp"])
	for i in 6:                                  # through the trees
		if game.world.cut.size() > before:
			break
		s.global_position = spot(30.0, 50.0 + i * 6.0, 0.0)
		s.dir = Vector3.RIGHT
		s.yaw = -PI * 0.5
		s.mode = Beast.SPECIAL
		s.left = 2.2
		await wait(2.4)
	check("it runs right through trees", game.world.cut.size() > before, game.world.cut.size() - before)
	await clear()
	# the Fake Tunnel
	var w: Node3D = game.spawn_foe("worm", spot(0, 40, 0.0))
	w.yaw = 0.0
	put(spot(0, 28))
	await wait(1.5)
	check("the Fake Tunnel lies still, like a tunnel", w.mode == Beast.CALM and w.model._out == 0.0, w.mode)
	put(w.global_position + Vector3(0, 0.3, 0.5))
	t = await until(func() -> bool: return v["hp"] < 100.0, 2.0)
	check("walk in and it bites", t >= 0.0 and v["hp"] < 62.0, v["hp"])
	await wait(0.5)
	check("and spits you out", (me.global_position - w.global_position).z < -5.0, me.global_position - w.global_position)
	for i in 6:
		w.take_hit(40.0, me.global_position, 1)
	check("shoot it enough and it's gone", w.mode == Beast.DOWN, w.mode)
	await until(func() -> bool: return game.foes.is_empty(), 5.0)
	check("with scrap where it lay", game.bags.values().any(func(b: Dictionary) -> bool: return b["has"].get("scrap", 0) >= 18), game.bags.size())
	# bigfoot's present
	game.st["met"]["bigfoot"] = 2
	game.st["day"] = 5
	for i in 20:
		game._gift()
	check("Bigfoot leaves you wood if you've been nice", game.bags.values().any(func(b: Dictionary) -> bool: return b["has"].get("wood", 0) == GD.GIFT), game.bags.size())
