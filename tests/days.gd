extends "res://tests/base.gd"
## The days go by: more Clockjaws, scrap comes back, visitors in the night, saving and loading.

func run() -> void:
	var v: Dictionary = game.my()
	Settings.args.erase("no-foes")
	await wait(4.0)
	check("one Clockjaw on the first day", game._clockjaws() == 1, game._clockjaws())
	var s: Node3D = game.foes.values().filter(func(f: Node) -> bool: return f.kind == "clockjaw")[0]
	check("it starts a long way off", s.global_position.distance_to(game.me.global_position) > 60.0, s.global_position.distance_to(game.me.global_position))
	for i in 40:
		game.got[i] = true
	for d in 3:
		game.st["hour"] = 5.99
		await wait(0.5)
	check("three mornings later it's day 4", game.st["day"] == 4, game.st["day"])
	check("and there are two of them", game._clockjaws() == 2, game._clockjaws())
	check("some of the scrap is back", game.got.size() < 34, game.got.size())
	check("your best day is kept", int(Profile.data["best_day"]) >= 4, Profile.data["best_day"])
	# a visitor while you sleep in a hut
	put(spot(0, 9))
	var hut: int = game.add_build("hut", spot(30, 30, 0.0), 0.0, -1)
	put(Builds.world(game.builds[hut], Vector3(0.5, 0.3, 0.4)))
	await wait(0.4)
	for f: Node3D in game.foes.values():
		if f.kind == "clockjaw":
			f.global_position = spot(-150, -150, 0.0)
			f.mode = Clockjaw.WANDER
			f.wait = 999.0
	game.st["hour"] = 22.0
	game.do("bed", hut)
	await until(func() -> bool: return game.st["sleep"], 4.0)
	game._visit = 1.0
	var t: float = await until(func() -> bool: return not game.st["sleep"], 8.0)
	check("something can wake you in the night", t >= 0.0 and v["bed"] == 0 and game.is_night(), [t, v["bed"], game.st["hour"]])
	var near: bool = game.foes.values().any(func(f: Node3D) -> bool: return f.kind == "clockjaw" and f.global_position.distance_to(game.builds[hut]["pos"]) < 45.0)
	check("and it's right outside", near)
	# saving and loading
	v["pack"]["scrap"] = 17
	v["guns"] = ["pistol", "harpoon"]
	game.world.fell(100, Vector3.ZERO)
	game._save()
	var d := Profile.read_save()
	check("the save has everything in it", d["builds"].size() == 1 and d["cut"].has(100) and d["st"]["day"] == 4, [d["builds"].size(), d["st"]["day"]])
	var fresh_v: Dictionary = game._new_vitals()
	game._merge_vitals(fresh_v, d["who"].values()[0]["vit"])
	check("and your things come back", fresh_v["pack"]["scrap"] == 17 and "harpoon" in fresh_v["guns"], fresh_v)
