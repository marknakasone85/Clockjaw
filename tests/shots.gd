extends "res://tests/base.gd"
## Takes pictures of the game: tests/shots.sh <folder> [names]

const City := preload("res://scripts/game/city.gd")

func want(n: String) -> bool:
	var w := Settings.arg("only")
	n = n.rstrip("123") if n.begins_with("crash") else n.trim_suffix("_corner")
	return w == "" or n in w.split(",")


func snap(n: String, settle := 0.7) -> void:
	if not want(n):
		return
	await get_tree().create_timer(settle).timeout
	game.hud._msgs.clear()
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(Settings.arg("shots") + "/%s.jpg" % n, 0.88)
	print("SHOT %s fps=%d draws=%d tris=%dk" % [n, Engine.get_frames_per_second(), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000])


func at(p: Vector3, look: Vector3, hour := 11.0) -> void:
	put(p)
	game.st["hour"] = hour
	await wait(0.15)
	look_at(look)


const Caves := preload("res://scripts/game/caves.gd")
const Missions := preload("res://scripts/game/missions.gd")

## The caves, the missions, the goggles and the strange things: --only=deep_all, or deep_shop, deep_boss...
func dw(n: String) -> bool:
	return want("deep_all") or want("deep_" + n)


func dsnap(n: String, settle := 0.6, keep := false) -> void:
	await get_tree().create_timer(settle).timeout
	if not keep:
		game.hud._msgs.clear()
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(Settings.arg("shots") + "/deep_%s.jpg" % n, 0.88)
	print("SHOT deep_%s fps=%d" % [n, Engine.get_frames_per_second()])


func _deep() -> void:
	var me: Node3D = game.me
	var v: Dictionary = game.my()
	var c: Caves = game.world.caves
	var my: Node3D = game.world.myst
	var deep: Node = game.deep
	v["pack"] = {"wood": 26, "scrap": 41, "medikit": 1, "box": 2, "flare": 4, "battery": 0, "fuel": 0}
	v["guns"] = ["pistol", "shotgun", "pick", "camera"]
	v["ammo"] = {"pistol": 60, "shotgun": 24}
	v["ore"] = {"copper": 4, "silver": 3, "gold": 1}
	Profile.data["tried"] = {"hut": true, "shop": true, "night": true, "cave": true}
	var there := func(q: Vector2, look: Vector3, up := 0.1) -> void:
		put(c.world(Vector2(c.nearest_free(q)), up))
		await wait(0.2)
		look_at(look)
	if dw("shop"):
		await at(Bunker.SHOP + Vector3(0, -1.0, -2.2), Bunker.SHOP)
		game.hud.open_shop("Caves")
		await dsnap("shop")
		game.hud.close_panel()
	if dw("board"):
		game.st["jobs"].merge({"done": ["snap", "alarm", "ore"], "on": ["clocks"], "ready": ["stones"], "got": {"clocks": 2, "stones": 1}, "prizes": []}, true)
		game.st["myst"]["clocks"] = [0, 1]
		await at(Vector3(-2.4, -Bunker.DOWN + 0.2, 5.0), Missions.BOARD)
		await dsnap("board_wall")
		game.hud.open_jobs()
		await dsnap("board")
		game.hud.job_done(Missions.get_job("clocks"))
		await dsnap("told")
		game.hud.open_secret()
		await dsnap("secret")
		game.hud.close_panel()
		game.st["jobs"].merge(Missions.fresh(), true)
	var room: Vector2 = c.caves[0]["spots"][1]
	var i0: int = c.caves[0]["ores"][0]
	me.light_on = true
	if dw("dig"):
		me.take("pick")
		await there.call(Caves.local(c.ores[i0]["pos"]) + (room - Caves.local(c.ores[i0]["pos"])).normalized() * 1.7, c.ores[i0]["pos"] + Vector3(0, 0.3, 0))
		await dsnap("dig", 1.2)
	if dw("ways"):
		me.take("pistol")
		await there.call(c.caves[1]["spots"][0] + Vector2(-5, 0), c.world(c.caves[1]["spots"][0] + Vector2(5, 1), 1.4))
		await dsnap("ways", 1.2)
		game.hud.atlas.open()
		await dsnap("map")
		game.hud.atlas.close()
	if dw("hanger"):
		var q: Vector2 = c.caves[1]["spots"][0]
		await there.call(q, c.world(q + Vector2(3, 0), 4.0))
		var h: Node3D = deep.bring("hanger", q + Vector2(3.5, 0.5))
		h.mode = 0
		h._look_t = 99.0
		await wait(0.3)
		look_at(h.global_position - Vector3(0, 0.6, 0))
		await dsnap("hanger", 0.5)
		clear_foes()
	if dw("miner"):
		var q: Vector2 = c.caves[1]["spots"][0]
		await there.call(q + Vector2(4, 0), c.world(q + Vector2(-4, 0), 1.4))
		me.light_on = false
		var m: Node3D = deep.bring("miner", Vector2(c.nearest_free(q + Vector2(-4, 1))))
		m._be(0, 60.0)
		m._look_t = 60.0
		m.yaw = -PI * 0.5 + 0.35
		await dsnap("miner", 0.6)
		clear_foes()
		me.light_on = true
	if dw("cart"):
		me.rides.start("cart", 0)
		me.rides.s = 52.0
		me.rides.v = 11.0
		await dsnap("cart", 0.5)
		me.rides.s = 176.0
		me.rides.v = 10.0
		await dsnap("cart2", 0.5)
		me.rides.leave()
	if dw("boat"):
		me.rides.start("boat", 0)
		me.rides.v = 2.0
		await dsnap("boat", 1.0)
		var l: Node3D = deep.bring("lurker", Caves.local(me.global_position) + Vector2(7, -2))
		l.global_position.y = c.WATER - 1.0
		l.yaw = 1.0
		l.mode = 3
		l.left = 9.0
		l.stir = 0.7
		await wait(0.4)
		look_at(l.global_position)
		await dsnap("lake", 0.6)
		clear_foes()
		me.rides.leave()
	if dw("boss"):
		me.take("shotgun")
		var hq := Caves.local(c.hall)
		await there.call(hq + Vector2(16, 2), c.hall + Vector3(0, 2, 0))
		var b: Node3D = deep.bring("borer", hq + Vector2(-3, 0))
		await dsnap("asleep", 0.8)
		game.st["deep"]["boss"] = 1
		game.st["deep"]["wake"] = 1.0
		b._be(2, 60.0)
		b.stage = 1
		await dsnap("boss", 1.6)
		b._be(5, 60.0)
		b.yaw = PI * 0.5 - 0.5
		b.hp = b.max_hp * 0.55
		await dsnap("heart", 1.0)
		clear_foes()
		game.st["deep"]["boss"] = 2
		await there.call(Vector2(38, 151), c.world(Vector2(52, 158), 1.4))
		await dsnap("lights", 3.0)
		game.st["deep"]["boss"] = 0
	if dw("eyes"):
		v["ups"]["night"] = 1
		v["ups"]["thermal"] = 1
		me.light_on = false
		me.take("pistol")
		await at(spot(60, 60), spot(60, 40, 1.4), 23.5)
		for e: Array in [["crawler", 57, 47], ["bigfoot", 64, 42], ["clockjaw", 66, 18], ["faker", 53, 40]]:
			var f: Node3D = game.spawn_foe(e[0], spot(e[1], e[2], 0.0))
			f.set("still", 99.0)
			f.set("wait", 99.0)
		game.goggles.put_on(0)
		await dsnap("eyes_none", 0.9)
		game.goggles.put_on(1)
		await dsnap("eyes_night", 0.9)
		game.goggles.put_on(2)
		await dsnap("eyes_thermal", 0.9)
		clear_foes()
		game.goggles.put_on(0)
		var q: Vector2 = c.caves[2]["spots"][0]
		await there.call(q + Vector2(-5, 0), c.world(q + Vector2(5, 0), 1.4))
		game.goggles.put_on(1)
		await dsnap("eyes_cave", 0.8)
		game.goggles.put_on(0)
		me.light_on = true
	var face_ := func(p: Vector3, yaw: float, far: float) -> void:
		await at(game.world.on_ground(p + Vector3(-sin(yaw), 0, -cos(yaw)) * far) + Vector3(0, 0.1, 0), p, 10.0)
	me.light_on = false
	if dw("clock"):
		await face_.call(my.clocks[0]["at"], my.clocks[0]["yaw"] + 0.4, 2.6)
		await dsnap("clock", 1.4)
	if dw("door"):
		await face_.call(my.door["at"] + Vector3(0, 0.3, 0), my.door["yaw"] + 0.3, 2.2)
		game.st["hour"] = 23.9
		await dsnap("door", 2.2)
	if dw("stones"):
		await at(game.world.on_ground(my.stones + Vector3(-4, 0, 8.5)) + Vector3(0, 0.1, 0), my.stones + Vector3(0, 1.4, 0), 10.0)
		await dsnap("stones", 1.5)
		await at(game.world.on_ground(my.stones) + Vector3(0, 0.1, 0), my.strange, 10.0)
		await dsnap("red", 1.0)
	if dw("ufo"):
		await at(game.world.on_ground(my.ufo + Vector3(2, 0, 9)) + Vector3(0, 0.1, 0), my.ufo + Vector3(0, 0.6, 0), 19.6)
		await dsnap("ufo", 1.5)
	if dw("camera"):
		me.take("camera")
		await at(spot(60, 60), spot(60, 48, 1.4), 11.0)
		var f: Node3D = game.spawn_foe("bigfoot", spot(60, 48, 0.0))
		f.set("wait", 99.0)
		await dsnap("camera_hand", 1.0)
		look_at(f.global_position + Vector3(0, 1.6, 0))
		Input.action_press("aim")
		await dsnap("camera", 0.9)
		game.photos.take()
		await dsnap("photo", 1.2)
		Input.action_release("aim")
		clear_foes()
	if dw("list"):
		game.hud.open_list()
		await dsnap("list")
		game.hud.close_panel()
	if dw("forest"):
		game.st["deep"]["found"] = {0: 1, 1: 1}
		game.st["deep"]["map"] = true
		game.st["myst"].merge({"clocks": [0, 3], "stones": 1, "ufo": 1, "door": 1}, true)
		await at(spot(3, 15), Vector3(0, 1.4, 0))
		game.hud.atlas.open()
		await dsnap("forest", 1.0)
		game.hud.atlas.close()
		for k: String in ["hanger", "miner", "stoneman", "bats", "lurker", "borer"]:
			Profile.data["book"][k] = {"met": 1, "beat": 1, "down": 0, "escape": 0, "gift": 0, "new": false}
		for k: String in ["hanger", "borer"]:
			game.hud.book.open(k)
			await dsnap("book_" + k, 5.4)
			game.hud.book.close()


