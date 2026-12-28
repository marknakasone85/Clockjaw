extends "res://tests/citybase.gd"
## The giant zombie, from the first fuel can to the last flame.

func run() -> void:
	await go_there(10.0)
	var me: Node3D = game.me
	var v: Dictionary = game.my()
	var s: Dictionary = game.st["city"]
	var g := giant()
	var sq := City.world(City.SQUARE)
	await wait(0.3)
	check("he's asleep in the square", g.mode == Giant.SLEEP and g.global_position.distance_to(sq) < 0.5, g.mode)
	v["guns"] = ["pistol", "rifle"]
	v["ammo"] = {"pistol": 200, "rifle": 600}
	# too early
	put(sq + Vector3(17, 0.1, 0))
	me.take("rifle")
	await wait(0.6)
	look_at(g.global_position + Vector3(0, 2.0, 0))
	await wait(0.1)
	await press("fire", 0.03)
	await wait(0.2)
	check("bullets just sink in, and he wakes up", g.hp == g.max_hp and g.mode == Giant.WAKE, [g.hp, g.mode])
	check("he comes after you", await until(func() -> bool: return g.mode == Giant.FIGHT, 4.0) >= 0.0)
	check("the screen says run", str(says()[0]).contains("GIANT"), says())
	var away := City.world(Vector2(99, 100), 0.1)
	put(away)
	check("lose him, and he goes back to bed", await until(func() -> bool:
		fresh()
		put(away)
		return g.mode == Giant.SLEEP, 130.0) >= 0.0, [g.mode, City.local(g.global_position)])
	# fuel cans, with the screen's help
	Profile.data["tried"]["shop"] = true
	game.hud.atlas.met[0] = true
	game.add_build("hut", City.world((city.houses[0]["lo"] + city.houses[0]["hi"]) * 0.5, 7.0), 0.0, -1)
	v["guns"].append("flamer")
	v["ammo"]["flamer"] = 480
	v["pack"]["fuel"] = 0
	v["pack"]["scrap"] = 60
	s["people"] = [-1, -1, -1]
	put(City.world(Vector2(3, 30), 0.1))
	await wait(0.2)
	check("the screen sends you for fuel cans", str(says()[0]).contains("FUEL") and says().size() == 4, says())
	var n := 0
	while int(v["pack"]["fuel"]) < 3 and n < 9:
		var can: int = range(city.cans.size()).filter(func(i: int) -> bool: return not i in s["cans"])[0]
		await at_it("can", can, city.cans[can])
		await press("use")
		n += 1
	check("three at a time", int(v["pack"]["fuel"]) == 3 and n == 3, [v["pack"]["fuel"], n])
	# the ring
	for i in 6:
		if int(v["pack"]["fuel"]) == 0:
			v["pack"]["fuel"] = 3
		var spots: Array = range(6).filter(func(k: int) -> bool: return int(s["ring"][k]) == 0)
		if i == 0:
			check("then to the square, quietly", str(says()[0]).contains("RING"), says())
		check("room for barrel %d" % (i + 1), await at_it("barrel", spots[0], city.ring[spots[0]]), me.target)
		Input.action_press("crouch")
		await press("use", 2.0)
		Input.action_release("crouch")
		if int(s["ring"][spots[0]]) != 1:
			check("(it's there)", false, [s["ring"], g.mode])
	check("the ring's closed, and he can't get out", life.ring_closed() and g.mode == Giant.TRAPPED, [s["ring"], g.mode])
	check("it cost 24 scrap and 6 cans", int(v["pack"]["scrap"]) == 36, v["pack"])
	put(sq + Vector3(12, 0.1, 3))
	await wait(0.2)
	check("get back!", str(says()[0]).contains("BACK"), says())
	var at := g.global_position
	put(sq + Vector3(27, 0.1, 6))
	fresh()
	await wait(3.0)
	check("he stays in the ring", g.global_position.distance_to(at) < 0.2)
	check("then: shoot a barrel", str(says()[0]).contains("SHOOT A BARREL"), says())
	fresh()
	me.take("rifle")
	await wait(0.6)
	var hit := false
	for i in 6:
		look_at(city.ring[i] + Vector3(0, 0.5, 0))
		await wait(0.06)
		var r: Dictionary = me.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(me.cam.global_position, city.ring[i] + Vector3(0, 0.5, 0), 1))
		if not r.is_empty() and (r["collider"] as Object).has_meta("barrel"):
			await press("fire", 0.03)
			hit = true
			break
	await wait(0.2)
	check("one shot, and all six blow up", hit and s["ring"] == [2, 2, 2, 2, 2, 2] and int(s["giant"]) == 1, [hit, s["ring"]])
	check("now he can be hurt", g.mode == Giant.BLAST and g.hurtable())
	# shooting him
	var t := 0.0
	var down := 0
	while g.mode != Giant.FALLEN and t < 200.0:
		if v["hp"] < 60.0:
			fresh()
			down += 1
		var o: Vector3 = (me.global_position - g.global_position) * Vector3(1, 0, 1)
		if o.length() < 11.0:                       # keep away from him
			put(City.world(Vector2(city.nearest_free(City.local(g.global_position) + Vector2(o.x, o.z).normalized().rotated(0.35) * 19.0)), 0.1))
		look_at(g.global_position + Vector3(0, 5.6, 0))
		Input.action_press("fire")
		await wait(0.25)
		t += 0.25
		if v["ammo"]["rifle"] < 60:
			v["ammo"]["rifle"] = 300
	Input.action_release("fire")
	check("you can shoot him down (%d s with a rifle)" % int(t), g.mode == Giant.FALLEN and t > 12.0, [t, g.hp, down])
	check("he called for help", game.foes.values().any(func(f: Node3D) -> bool: return f.kind == "zombie"))
	check("the screen says burn him", str(says()[0]).contains("BURN"), says())
	# too slow, and he gets up
	put(City.world(Vector2(99, 100), 0.1))
	g.left = 0.4
	await wait(1.0)
	check("wait too long and he gets up again", g.mode == Giant.FIGHT and g.hp < g.max_hp * 0.4, [g.mode, g.hp])
	g.take_hit(99999.0, me.global_position, me.id)
	check("down again", g.mode == Giant.FALLEN)
	for f: Node3D in game.foes.values():
		if f.kind == "zombie":
			game.remove_foe(f)
	var z: Node3D = game.spawn_foe("zombie", City.world(Vector2(city.nearest_free(Vector2(53, -40)))))
	# fire
	fresh()
	put(City.world(Vector2(city.nearest_free(City.local(g.global_position) + Vector2(6.5, 0))), 0.1))
	me.take("flamer")
	await wait(0.6)
	Input.action_press("fire")
	var burn: float = await until(func() -> bool:
		look_at(g.global_position + Vector3(0, 1.2, 0))
		return g.mode == Giant.BURN, 9.0)
	Input.action_release("fire")
	check("the flamethrower sets him alight", burn >= 0.0, [burn, g.heat, g.mode])
	check("he burns, and the life goes out of him", await until(func() -> bool: return bool(s["clean"]), 9.0) >= 0.0)
	await wait(0.3)
	check("everybody sees it", life.scene() and me.cam.global_position.distance_to(life.camera().origin) < 0.1)
	check("the fire goes through the streets and takes every zombie", await until(func() -> bool: return not is_instance_valid(z) or z.mode in [Zombie.BURN, Zombie.DOWN], 14.0) >= 0.0)
	await until(func() -> bool: return not life.scene(), 20.0)
	check("then the sun's out", life.fresh_air() == 1.0 and game.world.clean == 1.0)
	check("ticked off, and there's a prize", preload("res://scripts/game/goals.gd").done("giant") and int(v["pack"]["scrap"]) >= 100, v["pack"]["scrap"])
	life.stock()
	await wait(2.0)
	check("no more zombies, for good", life.want() == 0 and not game.foes.values().any(func(f: Node3D) -> bool: return f.kind == "zombie" and f.mode != Zombie.DOWN and f.mode != Zombie.BURN))
	check("the screen says it's yours", str(says()[0]).contains("YOURS"), says())
	game._save()
	check("it's in the save", bool(Profile.read_save()["st"]["city"]["clean"]))
