extends "res://tests/base.gd"
## Tree houses as high as you like: the meter (W and S), what it costs, ladders that fit, the big one with two beds, and
## Clockjaw's hand in the low ones.

func good_tree(from: Vector3, big := false) -> int:
	for id: int in game.world.trees_near(from, 90.0):
		var q: Vector3 = game.world.tree_pos[id]
		if game.world.holds(id) and game.on_tree(id).is_empty() and game.world.highest(id) >= 13.0 and q.length() > 24.0 and game.world.slope(q.x, q.z).y > 0.98 and (game.world.trees_near(q, 5.0) as Array).size() == 1:
			if not big or game.cant_build("bigtree", q, 0.0, id) == "":
				return id
	return -1


func hold(action: String, sec: float) -> void:
	Input.action_press(action)
	await wait(sec)
	Input.action_release(action)
	await wait(0.05)


## Up the ladder with W, from the ground. Returns how long it took.
func climb(tree: int) -> float:
	var me: Node3D = game.me
	var lad: Dictionary = game.builds[game.on_tree(tree)["ladder"]]
	var home: int = game.house_on(tree)
	put(Builds.world(lad, Vector3(0, 0.3, 1.5)))
	await wait(0.4)
	me.yaw = lad["yaw"]
	me.pitch = 0.2
	Input.action_press("forward")
	var t: float = await until(func() -> bool: return me.is_on_floor() and me.climbing == 0 and me._hoist.is_empty() and game.shelter_at(me.global_position) == home, 9.0)
	Input.action_release("forward")
	return t


