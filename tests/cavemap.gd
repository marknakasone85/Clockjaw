extends SceneTree
## Which parts of the caves can you walk to? A map for each forest: godot --headless --path . -s tests/cavemap.gd -- --seed=7 --out=/folder

func _init() -> void:
	await process_frame
	var args := {}
	for a in OS.get_cmdline_user_args():
		args[a.trim_prefix("--").get_slice("=", 0)] = a.get_slice("=", 1)
	var World: GDScript = load("res://scripts/game/world.gd")
	var Caves: GDScript = load("res://scripts/game/caves.gd")
	for sd: String in str(args.get("seed", "7")).split(","):
		var w: Node3D = World.new()
		root.add_child(w)
		w.build(int(sd))
		var c: Node3D = w.caves
		var im := Image.create(Caves.W, Caves.D, false, Image.FORMAT_RGB8)
		var seen := {}
		var most := 0.0
		for from: Vector2 in c.caves.map(func(e: Dictionary) -> Vector2: return e["e"] + Vector2(2, 0)) + [Caves.local(c.landings[1]["pos"]), Caves.local(c.landings[2]["pos"])]:          # (the island and the other side: by boat)
			var todo: Array = [c.nearest_free(from)]
			seen[todo[0]] = true
			while not todo.is_empty():
				var q: Vector2i = todo.pop_back()
				for o: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					if not seen.has(q + o) and c.open_at(Vector2(q + o)):
						seen[q + o] = true
						todo.append(q + o)
		var left := 0
		for x in Caves.W:
			for z in Caves.D:
				var s: float = c._s[x + Caves.W * z]
				var k := Color(0.05, 0.05, 0.06)
				if s > 0.0:
					k = Color(0.35, 0.33, 0.3)
					if c.wet(Vector2(x, z)):
						k = Color(0.1, 0.25, 0.4)
				if c.open_at(Vector2(x, z)):
					k = Color(0.2, 0.7, 0.3) if seen.has(Vector2i(x, z)) else Color(0.95, 0.2, 0.1)
					left += int(not seen.has(Vector2i(x, z)))
				im.set_pixel(x, z, k)
		var why := {}
		for q: Vector2i in seen:                       # what stands between where you can go and where you can't
			for o: Vector2i in [Vector2i(3, 0), Vector2i(-3, 0), Vector2i(0, 3), Vector2i(0, -3)]:
				if c.open_at(Vector2(q + o)) and not seen.has(q + o) and why.size() < 6:
					var m: Vector2i = q + o / 3
					var i: int = m.x + Caves.W * m.y
					why[m] = "s %.2f floor %.2f %.2f %.2f" % [c._s[i], c._f[i - o.x / 3 - Caves.W * (o.y / 3)], c._f[i], c._f[i + o.x / 3 + Caves.W * (o.y / 3)]]
		if left > 0 and args.has("why"):
			print("   ", why)
		for p: Vector3 in c.rail:
			im.set_pixel(int(Caves.local(p).x), int(Caves.local(p).y), Color.WHITE)
		for o: Dictionary in c.ores:
			im.set_pixel(int(Caves.local(o["pos"]).x), int(Caves.local(o["pos"]).y), Color(1, 0.8, 0.1))
		im.resize(Caves.W * 4, Caves.D * 4, Image.INTERPOLATE_NEAREST)
		if args.has("out"):
			im.save_png("%s/map%s.png" % [args["out"], sd])
		print("MAP %s: %d squares you can walk to, %d you can't. doors %s" % [sd, seen.size(), left, c.caves.map(func(e: Dictionary) -> String: return "%d m" % e["door"].length())])
		w.free()
	quit()
