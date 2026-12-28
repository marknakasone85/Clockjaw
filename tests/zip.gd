extends "res://tests/base.gd"
## Zip lines: building one with the buttons, riding it both ways, down to the ground and to another tree house, and lots of
## them all over the forest: everybody who gets on gets off again in a good place.

func house(tree: int, yaw: float, high: float, kind := "treehouse") -> int:
	game.add_build("ladder", game.world.tree_pos[tree], yaw, tree)
	return game.add_build(kind, game.world.tree_pos[tree], yaw, tree, {}, [], minf(high, game.world.highest(tree)))


func any_tree(tall := 6.4) -> int:
	var w: Node3D = game.world
	for i in 8000:
		var a: int = randi() % w.tree_pos.size()
		var q := Vector2(w.tree_pos[a].x, w.tree_pos[a].z)
		if w.holds(a) and not w.cut.has(a) and game.on_tree(a).is_empty() and q.length() > 30.0 and maxf(absf(q.x), absf(q.y)) < 195.0 and w.highest(a) >= tall and game.cant_build("treehouse", w.tree_pos[a], 0.0, a, tall) == "":
			return a
	return -1


## Ride it from this end. Returns "" if you end up where you should.
func ride(id: int, end: int) -> String:
	var me: Node3D = game.me
	var b: Dictionary = game.builds[id]
	put((b["ends"][end][1] as Vector3) + Vector3(0, 0.15, 0))
	if b["to"][1 + end] == "":
		me.global_position.y = game.world.ground(me.global_position.x, me.global_position.z) + 0.1
	await wait(0.25)
	me.start_zip(id, end)
	if me.zip.is_empty():
		return "didn't start"
	var low := 99.0
	var t := 0.0
	while not me.zip.is_empty() and t < 25.0:
		await get_tree().physics_frame
		t += 1.0 / 60.0
		if not me.zip.is_empty() and me.zip["t"] > 0.4:
			low = minf(low, me.global_position.y - game.world.ground(me.global_position.x, me.global_position.z))
	await wait(0.8)
	if t >= 25.0:
		return "never got there"
	if low < 0.0:
		return "through the ground (%.2f)" % low
	if not me.is_on_floor():
		return "not standing (%s)" % me.global_position
	var to: String = b["to"][2 - end]
	var home: int = game.house_on(b["tree"] if end == 1 else b["to"][0]) if to != "" else 0
	if game.shelter_at(me.global_position) != home:
		return "ended up in %d, not %d" % [game.shelter_at(me.global_position), home]
	for i in 8:                                # and you can walk away from there
		if not me.test_move(me.global_transform.translated(Vector3(0, 0.06, 0)), Vector3.FORWARD.rotated(Vector3.UP, i * PI / 4.0) * 0.5):
			return ""
	return "stuck there"


