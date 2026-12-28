extends "res://tests/base.gd"
## The harpoon gun: flying to things, hanging on a tree, and building a tree house from up there.

func run() -> void:
	var me: Node3D = game.me
	var v: Dictionary = game.my()
	v["guns"].append("harpoon")
	v["pack"]["wood"] = 20
	var tree := -1
	var from := Vector3.ZERO
	for id: int in game.world.trees_near(Vector3(0, 0, 40), 60.0):
		var q: Vector3 = game.world.tree_pos[id]
		if not game.world.holds(id) or q.length() < 20.0:
			continue
		for i in 12:
			var p := spot(q.x + cos(i * 0.5) * 15.0, q.z + sin(i * 0.5) * 15.0)
			var r: Dictionary = me.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.6, 0), q + Vector3(0, 7.5, 0), 1))
			if not r.is_empty() and game.world.nearest_tree(r["position"], 1.0) == id and game.world.trees_near(p, 1.2).is_empty():
				tree = id
				from = p
				break
		if tree >= 0:
			break
	put(from)
	await wait(0.4)
	me.take("harpoon")
	await wait(0.5)
	look_at(game.world.tree_pos[tree] + Vector3(0, 7.5, 0))
	await wait(0.1)
	await press("fire", 0.03)
	check("the hook bites into the tree", not me.hook.is_empty() and me.hook["tree"] == tree, me.hook)
	var t: float = await until(func() -> bool: return not me.hook.is_empty() and me.hook["hang"], 4.0)
	check("you fly there and hang on", t >= 0.0 and t < 2.5, "%.1f s" % t)
	var y: float = me.global_position.y
	check("up in the tree", y > game.world.tree_pos[tree].y + 4.0, y - game.world.tree_pos[tree].y)
	await wait(1.0)
	check("you don't slide down", absf(me.global_position.y - y) < 0.05)
	await press("build")
	await press("slot2")
	await wait(0.2)
	check("you can build a tree house from here, without a ladder", me.build_why == "", me.build_why)
	await press("fire")
	await wait(0.3)
	check("and there it is", game.on_tree(tree).has("treehouse"), game.on_tree(tree))
	await press("crouch")
	await wait(1.5)
	check("C lets go", me.hook.is_empty())
	check("you're not stuck in anything", me.is_on_floor(), me.global_position)
	# leap off
	put(from)
	await wait(0.5)
	me.take("harpoon")
	await wait(0.5)
	look_at(game.world.tree_pos[tree] + Vector3(0, 4.5, 0))
	await wait(0.1)
	await press("fire", 0.03)
	await until(func() -> bool: return not me.hook.is_empty() and me.hook["hang"], 4.0)
	await press("jump", 0.03)
	check("Space leaps off", me.hook.is_empty() and me.velocity.length() > 2.0, me.velocity)
	await wait(2.0)
	# the ground pulls you along too
	put(spot(0, 24))
	await wait(0.5)
	look_at(spot(10, 25))
	me.pitch = minf(me.pitch, -0.12)
	await wait(0.1)
	await wait(0.6)
	await press("fire", 0.03)
	var was: Vector3 = me.global_position
	await wait(1.6)
	check("hook the ground and it pulls you along, then lets go", me.global_position.distance_to(was) > 3.0 and me.hook.is_empty(), [me.global_position.distance_to(was), me.hook])
