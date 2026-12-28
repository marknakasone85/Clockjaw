extends "res://tests/citybase.gd"
## Do the giant and the zombies always find their way through the city? (Their steps, one after the other, without the waiting.)

func trip(f: Node3D, from: Vector2, to: Vector2, speed: float) -> float:
	f.global_position = City.world(from)
	f._path = PackedVector2Array()
	f._path_t = 0.0
	var t := 0.0
	var most := from.distance_to(to) / speed * 3.0 + 40.0
	while t < most:
		life._think_at = Engine.get_physics_frames()
		life._thinks = 9
		f._go(to, speed, 0.05)
		f._path_t -= 0.05
		t += 0.05
		if City.local(f.global_position).distance_to(to) < 1.6:
			return t
	return -1.0


func run() -> void:
	await go_there(10.0)
	seed(5)
	var g := giant()
	var z: Node3D = game.spawn_foe("zombie", City.world(Vector2(0, 40)))
	g.set_physics_process(false)
	z.set_physics_process(false)
	for e: Array in [[g, true, "the giant", 2.2, 60], [z, false, "a zombie", 4.6, 90]]:
		var lost: Array = []
		for i in int(e[4]):
			var a := Vector2(city.nearest_free(Vector2(randf_range(-100, 100), randf_range(-114, 114)), e[1])) + Vector2(randf_range(-0.49, 0.49), randf_range(-0.49, 0.49))
			var b := Vector2(city.nearest_free(Vector2(randf_range(-100, 100), randf_range(-114, 114)), e[1]))
			if e[1] and i % 2 == 0:
				b = City.SQUARE
			if city.way(a, b, e[1]).size() < 2 or city.way(a, b, e[1])[-1].distance_to(b) > 1.0:          # (shut in between houses: nobody starts there)
				continue
			if await trip(e[0], a, b, e[3]) < 0.0:
				lost.append([a, b, City.local(e[0].global_position)])
			if i % 10 == 0:
				await get_tree().process_frame
		check("%s gets everywhere" % e[2], lost.is_empty(), [lost.size(), lost.slice(0, 4)])
