extends "res://tests/base.gd"
## Somebody who's never played before and does exactly what the top left of the screen says, nothing else. Are the
## directions enough to get anywhere? Writes down every new line and how long it stayed (tests/obey.sh [seed ...]).
## --city: they've just landed in the dead city (CITY=1 tests/obey.sh).
## --try=plane: they've done everything else on the list already (TRY=plane tests/obey.sh).

var log_: Array = []              # [title, how, when it came up]
var t_said := {}
var spent := {}                   # title -> seconds
var _stuck_at := Vector3.ZERO
var _stuck_t := 0.0
var _turn := 0.0
var _turn_t := 0.0
var _tries := 0
var _down := {}


func hold(a: String, on: bool) -> void:
	if on != _down.get(a, false):
		_down[a] = on
		if on:
			Input.action_press(a)
		else:
			Input.action_release(a)


func still() -> void:
	for a: String in ["forward", "sprint", "jump", "fire"]:
		hold(a, false)


## Walk there, and round whatever's in the way. True when you've arrived.
func walk(to: Vector3, near: float, sec := 0.1) -> bool:
	var me: Node3D = game.me
	var d := (to - me.global_position) * Vector3(1, 0, 1)
	if d.length() < near:
		hold("forward", false)
		hold("jump", false)
		return true
	_stuck_t += sec
	if me.global_position.distance_to(_stuck_at) > 0.5:
		_stuck_at = me.global_position
		_stuck_t = 0.0
	if _stuck_t > 0.9:
		_tries += 1
		_turn = randf_range(0.7, 1.9) * (1.0 if (_tries / 4) % 2 == 0 else -1.0)          # (the same way round for a while)
		_turn_t = 0.9 + 0.35 * (_tries % 4)
		_stuck_t = 0.0
	_turn_t -= sec
	me.yaw = atan2(-d.x, -d.z) + (_turn if _turn_t > 0.0 else 0.0)
	me.pitch = -0.1
	hold("forward", true)
	hold("jump", _turn_t > 0.6)
	return false


func tap(a: String) -> void:
	hold(a, false)
	await press(a, 0.06)


func chop() -> void:
	var me: Node3D = game.me
	var best := -1
	var least := 60.0
	for id: int in game.world.trees_near(me.global_position, 14.0):
		var far := Vector2(game.world.tree_pos[id].x - me.global_position.x, game.world.tree_pos[id].z - me.global_position.z).length()
		if game.on_tree(id).is_empty() and far < least:
			least = far
			best = id
	if best < 0:
		walk(Vector3(30, 0, 60), 3.0)
		return
	me.take("axe")
	if walk(game.world.tree_pos[best], 1.6):
		look_at(game.world.tree_pos[best] + Vector3(0, 1.2, 0))
		hold("fire", true)


func build(kind: String, slot: int) -> void:
	var me: Node3D = game.me
	hold("fire", false)
	hold("forward", false)
	if me.building == "":
		await tap("build")
	if me.building != kind:
		await tap("slot%d" % slot)
	await wait(0.1)
	if me.build_why == "":
		await tap("fire")
		await wait(0.4)
	else:
		me.yaw += 0.6
		hold("forward", true)
		await wait(0.5)
		hold("forward", false)


func fight(kind := "") -> void:
	var me: Node3D = game.me
	var best: Node3D = null
	var least := 45.0
	for f: Node3D in game.foes.values():
		if not f.kind in ["clockjaw", "searchlight", "pal"] and (kind == "" or f.kind == kind) and f.global_position.distance_to(me.global_position) < least and not (f.kind == "faker" and f.mode == 0):
			least = f.global_position.distance_to(me.global_position)
			best = f
	hold("forward", false)
	if best:
		me.take("pistol")
		look_at(best.global_position + Vector3(0, float(best.height) * 0.6, 0))
		await tap("fire")


func home() -> Dictionary:
	for b: Dictionary in game.builds.values():
		if GD.BUILD[b["kind"]]["safe"]:
			return b
	return {}


## Up the ladder of this tree house, or wherever inside it the screen points.
func climb(b: Dictionary) -> bool:
	var me: Node3D = game.me
	if game.shelter_at(me.global_position) == b["id"]:
		return true
	if me.climbing != 0:
		me.yaw = b["yaw"]
		me.pitch = 0.2
		hold("forward", true)
		return false
	if walk(Builds.world(b, Vector3(0, 0, 1.5)), 0.4):
		me.yaw = b["yaw"]
		me.pitch = 0.2
		hold("forward", true)
		await wait(0.3)
	return false


