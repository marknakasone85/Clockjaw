extends Node3D
## Every creature, posed in the forest, six to a sheet: tests/zoo.sh <folder> [sheet numbers, like 0,1]

const World := preload("res://scripts/game/world.gd")
const Beast := preload("res://scripts/game/beast_model.gd")
const SearchlightModel := preload("res://scripts/game/searchlight_model.gd")
## [kind, pose, how far the camera is, how high it looks, hour, how fast it walks, camera height]
const POSES := [
	["copycat", {}, 2.6, 1.2, 12.0, 0.0, 1.5], ["copycat", {"run": true, "swing": true}, 3.2, 1.2, 12.0, 4.0, 1.4], ["watcher", {}, 3.6, 1.5, 12.0, 0.0, 1.5],
	["bonehowl", {}, 4.4, 1.8, 12.0, 0.0, 1.6], ["bonehowl", {"run": true}, 5.0, 1.8, 12.0, 6.0, 1.4], ["bigfoot", {}, 4.4, 1.5, 12.0, 1.0, 1.6],
	["bigfoot", {"wind": true, "special": true}, 4.6, 1.8, 12.0, 0.0, 1.6], ["grey", {"run": false, "special": true}, 2.4, 0.9, 12.0, 0.0, 1.3], ["crawler", {"run": true}, 2.6, 0.5, 12.0, 4.0, 1.1],
	["digger", {"still_under": true, "wind": true}, 3.6, 0.4, 12.0, 0.0, 1.6], ["digger", {"still_under": false}, 4.4, 1.2, 12.0, 0.0, 1.6], ["stag", {}, 6.5, 2.2, 12.0, 0.0, 1.7],
	["stag", {"special": true, "run": true}, 7.5, 1.8, 12.0, 12.0, 1.6], ["longlegs", {}, 13.0, 4.0, 12.0, 0.0, 1.7], ["longlegs", {"swing": true}, 13.0, 3.6, 19.2, 3.0, 1.7],
	["worm", {}, 11.0, 2.2, 12.0, 0.0, 1.7], ["worm", {"special": true}, 10.0, 2.2, 12.0, 0.0, 1.7], ["searchlight", {}, 19.0, 8.0, 0.5, 0.0, 1.7],
	["swallower", {"what": "neck"}, 24.0, 8.5, 12.0, 0.0, 1.7], ["swallower", {"what": "leap", "s": 44.0}, 40.0, 13.0, 12.0, 0.0, 1.7], ["swallower", {"what": "neck", "slam": 0.4}, 24.0, 9.0, 12.0, 0.0, 1.7],
	["swallower", {"what": "neck", "head": true}, 9.0, 14.0, 12.0, 0.0, 17.5], ["swallower", {"what": "neck", "fallen": 1.0}, 24.0, 4.0, 12.0, 0.0, 6.0], ["swallower", {"what": "warn", "out": 0.9}, 9.0, 1.0, 12.0, 0.0, 1.7],
	["stranger", {"special": true}, 14.0, 1.1, 12.0, 0.0, 1.6], ["stranger", {}, 1.7, 1.45, 12.0, 0.0, 1.6], ["stranger", {"wind": true}, 1.3, 1.5, 12.0, 0.0, 1.6],
	["stranger", {"wind": true, "run": true}, 2.4, 1.2, 12.0, 4.0, 1.4], ["stranger", {"wind": true, "run": true, "swing": true}, 1.5, 1.4, 0.5, 1.0, 1.5], ["copycat", {}, 1.2, 1.55, 12.0, 0.0, 1.6],
	["watcher", {}, 1.5, 2.15, 12.0, 0.0, 2.1], ["bonehowl", {}, 2.2, 2.3, 12.0, 0.0, 2.2], ["crawler", {}, 1.7, 0.55, 12.0, 0.0, 0.9],
	["grey", {}, 1.3, 1.1, 12.0, 0.0, 1.2], ["stag", {}, 3.6, 2.9, 12.0, 0.0, 2.6], ["bigfoot", {}, 1.9, 2.0, 12.0, 0.0, 2.0],
	["zombie", {"speed": 0.8}, 2.6, 1.0, 13.0, 0.7, 1.5], ["zombie2", {"run": true, "speed": 2.0}, 2.4, 1.1, 13.0, 1.4, 1.5],
	["zombie3", {}, 1.25, 1.5, 13.0, 0.0, 1.62], ["zombie", {}, 1.0, 1.42, 13.0, 0.0, 1.5],
	["giant", {"speed": 2.0}, 13.5, 4.4, 13.0, 2.0, 4.2], ["giant", {"sit": true}, 11.0, 2.6, 13.0, 0.0, 3.4],
	["searchlight", {}, 16.0, 5.6, 12.0, 0.0, 2.6], ["searchlight", {}, 6.0, 8.6, 12.0, 0.0, 7.6], ["searchlight", {"crawl": true}, 13.0, 3.4, 12.0, 6.0, 1.7],
	["searchlight", {"crawl": true, "call": true}, 9.0, 4.4, 19.4, 0.0, 1.6], ["searchlight", {"shut": true}, 7.0, 8.4, 12.0, 0.0, 6.8], ["searchlight", {"turn": 1.5}, 15.0, 5.4, 21.0, 0.0, 1.7]]