func run() -> void:
	if Settings.arg("only").contains("deep_"):
		await _deep()
		print("LAST")
		return
	var me: Node3D = game.me
	var v: Dictionary = game.my()
	v["pack"] = {"wood": 26, "scrap": 31, "medikit": 1, "box": 2, "flare": 4, "battery": 0}
	game.my()["hp"] = 82.0
	await at(spot(3, 15), Vector3(0, 1.4, 0))
	await snap("start", 1.5)
	# a hut and a tree house near each other
	var hp := Vector3.ZERO
	for i in 3000:
		var a := i * 0.7
		var q := Vector3(cos(a), 0, sin(a)) * (18.0 + i * 0.03)
		if game.cant_build("hut", q, 0.0, -1) == "":
			hp = q
			break
	hp.y = game.hut_height("hut", hp, 0.0)
	var hut: int = game.add_build("hut", hp, 0.0, -1, {"wood": 8})
	await at(spot(hp.x + 3.4, hp.z + 6.4), hp + Vector3(0, 1.2, 0), 17.5)
	await snap("hut")
	await at(Builds.world(game.builds[hut], Vector3(0.7, 0.3, 1.0)), hp + Vector3(-0.8, 0.7, -1.3), 21.0)
	await snap("hut_inside")
	if want("hello") or want("seat") or want("shopping") or want("bagfull"):
		await looks()
		if Settings.arg("only") != "":
			print("LAST")
			return
	if want("first") or want("list") or want("pause") or want("try") or want("asides"):
		await words()
		if Settings.arg("only") != "":
			print("LAST")
			return
	if Settings.arg("only").contains("city_"):
		await city_()
		print("LAST")
		return
	if Settings.arg("only").contains("air_") or Settings.arg("only").contains("fly"):
		await plane_()
		print("LAST")
		return
	if want("map_tracks"):
		await map_tracks()
		if Settings.arg("only") != "":
			print("LAST")
			return
	if want("trail") or want("trail_bike") or want("crash") or want("driver") or want("feet") or want("load") or want("page") or want("smoke") or want("blood"):
		await tracks()
		if Settings.arg("only") != "":
			print("LAST")
			return
	if want("jaws") or want("stranger"):
		await stranger()
		if Settings.arg("only") != "":
			print("LAST")
			return
	if want("height") or want("low") or want("low_face") or want("big") or want("big_inside") or want("zip") or want("zip_ride") or want("zip_ghost") or want("zip_post"):
		await homes()
		if Settings.arg("only") != "":
			print("LAST")
			return
	var tree := -1
	for id: int in game.world.trees_near(hp, 40.0):
		if game.world.holds(id) and game.world.tree_kind[id] != 2 and game.world.trees_near(game.world.tree_pos[id], 3.6).size() == 1 and game.world.tree_pos[id].distance_to(hp) > 9.0:
			tree = id
			break
	var tp: Vector3 = game.world.tree_pos[tree]
	game.add_build("ladder", tp, 0.5, tree)
	var th: int = game.add_build("treehouse", tp, 0.5, tree)
	await at(spot(tp.x + sin(0.9) * 9.0, tp.z + cos(0.9) * 9.0), tp + Vector3(0, 5.6, 0), 15.0)
	await snap("treehouse")
	await at(Builds.world(game.builds[th], Vector3(1.2, GD.TREE_FLOOR + 0.1, 1.3)), tp + Vector3(-2, GD.TREE_FLOOR + 1.0, -2), 15.0)
	await snap("treehouse_inside")
	var s: Node3D = game.spawn_foe("clockjaw", spot(tp.x, tp.z, 0.0))
	s.global_position = game.world.on_ground(Builds.world(game.builds[th], Vector3(-1.5, 0, 15.0)))
	s.wait = 999.0
	s.yaw = 0.5
	s.next_call = 999.0
	await at(Builds.world(game.builds[th], Vector3(1.1, GD.TREE_FLOOR + 0.1, 0.2)), s.global_position + Vector3(0, 10.4, 0), 18.6)
	await snap("eye_to_eye", 1.4)
	if want("wake"):
		await at(s.global_position + Vector3(2.0, 0.2, 24.0), s.global_position + Vector3(0, 8.5, 0), 20.2)
		s.yaw = PI
		game.sound("clock_wake", s.model.head_at)
		s.call_t = 1.6
		await snap("wake", 0.95)
	s.global_position = spot(hp.x - 5, hp.z - 4, 0.0)
	await at(spot(hp.x + 4.5, hp.z + 9), hp + Vector3(-1, 5.0, 0), 18.8)
	s._step_on(hut)
	await until(func() -> bool: return s.stamping, 4.0)
	await snap("crush", 1.35)
	await snap("crushed", 0.75)
	s.mode = 0
	await at(spot(hp.x + 10, hp.z + 3), spot(hp.x + 18, hp.z + 3, 1.5), 1.0)
	me.light_on = true
	s.global_position = spot(hp.x + 27, hp.z + 1, 0.0)
	s.heard_at = me.global_position
	s._chase()
	await snap("chase_night", 1.5)
	s.global_position = spot(-180, -180, 0.0)
	s.mode = 0
	s.wait = 999.0
	me.light_on = false
	game.my()["hp"] = 82.0
	game.my()["dead"] = false
	# building, green ghost
	await at(spot(hp.x + 6, hp.z + 4), hp + Vector3(0, 0.6, 0), 12.0)
	me.start_building("house")
	await snap("ghost")
	me.stop_building()
	me.take("axe")
	await at(spot(tp.x + 1.6, tp.z + 1.9), tp + Vector3(0, 1.4, 0), 12.0)
	await snap("axe", 0.6)
	# a fake tree, awake
	var f: Node3D = game.spawn_foe("faker", spot(24, 34, 0.0))
	put(spot(24, 41))
	await wait(0.2)
	look_at(f.global_position + Vector3(0, 2.2, 0))
	await snap("fake_asleep", 0.5)
	f.wake()
	me.take("pistol")
	await wait(1.0)
	f.mode = 1
	f.left = 99.0
	put(f.global_position + Vector3(0.6, 0.2, 3.6))
	await wait(0.1)
	look_at(f.global_position + Vector3(0, 2.3, 0))
	await snap("fake_awake", 0.5)
	game.remove_foe(f)
	# down below, the shop, the map
	put(Vector3(0.6, -13.8, 5.3))
	await wait(0.2)
	look_at(Vector3(0.2, -12.6, 8.3))
	await snap("bunker", 1.4)
	game.hud.open_shop()
	await snap("shop", 0.5)
	game.hud.open_shop("Upgrade")
	await snap("upgrades", 0.5)
	game.hud.close_panel()
	await at(spot(-30, 30), spot(-60, 20, 1.5), 13.0)
	game.hud.atlas.found = {0: true, 2: true, 4: true, 5: true}
	for i in 40:
		game.hud.atlas.scrap[i * 2] = true
	game.do("mark", spot(70, 60, 0.0))
	game.hud.atlas.seen[s.uid] = [spot(-95, -40, 0.0), Time.get_ticks_msec() - 23000, "clockjaw"]
	game.hud.atlas.open()
	await snap("map", 0.6)
	game.hud.atlas.close()
	if want("boss_up") or want("boss_climb") or want("boss_leap") or want("boss_bulge") or want("boss_slam") or want("boss_dead") or want("trophy") or want("boss_far"):
		await _boss()
	if want("pal") or want("shoulders") or want("rock") or want("pause") or want("hidden") or want("book_secret") or want("book_swallower") or want("goldaxe") or want("map14"):
		await _friend()
	if want("bridge") or want("bridge_on") or want("bridge_ghost"):
		await _bridge()
	if Settings.arg("only").begins_with("death"):          # the scenes of how you died: six moments of each, on a sheet
		await _deaths()
	for g: String in ["pistol", "shotgun", "smg", "rifle", "harpoon", "axe"]:          # each gun in your hands, by day, and aimed
		if want("gun_" + g) or want("aim_" + g):
			game.my()["guns"] = ["pistol", "harpoon", "shotgun", "smg", "rifle"]
			await at(spot(60, 60), spot(60, 40, 2.0), 12.0)
			me.take(g)
			await snap("gun_" + g, 0.9)
			if g != "axe":
				Input.action_press("aim")
				await snap("aim_" + g, 0.8)
				Input.action_release("aim")
	# the creature book: some pages full, some not
	for k: String in ["clockjaw", "faker", "crawler", "bigfoot", "digger", "stag", "bonehowl", "searchlight", "longlegs"]:
		Profile.data["book"][k] = {"met": 2, "beat": 2 if k in ["faker", "crawler"] else 0, "down": 1 if k in ["clockjaw", "stag"] else 0, "escape": 3 if k in ["clockjaw", "bonehowl"] else 0, "gift": 1 if k == "bigfoot" else 0, "new": k == "longlegs"}
	for k: String in ["stranger", "clockjaw", "bigfoot", "stag", "copycat", "bonehowl", "longlegs", "worm", "faker", "searchlight", "crawler", "digger", "grey", "watcher", "zombie", "giant"]:
		if want("book_" + k):
			game.hud.book.open(k)
			await snap("book_" + k, 1.6)
	game.hud.book.close()
	game.hud.book_event("met", "grey")
	await snap("book_note", 0.6)
	Profile.data["book"] = {}
	# the buggy
	game.do("ride", 1)
	put(game.cars[1].global_position + Vector3(1.4, 0.2, 0))
	await wait(0.2)
	game.do("ride", 1)
	await snap("buggy", 1.0)
	game.do("leave")
	await wait(0.3)
	put(game.cars[2].global_position + Vector3(1.4, 0.2, 0))
	await wait(0.2)
	game.do("ride", 2)
	Input.action_press("forward")
	await snap("bike", 1.3)
	Input.action_release("forward")
	print("LAST")


