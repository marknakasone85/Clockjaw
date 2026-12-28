extends "res://tests/base.gd"
## The old plane: fixing it with your own hands (E, held), batteries, getting in, starting the engines, the flight, landing.

const Airfield := preload("res://scripts/game/airfield.gd")
const OldPlane := preload("res://scripts/game/plane.gd")
const Foliage := preload("res://scripts/game/foliage.gd")
const City := preload("res://scripts/game/city.gd")

## Stand somewhere on the ground where this can be reached, and look at it. False if there's nowhere.
func reach(kind: String, i: int) -> bool:
	var at: Vector3 = game.plane.spot(kind, i)
	for r: float in [1.2, 1.6, 2.0]:
		for k in 12:
			var p: Vector3 = game.world.on_ground(at + Vector3(cos(k * TAU / 12.0), 0, sin(k * TAU / 12.0)) * r) + Vector3(0, 0.06, 0)
			var q := PhysicsShapeQueryParameters3D.new()
			var sh := CapsuleShape3D.new()
			sh.radius = 0.3
			sh.height = 1.75
			q.shape = sh
			q.transform = Transform3D(Basis.IDENTITY, p + Vector3(0, 0.95, 0))
			q.collision_mask = 1 | 16
			if not game.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
				continue
			put(p)
			await wait(0.1)
			look_at(at)
			await wait(0.08)
			if game.me.target.get("kind", "") == kind and (kind == "battery" or kind == "board" or game.me.target["arg"] == i):
				return true
	return false


## The whole flight: never into anything, never under the ground, and every shot in it.
func watch(what: String, want: Array) -> void:
	var me: Node3D = game.me
	var w: Node3D = game.world
	var pl: OldPlane = game.plane
	var shots := {}
	var top := 0.0
	var low: Array = []
	var hit := {}
	var jump_ := 0.0
	var last := pl.global_position
	var bad_cam := {}
	var secs := 0.0
	while int(game.st["plane"]["mode"]) == 2:
		await get_tree().physics_frame
		if not pl.scene():
			break
		secs += 1.0 / 60.0
		var at := pl.global_position
		var h: float = at.y - w.ground(at.x, at.z)
		shots[pl._shot] = shots.get(pl._shot, 0.0) + 1.0 / 60.0
		top = maxf(top, h)
		if City.here(at) == City.here(last):
			jump_ = maxf(jump_, at.distance_to(last))
		last = at
		if h < -0.25:
			low.append([pl.t, h])
		for id: int in w.trees_near(at, 7.0):          # (its wings are 6.7 m each)
			if w.tree_pos[id].y + float(Foliage.TALL[w.tree_kind[id]]) * float(w.tree_size[id]) > at.y + 0.3:
				hit[id] = [snappedf(pl.t, 0.1), snappedf(h, 0.1)]
		var c: Vector3 = me.cam.global_position
		if City.here(at):
			for q: Vector3 in [at + pl.global_basis.x * 6.8, at - pl.global_basis.x * 6.8, at]:
				var house: Dictionary = w.city.house_at(q)
				if not house.is_empty() and float(house["h"]) + 4.5 > q.y:
					hit[str(house["lo"])] = [snappedf(pl.t, 0.1), house["h"], snappedf(q.y, 0.1)]
			var over: Dictionary = w.city.house_at(c, 0.3)
			if not over.is_empty() and float(over["h"]) > c.y:
				bad_cam[pl._shot] = "in a house"
		if c.y < w.ground(c.x, c.z) + 0.3:
			bad_cam[pl._shot] = "under the ground"
		if pl._shot in ["wheel", "grass", "land", "stop"] and not w.trees_near(c, 0.9).is_empty():
			bad_cam[pl._shot] = "in a tree"
		if pl._shot in ["chase", "in", "wing"]:
			for id: int in w.trees_near(c, 1.5):
				if w.tree_pos[id].y + float(Foliage.TALL[w.tree_kind[id]]) * float(w.tree_size[id]) > c.y:
					bad_cam[pl._shot] = "in a tree"
	check("%s: about 40 seconds, high up" % what, secs > 26.0 and secs < 55.0 and top > 40.0 and top < 90.0, [secs, top])
	check("%s: never under the ground, and no jumps" % what, low.is_empty() and jump_ < 1.2, [low.slice(0, 4), jump_])
	check("%s: it doesn't hit anything" % what, hit.is_empty(), hit)
	check("%s: every shot's in it" % what, want.all(func(n: String) -> bool: return float(shots.get(n, 0.0)) > 1.2) and shots.size() == want.size(), shots)
	check("%s: the camera's never inside anything" % what, bad_cam.is_empty(), bad_cam)
	await wait(0.4)


func says() -> Array:
	return game.hud._advice(game.my(), game.me)


