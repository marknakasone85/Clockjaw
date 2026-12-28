extends "res://tests/cavebase.gd"
## Stop down in a cave and go on later (tests/cavesave.sh): part 1 plays and saves, part 2 loads it again.

func say_all() -> void:
	var v: Dictionary = game.my()
	print("SAVED %s" % canon({"deep": game.st["deep"], "jobs": game.st["jobs"], "myst": game.st["myst"], "dug": game.st["dug"], "ore": v["ore"], "guns": v["guns"], "ups": v["ups"], "scrap": v["pack"]["scrap"],
		"doors": caves.caves.map(func(e: Dictionary) -> String: return str((e["door"] as Vector3).snapped(Vector3.ONE * 0.1))), "clocks": game.world.myst.clocks.map(func(e: Dictionary) -> int: return e["tree"]), "door": game.world.myst.door["tree"]}))


func run() -> void:
	caves = game.world.caves
	deep = game.deep
	var v: Dictionary = game.my()
	if Settings.arg("part") == "1":
		begin()
		v["guns"].append_array(["pick", "camera"])
		v["ups"] = {"night": 1, "thermal": 1}
		inside(caves.caves[1]["spots"][0])
		await wait(0.5)
		clear_foes()
		game.do("cave", 1)
		await dig(caves.caves[1]["ores"][0])
		game.st["deep"].merge({"map": true, "opened": [0]}, true)
		game.st["jobs"].merge({"on": ["clocks"], "done": ["snap", "alarm"], "got": {"clocks": 2}, "prizes": ["watch"]}, true)
		game.st["myst"].merge({"clocks": [1, 4], "ufo": 1, "core": true}, true)
		await wait(0.3)
		say_all()
		check("something's been dug up", deep.pieces(v) > 0, v["ore"])
		game._save()
	else:
		check("you're still down in the cave", game.me.deep() and caves.cave_at(game.me.global_position) == 1, game.me.global_position)
		say_all()
		await wait(1.0)
		check("standing on its floor", game.me.is_on_floor())
		check("the watch still ticks", game.jobs.has("watch"))
		check("that rock's still empty", caves.look.ore_nodes[caves.caves[1]["ores"][0]] == null)