const Swallower := preload("res://scripts/game/swallower.gd")

func _boss() -> void:
	var me: Node3D = game.me
	fresh()
	clear_foes()
	v_full()
	game.st["day"] = 10
	game.st["hour"] = 11.0
	put(spot(60, 60))
	var b: Node3D = game.bring_boss()
	game.hud._msgs.clear()
	b.global_position = spot(66, 50, 0.0)
	b.rising = false
	b._be(Swallower.WARN, 1.9)
	look_at(b.global_position)
	await snap("boss_bulge", 1.5)
	put(spot(2, 17))
	b.global_position = spot(23, 3, 0.0)
	b.yaw = PI * 0.5
	b._be(Swallower.LEAP)
	b.leaps = 9
	await until(func() -> bool: return b.prog > 56.0, 6.0)
	look_at(b.model.c[9])
	await snap("boss_leap", 0.02)
	put(spot(60, 60))
	b.leaps = 0
	b._be(Swallower.UNDER, 0.1)
	await until(func() -> bool: return b.mode == Swallower.REAR, 12.0)
	b._slam_t = 99.0
	b._shake_t = 99.0
	put(game.world.on_ground(b.global_position + b.model.fwd * 15.0 + b.model.fwd.cross(Vector3.UP) * 9.0) + Vector3(0, 0.1, 0))
	me.take("harpoon")
	await wait(0.3)
	look_at(b.global_position + Vector3(0, 9.5, 0))
	await snap("boss_up", 0.6)
	fresh()
	me.grip = {"uid": b.uid, "u": 5.0, "ang": 0.0, "t": 0.0, "slip": 0.0}
	me.take("axe")
	me._idle = 9.0
	b._shake_t = 99.0
	await snap("boss_climb", 1.3)
	me.let_go(9.0)
	await wait(1.6)
	put(game.world.on_ground(b.global_position + b.model.fwd.rotated(Vector3.UP, 0.8) * 12.0) + Vector3(0, 0.1, 0))
	fresh()
	b.left = 40.0
	b.shake = 0
	b._slam_t = 0.0
	await until(func() -> bool: return b.mode == Swallower.SLAM, 4.0)
	look_at(b.global_position + Vector3(0, 11, 0))
	await snap("boss_slam", 0.75)
	fresh()
	b._be(Swallower.DYING)
	b.stage = 2
	put(game.world.on_ground(b.global_position + b.model.fwd * 12.0 + b.model.fwd.cross(Vector3.UP) * 15.0) + Vector3(0, 0.1, 0))
	await until(func() -> bool: return b.mode == Swallower.DEAD, 9.0)
	look_at(b.model.c[3])
	await snap("boss_dead", 0.6)
	game.remove_foe(b)
	fresh()
	var hut := 0
	for id: int in game.builds:
		if game.builds[id]["kind"] == "hut":
			hut = id
	var hp := Vector3.ZERO
	for i in 3000:
		var q := Vector3(cos(i * 0.7), 0, sin(i * 0.7)) * (18.0 + i * 0.03)
		if hut == 0 and game.cant_build("hut", q, 0.0, -1) == "":
			q.y = game.hut_height("hut", q, 0.0)
			hut = game.add_build("hut", q, 0.0, -1)
	hp = game.builds[hut]["pos"]
	game.builds[hut]["head"] = true
	game._lists_dirty = true
	await at(spot(hp.x - 1.6, hp.z + 6.0), hp + Vector3(0, 2.5, 0), 16.0)
	await snap("trophy", 1.0)


