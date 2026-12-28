extends "res://tests/base.gd"
## Fake trees: they stand still until you're close, they can be beaten, and there's wood and scrap in them.

func run() -> void:
	var me: Node3D = game.me
	var v: Dictionary = game.my()
	put(spot(50, -50))
	await wait(0.3)
	var f: Node3D = game.spawn_foe("faker", spot(50, -62, 0.0))
	await wait(2.0)
	check("it's just a tree", f.mode == Faker.ROOTED and f.model.awake == 0.0 and not f.model._face.visible, f.mode)
	put(spot(50, -57))
	var t: float = await until(func() -> bool: return f.mode == Faker.CHASE, 3.0)
	check("walk too close and it wakes up", t >= 0.0 and f.model.awake > 0.5, [f.mode, f.model.awake])
	t = await until(func() -> bool: return v["hp"] < 100.0, 6.0)
	check("it hits you", t >= 0.0, v["hp"])
	check("not too hard", v["hp"] > 70.0, v["hp"])
	put(spot(50, -20))
	t = await until(func() -> bool: return f.mode == Faker.ROOTED, 30.0)
	check("get away, and it's a tree again", t >= 0.0, f.mode)
	for id: int in game.world.trees_near(f.global_position, 11.0):          # (no tree in the line of fire)
		game.world.fell(id, Vector3.ZERO)
	for i in 16:                              # somewhere with nothing in the way
		var d := Vector3(cos(i * 0.4), 0, sin(i * 0.4)) * 9.0
		put(spot(f.global_position.x + d.x, f.global_position.z + d.z))
		await wait(0.1)
		var r: Dictionary = me.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(me.global_position + Vector3(0, 1.62, 0), f.global_position + Vector3(0, 1.8, 0), 1))
		if not r.is_empty() and r["collider"] == f:
			break
	await wait(0.3)
	look_at(f.global_position + Vector3(0, 1.8, 0))
	me.take("pistol")
	await wait(0.4)
	await press("fire", 0.03)
	check("a shot wakes it", f.mode in [Faker.WAKE, Faker.CHASE] and f.hp < f.max_hp, [f.mode, f.hp])
	for i in 30:
		if f.mode == Faker.DOWN or not is_instance_valid(f):
			break
		look_at(f.global_position + Vector3(0, 1.8, 0))
		me.mags["pistol"] = 12
		v["hp"] = 100.0
		await press("fire", 0.03)
		await wait(0.17)
	check("guns bring it down", is_instance_valid(f) and f.mode == Faker.DOWN)
	check("with wood and scrap in it", game.bags.size() == 1, game.bags)
	await until(func() -> bool: return game.foes.is_empty(), 8.0)
	check("then it's gone", game.foes.is_empty())
	game._plant_fakes()
	check("they stay rare", game.foes.size() == GD.FAKERS, game.foes.size())
	var alone := true
	for g: Node3D in game.foes.values():
		alone = alone and game.world.trees_near(g.global_position, 1.5).is_empty()
	check("none of them stands inside a real tree", alone)
