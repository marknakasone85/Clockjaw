extends "res://tests/base.gd"
## Do creatures get stuck? Sends walkers, Clockjaws and Bigfoot (your friend) from place to place, mostly through and
## past camps, cabins, huts and the elevator, and sees who arrives. tests/walkers.sh

const Beast := preload("res://scripts/game/beast.gd")

## What's round it, when it's stuck.
func why(f: Node3D) -> String:
	var p: Vector3 = f.global_position
	var out := "ground %.1f, floor %s, speed %.1f, tries %s, lost for %.0f s;" % [game.world.ground(p.x, p.z), f.is_on_floor(), f.speed_now, f.get("_tries"), f.get("_lost_t")]
	for t: int in game.world.trees_near(p, 3.0):
		out += " tree %.1f m," % Vector2(p.x - game.world.tree_pos[t].x, p.z - game.world.tree_pos[t].z).length()
	for l: Dictionary in game.world.places:
		if Vector2(p.x, p.z).distance_to(l["pos"]) < float(l["r"]) + 8.0:
			out += " %s %.1f m," % [l["name"], Vector2(p.x, p.z).distance_to(l["pos"])]
	for b: int in game.builds:
		if (game.builds[b]["pos"] as Vector3).distance_to(p) < 9.0:
			out += " %s %.1f m," % [game.builds[b]["kind"], (game.builds[b]["pos"] as Vector3).distance_to(p)]
	for i in f.get_slide_collision_count():
		var c: KinematicCollision3D = f.get_slide_collision(i)
		out += " touching %s (%s)," % [c.get_collider(), c.get_normal().snapped(Vector3.ONE * 0.1)]
	return out


func a_goal(i: int) -> Vector3:
	var w: Node3D = game.world
	var ps: Array = w.places
	var p := Vector2(ps[i % ps.size()]["pos"]) if i % 5 != 0 else Vector2(randf_range(-9, 9), randf_range(-9, 9))
	if i % 7 == 0 and not game.builds.is_empty():
		var b: Dictionary = game.builds.values()[i % game.builds.size()]
		p = Vector2(b["pos"].x, b["pos"].z)
	return Vector3(p.x, 0, p.y)


func run() -> void:
	seed(int(Settings.arg("seed")))
	var me: Node3D = game.me
	for i in 8:
		for n in 3000:
			var q := Vector3(cos(n * 0.7 + i), 0, sin(n * 0.7 + i)) * (18.0 + n * 0.05 + i * 9.0)
			if game.cant_build(["hut", "house"][i % 2], q, 0.4 * i, -1) == "":
				q.y = game.hut_height(["hut", "house"][i % 2], q, 0.4 * i)
				game.add_build(["hut", "house"][i % 2], q, 0.4 * i, -1)
				break
	put(Vector3(4, -13.8, 6))                 # (down here nobody's interested in you)
	var bad_: Array = []
	var tried := {}
	var late := {}
	for kind: String in ["crawler", "clockjaw", "searchlight"]:
		var many := 50 if kind == "crawler" else 14
		for round_ in (3 if kind == "crawler" else 5):
			var all: Array = []
			for i in many:                      # from one side of a place to the other
				var mid := a_goal(i + round_ * many)
				var a := randf() * TAU
				var from := mid + Vector3(cos(a), 0, sin(a)) * randf_range(16.0, 24.0)
				var to := mid - Vector3(cos(a), 0, sin(a)).rotated(Vector3.UP, randf_range(-0.6, 0.6)) * randf_range(12.0, 20.0)
				for v: int in 30:
					if game.world.trees_near(to, 1.6).is_empty():
						break
					to += Vector3(0.7, 0, 0.3)
				from = game.world.on_ground(from.clamp(Vector3(-205, 0, -205), Vector3(205, 0, 205)))
				to = game.world.on_ground(to.clamp(Vector3(-205, 0, -205), Vector3(205, 0, 205)))
				var f: Node3D = game.spawn_foe(kind, from + Vector3(0, 0.1, 0))
				all.append([f, to, from, false, 0.0])
			await wait(0.1)
			var t := 0.0
			while t < 55.0:
				for e: Array in all:
					var f: Node3D = e[0]
					if e[3]:
						continue
					if kind == "crawler":
						f.mode = Beast.STALK
						f.goal = e[1]
						f.left = 9.0
					else:
						f.wait = 0.0
						f.mode = Clockjaw.SEEK
						f.left = 9.0
						f.heard_at = e[1]
					if Vector2(f.global_position.x - e[1].x, f.global_position.z - e[1].z).length() < (3.0 if kind == "crawler" else 5.0):
						e[3] = true
						e[4] = t
				await get_tree().physics_frame
				t += 1.0 / 60.0
				if all.all(func(e: Array) -> bool: return e[3]):
					break
			for e: Array in all:
				tried[kind] = int(tried.get(kind, 0)) + 1
				if not e[3]:
					bad_.append([kind, (e[0].global_position as Vector3).snapped(Vector3.ONE * 0.1), "from", (e[2] as Vector3).snapped(Vector3.ONE), "to", (e[1] as Vector3).snapped(Vector3.ONE), why(e[0])])
				elif e[4] > 25.0:
					late[kind] = int(late.get(kind, 0)) + 1
				game.remove_foe(e[0])
	# your friend: does he always get to you?
	game.my()["pal"] = 0
	for i in 26:
		var mid := a_goal(i)
		var q: Vector3 = game.world.on_ground(mid + Vector3(randf_range(-6, 6), 0, randf_range(-6, 6))) + Vector3(0, 0.3, 0)
		put(q)
		await wait(0.5)
		var p: Node3D = game.foes[int(game.my()["pal_uid"])]
		var a := randf() * TAU
		p.global_position = game.free_spot(game.world.on_ground(q + Vector3(cos(a), 0, sin(a)) * 24.0), 0.8, 0.0, 12.0) + Vector3(0, 0.1, 0)          # (not inside a house)
		p.velocity = Vector3.ZERO
		tried["Bigfoot"] = int(tried.get("Bigfoot", 0)) + 1
		var t: float = await until(func() -> bool: return Vector2(p.global_position.x - me.global_position.x, p.global_position.z - me.global_position.z).length() < 7.0, 25.0)
		if t < 0.0:
			bad_.append(["Bigfoot", p.global_position.snapped(Vector3.ONE * 0.1), "to you at", me.global_position.snapped(Vector3.ONE * 0.1), why(p)])
	for e: Array in bad_.slice(0, 8):
		print("LOST %s" % [e])
	var by := {}
	for e: Array in bad_:
		by[e[0]] = int(by.get(e[0], 0)) + 1
	print("FACT seed %s: sent %s, never arrived %s, slow %s" % [Settings.arg("seed"), tried, by, late])