func v_full() -> void:
	game.my()["guns"] = ["pistol", "harpoon", "shotgun"]


func _friend() -> void:
	var me: Node3D = game.me
	fresh()
	clear_foes()
	for k: String in preload("res://scripts/data/book.gd").ORDER + ["swallower"]:
		Profile.data["book"][k] = {"met": 2, "beat": 1, "down": 0, "escape": 2, "gift": 0, "new": false}
	game.my()["pal"] = 23
	await at(spot(60, 60), spot(60, 50, 1.5), 12.0)
	await wait(0.4)
	var p: Node3D = game.foes[int(game.my()["pal_uid"])]
	p.global_position = spot(60.8, 55.6)
	await wait(0.8)
	look_at(p.global_position + Vector3(0, 1.4, 0))
	await snap("pal", 0.5)
	if want("shoulders"):
		me.climb_pal()
		me.yaw = 0.6
		me.pitch = -0.12
		await snap("shoulders", 0.8)
		me._get_down()
		await wait(0.6)
	if want("rock"):
		me.take("pistol")
		put(spot(60, 60))
		p.mode = 0
		p.global_position = spot(62.2, 55.5)
		var c: Node3D = game.spawn_foe("bigfoot" if false else "crawler", spot(56, 43))
		await wait(0.1)
		look_at(spot(60, 50, 1.4))
		p.rock_t = 0.0
		await until(func() -> bool: return p.rock_t > 0.0, 4.0)
		await snap("rock", 0.22)
		game.remove_foe(c)
	if want("pause"):
		game.hud.open_pause()
		await get_tree().create_timer(0.4).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg(Settings.arg("shots") + "/pause.jpg", 0.88)
		print("SHOT pause")
		game.hud.close_panel()
	for k: String in ["secret", "swallower"]:
		if want("book_" + k):
			game.hud.book.open(k)
			await snap("book_" + k, 2.4)
			game.hud.book.close()
	var h: Vector3 = game.world.hidden
	await at(h + Vector3(3.5, 0.2, 7.5), h + Vector3(0, 0.7, 0), 18.2)
	await snap("hidden", 1.6)
	put(h + Vector3(0, 0.3, 2.0))
	await wait(0.3)
	look_at(h + Vector3(0, 0.75, 0))
	await wait(0.1)
	game.do("treasure")
	await snap("goldaxe", 1.0)
	Profile.data["book"] = {}


const Death := preload("res://scripts/game/death.gd")