func try_it(k: String, a: Array, at: Vector3) -> void:
	var me: Node3D = game.me
	var says: String = a[1]
	hold("fire", false)
	if me.riding != 0:                         # drive about a bit, and get off
		hold("forward", true)
		await wait(3.0)
		hold("forward", false)
		hold("back", true)
		await wait(1.5)
		hold("back", false)
		await tap("use")
		return
	match k:
		"treehouse", "bridge", "zip":
			if says.contains("1 for a ladder") or says.contains("another tree house"):
				var best := -1
				var from: Vector3 = at if at != Vector3.INF else me.global_position
				for id: int in game.world.trees_near(from, 24.0):
					if game.world.holds(id) and game.on_tree(id).is_empty() and (at == Vector3.INF or game.world.tree_pos[id].distance_to(at) > 10.0) and (best < 0 or game.world.tree_pos[id].distance_to(me.global_position) < game.world.tree_pos[best].distance_to(me.global_position)):
						best = id
				if best >= 0 and walk(game.world.tree_pos[best], 2.6):
					look_at(game.world.tree_pos[best] + Vector3(0, 1.4, 0))
					await build("ladder", 1)
			elif says.contains("B, then 2"):
				if walk(at, 2.8):
					look_at(at + Vector3(0, 1.4, 0))
					await build("treehouse", 2)
			elif says.begins_with("Climb") or says.contains("over there"):
				var up: Array = game.builds.values().filter(func(b: Dictionary) -> bool: return GD.is_treehouse(b["kind"]))
				up.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x["pos"].distance_to(at) < y["pos"].distance_to(at))
				if await climb(up[0]):
					if walk(at, 0.5):
						for b: Dictionary in game.builds.values():
							if b.has("wire"):
								look_at((b["wire"] as PackedVector3Array)[0] - Vector3(0, 0.45, 0))
								await wait(0.1)
								await tap("use")
								await wait(6.0)
			elif says.contains("B, then 7"):
				hold("forward", false)
				if me.building != "zip":
					await tap("build")
					await tap("slot7")
				me.yaw += 0.35
				me.pitch = -0.2 - randf() * 0.12
				await wait(0.2)
				if me.build_why == "":
					await tap("fire")
			elif says.contains("B, then 5"):
				if me.building != "bridge":
					await tap("build")
					await tap("slot5")
				me.yaw += 0.35
				await wait(0.2)
				if me.build_why == "":
					await tap("fire")
				elif me.build_why.contains("in the way"):
					game.world.fell(game.plan_bridge(game.shelter_at(me.global_position), game.house_on(me._spot["to"]))["tree"], Vector3.ZERO) if me._spot.has("to") else null
		"fly":
			if at == Vector3.INF:
				me.take("harpoon")
				await wait(0.4)
				var id: int = game.world.nearest_tree(me.global_position, 14.0)
				look_at(game.world.tree_pos[id] + Vector3(0, 7.0, 0))
				await wait(0.1)
				await tap("fire")
				await wait(2.0)
				await tap("crouch")
			elif walk(at, 0.9):
				look_at(game.world.bunker.button_pos())
				await wait(0.1)
				await tap("use")
		"box":
			me.pitch = 0.2
			await tap("box")
		_:
			if says.contains("old truck"):
				if walk(at, 0.6):
					look_at((game.world.trucks[-1]["pos"] as Vector3) + Vector3(0, 1.0, 0))
					await wait(0.15)
					await tap("use")
			elif at != Vector3.INF and walk(at, 0.9 if at.length() < 3.0 else 1.7):
				look_at(game.world.bunker.button_pos() if at.length() < 3.0 else at + Vector3(0, 0.3, 0))
				await wait(0.15)
				await tap("use")
				await wait(0.3)


const City := preload("res://scripts/game/city.gd")

## Through the streets, the way somebody with eyes would go: round the houses, not into them.
func street(to: Vector3, near: float) -> bool:
	var me: Node3D = game.me
	var city: Node3D = game.world.city
	var here := City.local(me.global_position)
	var goal := City.local(to)
	if me.global_position.y > 2.0:               # off the roof first
		return down_again(goal)
	if here.distance_to(goal) < near:
		still()
		return true
	if city.clear(here, goal):
		return walk(to, near)
	var way: PackedVector2Array = city.way(here, goal)
	for i in range(way.size() - 1, 0, -1):
		if (i == 1 or here.distance_to(way[i]) < 14.0) and city.clear(here, way[i]):
			walk(City.world(way[i]), 0.4)
			return false
	return walk(City.world(way[mini(1, way.size() - 1)]), 0.3) and false if not way.is_empty() else walk(to, near)


## Out of the hut by its door, over to the ladder, and down.
func down_again(goal: Vector2) -> bool:
	var me: Node3D = game.me
	var city: Node3D = game.world.city
	var p := me.global_position
	for b: Dictionary in game.builds.values():
		var l := Builds.local(b, p)
		if b["kind"] == "hut" and absf(l.x) < 1.9 and absf(l.z) < 1.9 and absf(l.y) < 1.5:
			return walk(Builds.world(b, Vector3(0.45, 0, 0.9 if absf(l.x - 0.45) > 0.35 else 3.2)), 0.25) and false
	var h: Dictionary = city.house_at(p, 0.6)
	for l: Dictionary in city.ladders:
		if not h.is_empty() and city.house_at(l["pos"], 0.3) == h:
			var top := Builds.local(l, p)
			if absf(top.x) > 0.3 and top.z < -0.5 or top.z < -1.6:
				walk(Builds.world(l, Vector3(0, 0, -1.3)), 0.25)
			else:
				walk(Builds.world(l, Vector3(0, 0, 3.0)), 0.3)
			return false
	var out := (goal - City.local(p)).normalized()
	return walk(p + Vector3(out.x, 0, out.y) * 9.0, 0.5) and false


## Up the ladder at this spot (the marker's always at its foot).
func up_there(at: Vector3) -> void:
	var me: Node3D = game.me
	var l: Dictionary = {}
	for e: Dictionary in game.world.city.ladders:
		if l.is_empty() or Builds.world(e, Vector3(0, 0, 1.0)).distance_to(at) < Builds.world(l, Vector3(0, 0, 1.0)).distance_to(at):
			l = e
	if me.climbing != 0 or (me.global_position.y > 2.0 and down_again(Vector2.ZERO)) or me.global_position.y <= 2.0 and street(Builds.world(l, Vector3(0, 0, 1.45)), 0.35):
		me.yaw = l["yaw"]
		me.pitch = 0.2
		hold("forward", true)


