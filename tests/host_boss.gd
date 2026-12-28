extends "res://tests/climber.gd"
## Two computers and The Swallower, the host's side: a friend climbs it, chops it, and hangs up its head.

func run() -> void:
	await until(func() -> bool: return game.people_nodes.size() == 2 and not game._ready_peers.is_empty(), 25.0)
	var pal: int = game.people_nodes.keys().filter(func(id: int) -> bool: return id != 1)[0]
	var p: Node3D = game.people_nodes[pal]
	var v: Dictionary = game.vit[pal]
	put(spot(30, 95))
	check("they know every secret, so Bigfoot comes to them", await until(func() -> bool: return int(v["pal"]) == 0 and game.foes.has(int(v["pal_uid"])), 8.0) >= 0.0, v["pal"])
	check("you see them up on his shoulders", await until(func() -> bool: return p.on_pal and p.global_position.y - game.world.ground(p.global_position.x, p.global_position.z) > 1.0 and p.feet() == "", 14.0) >= 0.0)
	check("and down again", await until(func() -> bool: return not p.on_pal, 8.0) >= 0.0)
	await wait(1.0)
	v["guns"].append("harpoon")
	game.st["day"] = 10
	await wait(1.0)
	b = game.bring_boss()
	b.global_position = spot(74, 60, 0.0)
	b.target = pal
	b.yaw = PI * 0.5
	b._be(Swallower.RISE)
	var calm := func() -> void:
		b._slam_t = 99.0
		b.left = 60.0
	b._shake_t = 99.0
	check("you see them harpoon it and climb on", await until(func() -> bool:
		calm.call()
		b._shake_t = maxf(b._shake_t, 9.0)
		return p.clinging(), 25.0) >= 0.0)
	check("where they are on your screen is up there too", await until(func() -> bool:
		calm.call()
		b._shake_t = maxf(b._shake_t, 9.0)
		return p.global_position.y - game.world.ground(p.global_position.x, p.global_position.z) > 6.0 and p.global_position.distance_to(b.spot()) < 5.0, 14.0) >= 0.0, p.global_position.distance_to(b.spot()))
	check("they chop it", await until(func() -> bool:
		calm.call()
		return b.hp < 100.0, 8.0) >= 0.0, b.hp)
	b._shake_t = 0.0                             # it shakes itself, and they hold on
	await until(func() -> bool:
		calm.call()
		return b.shake == 2, 4.0)
	await until(func() -> bool:
		calm.call()
		return b.shake == 0, 4.0)
	await wait(0.3)
	check("it shakes, and they hold on", p.clinging())
	check("until it's had enough and dives", await until(func() -> bool:
		calm.call()
		b._shake_t = 99.0
		return b.mode == Swallower.SINK, 16.0) >= 0.0, [b.hp, b.mode])
	await wait(1.6)
	check("and they're off it", not p.clinging())
	check("how hurt it is, on both screens", b.stage == 1 and absf(b.hp - 66.67) < 0.1, b.hp)
	b._be(Swallower.DYING)
	await until(func() -> bool: return b.mode == Swallower.DEAD, 9.0)
	game.add_build("hut", spot(40, 40, 0.0), 0.0, -1)
	check("they hang its head on the hut", await until(func() -> bool: return game.st["heads"] == 0 and game.builds.values()[0].get("head", false), 14.0) >= 0.0, game.st["heads"])
	await wait(1.5)