## --only=death_clockjaw,death_crawler...  (death_all: every one of them). hour: DEATH_HOUR in shots.sh's environment.
func _deaths() -> void:
	var me: Node3D = game.me
	var by := {"clockjaw": "Clockjaw", "faker": "a fake tree", "swallower": "The Swallower"}
	for k: String in GD.BEASTS:
		by[k] = GD.BEASTS[k]["by"]
	for k: String in by:
		if not want("death_all") and not want("death_" + k):
			continue
		clear_foes()
		fresh()
		game.my()["pack"]["medikit"] = 0
		put(spot(60, 60))
		if GD.BEASTS.has(k) and GD.BEASTS[k].get("city", false):
			game.st["place"] = 1
			put(City.world(Vector2(3, 30) if k == "zombie" else City.SQUARE + Vector2(9, 0), 0.1))
		if GD.BEASTS.get(k, {}).get("cave", false):
			var caves: Node3D = game.world.caves
			put(caves.world(caves.caves[1]["spots"][0], 0.1) if not k in ["borer", "lurker"] else (caves.hall + Vector3(6, 0.1, 0) if k == "borer" else caves.landings[1]["boat"] + Vector3(-3, -1.0, 2)))
		game.st["hour"] = 23.0 if (GD.BEASTS.has(k) and GD.BEASTS[k]["night"]) else 13.0
		await wait(0.3)
		var sheet := Image.create(1600, 900, false, Image.FORMAT_RGB8)
		if k == "crawler":
			for i in 3:
				game.spawn_foe("crawler", spot(61.0 + i, 60))
		game.hurt_person(me, 999.0, me.global_position + Vector3(2.5, 0, 1.0), by[k])
		var d: Node3D = game.death
		for i in 6:
			var when: float = d.length() * [0.13, 0.33, 0.52, 0.7, 0.93, 0.0][i] if i < 5 else d.length() + 1.6
			while game.death != null and d.t < when:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var im := get_viewport().get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			im.resize(533, 300)
			sheet.blit_rect(im, Rect2i(0, 0, 533, 300), Vector2i(533 * (i % 3), 300 * (i / 3)))
		sheet.crop(1600, 600)
		sheet.save_jpg(Settings.arg("shots") + "/death_%s.jpg" % k, 0.88)
		print("SHOT death_%s fps=%d" % [k, Engine.get_frames_per_second()])
		if game.death:
			game.death.stop()
		game.hud.close_panel()
		game._over_t = 0.0
		game.st["over"] = false
	fresh()
	print("LAST")
	Settings.quit_game()
	await get_tree().create_timer(9.0).timeout


func _bridge() -> void:
	var me: Node3D = game.me
	var w: Node3D = game.world
	fresh()
	var best: Array = []
	for a in w.tree_pos.size():
		if not w.holds(a) or Vector2(w.tree_pos[a].x, w.tree_pos[a].z).length() > 120.0 or not game.on_tree(a).is_empty():
			continue
		for b: int in w.trees_near(w.tree_pos[a], 17.0):
			if b != a and w.holds(b) and game.on_tree(b).is_empty() and w.tree_pos[a].distance_to(w.tree_pos[b]) > 13.0 and (w.trees_near((w.tree_pos[a] + w.tree_pos[b]) * 0.5, 7.0) as Array).size() < 3:
				best = [a, b]
				break
		if not best.is_empty():
			break
	var d: Vector3 = w.tree_pos[best[1]] - w.tree_pos[best[0]]
	var y := atan2(d.x, d.z)
	for i in 2:
		game.add_build("ladder", w.tree_pos[best[i]], y + PI * 0.5, best[i])
		game.add_build("treehouse", w.tree_pos[best[i]], y + PI * 0.5, best[i])
	var a: int = game.house_on(best[0])
	var b: int = game.house_on(best[1])
	game.my()["pack"]["wood"] = 30
	put(Builds.world(game.builds[a], Vector3(0, GD.TREE_FLOOR + 0.1, -1.2)))
	game.st["hour"] = 12.0
	await wait(0.4)
	look_at(game.builds[b]["pos"] + Vector3(0, GD.TREE_FLOOR + 0.6, 0))
	var plan: Dictionary = game.plan_bridge(a, b)
	while str(plan["why"]).contains("in the way"):
		w.fell(plan["tree"], Vector3.ZERO)
		plan = game.plan_bridge(a, b)
	me.start_building("bridge")
	await snap("bridge_ghost", 0.8)
	await wait(0.05)
	await press("fire", 0.1)
	await wait(0.3)
	me.stop_building()
	me.take("pistol")
	var id := 0
	for k: int in game.builds:
		if game.builds[k]["kind"] == "bridge":
			id = k
	var l: PackedVector3Array = game.builds[id]["line"]
	put(l[1] + Vector3(0, 0.1, 0))
	await wait(0.3)
	look_at(l[l.size() - 1] + Vector3(0, 0.6, 0))
	await snap("bridge_on", 0.8)
	var mid := (l[0] + l[l.size() - 1]) * 0.5
	var side := d.cross(Vector3.UP).normalized()
	put(w.on_ground(mid + side * 13.0) + Vector3(0, 0.1, 0))
	await wait(0.3)
	look_at(mid)
	await snap("bridge", 0.8)


## Tree houses at different heights, Clockjaw looking into a low one, and a zip line.
func homes() -> void:
	var me: Node3D = game.me
	var v: Dictionary = game.my()
	var w: Node3D = game.world
	v["ups"]["pack"] = 2
	v["pack"]["wood"] = 80
	var list: Array = []
	for id: int in w.trees_near(Vector3(40, 0, 60), 70.0):
		if w.holds(id) and w.highest(id) >= 12.0 and game.on_tree(id).is_empty() and game.cant_build("bigtree", w.tree_pos[id], 0.6, id) == "" and list.all(func(o: int) -> bool: return w.tree_pos[o].distance_to(w.tree_pos[id]) > 16.0):
			list.append(id)
	var a: Vector3 = w.tree_pos[list[0]]
	game.add_build("ladder", a, 0.6, list[0])
	await at(w.on_ground(a + Vector3(sin(0.6), 0, cos(0.6)) * 5.6) + Vector3(0, 0.1, 0), a + Vector3(0, 4.0, 0), 11.0)
	me.start_building("treehouse")
	await wait(0.3)
	me.high = 4.1
	await snap("height", 0.8)
	me.stop_building()
	var low: int = game.add_build("treehouse", a, 0.6, list[0], {}, [], 3.6)
	var s: Node3D = game.spawn_foe("clockjaw", w.on_ground(a + Vector3(sin(0.6 + PI), 0, cos(0.6 + PI)) * 5.4))
	s.next_call = 999.0
	s.yaw = 0.6 + PI
	s.hut = low
	s.mode = 5
	s.left = 9.0
	await at(w.on_ground(a + Vector3(sin(2.4), 0, cos(2.4)) * 13.0) + Vector3(0, 0.1, 0), a + Vector3(0, 3.6, 0), 18.0)
	await wait(1.0)
	s.left = 9.0
	await snap("low", 0.6)
	put(Builds.place(game.builds[low], Vector3(0.9, 0.1, 1.0)))
	await wait(0.2)
	s.mode = 5
	s.left = 9.0
	look_at(s.model.head_at)
	await snap("low_face", 0.5)
	game.remove_foe(s)
	var b: Vector3 = w.tree_pos[list[1]]
	game.add_build("ladder", b, 0.6, list[1])
	var big: int = game.add_build("bigtree", b, 0.6, list[1], {}, [], 11.0)
	var eye: Vector3 = w.on_ground(b + Vector3(0, 0, 13.0))
	for i in 24:                               # from somewhere with nothing in front of it
		var q: Vector3 = w.on_ground(b + Vector3(0, 0, 13.0).rotated(Vector3.UP, i * TAU / 24.0))
		if range(1, 11).all(func(k: int) -> bool: return (w.trees_near(q.lerp(b, k * 0.08), 1.6) as Array).is_empty()):
			eye = q
			break
	await at(eye + Vector3(0, 0.1, 0), b + Vector3(0, 9.0, 0), 15.0)
	await snap("big", 0.8)
	await at(Builds.place(game.builds[big], Vector3(2.0, 0.1, 1.2)), Builds.place(game.builds[big], Vector3(-1.4, 0.9, -1.0)), 15.0)
	await snap("big_inside", 0.8)
	put(Builds.place(game.builds[big], Vector3(1.4, 0.1, -0.4)))
	me.start_building("zip")
	for i in 80:
		me.yaw = i * 0.31
		me.pitch = -0.2 - 0.03 * (i % 4)
		await wait(0.06)
		if me.build_why == "" and not me._spot.is_empty():
			await wait(0.5)
			if me.build_why == "":
				break
	await snap("zip_ghost", 0.3)
	await press("fire", 0.1)
	await wait(0.4)
	me.stop_building()
	me.take("pistol")
	var z := 0
	for id: int in game.builds:
		if game.builds[id]["kind"] == "zip":
			z = id
	if z == 0:
		print("no zip line: ", me.build_why, game.hud._note, v["pack"])
		return
	await wait(7.0)
	var l: PackedVector3Array = game.builds[z]["wire"]
	var mid: Vector3 = l[l.size() / 3]
	var side := (l[l.size() - 1] - l[0]).cross(Vector3.UP).normalized()
	await at(w.on_ground(l[l.size() - 1] + (l[l.size() - 1] - l[0]).normalized() * Vector3(4, 0, 4) + side * 3.0) + Vector3(0, 0.1, 0), mid, 15.0)
	await snap("zip_post", 0.8)
	put((game.builds[z]["ends"][0][1] as Vector3) + Vector3(0, 0.1, 0))
	await wait(0.3)
	look_at(l[l.size() - 1])
	await snap("zip", 0.6)
	me.start_zip(z, 0)
	await wait(1.1)
	await snap("zip_ride", 0.1)


