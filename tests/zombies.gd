extends "res://tests/citybase.gd"
## Zombies: slow by day, fast at night, no good at climbing, and fire's the end of them.

func one(at: Vector2) -> Node3D:
	var z: Node3D = game.spawn_foe("zombie", City.world(Vector2(city.nearest_free(at))))
	return z


func run() -> void:
	await go_there(12.0)
	var me: Node3D = game.me
	var v: Dictionary = game.my()
	# by day
	put(City.world(Vector2(0, 20), 0.1))
	var z := one(Vector2(0, 8))
	z.yaw = PI
	check("it sees you, and comes", await until(func() -> bool: return z.mode == Zombie.HUNT, 3.0) >= 0.0, z.mode)
	var from := z.global_position
	await wait(2.0)
	var day: float = from.distance_to(z.global_position) / 2.0
	check("slowly: you can walk away from it", day > 0.7 and day < 2.2, day)
	check("the screen says what to do, and where a ladder is", str(says()[0]).contains("ZOMBIES") and says().size() == 4, says())
	check("it gets you if you stand still", await until(func() -> bool: return v["hp"] < 100.0, 14.0) >= 0.0, v["hp"])
	check("one bite isn't much", v["hp"] > 80.0, v["hp"])
	# up a ladder
	var l: Dictionary = city.ladders[0]
	await climb(l)
	fresh()
	put(Builds.world(l, Vector3(0, float(l["high"]) + 0.1, -1.2)))
	z.global_position = City.world(Vector2(city.nearest_free(City.local(l["pos"]) + Vector2(3, 3))))
	z._be(Zombie.HUNT)
	z.prey = me
	await wait(9.0)
	check("up here it can't get at you", v["hp"] == 100.0 and z.global_position.y < 0.1 and z.mode == Zombie.WAIT, [v["hp"], z.mode])
	check("the screen tells you they're waiting", game.hud._asides(v, me).any(func(e: Array) -> bool: return str(e[0]).contains("waiting")), game.hud._asides(v, me))
	game.remove_foe(z)
	# at night
	game.st["hour"] = 23.0
	put(City.world(Vector2(0, 40), 0.1))
	z = one(Vector2(0, 16))
	z.yaw = PI
	await until(func() -> bool: return z.mode == Zombie.HUNT, 4.0)
	from = z.global_position
	await wait(1.5)
	var night: float = from.distance_to(z.global_position) / 1.5
	check("at night it runs: faster than you walk, a bit slower than you run", night > GD.WALK + 0.8 and night < GD.SPRINT + 0.1, night)
	game.remove_foe(z)
	# round the houses
	game.st["hour"] = 12.0
	put(City.world(Vector2(53, 0), 0.1))
	z = one(Vector2(-53, 0))
	game.noise("gun", me.global_position, 1)
	check("it hears a shot", z.mode == Zombie.SEEK, z.mode)
	z._be(Zombie.SEEK, 200.0)
	var t: float = await until(func() -> bool:
		if z.mode == Zombie.CALM:
			z.hear(me.global_position, "gun", 1)
		return z.global_position.distance_to(me.global_position) < 6.0, 130.0)
	check("and finds its way to it, round the houses", t >= 0.0, [t, z.global_position.distance_to(me.global_position)])
	game.remove_foe(z)
	# bullets and the axe
	fresh()
	put(City.world(Vector2(2, 20), 0.1))
	z = one(Vector2(2, 12))
	z.set_process(false)
	await wait(0.2)
	me.take("pistol")
	await wait(0.5)
	var n := 0
	while z.mode != Zombie.DOWN and n < 12:
		look_at(z.global_position + Vector3(0, 1.62, 0))
		await wait(0.05)
		await press("fire", 0.03)
		await wait(0.2)
		n += 1
	check("a shot in the head or two, and it's down", z.mode == Zombie.DOWN and n <= 3, n)
	z = one(Vector2(2, 18))
	me.take("axe")
	await wait(0.6)
	n = 0
	while z.mode != Zombie.DOWN and n < 12:
		z.global_position = City.world(Vector2(2, 18.4))
		look_at(z.global_position + Vector3(0, 1.1, 0))
		await press("fire", 0.1)
		await wait(0.6)
		n += 1
	check("the axe works too", z.mode == Zombie.DOWN and n <= 5, n)
	# fire
	clear_foes()
	fresh()
	put(City.world(Vector2(2, 20), 0.1))
	v["guns"].append("flamer")
	v["ammo"]["flamer"] = 240
	var pack: Array = []
	for i in 6:
		pack.append(one(Vector2(1.0 + i * 0.9, 12.0 - 0.7 * (i % 2))))
	me.take("flamer")
	await wait(0.6)
	look_at(pack[1].global_position + Vector3(0, 1.0, 0))
	await press("fire", 0.8)
	check("the flamethrower sets them alight", pack.any(func(q: Node3D) -> bool: return q.mode in [Zombie.BURN, Zombie.DOWN]), pack.map(func(q: Node3D) -> int: return q.mode))
	await until(func() -> bool: return pack.all(func(q: Variant) -> bool: return not is_instance_valid(q) or q.mode in [Zombie.BURN, Zombie.DOWN]), 9.0)
	var out: int = pack.filter(func(q: Variant) -> bool: return not is_instance_valid(q) or q.mode in [Zombie.BURN, Zombie.DOWN]).size()
	check("and the fire jumps from one to the next", out >= 4, out)
	await wait(4.0)
	check("they burn up", pack.filter(func(q: Variant) -> bool: return is_instance_valid(q) and not q.mode in [Zombie.BURN, Zombie.DOWN]).size() <= 2)
	clear_foes()
	fresh()
	game.things.append({"what": "flare", "pos": me.global_position, "left": 30.0, "who": 1, "beat": 0.0})
	z = one(Vector2(2, 10))
	z._be(Zombie.HUNT)
	z.prey = me
	await wait(9.0)
	check("they won't come near a flare", v["hp"] == 100.0 and z.global_position.distance_to(me.global_position) > 3.0, [v["hp"], z.global_position.distance_to(me.global_position)])
	game.things.clear()
	clear_foes()
	# the crossbow's silent
	v["guns"].append("crossbow")
	v["ammo"]["crossbow"] = 10
	z = one(Vector2(2, 2))
	z.yaw = 0.0
	var far := one(Vector2(2, -12))
	far.yaw = 0.0
	me.take("crossbow")
	await wait(0.6)
	look_at(z.global_position + Vector3(0, 1.0, 0))
	await wait(0.05)
	await press("fire", 0.03)
	await wait(0.3)
	check("one bolt does it, and nobody hears", z.mode == Zombie.DOWN and far.mode == Zombie.CALM, [z.mode, far.mode])
	clear_foes()
	# how many there are
	life.stock()
	await wait(0.3)
	var many: int = game.foes.values().filter(func(f: Node3D) -> bool: return f.kind == "zombie").size()
	check("a dozen or so by day, out of sight", many >= 9 and many <= 14 and game.foes.values().all(func(f: Node3D) -> bool: return f.kind != "zombie" or f.global_position.distance_to(me.global_position) > 24.0), many)
	game.st["hour"] = 22.0
	life.stock()
	many = game.foes.values().filter(func(f: Node3D) -> bool: return f.kind == "zombie").size()
	check("and more at night", many >= 17, many)
	var t0 := Time.get_ticks_usec()
	await wait(4.0)
	print("FACT %d zombies: %.2f ms for each picture, everything included" % [many, (Time.get_ticks_usec() - t0) / 1000.0 / 240.0])
