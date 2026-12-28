extends "res://tests/cavebase.gd"
## Two computers in the caves, the friend's side.

func run() -> void:
	caves = game.world.caves
	deep = game.deep
	Profile.data["tried"] = {}
	var me: Node3D = game.me
	await until(func() -> bool: return "pick" in game.my()["guns"] and "camera" in game.my()["guns"], 14.0)
	var c: Dictionary = caves.caves[1]
	var out := Vector3(-sin(c["yaw"]), 0, -cos(c["yaw"]))
	put(game.world.on_ground(c["door"] + out * 4.5) + Vector3(0, 0.1, 0))
	me.yaw = wrapf(c["yaw"] + PI, -PI, PI)
	Input.action_press("forward")
	check("in you go", await until(func() -> bool: return Caves.here(me.global_position), 8.0) >= 0.0)
	Input.action_release("forward")
	check("it's on the map", await until(func() -> bool: return game.st["deep"]["found"].has(1), 3.0) >= 0.0)
	var n := -1
	for i: int in c["ores"].slice(0, 3):
		n = maxi(n, await dig(i))
		if n > 0:
			break
	check("ore", n > 0 and await until(func() -> bool: return deep.pieces(game.my()) > 0, 3.0) >= 0.0, game.my()["ore"])
	var miner := func() -> Node3D:
		for f: Node3D in game.foes.values():
			if f.kind == "miner":
				return f
		return null
	await until(func() -> bool: return miner.call() != null, 9.0)
	me.take("camera")
	await wait(0.6)
	for i in 12:
		if miner.call() == null:
			break
		look_at(miner.call().global_position + Vector3(0, 1.2, 0))
		await wait(0.1)
		await press("fire")
		await wait(1.0)
		if "snap" in game.st["jobs"]["ready"]:
			break
	check("a picture of him", "snap" in game.st["jobs"]["ready"], game.st["jobs"])
	me.rides.start("cart", 0)
	Input.action_press("forward")
	await wait(5.0)
	Input.action_release("forward")
	check("down you go", me.rides.on == "cart" and me.rides.s > 12.0, me.rides.s)
	me.rides.leave()
	me.rides.start("boat", 0)
	await wait(2.0)
	me.rides.leave()
	var b := func() -> Node3D: return deep.boss()
	put(caves.world(Vector2(caves.nearest_free(Caves.local(caves.hall) + Vector2(-17, 3))), 0.1))
	check("the machine", await until(func() -> bool: return b.call() != null and b.call().mode == Borer.STUCK, 16.0) >= 0.0)
	me.take("rifle")
	await wait(0.8)
	var t := 0.0
	while t < 26.0 and b.call() != null and b.call().mode != Borer.STOPPED:
		var q: Node3D = b.call()
		var back: Vector3 = q.global_position + Vector3(0, 0, 9.0).rotated(Vector3.UP, q.yaw)
		put(caves.world(Vector2(caves.nearest_free(Caves.local(back))), 0.1))
		look_at(q.global_position + Vector3(0, 1.8, 2.9).rotated(Vector3.UP, q.yaw))
		await wait(0.1)
		await press("fire", 0.25)
		t += 0.4
	check("you've stopped it", b.call() != null and b.call().mode == Borer.STOPPED)
	put(caves.world(Vector2(caves.nearest_free(Caves.local(b.call().lever()))), 0.1))
	await wait(0.3)
	look_at(b.call().lever())
	await wait(0.2)
	await press("use", 2.0)
	check("and switched it off", await until(func() -> bool: return int(game.st["deep"]["boss"]) == 2, 4.0) >= 0.0)
	await wait(2.5)
	check("the lights come on here too", caves.look.power > 0.3, caves.look.power)
	print("FRIEND %s" % summary())