func stranger() -> void:
	var me: Node3D = game.me
	var a := Vector3.ZERO
	for i in 900:
		var q := Vector3(cos(i * 0.7), 0, sin(i * 0.7)) * (30.0 + i * 0.1)
		if (game.world.trees_near(q + Vector3(0, 0, -8), 8.0) as Array).is_empty():
			a = q
			break
	put(spot(a.x, a.z))
	me.yaw = 0.0
	game.st["hour"] = 16.0
	var s: Node3D = game.spawn_foe("stranger", spot(a.x + 0.8, a.z - 13, 0.1))
	s.cry_t = -0.2
	me.pitch = 0.0
	await snap("stranger", 1.0)
	put(spot(a.x, a.z - 9.5))
	await until(func() -> bool: return int(game.my()["held"]) != 0, 9.0)
	await snap("jaws", 0.7)


func tracks() -> void:
	var me: Node3D = game.me
	var w: Node3D = game.world
	game.st["crash"] = {}
	for i in w.trucks.size():
		if w.trucks[i]["what"] == "crash":
			game.st["crash"][i] = {"s": 0, "day": 1}
	await wait(0.3)
	for e: Array in [["trail", 0, 14], ["trail_bike", 1, 20]]:
		var l: PackedVector3Array = w.trucks[e[1]]["trail"]
		await at(w.on_ground(l[e[2]]) + Vector3(0, 0.1, 0), l[e[2] + 12] + Vector3(0, 0.3, 0), 10.0)
		await snap(e[0], 1.6)
	var far: Array = w.trucks.filter(func(e: Dictionary) -> bool: return not (e["steps"] as PackedVector3Array).is_empty())
	var c: Dictionary = far[0]
	var st: PackedVector3Array = c["steps"]
	var pic := 0
	for t: Dictionary in w.trucks.filter(func(e: Dictionary) -> bool: return e["what"] == "crash").slice(0, 2):
		for turn: float in [0.5, 2.6]:
			var eye: Vector3 = w.on_ground(t["pos"] + Vector3(0, 0, 6.4).rotated(Vector3.UP, float(t["yaw"]) + turn))
			for k in 12:
				if (w.trees_near(eye.lerp(t["pos"], 0.3), 1.6) as Array).is_empty() and (w.trees_near(eye, 1.2) as Array).is_empty():
					break
				eye = w.on_ground(t["pos"] + Vector3(0, 0, 6.4).rotated(Vector3.UP, float(t["yaw"]) + turn + 0.12 * k))
			await at(eye + Vector3(0, 0.1, 0), t["pos"] + Vector3(0, 1.2, 0), 12.0)
			await snap("crash" + (str(pic) if pic > 0 else ""), 1.2)
			pic += 1
	await at(w.on_ground(c["pos"] + Vector3(0, 0, 19.0).rotated(Vector3.UP, float(c["yaw"]) + 2.0)) + Vector3(0, 0.1, 0), c["pos"] + Vector3(0, 4.0, 0), 13.0)
	await snap("smoke", 1.6)
	await at(w.on_ground(st[2]) + Vector3(0, 0.1, 0), st[12], 13.0)
	await snap("blood", 1.4)
	var f := Vector3(-sin(c["dyaw"]), 0, -cos(c["dyaw"]))
	await at(w.on_ground(c["driver"] + f * 2.6 + f.cross(Vector3.UP) * 0.8) + Vector3(0, 0.1, 0), c["driver"] + Vector3(0, 0.55, 0), 15.0)
	await snap("driver", 1.4)
	var e: Dictionary = w.trucks[0]
	await at(w.on_ground(e["pos"] + Vector3(2.6, 0, 5.4).rotated(Vector3.UP, e["yaw"])) + Vector3(0, 0.1, 0), e["pos"] + Vector3(0, 0.8, 0), 9.0)
	await snap("load", 1.4)
	var o := spot(-24, 34, 0.0)          # one of each, side by side
	var k := 0
	for n: String in ["boot", "copycat", "watcher", "bigfoot", "bonehowl", "stag", "crawler", "grey", "longlegs"]:
		for i in 3:
			game.prints.foot(n, w.on_ground(o + Vector3(-2.0 + 0.5 * k + (0.1 if i % 2 == 0 else -0.1), 0, -1.6 - 0.75 * i)), 0.0, i % 2 == 0, n)
		k += 1
	game.prints.foot("iron", w.on_ground(o + Vector3(-1.3, 0, -5.2)), 0.0, false, "clockjaw")
	game.prints.foot("root", w.on_ground(o + Vector3(1.0, 0, -6.2)), 0.0, true, "clockjaw")
	await at(o + Vector3(0, 0.1, 0), o + Vector3(0, 0, -3.2), 11.0)
	await snap("feet", 1.2)
	for n: String in ["bonehowl", "clockjaw"]:
		Profile.data["book"][n] = {"met": 2, "beat": 1, "down": 0, "escape": 1, "gift": 0, "new": false}
	game.hud.book.open("bonehowl")
	await snap("page", 0.6)
	game.hud.book.close()


