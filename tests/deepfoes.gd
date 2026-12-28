extends "res://tests/cavebase.gd"
## What lives in the caves: one thing at a time.


func run() -> void:
	begin()
	var me: Node3D = game.me
	var v: Dictionary = game.my()
	var room: Vector2 = caves.caves[1]["spots"][0]
	# ---- the ceiling crawler
	inside(room)
	me.light_on = false
	await wait(0.3)
	clear_foes()
	var h: Node3D = alone("hanger", caves.caves[1]["spots"][1])
	h.mode = Deep.HUNT
	check("the crawler's on the roof", h.global_position.y > caves.floor_at(Caves.local(h.global_position)) + 1.8, h.global_position.y - caves.floor_at(Caves.local(h.global_position)))
	check("in the dark it comes", await until(func() -> bool: return Vector2(h.global_position.x - me.global_position.x, h.global_position.z - me.global_position.z).length() < 1.5, 20.0) >= 0.0)
	check("and drops on you", await until(func() -> bool: return v["hp"] < 100.0, 8.0) >= 0.0, v["hp"])
	check("the screen says shine your light up", str(says()[1]).to_upper().contains("UP") or str(says()[0]).contains("CEILING"), says())
	fresh()
	h._stand(Vector2(caves.nearest_free(room + Vector2(5, 0))), true)
	h._be(Deep.HUNT)
	me.light_on = true
	look_at(h.global_position)
	check("shine on it, and it goes", await until(func() -> bool: return h.mode == Deep.BACK, 1.5) >= 0.0, h.mode)
	var before: float = h.global_position.distance_to(me.global_position)
	await wait(1.5)
	check("... away from you", h.global_position.distance_to(me.global_position) > before + 1.5, [before, h.global_position.distance_to(me.global_position)])
	h.take_hit(999.0, me.global_position, me.id)
	check("you can beat it", h.mode == Deep.DOWN)
	clear_foes()
	me.light_on = false
	fresh()
	# ---- the lost miner
	inside(room)
	var m: Node3D = alone("miner", room + Vector2(-6, 0))
	m.yaw = PI * 0.5                             # (his back to you)
	m._be(Deep.REST, 30.0)
	m.t = PI / 0.7
	var here := me.global_position
	await wait(1.0)
	check("behind his back he doesn't see you", m.mode == Deep.REST or m.mode == Deep.WALK, m.mode)
	m._stand(Vector2(caves.nearest_free(room + Vector2(-6, 0))))
	m._be(Deep.REST, 30.0)
	m.yaw = -PI * 0.5
	check("in his light, he does", await until(func() -> bool: return m.mode in [Deep.WIND, Deep.HUNT], 2.0) >= 0.0, m.mode)
	check("the screen says so", str(says()[0]).contains("MINER"), says())
	check("he hits you", await until(func() -> bool: return v["hp"] < 100.0, 6.0) >= 0.0, v["hp"])
	fresh()
	put(caves.world(caves.caves[1]["e"] + Vector2(2, 0), 0.1))
	check("out of sight, he gives up", await until(func() -> bool: return m.mode in [Deep.SEEK, Deep.REST, Deep.WALK], 25.0) >= 0.0, m.mode)
	m.take_hit(999.0, me.global_position, me.id)
	clear_foes()
	fresh()
	# ---- the stone man
	v["guns"].append("pick")
	var c2: Dictionary = caves.caves[2]
	inside(c2["e"] + Vector2(3, 0))
	await wait(0.3)
	clear_foes()
	var rock := -1
	for o: int in c2["ores"]:
		if caves.ores[o]["stone"]:
			rock = o
	await at_it("ore", rock, caves.ores[rock]["pos"] + Vector3(0, 0.35, 0))
	check("he looks like any other rock with gold in it", str(me.target.get("text", "")).contains("gold"), me.target)
	game.do("mine", rock)
	await wait(0.2)
	var s: Node3D = null
	for f: Node3D in game.foes.values():
		if f.kind == "stoneman":
			s = f
	check("until you hit him", s != null and deep.gone(rock))
	await wait(2.0)
	var hp: float = s.hp
	s.take_hit(30.0, me.global_position, me.id)
	check("bullets hardly hurt him", hp - s.hp < 10.0, hp - s.hp)
	hp = s.hp
	s.struck(GD.PICK["dmg"], me.global_position, me.id)
	check("the pickaxe does", hp - s.hp > 150.0, hp - s.hp)
	put(caves.world(c2["e"] + Vector2(1, 0), 0.1))
	check("walk away and he sits down again", await until(func() -> bool: return not deep.gone(rock), 45.0) >= 0.0)
	check("... and he's a rock", not game.foes.values().any(func(f: Node3D) -> bool: return f.kind == "stoneman"))
	clear_foes()
	fresh()
	# ---- bats
	inside(room)
	var b: Node3D = alone("bats", room + Vector2(2, 0))
	await wait(3.0)
	check("the bats sleep", b.mode == Deep.REST and v["hp"] == 100.0)
	for i in 3:
		game.noise("mine", me.global_position, me.id)
	await wait(0.3)
	check("a few hits only make them restless", b.mode == Deep.REST and b.stir > 0.2, b.stir)
	game.noise("gun", me.global_position, me.id)
	check("a shot wakes them", await until(func() -> bool: return b.mode == Deep.HUNT, 1.0) >= 0.0)
	check("they bite", await until(func() -> bool: return v["hp"] < 100.0, 5.0) >= 0.0, v["hp"])
	game.things.append({"what": "flare", "pos": me.global_position, "left": 20.0, "who": 1, "beat": 0.0})
	check("a flare gets rid of them", await until(func() -> bool: return b.mode in [Deep.BACK, Deep.REST], 3.0) >= 0.0)
	game.things.clear()
	check("they go back to sleep", await until(func() -> bool: return b.mode == Deep.REST, 12.0) >= 0.0)
	check("and it wasn't the end of you", v["hp"] > 70.0, v["hp"])
	clear_foes()
	fresh()
	# ---- who lives where, and when nobody's there
	Settings.args.erase("no-foes")
	for i in 4:
		deep.fill(i)
	var kinds := {}
	for f: Node3D in game.foes.values():
		kinds[f.kind] = int(kinds.get(f.kind, 0)) + 1
	check("everybody's at home", kinds.size() == 6 - 1 + 0 and kinds.get("borer", 0) == 1 and kinds.get("lurker", 0) == 1, kinds)
	Settings.args["no-foes"] = "1"
	clear_foes()