func in_city(a: Array) -> void:
	var me: Node3D = game.me
	var v: Dictionary = game.my()
	var t: String = a[0]
	var at: Vector3 = a[3] if a.size() > 3 else Vector3.INF
	var city: Node3D = game.world.city
	hold("fire", false)
	hold("crouch", false)
	if v["hp"] < 45.0 and int(v["pack"]["medikit"]) > 1:          # (it's in the small lines, or it's the big one)
		await tap("heal")
	if t.contains("ROOF") and at != Vector3.INF or t.contains("OFF THE STREET") or t.contains("WALKING ABOUT") and at != Vector3.INF:
		up_there(at)
	elif t.contains("ZOMBIES") and me.climbing == 0 and (me.held == "flamer" or int(v["ammo"].get("pistol", 0)) + int(me.mags.get("pistol", 0)) > 0):
		var asleep: bool = game.life.giant() != null and int(game.life.giant().mode) == 0 and City.local(me.global_position).distance_to(City.SQUARE) < 27.0
		if asleep:          # (no shooting here: away from him first)
			hold("crouch", false)
			street(City.world(Vector2(city.nearest_free(City.SQUARE + (City.local(me.global_position) - City.SQUARE).normalized() * 36.0))), 2.0)
			return
		me.take("flamer" if "flamer" in v["guns"] and int(v["ammo"].get("flamer", 0)) + int(me.mags.get("flamer", 0)) > 5 else "pistol")
		var best: Node3D = null
		for f: Node3D in game.foes.values():
			if f.kind == "zombie" and not f.mode in [6, 7] and (best == null or f.global_position.distance_to(me.global_position) < best.global_position.distance_to(me.global_position)):
				best = f
		var far := best.global_position.distance_to(me.global_position)
		still()
		look_at(best.global_position + Vector3(0, 1.62 if me.held == "pistol" else 1.0, 0))
		await wait(0.04)
		if me.held == "pistol" or far < 8.5:
			await tap("fire")
	elif t.contains("ZOMBIES"):                 # nothing left to shoot with: up the ladder
		up_there(at)
	elif t.contains("NEED WOOD"):
		if absf(at.y - me.global_position.y) < 1.2 and (walk(at, 1.7) if at.y > 2.0 else street(at, 1.7)):
			look_at(at + Vector3(0, 0.8, 0))
			await wait(0.1)
			hold("use", true)
			await wait(1.5)
			hold("use", false)
		elif absf(at.y - me.global_position.y) >= 1.2:
			var h: Dictionary = city.house_at(at)
			if at.y > 2.0:
				for l: Dictionary in city.ladders:
					if city.house_at(l["pos"], 0.3) == h:
						up_there(Builds.world(l, Vector3(0, 0, 1.0)))
			else:
				street(at, 1.7)
	elif t.contains("BUILD A HUT"):
		await build("hut", 1)
	elif t.contains("GO TO BED"):
		var b := home()
		for e: Dictionary in game.builds.values():
			if City.here(e["pos"]) and e["kind"] == "hut":
				b = e
		if absf(b["pos"].y - me.global_position.y) > 1.5:
			var h: Dictionary = city.house_at(b["pos"])
			for l: Dictionary in city.ladders:
				if city.house_at(l["pos"], 0.3) == h:
					up_there(Builds.world(l, Vector3(0, 0, 1.0)))
		else:
			var l := Builds.local(b, me.global_position)
			if absf(l.x - 0.45) < 0.9 and l.z > -1.5 or walk(Builds.world(b, Vector3(0.45, 0, 3.0 if l.z > 0.0 else 3.4) + Vector3(3.0 * signf(l.x - 0.4) if l.z < 0.0 else 0.0, 0, 0)), 0.6):
				if walk(Builds.world(b, Vector3(0.3, 0, 0.2)), 0.6):
					look_at(Builds.world(b, Vector3(-1.1, 0.6, -0.4)))
					await wait(0.1)
					await tap("use")
					await wait(1.0)
	elif t.contains("SOMEBODY LIVES") or t.contains("NO BULLETS") or t.contains("MORE FUEL") or (t.contains("TO SAFETY")):
		var h: Dictionary = city.house_at(at)
		if city.house_at(me.global_position) == h and me.global_position.y > 2.5:
			if t.contains("SAFETY"):
				still()
			elif walk(at + (me.global_position - at).normalized() * 1.9 * Vector3(1, 0, 1), 0.6):
				look_at(at + Vector3(0, 1.35, 0))
				await wait(0.1)
				await tap("use")
				await wait(0.3)
				if game.hud.panel_kind == "shop":
					for i in 3:
						for k in GD.TRADERS[i]["goods"].size():
							if GD.TRADERS[i]["goods"][k][0] in ["fuel", "ammo"]:
								game.do("trade", [i, k])
					await tap("use")
		else:
			for l: Dictionary in city.ladders:
				if city.house_at(l["pos"], 0.3) == h:
					up_there(Builds.world(l, Vector3(0, 0, 1.0)))
	elif t.contains("SHOOT A BARREL"):
		if me.global_position.distance_to(at) < 22.0 and me.global_position.distance_to(City.world(City.SQUARE)) > 19.0:
			still()
			me.take("pistol")
			await wait(0.5)
			look_at(at + Vector3(0, 0.5, 0))
			await wait(0.1)
			await tap("fire")
		else:
			street(City.world(City.SQUARE + (City.local(me.global_position) - City.SQUARE).normalized() * 23.0), 2.0)
	elif t.contains("AFTER YOU"):
		hold("sprint", me.climbing == 0)
		if at != Vector3.INF:
			up_there(at)
		else:
			still()
	elif t.contains("GET BACK") or t.contains("BURNING"):
		var s := City.SQUARE + (City.local(me.global_position) - City.SQUARE).normalized() * 34.0
		street(City.world(Vector2(city.nearest_free(s))), 2.0)
		hold("sprint", true)
	elif t.contains("SHOOT THE GIANT") and me.global_position.y > 3.0 and v["hp"] < 80.0:          # (up in safety: get your breath back first)
		still()
	elif t.contains("SHOOT THE GIANT") and me.global_position.y > 3.0:
		down_again(City.local(at))
	elif t.contains("SHOOT THE GIANT"):
		var far := at.distance_to(me.global_position)
		if far < 13.0:                              # keep moving: round him, along the streets
			hold("sprint", true)
			var best := City.local(me.global_position)
			var good := -INF
			for i in 12:
				var q := Vector2(city.nearest_free(City.local(me.global_position) + Vector2.from_angle(i * TAU / 12.0) * 15.0))
				var much := q.distance_to(City.local(at)) + (9.0 if city.clear(City.local(me.global_position), q) else 0.0)
				if much > good:
					good = much
					best = q
			for i in 12:
				street(City.world(best), 1.0)
				await wait(0.1)
			hold("sprint", false)
			still()
		else:
			still()
			var with := "pistol"
			for q: String in ["rifle", "smg", "pistol", "shotgun", "flamer"]:
				if q in v["guns"] and int(v["ammo"].get(q, 0)) + int(me.mags.get(q, 0)) > 0:
					with = q
					break
			if with == "pistol" and far < 18.0 and "shotgun" in v["guns"] and int(v["ammo"].get("shotgun", 0)) + int(me.mags.get("shotgun", 0)) > 0:
				with = "shotgun"
			var q := PhysicsRayQueryParameters3D.create(me.cam.global_position, at + Vector3(0, 6.0, 0), 1)
			if not game.get_world_3d().direct_space_state.intersect_ray(q).is_empty():          # (there's a house in between: he'll come)
				look_at(at + Vector3(0, 6.0, 0))
				await wait(0.2)
				return
			me.take(with)
			for i in 4:
				if game.life.giant():
					at = game.life.giant().global_position
				look_at(at + Vector3(0, 6.0, 0))
				await wait(0.12)
				await tap("fire")
	elif t.contains("BURN HIM"):
		if at.distance_to(me.global_position) > 7.5:
			street(at, 7.0)
		else:
			still()
			if "flamer" in v["guns"]:
				me.take("flamer")
				look_at(at + Vector3(0, 1.2, 0))
				hold("fire", true)
				await wait(0.5)
			else:
				look_at(at + Vector3(0, 1.2, 0))
				await tap("flare")
	elif t.contains("HURT"):
		await tap("heal")
	elif t.contains("WAIT FOR") or t.contains("YOURS"):
		still()
	elif at != Vector3.INF and at.y > 2.0 and absf(at.y - me.global_position.y) > 1.5:          # it's up on a roof
		var h: Dictionary = city.house_at(at, 0.3)
		for l: Dictionary in city.ladders:
			if city.house_at(l["pos"], 0.3) == h:
				up_there(Builds.world(l, Vector3(0, 0, 1.0)))
	elif at != Vector3.INF:                      # everything else is: go there, and use it
		if t.contains("RING THE GIANT") and me.global_position.distance_to(at) < 14.0:
			hold("crouch", true)
		if (walk(at, 1.6) if at.y > 2.0 else street(at, 1.6)):
			still()
			look_at(at + Vector3(0, 0.15, 0))
			for e: Array in game.life.targets(me.cam.global_position):
				if (e[2] as Vector3).distance_to(at) < 2.6:
					look_at(e[2])
			await wait(0.12)
			hold("use", true)
			await wait(2.0 if me.target.get("long", "") != "" else 0.1)
			hold("use", false)
			await wait(0.2)


