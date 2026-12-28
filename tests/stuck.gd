extends "res://tests/climber.gd"
## Odd situations that might leave you stuck, with the real player and the real buttons: a hut put up on top of you, a
## tree house built while you hang there, the elevator closing on you, a bike in the elevator, hundreds of harpoon shots,
## being spat out and thrown by The Swallower, the edge of the map. After each one you must be able to walk away.
## tests/stuck.sh [seed ...]    --part=hut,tree,lift,harpoon,boss,edge

var found: Array = []
var done := 0

func keys(on: Array) -> void:
	for a: String in ["forward", "back", "left", "right", "sprint", "jump", "crouch", "fire"]:
		if a in on:
			Input.action_press(a)
		else:
			Input.action_release(a)


## Walk off, some way or other. True if you get 2 m from here.
func walk_off(what: String, sec := 22.0) -> bool:
	var me: Node3D = game.me
	done += 1
	keys([])
	await until(func() -> bool: return me.is_on_floor() or not me.hook.is_empty(), 5.0)
	if not me.hook.is_empty():
		await press("crouch")
		await until(func() -> bool: return me.is_on_floor(), 5.0)
	var at := me.global_position
	var t := 0.0
	var i := randi() % 5
	while t < sec:
		me.yaw = i * 2.4
		keys(["forward", "sprint"] + (["jump"] if i % 2 == 1 else []))
		await wait(0.7)
		t += 0.7
		i += 1
		if Vector2(me.global_position.x - at.x, me.global_position.z - at.z).length() > 2.0:
			keys([])
			return true
	keys([])
	var b := ""
	for id: int in game.builds:
		if (game.builds[id]["pos"] as Vector3).distance_to(at) < 9.0:
			b = "%s %s" % [game.builds[id]["kind"], Builds.local(game.builds[id], at).snapped(Vector3.ONE * 0.05)]
	found.append([what, at.snapped(Vector3.ONE * 0.1), me.global_position.snapped(Vector3.ONE * 0.1), b])
	return false


func part(n: String) -> bool:
	return Settings.arg("part") == "" or n in Settings.arg("part").split(",")


func a_place(kind: String) -> Vector3:
	for i in 4000:
		var a := randf() * TAU
		var q := Vector3(cos(a), 0, sin(a)) * randf_range(25.0, 190.0)
		if game.cant_build(kind, q, 0.0, -1) == "":
			q.y = game.hut_height(kind, q, 0.0)
			return q
	return Vector3.INF


