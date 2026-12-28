extends "res://tests/citybase.gd"
## Building on the roofs of the dead city, with the real keys: wood from old furniture, a hut, a bridge, zip lines.

func run() -> void:
	_tops()
	await go_there(11.0)
	var me: Node3D = game.me
	var v: Dictionary = game.my()
	v["pack"]["wood"] = 0
	check("first of all: get up on a roof", str(says()[0]).contains("ROOF") and says().size() == 4, says())
	var first: Dictionary = city.houses.filter(func(h: Dictionary) -> bool: return h.get("first", false))[0]
	var l: Dictionary = city.ladders.filter(func(e: Dictionary) -> bool: return city.house_at(e["pos"], 0.3) == first)[0]
	check("the marker's at the first ladder", (says()[3] as Vector3).distance_to(l["pos"]) < 2.0, says())
	check("up you go", await climb(l))
	check("then wood, and it points at old furniture up here", str(says()[0]).contains("WOOD") and (says()[3] as Vector3).y > 3.0, says())
	var on_it: Array = range(city.junk.size()).filter(func(i: int) -> bool: return city.house_at(city.junk[i]["pos"]) == first and city.junk[i]["pos"].y > 2.0)
	check("there's something to break up", not on_it.is_empty() and await at_it("junk", on_it[0], city.junk[on_it[0]]["pos"], city.junk[on_it[0]]["pos"].y), on_it)
	await press("use", 1.5)
	check("hold E: seven wood", int(v["pack"]["wood"]) == 7 and on_it[0] in game.st["city"]["broke"], v["pack"]["wood"])
	await wait(0.4)
	check("and it's gone", not life._junk[on_it[0]].visible)
	v["pack"]["wood"] = 40
	# not in the street
	check("not down in the street", game.cant_build("hut", City.world(Vector2(3, 30)), 0.0, -1).contains("roof"))
	var m: Vector2 = (first["lo"] + first["hi"]) * 0.5
	# B, and find a place by turning round
	await press("build")
	check("B: a hut", me.building == "hut", me.building)
	var ok := false
	for spot: Vector2 in [m, m + Vector2(2, 2), m + Vector2(-2, 2), m + Vector2(2, -2), m + Vector2(-2, -2)]:
		for i in 12:
			put(City.world(spot, float(first["h"]) + 0.1))
			me.yaw = i * TAU / 12.0
			await wait(0.07)
			if me.build_why == "":
				ok = true
				break
		if ok:
			break
	check("there's room for one on the very first roof", ok, me.build_why)
	await press("fire")
	await wait(0.3)
	var huts: Array = game.builds.values().filter(func(b: Dictionary) -> bool: return b["kind"] == "hut")
	check("a hut on the roof", huts.size() == 1 and absf(huts[0]["pos"].y - float(first["h"])) < 0.01, huts)
	check("ticked off", preload("res://scripts/game/goals.gd").done("rooftop"))
	check("you're safe inside it", game.shelter_at(Builds.world(huts[0], Vector3(0.45, 0.3, 0.4))) == huts[0]["id"])
	# a bridge to another roof
	v["pack"]["wood"] = 40
	var others: Array = city.houses.filter(func(h: Dictionary) -> bool: return h["kind"] == "roof" and h != first)
	var made := false
	for h: Dictionary in city.houses.filter(func(e: Dictionary) -> bool: return e["kind"] == "roof"):
		for o: Dictionary in city.houses:
			if made or o == h or o["kind"] != "roof":
				continue
			var p := City.world(Roofs._into(h, Roofs._into(o, (h["lo"] + h["hi"]) * 0.5, 0.8), 0.8), h["h"])
			put(p + Vector3(0, 0.1, 0))
			await wait(0.1)
			me.start_building("rbridge")
			look_at(City.world(Roofs._into(o, City.local(p), 0.8), float(o["h"]) + 0.3))
			await wait(0.15)
			if me.build_why == "":
				await press("fire")
				await wait(0.3)
				made = game.builds.values().any(func(b: Dictionary) -> bool: return b["kind"] == "rbridge")
				if made:
					var b: Dictionary = game.builds.values().filter(func(e: Dictionary) -> bool: return e["kind"] == "rbridge")[0]
					var a: Vector3 = b["to"][0]
					var z: Vector3 = b["to"][1]
					put(a + Vector3(0, 0.15, 0))
					await wait(0.3)
					look_at(z + Vector3(0, 1.6, 0))
					Input.action_press("forward")
					var t: float = await until(func() -> bool: return Vector2(me.global_position.x - z.x, me.global_position.z - z.z).length() < 1.0, 14.0)
					Input.action_release("forward")
					check("a bridge from roof to roof (%d m), and you can walk over it" % int(a.distance_to(z)), t >= 0.0 and me.global_position.y > minf(a.y, z.y) - 0.6, [t, me.global_position, z])
			me.stop_building()
	check("somewhere two roofs are close enough", made)
	# down to the street on a wire
	put(City.world(m, float(first["h"]) + 0.1))
	v["pack"]["wood"] = 40
	me.start_building("rzip")
	ok = false
	for i in 90:
		put(City.world(m + Vector2.from_angle(i * 0.9) * 4.5, float(first["h"]) + 0.1))
		me.yaw = -i * 0.9 - PI * 0.5 + 0.3 * sin(i)
		me.pitch = -0.3 - 0.12 * (i % 4)
		await wait(0.06)
		if me.build_why == "" and me._spot.has("end") and (me._spot["end"] as Vector3).y < 0.1:
			ok = true
			break
	check("a zip line down to the street fits somewhere", ok, me.build_why)
	await press("fire")
	await wait(0.3)
	var zips: Array = game.builds.values().filter(func(b: Dictionary) -> bool: return b["kind"] == "rzip")
	check("built", zips.size() == 1 and zips[0].has("wire"), zips.size())
	put(zips[0]["ends"][0][0] + Vector3(0, 0.1, 0))
	await wait(0.2)
	look_at((zips[0]["wire"] as PackedVector3Array)[0] - Vector3(0, 0.45, 0))
	await wait(0.1)
	check("E at the end of it", me.target.get("kind", "") == "zip", [me.target, me.global_position, zips[0]["ends"], (zips[0]["wire"] as PackedVector3Array)[0], me.cam.global_position, me.aim_dir()])
	await press("use")
	await until(func() -> bool: return me.zip.is_empty() and me.is_on_floor(), 14.0)
	check("and down you come", me.global_position.y < 0.6 and me.global_position.distance_to(zips[0]["ends"][1][0]) < 4.0, me.global_position)
	check("nothing across the avenue", Roofs._avenue(City.world(Vector2(-16, 10)), City.world(Vector2(16, 10))))
	# a night up here
	game.st["hour"] = 21.0
	put(Builds.world(huts[0], Vector3(0.45, 0.4, 0.3)))
	await wait(0.3)
	check("to bed", str(says()[0]).contains("BED"), says())
	game.do("bed", huts[0]["id"])
	var day: int = game.st["day"]
	check("the night goes by", await until(func() -> bool: return int(game.st["day"]) > day, 20.0) >= 0.0 and game.my()["hp"] == 100.0)
	# saving
	game._save()
	var d: Dictionary = Profile.read_save()
	check("it's all in the save, and where you are", int(d["st"]["place"]) == 1 and d["builds"].size() == game.builds.size() and City.here(d["who"].values()[0]["at"]))
	var n: int = game.builds.size()
	for id: int in game.builds:
		game.builds[id]["node"].queue_free()
	game.builds.clear()
	game._load_save()
	await wait(0.3)
	check("and it all comes back", game.builds.size() == n and game.builds.values().all(func(b: Dictionary) -> bool: return b["node"] != null) and game.in_city())


