extends "res://tests/base.gd"
## Huts and tree houses keep Clockjaw out, and what happens when it steps on a hut.

func flat_place(kind: String) -> Vector3:
	for i in 4000:
		var a := i * 0.7
		var at := Vector3(cos(a), 0, sin(a)) * (20.0 + i * 0.04)
		if game.cant_build(kind, at, 0.0, -1) == "":
			at.y = game.hut_height(kind, at, 0.0)
			return at
	return Vector3.ZERO


func run() -> void:
	var me: Node3D = game.me
	var v: Dictionary = game.my()
	var at := flat_place("hut")
	check("there's room for a hut", at != Vector3.ZERO, at)
	var hut: int = game.add_build("hut", at, 0.0, -1, {"wood": 12, "scrap": 3})
	put(Builds.world(game.builds[hut], Vector3(0.4, 0.3, 0.5)))
	await wait(0.6)
	check("you stand on its floor", me.is_on_floor() and me.global_position.y > at.y, me.global_position.y - at.y)
	check("inside is safe", game.shelter_at(me.global_position) == hut and not game.reachable(me))
	# walk in through the door
	put(Builds.world(game.builds[hut], Vector3(0.45, 0.5, 4.4)))
	await wait(0.5)
	me.yaw = 0.0
	Input.action_press("forward")
	var t: float = await until(func() -> bool: return Builds.local(game.builds[hut], me.global_position).z < 0.9, 4.0)
	Input.action_release("forward")
	check("you can walk in through the door", t >= 0.0, Builds.local(game.builds[hut], me.global_position))
	# it comes, stands over the hut, and can't get you
	put(Builds.world(game.builds[hut], Vector3(0.4, 0.3, 0.5)))
	var s: Node3D = game.spawn_foe("clockjaw", spot(at.x + 24, at.z, 0.0))
	s.next_call = 999.0
	s.next_voice = 999.0
	seed(5)
	s.heard_at = me.global_position
	s._chase()
	t = await until(func() -> bool: return s.mode == Clockjaw.LURK, 10.0)
	check("it follows you to the hut and stands there", t >= 0.0, s.mode)
	await wait(2.0)
	check("it can't get in", v["hp"] == 100.0, v["hp"])
	# it steps on it
	s._step_on(hut)
	t = await until(func() -> bool: return not game.builds.has(hut), 5.0)
	check("it steps on the hut and crushes it", t > 1.0, "%.1f s" % t)
	check("that takes half your health", absf(v["hp"] - 50.0) < 0.5, v["hp"])
	check("what was in the chest is left in a bag", game.bags.size() == 1 and game.bags.values()[0]["has"]["wood"] == 12, game.bags)
	await wait(1.0)
	check("you're on the ground again", me.global_position.y < at.y + 0.3, me.global_position.y - at.y)
	# the tree house: it stands under it and goes away
	fresh()
	s.global_position = spot(at.x, at.z + 60, 0.0)
	s.mode = Clockjaw.WANDER
	s.wait = 99.0
	s.swing = 0.0
	var tree := -1
	for id: int in game.world.trees_near(at, 40.0):
		if game.world.holds(id):
			tree = id
			break
	var th: int = game.add_build("treehouse", game.world.tree_pos[tree], 0.4, tree)
	put(Builds.world(game.builds[th], Vector3(1.0, GD.TREE_FLOOR + 0.2, 0.0)))
	await wait(0.5)
	check("you stand up in the tree house", me.is_on_floor() and game.shelter_at(me.global_position) == th, me.global_position.y - game.builds[th]["pos"].y)
	s.heard_at = me.global_position
	s._chase()
	t = await until(func() -> bool: return s.mode == Clockjaw.LURK, 14.0)
	check("it finds the tree", t >= 0.0, s.mode)
	t = await until(func() -> bool: return s.mode == Clockjaw.WANDER, 14.0)
	check("and goes away again: it can't reach you or crush it", t >= 0.0 and v["hp"] == 100.0 and game.builds.has(th), [s.mode, v["hp"]])
