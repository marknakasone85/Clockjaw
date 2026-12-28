extends Node3D
## Pictures of the dead city, without a game: tests/streets.sh <folder> [names]. --clean=1: after the fire.

const World := preload("res://scripts/game/world.gd")
const City := preload("res://scripts/game/city.gd")
var world: World
var cam: Camera3D
var hour := 13.0
var up := 0.0


func want(n: String) -> bool:
	return Settings.arg("only") == "" or n in Settings.arg("only").split(",")


func snap(n: String, from: Vector2, y: float, to: Vector2, y2: float, h := 13.0, air := 0.0) -> void:
	if not want(n):
		return
	hour = h
	up = air
	cam.global_position = City.world(from, y)
	cam.look_at(City.world(to, y2))
	for i in 5:
		await get_tree().process_frame
	await get_tree().create_timer(0.3).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(Settings.arg("shots") + "/%s.jpg" % n, 0.9)
	print("SHOT %s fps=%d draws=%d tris=%dk" % [n, Engine.get_frames_per_second(), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000])


func _process(delta: float) -> void:
	if world and cam:
		world.murk = 1.0
		world.clean = float(Settings.arg("clean", "0"))
		world.aloft = up
		world.show_time(hour, false, delta)


func _ready() -> void:
	world = World.new()
	add_child(world)
	world.build(int(Settings.arg("seed", "7")))
	world.city.visible = true
	cam = Camera3D.new()
	cam.fov = 70.0
	cam.far = 700.0
	add_child(cam)
	cam.current = true
	var c: City = world.city
	var first: Dictionary = c.houses.filter(func(h: Dictionary) -> bool: return h.get("first", false))[0]
	var fm: Vector2 = (first["lo"] + first["hi"]) * 0.5
	await snap("avenue", Vector2(3, 74), 1.7, Vector2(0, 0), 5.0)
	await snap("first", Vector2(-4, fm.y + 5), 1.7, fm, 4.0)
	await snap("roof", fm + Vector2(4, 5), float(first["h"]) + 1.7, Vector2(-20, -20), 6.0)
	await snap("side", Vector2(53, 60), 1.7, Vector2(53, 0), 4.0)
	await snap("cross", Vector2(-56, 26), 1.7, Vector2(-90, 0), 7.0)
	await snap("square", Vector2(-13, -34), 1.7, City.SQUARE, 1.0)
	var shop: Dictionary = c.houses.filter(func(h: Dictionary) -> bool: return h["front"] != "")[0]
	var o: Vector2 = c.out_of(shop["front"])
	await snap("shop", c.middle(shop, shop["front"]) + o * 6.0 + o.orthogonal() * 2.0, 1.7, c.middle(shop, shop["front"]) - o * 3.0, 1.4)
	var l: Dictionary = c.houses.filter(func(h: Dictionary) -> bool: return h["loft"] > 0.0)[0]
	var lo: Vector2 = c.out_of(l["ladder"])
	await snap("loft", c.middle(l, l["ladder"]) - lo * 0.6, float(l["loft"]) + 1.7, (l["lo"] + l["hi"]) * 0.5 - lo * 3.0, float(l["loft"]) + 1.0)
	await snap("loft_out", c.middle(l, l["ladder"]) + lo * 13.0, 1.7, c.middle(l, l["ladder"]), float(l["loft"]) * 0.7)
	var ruin: Dictionary = c.houses.filter(func(h: Dictionary) -> bool: return h["kind"] == "ruin")[0]
	var rm: Vector2 = (ruin["lo"] + ruin["hi"]) * 0.5
	await snap("ruin", rm, 1.7, rm + Vector2(9, 6), 6.0)
	await snap("above", Vector2(60, 120), 62.0, Vector2(-10, 0), 0.0, 13.0, 1.0)
	await snap("evening", Vector2(-4, 40), 1.7, Vector2(0, -40), 6.0, 19.0)
	await snap("night", Vector2(-3, 44), 1.7, l["lo"], 7.0, 23.0)
	print("LAST")
	Settings.quit_game()
