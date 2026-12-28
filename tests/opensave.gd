extends "res://tests/cavebase.gd"
## Does somebody's own saved forest open in this version? On a COPY of it: tests/opensave.sh

func run() -> void:
	var d: Dictionary = Profile.read_save()
	print("FACT day %d, %d buildings, airstrip %s, caves before: %s" % [int(d["st"]["day"]), d["builds"].size(), d.get("air", false), d.has("avoid")])
	caves = game.world.caves
	deep = game.deep
	check("it's the same day", int(game.st["day"]) == int(d["st"]["day"]))
	check("every building's still there", game.builds.size() == d["builds"].size(), game.builds.size())
	check("no cave opens where something's been built", game.builds.values().all(func(b: Dictionary) -> bool: return not caves.at_mouth(b["pos"], 1.0)))
	check("there are four caves", caves.caves.size() == 4 and game.st["deep"].has("ore") and game.st["jobs"].has("on") and game.st["myst"].has("clocks"))
	put(caves.world(caves.caves[0]["e"], 0.1))
	await wait(1.0)
	game.hud.atlas.open()
	await wait(0.3)
	game.hud.atlas.close()
	check("and you can go in", game.me.deep() and str(says()[0]) != "", says())
	game._save()
	check("it's saved again", Profile.read_save().has("avoid") and Profile.read_save()["avoid"].size() == (d["avoid"] if d.has("avoid") else d["builds"]).size(), Profile.read_save().get("avoid"))          # (only a forest from before there were caves has to keep them away from what was built already)
