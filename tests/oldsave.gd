extends "res://tests/base.gd"
## A forest saved by an older version still opens. First play tests/build.gd with the old version (it leaves a save with a
## ladder, a tree house and a hut in the profile test_build), then: godot ... --continue --test=oldsave --profile=test_build
## The FOREST line says what the ground, the trees and the scrap are like: run tests/forest.gd with the old version to compare.

func run() -> void:
	var d: Dictionary = Profile.read_save()
	check("there's an old save", d.get("v", 0) == 1 and d["builds"].size() == 3, d.get("builds", []).size())
	print("FACT each building has %d things saved about it" % (d["builds"][0] as Array).size())
	check("the forest it was saved in", int(Net.cfg["seed"]) == int(d["seed"]) and Net.cfg["load"] == true)
	check("one from before there were airstrips hasn't suddenly got one", d.has("air") or (game.world.strip.is_empty() and game.plane == null), game.world.strip)
	preload("res://tests/forest.gd").say(game.world)
	var kinds: Array = game.builds.values().map(func(b: Dictionary) -> String: return b["kind"])
	check("everything's there", kinds.has("ladder") and kinds.has("treehouse") and kinds.has("hut"), kinds)
	for b: Dictionary in game.builds.values():
		if b["kind"] in ["ladder", "treehouse"]:
			check("the %s is as high as it was" % b["kind"], is_equal_approx(Builds.high(b), 6.4) and b["node"] != null, Builds.high(b))
	check("the same day", int(game.st["day"]) == int(d["st"]["day"]), game.st["day"])
	check("somebody has crashed in it, or can", not d["st"].has("crash") or game.st["crash"].size() >= 1, game.st["crash"])
	check("and nothing's been taken from the old trucks", game.st["loads"] is Array and game.prints.trucks.size() >= 3, [game.st["loads"], game.prints.trucks.size()])
	game._save()
	check("and it's saved the new way", (Profile.read_save()["builds"][0] as Array).size() == 8 and Profile.read_save()["air"] == (not game.world.strip.is_empty()))
	game.my()["pack"]["scrap"] = 40
	game.hud._advice(game.my(), game.me)
	game.hud.open_list()
	await wait(0.3)
	check("and nothing misses the plane", game.st["plane"].is_empty() and is_inside_tree())
