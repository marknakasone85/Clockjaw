extends "res://tests/base.gd"
## Upgrades, noise boxes, flares and the map.

func buy(k: String) -> void:
	game.do("upgrade", k)
	await wait(0.1)


func run() -> void:
	var me: Node3D = game.me
	var v: Dictionary = game.my()
	check("you start with a noise box and two flares", v["pack"]["box"] == 1 and v["pack"]["flare"] == 2, v["pack"])
	put(Vector3(0, -13.8, 5.6))
	await wait(0.3)
	v["pack"]["scrap"] = 10
	await buy("axe")
	check("scrap upgrades the axe", v["ups"].get("axe", 0) == 1 and v["pack"]["scrap"] == 2, [v["ups"], v["pack"]["scrap"]])
	await buy("axe")
	check("not without enough scrap", v["ups"]["axe"] == 1)
	v["pack"]["scrap"] = 150
	await buy("rope")
	check("no harpoon, no harpoon upgrade", not v["ups"].has("rope"))
	for k: String in ["axe", "torch", "boots", "boots", "vest", "vest", "pack", "mag", "silencer"]:
		v["pack"]["scrap"] = 150
		await buy(k)
	check("everything else goes up", v["ups"] == {"axe": 2, "torch": 1, "boots": 2, "vest": 2, "pack": 1, "mag": 1, "silencer": 1}, v["ups"])
	v["pack"]["scrap"] = 150
	await buy("axe")
	check("and stops at the best", v["ups"]["axe"] == 2 and v["pack"]["scrap"] == 150)
	check("a bigger backpack holds more", game.pack_max(me.id, "wood") == 60, game.pack_max(me.id, "wood"))
	check("bigger magazines", game.mag_size(me.id, "pistol") == 17, game.mag_size(me.id, "pistol"))
	game.hurt_person(me, 50.0, Vector3.ZERO, "a test")
	check("the vest takes some of a hit", absf(v["hp"] - 69.0) < 0.5, v["hp"])
	v["hp"] = 100.0
	# the axe
	var tree := -1
	for id: int in game.world.trees_near(Vector3(0, 0, 30), 40.0):
		if game.world.tree_kind[id] < 4 and game.world.trees_near(game.world.tree_pos[id], 3.0).size() == 1 and game.world.tree_pos[id].length() > 15.0:
			tree = id
			break
	var at: Vector3 = game.world.tree_pos[tree]
	put(spot(at.x, at.z + 1.7))
	await wait(0.4)
	look_at(at + Vector3(0, 1.3, 0))
	me.take("axe")
	await wait(0.3)
	Input.action_press("fire")
	var t: float = await until(func() -> bool: return game.world.cut.has(tree), 4.0)
	Input.action_release("fire")
	check("two chops and the tree's down", t >= 0.0 and t < 1.6, "%.1f s" % t)
	# noise
	var s: Node3D = game.spawn_foe("clockjaw", spot(80, 60, 0.0))
	s.next_call = 999.0
	s.next_voice = 999.0
	s.wait = 999.0
	game.noise("run", spot(80, 82), me.id)
	check("soft boots: it doesn't hear you run 22 m away", s.mode == Clockjaw.WANDER, s.mode)
	game.noise("gun", spot(80, 125), me.id)
	check("silencers: nor a shot 65 m away", s.mode == Clockjaw.WANDER, s.mode)
	# the noise box: it goes there and not to you
	put(spot(80, 90))
	await wait(0.4)
	me.yaw = PI * 0.5
	me.pitch = 0.35
	await wait(0.1)
	game.noise("chop", me.global_position, me.id)
	check("a chop brings it", s.mode != Clockjaw.WANDER, s.mode)
	await press("box")
	Input.action_press("crouch")
	check("G throws the box", v["pack"]["box"] == 0, v["pack"])
	t = await until(func() -> bool: return game.things.size() == 1, 5.0)
	check("it lands", t >= 0.0, game.things)
	var box: Vector3 = game.things[0]["pos"]
	check("on the ground, away from you", box.distance_to(me.global_position) > 6.0 and absf(box.y - game.world.ground(box.x, box.z)) < 1.0, [box, me.global_position])
	t = await until(func() -> bool: return Vector2(s.global_position.x - box.x, s.global_position.z - box.z).length() < 5.0, 16.0)
	check("Clockjaw goes to the box", t >= 0.0, [s.global_position, box])
	check("and not to you", v["hp"] == 100.0, v["hp"])
	Input.action_release("crouch")
	t = await until(func() -> bool: return game.things.is_empty(), 20.0)
	check("then it runs down", t >= 0.0)
	await press("flare")
	t = await until(func() -> bool: return game.things.size() == 1, 5.0)
	check("N throws a flare, and it lights things up", t >= 0.0 and game.flare_lit(game.things[0]["pos"] + Vector3(4, 1, 0)))
	# the map
	put(spot(100, 100))
	await press("map")
	check("M unfolds the map", game.hud.atlas.big and me.busy)
	game.hud.atlas.set_anchors_preset(Control.PRESET_TOP_LEFT)          # (a test has no window for it to fill)
	game.hud.atlas.size = Vector2(1600, 900)
	var r: Rect2 = game.hud.atlas._sheet()
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	e.position = r.position + r.size * Vector2(0.75, 0.25)
	game.hud.atlas._gui_input(e)
	check("a click puts a mark there", (v["mark"] as Vector3).distance_to(Vector3(GD.EDGE * 0.5, v["mark"].y, -GD.EDGE * 0.5)) < 1.0, v["mark"])
	check("in square G2 or so", game.hud.atlas.square(v["mark"]) in ["G2", "G3", "F2", "F3"], game.hud.atlas.square(v["mark"]))
	e.button_index = MOUSE_BUTTON_RIGHT
	game.hud.atlas._gui_input(e)
	check("a right click takes it away", v["mark"] == Vector3.ZERO)
	await press("map")
	check("M folds it up", not game.hud.atlas.big and not me.busy)
	game.hud.atlas.seen.clear()
	s.global_position = spot(100, 70, 0.0)
	put(spot(100, 100))
	await wait(0.2)
	me.yaw = 0.0
	me.pitch = 0.2
	await wait(1.0)
	var saw: bool = game.hud.atlas.seen.has(s.uid)
	me.yaw = PI
	game.hud.atlas.seen.clear()
	await wait(1.0)
	check("Clockjaw is on the map only when you've seen it", not game.hud.atlas.seen.has(s.uid), saw)
