extends "res://tests/base.gd"
## The small creatures: each one does its own thing, and can be beaten.
const Beast := preload("res://scripts/game/beast.gd")


## An open bit of ground with nobody else about.
func open(x: float, z: float) -> Vector3:
	for i in 900:
		var a := i * 0.8
		var at := Vector3(x + cos(a) * i * 0.06, 0, z + sin(a) * i * 0.06)
		if game.world.trees_near(at, 4.6).is_empty() and game.world.trees_near(at + Vector3(0, 0, -8), 2.6).is_empty():
			return game.world.on_ground(at)
	return spot(x, z)


func clear() -> void:
	for uid: int in game.foes.keys():
		game.remove_foe(game.foes[uid])
	fresh()
	await wait(0.1)


func beat(f: Node3D) -> bool:
	for i in 60:
		if not is_instance_valid(f) or f.mode == Beast.DOWN:
			return true
		f.take_hit(40.0, game.me.global_position, game.me.id)
		await wait(0.03)
	return not is_instance_valid(f) or f.mode == Beast.DOWN


func run() -> void:
	var me: Node3D = game.me
	var v: Dictionary = game.my()
	var at := open(60, 60)
	# crawlers: a noise brings them
	put(at)
	game.st["hour"] = 22.0
	var c: Node3D = game.spawn_foe("crawler", spot(at.x + 24, at.z, 0.1))
	c.left = 99.0
	await wait(0.6)
	check("a crawler minds its own business", c.mode == Beast.CALM, c.mode)
	game.noise("gun", me.global_position, me.id)
	check("a shot, and it comes running", c.mode == Beast.STALK, c.mode)
	var t: float = await until(func() -> bool: return v["hp"] < 100.0, 12.0)
	check("it gets to you and claws", t >= 0.0, v["hp"])
	check("beating it leaves scrap", await beat(c) and game.bags.size() == 1, game.bags.size())
	await clear()
	# the copycat
	var k: Node3D = game.spawn_foe("copycat", spot(at.x, at.z - 20, 0.1))
	put(at)
	k.cry_t = 0.3
	await wait(0.8)
	check("the Copycat calls out in a voice", game.hud._msgs.any(func(m: Array) -> bool: return str(m[0]).begins_with("Somebody:")), game.hud._msgs)
	check("and waits", k.mode == Beast.CALM, k.mode)
	put(k.global_position + Vector3(0, 0.1, 6.0))
	t = await until(func() -> bool: return k.mode == Beast.HUNT, 2.0)
	check("go and look, and it jumps out", t >= 0.0, k.mode)
	check("you've met it", game.st["met"].has("copycat"), game.st["met"])
	check("it can be beaten", await beat(k))
	await clear()
	# the pale watcher
	game.st["hour"] = 12.0
	put(at)
	me.yaw = 0.0
	me.pitch = 0.0
	var w: Node3D = game.spawn_foe("watcher", spot(at.x, at.z - 9, 0.1))
	await wait(0.4)
	var was: Vector3 = w.global_position
	await wait(1.5)
	check("look at the Pale Watcher and it doesn't move", w.global_position.distance_to(was) < 0.1, w.global_position.distance_to(was))
	me.yaw = PI
	await wait(0.6)
	check("look away and it does", w.global_position.distance_to(was) > 1.0, w.global_position.distance_to(was))
	t = await until(func() -> bool: return v["hp"] < 100.0, 6.0)
	check("and it gets you", t >= 0.0, v["hp"])
	await wait(0.4)
	check("then it's gone again", w.global_position.distance_to(me.global_position) > 20.0, w.global_position.distance_to(me.global_position))
	await clear()
	# the digger
	put(at)
	var g: Node3D = game.spawn_foe("digger", spot(at.x, at.z + 22, 0.0))
	g.goal = g.global_position
	g.left = 99.0
	await wait(1.5)
	check("stand still and the Digger can't find you", g.mode == Beast.CALM and g.hidden, g.mode)
	check("you can't shoot it under the ground", g.hp == g.max_hp)
	g.take_hit(50.0, at, 1)
	check("(really)", g.hp == g.max_hp)
	me.yaw = 0.0
	Input.action_press("forward")
	await wait(0.6)
	check("walk, and it feels you", g.mode == Beast.STALK, g.mode)
	Input.action_release("forward")
	put(at)
	var i := 0
	t = -1.0
	while i < 40 and t < 0.0:                  # little steps on the spot
		me.yaw = PI * float(i % 2)
		await press("forward", 0.35)
		i += 1
		if g.mode in [Beast.WIND, Beast.SPECIAL]:
			t = i
	check("the ground bulges under you", t >= 0.0, g.mode)
	t = await until(func() -> bool: return g.mode == Beast.SPECIAL, 2.0)
	check("and out it comes", t >= 0.0 and not g.hidden, g.mode)
	check("now it can be beaten", await beat(g))
	await clear()
	# the bonehowl
	game.st["hour"] = 23.0
	put(at)
	var n: Node3D = game.spawn_foe("bonehowl", spot(at.x + 26, at.z, 0.1))
	await wait(1.0)
	check("the Bonehowl circles you", n.mode == Beast.STALK, n.mode)
	n.left = 0.0
	t = await until(func() -> bool: return n.mode == Beast.HUNT, 4.0)
	check("then it comes", t >= 0.0, n.mode)
	game.things.append({"what": "flare", "pos": me.global_position, "left": 30.0, "who": 1, "beat": 0.0})
	t = await until(func() -> bool: return n.mode == Beast.BACK, 2.0)
	check("a flare drives it off", t >= 0.0, n.mode)
	game.things.clear()
	check("it can be beaten", await beat(n))
	await clear()
	# bigfoot
	game.st["hour"] = 12.0
	put(at)
	var b: Node3D = game.spawn_foe("bigfoot", spot(at.x, at.z - 14, 0.1))
	b.left = 99.0
	await wait(1.5)
	check("Bigfoot leaves you alone", b.mode == Beast.CALM and v["hp"] == 100.0, b.mode)
	put(b.global_position + Vector3(0, 0.1, 5.0))
	await wait(0.3)
	check("come too close and he warns you", b.mode == Beast.WIND, b.mode)
	put(at + Vector3(0, 0, 14))
	await wait(2.2)
	check("go away and that's all", b.mode == Beast.CALM and v["hp"] == 100.0, [b.mode, v["hp"]])
	b.take_hit(20.0, me.global_position, 1)
	check("shoot him and he's angry", b.angry and b.mode == Beast.HUNT, b.mode)
	await clear()
	# the greys
	put(at)
	var e: Node3D = game.spawn_foe("grey", spot(at.x, at.z - 13, 0.1))
	e.saucer = true
	t = await until(func() -> bool: return v["hp"] < 100.0, 14.0)
	check("a Grey shoots at you", t >= 0.0, v["hp"])
	check("the saucer's over it", e.model._saucer != null)
	check("it can be beaten, and pays well", await beat(e) and game.bags.values().any(func(x: Dictionary) -> bool: return x["has"].get("scrap", 0) >= 9), game.bags.size())
	await clear()
	check("they all go through the days in the right order", GD.kinds_out(1, true) == 1 and GD.kinds_out(6, true) == 4 and GD.how_many("crawler", 2) == 3)
	Settings.args.erase("no-foes")
	game.st["day"] = 6
	game._stock(true)
	var kinds := {}
	for f: Node3D in game.foes.values():
		kinds[f.kind] = int(kinds.get(f.kind, 0)) + 1
	check("on night 6 four kinds turn up", kinds.size() == 4, kinds)
	game._stock(false)
	await wait(0.2)
	check("and in the morning they start to leave", game.foes.values().all(func(f: Node3D) -> bool: return not GD.BEASTS[f.kind]["night"] or f.leaving), game.foes.size())
