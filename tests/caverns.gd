extends Node3D
## Pictures of the caves, without a game: tests/caverns.sh <folder> [names].

const World := preload("res://scripts/game/world.gd")
const Caves := preload("res://scripts/game/caves.gd")
const Deep := preload("res://scripts/game/deep_model.gd")
var world: World
var cam: Camera3D
var torch: SpotLight3D
var under := true
var hour := 13.0


func want(n: String) -> bool:
	return Settings.arg("only") == "" or n in Settings.arg("only").split(",")


func snap(n: String, from: Vector3, to: Vector3, light := true, secs := 0.5) -> void:
	if not want(n):
		return
	under = Caves.here(from)
	world.caves.visible = under
	cam.global_position = from
	cam.look_at(to)
	torch.visible = light
	for i in 90 if n == "first" else 6:
		await get_tree().process_frame
	await get_tree().create_timer(secs).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(Settings.arg("shots") + "/%s.jpg" % n, 0.9)
	print("SHOT %s fps=%d draws=%d tris=%dk" % [n, Engine.get_frames_per_second(), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000])


## One of the cave's creatures, posed: at (local), how far off the camera is, how high it looks and stands.
func pose(n: String, kind: String, st: Dictionary, at: Vector2, away: Vector3, look := 1.0, walk := 0.0, secs := 1.2) -> void:
	if not want(n):
		return
	var c: Caves = world.caves
	c.visible = true
	under = true
	var m := Deep.new()
	add_child(m)
	m.roof = func(x: float, z: float) -> float: return c.ceiling_at(Caves.local(Vector3(x, 0, z)))
	m.setup(kind, world.ground)
	var pos := c.world(at)
	if kind in ["hanger", "bats"]:
		pos.y = c.ceiling_at(at) if not st.get("run", false) else pos.y + 1.7
	elif kind == "lurker":
		pos.y = Caves.WATER + float(st.get("up", -0.2))
	cam.global_position = pos + away
	cam.look_at(pos + Vector3(0, look, 0))
	torch.visible = not st.has("dark")
	var yaw := atan2(-away.x, -away.z) + float(st.get("turn", 0.35))
	var f := Vector3(-sin(yaw), 0, -cos(yaw))
	var secs_ := 0.0
	while secs_ < secs:
		await get_tree().process_frame
		var d := minf(get_process_delta_time(), 0.05)
		secs_ += d
		var s := st.duplicate()
		s["look_at"] = cam.global_position
		if s.has("swing"):
			s["swing"] = secs_ > secs - 0.27
		var q := pos - f * walk * (secs - secs_)
		if kind in ["miner", "stoneman", "borer"]:
			q.y = world.ground(q.x, q.z)
		m.show_at(q, yaw, s, d)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(Settings.arg("shots") + "/%s.jpg" % n, 0.9)
	print("SHOT %s fps=%d" % [n, Engine.get_frames_per_second()])
	m.queue_free()


func _process(delta: float) -> void:
	if world and cam:
		world.dark = 1.0 if under else 0.0
		world.show_time(hour, under, delta * 4.0)
		world.caves.look.tick(delta, cam.global_position, World.daylight(hour), hour)
		if not under:
			world.grow(cam.global_position, 10)


func eye(p: Vector2, up := 1.65) -> Vector3:
	return world.caves.world(p, up)


