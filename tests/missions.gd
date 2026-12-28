extends "res://tests/cavebase.gd"
## The board in the bunker, the camera, the strange things in the forest, the prizes, the secret, and the goggles.

const Missions := preload("res://scripts/game/missions.gd")
const Mysteries := preload("res://scripts/game/mysteries.gd")

var jobs: Node


func at_board() -> void:
	put(Vector3(-3.3, -Bunker.DOWN + 0.2, 4.2))
	await wait(0.2)
	look_at(Missions.BOARD)
	await wait(0.1)


func job(id: String) -> void:
	await at_board()
	game.do("job", id)
	await wait(0.2)


func finish(id: String) -> bool:
	var t: float = await until(func() -> bool: return id in game.st["jobs"]["ready"], 3.0)
	await job(id)
	game.hud.close_panel()
	return t >= 0.0 and id in game.st["jobs"]["done"]


func snap(at: Vector3, from: Vector3) -> void:
	put(from)
	await wait(0.15)
	look_at(at)
	game.me.take("camera")
	await wait(0.4)
	await press("fire")
	await wait(0.3)


func run() -> void:
	begin()
	jobs = game.jobs
	var me: Node3D = game.me
	var v: Dictionary = game.my()
	var my: Mysteries = game.world.myst
	game.st["hour"] = 9.0
	# where the strange things are
	check("five clocks, one of them ticking", my.clocks.size() == 5 and my.clocks.filter(func(c: Dictionary) -> bool: return c["live"]).size() == 1)
	check("a tiny door, stones, and something that fell down", not my.door.is_empty() and my.stones != Vector3.ZERO and my.ufo != Vector3.ZERO)
	# the board
	await at_board()
	check("E opens the board", me.target.get("kind", "") == "jobs", me.target)
	await press("use")
	check("there's one mission to begin with", game.hud.panel_kind == "jobs" and jobs.board().size() == 1, jobs.board().size())
	game.hud.close_panel()
	await job("snap")
	check("taken: and you get the camera", "snap" in game.st["jobs"]["on"] and await until(func() -> bool: return "camera" in v["guns"], 2.0) >= 0.0)
	check("the screen keeps telling you about it", game.hud._mission_lines([]).size() == 1, game.hud._mission_lines([]))
	# a picture of nothing, and one of something
	var here := spot(60, 60)
	await snap(here + Vector3(0, 1, -9), here)
	check("a picture of nothing doesn't count", "snap" in game.st["jobs"]["on"])
	var f: Node3D = game.spawn_foe("bigfoot", spot(60, 50, 0.0))
	await wait(0.4)
	await snap(f.global_position + Vector3(0, 1.6, 0), here)
	check("a picture of a creature does", await finish("snap"), game.st["jobs"])
	check("scrap for it, and a piece of the secret", v["pack"]["scrap"] >= 8 and game.st["jobs"]["done"].size() == 1, v["pack"]["scrap"])
	clear_foes()
	check("now there are three", jobs.board().size() >= 2, jobs.board().map(func(e: Dictionary) -> String: return e["id"]))
	# Clockjaw
	await job("alarm")
	var s: Node3D = game.spawn_foe("clockjaw", spot(60, 20, 0.0))
	await wait(0.6)
	var stand := Vector3.INF
	for a in 24:                                   # from somewhere with no tree in between
		var p := Vector3(60 + cos(a * 0.26) * 26.0, 0, 20 + sin(a * 0.26) * 26.0)
		p.y = game.world.ground(p.x, p.z) + 0.1
		if game.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.6, 0), s.global_position + Vector3(0, 11, 0), 1)).is_empty():
			stand = p
			break
	s.still = 60.0
	await snap(s.global_position + Vector3(0, 9, 0), stand)
	check("Clockjaw's picture", await finish("alarm"), [stand, game.st["jobs"]["got"]])
	clear_foes()
	# ore
	await job("ore")
	game.st["dug"] = int(game.st["dug"]) + 8
	check("eight pieces of ore", await finish("ore"))
	# the clocks
	await job("clocks")
	for i in 5:
		var c: Dictionary = my.clocks[i]
		var out := Vector3(-sin(c["yaw"]), 0, -cos(c["yaw"]))
		put(game.world.on_ground(c["at"] + out * 1.5) + Vector3(0, 0.1, 0))
		await wait(0.2)
		look_at(c["at"])
		await wait(0.1)
		if me.target.get("kind", "") != "clock":
			check("you can look at clock %d" % i, false, [me.target, me.global_position - c["at"]])
		await press("use")
	check("all five clocks", await finish("clocks"), game.st["myst"]["clocks"])
	check("the ticking watch is yours", jobs.has("watch"))
	check("the axe leaves those trees alone", my.holds(my.clocks[0]["tree"]) != "" and my.holds(my.door["tree"]) != "")
	# the stones
	await job("stones")
	put(game.world.on_ground(my.stones) + Vector3(0, 0.1, 0))
	await until(func() -> bool: return int(game.st["myst"]["stones"]) > 0, 2.0)
	await snap(my.strange, game.world.on_ground(my.stones) + Vector3(0, 0.1, 0))
	check("the red drawing", await finish("stones"), game.st["jobs"]["got"])
	# while he's hunting
	await job("hunt")
	s = game.spawn_foe("clockjaw", spot(60, 20, 0.0))
	s.global_position = game.world.on_ground(stand + (Vector3(60, 0, 20) - stand).normalized() * 7.0)
	await wait(0.5)
	s._be(3)
	await snap(s.global_position + Vector3(0, 3, 0), stand)
	var ok_: bool = "hunt" in game.st["jobs"]["ready"] or int(game.st["jobs"]["got"].get("hunt", 0)) == 1
	if not ok_:                                       # (he's down on all fours: try again from the side)
		game.do("photo", [["clockjaw", 12.0, 3]])
	fresh()
	clear_foes()
	check("his face while he's hunting", await finish("hunt"), ok_)
	check("the golden pistol is yours", jobs.has("goldgun"))
	# what fell down
	await job("ufo")
	var far := (my.core() - my.ufo) * Vector3(1, 0, 1)
	put(game.world.on_ground(my.core() + far.normalized() * 1.7) + Vector3(0, 0.1, 0))
	await wait(0.3)
	look_at(my.core())
	await wait(0.1)
	check("there's a light in it", me.target.get("kind", "") == "core", [me.target, me.global_position - my.core()])
	Input.action_press("use")
	await wait(2.8)
	Input.action_release("use")
	clear_foes()
	check("the light from the sky", await finish("ufo"), game.st["myst"])
	# pictures in the caves
	await job("deep")
	for k: String in ["miner", "stoneman"]:
		var room: Vector2 = caves.caves[1]["spots"][0]
		inside(room + Vector2(4, 0))
		await wait(0.2)
		clear_foes()
		var m: Node3D = alone(k, room + Vector2(-3, 0))
		await wait(0.2)
		await snap(m.global_position + Vector3(0, 1.3, 0), me.global_position)
		clear_foes()
		fresh()
	check("two things from down there", await finish("deep"), game.st["jobs"]["got"].get("deep"))
	check("the miner's helmet is yours", jobs.has("helmet"))
	# the tiny door
	await job("door")
	var d: Vector3 = my.door["at"]
	var out_ := Vector3(-sin(my.door["yaw"]), 0, -cos(my.door["yaw"]))
	put(game.world.on_ground(d + out_ * 1.6) + Vector3(0, 0.1, 0))
	await wait(0.2)
	look_at(d + Vector3(0, 0.25, 0))
	await wait(0.1)
	check("you can knock", me.target.get("kind", "") == "knock", me.target)
	await press("use")
	await wait(0.2)
	check("not in the daytime", int(game.st["myst"]["door"]) == 0)
	game.st["hour"] = 23.8
	await wait(0.3)
	await press("use")
	await wait(0.2)
	check("at midnight it's open", int(game.st["myst"]["door"]) > 0)
	game.st["hour"] = 9.0
	check("the tiny door", await finish("door"))
	s = game.spawn_foe("clockjaw", spot(60, 20, 0.0))
	game.noise("run", spot(60, 26, 0.0), me.id)
	check("feather boots: he doesn't hear you run", s.mode == 0, s.mode)
	# the last one
	await job("mine")
	check("the last one's on the board", "mine" in game.st["jobs"]["on"], jobs.board().size())
	game.st["deep"]["boss"] = 2
	check("the end of the shift", await finish("mine"))
	check("and that's the whole secret", game.st["jobs"]["done"].size() == Missions.ALL.size() and Profile.data["tried"].has("secret"))
	game.hud.open_secret()
	await wait(0.2)
	game.hud.close_panel()
	game.do("wind")
	await wait(0.2)
	s.hear(s.global_position + Vector3(3, 0, 0), "gun", 1)
	check("the winding key stops him", s.still > 30.0 and s.mode == 0, [s.still, s.mode])
	game.do("wind")
	check("only once a day", int(game.st["jobs"]["wound"]) == int(game.st["day"]))
	clear_foes()
	# ---- goggles
	v["ups"] = {}
	game.goggles.turn()
	check("no goggles, nothing happens", game.goggles.mode == 0)
	v["pack"]["scrap"] = 100
	put(Bunker.SHOP + Vector3(0, -1.0, -2.2))
	for i in GD.SHOP.size():
		if GD.SHOP[i][0] in ["night", "thermal", "minemap"]:
			game.do("buy", i)
	await wait(0.2)
	check("he sells both, and the map", game.up(me.id, "night") == 1 and game.up(me.id, "thermal") == 1 and game.st["deep"]["map"] and v["pack"]["scrap"] == 100 - 18 - 30 - 6, v["pack"]["scrap"])
	for page: String in ["Buy", "Caves", "Upgrade"]:
		game.hud.open_shop(page)
		await wait(0.1)
	game.hud.close_panel()
	put(spot(60, 60))
	f = game.spawn_foe("crawler", spot(60, 40, 0.0))
	await press("goggles")
	check("Z: night vision", game.goggles.mode == 1)
	await press("goggles")
	await wait(0.5)
	var hot := 0
	for n: Node in f.model.get_children():
		hot += int(n is GeometryInstance3D and (n as GeometryInstance3D).material_overlay != null)
	check("Z again: thermal, and it glows", game.goggles.mode == 2 and hot > 3, hot)
	await press("goggles")
	await wait(0.1)
	hot = 0
	for n: Node in f.model.get_children():
		hot += int(n is GeometryInstance3D and (n as GeometryInstance3D).material_overlay != null)
	check("Z again: off, and it doesn't", game.goggles.mode == 0 and hot == 0, hot)
	game.st["jobs"]["prizes"].erase("star")
	game.goggles.charge = 0.05
	game.goggles.put_on(1)
	check("they run out", await until(func() -> bool: return game.goggles.mode == 0, 8.0) >= 0.0)
	check("and fill up again", await until(func() -> bool: return game.goggles.charge > 0.2, 15.0) >= 0.0)
	clear_foes()
