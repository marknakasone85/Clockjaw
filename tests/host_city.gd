extends "res://tests/citybase.gd"
## Two computers in the dead city, the host's side: the friend helps, gets hurt, and sees the same as you do.

func run() -> void:
	await until(func() -> bool: return game.people_nodes.size() == 2 and not game._ready_peers.is_empty(), 25.0)
	var pal: int = game.people_nodes.keys().filter(func(id: int) -> bool: return id != 1)[0]
	var p: Node3D = game.people_nodes[pal]
	var v: Dictionary = game.vit[pal]
	await go_there(10.0)
	var s: Dictionary = game.st["city"]
	game.tell("put", [game.plane.beside(1)], pal)
	v["pack"]["scrap"] = 60
	v["pack"]["wood"] = 40
	v["guns"] = ["pistol", "rifle"]
	v["ammo"] = {"pistol": 100, "rifle": 600}
	var g := giant()
	check("your friend's here too", await until(func() -> bool: return City.here(p.global_position), 8.0) >= 0.0)
	check("they build a hut on a roof", await until(func() -> bool: return game.builds.values().any(func(b: Dictionary) -> bool: return b["kind"] == "hut" and City.here(b["pos"])), 20.0) >= 0.0)
	check("they pick up a fuel can and the flamethrower", await until(func() -> bool: return int(v["pack"]["fuel"]) == 1 and "flamer" in v["guns"], 16.0) >= 0.0, v["pack"])
	check("somebody follows them", await until(func() -> bool: return s["people"].any(func(n: int) -> bool: return n == pal), 12.0) >= 0.0, s["people"])
	var z: Node3D = game.spawn_foe("zombie", City.world(Vector2(3, 6)))
	check("they set a zombie alight", await until(func() -> bool: return not is_instance_valid(z) or z.mode in [Zombie.BURN, Zombie.DOWN], 16.0) >= 0.0)
	# the ring: five are there already
	s["ring"] = [1, 1, 1, 1, 1, 0]
	v["pack"]["fuel"] = 1
	check("they put the last barrel down", await until(func() -> bool: return life.ring_closed(), 14.0) >= 0.0, s["ring"])
	check("and he's caught", g.mode == Giant.TRAPPED, g.mode)
	put(City.world(Vector2(40, 60), 0.1))
	check("they blow it up", await until(func() -> bool: return int(s["giant"]) == 1, 14.0) >= 0.0)
	g.take_hit(99999.0, p.global_position, pal)
	check("down he goes", g.mode == Giant.FALLEN)
	check("and they burn him", await until(func() -> bool: return bool(s["clean"]), 22.0) >= 0.0, [g.mode, g.heat])
	await wait(1.0)
	check("the last scene, here as well", life.scene())
	await until(func() -> bool: return not life.scene(), 21.0)
	await wait(1.0)
	print("HOST %s" % summary())
	await wait(3.0)
