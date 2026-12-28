extends "res://tests/citybase.gd"
## Two computers in the dead city, the friend's side.

func run() -> void:
	city = game.world.city
	life = game.life
	Profile.data["tried"] = {"hut": true, "shop": true, "plane": true}
	var me: Node3D = game.me
	var s := func() -> Dictionary: return game.st["city"]
	check("you're in the city", await until(func() -> bool: return City.here(me.global_position) and game.in_city(), 16.0) >= 0.0, me.global_position)
	check("the plane's here as well", await until(func() -> bool: return game.plane.global_position.distance_to(city.strip["plane"]) < 0.2, 3.0) >= 0.0)
	await wait(1.0)
	check("and the giant, asleep", await until(func() -> bool: return life.giant() != null and life.giant().mode == Giant.SLEEP, 4.0) >= 0.0)
	var first: Dictionary = city.houses.filter(func(h: Dictionary) -> bool: return h.get("first", false))[0]
	var m: Vector2 = (first["lo"] + first["hi"]) * 0.5
	me.start_building("hut")
	for i in 40:
		put(City.world(m + Vector2(2.0 * sin(i * 0.9), 2.0 * cos(i * 1.3)), float(first["h"]) + 0.1))
		me.yaw = i * 0.6
		await wait(0.08)
		if me.build_why == "":
			break
	await press("fire")
	check("a hut on a roof", await until(func() -> bool: return game.builds.values().any(func(b: Dictionary) -> bool: return b["kind"] == "hut" and b["node"] != null), 4.0) >= 0.0, me.build_why)
	await at_it("can", 0, city.cans[0])
	await press("use")
	await at_it("arm", "flamer", city.arms["flamer"])
	await press("use")
	check("a fuel can, and the flamethrower", await until(func() -> bool: return int(game.my()["pack"].get("fuel", 0)) == 1 and "flamer" in game.my()["guns"], 4.0) >= 0.0, game.my()["pack"])
	await at_it("rescue", 1, city.lost[1]["pos"])
	await press("use", 1.2)
	check("somebody follows you", await until(func() -> bool: return int(s.call()["people"][1]) == me.id, 4.0) >= 0.0)
	put(City.world(Vector2(3, 13), 0.1))
	var z := func() -> Node3D:
		for f: Node3D in game.foes.values():
			if f.kind == "zombie":
				return f
		return null
	await until(func() -> bool: return z.call() != null, 9.0)
	me.take("flamer")
	await wait(0.7)
	Input.action_press("fire")
	check("a zombie, and it burns", await until(func() -> bool:
		var q: Node3D = z.call()
		if q == null:
			return true
		look_at(q.global_position + Vector3(0, 1.0, 0))
		return q.mode in [6, 7], 9.0) >= 0.0)
	Input.action_release("fire")
	await until(func() -> bool: return s.call()["ring"] == [1, 1, 1, 1, 1, 0] and int(game.my()["pack"].get("fuel", 0)) == 1, 12.0)
	await wait(0.4)
	check("you see the five barrels", life._ring[0]["barrel"].visible and not life._ring[5]["barrel"].visible)
	await at_it("barrel", 5, city.ring[5])
	await press("use", 2.1)
	check("the last one: the ring's closed", await until(func() -> bool: return life.ring_closed(), 3.0) >= 0.0, s.call()["ring"])
	put(City.world(City.SQUARE + Vector2(26, 5), 0.1))
	me.take("rifle")
	await wait(0.8)
	for i in 6:
		look_at(city.ring[i] + Vector3(0, 0.5, 0))
		await wait(0.1)
		await press("fire", 0.03)
		await wait(0.2)
		if int(s.call()["giant"]) == 1:
			break
	check("boom", await until(func() -> bool: return int(s.call()["giant"]) == 1, 3.0) >= 0.0)
	check("he falls", await until(func() -> bool: return life.giant() != null and life.giant().mode == Giant.FALLEN, 9.0) >= 0.0)
	me.take("flamer")
	var g: Node3D = life.giant()
	put(City.world(Vector2(city.nearest_free(City.local(g.global_position) + Vector2(6.5, 0))), 0.1))
	await wait(0.7)
	Input.action_press("fire")
	check("you burn him", await until(func() -> bool:
		if is_instance_valid(g):
			look_at(g.global_position + Vector3(0, 1.2, 0))
		return bool(s.call()["clean"]), 20.0) >= 0.0)
	Input.action_release("fire")
	await wait(1.0)
	check("the last scene", life.scene())
	await until(func() -> bool: return not life.scene(), 21.0)
	check("the sun's out here too", life.fresh_air() == 1.0)
	await wait(1.5)
	print("FRIEND %s" % summary())
