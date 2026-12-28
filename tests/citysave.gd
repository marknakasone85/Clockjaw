extends "res://tests/citybase.gd"
## Is everything still there if you stop in the dead city and go on later? First --part=1, then --continue --part=2 (tests/citysave.sh).

func run() -> void:
	if Settings.arg("part") == "1":
		await go_there(11.0)
		var f: Dictionary = city.houses.filter(func(h: Dictionary) -> bool: return h.get("first", false))[0]
		game.add_build("hut", City.world((f["lo"] + f["hi"]) * 0.5, f["h"]), 0.3, -1)
		var s: Dictionary = game.st["city"]
		s["ring"] = [1, 1, 0, 0, 1, 0]
		s["people"] = [-1, 0, 0]
		s["home"][0] = city.traders[0]["pos"] + Vector3(1.2, 0, 0)
		s["cans"] = [1, 2]
		s["broke"] = [0, 3]
		game.my()["guns"] = ["pistol", "flamer"]
		game.my()["pack"]["fuel"] = 2
		put(City.world((f["lo"] + f["hi"]) * 0.5 + Vector2(4.5, 4.0), float(f["h"]) + 0.1))
		await wait(1.0)
		game._save()
		check("saved", not Profile.read_save().is_empty())
		print("SAVED %s" % var_to_str([game.st["city"], game.st["place"], game.my()["guns"], game.my()["pack"]]).replace("\n", ""))
		return
	city = game.world.city
	life = game.life
	await wait(1.0)
	check("still in the city", game.in_city() and City.here(game.me.global_position), [game.st["place"], game.me.global_position])
	check("on your feet, somewhere you can stand", game.me.is_on_floor() and game.me.global_position.y > -0.2, game.me.global_position)
	check("the plane's here", City.here(game.plane.global_position), game.plane.global_position)
	check("the hut's on its roof", game.builds.values().any(func(b: Dictionary) -> bool: return b["kind"] == "hut" and City.here(b["pos"]) and b["node"] != null))
	check("the giant's here", life.giant() != null)
	check("and no Clockjaw", not game.foes.values().any(func(f: Node3D) -> bool: return f.kind == "clockjaw"))
	print("SAVED %s" % var_to_str([game.st["city"], game.st["place"], game.my()["guns"], game.my()["pack"]]).replace("\n", ""))
