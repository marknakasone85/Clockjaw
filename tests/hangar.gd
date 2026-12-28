extends Node3D
## Pictures of the old plane and its airstrip, broken and mended: tests/hangar.sh <folder> [names]

const World := preload("res://scripts/game/world.gd")
const Airfield := preload("res://scripts/game/airfield.gd")
const Model := preload("res://scripts/game/plane_model.gd")

var world: World
var cam: Camera3D
var plane: Model
var hour := 11.0


func want(n: String) -> bool:
	return Settings.arg("only") == "" or n in Settings.arg("only").split(",")


func snap(n: String, from: Vector3, to: Vector3, h := 11.0) -> void:
	if not want(n):
		return
	hour = h
	cam.global_position = from
	cam.look_at(to)
	for i in 14:
		world.grow(cam.global_position, 12)
		await get_tree().process_frame
	await get_tree().create_timer(0.35).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(Settings.arg("shots") + "/%s.jpg" % n, 0.9)
	print("SHOT %s tris=%dk" % [n, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000])


func _process(delta: float) -> void:
	if world and cam:
		world.show_time(hour, false, delta)


func _ready() -> void:
	world = World.new()
	add_child(world)
	world.build(int(Settings.arg("seed", "7")))
	cam = Camera3D.new()
	cam.fov = 60.0
	cam.far = 420.0
	add_child(cam)
	cam.current = true
	plane = Model.new()
	add_child(plane)
	var s: Dictionary = world.strip
	plane.position = s["plane"]
	plane.rotation = Vector3(0, s["yaw"], 0.04)
	var broken := {"holes": [0, 0, 0, 0, 0], "eng": [0, 0], "bat": 0}
	var good := {"holes": [1, 1, 1, 1, 1], "eng": [1, 1], "bat": 2}
	var at := func(p: Vector3) -> Vector3: return plane.global_transform * p
	var strip := func(x: float, y: float, up: float) -> Vector3:
		var q := Airfield.at(s, x, y * float(s["side"]))
		return Vector3(q.x, world.ground(q.x, q.y) + up, q.y)
	plane.show_state(broken, [0.0, 0.0], false, 0.1)
	await snap("broken_left", at.call(Vector3(-6.5, 2.4, -7.0)), at.call(Vector3(-0.2, 1.5, -0.6)))
	await snap("broken_right", at.call(Vector3(6.0, 1.9, -7.5)), at.call(Vector3(0.4, 1.5, -0.8)))
	await snap("engine", at.call(Vector3(-4.3, 1.6, -3.4)), at.call(Vector3(-2.25, 2.0, -1.5)))
	await snap("hole", at.call(Vector3(2.3, 1.6, -3.5)), at.call(Vector3(0.6, 1.3, -3.0)))
	await snap("name_left", at.call(Vector3(-2.6, 1.65, -4.2)), at.call(Vector3(-0.5, 1.4, -3.2)))
	await snap("name_right", at.call(Vector3(2.6, 1.65, -4.2)), at.call(Vector3(0.5, 1.4, -3.2)))
	await snap("tail", at.call(Vector3(-4.6, 1.7, 5.0)), at.call(Vector3(0, 1.8, 2.6)))
	await snap("field", strip.call(-10.0, -13.0, 3.4), strip.call(24.0, 6.0, 1.5))
	await snap("shed", strip.call(18.0, 9.0, 1.7), strip.call(21.0, 26.0, 1.8))
	await snap("shed_close", strip.call(18.0, 17.5, 1.7), strip.call(20.5, 26.0, 2.1))
	await snap("drums", strip.call(33.0, 17.0, 1.7), strip.call(29.0, 28.0, 1.0))
	await snap("runway", strip.call(2.0, 0.0, 1.7), strip.call(80.0, 0.0, 1.0))
	await snap("evening", strip.call(26.0, -12.0, 1.7), strip.call(18.0, 9.0, 2.0), 18.9)
	await snap("night", strip.call(12.0, 12.0, 1.7), strip.call(21.0, 27.0, 1.5), 22.0)
	plane.rotation.z = 0.0
	plane.show_state(good, [0.0, 0.0], false, 0.1)
	await snap("fixed_left", at.call(Vector3(-6.5, 2.4, -7.0)), at.call(Vector3(-0.2, 1.5, -0.6)))
	await snap("fixed_right", at.call(Vector3(6.0, 1.9, -7.5)), at.call(Vector3(0.4, 1.5, -0.8)))
	await snap("patches", at.call(Vector3(2.9, 1.7, 1.5)), at.call(Vector3(0.6, 1.2, -0.4)))
	await snap("battery", at.call(Vector3(-2.2, 1.6, -3.7)), at.call(Vector3(-0.6, 1.3, -2.8)))
	for i in 60:
		plane.show_state(good, [1.0, 1.0], true, 0.06)
	await snap("running", at.call(Vector3(-5.5, 1.7, -7.5)), at.call(Vector3(0, 1.8, -0.6)))
	await snap("cockpit", at.call(Vector3(-0.36, 1.88, -1.42)), at.call(Vector3(-0.1, 1.72, -5.0)))
	await snap("back_seat", at.call(Vector3(0.36, 1.88, -0.3)), at.call(Vector3(-0.3, 1.7, -4.0)))
	await snap("window", at.call(Vector3(-0.36, 1.88, -0.3)), at.call(Vector3(-5.0, 1.6, -2.0)))
	var last: Dictionary = world.trucks[-1]
	if last.has("strip"):
		var l: PackedVector3Array = last["trail"]
		var way := (l[10] - l[0]).normalized()
		await snap("sign", l[0] - way * 3.0 + Vector3(0, 1.7, 0), l[9] + Vector3(0, 1.4, 0))
	print("LAST")
	Settings.quit_game()