func _ready() -> void:
	world = World.new()
	add_child(world)
	world.build(int(Settings.arg("seed", "7")))
	cam = Camera3D.new()
	cam.fov = 75.0
	cam.far = 420.0
	add_child(cam)
	cam.current = true
	torch = SpotLight3D.new()
	torch.light_color = Color(1.0, 0.95, 0.84)
	torch.light_energy = 6.5
	torch.spot_range = 42.0
	torch.spot_angle = 25.0
	torch.spot_attenuation = 1.0
	torch.light_volumetric_fog_energy = 1.7
	torch.shadow_enabled = true
	torch.position = Vector3(0.22, -0.16, -0.1)
	cam.add_child(torch)
	var fill := OmniLight3D.new()                   # (what bounces back off the rock: player.gd has it too)
	fill.light_color = Color(1.0, 0.93, 0.8)
	fill.light_energy = 0.55
	fill.omni_range = 11.0
	fill.omni_attenuation = 1.4
	fill.light_specular = 0.0
	torch.add_child(fill)
	var c: Caves = world.caves
	for i in 3:
		var e: Dictionary = c.caves[i]
		var s: Array = e["spots"]
		await snap("in%d" % i, eye(e["e"]), eye(e["e"] + Vector2(10, 0), 1.2))
		await snap("room%d" % i, eye(s[0] + Vector2(-5, 0)), eye(s[0] + Vector2(6, 2), 1.4))
		await snap("dark%d" % i, eye(s[0] + Vector2(-5, 2)), eye(s[0] + Vector2(6, -2), 1.8), false)
		await snap("side%d" % i, eye(s[1]), eye(s[0], 1.0))
	for i in 4:
		var e: Dictionary = c.caves[i]
		var out := Vector3(-sin(e["yaw"]), 0, -cos(e["yaw"]))
		var from: Vector3 = e["door"] + out * (9.0 if i < 3 else 13.0) + out.cross(Vector3.UP) * 3.0
		await snap("mouth%d" % i, world.on_ground(from) + Vector3(0, 1.65, 0), e["door"] + Vector3(0, 1.3, 0), false)
		await snap("near%d" % i, world.on_ground(e["door"] + out * 3.6) + Vector3(0, 1.65, 0), e["door"] - out * 4.0 + Vector3(0, 1.0, 0), false)
	await snap("station", eye(Vector2(34, 151)), eye(Vector2(52, 158), 1.4))
	await snap("rail", c.rail[34] + Vector3(0, 1.9, 0), c.rail[46] + Vector3(0, 1.0, 0))
	await snap("pit", c.rail[172] + Vector3(0, 1.9, 0), c.rail[190] + Vector3(0, -2.0, 0))
	await snap("pit_low", eye(Vector2(203, 131)), eye(Vector2(188, 138), 5.0))
	await snap("dock", eye(Vector2(252, 176)), eye(Vector2(288, 152), 1.0))
	await snap("lake", Vector3(c.island.x - 16, c.WATER + 1.6, c.island.z + 8), c.island + Vector3(0, 1.0, 0))
	await snap("lake_dark", Vector3(c.island.x - 16, c.WATER + 1.6, c.island.z + 8), c.island + Vector3(0, 1.0, 0), false)
	await snap("hall", eye(Vector2(262, 98)), eye(Vector2(236, 100), 3.0))
	await snap("hall_dark", eye(Vector2(262, 98)), eye(Vector2(236, 100), 3.0), false)
	await snap("cage", eye(Vector2(216, 91)), eye(Vector2(204, 87), 1.4))
	var room: Vector2 = c.caves[1]["spots"][0]
	var hall := Caves.local(c.hall)
	await pose("b_hanger", "hanger", {}, room, Vector3(1.6, -2.6, 2.4), -1.0, 1.0)
	await pose("b_hanger2", "hanger", {"wind": true, "drop": 1.4, "angry": true}, room, Vector3(0.6, -4.2, 1.9), -2.6)
	await pose("b_miner", "miner", {}, room, Vector3(1.2, 1.5, 2.4), 1.1, 0.8)
	await pose("b_miner2", "miner", {"run": true}, room, Vector3(0.8, 1.6, 2.8), 1.2, 4.0)
	await pose("b_miner3", "miner", {}, room, Vector3(0.7, 1.7, 0.9), 1.6)
	await pose("b_stone", "stoneman", {}, room, Vector3(1.6, 1.6, 3.4), 1.2, 0.6)
	await pose("b_stone2", "stoneman", {"rise": 0.0}, room, Vector3(1.2, 1.6, 2.6), 0.5)
	await pose("b_stone3", "stoneman", {"wind": true}, room, Vector3(1.2, 1.5, 3.4), 1.4)
	await pose("b_bats", "bats", {"stir": 0.6}, room, Vector3(1.6, -2.2, 2.0), -0.3)
	await pose("b_bats2", "bats", {"run": true}, room, Vector3(1.6, 0.4, 3.2), 0.0)
	await pose("b_lurker", "lurker", {"up": 0.1, "gape": 1.0, "pitch": 0.3}, Vector2(272, 158), Vector3(1.8, 1.6, 4.4), 0.4, 4.0)
	await pose("b_lurker2", "lurker", {"up": -0.75, "turn": 1.4}, Vector2(274, 158), Vector3(1.4, 2.6, 6.0), 0.0, 3.0)
	await pose("b_borer", "borer", {"awake": 1.0, "spin": 1.0}, hall, Vector3(5.0, 2.2, 8.5), 1.8, 1.5, 2.0)
	await pose("b_borer2", "borer", {"awake": 1.0, "spin": 0.3, "gape": 1.0, "rage": 1.0, "turn": 0.1}, hall, Vector3(2.0, 1.7, 7.4), 2.0, 0.0, 2.0)
	await pose("b_borer3", "borer", {"awake": 1.0, "open": 1.0, "turn": 2.7}, hall, Vector3(3.0, 2.0, 7.4), 1.9, 0.0, 2.0)
	await pose("b_borer4", "borer", {"awake": 0.0}, hall, Vector3(5.5, 2.2, 8.0), 1.6, 0.0, 1.0)
	print("LAST")
	Settings.quit_game()
