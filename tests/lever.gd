extends "res://tests/cavebase.gd"
## The Iron Digger can stop anywhere, also with its back against the rock. Can you always get at the lever, and walk to it?


func run() -> void:
	begin()
	var h := Caves.local(caves.hall)
	inside(h + Vector2(18, 0))
	await wait(0.3)
	clear_foes()
	var b: Node3D = alone("borer", h + Vector2(-9, 0))
	await wait(0.3)
	seed(int(Settings.arg("seed")) + 5)
	var bad: Array = []
	var most := 0.0
	for i in 60:
		var q := Vector2.ZERO
		while q == Vector2.ZERO or not caves.open_at(q, true):          # half of them right at the edge
			q = h + Vector2.from_angle(randf() * TAU) * (caves.hall_r * (randf_range(0.7, 1.05) if i % 2 == 0 else sqrt(randf())))
		b._stand(q)
		b.yaw = randf() * TAU
		b._be(Borer.STALK, 5.0)
		b.hp = 1.0
		inside(h + (h - q).normalized() * 8.0)
		fresh()
		b.take_hit(100.0, game.me.global_position, game.me.id, true)
		var from := b.global_position
		var was: float = b.yaw
		await wait(2.2)
		most = maxf(most, from.distance_to(b.global_position))
		if b.mode != Borer.STOPPED:
			bad.append([i, "it isn't stopped", b.mode])
		elif not await at_it("switch", 0, b.lever()):
			bad.append([i, "no lever", (q - h).snapped(Vector2.ONE * 0.1), snappedf(was, 0.01)])
		elif caves.way(Caves.local(game.me.global_position), h + Vector2(0, 8)).is_empty():
			bad.append([i, "no way to it", (q - h).snapped(Vector2.ONE * 0.1), snappedf(was, 0.01)])
	check("wherever it stops, you can get at the lever", bad.is_empty(), [bad.size(), bad.slice(0, 12)])
	# and beaten in the moment it breaks out of the wall, with its back still in the rock (28 December 2026: the lever was in there)
	bad.clear()
	for i in 24:
		var q := h + Vector2.from_angle(i * TAU / 24.0) * 26.0
		inside(h + Vector2.from_angle(i * 2.1) * 9.0)
		var out := (Caves.local(game.me.global_position) - q).normalized()
		if i % 4 != 0:                         # (every fourth one still right inside the wall)
			for k in 60:
				if caves.inside(q) > 2.2:
					break
				q += out * 0.5
		b._stand(q)
		b.yaw = atan2(-out.x, -out.y)
		b._be(Borer.BREAK, 1.5)
		b.hp = 1.0
		fresh()
		b.take_hit(100.0, game.me.global_position, game.me.id, false)
		await wait(0.3)
		if b.mode != Borer.STOPPED or not await at_it("switch", 0, b.lever()):
			bad.append([i, (Caves.local(b.global_position) - h).snapped(Vector2.ONE * 0.1), snappedf(b.yaw, 0.01), b.mode])
	check("also when it's only just come out of the wall", bad.is_empty(), [bad.size(), bad.slice(0, 12)])
	print("FACT lever: %d of 60 out of reach, it moved %.1f m at most" % [bad.size(), most])
