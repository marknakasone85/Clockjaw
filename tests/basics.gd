extends "res://tests/base.gd"
## Walking, chopping, scrap, the pack, getting hurt, and what happens when you go down.

func run() -> void:
	var v: Dictionary = game.my()
	var me: Node3D = game.me
	check("you start with an axe and a pistol", me.owned() == ["axe", "pistol"], me.owned())
	check("standing on the ground", me.is_on_floor() and absf(me.global_position.y - game.world.ground(me.global_position.x, me.global_position.z)) < 0.2, me.global_position)
	check("lots of trees", game.world.tree_pos.size() > 3500, game.world.tree_pos.size())
	var low := Vector3.ZERO
	for i in 4000:
		var q := Vector3(cos(i * 0.7), 0, sin(i * 0.7)) * (30.0 + i * 0.045)
		if game.world.ground(q.x, q.z) < low.y:
			low = game.world.on_ground(q)
	check("a deep valley isn't the bunker", low.y < -3.6 and not preload("res://scripts/game/bunker.gd").inside(low), low)
	check("but the bunker is", preload("res://scripts/game/bunker.gd").inside(Vector3(0, -13.8, 5)))
	# walking and running
	me.yaw = PI
	Input.action_press("forward")
	await wait(1.0)
	check("you walk", me.moving.length() > 2.8 and me.moving.length() < 3.8, me.moving.length())
	check("walking is quiet", me.feet() == "walk")
	Input.action_press("sprint")
	await wait(0.8)
	check("you run, and that's loud", me.moving.length() > 5.6 and me.feet() == "run" and me.loud > 0.5, [me.moving.length(), me.loud])
	Input.action_release("sprint")
	Input.action_press("crouch")
	await wait(0.8)
	check("crouching makes no noise", me.moving.length() > 1.0 and me.feet() == "", me.moving.length())
	Input.action_release("crouch")
	Input.action_release("forward")
	# chop a tree
	var tree := -1
	for id: int in game.world.trees_near(me.global_position, 40.0):
		if game.world.tree_kind[id] < 4 and game.world.trees_near(game.world.tree_pos[id], 3.0).size() == 1:
			tree = id
			break
	var at: Vector3 = game.world.tree_pos[tree]
	put(spot(at.x, at.z + 1.7))
	await wait(0.3)
	look_at(at + Vector3(0, 1.3, 0))
	await press("slot1")
	check("key 1 is the axe", me.held == "axe", me.held)
	Input.action_press("fire")
	var t: float = await until(func() -> bool: return game.world.cut.has(tree), 8.0)
	Input.action_release("fire")
	check("a tree comes down with the axe", t > 1.5, "%.1f s" % t)
	await wait(0.2)
	check("and you get wood", v["pack"]["wood"] >= 5, v["pack"]["wood"])
	put(spot(at.x, at.z))
	await wait(0.5)
	check("you can walk where it stood", Vector2(me.global_position.x - at.x, me.global_position.z - at.z).length() < 0.3, me.global_position - at)
	# scrap
	var i := 40
	var s: Vector3 = game.world.scrap_spots[i]
	put(s + Vector3(0, 0.1, 1.1))
	await wait(0.6)
	look_at(s + Vector3(0, 0.15, 0))
	await wait(0.1)
	check("E picks up scrap", me.target.get("kind", "") == "scrap", me.target)
	await press("use")
	check("it's in your pack", v["pack"]["scrap"] >= 2 and game.got.has(i), v["pack"])
	# the pistol, and running out
	await press("slot2")
	await wait(0.4)
	for k in 12:
		await press("fire", 0.03)
		await wait(0.16)
	check("the pistol empties", me.mags["pistol"] <= 1, me.mags)
	await until(func() -> bool: return me.mags["pistol"] == 12, 4.0)
	check("and fills up again from your ammo", me.mags["pistol"] == 12 and v["ammo"]["pistol"] < 36, [me.mags, v["ammo"]])
	# hurt, healed, down
	v["pack"]["medikit"] = 1                 # (there might have been another one in the scrap)
	game.hurt_person(me, 60.0, Vector3.ZERO, "a test")
	check("a hit hurts", absf(v["hp"] - 40.0) < 0.1, v["hp"])
	await press("heal")
	check("a medikit patches you up", v["hp"] > 95.0 and v["pack"]["medikit"] == 0, v["hp"])
	v["pack"]["medikit"] = 1
	game.hurt_person(me, 500.0, Vector3.ZERO, "a test")
	check("you go down", v["dead"])
	await wait(1.0)
	check("on your own with a medikit it isn't over yet", not game.st["over"])
	await press("use")
	check("E uses it", not v["dead"] and v["hp"] == GD.REVIVE_HP, v["hp"])
	game.hurt_person(me, 500.0, Vector3.ZERO, "a test")
	check("with none left, the game's over", await until(func() -> bool: return game.st["over"], 8.0) >= 0.0)
	check("and the saved game is gone (back to day 1)", not Profile.has_save())
