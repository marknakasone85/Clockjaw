extends "res://tests/base.gd"
## Bridges between tree houses: building one with the real buttons, walking over lots of them both ways, and what Clockjaw
## Head makes of them.

func keys(on: Array) -> void:
	for a: String in ["forward", "back", "sprint", "jump"]:
		if a in on:
			Input.action_press(a)
		else:
			Input.action_release(a)


func up_in(id: int) -> Vector3:
	return Builds.world(game.builds[id], Vector3(1.1, GD.TREE_FLOOR + 0.1, -0.9))


## Two good trees this far apart (and nothing built on them).
func pair(lo: float, hi: float) -> Array:
	var w: Node3D = game.world
	for i in 6000:
		var a: int = randi() % w.tree_pos.size()
		if not w.holds(a) or w.cut.has(a) or not game.on_tree(a).is_empty() or Vector2(w.tree_pos[a].x, w.tree_pos[a].z).length() > 190.0 or Vector2(w.tree_pos[a].x, w.tree_pos[a].z).length() < 25.0:
			continue
		for b: int in w.trees_near(w.tree_pos[a], hi):
			var d := Vector2(w.tree_pos[a].x - w.tree_pos[b].x, w.tree_pos[a].z - w.tree_pos[b].z).length()
			if b != a and d > lo and w.holds(b) and game.on_tree(b).is_empty() and absf(w.tree_pos[a].y - w.tree_pos[b].y) < 3.0:
				return [a, b]
	return []


func house(tree: int, yaw: float) -> int:
	game.add_build("ladder", game.world.tree_pos[tree], yaw, tree)
	return game.add_build("treehouse", game.world.tree_pos[tree], yaw, tree)


## Walk from one tree house over the bridge into the other, the way a person would: to the gap, across, in.
func cross(from: int, to: int, bridge: int) -> bool:
	var me: Node3D = game.me
	var b: Dictionary = game.builds[bridge]
	var line: PackedVector3Array = b["line"].duplicate()
	if line[0].distance_to(game.builds[from]["pos"]) > line[line.size() - 1].distance_to(game.builds[from]["pos"]):
		line.reverse()
	var into := (line[0] - line[1]).normalized()          # (from just inside the gap: the trunk and the bed are for people to walk round)
	put(line[0] + into * 0.85 + Vector3(0, 0.15, 0))
	await wait(0.3)
	var pts: Array = []
	pts.append(line[0] + into * 0.7)
	pts.append_array(Array(line))
	pts.append(line[line.size() - 1] + (line[line.size() - 1] - line[line.size() - 2]).normalized() * 0.6)
	var i := 0
	var t := 0.0
	while i < pts.size() and t < 30.0:
		var d: Vector3 = (pts[i] as Vector3) - me.global_position
		if Vector2(d.x, d.z).length() < 0.35:
			i += 1
			continue
		me.yaw = atan2(-d.x, -d.z)
		keys(["forward"])
		await get_tree().physics_frame
		t += 1.0 / 60.0
		if me.global_position.y < minf(line[0].y, line[line.size() - 1].y) - 2.5:          # fell off
			break
	keys([])
	await wait(0.2)
	return game.shelter_at(me.global_position) == to


