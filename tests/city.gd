extends "res://tests/citybase.gd"
## The dead city itself: can you get to everything, and up on every roof? tests/run.sh city   (SEED=.. for another one)

func run() -> void:
	await go_there()
	var home := City.local(game.plane.beside(0))
	var bad: Array = []
	var roofs := city.houses.filter(func(h: Dictionary) -> bool: return h["kind"] == "roof")
	check("plenty of roofs, ruins and three places where people live", roofs.size() >= 12 and city.houses.filter(func(h: Dictionary) -> bool: return h["kind"] == "ruin").size() >= 8 and city.traders.size() == 3, [roofs.size(), city.traders.size()])
	check("shops you can walk into", city.houses.filter(func(h: Dictionary) -> bool: return h["front"] != "").size() >= 6)
	var walk := func(what: String, at: Vector3) -> void:
		var w: PackedVector2Array = city.way(home, City.local(at))
		if w.is_empty() or w[w.size() - 1].distance_to(City.local(at)) > 2.6:
			bad.append([what, City.local(at).round(), "no way there" if w.is_empty() else w[w.size() - 1].distance_to(City.local(at))])
	for l: Dictionary in city.ladders:
		walk.call("ladder", Builds.world(l, Vector3(0, 0, 1.2)))
	for c: Vector3 in city.cans:
		walk.call("can", c)
	for k: String in city.arms:
		walk.call(k, city.arms[k])
	for e: Dictionary in city.lost:
		walk.call(e["name"], e["pos"])
	for s: Vector3 in city.scrap:
		if s.y < 1.0:
			walk.call("scrap", s)
	for e: Dictionary in city.junk:
		if e["pos"].y < 1.0:
			walk.call("junk", e["pos"])
	for r: Vector3 in city.ring:
		walk.call("ring", r)
	check("there's a way to everything in the streets", bad.is_empty(), bad)
	check("6 cans at least, and both weapons", city.cans.size() >= 9 and city.arms.size() == 2)
	var g: PackedVector2Array = city.way(City.SQUARE, home, true)
	check("the giant fits through the streets", not g.is_empty() and g[g.size() - 1].distance_to(home) < 8.0, g.size())
	# up every ladder
	bad = []
	for l: Dictionary in city.ladders:
		if not await climb(l):
			bad.append([City.local(l["pos"]).round(), l["high"], game.me.global_position])
	check("you can climb every ladder (%d of them)" % city.ladders.size(), bad.is_empty(), bad)
	# and down again
	var l0: Dictionary = city.ladders[0]
	await climb(l0)
	var start: Vector3 = game.me.global_position
	game.me.yaw = float(l0["yaw"]) + PI
	Input.action_press("forward")
	await wait(0.9)
	check("and walking off the top, you catch hold of it", game.me.climbing != 0 or game.me.global_position.y < float(l0["high"]) - 0.4, [game.me.climbing, game.me.global_position.y, start.y])
	await until(func() -> bool: return game.me.global_position.y < 0.4, 14.0)
	Input.action_release("forward")
	check("down in the street again", game.me.global_position.y < 0.6, game.me.global_position)
	# everything E does
	bad = []
	for i in city.cans.size():
		if not await at_it("can", i, city.cans[i]):
			bad.append(["can", i, City.local(city.cans[i])])
	for k: String in city.arms:
		if not await at_it("arm", k, city.arms[k]):
			bad.append([k, City.local(city.arms[k])])
	for i in 3:
		if not await at_it("trader", i, city.traders[i]["pos"], city.houses[city.traders[i]["house"]]["loft"]):
			bad.append(["trader", i])
		if not await at_it("rescue", i, city.lost[i]["pos"]):
			bad.append(["rescue", i, city.lost[i]])
	for i in 6:
		if not await at_it("barrel", i, city.ring[i]):
			bad.append(["ring", i])
	for i in city.junk.size():
		if not await at_it("junk", i, city.junk[i]["pos"], city.junk[i]["pos"].y):
			bad.append(["junk", i, city.junk[i]])
	check("E works on all of it", bad.is_empty(), bad)
	check("the map knows where you are", game.hud.atlas.square(game.me.global_position).length() == 2)
	game.hud.atlas.open()
	await wait(0.3)
	game.hud.atlas.close()
	# nowhere in the streets where you can stand and they can't come
	var known := {}
	var todo: Array[Vector2i] = [city.nearest_free(Vector2(0, 40))]
	known[todo[0]] = true
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		for n: Vector2i in [c + Vector2i.LEFT, c + Vector2i.RIGHT, c + Vector2i.UP, c + Vector2i.DOWN]:
			if not known.has(n) and city.open_at(Vector2(n)):
				known[n] = true
				todo.append(n)
	var q := PhysicsShapeQueryParameters3D.new()
	var body := CapsuleShape3D.new()
	body.radius = 0.32
	body.height = 1.7
	q.shape = body
	q.collision_mask = 1
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	var safe: Array = []
	for i in 154:
		for j in 178:
			var p := Vector2(-115.0 + i * 1.5, -133.0 + j * 1.5)
			if absf(p.y) > 131.0 and absf(p.x) > 14.0:          # (behind the last houses: nobody gets there)
				continue
			q.transform = Transform3D(Basis.IDENTITY, City.world(p, 0.95))
			if not space.intersect_shape(q, 1).is_empty():
				continue
			var near := false
			for x in range(-2, 3):
				for z in range(-2, 3):
					near = near or known.has(Vector2i(p.round()) + Vector2i(x, z))
			if not near:
				safe.append(p)
	check("no spot in the street they can't get to", safe.is_empty(), [safe.size(), safe.slice(0, 14)])