func run() -> void:
	seed(int(Settings.arg("seed")) + 1)
	var me: Node3D = game.me
	var v: Dictionary = game.my()
	v["guns"] = ["pistol", "harpoon"]
	if part("hut"):                           # it goes up where you're standing
		for i in 16:
			var kind: String = ["hut", "house"][i % 2]
			var q := a_place(kind)
			var h: Vector2 = GD.BUILD[kind]["half"]
			var o := Vector3([-h.x, -h.x * 0.5, 0.45, h.x * 0.9, h.x][i % 5], 0, [-h.y, 0.0, h.y * 0.6, h.y][i % 4])
			put(spot(q.x + o.x, q.z + o.z))
			await wait(0.3)
			if game.cant_build(kind, q, 0.0, -1) == "" and Builds.inside({"kind": kind, "pos": q, "yaw": 0.0}, me.global_position):
				found.append(["you can build a %s on somebody" % kind, me.global_position])
			var id: int = game.add_build(kind, q, 0.0, -1)
			await wait(0.3)
			await walk_off("a %s on top of you" % kind, 40.0)
			game.builds[id]["node"].queue_free()
			game.builds.erase(id)
	if Settings.has_arg("at"):                # just this spot: --part=none --at=x,y,z
		var p: PackedStringArray = Settings.arg("at").split(",")
		for i in 6:
			put(Vector3(float(p[0]), float(p[1]), float(p[2])) + Vector3(0, 0.05, 0))
			await wait(0.3)
			var free: bool = await walk_off("at %s" % Settings.arg("at"), 30.0)
			print("AT %s -> %s, free %s" % [Settings.arg("at"), me.global_position, free])
	if part("mouth"):                         # put down inside the hollow rocks round a cave's mouth: the game has to take you out
		var inside := 0
		for c: Dictionary in game.world.caves.caves:
			var here := 0
			for i in 400:
				var q: Vector3 = c["door"] + Vector3(randf_range(-7, 7), 0, randf_range(-3, 10)).rotated(Vector3.UP, c["yaw"])
				q = game.world.on_ground(q) + Vector3(0, 0.05, 0)
				if here >= 7 or not game.world.caves.in_rock(q):
					continue
				here += 1
				inside += 1
				put(q)
				await wait(0.7)
				if game.world.caves.in_rock(me.global_position):
					found.append(["still in the rock", me.global_position])
				await walk_off("inside the rocks of %s" % c["name"], 20.0)
		check("there was something to try", inside >= 12, inside)
	if part("cave"):                          # down in the caves: the harpoon, the cart, the boat, the machine
		var c: Node3D = game.world.caves
		var r: Node = me.rides
		var lo := func(p: Vector3) -> Vector2: return c.local(p)
		for i in 30:
			var spots: Array = c.caves[i % 4]["spots"]
			put(c.world(Vector2(c.nearest_free(spots[i % spots.size()])), 0.1))
			me.take("harpoon")
			me.yaw = i * 2.1
			me.pitch = 0.1 + 0.13 * (i % 9)
			await wait(0.45)
			await press("fire")
			await wait(1.6)
			await walk_off("the harpoon in a cave, shot %d" % i)
		var tight: Array = (c.things + c.ores).filter(func(e: Dictionary) -> bool: return c.inside(lo.call(e["pos"])) < 1.9)
		for i in mini(24, tight.size()):          # squeezed in between a rock and the wall
			var e: Dictionary = tight[(i * 7) % tight.size()]
			var q: Vector2 = lo.call(e["pos"])
			var to := Vector2.ZERO
			for k in 16:
				if to == Vector2.ZERO or c.inside(q + Vector2.from_angle(k * TAU / 16.0)) < c.inside(q + to):
					to = Vector2.from_angle(k * TAU / 16.0)
			put(c.world(q + to * (float(e.get("r", 0.5)) + 0.32), 0.3))
			await wait(0.3)
			await walk_off("behind a rock at %s" % q, 30.0)
		for i in 14:                              # out of the cart anywhere, also in the middle of the bridge over the pit
			r.start("cart", i % 2)
			r.s = 20.0 + i * 26.0
			r.v = 0.0
			await wait(0.6)
			await press("use")
			await wait(0.4)
			await walk_off("out of the cart at %d m" % (20 + i * 26))
		for i in 6:                               # out of the boat where you can, and into the water where you can't
			r.start("boat", i % 3)
			await wait(0.6)
			if i < 3:
				await press("use")
				await wait(0.5)
			else:
				r.overboard()
				await wait(0.5)
				var to: Vector3 = c.landings[i % 3]["pos"]
				var t := 0.0
				keys(["forward"])
				while t < 40.0 and not (me.is_on_floor() and me.global_position.y > c.WATER - 0.3):
					look_at(to)
					Input.action_press("jump") if int(t * 3.0) % 4 == 0 else Input.action_release("jump")
					await wait(0.1)
					t += 0.1
				if t >= 40.0:
					found.append(["can't get out of the lake at landing %d" % (i % 3), me.global_position - to])
			await walk_off("out of the boat at landing %d" % (i % 3))
		for i in 8:                               # the machine drives over you, or stops on top of you
			put(c.world(Vector2(c.nearest_free(lo.call(c.hall) + Vector2(6.0 * sin(i * 1.3), 6.0 * cos(i * 1.3)))), 0.1))
			await wait(0.3)
			var b: Node3D = game.deep.bring("borer", lo.call(me.global_position) + Vector2(0.6 * (i % 3), 0.3))
			b.yaw = i * 0.8
			b._be(b.STUCK, 60.0)
			await wait(0.6)
			fresh()
			await walk_off("the Iron Digger on top of you", 30.0)
			game.remove_foe(b)
		for i in 6:                               # "I'm stuck! Get me out" down here
			put(c.world(Vector2(c.nearest_free(c.caves[i % 4]["spots"][i % 3])), 0.1))
			me.unstick()
			await wait(0.3)
			await walk_off("asked to be let out in a cave")
			if not me.deep():
				found.append(["let out of the cave altogether", me.global_position])
		put(spot(10, 20))
	if part("city"):                          # the harpoon from roof to roof, and whatever else can go wrong in the city
		var city: Node3D = game.world.city
		game.st["place"] = 1
		game.st["hour"] = 11.0
		var roofs: Array = city.houses.filter(func(h: Dictionary) -> bool: return h["kind"] == "roof")
		me.take("harpoon")
		for i in 44:                              # shoot it anywhere, and get away from wherever it takes you
			var h: Dictionary = roofs.pick_random()
			var m: Vector2 = (h["lo"] + h["hi"]) * 0.5
			fresh()
			me.drop_rope()
			put(Vector3(m.x + 1600.0, float(h["h"]) + 0.2, m.y) if i % 3 > 0 else city.world(Vector2(city.nearest_free(m + Vector2(randf_range(-20, 20), randf_range(-20, 20)))), 0.1))
			await wait(0.5)
			me.yaw = randf() * TAU
			me.pitch = randf_range(-0.5, 0.9)
			await wait(0.05)
			await press("fire")
			await wait(randf_range(0.6, 2.4))
			if i % 4 == 0:
				await press("jump")
			await walk_off("the harpoon in the city, shot %d" % i)
		for i in 10:                              # standing where a barrel, a wardrobe or a hut turns up
			me.drop_rope()
			fresh()
			var j: int = i % city.junk.size()
			game.st["city"]["broke"] = range(city.junk.size())
			await wait(0.4)
			put(city.junk[j]["pos"] + Vector3(randf_range(-0.4, 0.4), 0.1, randf_range(-0.4, 0.4)))
			await wait(0.2)
			game.st["city"]["broke"] = []
			await wait(0.5)
			await walk_off("old furniture that's back in the morning")
		for i in 6:
			game.st["city"]["ring"] = [0, 0, 0, 0, 0, 0]
			await wait(0.3)
			put(city.ring[i] + Vector3(randf_range(-0.2, 0.2), 0.1, 0))
			await wait(0.1)
			game.st["city"]["ring"] = [1, 1, 1, 1, 1, 1]
			await wait(0.5)
			await walk_off("a barrel where you stand")
		for i in 4:                               # "I'm stuck! Get me out" up here
			var h: Dictionary = roofs[i]
			put(city.world((h["lo"] + h["hi"]) * 0.5, float(h["h"]) + 0.1))
			me.unstick()
			await wait(0.3)
			await walk_off("asked to be let out in the city")
		game.st["place"] = 0
	if part("plane"):                         # in and out of the old plane, whatever's going on
		var pl: Node3D = game.plane
		game.st["hour"] = 9.0
		game.st["plane"].merge({"holes": [1, 1, 1, 1, 1], "eng": [1, 1], "bat": 2}, true)
		var doorstep: Vector3 = pl.beside(0)
		var sit := func() -> void:
			fresh()
			put(pl.beside(0) + Vector3(0, 0.1, 0))
			await wait(0.2)
			game.do("board")
			await wait(0.2)
		for i in 6:                               # something's parked right where you'd get out
			var c: Node3D = game.cars[game.cars.keys()[i % game.cars.size()]]
			var was := c.global_position
			await sit.call()
			c.global_position = game.world.on_ground(doorstep + Vector3(randf_range(-0.8, 0.8), 0, randf_range(-0.8, 0.8))) + Vector3(0, 0.3, 0)
			c.vel = Vector3.ZERO
			await wait(0.4)
			await press("use")
			await wait(0.3)
			await walk_off("a buggy at the plane's door")
			c.global_position = was
		for i in 4:                               # knocked down in it, and helped up
			await sit.call()
			game.do("engines")
			await wait(1.0 + i)
			game.hurt_person(me, 500.0, pl.global_position, "Clockjaw")
			await wait(0.6)
			if me.riding != 0:
				found.append(["still in the plane when you're down", i])
			game._raise(me.id)
			await wait(0.3)
			await walk_off("knocked down in the plane")
		for i in 3:                               # menus, maps and every other key, up in the air
			await sit.call()
			game.do("engines")
			await until(func() -> bool: return int(game.st["plane"]["mode"]) == 2, 25.0)
			await wait(1.0 + i * 5.0)
			for k in 60:
				await press(["map", "book", "list", "menu", "use", "build", "help", "heal", "box", "flare", "slot1", "slot2", "forward", "crouch", "fire", "aim", "light", "ping", "seat", "whistle", "reload"].pick_random())
				if game.get_tree().paused:
					await press("menu")
			game.hud.close_panel()
			if int(game.st["plane"]["mode"]) == 2:
				await press("jump")
			if await until(func() -> bool: return int(game.st["plane"]["mode"]) == 0 and me.riding == 0, 60.0) < 0.0:
				found.append(["never landed", game.st["plane"]])
			await wait(0.3)
			await walk_off("mashing the keys in the air")
		await sit.call()                          # "I'm stuck! Get me out", in your seat
		me.unstick()
		await wait(0.3)
		await walk_off("asked to be let out of the plane")
	if part("tree"):                          # hanging from a tree at any height, build a tree house, then get down
		var trees := range(game.world.tree_pos.size()).filter(func(id: int) -> bool: return game.world.holds(id) and Vector2(game.world.tree_pos[id].x, game.world.tree_pos[id].z).length() < 190.0 and not game.world.cut.has(id))
		for i in 26:
			var id: int = trees.pick_random()
			var t: Vector3 = game.world.tree_pos[id]
			var a := randf() * TAU
			me.drop_rope()
			put(game.world.on_ground(t + Vector3(cos(a), 0, sin(a)) * 5.0) + Vector3(0, 0.1, 0))
			me.take("harpoon")
			await wait(0.5)
			look_at(t + Vector3(0, 2.0 + (i % 13) * 0.7, 0))
			await wait(0.1)
			await press("fire")
			await until(func() -> bool: return not me.hook.is_empty() and me.hook["hang"], 3.0)
			if me.hook.is_empty() or int(me.hook["tree"]) != id:
				continue
			var high_: float = clampf(randf_range(3.0, 14.0), GD.TREE_LOW, game.world.highest(id))
			var kind_ := "bigtree" if game.cant_build("bigtree", t, a, id, high_) == "" else "treehouse"
			game.add_build(kind_, t, a, id, {}, [], high_)
			await wait(0.4)
			await press("crouch")
			await until(func() -> bool: return me.is_on_floor(), 4.0)
			var up: bool = me.global_position.y - game.world.ground(me.global_position.x, me.global_position.z) > 3.0
			if up:                              # on its floor: down through the hole
				var b: Dictionary = game.builds[game.house_on(id)]
				var hole := Builds.place(b, Vector3(0, 0, 0.85))
				var tm := 0.0
				while tm < 14.0 and me.global_position.y - game.world.ground(me.global_position.x, me.global_position.z) > 2.0:
					var d := hole - me.global_position
					me.yaw = atan2(-d.x, -d.z) + (randf_range(-1.6, 1.6) if fmod(tm, 3.0) > 2.0 else 0.0)
					keys(["forward"])
					await wait(0.2)
					tm += 0.2
				keys([])
			await walk_off("a tree house built while hanging at %.1f m%s" % [2.0 + (i % 13) * 0.7, " (up on it)" if up else ""] + " %s, floor at %.1f m" % [kind_, high_])
	if part("zip"):                           # let go of a zip line anywhere, get hit on it, a buggy parked at the end of it
		var trees := range(game.world.tree_pos.size()).filter(func(id: int) -> bool: return game.world.holds(id) and Vector2(game.world.tree_pos[id].x, game.world.tree_pos[id].z).length() < 180.0 and Vector2(game.world.tree_pos[id].x, game.world.tree_pos[id].z).length() > 30.0)
		var made := 0
		for i in 200:
			if made >= 12:
				break
			var id: int = trees.pick_random()
			var t: Vector3 = game.world.tree_pos[id]
			var high_: float = minf(randf_range(3.0, 14.0), game.world.highest(id))
			if not game.on_tree(id).is_empty() or game.cant_build("treehouse", t, 0.0, id, high_) != "":
				continue
			var yw := randf() * TAU
			game.add_build("ladder", t, yw, id)
			var home: int = game.add_build("treehouse", t, yw, id, {}, [], high_)
			var end: Vector3 = game.world.on_ground(t + Vector3(randf_range(14.0, 50.0), 0, 0).rotated(Vector3.UP, randf() * TAU))
			var plan: Dictionary = game.plan_zip(home, 0, end)
			if plan["why"] != "":
				continue
			for c: int in plan["clear"]:
				game.world.fell(c, Vector3.ZERO)
			var l: PackedVector3Array = plan["wire"]
			var z: int = game.add_build("zip", (l[0] + l[l.size() - 1]) * 0.5, 0.0, id, {}, [-1, plan["sides"][0], "", end])
			made += 1
			for go in 3:
				var from := randi() % 2
				put((game.builds[z]["ends"][from][1] as Vector3) + Vector3(0, 0.15, 0))
				if from == 1:
					me.global_position.y = game.world.ground(me.global_position.x, me.global_position.z) + 0.1
				if go == 2:                         # parked right at the end
					game.cars[1].global_position = game.world.on_ground(end) + Vector3(0, 0.4, 0)
				await wait(0.2)
				me.start_zip(z, from if go < 2 else 0)
				if go < 2:
					await wait(randf_range(0.4, 3.5))
					if go == 0:
						await press("jump")
					else:
						game.tell("shove", [Vector3(randf_range(-6, 6), 4, randf_range(-6, 6))], me.id)
				await until(func() -> bool: return me.zip.is_empty(), 20.0)
				await until(func() -> bool: return me.is_on_floor(), 6.0)
				if game.shelter_at(me.global_position) == 0 or go < 2:
					await walk_off("a zip line, %s" % ["let go", "knocked off", "a buggy at the end"][go])
	if part("lift"):
		game.st["hour"] = 9.0
		for i in 14:                          # standing anywhere on or by it when it goes down, and up again
			await until(func() -> bool: return game.lift <= 0.0, 9.0)
			put(Vector3([-1.6, 0.0, 1.6, 0.9][i % 4], 0.25, [1.95, 1.5, 0.3, -1.6, 2.3, 1.2, 2.05][i % 7]))
			await wait(0.3)
			game.st["lift_to"] = 1
			await until(func() -> bool: return game.lift >= 1.0, 9.0)
			await wait(0.3)
			var y := me.global_position.y
			if y < -3.0 and y > -13.0:
				found.append(["the lift going down", me.global_position])
			elif y < -20.0:
				found.append(["fell out of the lift", me.global_position])
			await walk_off("the lift, %s" % ("down below" if y < -3.0 else "left at the top"))
			if me.global_position.y < -3.0:       # stand in the way of the gate, and let it go up without you (or with you)
				put(Vector3([0.0, 1.4, -1.5, 0.5][i % 4], -13.8, [2.12, 1.9, 2.3, 1.0, 2.0][i % 5]))
				await wait(0.3)
			game.st["lift_to"] = 0
			await until(func() -> bool: return game.lift <= 0.0, 9.0)
			await wait(0.3)
			if me.global_position.y < -14.6 or (me.global_position.y < -1.5 and absf(me.global_position.z) < 1.9 and absf(me.global_position.x) < 1.9):
				found.append(["left in the shaft", me.global_position])
			await walk_off("the lift going up, %s" % ("down below" if me.global_position.y < -3.0 else "at the top"))
		for n: int in [1, 2]:                 # you can't drive into it
			var c: Node3D = game.cars[n]
			c.global_position = spot(0.3, 12.0, 0.3)
			c.yaw = 0.0
			game.st["cars"][n]["pos"] = c.global_position
			put(c.global_position + Vector3(1.6, 0.4, 0))
			await wait(0.2)
			game.do("ride", n)
			await wait(0.2)
			keys(["forward"])
			await wait(3.5)
			done += 1
			if absf(c.global_position.z) < 2.0 and absf(c.global_position.x) < 2.0:
				found.append(["you can drive into the elevator", c.kind, c.global_position])
			keys(["back"])
			await wait(2.0)
			keys([])
			await wait(1.5)
			game.do("leave")
			await wait(0.3)
			c.global_position = spot(20.0 * n, 30.0, 0.4)
			game.st["cars"][n]["pos"] = c.global_position
		# a bike in the elevator
		var car: Node3D = game.cars[2]
		for on: bool in [true, false]:
			car.global_position = Vector3(0, 0.3, 0.3)
			car.yaw = 0.0
			car.speed = 0.0
			car.vel = Vector3.ZERO
			game.st["cars"][2]["pos"] = car.global_position
			put(Vector3(1.2, 0.3, 0.6))
			await wait(0.3)
			if on:
				game.do("ride", 2)
				await wait(0.3)
			game.st["lift_to"] = 1
			await until(func() -> bool: return game.lift >= 1.0, 9.0)
			await wait(0.5)
			print("BIKE %s: it's at %s, you're at %s" % ["ridden" if on else "beside you", car.global_position.snapped(Vector3.ONE * 0.1), me.global_position.snapped(Vector3.ONE * 0.1)])
			if on:
				game.do("leave")
				await wait(0.4)
			await walk_off("the elevator with a bike in it")
			game.st["lift_to"] = 0
			await until(func() -> bool: return game.lift <= 0.0, 9.0)
			await wait(0.5)
			print("BIKE and back: it's at %s, you're at %s" % [car.global_position.snapped(Vector3.ONE * 0.1), me.global_position.snapped(Vector3.ONE * 0.1)])
			if car.global_position.y < -1.0 and car.global_position.y > -13.0:
				found.append(["bike in the shaft", car.global_position])
			put(spot(0, 30))
	if part("harpoon"):
		v["ups"]["rope"] = 2
		for i in 90:
			var p: Dictionary = game.world.places[i % game.world.places.size()]
			var o := Vector2(p["pos"]) + Vector2.from_angle(randf() * TAU) * randf_range(0.0, 16.0) if i % 3 != 0 else Vector2.from_angle(randf() * TAU) * randf_range(8.0, 205.0)
			if i % 10 == 0:
				o = Vector2.from_angle(randf() * TAU) * randf_range(4.0, 12.0)          # by the elevator: onto its roof
			put(spot(clampf(o.x, -215, 215), clampf(o.y, -215, 215), 0.3))
			me.take("harpoon")
			await wait(0.4)
			me.yaw = randf() * TAU
			me.pitch = randf_range(-0.5, 1.0)
			if i % 4 == 1:
				look_at(game.world.on_ground(Vector3(p["pos"].x, 0, p["pos"].y)) + Vector3(randf_range(-3, 3), randf_range(0.5, 4), randf_range(-3, 3)))
			await wait(0.1)
			await press("fire")
			await until(func() -> bool: return me.hook.is_empty() or me.hook["hang"], 5.0)
			if not me.hook.is_empty():
				await press(["jump", "crouch"].pick_random())
			await walk_off("the harpoon")
	if part("boss"):
		b = game.bring_boss()
		for i in 34:
			b.global_position = b._site(Vector3(randf_range(-190, 190), 0, randf_range(-190, 190)))
			b.yaw = randf() * TAU
			b.shake = 0
			fresh()
			if i % 2 == 0:                      # swallowed, and spat out
				put(b.global_position + Vector3(randf_range(-2, 2), 0.2, randf_range(-2, 2)))
				b.rising = false
				b._be(Swallower.WARN, 0.1)
				await wait(1.0)
			else:                               # thrown off it, from anywhere on it
				b._be(Swallower.REAR, 60.0)
				b._slam_t = 99.0
				await wait(0.15)
				me.grip = {"uid": b.uid, "u": randf_range(5.0, 15.0), "ang": randf_range(-3, 3), "t": 0.0, "slip": 0.0}
				await wait(0.15)
				if me.clinging():
					me.let_go(10.0)
				await wait(0.3)
			b._be(Swallower.UNDER, 99.0)
			b.target = 1
			b.global_position = spot(clampf(-me.global_position.x, -150, 150) + 60, 0, 0.0)
			await walk_off("being %s by The Swallower" % ("spat out" if i % 2 == 0 else "thrown off"))
		game.remove_foe(b)
	if part("shoulders"):                     # get down off Bigfoot anywhere: by cabins, in camps, at the elevator
		v["pal"] = 0
		for i in 40:
			var p: Dictionary = game.world.places[i % game.world.places.size()]
			var o := Vector2(p["pos"]) + Vector2.from_angle(randf() * TAU) * 12.0 if i % 6 != 0 else Vector2.from_angle(randf() * TAU) * 7.0
			put(spot(o.x, o.y, 0.2))
			await wait(0.4)
			var pal: Node3D = game.foes[int(v["pal_uid"])]
			pal.global_position = me.global_position + Vector3(1.0, 0.1, 0)
			pal.mode = 0
			await wait(0.1)
			me.climb_pal()
			me.yaw = atan2(-(p["pos"].x - o.x), -(p["pos"].y - o.y)) if i % 6 != 0 else atan2(o.x, o.y)
			keys(["forward", "sprint"])
			await wait(randf_range(1.0, 3.5))
			keys([])
			await press("use")
			if me.on_pal:
				found.append(["can't get down", me.global_position])
			await walk_off("getting down off Bigfoot")
	if part("rescue"):
		for i in 6:
			var at := a_place("hut")
			var k = preload("res://scripts/game/kit.gd").new(game, "Trap", at)
			var r := 0.42 if i % 2 == 0 else 1.6          # a tight one (it frees you by itself), and a roomy one (that's for the button)
			for a in 4:
				var bs := Basis(Vector3.UP, a * PI * 0.5)
				k.collide(bs * Vector3(r + 0.1, 1.5, 0), Vector3(0.2, 7, r * 2.0 + 0.4), bs)
			put(game.world.on_ground(at) + Vector3(0, 0.1, 0))
			await wait(0.3)
			done += 1
			if i % 2 == 0:
				keys(["forward"])
				var t: float = await until(func() -> bool: return Vector2(me.global_position.x - at.x, me.global_position.z - at.z).length() > 1.4, 8.0)
				keys([])
				if t < 0.0:
					found.append(["wasn't freed", me.global_position])
				await walk_off("being freed by the game")
			else:
				keys(["forward"])
				await wait(5.0)
				keys([])
				if Vector2(me.global_position.x - at.x, me.global_position.z - at.z).length() > 2.6:
					found.append(["freed when you could still move about", me.global_position])
				me.unstick()
				await wait(0.3)
				if Vector2(me.global_position.x - at.x, me.global_position.z - at.z).length() < 2.2:
					found.append(["the button did nothing", me.global_position])
				await walk_off("the I'm stuck button")
		for i in 5:                           # down in the bunker, up in a tree house, in a hut: it never puts you somewhere worse
			var at: Vector3 = [Vector3(5.5, -13.7, 8.6), Vector3(0, -13.8, 4.0), spot(0.5, 3.2), spot(217.0, 217.0), spot(-216.0, 40.0)][i]
			put(at)
			await wait(0.3)
			me.unstick()
			await wait(0.3)
			if i < 2 and me.global_position.y > -10.0:
				found.append(["the button took you out of the bunker", me.global_position])
			if absf(me.global_position.x) > GD.EDGE or absf(me.global_position.z) > GD.EDGE:
				found.append(["the button put you off the map", me.global_position])
			await walk_off("the I'm stuck button (%s)" % ["bunker", "bunker", "elevator", "corner", "edge"][i])
		var c: Node3D = game.cars[1]          # and in a vehicle
		var tr := Vector3.ZERO
		for id in range(300, 2000):
			if (game.world.trees_near(game.world.tree_pos[id], 9.0) as Array).size() > 4 and game.world.tree_pos[id].length() < 190.0:
				tr = game.world.tree_pos[id]
				break
		c.global_position = tr + Vector3(0.2, 0.5, 0.3)          # right inside a tree
		game.st["cars"][1]["pos"] = c.global_position
		put(c.global_position + Vector3(1.8, 0.2, 0))
		await wait(0.2)
		game.do("ride", 1)
		await wait(0.3)
		me.unstick()
		await wait(0.4)
		var from: Vector3 = c.global_position
		done += 1
		if (game.world.trees_near(from, 1.6) as Array).size() > 0 or me.riding != 1:
			found.append(["the button didn't free the buggy", from, me.riding])
		keys(["forward"])
		await wait(2.0)
		keys(["back"])
		await wait(1.5)
		keys([])
		game.do("leave")
		await wait(0.3)
	if part("edge"):                          # into the corner of the map on foot and in the buggy
		fresh()
		for e: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1), Vector2(1, 0.3), Vector2(-0.2, -1)]:
			put(spot(e.x * 214.0, e.y * 214.0))
			me.yaw = atan2(-e.x, -e.y)
			keys(["forward", "sprint"])
			await wait(2.5)
			await walk_off("the edge of the map")
			var car: Node3D = game.cars[1]
			car.global_position = spot(e.x * 208.0, e.y * 208.0, 0.4)
			car.yaw = atan2(-e.x, -e.y)
			game.st["cars"][1]["pos"] = car.global_position
			put(car.global_position + Vector3(1.6, 0.4, 0))
			await wait(0.3)
			game.do("ride", 1)
			await wait(0.3)
			keys(["forward"])
			await wait(3.0)
			var at: Vector3 = car.global_position
			keys(["back", "left"])
			await wait(3.5)
			keys(["forward", "left"])
			await wait(1.0)
			done += 1
			if car.global_position.distance_to(at) < 2.0:
				found.append(["the buggy at the edge", at, car.global_position])
			keys([])
			await wait(1.0)
			game.do("leave")
			await wait(0.4)
	for e: Array in found.slice(0, 14):
		print("STUCK %s" % [e])
	print("FACT seed %s %s: %d tried, %d stuck" % [Settings.arg("seed"), Settings.arg("part"), done, found.size()])
