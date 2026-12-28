extends "res://tests/base.gd"
## How smoothly each picture setting runs (a window, no V-sync), with a picture of each: tests/perf.sh <folder>

func measure(n: String) -> void:
	await get_tree().create_timer(0.9).timeout
	var t0 := Time.get_ticks_usec()
	var worst := 0.0
	var last := t0
	for i in 70:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		worst = maxf(worst, (now - last) / 1000.0)
		last = now
	var ms := (last - t0) / 70000.0
	var rid := get_tree().root.get_viewport_rid()
	var gpu := 0.0
	var cpu := 0.0
	var code := 0.0
	for i in 12:
		await get_tree().process_frame
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(rid) / 12.0
		cpu += (RenderingServer.viewport_get_measured_render_time_cpu(rid) + RenderingServer.get_frame_setup_time_cpu()) / 12.0
		code += (Performance.get_monitor(Performance.TIME_PROCESS) + Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)) * 1000.0 / 12.0
	await RenderingServer.frame_post_draw
	if Settings.has_arg("shots"):
		get_viewport().get_texture().get_image().save_jpg(Settings.arg("shots") + "/perf_%s.jpg" % n.replace(" ", "_"), 0.86)
	print("PERF %-14s %5.1f ms a frame = %3.0f a second, slowest %5.1f ms, graphics chip %4.1f, drawing code %4.1f, game code %4.1f, %4d draws, %dk triangles, drawn at %d%%" % [n, ms, 1000.0 / ms, worst, gpu, cpu, code, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000, int(get_tree().root.scaling_3d_scale * 100.0)])


const Beasts := preload("res://scripts/game/beast_model.gd")
var _cast: Array = []

func _process(delta: float) -> void:
	for c: Array in _cast:                   # (moving, as they would)
		c[0].show_at(c[1], c[2], {"run": true, "wind": true, "still_under": false}, delta)


func w_at(x: float, z: float, a: float, far: float) -> Vector3:
	return spot(x - sin(a) * far, z - cos(a) * far, 0.1)