## The big map with some trails, a zip line and tree houses on it.
func map_tracks() -> void:
	var w: Node3D = game.world
	for i in w.trucks.size():
		if w.trucks[i]["what"] == "crash" and i < 6:
			game.st["crash"][i] = {"s": 0, "day": 1}
	await wait(0.3)
	for i: int in [0, 1, 3, 4]:
		game.prints.seen[i] = {}
		for k in (w.trucks[i]["trail"] as PackedVector3Array).size() / 5 + 1:
			game.prints.seen[i][k] = true
	for i in 4:
		game.hud.atlas.found[i] = true
	put(w.on_ground(w.trucks[3]["trail"][8]) + Vector3(0, 0.1, 0))
	await wait(0.4)
	await snap("map_tracks_corner", 0.3)
	game.hud.atlas.open()
	await snap("map_tracks", 1.0)
	game.hud.atlas.close()


## The words on the screen: the first minute, the list of things to try, the menus.
func words() -> void:
	var me: Node3D = game.me
	var v: Dictionary = game.my()
	Profile.data["tried"] = {}
	Profile.data["book"] = {}
	Settings.show_help = true
	v["pack"] = {"wood": 0, "scrap": 0, "medikit": 1, "box": 1, "flare": 2}
	v["hp"] = 100.0
	await at(spot(0, 9), Vector3(0, 1.6, 40), 8.1)
	await snap("first", 1.5)
	Profile.data["tried"] = {"hut": true, "shop": true, "night": true}
	game.add_build("hut", spot(26, 32, 0.0), 0.0, -1)
	v["pack"] = {"wood": 9, "scrap": 6, "medikit": 1, "box": 1, "flare": 2}
	var car: Vector3 = game.cars[1].global_position
	await at(game.world.on_ground(car + Vector3(6, 0, 5)) + Vector3(0, 0.1, 0), car + Vector3(0, 0.6, 0), 10.0)
	await snap("try", 1.0)
	var s: Node3D = game.spawn_foe("clockjaw", spot(me.global_position.x - 40, me.global_position.z))
	s.wait = 999.0
	s.next_call = 999.0
	v["pack"]["wood"] = 40
	game.st["hour"] = 18.1
	await snap("asides", 0.8)
	game.remove_foe(s)
	game.hud.open_list()
	await snap("list", 0.6)
	game.hud.close_panel()
	game.hud.open_pause()
	get_tree().paused = false
	await snap("pause", 0.6)
	game.hud.close_panel()


func looks() -> void:
	var me: Node3D = game.me
	var v: Dictionary = game.my()
	var w: Node3D = game.world
	Profile.data["tried"] = {}
	v["pack"] = {"wood": 0, "scrap": 0, "medikit": 1, "box": 1, "flare": 2}
	v["hp"] = 100.0
	await at(spot(0, 9), Vector3(0, 1.6, 40), 8.1)
	await get_tree().create_timer(1.0).timeout
	for e: Array in game.hud.HELLO:
		game.hud.message(e[1], "warn")
	if want("hello"):                            # (snap() clears the messages)
		await get_tree().create_timer(0.4).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg(Settings.arg("shots") + "/hello.jpg", 0.88)
		print("SHOT hello")
	for i in w.trucks.size():
		if w.trucks[i]["what"] == "crash":
			game.st["crash"][i] = {"s": 0, "day": 1}
	await wait(0.4)
	for i in w.trucks.size():
		var c: Dictionary = w.trucks[i]
		if c["what"] == "crash" and c["lie"] == "side" and (c["steps"] as PackedVector3Array).is_empty():
			var f := Vector3(-sin(c["dyaw"]), 0, -cos(c["dyaw"]))
			await at(w.on_ground(c["driver"] + f.rotated(Vector3.UP, 0.7) * 4.2) + Vector3(0, 0.1, 0), c["driver"] + Vector3(0, 0.7, 0), 12.0)
			await snap("seat", 1.4)
			break
	v["pack"]["scrap"] = 24
	put(Vector3(0, -13.8, 5.4))
	game.st["lift"] = 1.0
	game.st["lift_to"] = 1
	await wait(0.5)
	game.hud.open_shop()
	await snap("shopping", 0.8)
	game.hud.close_panel()


## The old plane: fixing it, sitting in it, and the flight (fly01 ... at these seconds).
func plane_() -> void:
	var me: Node3D = game.me
	var v: Dictionary = game.my()
	var pl: Node3D = game.plane
	var s: Dictionary = game.st["plane"]
	game.st["hour"] = float(Settings.arg("hour", "10.5"))
	Profile.data["tried"]["shop"] = true
	v["pack"]["scrap"] = 22
	var side := func(p: Vector3) -> Vector3: return game.world.on_ground(pl.global_transform * p) + Vector3(0, 0.1, 0)
	await at(side.call(Vector3(-1.9, 0, -5.4)), pl.global_transform * Vector3(-1.0, 1.5, -1.4), game.st["hour"])
	await snap("air_first", 1.6)
	await at(side.call(Vector3(2.3, 0, -3.6)), pl.spot("patch", 0), game.st["hour"])
	await snap("air_hole")
	Input.action_press("use")
	await wait(0.9)
	await snap("air_hold", 0.0)
	Input.action_release("use")
	await at(side.call(Vector3(3.9, 0, -2.6)), pl.spot("engine", 1), game.st["hour"])
	await snap("air_engine")
	s["holes"] = [1, 1, 1, 1, 1]
	s["eng"] = [1, 1]
	v["pack"]["battery"] = 1
	await at(side.call(Vector3(-2.3, 0, -3.6)), pl.spot("battery", 0), game.st["hour"])
	await snap("air_battery")
	s["bat"] = 2
	await at(side.call(Vector3(-2.4, 0, 0.4)), pl.spot("door", 0), game.st["hour"])
	await snap("air_door")
	if want("air_map"):
		game.hud.atlas.open()
		await snap("air_map")
		game.hud.atlas.close()
	if want("air_shop"):                             # (every page the battery's on)
		game.hud.open_shop()
		await snap("air_shop")
		game.hud.open_chest(game.builds.keys()[0])
		await snap("air_chest")
		game.hud.open_list()
		await snap("air_list")
		game.hud.close_panel()
	game.do("board")
	await wait(0.3)
	await snap("air_seat")
	game.do("engines")
	await wait(3.0)
	await snap("air_warm")
	await until(func() -> bool: return int(s["mode"]) == 2, 20.0)
	for i in 30:
		var n := "fly%02d" % i
		if not want(n) and not want("fly"):
			continue
		while pl.t < i * 2.0 + 0.6 and int(s["mode"]) == 2:
			await get_tree().process_frame
		if int(s["mode"]) != 2:
			break
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg(Settings.arg("shots") + "/%s.jpg" % n, 0.88)
		print("SHOT %s t=%.1f %s fps=%d draws=%d tris=%dk" % [n, pl.t, pl._shot, Engine.get_frames_per_second(), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000])
	await until(func() -> bool: return int(s["mode"]) == 0, 60.0)
	if want("air_landed"):
		await wait(1.4)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg(Settings.arg("shots") + "/air_landed.jpg", 0.88)