const Caves := preload("res://scripts/game/caves.gd")

## Along the tunnels, round the corners.
func tunnel(to: Vector3, near: float) -> bool:
	var me: Node3D = game.me
	var c: Node3D = game.world.caves
	var here := Caves.local(me.global_position)
	var goal := Caves.local(to)
	if here.distance_to(goal) < near:
		still()
		return true
	if here.distance_to(goal) < 14.0 and c.clear(here, goal):
		return walk(to, near)
	var way: PackedVector2Array = c.way(here, goal)
	for i in range(way.size() - 1, 0, -1):
		if (i == 1 or here.distance_to(way[i]) < 9.0) and c.clear(here, way[i]):
			walk(c.world(way[i]), 0.4)
			return false
	return walk(c.world(way[mini(1, way.size() - 1)]), 0.3) and false if not way.is_empty() else walk(to, near)


func shoot(at: Vector3) -> void:
	var me: Node3D = game.me
	var v: Dictionary = game.my()
	var with := "pistol"
	for q: String in ["rifle", "shotgun", "pistol"]:
		if q in v["guns"] and int(v["ammo"].get(q, 0)) + int(me.mags.get(q, 0)) > 0 and (q != "shotgun" or at.distance_to(me.global_position) < 14.0):
			with = q
			break
	me.take(with)
	look_at(at)
	await wait(0.07)
	await tap("fire")