var world: World
var cam: Camera3D
var hour := 12.0


func _ready() -> void:
	Net.cfg["seed"] = 7
	world = World.new()
	add_child(world)
	world.build(7, false)
	cam = Camera3D.new()
	cam.fov = 62.0
	cam.far = 400.0
	add_child(cam)
	cam.current = true
	_run()


func _process(delta: float) -> void:
	world.show_time(hour, false, delta)
	world.grow(cam.position, 4)


func _run() -> void:
	var sheet := Image.create(1600, 1350, false, Image.FORMAT_RGB8)
	var only := Settings.arg("only")
	for i in POSES.size():
		if only != "" and not str(i / 6) in only.split(","):
			continue
		var p: Array = POSES[i]
		var at := Vector3(6, 0, -14) if p[0] != "worm" else Vector3(8, 0, -8)
		at.y = world.ground(at.x, at.z)
		var m: Node3D
		if p[0] == "searchlight":
			m = SearchlightModel.new()
		elif p[0] == "swallower":
			m = preload("res://scripts/game/swallower_model.gd").new()
		else:
			m = Beast.new()
		m.set("ground", world.ground)
		add_child(m)
		if m is Beast:
			m.setup(p[0], world.ground)
		elif p[0] == "swallower":
			m.setup(world.ground)
			at = Vector3(16, 0, -34)
			at.y = world.ground(at.x, at.z)
		hour = p[4]
		var away := Vector3(0.34, 0, 0.94) * float(p[2])
		cam.position = at + away + Vector3(0, float(p[6]), 0)
		cam.look_at(at + Vector3(0, p[3], 0))
		var yaw := atan2(-away.x, -away.z) + 0.35
		var f := Vector3(-sin(yaw), 0, -cos(yaw))
		for k in 50:
			await get_tree().process_frame
			var q := at - f * float(p[5]) * (49 - k) / 60.0
			q.y = world.ground(q.x, q.z)
			var st: Dictionary = p[1].duplicate()
			if st.has("swing"):
				st["swing"] = k == 39
			if p[0] == "swallower":
				var full := {"what": "neck", "hole": at, "yaw": yaw + (0.9 if not st.has("head") else 2.6), "s": 0.0, "out": 1.0, "slam": 0.0, "aim": at + Vector3(8, 0, 8), "shake": 0, "fallen": 0.0, "stage": 1, "speed": 0.0}
				full.merge(st, true)
				m.show_at(full, 1.0 / 60.0)
			elif m is Beast:
				m.show_at(q, yaw, st, 1.0 / 60.0)
			else:
				m.dark = st.has("shut")
				m.show_at(q, yaw + float(st.get("turn", 0.0)), st, 1.0 / 60.0)
		await RenderingServer.frame_post_draw
		var im := get_viewport().get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		im.resize(800, 450)
		sheet.blit_rect(im, Rect2i(0, 0, 800, 450), Vector2i(800 * (i % 2), 450 * ((i % 6) / 2)))
		m.queue_free()
		if i % 6 == 5 or i == POSES.size() - 1:
			sheet.save_jpg(Settings.arg("shots") + "/zoo%d.jpg" % (i / 6), 0.88)
			print("SHOT zoo%d" % (i / 6))
	print("LAST")
	Settings.quit_game()