## The dead city as you see it: zombies by day and by night, a roof with a hut, a survivor, the giant from beginning to end.
func city_() -> void:
	var me: Node3D = game.me
	var v: Dictionary = game.my()
	var city: Node3D = game.world.city
	var life: Node = game.life
	Profile.data["tried"] = {"hut": true, "shop": true, "plane": true}
	game.st["place"] = 1
	game.st["hour"] = 12.0
	game.st["plane"].merge({"holes": [1, 1, 1, 1, 1], "eng": [1, 1], "bat": 2}, true)
	v["guns"] = ["pistol", "shotgun", "rifle", "crossbow", "flamer"]
	v["ammo"] = {"pistol": 60, "shotgun": 30, "rifle": 300, "crossbow": 20, "flamer": 480}
	v["pack"] = {"wood": 40, "scrap": 60, "medikit": 2, "box": 1, "flare": 4, "battery": 0, "fuel": 2}
	var g: Node3D = game.spawn_foe("giant", City.world(City.SQUARE))
	g.mode = 0
	var z := func(at_: Vector2, mode: int) -> Node3D:
		var f: Node3D = game.spawn_foe("zombie", City.world(Vector2(city.nearest_free(at_))))
		f.prey = me
		if mode == 3:
			f._be(3)
		return f
	var look := func(p: Vector2, y: float, to: Vector2, y2: float) -> void:
		put(City.world(p, y))
		await wait(0.1)
		look_at(City.world(to, y2))
	await look.call(Vector2(5, 60), 0.1, Vector2(-1, 20), 3.0)
	await snap("city_arrive", 1.2)
	me.take("rifle")
	await look.call(Vector2(2, 30), 0.1, Vector2(1, 18), 1.4)
	for i in 6:
		z.call(Vector2(-2.5 + i * 1.3, 20.0 - 2.2 * (i % 3)), 3)
	await wait(1.6)
	await snap("city_zombies", 0.3)
	fresh()
	me.take("flamer")
	await wait(0.5)
	Input.action_press("fire")
	await wait(0.7)
	await snap("city_flames", 0.0)
	Input.action_release("fire")
	await wait(1.2)
	await snap("city_burning", 0.0)
	clear_foes()
	fresh()
	var first: Dictionary = city.houses.filter(func(h: Dictionary) -> bool: return h.get("first", false))[0]
	var m: Vector2 = (first["lo"] + first["hi"]) * 0.5
	var hut: int = game.add_build("hut", City.world(m, first["h"]), 0.4, -1)
	await look.call(m + Vector2(4.6, 5.0), float(first["h"]) + 0.1, m, float(first["h"]) + 1.2)
	me.take("crossbow")
	await snap("city_hut", 1.0)
	me.start_building("rbridge")
	await wait(0.3)
	await snap("city_build", 0.3)
	me.stop_building()
	game.st["hour"] = 22.5
	for i in 9:
		z.call(m + Vector2(-10.0 + i * 0.9, 1.0 + 1.3 * (i % 4)), 3)
	await look.call(Vector2(first["lo"].x + 0.4, m.y + 2.0), float(first["h"]) + 0.1, Vector2(first["lo"].x - 4.0, m.y + 1.0), 0.6)
	me.light_on = true
	await wait(1.5)
	await snap("city_night", 0.3)
	clear_foes()
	me.light_on = false
	game.st["hour"] = 13.0
	var t: Dictionary = city.traders[0]
	var h: Dictionary = city.houses[t["house"]]
	var o: Vector2 = city.out_of(h["ladder"])
	await look.call(City.local(t["pos"]) + o * 2.7, float(h["loft"]) + 0.1, City.local(t["pos"]), float(h["loft"]) + 1.4)
	me.take("pistol")
	await snap("city_trader", 1.0)
	game.hud.open_trader(0)
	await snap("city_trade", 0.4)
	game.hud.close_panel()
	await look.call(City.local(city.lost[1]["pos"]) + Vector2(1.9, 1.2), 0.1, City.local(city.lost[1]["pos"]), 1.3)
	await snap("city_help", 1.0)
	game.hud.atlas.met[0] = true
	game.hud.atlas.open()
	await snap("city_map", 0.5)
	game.hud.atlas.close()
	g = game.spawn_foe("giant", City.world(City.SQUARE))
	g.mode = 0
	await look.call(City.SQUARE + Vector2(12.5, 9.0), 0.1, City.SQUARE, 2.6)
	await snap("city_asleep", 1.2)
	game.st["city"]["ring"] = [1, 1, 1, 1, 1, 1]
	g.trap()
	await look.call(City.SQUARE + Vector2(21.0, 9.0), 0.1, City.SQUARE, 4.0)
	await wait(1.0)
	await snap("city_ring", 0.4)
	life.blow()
	await wait(0.35)
	await snap("city_blast", 0.0)
	await wait(4.0)
	fresh()
	me.take("rifle")
	await look.call(City.local(g.global_position) + Vector2(10.0, 7.0), 0.1, City.local(g.global_position), 4.4)
	g.set_physics_process(false)
	await snap("city_fight", 0.5)
	g.take_hit(99999.0, me.global_position, 1)
	fresh()
	me.take("flamer")
	await wait(1.6)
	await look.call(City.local(g.global_position) + Vector2(8.6, 1.5), 0.1, City.local(g.global_position), 1.2)
	Input.action_press("fire")
	await wait(0.6)
	await snap("city_down", 0.0)
	await until(func() -> bool: return g.mode == 7, 6.0)
	Input.action_release("fire")
	await until(func() -> bool: return life.clean(), 9.0)
	for e: Array in [["city_end1", 2.5], ["city_end2", 6.4], ["city_end3", 8.6], ["city_end4", 12.6], ["city_end5", 17.0]]:
		while life.since_clean() < float(e[1]):
			await get_tree().process_frame
		await snap(e[0], 0.0)
	await until(func() -> bool: return not life.scene(), 6.0)
	await look.call(m + Vector2(4.6, 5.0), float(first["h"]) + 0.1, Vector2(-20, 0), 6.0)
	await snap("city_clean", 1.4)