## Nothing's hollow from above, except the ruins: every other house has a top, and what you see is what you stand on. (Two kids climbed up and
## found four walls with nothing in them, 28 December 2026.)
func _tops() -> void:
	var c: Node3D = game.world.city
	var top: TriangleMesh = (c.get_node("Look/Roofs/Mesh") as MeshInstance3D).mesh.generate_triangle_mesh()
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	var hollow: Array = []
	var air: Array = []
	var n := 0
	for h: Dictionary in c.houses:
		if not h["kind"] in ["roof", "loft", "wall"]:
			continue
		var low: float = float(h["h"]) - (2.7 if h["kind"] == "wall" else 0.4)
		for x in 5:
			for z in 5:
				var q: Vector2 = (h["lo"] as Vector2) + ((h["hi"] - h["lo"]) as Vector2) * Vector2(0.06 + 0.22 * x, 0.06 + 0.22 * z)
				var from := Vector3(q.x, float(h["h"]) + 12.0, q.y)
				var seen: Dictionary = top.intersect_ray(from, Vector3.DOWN)
				var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(c.ORIGIN + from, c.ORIGIN + Vector3(q.x, -1.0, q.y), 1))
				n += 1
				if seen.is_empty() or (seen["position"] as Vector3).y < low:
					hollow.append([h["kind"], q])
				elif h["kind"] == "wall" and absf((seen["position"] as Vector3).y - (hit["position"] as Vector3).y) > 0.45 and (seen["position"] as Vector3).y < (hit["position"] as Vector3).y:
					air.append([h["seed"], q, seen["position"].y, hit["position"].y])
	check("every house but the ruins has a top (%d spots looked at)" % n, n > 800 and hollow.is_empty(), [hollow.size(), hollow.slice(0, 3)])
	check("and nobody stands on air", air.is_empty(), [air.size(), air.slice(0, 3)])