func run() -> void:
	seed(int(Settings.arg("seed")))
	var me: Node3D = game.me
	var v: Dictionary = game.my()
	var w: Node3D = game.world
	v["ups"]["pack"] = 2
	v["pack"]["wood"] = 90
	# with the buttons, down to the ground
	var a := any_tree(11.0)
	var h := house(a, 0.7, 11.0)
	await press("build")
	await press("slot7")
	await wait(0.1)
	check("on the ground you're told to climb up", me.building == "zip" and me.build_why.contains("Climb up"), [me.building, me.build_why])
	put(Builds.place(game.builds[h], Vector3(1.1, 0.1, -0.9)))
	await wait(0.4)
	var found := false
	for i in 90:                               # look round for a good spot, as you would
		me.yaw = i * 0.29
		me.pitch = -0.17 - 0.05 * (i % 4)
		await wait(0.05)
		if me.build_why == "" and not me._spot.is_empty():
			found = true
			break
	check("look at the ground, and there's a place for it", found, me.build_why)
	await wait(0.15)
	check("you see it before you build it", me._ghost != null and me._ghost.visible and me._ghost.get_child_count() > 0)
	var down: int = (me._spot["way"]["clear"] as Array).size()
	var cut: int = w.cut.size()
	await press("fire")
	await wait(0.4)
	var ids: Array = game.builds.keys().filter(func(id: int) -> bool: return game.builds[id]["kind"] == "zip")
	check("click, and there it is", ids.size() == 1 and game.builds[ids[0]]["node"] != null and v["pack"]["wood"] == 75, [ids, v["pack"]["wood"], game.hud._note])
	if ids.is_empty():
		return
	var z: int = ids[0]
	var b: Dictionary = game.builds[z]
	check("the trees in the way came down", w.cut.size() == cut + down, [cut, down, w.cut.size()])
	check("there's a gap in the wall for it", (game.builds[h]["node"].get_meta("open") as Array) == [b["to"][1]])
	# E gets you on, from inside
	put((b["ends"][0][0] as Vector3) + Vector3(0, 0.1, 0))
	await wait(0.4)
	look_at((b["wire"] as PackedVector3Array)[0] - Vector3(0, 0.45, 0))
	await wait(0.1)
	check("E: ride it", me.target.get("kind", "") == "zip", me.target)
	var s: Node3D = game.spawn_foe("clockjaw", w.on_ground(b["pos"] + Vector3(0, 0, 45)))
	s.next_call = 999.0
	s.wait = 99.0
	await press("use")
	check("off you go", not me.zip.is_empty() and me.zipping())
	var t: float = await until(func() -> bool: return s.mode != Clockjaw.WANDER, 6.0)
	check("its motor's noisy: Clockjaw hears it", t >= 0.0, s.mode)
	game.remove_foe(s)
	t = await until(func() -> bool: return me.zip.is_empty(), 15.0)
	await wait(0.6)
	check("down on the ground at the other end", t >= 0.0 and me.is_on_floor() and me.global_position.distance_to(b["to"][3]) < 2.5, me.global_position - b["to"][3])
	look_at((b["wire"] as PackedVector3Array)[(b["wire"] as PackedVector3Array).size() - 1] - Vector3(0, 0.45, 0))
	await wait(0.1)
	check("and E there takes you back up", me.target.get("kind", "") == "zip" and me.target["arg"][1] == 1, me.target)
	await press("use")
	t = await until(func() -> bool: return me.zip.is_empty() and me._hoist.is_empty(), 15.0)
	await wait(0.8)
	check("into the tree house", game.shelter_at(me.global_position) == h, me.global_position - game.builds[h]["pos"])
	# let go half way
	me.start_zip(z, 0)
	await wait(1.6)
	await press("jump")
	check("Space lets go", me.zip.is_empty())
	await wait(3.0)
	check("and you land on your feet", me.is_on_floor(), me.global_position)
	# what you can't do
	check("not too far", str(game.plan_zip(h, 0, game.builds[h]["pos"] + (b["to"][3] - game.builds[h]["pos"]).normalized() * 90.0)["why"]) != "")
	check("nor straight down", str(game.plan_zip(h, 0, game.builds[h]["pos"] + Vector3(5, 0, 0))["why"]) != "", game.plan_zip(h, 0, game.builds[h]["pos"] + Vector3(5, 0, 0))["why"])
	var wire: PackedVector3Array = b["wire"]
	var under: Vector3 = w.on_ground(Builds.along(wire, Builds.wire_long(wire) - 5.0))
	check("no hut under the low end of it", game.cant_build("hut", under, 0.0, -1) != "", game.cant_build("hut", under, 0.0, -1))
	# saved, and a friend gets the same
	game._save()
	var d: Dictionary = Profile.read_save()
	var kept: Array = d["builds"].filter(func(e: Array) -> bool: return e[0] == "zip")
	check("it's saved", kept.size() == 1 and kept[0][6] == b["to"], kept)
	game._s_lists(game._lists())
	check("a friend gets the same one", game.builds[z]["wire"] == wire)
	# lots of them, to the ground and to other houses, both ways
	var bad_: Array = []
	var made := {"ground": 0, "house": 0}
	var no := {}
	var most := 0.0
	for i in 400:
		if made["ground"] >= 14 and made["house"] >= 14:
			break
		var to_house: bool = i % 2 == 0
		if made["house" if to_house else "ground"] >= 14:
			continue
		var p := any_tree()
		var kind := "bigtree" if i % 5 == 0 and game.cant_build("bigtree", w.tree_pos[p], 0.0, p) == "" else "treehouse"
		var end: Vector3 = w.on_ground(w.tree_pos[p] + Vector3(randf_range(12.0, 60.0), 0, 0).rotated(Vector3.UP, randf() * TAU))
		var q := -1
		if to_house:
			for id: int in w.trees_near(end, 12.0):
				if w.holds(id) and game.on_tree(id).is_empty() and id != p and game.cant_build("treehouse", w.tree_pos[id], 0.0, id) == "" and w.tree_pos[id].distance_to(w.tree_pos[p]) > 12.0:
					q = id
					break
			if q < 0:
				continue
		var x := house(p, randf() * TAU, randf_range(3.0, 14.0), kind)
		var y := house(q, randf() * TAU, randf_range(3.0, 14.0)) if q >= 0 else 0
		var plan: Dictionary = game.plan_zip(x, y, end)
		if plan["why"] != "":
			no[str(plan["why"]).left(24)] = int(no.get(str(plan["why"]).left(24), 0)) + 1
			continue
		for c: int in plan["clear"]:
			w.fell(c, Vector3.ZERO)
		var l: PackedVector3Array = plan["wire"]
		most = maxf(most, Builds.wire_long(l))
		var id: int = game.add_build("zip", (l[0] + l[l.size() - 1]) * 0.5, 0.0, p, {}, [q, plan["sides"][0], plan["sides"][1], end if q < 0 else Vector3.ZERO])
		made["house" if to_house else "ground"] += 1
		await wait(0.1)
		for from in 2:
			var why := await ride(id, from)
			if why != "":
				bad_.append([why, "to a house" if to_house else "to the ground", "from end %d" % from, plan["sides"], kind])
	check("%s zip lines, ridden both ways" % made, bad_.is_empty() and made["ground"] >= 10 and made["house"] >= 8, bad_)
	print("FACT zip lines: %s, the longest %.0f m, not possible: %s" % [made, most, no])
