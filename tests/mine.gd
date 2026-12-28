extends "res://tests/cavebase.gd"
## The old mine: the cart, the lake, and the Iron Digger.


func run() -> void:
	begin()
	var me: Node3D = game.me
	var v: Dictionary = game.my()
	v["guns"].append("pick")
	var r: Node = me.rides
	# ---- the cart
	inside(Caves.local(caves.rail[3]) + Vector2(0, -2))
	await wait(0.4)
	clear_foes()
	check("E gets you in the cart", await at_it("cart", 0, caves.look.carts[0].global_position + Vector3(0, 0.9, 0)), me.target)
	await press("use")
	await wait(0.6)
	check("you're in it", r.on == "cart")
	Input.action_press("forward")
	var top := 0.0
	var t := 0.0
	while r.on == "cart" and t < 120.0:            # somebody who brakes when the screen says so
		await get_tree().physics_frame
		t += 1.0 / 60.0
		top = maxf(top, r.v)
		if r.brake:
			Input.action_release("forward")
			Input.action_press("back")
		else:
			Input.action_release("back")
			Input.action_press("forward")
	Input.action_release("forward")
	Input.action_release("back")
	check("it takes you all the way down", me.global_position.distance_to(caves.rail[-1]) < 7.0, [t, me.global_position.distance_to(caves.rail[-1])])
	check("fast", top > 11.0 and t < 75.0, [top, t])
	check("if you brake in time, nothing happens", v["hp"] == 100.0, v["hp"])
	await wait(0.5)
	check("you're standing at the bottom", me.is_on_floor() and me.global_position.y < -20.0, me.global_position.y)
	for i in 2:
		var l: Dictionary = caves.lockers[i]
		check("the lockers at station %d open" % (i + 1), await at_it("locker", i, deep.in_front(i) + Vector3(0, 1.2, 0)), [me.target, Caves.local(l["pos"]), caves.inside(Caves.local(l["pos"]))])
	# without braking
	r.start("cart", 0)
	Input.action_press("forward")
	await until(func() -> bool: return r.on == "" or v["hp"] < 100.0, 70.0)
	check("without braking it tips", v["hp"] < 100.0, v["hp"])
	Input.action_release("forward")
	await wait(0.2)
	Input.action_press("back")
	await wait(1.2)
	Input.action_release("back")
	await press("jump")
	await wait(0.6)
	check("you can get out half way", r.on == "" and me.is_on_floor(), [r.on, me.global_position.y - caves.floor_at(Caves.local(me.global_position))])
	fresh()
	r.start("cart", 1)
	Input.action_press("forward")
	t = await until(func() -> bool: return r.on == "", 130.0)
	Input.action_release("forward")
	check("and it goes back up", t > 0.0 and me.global_position.distance_to(caves.rail[0]) < 8.0, [t, me.global_position.distance_to(caves.rail[0])])
	# ---- the lake
	fresh()
	inside(Caves.local(caves.landings[0]["pos"]))
	await wait(0.4)
	check("you can walk down to the boat", me.is_on_floor() and me.global_position.y > Caves.WATER)
	put(Vector3(caves.landings[0]["boat"].x, Caves.WATER + 0.5, caves.landings[0]["boat"].z) + (caves.landings[0]["pos"] - caves.landings[0]["boat"]).normalized() * 2.0)
	look_at(caves.landings[0]["boat"] + Vector3(0, 0.35, 0))
	await wait(0.2)
	check("E gets you in", me.target.get("kind", "") == "boat", me.target)
	await press("use")
	check("you're in the boat", r.on == "boat")
	var row := func(to: Vector3, sec: float) -> float: return await until(func() -> bool:
		var d: Vector3 = to - me.global_position
		var a := angle_difference(r.heading, atan2(-d.x, -d.z))
		for k: Array in [["left", a > 0.12], ["right", a < -0.12], ["forward", absf(a) < 0.9]]:
			if k[1]:
				Input.action_press(k[0])
			else:
				Input.action_release(k[0])
		return Vector2(d.x, d.z).length() < 3.0, sec)
	t = await row.call(caves.landings[1]["boat"], 40.0)
	for k: String in ["left", "right", "forward"]:
		Input.action_release(k)
	check("you can row to the island", t >= 0.0, [t, me.global_position - caves.landings[1]["boat"]])
	await wait(0.5)
	await press("use")
	await wait(0.6)
	check("and get out", r.on == "" and me.is_on_floor() and me.global_position.y > Caves.WATER, [r.on, me.global_position.y])
	var isl: Array = caves.caves[3]["ores"].filter(func(o: int) -> bool: return caves.ores[o]["pos"].distance_to(caves.island) < 6.0)
	var got := 0
	for o: int in isl:
		got += int(await dig(o) > 0)
	check("there's a fortune on it", isl.size() >= 4 and got == isl.size(), [isl.size(), got, v["ore"]])
	# ---- what's in the lake
	r.start("boat", 1)
	var l: Node3D = alone("lurker", Caves.local(me.global_position) + Vector2(-14, 10))
	await wait(6.0)
	check("keep still, and it leaves you alone", l.mode == Deep.REST and v["hp"] == 100.0, [l.mode, l.stir])
	Input.action_press("sprint")
	t = 0.0
	while v["hp"] == 100.0 and t < 40.0:             # round and round, fast
		await get_tree().physics_frame
		t += 1.0 / 60.0
		Input.action_press("forward")
		Input.action_press("left")
	Input.action_release("sprint")
	Input.action_release("forward")
	Input.action_release("left")
	check("row fast, and it tips you out", v["hp"] < 100.0 and r.on == "", [t, v["hp"], r.on])
	await wait(1.0)
	check("you float", me.swimming() and me.global_position.y > Caves.WATER - 1.5, me.global_position.y - Caves.WATER)
	clear_foes()
	fresh()
	var shore: Vector3 = caves.landings[1]["pos"]
	Input.action_press("forward")
	t = await until(func() -> bool:
		look_at(shore)
		if int(Engine.get_physics_frames()) % 40 == 0:
			Input.action_press("jump")
		else:
			Input.action_release("jump")
		return me.is_on_floor() and me.global_position.y > Caves.WATER - 0.3, 40.0)
	Input.action_release("forward")
	Input.action_release("jump")
	check("and can swim ashore", t >= 0.0, [t, me.global_position - shore])
	r.start("boat", 1)
	t = await row.call(caves.landings[2]["boat"], 40.0)
	for k: String in ["left", "right", "forward"]:
		Input.action_release(k)
	await wait(0.4)
	await press("use")
	await wait(0.6)
	check("and row on to the other side", t >= 0.0 and r.on == "" and me.is_on_floor(), [t, r.on])
	check("from there you can walk to the crystal hall", caves.way(Caves.local(me.global_position), Caves.local(caves.hall)).size() > 1)
	# ---- the Iron Digger
	inside(Caves.local(caves.hall) + Vector2(18, 0))
	await wait(0.3)
	clear_foes()
	var b: Node3D = alone("borer", Caves.local(caves.hall) + Vector2(-9, 0))
	await wait(3.0)
	check("it's asleep", b.mode == Borer.SLEEP and v["hp"] == 100.0)
	var gems: Array = caves.caves[3]["ores"].filter(func(o: int) -> bool: return caves.ores[o]["what"] == "crystal" and caves.ores[o]["pos"].distance_to(caves.hall) < 32.0)
	check("there are crystals to dig", gems.size() >= 6, gems.size())
	await dig(gems[0])
	check("each one wakes it a little", float(game.st["deep"]["wake"]) > 0.2 and b.mode == Borer.SLEEP, game.st["deep"]["wake"])
	game.st["deep"]["wake"] = 1.0
	inside(Caves.local(caves.hall) + Vector2(18, 0))
	check("and then it's awake", await until(func() -> bool: return b.mode == Borer.WAKE, 1.0) >= 0.0)
	check("... on the screen too", str(says()[0]) != "", says())
	var modes := {}
	t = 0.0
	while t < 40.0 and not modes.has(Borer.CHARGE):
		await get_tree().physics_frame
		t += 1.0 / 60.0
		modes[b.mode] = true
	check("it aims and charges", modes.has(Borer.AIM) and modes.has(Borer.CHARGE), [t, modes.keys()])
	fresh()
	# into a crystal
	var p: Dictionary = caves.pillars[0]
	var q := Caves.local(p["pos"])
	var c := Caves.local(caves.hall)
	b._stand(Vector2(caves.nearest_free(q + (c - q).normalized() * 9.0, true)))
	var to := (q - Caves.local(b.global_position)).normalized()
	b.yaw = atan2(-to.x, -to.y)
	b.way = to
	inside(c + Vector2(18, 0))
	b._be(Borer.CHARGE, 4.0)
	check("a crystal stops it", await until(func() -> bool: return b.mode == Borer.STUCK, 3.0) >= 0.0, b.mode)
	var hp: float = b.hp
	b.take_hit(100.0, me.global_position, me.id, false)
	var armour: float = hp - b.hp
	hp = b.hp
	b.take_hit(100.0, me.global_position, me.id, true)
	check("its heart is the only soft place", armour < 20.0 and hp - b.hp > 90.0, [armour, hp - b.hp])
	b.hp = b.max_hp * 0.6
	check("then it goes into the walls", await until(func() -> bool:
		fresh()
		return b.mode == Borer.UNDER, 60.0) >= 0.0, b.mode)
	check("and breaks out again", await until(func() -> bool:
		fresh()
		return b.mode == Borer.CHARGE, 20.0) >= 0.0, b.mode)
	b.hp = b.max_hp * 0.3
	check("at the end it sends its roots", await until(func() -> bool:
		fresh()
		return not b._spikes.is_empty(), 40.0) >= 0.0, b.stage)
	b._be(Borer.STALK, 5.0)
	b.hp = 1.0
	b.take_hit(100.0, me.global_position, me.id, true)
	check("no health left: it stops", b.mode == Borer.STOPPED)
	fresh()
	check("there's a lever at its back", await at_it("switch", 0, b.lever()), {"target": me.target, "busy": me.busy, "dead": v_now()["dead"], "hp": v_now()["hp"], "mode": b.mode, "at": Caves.local(b.global_position), "lever": Caves.local(b.lever()), "yaw": b.yaw, "in rock": caves.in_rock(me.global_position), "grip": me.grip, "ride": me.rides.on, "far": me.global_position.distance_to(b.lever()), "open": range(16).filter(func(k: int) -> bool: return caves.open_at(Caves.local(b.lever()) + Vector2.from_angle(k * TAU / 16.0) * 1.7)).size()})
	Input.action_press("use")
	await wait(1.9)
	Input.action_release("use")
	check("pull it, and it's off for good", b.mode == Borer.OFF and int(game.st["deep"]["boss"]) == 2, b.mode)
	await wait(3.0)
	check("the lights are on", caves.look.power > 0.5, caves.look.power)
	check("the old lift works now", await at_it("cage", 1, caves.cage + Vector3(0, 1.25, 0)), me.target)
	await press("use")
	await wait(0.5)
	check("and takes you up", me.global_position.distance_to(caves.cage_top) < 6.0 and me.is_on_floor(), me.global_position - caves.cage_top)
	deep.fill(3)
	check("nobody works here any more", not game.foes.values().any(func(f: Node3D) -> bool: return f.kind in ["borer", "miner"] and f != b))


func v_now() -> Dictionary:
	return game.my()