## Ahead of the big machine? Sideways out of the way, the shorter way round.
func dodge(b: Node3D) -> void:
	var me: Node3D = game.me
	var f := Vector3(-sin(b.yaw), 0, -cos(b.yaw))
	var side := f.cross(Vector3.UP)
	var o: Vector3 = me.global_position - b.global_position
	var s := 1.0 if o.dot(side) > 0.0 else -1.0
	hold("sprint", true)
	for k: float in [s, -s]:
		var q := me.global_position + side * k * 6.0
		if game.world.caves.open_at(Caves.local(q)):
			walk(q, 0.5)
			return


func in_cave(a: Array) -> void:
	var me: Node3D = game.me
	var v: Dictionary = game.my()
	var c: Node3D = game.world.caves
	var deep: Node = game.deep
	var t: String = a[0]
	var at: Vector3 = a[3] if a.size() > 3 else Vector3.INF
	var b: Node3D = deep.boss()
	if v["hp"] < 50.0 and int(v["pack"]["medikit"]) > 0:          # (it's in the small lines)
		await tap("heal")
	for k: String in ["fire", "back", "left", "right", "use", "crouch", "sprint"]:
		if not (k == "fire" and t.contains("DIG")):
			hold(k, false)
	if t.contains("BRAKE"):
		hold("forward", false)
		hold("back", true)
	elif t == "THE MINE CART":
		hold("forward", true)
	elif me.rides.on == "boat":
		if t.contains("UNDER YOU"):
			still()
		elif t.contains("GET OUT"):
			still()
			await tap("use")
			await wait(0.4)
		else:
			var d := at - me.global_position
			var turn := angle_difference(me.rides.heading, atan2(-d.x, -d.z))
			hold("left", turn > 0.12)
			hold("right", turn < -0.12)
			hold("forward", absf(turn) < 1.0)
	elif t.contains("SWIM"):
		walk(at, 0.5)
		hold("jump", int(Engine.get_physics_frames() / 20) % 2 == 0)
	elif t.contains("CEILING") or t.contains("ABOVE YOU"):
		still()
		me.light_on = true
		for f: Node3D in game.foes.values():
			if f.kind == "hanger" and f.global_position.distance_to(me.global_position) < 26.0 and f.mode != 7:
				await shoot(f.global_position - Vector3(0, 0.6, 0))
				return
	elif t.contains("MINER") or t.contains("ROCK'S ALIVE"):
		for f: Node3D in game.foes.values():
			if f.kind in ["miner", "stoneman"] and f.mode != 7 and f.global_position.distance_to(me.global_position) < 30.0:
				still()
				if f.kind == "stoneman":
					me.take("pick")
					if tunnel(f.global_position, 2.3):
						look_at(f.global_position + Vector3(0, 1.2, 0))
						hold("fire", true)
				else:
					await shoot(f.global_position + Vector3(0, 1.65, 0))
				return
	elif t.contains("BATS"):
		still()
		if int(v["pack"]["flare"]) > 0 and not game.flare_lit(me.global_position):
			me.pitch = -0.5
			await tap("flare")
			await wait(1.0)
	elif t.contains("PITCH DARK"):
		await tap("light")
	elif t.contains("DIG FOR ORE") or t.contains("ASLEEP") or t.contains("STIRRING"):
		if at == Vector3.INF:
			var best := INF
			for i: int in c.caves[3]["ores"]:
				var far: float = c.ores[i]["pos"].distance_to(me.global_position)
				if not deep.gone(i) and c.ores[i]["what"] == "crystal" and c.ores[i]["pos"].distance_to(c.hall) < 32.0 and far < best:
					best = far
					at = c.ores[i]["pos"]
		if tunnel(at, 1.75):
			me.take("pick")
			look_at(at + Vector3(0, 0.35, 0))
			hold("fire", true)
	elif t.contains("SHOOT THE GLOWING HEART"):
		var back := Vector3(0, 0, 1).rotated(Vector3.UP, b.yaw)
		var o: Vector3 = me.global_position - b.global_position
		if o.normalized().dot(back) < 0.75 or o.length() > 14.0:
			hold("sprint", true)
			var side := back.cross(Vector3.UP) * (1.0 if o.dot(back.cross(Vector3.UP)) > 0.0 else -1.0)
			tunnel(b.global_position + (side * 6.0 + back * 2.0 if o.dot(back) < 0.0 else back * 8.0), 0.8)
		else:
			still()
			await shoot(b.global_position + Vector3(0, 1.8, 0) + back * 2.9)
	elif t.contains("SWITCH IT OFF"):
		hold("sprint", true)
		if tunnel(at, 2.0):
			look_at(at)
			await wait(0.1)
			hold("use", true)
			await wait(1.7)
			hold("use", false)
	elif t.contains("CHARGING") or t.contains("THROUGH THE WALL"):
		dodge(b)
	elif t.contains("IN THE WALLS"):
		hold("sprint", true)
		var o := (Caves.local(c.hall) - Caves.local(b.global_position)).normalized().rotated(0.6)
		tunnel(c.world(Vector2(c.nearest_free(Caves.local(c.hall) + o * 9.0))), 2.0)
	elif t.contains("HIT A CRYSTAL") or t.contains("TAKE A GUN"):
		me.take("pistol")
		var best := INF
		var go := me.global_position
		for e: Dictionary in c.pillars:                # behind the nearest crystal, seen from the machine
			var way: Vector3 = ((e["pos"] - b.global_position) * Vector3(1, 0, 1)).normalized()
			var q: Vector3 = e["pos"] + way * 3.4
			var far: float = q.distance_to(me.global_position)
			if far < best and c.open_at(Caves.local(q)) and e["pos"].distance_to(b.global_position) > 7.0:
				best = far
				go = q
		hold("sprint", true)
		if tunnel(go, 0.8):
			look_at(b.global_position + Vector3(0, 2.0, 0))
	elif t.contains("HURT"):
		await tap("heal")
	elif t.contains("SHIFT'S OVER") and Settings.has_arg("mine"):
		still()
	elif t.contains("BAG'S FULL") and Settings.has_arg("mine"):          # (it's here for the machine: out with the stones)
		v["ore"] = {}
	elif at != Vector3.INF:
		if t.contains("GET IN THE BOAT") or t.contains("ROW ON"):
			var l: Dictionary = c.landings[0]
			for e: Dictionary in c.landings:
				if e["boat"].distance_to(at) < 1.0:
					l = e
			var dock := Geometry2D.get_closest_point_to_segment(Caves.local(me.global_position), Caves.local(l["pos"]), Caves.local(l["boat"]))
			if Caves.local(me.global_position).distance_to(dock) > 0.9:
				tunnel(l["pos"], 0.9)
			elif walk(at, 2.4):
				look_at(at + Vector3(0, 0.35, 0))
				await wait(0.12)
				await tap("use")
				await wait(0.3)
		elif tunnel(at, 1.7 if not t.contains("CART") else 2.1):
			look_at(at + Vector3(0, 0.9 if t.contains("CART") else 1.2, 0))
			await wait(0.12)
			await tap("use")
			await wait(0.3)
	else:
		still()