func run() -> void:
	Profile.data["tried"] = {"shop": true}
	var me: Node3D = game.me
	var v: Dictionary = game.my()
	var w: Node3D = game.world
	var pl: OldPlane = game.plane
	var s: Dictionary = game.st["plane"]
	game.st["hour"] = 9.0
	check("there's an airstrip, with a broken plane on it", pl != null and pl.left().size() == 9 and pl.to_do() == "5 holes, 2 engines and 2 batteries to go", pl.to_do())
	# the way there
	var trail: Dictionary = w.trucks[-1]
	check("tire tracks go to it from the road, and there's a sign", trail.has("strip") and w.has_node("Signpost") and w.road_gap(Vector2(trail["trail"][0].x, trail["trail"][0].z)) < 1.5)
	put(w.on_ground(pl.global_position + pl.global_basis.x * 12.0) + Vector3(0, 0.1, 0))
	v["pack"]["scrap"] = 0
	await wait(1.2)
	check("you find it, and it goes on the map", game.hud.atlas.found.has(w.places.size() - 1) and w.places[-1]["kind"] == "strip")
	check("the screen says what it needs, and where there's scrap: in the truck", str(says()[0]).contains("OLD PLANE") and str(says()[1]).contains("5 holes") and str(says()[1]).contains("truck") and (says()[3] as Vector3).distance_to(trail["pos"]) < 3.3, says())
	game.st["loads"].append(w.trucks.size() - 1)
	check("or in a heap", says().size() == 4 and w.scrap_spots.has(says()[3]), says())
	# without what it takes
	check("you can get at the door", await reach("board", 0), me.target)
	check("but it can't fly yet", str(me.target["text"]).contains("can't fly"), me.target)
	await press("use")
	check("(really)", pl.aboard(me.id) < 0)
	check("no scrap: it says how much", await reach("patch", 0) and me.target["long"] == "" and str(me.target["text"]).contains("3 scrap"), me.target)
	await press("use", 2.6)
	check("(and nothing happens)", int(s["holes"][0]) == 0)
	# all of it, by hand
	v["pack"]["scrap"] = 31
	check("now the screen says to hold E, and where", str(says()[1]).contains("Hold E") and says().size() == 4, says())
	var not_: Array = []
	for i in 5:
		if not await reach("patch", i):
			not_.append("hole %d" % i)
			continue
		await press("use", 2.1)
		if int(s["holes"][i]) != 1:
			not_.append("hole %d wasn't patched" % i)
	for i in 2:
		if not await reach("engine", i):
			not_.append("engine %d" % i)
			continue
		await press("use", 3.4)
		if int(s["eng"][i]) != 1:
			not_.append("engine %d wasn't fixed" % i)
	check("five holes and two engines, each by holding E", not_.is_empty(), not_)
	check("it cost 31 scrap", int(v["pack"]["scrap"]) == 0, v["pack"]["scrap"])
	check("patches on, covers shut", pl.model._patches.all(func(n: Node3D) -> bool: return n.visible) and pl.model._shut.all(func(n: Node3D) -> bool: return n.visible) and not pl.model._bent[0].visible)
	check("then it only needs batteries, and here's where to get scrap for them", str(says()[0]).contains("BATTERIES") and str(says()[1]).contains("20 scrap") and w.scrap_spots.has(says()[3]), says())
	check("no battery: it says who sells them", await reach("battery", 0) and str(me.target["text"]).contains("man in the mask"), me.target)
	put(Bunker.SHOP + Vector3(0, -1.2, 1.4))
	v["pack"]["scrap"] = 25
	var which: int = range(GD.SHOP.size()).filter(func(i: int) -> bool: return GD.SHOP[i][0] == "battery")[0]
	for i in 3:
		game.do("buy", which)
	check("he sells two, and you can't carry more", int(v["pack"]["battery"]) == 2 and int(v["pack"]["scrap"]) == 5, v["pack"])
	for i in 2:
		check("battery %d goes in" % (i + 1), await reach("battery", 0) and str(me.target["text"]).contains("Put a battery"), me.target)
		await press("use")
	check("and now it can fly", pl.ready_to_fly() and int(v["pack"]["battery"]) == 0 and str(says()[0]).contains("READY"), says())
	# getting in
	check("in through the door", await reach("board", 0), me.target)
	await press("use")
	await wait(0.2)
	check("you're in the pilot's seat", pl.aboard(me.id) == 0 and me.riding == OldPlane.RIDE and me.cam.global_position.distance_to(pl.seat_point(0)) < 1.0, me.riding)
	await press("use")
	await wait(0.2)
	check("E: out again, and not inside anything", me.riding == 0 and me.global_position.distance_to(pl.global_position) < 5.0 and not me.test_move(me.global_transform.translated(Vector3(0, 0.05, 0)), Vector3.ZERO), me.global_position)
	await reach("board", 0)
	await press("use")
	await wait(0.2)
	# not now
	game.st["hour"] = 22.0
	await wait(0.1)
	check("not in the dark", str(says()[0]).contains("CAN'T"), says())
	await press("jump")
	check("(really)", int(s["mode"]) == 0)
	game.st["hour"] = 10.0
	var car: int = game.cars.keys()[0]
	var was: Vector3 = game.cars[car].global_position
	var mid := Airfield.at(w.strip, 70.0, 2.0)
	game.cars[car].global_position = Vector3(mid.x, w.ground(mid.x, mid.y) + 0.2, mid.y)
	await wait(0.3)
	await press("jump")
	check("not with a buggy on the runway", int(s["mode"]) == 0 and pl.cant_go().contains("runway"), pl.cant_go())
	game.cars[car].global_position = was
	await wait(0.3)
	# the engines
	var far := Airfield.at(w.strip, 14.0, 120.0 * (1.0 if absf(Airfield.at(w.strip, 14.0, 120.0).x) < 200.0 and absf(Airfield.at(w.strip, 14.0, 120.0).y) < 200.0 else -1.0))
	var him: Node3D = game.spawn_foe("clockjaw", w.on_ground(Vector3(far.x, 0, far.y)))
	await wait(0.3)
	check("the screen says how", str(says()[1]).contains("Space"), says())
	await press("jump")
	check("Space starts the engines", int(s["mode"]) == 1, s["mode"])
	await wait(4.0)
	check("Clockjaw hears it from %d m away, and comes" % int(him.global_position.distance_to(pl.global_position)), him.mode in [Clockjaw.LISTEN, Clockjaw.SEEK, Clockjaw.CHASE] and him.heard_at.distance_to(pl.global_position) < 12.0, him.mode)
	await press("use")
	await wait(0.4)
	check("everybody out: they stop", int(s["mode"]) == 0 and me.riding == 0)
	game.remove_foe(him)
	await reach("board", 0)
	await press("use")
	await press("jump")
	await wait(9.0)
	check("both propellers turn", pl.model.spin[0] > 0.9 and pl.model._discs[0].visible, pl.model.spin)
	# the flight
	var thing: Node3D = game.spawn_foe("faker", w.on_ground(Vector3(mid.x, 0, mid.y)))
	check("off it goes", await until(func() -> bool: return int(s["mode"]) == 2, 12.0) >= 0.0)
	check("nothing's left standing on the runway", not Airfield.on_runway(w.strip, Vector2(thing.global_position.x, thing.global_position.z), 0.0))
	game.remove_foe(thing)
	check("nothing can get at you up there", game.people().is_empty() and game.nearest_person(me.global_position, 50.0) == null)
	await wait(0.2)
	check("the screen shows the flight", pl.scene() and game.hud.atlas.big == false)
	await watch("there", ["wheel", "grass", "chase", "wing", "seat", "in", "land", "stop"])
	check("you're in the city, by the plane, on the avenue", City.here(me.global_position) and game.in_city() and pl.global_position.distance_to(w.city.strip["plane"]) < 0.1 and me.global_position.distance_to(pl.global_position) < 6.0 and me.is_on_floor(), me.global_position)
	check("you can walk away", not me.test_move(me.global_transform.translated(Vector3(0, 0.05, 0)), (me.global_position - pl.global_position).normalized() * 0.5))
	check("ticked off the list", preload("res://scripts/game/goals.gd").done("plane") and int(s["flights"]) == 1)
	check("every place in the forest is on the map now", game.hud.atlas.found.size() == w.places.size())
	check("the city's there, and brown", w.city.visible and w.murk == 1.0)
	await reach("board", 0)
	await press("use")
	await press("jump")
	check("and back again", await until(func() -> bool: return int(s["mode"]) == 2, 20.0) >= 0.0)
	await wait(0.2)
	await watch("back", ["wheel", "grass", "chase", "wing", "tip", "in", "land", "stop"])
	check("home: the plane's where it was", not game.in_city() and pl.global_position.distance_to(w.strip["plane"]) < 0.1 and me.global_position.distance_to(pl.global_position) < 6.0 and me.is_on_floor(), me.global_position)
	check("the forest looks as it did", w.aloft == 0.0 and w.murk == 0.0 and not w.city.visible and w._far_trees[0].visibility_range_end == 190.0 and me.cam.far == 420.0)
	# again, and skipping it
	await reach("board", 0)
	await press("use")
	await press("jump")
	await until(func() -> bool: return int(s["mode"]) == 2, 20.0)
	await wait(4.0)
	await press("jump")
	check("Space skips it", await until(func() -> bool: return int(s["mode"]) == 0, 2.0) >= 0.0)
	# building
	var r := Airfield.at(w.strip, 60.0, 0.0)
	check("no huts on the runway", game.cant_build("hut", w.on_ground(Vector3(r.x, 0, r.y)), 0.0, -1).contains("runway"), game.cant_build("hut", w.on_ground(Vector3(r.x, 0, r.y)), 0.0, -1))
	# saving
	await reach("board", 0)
	await press("use")
	await wait(0.2)
	s["mode"] = 2
	game._save()
	var d: Dictionary = Profile.read_save()
	check("it's in the save", d["air"] == true and d["st"]["plane"]["holes"] == [1, 1, 1, 1, 1] and int(d["st"]["plane"]["bat"]) == 2)
	check("and you're on the ground in it", absf(d["who"].values()[0]["at"].y - w.ground(d["who"].values()[0]["at"].x, d["who"].values()[0]["at"].z)) < 0.3, d["who"].values()[0]["at"])
	game._load_save()
	check("opened again, it's parked, and still mended", int(game.st["plane"]["mode"]) == 0 and game.st["plane"]["in"] == [0, 0, 0, 0] and pl.ready_to_fly())
