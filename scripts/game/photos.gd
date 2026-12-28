extends Node
## Taking pictures: everything on your own computer. take() makes one of what you see (without the writing on the screen), works out
## what's in it, tells the host, and keeps it in a folder (the last 40): the board in the bunker shows the newest ones.

const MOST := 40
const WIDE := 640
const HIGH := 400

var game: Node
var last: ImageTexture            # the newest one, for the screen
var last_says := ""
var shown := 0.0                  # how long it's still on the screen
var white := 0.0                  # the flash, on your own eyes
var _busy := false
var _flash: OmniLight3D


func folder() -> String:
	return "user://photos_%s" % str(Settings.arg("profile", "player")).validate_filename()


func start(g: Node) -> void:
	game = g
	name = "Photos"
	_flash = OmniLight3D.new()
	_flash.light_color = Color(0.95, 0.97, 1.0)
	_flash.omni_range = 34.0
	_flash.omni_attenuation = 0.9
	_flash.light_energy = 0.0
	add_child(_flash)


func _process(delta: float) -> void:
	shown = maxf(0.0, shown - delta)
	white = maxf(0.0, white - delta * 3.0)
	_flash.light_energy = maxf(0.0, _flash.light_energy - delta * 60.0) if not _busy else _flash.light_energy


## What's in the picture: [[what, how far, what it's doing], ...], nearest first.
func in_view() -> Array:
	var cam: Camera3D = game.me.cam
	var from := cam.global_position
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	var out: Array = []
	var see := func(at: Vector3, room := 1.4) -> bool:
		if cam.is_position_behind(at) or not cam.is_position_in_frustum(at):
			return false
		var r := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, at, 1))
		return r.is_empty() or (r["position"] as Vector3).distance_to(at) < room
	for f: Node3D in game.foes.values():
		if not f.visible and f.kind in ["zombie", "lurker"] or f.kind == "pal":
			continue
		var tall: float = {"clockjaw": 11.0, "searchlight": 9.2, "swallower": 6.0, "giant": 6.0, "hanger": -0.7, "bats": 0.0, "lurker": 0.3, "borer": 2.0, "longlegs": 4.0}.get(f.kind, float(f.height) * 0.7)
		var far := from.distance_to(f.global_position)
		if far > (140.0 if tall > 5.0 else 55.0):
			continue
		if see.call(f.global_position + Vector3(0, tall, 0), 2.2) or see.call(f.global_position + Vector3(0, tall * 0.55, 0), 2.2):
			out.append([f.kind, far, f.mode])
	if from.distance_to(game.world.myst.strange) < 14.0 and see.call(game.world.myst.strange):
		out.append(["strange", from.distance_to(game.world.myst.strange), 0])
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[1] < b[1])
	return out.slice(0, 12)


func take() -> void:
	if _busy:
		return
	_busy = true
	var what := in_view()
	var dim: bool = game.is_night() or game.me.deep()
	Sfx.play3d("snap", game.me.cam.global_position, 2.0)
	if DisplayServer.get_name() == "headless":
		_busy = false
		game.do("photo", what)
		return
	_flash.global_position = game.me.cam.global_position + Vector3(0, 0.25, 0)
	_flash.light_energy = 14.0 if dim else 2.5
	game.hud.visible = false
	for l: Node in game.hud.get_children():
		if l is CanvasLayer:
			(l as CanvasLayer).visible = false
	game.me._hand.visible = false
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	if not is_inside_tree():
		return
	var im := get_viewport().get_texture().get_image()
	game.hud.visible = true
	for l: Node in game.hud.get_children():
		if l is CanvasLayer:
			(l as CanvasLayer).visible = true
	var s := im.get_size()
	var w := mini(s.x, int(s.y * 1.6))
	im = im.get_region(Rect2i((s.x - w) / 2, (s.y - int(w / 1.6)) / 2, w, int(w / 1.6)))
	im.convert(Image.FORMAT_RGB8)
	im.resize(WIDE, HIGH, Image.INTERPOLATE_LANCZOS)
	white = 1.0
	last = ImageTexture.create_from_image(im)
	var names: PackedStringArray = []
	for e: Array in what:
		var n: String = "The red drawing" if e[0] == "strange" else game.GD.creature_name(e[0])
		if not n in names:
			names.append(n)
	last_says = (", ".join(names.slice(0, 3)) if not names.is_empty() else "Nobody there...") + "   day %d, %02d:%02d" % [game.st["day"], int(game.st["hour"]), int(fmod(game.st["hour"], 1.0) * 60.0)]
	shown = 4.5
	_busy = false
	game.do("photo", what)
	DirAccess.make_dir_recursive_absolute(folder())
	im.save_jpg("%s/%d.jpg" % [folder(), int(Time.get_unix_time_from_system())], 0.88)
	var all := files()
	while all.size() > MOST:
		DirAccess.remove_absolute(all.pop_front())


## The ones you've kept, oldest first.
func files() -> Array:
	var out: Array = []
	if not DirAccess.dir_exists_absolute(folder()):
		return out
	for f in DirAccess.get_files_at(folder()):
		if f.ends_with(".jpg"):
			out.append("%s/%s" % [folder(), f])
	out.sort()
	return out