func obey(a: Array) -> void:
	var me: Node3D = game.me
	var v: Dictionary = game.my()
	if me.deep():
		await in_cave(a)
		return
	if City.here(me.global_position):
		await in_city(a)
		return
	var t: String = a[0]
	var at: Vector3 = a[3] if a.size() > 3 else Vector3.INF
	hold("crouch", false)
	if not me.inside() and home().get("kind", "") == "hut" and Builds.inside(home(), me.global_position) and not t.contains("BED") and not t.contains("STILL") and not t.contains("SHHH") and v["bed"] == 0:
		walk(Builds.world(home(), Vector3(0.45, 0, 4.4)) if absf(Builds.local(home(), me.global_position).x - 0.45) < 0.4 else Builds.world(home(), Vector3(0.45, 0, 0.6)), 0.3)          # out by the door
	elif t.contains("CROUCH") or t.contains("KEEP STILL") or t.contains("TICKING") or t.contains("SHHH"):
		still()
		hold("crouch", true)
	elif t.contains("CHASING"):
		still()
		hold("crouch", true)
	elif t.contains("CLOCKJAW IS CLOSE") or t.contains("IT HEARD SOMETHING"):
		hold("crouch", true)
		var s: Node3D = null
		for f: Node3D in game.foes.values():
			if f.kind == "clockjaw" and (s == null or f.global_position.distance_to(me.global_position) < s.global_position.distance_to(me.global_position)):
				s = f
		walk(me.global_position + (me.global_position - s.global_position).normalized() * 9.0, 1.0)
	elif t.contains("HURT") and at == Vector3.INF:
		await tap("heal")
	elif t.contains("NO FACE") or t.contains("SWALLOWING") or t.contains("ALIVE!") or a[2] == game.hud.Ui.RED:
		await fight()
	elif t.contains("COULD FIX THE OLD PLANE") and at != Vector3.INF:
		if walk(at, 0.6 if str(a[1]).contains("truck") else 1.5):
			look_at((game.world.trucks[-1]["pos"] as Vector3) + Vector3(0, 1.0, 0) if str(a[1]).contains("truck") else at + Vector3(0, 0.15, 0))
			await wait(0.15)
			await tap("use")
			await wait(0.3)
	elif t.contains("OLD PLANE") and at != Vector3.INF and not t.begins_with("TRY"):
		var side: Vector3 = game.plane.global_transform.affine_inverse() * me.global_position          # (on the wrong side of it? round the back)
		var want: Vector3 = game.plane.global_transform.affine_inverse() * at
		if absf(want.x) < 1.5 and signf(side.x) != signf(want.x) and side.z < 7.0 and absf(side.x) < 9.0:
			walk(game.plane.global_transform * Vector3(signf(side.x) * (3.0 if side.z > 3.0 else 4.6), 0, 7.6 if absf(side.x) > 2.4 else side.z), 0.3)
		elif absf(want.x) < 1.5 and signf(side.x) != signf(want.x):
			walk(game.plane.global_transform * Vector3(signf(want.x) * 3.0, 0, 7.8), 0.3)
		elif walk(at, 1.75 + 0.35 * (_tries % 2)):
			look_at(at)
			await wait(0.15)
			if me.target.get("kind", "") in ["patch", "engine", "battery"]:
				hold("use", true)
				await wait(3.4)
				hold("use", false)
			else:                                  # (from this side you can't get at it: a bit further round)
				_tries += 1
				_turn = 1.5
				_turn_t = 1.2
				var d: Vector3 = ((me.global_position - game.plane.global_position) * Vector3(1, 0, 1)).normalized().rotated(Vector3.UP, 0.5)
				for i in 12:
					walk(game.plane.global_position + d * 6.0, 0.6)
					await wait(0.1)
	elif t.contains("READY TO FLY") or t.contains("GET IN THE PLANE"):
		if walk(at, 1.7):
			look_at(at)
			await wait(0.15)
			await tap("use")
	elif t.contains("START THE ENGINES"):
		still()
		await tap("jump")
	elif t.contains("HOLD ON!"):
		still()
	elif t.contains("BUY A BATTERY"):
		if walk(Bunker.SHOP + Vector3(0, 0, -1.4), 1.0):
			game.do("buy", range(GD.SHOP.size()).filter(func(i: int) -> bool: return GD.SHOP[i][0] == "battery")[0])
			await wait(0.3)
	elif t.begins_with("TRY THIS") and not str(a[1]).begins_with("Chop") and not me.inside():
		await try_it(game.hud.goals.now, a, at)
	elif t.contains("CHOP") or str(a[1]).contains("hop wood") or str(a[1]).contains("hop trees"):
		chop()
	elif me.inside() and (t.contains("BOARD") or t.contains("GET PAID")):
		if walk(at + Vector3(0, 0, 1.7), 0.7):
			look_at(at)
			await wait(0.15)
			if me.target.get("kind", "") == "jobs":
				game.do("job", game.jobs.board()[0]["id"])
			await wait(0.3)
			game.hud.close_panel()
	elif me.inside():
		if v["pack"]["scrap"] >= 4 and at != Vector3.INF and t.contains("SPEND"):
			if walk(Bunker.SHOP + Vector3(0, 0, -1.4), 1.0):
				if game.hud.goals.now == "upgrade" or Profile.data["tried"].has("shop"):
					for k: String in GD.UPGRADES:
						if int(GD.UPGRADES[k]["prices"][0]) <= int(v["pack"]["scrap"]):
							game.do("upgrade", k)
							break
				var could: Array = range(GD.SHOP.size()).filter(func(i: int) -> bool: return int(GD.SHOP[i][2]) <= int(v["pack"]["scrap"]) and not GD.SHOP[i][0] in v["guns"])
				if not could.is_empty():
					game.do("buy", could[0])
				await wait(0.3)
		elif walk(Vector3(0, -13.8, 1.0), 0.9):
			look_at(game.world.bunker.button_pos())
			await wait(0.1)
			await tap("use")
			await wait(8.0)
	elif t.contains("BUILD A HUT"):
		await build("hut", 3)
	elif t.contains("BED"):
		var b := home()
		if b["kind"] == "hut":
			var l := Builds.local(b, me.global_position)
			if absf(l.x - 0.45) < 0.9 and l.z < 4.6 and l.z > -1.5 or walk(Builds.world(b, Vector3(0.45, 0, 4.0 if l.z > 0.0 else 6.0) + Vector3(4.0 * signf(l.x - 0.4) if l.z < 0.0 and absf(l.x) < 3.0 else 0.0, 0, 0)), 0.7):
				if walk(Builds.world(b, Vector3(0.3, 0, 0.2)), 0.6):
					look_at(Builds.world(b, Vector3(-1.1, 0.6, -0.4)))
					await wait(0.1)
					await tap("use")
					await wait(1.0)
	elif t.contains("SOMEBODY'S HURT") and v["pack"]["medikit"] > 0:
		if walk(at, 1.7):
			look_at(at + Vector3(0, 0.6, 0))
			hold("use", true)
			await wait(3.2)
			hold("use", false)
	elif at != Vector3.INF:
		if walk(at, 1.5 if not t.contains("BUY") else 0.9):
			look_at(at + Vector3(0, 0.15, 0) if at.length() > 3.0 else game.world.bunker.button_pos())
			await wait(0.15)
			await tap("use")
			await wait(0.3)
	else:
		still()


