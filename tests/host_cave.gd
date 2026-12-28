extends "res://tests/cavebase.gd"
## Two computers in the caves, the host's side: the friend goes in alone, digs, takes a picture, rides the cart and the boat,
## and helps with the Iron Digger. The host stays in the forest to begin with.

func run() -> void:
	begin()
	await until(func() -> bool: return game.people_nodes.size() == 2 and not game._ready_peers.is_empty(), 25.0)
	var pal: int = game.people_nodes.keys().filter(func(id: int) -> bool: return id != 1)[0]
	var p: Node3D = game.people_nodes[pal]
	var v: Dictionary = game.vit[pal]
	var s: Dictionary = game.st["deep"]
	v["guns"] = ["pistol", "rifle", "pick"]
	v["ammo"] = {"pistol": 100, "rifle": 600}
	game.st["jobs"]["on"] = ["snap", "ore"]
	put(spot(20, 25))
	check("your friend walks into a cave", await until(func() -> bool: return p.deep(), 25.0) >= 0.0)
	check("it's been found", await until(func() -> bool: return s["found"].size() == 1, 3.0) >= 0.0)
	check("nothing in the forest can see them there", not game.reachable(p) and game.nearest_person(p.global_position, 30.0) == null)
	check("they've got the camera", "camera" in v["guns"])
	check("they dig up some ore", await until(func() -> bool: return deep.pieces(v) > 0, 25.0) >= 0.0, v["ore"])
	var c: int = caves.cave_at(p.global_position)
	var m: Node3D = alone("miner", Caves.local(p.global_position) + Vector2(4.5, 0))
	m._be(Deep.REST, 60.0)
	m._look_t = 60.0
	check("they take a picture of the miner", await until(func() -> bool: return "snap" in game.st["jobs"]["ready"], 16.0) >= 0.0, [c, game.st["jobs"]])
	game.remove_foe(m)
	check("they ride the cart", await until(func() -> bool: return p.ride_kind() == "cart" and p.moving.length() > 3.0, 16.0) >= 0.0)
	check("and the boat", await until(func() -> bool: return p.ride_kind() == "boat", 16.0) >= 0.0)
	inside(Caves.local(caves.hall) + Vector2(17, 3))
	var b: Node3D = alone("borer", Caves.local(caves.hall) + Vector2(-9, 0))
	s["wake"] = 1.0
	check("the machine wakes up", await until(func() -> bool: return int(s["boss"]) == 1, 3.0) >= 0.0)
	b._be(Borer.STUCK, 40.0)
	b.yaw = PI * 0.5
	check("they shoot its heart", await until(func() -> bool: return b.hp < b.max_hp * 0.97, 20.0) >= 0.0, b.hp / b.max_hp)
	b.hp = 1.0
	b._be(Borer.STUCK, 40.0)
	check("it stops", await until(func() -> bool: return b.mode == Borer.STOPPED, 14.0) >= 0.0, b.mode)
	b.left = 40.0
	check("and they pull the lever", await until(func() -> bool: return int(s["boss"]) == 2, 16.0) >= 0.0)
	await wait(3.0)
	print("HOST %s" % summary())
	await wait(3.0)