func run() -> void:
	seed(int(Settings.arg("seed")))
	var me: Node3D = game.me
	var v: Dictionary = game.my()
	var w: Node3D = game.world
	v["guns"] = ["pistol", "harpoon"]
	# with the buttons
	var two := pair(10.0, 15.0)
	var a := house(two[0], 0.4)
	var c := house(two[1], 2.1)
	v["pack"]["wood"] = 30
	put(spot(30, 95))
	await wait(0.3)
	await press("build")
	await press("slot5")
	await wait(0.2)
	check("from the ground you're told to climb up", me.building == "bridge" and me.build_why.contains("Climb up"), [me.building, me.build_why])
	put(up_in(a))
	await wait(0.3)
	look_at(game.builds[c]["pos"] + Vector3(0, GD.TREE_FLOOR + 1.0, 0))
	await wait(0.2)
	var cut := 0
	while me.build_why.contains("tree in the way") and cut < 6:
		var plan: Dictionary = game.plan_bridge(a, c)
		check("you see a red one when a tree's in the way", me._ghost != null and me._ghost.visible, me.build_why) if cut == 0 else null
		game.world.fell(plan["tree"], Vector3.ZERO)
		cut += 1
		await wait(0.2)
	check("look at the other tree house, and there's room for a bridge", me.build_why == "" and not me._spot.is_empty(), me.build_why)
	v["pack"]["wood"] = 6
	await wait(0.1)
	check("it takes wood", me.build_why.contains("need 10"), me.build_why)
	v["pack"]["wood"] = 30
	await wait(0.1)
	await press("fire")
	await wait(0.4)
	var ids: Array = game.builds.keys().filter(func(id: int) -> bool: return game.builds[id]["kind"] == "bridge")
	check("click, and there it is", ids.size() == 1 and game.builds[ids[0]]["node"] != null and v["pack"]["wood"] == 20, [ids, v["pack"]["wood"], game.hud._note])
	if ids.is_empty():
		return
	var b: Dictionary = game.builds[ids[0]]
	check("both tree houses have a gap for it", (game.builds[a]["node"].get_meta("open") as Array).size() == 1 and (game.builds[c]["node"].get_meta("open") as Array).size() == 1)
	check("only one between the same two", str(game.plan_bridge(a, c)["why"]).contains("already"), game.plan_bridge(a, c)["why"])
	me.stop_building()
	check("you can walk over it", await cross(a, c, ids[0]), me.global_position)
	check("and back", await cross(c, a, ids[0]), me.global_position)
	var line: PackedVector3Array = b["line"]
	put(line[line.size() / 2] + Vector3(0, 0.2, 0))
	await wait(0.4)
	check("you're safe up there", game.shelter_at(me.global_position) == ids[0] and not game.reachable(me) and me.is_on_floor(), me.global_position)
	# Clockjaw has to go round it
	var mid := (line[0] + line[line.size() - 1]) * 0.5
	var across_ := (line[line.size() - 1] - line[0]).normalized().rotated(Vector3.UP, PI * 0.5) * Vector3(1, 0, 1)
	put(Vector3(4, -13.8, 6))
	var s: Node3D = game.spawn_foe("clockjaw", w.on_ground(mid + across_ * 22.0))
	var near := 99.0
	var t := 0.0
	while t < 30.0:
		s.mode = Clockjaw.SEEK
		s.left = 9.0
		s.heard_at = w.on_ground(mid - across_ * 20.0)
		await get_tree().physics_frame
		t += 1.0 / 60.0
		var h := Vector2(s.global_position.x, s.global_position.z)
		near = minf(near, Geometry2D.get_closest_point_to_segment(h, Vector2(line[1].x, line[1].z), Vector2(line[line.size() - 2].x, line[line.size() - 2].z)).distance_to(h))
		if Vector2(s.global_position.x - s.heard_at.x, s.global_position.z - s.heard_at.z).length() < 5.0:
			break
	check("Clockjaw walks round it, not through it", t < 30.0 and near > 0.7, [t, near])
	game.remove_foe(s)
	# saved, and there again
	game._save()
	var d: Dictionary = Profile.read_save()
	var kept: Array = d["builds"].filter(func(e: Array) -> bool: return e[0] == "bridge")
	check("it's saved", kept.size() == 1 and kept[0][6] == b["to"], kept)
	game._s_lists(game._lists())
	check("a friend gets the same one", game.builds[ids[0]]["to"] == b["to"] and game.builds[ids[0]]["line"] == line)
	# lots of them: any way round, any length, up and down hill, and three from one house
	var bad_: Array = []
	var made := 0
	var no := {}
	for i in 60:
		if made >= 14:
			break
		var p := pair(5.5, 22.0)
		if p.is_empty():
			continue
		var x := house(p[0], randf() * TAU)
		var y := house(p[1], randf() * TAU)
		var plan: Dictionary = game.plan_bridge(x, y)
		var n := 0
		while plan["why"].contains("in the way") and n < 9:
			w.fell(plan["tree"], Vector3.ZERO)
			plan = game.plan_bridge(x, y)
			n += 1
		if plan["why"] != "":
			no[plan["why"].left(22)] = int(no.get(plan["why"].left(22), 0)) + 1
			continue
		var l: PackedVector3Array = plan["line"]
		var id: int = game.add_build("bridge", (l[0] + l[l.size() - 1]) * 0.5, 0.0, p[0], {}, [p[1], plan["sides"][0], plan["sides"][1]])
		made += 1
		await wait(0.1)
		for way: Array in [[x, y], [y, x]]:
			if not await cross(way[0], way[1], id):
				bad_.append([plan["sides"], "%.1f m long" % l[0].distance_to(l[l.size() - 1]), "%.1f up" % (l[l.size() - 1].y - l[0].y), "stopped at", (me.global_position - (l[0] if way[0] == x else l[l.size() - 1])).snapped(Vector3.ONE * 0.1)])
	check("%d bridges, walked over both ways" % made, bad_.is_empty() and made >= 10, bad_)
	print("FACT bridges: %d fine, not possible: %s" % [made, no])
	# jump about on one, and lean on the ropes: nobody falls off
	put(line[line.size() / 2] + Vector3(0, 0.2, 0))
	var fell := 0
	var on := true
	for i in 160:
		if i % 4 == 0:
			me.yaw = randf() * TAU
			keys(["forward", "sprint"] + (["jump"] if i % 8 == 0 else []))
		await wait(0.0625)
		var where: int = game.shelter_at(me.global_position)
		if where == 0 and on and me.global_position.y < minf(line[0].y, line[line.size() - 1].y) - 1.5:
			fell += 1
		on = where == ids[0]
		if where != ids[0]:                    # (into a tree house: back to the middle)
			put(line[line.size() / 2] + Vector3(0, 0.2, 0))
			on = true
	keys([])
	check("the ropes hold you", fell == 0, fell)