func run() -> void:
	seed(int(Settings.arg("seed")))
	Settings.args.erase("no-foes")
	Profile.data["book"] = {}
	Profile.data["tried"] = {}
	if Settings.has_arg("try"):
		for e: Array in game.hud.goals.ALL:
			if e[0] != Settings.arg("try"):
				Profile.data["tried"][e[0]] = true
	if Settings.has_arg("city"):
		Profile.data["tried"] = {"hut": true, "shop": true, "plane": true}
		game.st["place"] = 1
		game.st["hour"] = 8.0
		game.st["plane"].merge({"holes": [1, 1, 1, 1, 1], "eng": [1, 1], "bat": 2}, true)
		game.my()["pack"].merge({"medikit": 3, "flare": 6, "scrap": 30}, true)
		game.my()["guns"] = ["pistol", "shotgun"]
		game.my()["ammo"] = {"pistol": 80, "shotgun": 40}
		put(game.plane.beside(0) + Vector3(0, 0.1, 0))
		if Settings.has_arg("ring"):                # (only the fight: five barrels are there, and everything else is done)
			game.hud.atlas.met[0] = true
			var c: Node3D = game.world.city
			var f: Dictionary = c.houses.filter(func(h: Dictionary) -> bool: return h.get("first", false))[0]
			game.add_build("hut", City.world((f["lo"] + f["hi"]) * 0.5, f["h"]), 0.0, -1)
			game.st["city"]["people"] = [-1, -1, -1]
			game.st["city"]["ring"] = [1, 1, 1, 1, 1, 0]
			game.my()["guns"].append("flamer")
			game.my()["ammo"]["flamer"] = 240
			game.my()["pack"]["fuel"] = 1
	if Settings.has_arg("cave") or Settings.has_arg("mine"):
		var n := 3 if Settings.has_arg("mine") else 0
		var c: Dictionary = game.world.caves.caves[n]
		var out := Vector3(-sin(c["yaw"]), 0, -cos(c["yaw"]))
		Profile.data["tried"] = {"hut": true, "shop": true}
		game.st["hour"] = 8.0
		game.my()["guns"] = ["pistol", "shotgun", "pick"]
		game.my()["ammo"] = {"pistol": 120, "shotgun": 60}
		game.my()["pack"].merge({"medikit": 3, "flare": 6}, true)
		put(game.world.on_ground(c["door"] + out * 6.0) + Vector3(0, 0.1, 0))
		await wait(0.3)
		game.deep.go_in(n)                         # (finding it is another story)
	game._stock(false)
	game._count_clockjaws()
	var me: Node3D = game.me
	var v: Dictionary = game.my()
	var t := 0.0
	var last := ""
	var downs: Array = []
	var long := float(Settings.arg("long", "900"))
	while t < long and not (Settings.has_arg("ring") and game.st["city"]["clean"]) and not (Settings.has_arg("mine") and int(game.st["deep"]["boss"]) == 2):
		var a: Array = game.hud.says(v, me)
		if a[0] != last:
			last = a[0]
			log_.append([a[0], a[1], t, int(game.st["day"]), snappedf(game.st["hour"], 0.1)])
		spent[a[0]] = float(spent.get(a[0], 0.0)) + 0.1
		var since: float = t - float(log_[log_.size() - 1][2])
		if since > 30.0 and fmod(since, 30.0) < 0.2 and not t_said.has(int(t)):          # nothing's happening: where, and why?
			t_said[int(t)] = true
			print("SLOW %4d s: %s (%d s) at %s, goal %s, E: %s, building \"%s\" %s, in %d" % [t, a[0], since, me.global_position.snapped(Vector3.ONE * 0.1), (a[3] as Vector3).snapped(Vector3.ONE * 0.1) if a.size() > 3 else "-", me.target.get("kind", "-"), me.building, me.build_why, game.shelter_at(me.global_position)], " \"%s\" lift %.2f to %d, chop %s, looking at %s, busy %s" % [a[1], game.lift, game.st["lift_to"], me.held, me.aim_dir().snapped(Vector3.ONE * 0.1), me.busy])
		var f0 := Engine.get_physics_frames()
		if Settings.has_arg("ring") and int(t * 10.0) % 100 < 3 or (Settings.has_arg("ring") and v["dead"]):
			var gg: Node3D = game.life.giant()
			if gg:
				print("FIGHT %3d s: giant %d%% mode %d, %.0f m away, me %d hp, medikits %d, ammo %s, mags %s, dead %s, at %s" % [t, int(gg.hp / gg.max_hp * 100.0), gg.mode, gg.global_position.distance_to(me.global_position), v["hp"], v["pack"]["medikit"], v["ammo"], me.mags, v["dead"], City.local(me.global_position).round()])
		if Settings.has_arg("mine") and int(t * 10.0) % 100 < 3 and game.deep.boss():
			var bb: Node3D = game.deep.boss()
			print("DIGGER %3d s: %d%% mode %d stage %d, %.0f m away, me %d hp, medikits %d, ammo %s" % [t, int(bb.hp / bb.max_hp * 100.0), bb.mode, bb.stage, bb.global_position.distance_to(me.global_position), v["hp"], v["pack"]["medikit"], v["ammo"]])
		if v["dead"]:
			downs.append([int(t), GD.names_of(game.killers)])
			still()
			if Settings.has_arg("ring") or Settings.has_arg("mine"):            # (no help from the test here: the medikit, somebody he's saved, or it's over)
				await wait(1.5)
				while v["dead"] and not game.st["over"]:
					await tap("use")
					await wait(0.4)
				t += (Engine.get_physics_frames() - f0) / 60.0
				if game.st["over"]:
					print("FIGHT %3d s: LOST" % t)
					break
				continue
			await wait(1.0)
			fresh()
			game._over_t = 0.0
			if game.death:
				game.death.stop()
			me.busy = false
			game.hud.close_panel()
		else:
			await obey(a)
		await wait(0.1)
		t += (Engine.get_physics_frames() - f0) / 60.0
	if Settings.has_arg("ring"):
		print("FACT fight: %s, %d s, down %d times" % ["WON" if game.st["city"]["clean"] else "LOST", int(t), downs.size()])
	if Settings.has_arg("mine"):
		print("FACT mine: %s, %d s, down %d times" % ["SWITCHED OFF" if int(game.st["deep"]["boss"]) == 2 else "NOT DONE", int(t), downs.size()])
	if Settings.has_arg("cave"):
		print("FACT cave: ore %s, tried %s" % [v["ore"], Profile.data["tried"].keys()])
	still()
	hold("crouch", false)
	for e: Array in (log_ if Settings.has_arg("all") else log_.slice(0, 60)):
		print("LINE %4d s, day %d %4.1f:  %s | %s" % [e[2], e[3], e[4], e[0], e[1]])
	var top: Array = spent.keys()
	top.sort_custom(func(x: String, y: String) -> bool: return spent[x] > spent[y])
	print("FACT seed %s: day %d after %d s, down %d times %s, scrap %d, guns %s, builds %s, tried %d %s" % [Settings.arg("seed"), game.st["day"], int(t), downs.size(), downs.slice(0, 6), v["pack"]["scrap"], v["guns"], game.builds.values().map(func(b: Dictionary) -> String: return b["kind"]), (Profile.data["tried"] as Dictionary).size(), (Profile.data["tried"] as Dictionary).keys()])
	print("FACT time: %s" % ", ".join(top.slice(0, 9).map(func(k: String) -> String: return "%s %d s" % [k, int(spent[k])])))
	if Settings.has_arg("city"):
		print("FACT city: giant %d, ring %s, people %s, clean %s, cans %d, met %s" % [game.st["city"]["giant"], game.st["city"]["ring"], game.st["city"]["people"], game.st["city"]["clean"], game.st["city"]["cans"].size(), game.hud.atlas.met.keys()])
	check("it got a hut up", not game.builds.is_empty())
	check("and through the first night", int(game.st["day"]) >= 2)
