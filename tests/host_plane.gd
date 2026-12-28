extends "res://tests/base.gd"
## Two computers and the old plane, the host's side: a friend helps to fix it, both get in, and both want to skip the end.

func run() -> void:
	await until(func() -> bool: return game.people_nodes.size() == 2 and not game._ready_peers.is_empty(), 25.0)
	var pal: int = game.people_nodes.keys().filter(func(id: int) -> bool: return id != 1)[0]
	var p: Node3D = game.people_nodes[pal]
	var pl: Node3D = game.plane
	var s: Dictionary = game.st["plane"]
	var me: Node3D = game.me
	game.st["hour"] = 9.0
	s["holes"] = [1, 1, 0, 1, 1]
	s["eng"] = [1, 0]
	s["bat"] = 1
	game.vit[pal]["pack"]["scrap"] = 11
	game.vit[pal]["pack"]["battery"] = 1
	put(pl.beside(0) + Vector3(0, 0.1, 0))
	check("your friend patches the hole", await until(func() -> bool: return int(s["holes"][2]) == 1, 16.0) >= 0.0, s["holes"])
	check("and fixes the engine", await until(func() -> bool: return int(s["eng"][1]) == 1, 10.0) >= 0.0, s["eng"])
	check("and puts the last battery in", await until(func() -> bool: return int(s["bat"]) == 2, 8.0) >= 0.0 and pl.ready_to_fly())
	check("with their own things", int(game.vit[pal]["pack"]["scrap"]) == 0 and int(game.vit[pal]["pack"]["battery"]) == 0, game.vit[pal]["pack"])
	check("they get in first", await until(func() -> bool: return pl.aboard(pal) == 0 and p.riding == pl.RIDE, 8.0) >= 0.0)
	check("and start the engines", await until(func() -> bool: return int(s["mode"]) == 1, 8.0) >= 0.0)
	await wait(1.0)
	check("your screen says: get in!", str(game.hud._advice(game.my(), me)[0]).contains("GET IN"), game.hud._advice(game.my(), me))
	await wait(15.0)
	check("it doesn't go without you", int(s["mode"]) == 1, [s["mode"], pl.t])
	game.do("board")
	check("you're in, and off it goes", await until(func() -> bool: return int(s["mode"]) == 2, 3.0) >= 0.0 and pl.aboard(1) == 1)
	await wait(6.0)
	check("your friend's up there with you", pl.scene() and p.global_position.distance_to(pl.seat_point(0)) < 1.5 and p.global_position.y - game.world.ground(p.global_position.x, p.global_position.z) > 0.8, p.global_position)
	check("they'd like to skip the rest, but you haven't said so", await until(func() -> bool: return int(s["skip"]) == 1, 12.0) >= 0.0 and int(s["mode"]) == 2, s["skip"])
	await wait(1.5)
	check("(so it goes on)", int(s["mode"]) == 2)
	await press("jump")
	check("now you do: it's landed", await until(func() -> bool: return int(s["mode"]) == 0, 2.0) >= 0.0 and int(s["flights"]) == 1)
	await wait(1.0)
	check("both of you are out, next to it, not in each other", me.riding == 0 and p.riding == 0 and me.global_position.distance_to(p.global_position) > 0.5 and p.global_position.distance_to(pl.global_position) < 7.0, [me.global_position, p.global_position])
	# they get in again and then their Wi-Fi goes
	await wait(1.0)
	check("they get in again", await until(func() -> bool: return pl.aboard(pal) >= 0, 8.0) >= 0.0)
	check("and when they leave the game, their seat's free", await until(func() -> bool: return pl.aboard(pal) < 0 and not game.people_nodes.has(pal), 20.0) >= 0.0, s["in"])