func run() -> void:
	seed(3)
	var me: Node3D = game.me
	var v: Dictionary = game.my()
	var w: Node3D = game.world
	v["ups"]["pack"] = 2
	v["pack"]["wood"] = 90
	var a := good_tree(Vector3(0, 0, 45))
	var at: Vector3 = w.tree_pos[a]
	put(spot(at.x + 0.3, at.z + 3.0))
	await wait(0.4)
	look_at(at + Vector3(0, 1.4, 0))
	await press("build")
	await press("slot2")
	await wait(0.1)
	check("without a ladder W still walks", not me.picking and me.build_why.contains("ladder"), me.build_why)
	await press("slot1")
	await wait(0.1)
	await press("fire")
	await wait(0.6)
	check("with one, you're choosing the height", me.building == "treehouse" and me.picking and absf(me.high - GD.TREE_FLOOR) < 0.01, [me.building, me.picking, me.high, me.build_why])
	var was: Vector3 = me.global_position
	check("it costs 14 there", me.build_cost() == 14, me.build_cost())
	await hold("forward", 1.0)
	check("W: higher", me.high > 9.0 and me.high < 10.2, me.high)
	check("the ghost goes up with it", me._ghost != null and absf(me._ghost.global_position.y - at.y - (me.high - me._ghost_high)) < 0.15, me._ghost.global_position.y - at.y)
	check("you stand still meanwhile", me.global_position.distance_to(was) < 0.1, me.global_position.distance_to(was))
	check("higher costs more", me.build_cost() > 14, me.build_cost())
	look_at(at + Vector3(0, 11.0, 0))
	await wait(0.2)
	check("look up at it and it stays on its tree", me.picking and me._spot.get("tree", -1) == a, me._spot)
	await hold("forward", 4.0)
	check("up to %.1f m on this tree" % w.highest(a), absf(me.high - w.highest(a)) < 0.01, me.high)
	await hold("back", 6.0)
	check("S: lower, down to 3 m", absf(me.high - GD.TREE_LOW) < 0.01 and me.build_cost() == 8, [me.high, me.build_cost()])
	var wood: int = v["pack"]["wood"]
	await press("fire")
	await wait(0.4)
	var low: int = game.house_on(a)
	check("a low one, for 8 wood", low != 0 and absf(Builds.high(game.builds[low]) - 3.0) < 0.01 and v["pack"]["wood"] == wood - 8, [low, v["pack"]["wood"], game.hud._note])
	check("the ladder's as tall as it needs to be", absf(Builds.high(game.builds[game.on_tree(a)["ladder"]]) - 3.0) < 0.01)
	var t := await climb(a)
	check("up the short ladder", t >= 0.0, "%.1f s" % t)
	# a high one, big, by the same buttons
	var b := good_tree(at + Vector3(20, 0, 0), true)
	check("a tree for the big one", b >= 0)
	var bt: Vector3 = w.tree_pos[b]
	game.add_build("ladder", bt, 0.0, b)
	v["pack"]["wood"] = 90
	put(spot(bt.x + 0.2, bt.z + 3.2))
	await wait(0.4)
	look_at(bt + Vector3(0, 1.4, 0))
	await press("build")
	await press("slot6")
	await wait(0.2)
	check("6 is the big one", me.building == "bigtree" and me.picking and me.build_cost() == 24, [me.building, me.picking, me.build_why])
	await hold("forward", 5.0)
	wood = me.build_cost()
	check("even the highest big one fits in your pack", wood <= int(GD.PACK["wood"]), wood)
	await press("fire")
	await wait(0.4)
	var big: int = game.house_on(b)
	check("there it is, way up", big != 0 and Builds.high(game.builds[big]) >= 13.0 and v["pack"]["wood"] == 90 - wood, [big, v["pack"]["wood"], me.build_why])
	t = await climb(b)
	check("all the way up the tall ladder", t >= 0.0, "%.1f s" % t)
	# its chest and beds
	put(Builds.place(game.builds[big], Vector3(-1.2, 0.1, 1.6)))
	await wait(0.4)
	look_at(Builds.place(game.builds[big], Vector3(-1.3, 0.45, 2.55)))
	await wait(0.1)
	check("E opens its chest", me.target.get("kind", "") == "chest", me.target)
	v["pack"]["scrap"] = 150
	game.builds[big]["store"]["scrap"] = 190
	game.do("chest", [big, "scrap", 150])
	check("it holds more than the others", game.builds[big]["store"]["scrap"] == 340, game.builds[big]["store"]["scrap"])
	var beds: Array = Builds.INSIDE["bigtree"]["beds"]
	check("two beds", beds.size() == 2 and GD.BUILD["bigtree"]["beds"] == 2)
	for i in 2:
		put(Builds.place(game.builds[big], Vector3([-1.5, 1.5][i], 0.1, -1.2)))
		await wait(0.3)
		look_at(Builds.place(game.builds[big], (beds[i][0] as Vector3) + Vector3(0, 0.5, 0.2)))
		await wait(0.1)
		check("E on bed %d" % (i + 1), me.target.get("kind", "") == "bed" and me.target.get("arg", 0) == big, me.target)
	check("nobody builds a second one on that tree", game.cant_build("treehouse", bt, 0.0, b, 5.0).contains("already"), game.cant_build("treehouse", bt, 0.0, b, 5.0))
	# not too high for a small tree, whatever a friend's computer says
	var c := -1
	for id: int in w.trees_near(at, 150.0):
		if w.holds(id) and w.highest(id) < 8.0 and game.on_tree(id).is_empty():
			c = id
			break
	game.add_build("ladder", w.tree_pos[c], 0.0, c)
	put(w.tree_pos[c] + Vector3(0, 0.2, 2.0))
	game.do("build", ["treehouse", w.tree_pos[c], 0.0, c, 14.0])
	check("a small tree doesn't go up to 14 m", game.house_on(c) == 0 and w.highest(c) < 8.0, w.highest(c))
	# saved with their heights; a game saved before there were any still loads
	game._save()
	var d: Dictionary = Profile.read_save()
	var kept := {}
	for e: Array in d["builds"]:
		if GD.is_treehouse(e[0]):
			kept[e[0]] = e[7]
	check("the heights are saved", absf(kept["treehouse"] - 3.0) < 0.01 and kept["bigtree"] >= 13.0, kept)
	game._s_lists(game._lists())
	check("and a friend gets them", absf(Builds.high(game.builds[low]) - 3.0) < 0.01)
	# Clockjaw and the low one: his hand gets as far as just past the trunk
	var near := []
	for far: bool in [false, true]:
		fresh()
		clear_foes()
		var s: Node3D = game.spawn_foe("clockjaw", w.on_ground(at + Vector3(0, 0, 26)))
		s.next_call = 999.0
		s.next_voice = 999.0
		s.yaw = 0.0
		put(Builds.place(game.builds[low], Vector3(1.0, 0.1, 0.0)))
		await wait(0.3)
		s.heard_at = me.global_position
		s._chase()
		t = await until(func() -> bool: return s.mode == Clockjaw.LURK, 14.0)
		s._passed[low] = -1.0          # (as if you'd made a noise: he's sure)
		if not far:
			check("it comes to the low tree house, and it's down at your height", t >= 0.0 and game.low(low) and not game.low(big), s.mode)
		t = await until(func() -> bool: return s.mode == Clockjaw.REACH, 14.0)
		await wait(0.3)
		check("and puts its hand in", t >= 0.0 and s.flags & 16 != 0, s.mode)
		var to: Vector3 = ((s.global_position - at) * Vector3(1, 0, 1)).normalized() * (-1.6 if far else 1.3)
		var q := Builds.place(game.builds[low], Vector3.ZERO) + to + Vector3(0, 0.1, 0)
		for i in 240:          # (wherever he goes, on this side of the tree)
			to = ((s.global_position - at) * Vector3(1, 0, 1)).normalized() * (-1.6 if far else 1.3)
			q = Builds.place(game.builds[low], Vector3.ZERO) + to + Vector3(0, 0.1, 0)
			put(q)
			await get_tree().physics_frame
			if s.mode != Clockjaw.REACH:
				break
		near.append([v["hp"], Vector2(s.global_position.x - at.x, s.global_position.z - at.z).length()])
	check("on this side it gets you", near[0][0] < 100.0, near)
	check("on the far side of the tree it doesn't", near[1][0] == 100.0, near)
	# the high one: he can't
	fresh()
	clear_foes()
	var s: Node3D = game.spawn_foe("clockjaw", w.on_ground(bt + Vector3(0, 0, 24)))
	put(Builds.place(game.builds[big], Vector3(1.2, 0.1, 0.2)))
	await wait(0.2)
	s.heard_at = me.global_position
	s._chase()
	await until(func() -> bool: return s.mode == Clockjaw.LURK, 14.0)
	s._passed[big] = -1.0
	t = await until(func() -> bool: return s.mode == Clockjaw.WANDER, 16.0)
	check("but the high one is safe", t >= 0.0 and v["hp"] == 100.0, [s.mode, v["hp"]])
	check("Long Legs can't get up there either", not game.leg_reach(me))
	put(Builds.place(game.builds[low], Vector3(1.0, 0.1, 0.0)))
	check("but it reaches the low one", game.leg_reach(me))
	clear_foes()
	check("asleep in the low one, something may come; in the high one never", not game.above_it(low) and game.above_it(big))