func run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	RenderingServer.viewport_set_measure_render_time(get_tree().root.get_viewport_rid(), true)
	var me: Node3D = game.me
	put(spot(-24, 34))
	me.yaw = 1.9
	me.pitch = 0.04
	var s: Node3D = game.spawn_foe("clockjaw", spot(-44, 30, 0.0))
	s.wait = 999.0
	s.next_call = 999.0
	print("PERF window %s" % str(get_tree().root.size))
	if Settings.has_arg("parts"):                # Ultra by day, with one part at a time switched off
		Settings.set_quality(2)
		Settings.apply_picture()
		game.st["hour"] = 11.0
		var w: Node3D = game.world
		var e: Environment = w.env
		var root: Window = get_tree().root
		await measure("everything on")
		for part: String in ["ssil", "ssr", "ssao", "fog", "glow", "msaa", "smaa", "shadow", "splits", "far shadow", "sky", "plants", "near trees", "screen", "ground"]:
			match part:
				"ssil": e.ssil_enabled = false
				"ssr": e.ssr_enabled = false
				"ssao": e.ssao_enabled = false
				"fog": e.volumetric_fog_enabled = false
				"glow": e.glow_enabled = false
				"msaa": root.msaa_3d = Viewport.MSAA_DISABLED
				"smaa": root.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
				"shadow": w.sun.shadow_enabled = false
				"splits": w.sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
				"far shadow": w.sun.directional_shadow_max_distance = 50.0
				"sky": e.background_mode = Environment.BG_COLOR
				"plants": for c: Vector2i in w._plants: for mi: Node3D in w._plants[c]: mi.visible = false
				"near trees": for n: Node in w.get_children(): if n is MultiMeshInstance3D and (n as MultiMeshInstance3D).visibility_range_end == 60.0: (n as Node3D).visible = false
				"screen": game.hud.post.visible = false
				"ground": for n: Node in w.get_children(): if n is MeshInstance3D and (n as MeshInstance3D).material_override is ShaderMaterial: (n as Node3D).visible = false
			await measure("no " + part)
			Settings.apply_picture()
			e.glow_enabled = true
			w.sun.shadow_enabled = true
			e.background_mode = Environment.BG_SKY
			game.hud.post.visible = true
			for n: Node in w.get_children():
				if n is MultiMeshInstance3D or n is MeshInstance3D:
					(n as Node3D).visible = true
			if part == "plants":
				for c: Vector2i in w._plants:
					for mi: Node3D in w._plants[c]:
						mi.visible = true
		print("LAST")
		return
	if Settings.has_arg("city"):                 # the dead city: down the avenue with a dozen zombies, and over the roofs
		const City := preload("res://scripts/game/city.gd")
		game.remove_foe(s)
		game.st["place"] = 1
		for q in 3:
			Settings.set_quality(q)
			Settings.apply_picture()
			game.st["hour"] = 11.0
			put(City.world(Vector2(3, 58), 0.1))
			me.yaw = 0.0
			await measure(["low", "high", "ultra"][q] + " avenue")
			for i in 12:
				var m: Node3D = Beasts.new()
				game.add_child(m)
				m.setup(["zombie", "zombie2", "zombie3"][i % 3], game.world.ground)
				_cast.append([m, City.world(Vector2(-3.5 + 1.2 * (i % 6), 50.0 - 2.5 * (i / 6))), PI])
			await measure(["low", "high", "ultra"][q] + " zombies")
			for c: Array in _cast:
				c[0].queue_free()
			_cast.clear()
			var top: Dictionary = game.world.city.houses.filter(func(h: Dictionary) -> bool: return h["kind"] == "roof" and h["h"] > 16.0)[0]
			put(City.world((top["lo"] + top["hi"]) * 0.5, float(top["h"]) + 0.1))
			await measure(["low", "high", "ultra"][q] + " roof")
			game.st["hour"] = 23.0
			await measure(["low", "high", "ultra"][q] + " roof at night")
		print("LAST")
		return
	if Settings.has_arg("caves"):                # down in the caves: a small one, the cart, the lake, and the machine in the crystal hall
		game.remove_foe(s)
		var c: Node3D = game.world.caves
		me.light_on = true
		for q in 3:
			Settings.set_quality(q)
			Settings.apply_picture()
			var n: String = ["low", "high", "ultra"][q]
			put(c.world(c.caves[0]["spots"][0] - Vector2(5, 0), 0.1))
			me.yaw = -PI * 0.5
			await measure(n + " cave")
			put(c.world(Vector2(36, 152), 0.1))
			await measure(n + " station")
			put(c.world(Vector2(254, 175), 0.1))
			me.yaw = -PI * 0.35
			await measure(n + " lake")
			put(c.hall + Vector3(15, 0.1, 0))
			me.yaw = PI * 0.5
			var b: Node3D = game.deep.bring("borer", c.local(c.hall) - Vector2(3, 0))
			b._be(2, 99.0)
			await measure(n + " machine")
			game.remove_foe(b)
		print("LAST")
		return
	if Settings.has_arg("monsters"):             # what a dozen creatures right in front of you cost, on each setting
		game.remove_foe(s)
		for q in 3:
			Settings.set_quality(q)
			Settings.apply_picture()
			game.st["hour"] = 11.0
			await measure(["low", "high", "ultra"][q] + " nobody")
			var n := 0
			for k: String in ["stranger", "copycat", "watcher", "bonehowl", "grey", "crawler", "crawler", "crawler", "stag", "digger", "bigfoot", "longlegs"]:
				var a := 1.9 - 0.62 + 0.112 * n
				var m: Node3D = Beasts.new()
				game.add_child(m)
				m.setup(k, game.world.ground)
				_cast.append([m, w_at(-24, 34, a, 6.0 + 2.6 * (n % 3)), a + PI])
				n += 1
			await measure(["low", "high", "ultra"][q] + " monsters")
			for c: Array in _cast:
				c[0].queue_free()
			_cast.clear()
			await measure(["low", "high", "ultra"][q] + " nobody again")
			put(spot(-24, 34))
			me.yaw = 1.9
		print("LAST")
		return
	for q in 3:
		Settings.set_quality(q)
		Settings.apply_picture()
		game.st["hour"] = 11.0
		await measure(["low", "high", "ultra"][q] + " day")
		game.st["hour"] = 23.5
		me.light_on = true
		await measure(["low", "high", "ultra"][q] + " night")
		me.light_on = false
	print("LAST")
