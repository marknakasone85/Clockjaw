extends Node3D
## Pictures of the forest on its own, without a game: godot --path . res://tests/look.tscn -- --shots=/folder [--only=a,b]

const World := preload("res://scripts/game/world.gd")
const ClockjawModel := preload("res://scripts/game/clockjaw_model.gd")
var world: World
var cam: Camera3D
var clockjaw: ClockjawModel
var hour := 12.0
var pose := {}
var spos := Vector3(6, 0, -34)
var syaw := PI
var move := Vector3.ZERO
var torch: SpotLight3D


func _ready() -> void:
	Net.cfg["seed"] = int(Settings.arg("seed", "7"))
	var t0 := Time.get_ticks_msec()
	world = World.new()
	add_child(world)
	world.build(Net.cfg["seed"])
	print("BUILD %d ms, trees %d, scrap %d, places %d, cars %d" % [Time.get_ticks_msec() - t0, world.tree_pos.size(), world.scrap_spots.size(), world.places.size(), world.car_spots.size()])
	cam = Camera3D.new()
	cam.fov = 78.0
	cam.near = 0.05
	cam.far = 400.0
	add_child(cam)
	cam.current = true
	torch = SpotLight3D.new()
	torch.light_energy = 6.0
	torch.spot_range = 34.0
	torch.spot_angle = 25.0
	torch.light_volumetric_fog_energy = 2.0
	torch.shadow_enabled = true
	torch.visible = false
	torch.position = Vector3(0.2, -0.15, 0)
	cam.add_child(torch)
	clockjaw = ClockjawModel.new()
	clockjaw.ground = world.ground
	add_child(clockjaw)
	_run()


func _process(delta: float) -> void:
	world.show_time(hour, cam.position.y < -4.0, delta)
	world.bunker.show_state(0.0, delta, cam.position, null)
	world.grow(cam.position, 6)
	spos += move * delta
	spos.y = world.ground(spos.x, spos.z)
	clockjaw.show_at(spos, syaw, pose, delta)


func at(x: float, z: float, up := 1.65) -> Vector3:
	return Vector3(x, world.ground(x, z) + up, z)


func snap(n: String, from: Vector3, to: Vector3, h: float, settle := 0.9) -> void:
	var o := Settings.arg("only")
	if o != "" and not n in o.split(","):
		return
	cam.position = from
	cam.look_at(to)
	hour = h
	await get_tree().create_timer(settle).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(Settings.arg("shots") + "/%s.jpg" % n, 0.88)
	print("SHOT %s fps=%d draws=%d tris=%dk" % [n, Engine.get_frames_per_second(), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000])


func _run() -> void:
	spos = Vector3(200, 0, 200)
	await get_tree().create_timer(0.5).timeout
	await snap("start", at(2, 14), Vector3(0, 1.6, 0), 12.0, 3.0)
	await snap("forest", at(-22, -18), at(-60, -40, 2.5), 11.0)
	await snap("track", at(30, 24), at(80, 30, 1.0), 10.0)
	await snap("dusk", at(-22, -18), at(-60, -10, 2.5), 19.0)
	for p: Dictionary in world.places:
		if p["name"] in ["Old Camp", "Broken Cabin", "Radio Mast", "Wrecked Car"]:
			var q: Vector2 = p["pos"]
			await snap(p["kind"], at(q.x + p["r"] + 1.0, q.y + 4.0, 1.9), at(q.x, q.y, 0.8), 12.0)
	spos = Vector3(6, 0, -30)
	syaw = PI
	await snap("clockjaw", at(0, 0.0 + 14.0), at(6, -30, 7.0), 12.0)
	spos = Vector3(6, 0, -24)
	await snap("clockjaw_close", at(4, -8, 1.7), at(6, -24, 8.5), 13.0)
	pose = {"call": true}
	await snap("clockjaw_head", at(6, -13, 10.0), at(6, -24, 11.8), 13.0)
	await snap("clockjaw_mouth", at(5.2, -18.2, 10.6), at(6, -24, 11.6), 13.0, 1.5)
	pose = {}
	await snap("clockjaw_face", at(5.0, -18.0, 12.0), at(6, -24, 11.9), 13.0, 1.5)
	await snap("clockjaw_side", at(17, -23, 7.0), at(6, -24, 7.4), 13.0)
	await snap("clockjaw_back", at(9, -36, 9.0), at(6, -24, 8.0), 13.0)
	await snap("clockjaw_chest", at(5.0, -18.5, 7.4), at(6, -24, 8.3), 13.0)
	await snap("clockjaw_dusk", at(0, 12), at(6, -24, 6.0), 19.4)
	torch.visible = true
	await snap("night", at(-22, -18), at(-40, -24, 1.0), 0.0)
	await snap("clockjaw_night", at(3.5, -8, 1.7), at(6, -24, 8.0), 0.0, 1.2)
	pose = {"call": true}
	await snap("clockjaw_torch", at(4.0, -13, 1.7), at(6, -24, 9.0), 0.0, 1.2)
	pose = {"crawl": true}
	spos = Vector3(6, 0, -40)
	move = Vector3(0, 0, 7.0)
	await snap("crawl_night", at(4.5, -8, 1.6), at(6, -20, 2.0), 0.0, 3.4)
	torch.visible = false
	spos = Vector3(6, 0, -42)
	await snap("crawl", at(12.0, -14, 1.8), at(6, -20, 2.4), 12.0, 3.1)
	move = Vector3.ZERO
	await snap("bunker", Vector3(-1.2, -12.35, 3.4), Vector3(0.4, -12.7, 8.4), 12.0)
	print("LAST")
	Settings.quit_game()
