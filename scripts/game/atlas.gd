extends Control
## The map: a paper one you unfold with M (the whole forest, everything marked, click to put a mark on it for everybody),
## and a small round one in the corner. Clockjaw is only on it where somebody last SAW it, with how long ago.

const GD := preload("res://scripts/data/game_data.gd")
const V := preload("res://scripts/data/vehicles.gd")
const Ui := preload("res://scripts/game/ui.gd")
const City := preload("res://scripts/game/city.gd")
const Caves := preload("res://scripts/game/caves.gd")
const Mysteries := preload("res://scripts/game/mysteries.gd")
const PAPER := 1024
const INK := Color(0.2, 0.14, 0.09)
const CORNER := 104.0             # half the small map's width
const CORNER_SEES := 62.0         # metres from the middle of the small map to its edge

var game: Node
var big := false
var met := {}                     # survivors in the city you've talked to: 0 to 2 -> true
var walked := {}                  # bits of the caves (4 m squares) you've seen: those are on their map
var _there := -1                  # which map is on the paper now (see _zone)
var _dots_cave := false
var goal: Variant = null
var found := {}                   # places you've been to: index -> true
var scrap := {}                   # heaps of scrap you've seen: index -> true
var seen := {}                    # creature uid -> [where, when (ms), kind]: last seen, only by your own eyes
var _paper: SubViewport
var _font: Font
var _look_t := 0.0
var _t := 0.0
var _cut := -1
var _dots: ArrayMesh
var _dots_at := Vector2.ZERO
var _dots_cut := -1


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = ThemeDB.fallback_font
	_paper = SubViewport.new()
	_paper.size = Vector2i(PAPER, PAPER)
	_paper.disable_3d = true
	_paper.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_paper)
	var sheet := Control.new()
	sheet.size = Vector2(PAPER, PAPER)
	sheet.draw.connect(_draw_paper.bind(sheet))
	_paper.add_child(sheet)
	_print_paper()


func _city() -> bool:
	return _zone() == 1


## Which map you're on: 0 the forest, 1 the city, 2 to 5 a cave.
func _zone() -> int:
	return zone(game.me.global_position) if game.me != null else 0


func zone(p: Vector3) -> int:
	return 1 if City.here(p) else (2 + maxi(0, game.world.caves.cave_at(p)) if Caves.here(p) else 0)


## The middle of the map you're on, and how far it goes from there.
func _mid() -> Vector3:
	var z := _zone()
	if z >= 2:
		var c: Dictionary = game.world.caves.caves[z - 2]
		var m: Vector2 = (c["lo"] + c["hi"]) * 0.5
		return Vector3(m.x + Caves.ORIGIN.x, 0, m.y + Caves.ORIGIN.z)
	return City.ORIGIN if z == 1 else Vector3.ZERO


func _reach() -> float:
	return [GD.EDGE, 126.0, 36.0, 36.0, 36.0, 168.0][_zone()]


func _print_paper() -> void:
	_there = _zone()
	_cut = game.world.cut.size()
	(_paper.get_child(0) as Control).queue_redraw()
	_paper.render_target_update_mode = SubViewport.UPDATE_ONCE


## The part of the map that hardly changes: hills, trees, the track. Drawn once (and again after some chopping).
func _draw_paper(on: Control) -> void:
	if _there == 1:
		_draw_streets(on)
		return
	if _there >= 2:
		_draw_tunnels(on)
		return
	var k := PAPER / (GD.EDGE * 2.0)
	on.draw_rect(Rect2(0, 0, PAPER, PAPER), Color(0.78, 0.7, 0.53))
	var r := RandomNumberGenerator.new()
	r.seed = 5
	var cells := 74
	var s := float(PAPER) / cells
	for i in cells:                              # higher ground is darker, with a light side and a dark side
		for j in cells:
			var x := (i + 0.5) * s / k - GD.EDGE
			var z := (j + 0.5) * s / k - GD.EDGE
			var h: float = game.world.ground(x, z)
			var n: Vector3 = game.world.slope(x, z)
			var c := Color(0.62, 0.62, 0.4).lerp(Color(0.5, 0.44, 0.29), clampf(h / 9.0 + 0.35, 0.0, 1.0))
			c = c.lightened(clampf((-n.x - n.z) * 0.9, 0.0, 0.25)) if n.x + n.z < 0.0 else c.darkened(clampf((n.x + n.z) * 0.9, 0.0, 0.25))
			on.draw_rect(Rect2(i * s, j * s, s + 0.6, s + 0.6), Color(c, 0.62))
	for i in 22:                                 # old stains
		on.draw_circle(Vector2(r.randf(), r.randf()) * PAPER, r.randf_range(14.0, 70.0), Color(0.45, 0.33, 0.18, 0.05))
	for road: Array in game.world.roads:
		var a: Vector2 = ((road[0] as Vector2) + Vector2.ONE * GD.EDGE) * k
		var b: Vector2 = ((road[1] as Vector2) + Vector2.ONE * GD.EDGE) * k
		on.draw_line(a, b, Color(0.36, 0.25, 0.14), 11.0, true)
		on.draw_circle(b, 5.5, Color(0.36, 0.25, 0.14))
	for road: Array in game.world.roads:
		var a: Vector2 = ((road[0] as Vector2) + Vector2.ONE * GD.EDGE) * k
		var b: Vector2 = ((road[1] as Vector2) + Vector2.ONE * GD.EDGE) * k
		on.draw_line(a, b, Color(0.86, 0.75, 0.53), 6.5, true)
		on.draw_circle(b, 3.2, Color(0.86, 0.75, 0.53))
	for id in game.world.tree_pos.size():
		if game.world.cut.has(id):
			continue
		var t: Vector3 = game.world.tree_pos[id]
		var q := Vector2(t.x + GD.EDGE, t.z + GD.EDGE) * k
		var h: float = 7.5 * float(game.world.tree_size[id]) * (0.65 if game.world.tree_kind[id] == 4 else 1.0)
		var c := Color(0.19, 0.27, 0.14).lerp(Color(0.3, 0.36, 0.18), fmod(id * 0.377, 1.0))
		if game.world.tree_kind[id] == 5:
			c = Color(0.36, 0.29, 0.2)
		on.draw_colored_polygon(PackedVector2Array([q + Vector2(0, -h), q + Vector2(h * 0.42, h * 0.3), q + Vector2(-h * 0.42, h * 0.3)]), c)


## The city's map: an old street plan, with what's fallen down crossed out.
func _draw_streets(on: Control) -> void:
	var k := PAPER / 252.0
	on.draw_rect(Rect2(0, 0, PAPER, PAPER), Color(0.8, 0.76, 0.66))
	var put := func(p: Vector2) -> Vector2: return (p + Vector2.ONE * 126.0) * k
	for cx: float in City.COLS:
		for cz: float in City.ROWS:
			on.draw_rect(Rect2(put.call(Vector2(cx, cz) - Vector2.ONE * 17.0), Vector2.ONE * 34.0 * k), Color(0.72, 0.67, 0.55))
	for h: Dictionary in game.world.city.houses:
		var r := Rect2(put.call(h["lo"]), ((h["hi"] - h["lo"]) as Vector2) * k)
		match h["kind"]:
			"roof", "loft":
				on.draw_rect(r, Color(0.5, 0.43, 0.33).lerp(Color(0.36, 0.3, 0.24), clampf(float(h["h"]) / 21.0, 0.0, 1.0)))
				on.draw_rect(r, INK, false, 2.0)
				on.draw_string(_font, r.get_center() + Vector2(-14, 5), "%dm" % int(h["h"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.95, 0.9, 0.78, 0.8))
			"ruin":
				on.draw_rect(r, Color(0.66, 0.6, 0.48))
				on.draw_rect(r, Color(INK, 0.5), false, 1.5)
				on.draw_line(r.position, r.end, Color(0.55, 0.12, 0.08, 0.6), 2.5)
				on.draw_line(Vector2(r.end.x, r.position.y), Vector2(r.position.x, r.end.y), Color(0.55, 0.12, 0.08, 0.6), 2.5)
			"wall": on.draw_rect(r, Color(0.4, 0.36, 0.3))
			"gas": on.draw_rect(r, Color(0.7, 0.3, 0.2))
			_: on.draw_circle(r.get_center(), 16.0, Color(0.5, 0.42, 0.3, 0.6))
	for l: Dictionary in game.world.city.ladders:                    # where the ladders are
		on.draw_circle(put.call(City.local(l["pos"])), 6.0, INK)
		on.draw_circle(put.call(City.local(l["pos"])), 4.5, Color(0.95, 0.75, 0.1))
	on.draw_arc(put.call(City.SQUARE), 13.0 * k, 0, TAU, 40, Color(0.6, 0.08, 0.05), 5.0)


# ---------------------------------------------------------------- what you've seen
func _process(delta: float) -> void:
	_t += delta
	if game.me == null:
		return
	_look_t -= delta
	if _look_t <= 0.0:
		_look_t = 0.3
		_look()
	queue_redraw()


func _look() -> void:
	var cam: Camera3D = game.me.cam
	var eye := cam.global_position
	if game.my()["dead"] or game.me.inside():
		return
	if Caves.here(eye):                              # what you can see of the cave goes on its map
		var o := Vector2i((Caves.local(eye) / 4.0).floor())
		for x in range(-3, 4):
			for z in range(-3, 4):
				var q := Vector2(o + Vector2i(x, z)) * 4.0 + Vector2(2, 2)
				if Vector2(x, z).length() < 3.3 and not walked.has(o + Vector2i(x, z)) and game.world.caves.sees(Caves.local(eye), q):
					walked[o + Vector2i(x, z)] = true
	for i: int in game._heaps:
		if not scrap.has(i) and eye.distance_to(game.world.scrap_spots[i]) < 24.0:
			scrap[i] = true
	for uid: int in game.foes:
		var f: Node3D = game.foes[uid]
		if f.get("hidden") == true or (f.kind in ["faker", "stranger"] and f.mode == 0) or f.kind in ["pal", "swallower"]:          # (it's a tree, as far as anybody knows)
			continue
		var at: Vector3 = f.global_position + Vector3(0, f.height * 0.7, 0)
		if eye.distance_to(at) > 85.0 or cam.is_position_behind(at) or not get_viewport().get_visible_rect().has_point(cam.unproject_position(at)):
			continue
		var r := cam.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eye, at, 1))
		if r.is_empty() or (r["position"] as Vector3).distance_to(at) < 2.5 or r["collider"] == f:
			var known: bool = Profile.data["book"].has(f.kind)
			if f.kind == "worm" and f.mode == 0 and not known:          # (it's a tunnel, as far as anybody knows)
				continue
			seen[uid] = [f.global_position, Time.get_ticks_msec(), f.kind]
			if not known and eye.distance_to(at) < 48.0:
				game.hud.book_event("met", f.kind)
	for uid: int in seen.keys():
		if Time.get_ticks_msec() - int(seen[uid][1]) > 120000:
			seen.erase(uid)


# ---------------------------------------------------------------- opening and closing
func open() -> void:
	big = true
	if game.world.cut.size() - _cut >= 3 or _there != _zone() or _there >= 2:
		_print_paper()
	mouse_filter = Control.MOUSE_FILTER_STOP
	game.me.busy = true
	if not Settings.has_arg("test"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Sfx.play2d("wipe", -2.0, 1.4)


func close() -> void:
	big = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	game.me.busy = false
	game.hud._grab()
	Sfx.play2d("wipe", -4.0, 1.1)


func _gui_input(e: InputEvent) -> void:
	if big and e is InputEventMouseButton and (e as InputEventMouseButton).pressed:
		var r := _sheet()
		var p: Vector2 = (e as InputEventMouseButton).position
		if not r.has_point(p):
			return
		if (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			var w := (p - r.position) / r.size.x * _reach() * 2.0 - Vector2.ONE * _reach() + Vector2(_mid().x, _mid().z)
			game.do("mark", Vector3(w.x, game.world.ground(w.x, w.y), w.y))
			Sfx.play2d("ping")
		elif (e as InputEventMouseButton).button_index == MOUSE_BUTTON_RIGHT:
			game.do("mark", Vector3.ZERO)
			Sfx.play2d("ui_click")


## Which square of the map this is, like B4: for telling your friends.
static func square(p: Vector3) -> String:
	var e := 126.0 if City.here(p) else GD.EDGE
	if City.here(p):
		p -= City.ORIGIN
	var i := clampi(int((p.x + e) / (e * 2.0) * 8.0), 0, 7)
	var j := clampi(int((p.z + e) / (e * 2.0) * 8.0), 0, 7)
	return "%s%d" % ["ABCDEFGH"[i], j + 1]


# ---------------------------------------------------------------- drawing
func _sheet() -> Rect2:
	var side := minf(size.y - 84.0, size.x - 420.0)
	return Rect2(Vector2((size.x - side - 300.0) * 0.5, (size.y - side) * 0.5 + 10.0), Vector2(side, side))


func _say(at: Vector2, t: String, px: int, c: Color, back := Color(0.93, 0.87, 0.7, 0.75), mid := true) -> void:
	t = Settings.keys(t)
	if mid:
		at.x -= _font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x * 0.5
	draw_string_outline(_font, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 5, back)
	draw_string(_font, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, c)


func _arrow(q: Vector2, yaw: float, r: float, c: Color) -> void:
	var f := Vector2(-sin(yaw), -cos(yaw))
	draw_colored_polygon(PackedVector2Array([q + f * (r + 3), q + f.rotated(2.45) * (r + 1), q - f * r * 0.35, q + f.rotated(-2.45) * (r + 1)]), Color(0, 0, 0, 0.75))
	draw_colored_polygon(PackedVector2Array([q + f * r, q + f.rotated(2.5) * r * 0.8, q - f * r * 0.25, q + f.rotated(-2.5) * r * 0.8]), c)


## One little picture for each kind of thing, the same on both maps and in the list beside the big one.
func icon(kind: String, q: Vector2, r: float, a := 1.0) -> void:
	match kind:
		"elevator":
			draw_rect(Rect2(q - Vector2(r, r), Vector2(r, r) * 2.0), Color(0.13, 0.12, 0.11, a))
			draw_circle(q, r * 0.68, Color(0.88, 0.1, 0.06, a))
		"home":
			draw_colored_polygon(PackedVector2Array([q + Vector2(0, -r * 1.25), q + Vector2(r * 1.25, -r * 0.05), q + Vector2(r * 0.85, -r * 0.05), q + Vector2(r * 0.85, r), q + Vector2(-r * 0.85, r), q + Vector2(-r * 0.85, -r * 0.05), q + Vector2(-r * 1.25, -r * 0.05)]), Color(0.52, 0.24, 0.08, a))
			draw_rect(Rect2(q + Vector2(-r * 0.25, r * 0.2), Vector2(r * 0.5, r * 0.8)), Color(1.0, 0.82, 0.42, a))
		"car":
			draw_circle(q, r, Color(0.1, 0.32, 0.5, a))
			draw_arc(q, r * 0.5, 0, TAU, 14, Color(0.85, 0.93, 1.0, a), maxf(1.5, r * 0.25))
		"place":
			draw_colored_polygon(PackedVector2Array([q + Vector2(0, -r), q + Vector2(r * 1.1, r * 0.85), q + Vector2(-r * 1.1, r * 0.85)]), Color(0.32, 0.23, 0.13, a))
			draw_colored_polygon(PackedVector2Array([q + Vector2(0, -r * 0.1), q + Vector2(r * 0.4, r * 0.85), q + Vector2(-r * 0.4, r * 0.85)]), Color(0.86, 0.77, 0.55, a))
		"plane":                                       # seen from above, on its way to the top right
			var c := Color(0.12, 0.3, 0.42, a)
			for e: Array in [[Vector2(0.0, -1.35), Vector2(0.2, -0.95), Vector2(0.17, 1.0), Vector2(-0.17, 1.0), Vector2(-0.2, -0.95)], [Vector2(0.0, -0.5), Vector2(1.45, 0.02), Vector2(1.45, 0.3), Vector2(0.0, 0.12), Vector2(-1.45, 0.3), Vector2(-1.45, 0.02)], [Vector2(0.0, 0.7), Vector2(0.6, 1.0), Vector2(0.6, 1.2), Vector2(0.0, 1.1), Vector2(-0.6, 1.2), Vector2(-0.6, 1.0)]]:
				var poly := PackedVector2Array()
				for p: Vector2 in e:
					poly.append(q + p.rotated(PI * 0.25) * r)
				draw_colored_polygon(poly, c)
		"person":
			draw_circle(q + Vector2(0, -r * 0.55), r * 0.5, Color(0.1, 0.32, 0.5, a))
			draw_colored_polygon(PackedVector2Array([q + Vector2(-r * 0.8, r), q + Vector2(-r * 0.55, 0), q + Vector2(r * 0.55, 0), q + Vector2(r * 0.8, r)]), Color(0.1, 0.32, 0.5, a))
		"can":
			draw_rect(Rect2(q + Vector2(-r * 0.7, -r * 0.7), Vector2(r * 1.4, r * 1.7)), Color(0.75, 0.12, 0.06, a))
			draw_rect(Rect2(q + Vector2(-r * 0.35, -r * 1.05), Vector2(r * 0.7, r * 0.3)), Color(0.75, 0.12, 0.06, a))
		"ladder":
			draw_circle(q, r * 0.7, INK)
			draw_circle(q, r * 0.52, Color(0.95, 0.75, 0.1, a))
		"tracks":
			for s: float in [-1.0, 1.0]:
				draw_line(q + Vector2(-r * 0.8 + s * r * 0.4, r), q + Vector2(r * 0.8 + s * r * 0.4, -r), Color(0.55, 0.36, 0.2, a), maxf(2.5, r * 0.32))
		"scrap":
			draw_colored_polygon(PackedVector2Array([q + Vector2(0, -r), q + Vector2(r * 0.3, -r * 0.3), q + Vector2(r, 0), q + Vector2(r * 0.3, r * 0.3), q + Vector2(0, r), q + Vector2(-r * 0.3, r * 0.3), q + Vector2(-r, 0), q + Vector2(-r * 0.3, -r * 0.3)]), Color(0.95, 0.72, 0.16, a))
		"cave":                                        # a hill with a hole in it
			draw_circle(q, r, Color(0.36, 0.32, 0.29, a))
			draw_rect(Rect2(q + Vector2(-r, r * 0.1), Vector2(r * 2.0, r * 0.9)), Color(0.36, 0.32, 0.29, a))
			draw_circle(q + Vector2(0, r * 0.25), r * 0.52, Color(0.04, 0.03, 0.04, a))
			draw_rect(Rect2(q + Vector2(-r * 0.52, r * 0.25), Vector2(r * 1.04, r * 0.75)), Color(0.04, 0.03, 0.04, a))
		"gem":
			draw_colored_polygon(PackedVector2Array([q + Vector2(0, -r * 1.2), q + Vector2(r, -r * 0.2), q + Vector2(0, r * 1.2), q + Vector2(-r, -r * 0.2)]), Color(0.45, 0.22, 0.7, a))
			draw_colored_polygon(PackedVector2Array([q + Vector2(0, -r * 1.2), q + Vector2(r * 0.4, -r * 0.2), q + Vector2(0, r * 1.2)]), Color(0.78, 0.6, 1.0, a))
		"boat":
			draw_colored_polygon(PackedVector2Array([q + Vector2(-r * 1.2, -r * 0.1), q + Vector2(r * 1.2, -r * 0.1), q + Vector2(r * 0.7, r * 0.7), q + Vector2(-r * 0.7, r * 0.7)]), Color(0.4, 0.22, 0.1, a))
		"clock":
			draw_circle(q, r, Color(0.3, 0.2, 0.1, a))
			draw_circle(q, r * 0.75, Color(0.95, 0.9, 0.72, a))
			draw_line(q, q + Vector2(0, -r * 0.6), Color(0.1, 0.06, 0.04, a), maxf(1.5, r * 0.18))
			draw_line(q, q + Vector2(-r * 0.3, r * 0.3), Color(0.1, 0.06, 0.04, a), maxf(1.5, r * 0.18))
		"strange":
			draw_circle(q, r, Color(0.33, 0.16, 0.45, a))
			_say(q + Vector2(0, r * 0.62), "!", int(r * 1.7), Color(1.0, 0.92, 0.7, a), Color(0, 0, 0, 0))
		"bag":
			draw_circle(q + Vector2(0, r * 0.2), r * 0.85, Color(0.42, 0.3, 0.13, a))
			draw_line(q + Vector2(-r * 0.4, -r * 0.6), q + Vector2(r * 0.4, -r * 0.6), Color(0.2, 0.13, 0.05, a), maxf(2.0, r * 0.3))
		"clockjaw":
			for s: float in [-1.0, 1.0]:                   # an alarm clock: bells, feet, face, hands
				draw_circle(q + Vector2(s * r * 0.72, -r * 0.86), r * 0.46, Color(0.55, 0.05, 0.03, a))
				draw_line(q + Vector2(s * r * 0.5, r * 0.7), q + Vector2(s * r * 0.85, r * 1.2), Color(0.55, 0.05, 0.03, a), maxf(2.0, r * 0.22))
			draw_circle(q, r * 1.02, Color(0.75, 0.07, 0.04, a))
			draw_circle(q, r * 0.7, Color(0.98, 0.9, 0.7, a))
			draw_line(q, q + Vector2(0, -r * 0.55), Color(0.15, 0.03, 0.02, a), maxf(1.5, r * 0.16))
			draw_line(q, q + Vector2(r * 0.4, r * 0.12), Color(0.15, 0.03, 0.02, a), maxf(1.5, r * 0.16))
		"creature":
			draw_circle(q, r, Color(0.6, 0.05, 0.03, a))
			for s: float in [-1.0, 1.0]:
				draw_circle(q + Vector2(s * r * 0.38, -r * 0.1), r * 0.22, Color(1.0, 0.85, 0.6, a))
		"boss":
			draw_circle(q, r * 1.25, Color(0.24, 0.08, 0.27, a))
			for i in 9:
				var t := TAU * i / 9.0
				draw_colored_polygon(PackedVector2Array([q + Vector2.from_angle(t - 0.28) * r * 1.1, q + Vector2.from_angle(t) * r * 0.35, q + Vector2.from_angle(t + 0.28) * r * 1.1]), Color(0.93, 0.88, 0.72, a))
		"pal":
			draw_circle(q, r, Color(0.36, 0.2, 0.1, a))
			draw_arc(q, r * 0.72, 0.25, PI - 0.25, 12, Color(0.85, 0.12, 0.08, a), maxf(2.0, r * 0.35))
		"x":
			for s: float in [-1.0, 1.0]:
				draw_line(q + Vector2(-r, -r * s), q + Vector2(r, r * s), Color(0.75, 0.06, 0.04, a), maxf(3.0, r * 0.4))
		"mark":
			draw_line(q, q + Vector2(0, -r * 2.0), Color(0.12, 0.08, 0.05, a), maxf(2.0, r * 0.25))
			draw_colored_polygon(PackedVector2Array([q + Vector2(0, -r * 2.1), q + Vector2(r * 1.4, -r * 1.55), q + Vector2(0, -r * 1.0)]), Color(0.9, 0.2, 0.55, a))
		"go":
			draw_colored_polygon(PackedVector2Array([q + Vector2(0, -r - 2), q + Vector2(r + 2, 0), q + Vector2(0, r + 2), q + Vector2(-r - 2, 0)]), Color(0, 0, 0, 0.7 * a))
			draw_colored_polygon(PackedVector2Array([q + Vector2(0, -r), q + Vector2(r, 0), q + Vector2(0, r), q + Vector2(-r, 0)]), Color(1.0, 0.86, 0.15, a))


## Where to draw somebody who isn't on the map you're looking at: at the cave they're in (or at your own way out).
func shown_at(p: Vector3) -> Vector3:
	var z := zone(p)
	var mine := _zone()
	if z == mine or z == 1 or mine == 1:
		return p
	if mine >= 2:
		return game.world.caves.world(game.world.caves.caves[mine - 2]["e"])
	return game.world.caves.caves[z - 2]["door"]


func _team(id: int) -> Color:
	return GD.TEAM_COLORS[maxi(0, Net.players.keys().find(id)) % 4]


func _draw() -> void:
	if game.me == null or game.hud.panel_kind == "over" or (game.plane != null and game.plane.scene()):
		return
	if big:
		_draw_big()
	elif Settings.small_map and not game.my()["dead"] and not game.me.inside() and not (game.life and game.life.scene()):
		_draw_corner()


## Everything that's marked, for either map: put(where) says where on the screen; text: names too.
func _marks(put: Callable, inside: Callable, r: float, text: bool) -> void:
	if _city():
		_city_marks(put, inside, r, text)
	if _zone() >= 2:
		_cave_marks(put, inside, r, text)
	if _zone() == 0:
		_odd_marks(put, inside, r, text)
	for i in (game.world.places.size() if _zone() == 0 else 0):
		var p: Dictionary = game.world.places[i]
		var q: Vector2 = put.call(Vector3(p["pos"].x, 0, p["pos"].y))
		if not inside.call(q):
			continue
		if found.has(i) and p["kind"] == "strip":
			var a: Vector2 = put.call(Vector3(game.world.strip["a"].x, 0, game.world.strip["a"].y))
			var b: Vector2 = put.call(Vector3(game.world.strip["b"].x, 0, game.world.strip["b"].y))
			while a.distance_to(b) > 4.0 and not inside.call(b):          # (the small map: only the part that's on it)
				b = b.move_toward(a, 4.0)
			draw_line(a, b, Color(0.36, 0.25, 0.14), r * 1.5, true)
			draw_line(a, b, Color(0.8, 0.69, 0.47), r * 1.15, true)
			icon("plane", q, r * 1.15)
			if text:
				_say(q + Vector2(0, r * 3.0), p["name"], 15, INK)
		elif found.has(i):
			icon("place" if p["kind"] != "wreck" else "car", q, r * (1.0 if p["kind"] != "wreck" else 0.7), 1.0 if p["kind"] != "wreck" else 0.6)
			if text and p["kind"] != "wreck":
				_say(q + Vector2(0, r * 2.4), p["name"], 15, INK)
		elif p["kind"] != "wreck":
			_say(q + Vector2(0, r), "?", int(r * 3.0), Color(0.45, 0.2, 0.1))
	for i: int in scrap:
		var q: Vector2 = put.call(game.world.scrap_spots[i])
		if not game.got.has(i) and inside.call(q):
			icon("scrap", q, r * 0.62)
	for id: int in game.bags:
		var q: Vector2 = put.call(game.bags[id]["pos"])
		if inside.call(q):
			icon("bag", q, r * 0.8)
	for c: int in game.st["cars"]:
		var q: Vector2 = put.call(game.st["cars"][c]["pos"])
		if inside.call(q):
			icon("car", q, r * 0.85)
			if text:
				_say(q + Vector2(0, r * 2.4), V.ALL[game.st["cars"][c]["kind"]]["name"], 14, Color(0.06, 0.22, 0.36))
	for id: int in game.builds:
		var l: PackedVector3Array = game.builds[id].get("line", PackedVector3Array())
		if not l.is_empty() and inside.call(put.call(l[0])) and inside.call(put.call(l[l.size() - 1])):
			draw_line(put.call(l[0]), put.call(l[l.size() - 1]), Color(0.42, 0.18, 0.05), maxf(2.5, r * 0.4))
		l = game.builds[id].get("wire", PackedVector3Array())
		if not l.is_empty() and inside.call(put.call(l[0])) and inside.call(put.call(l[l.size() - 1])):          # a zip line
			draw_dashed_line(put.call(l[0]), put.call(l[l.size() - 1]), Color(0.1, 0.1, 0.12), maxf(1.5, r * 0.2), 6.0)
	for id: int in game.builds:
		var b: Dictionary = game.builds[id]
		var q: Vector2 = put.call(b["pos"])
		if GD.BUILD[b["kind"]]["safe"] and inside.call(q):
			if b.get("head", false):         # creatures keep out of this circle
				var rr: float = (put.call((b["pos"] as Vector3) + Vector3(GD.SCARED, 0, 0)) as Vector2).distance_to(q)
				if text or q.distance_to(put.call(game.me.global_position)) + rr < CORNER:
					draw_circle(q, rr, Color(0.2, 0.7, 0.3, 0.16))
					draw_arc(q, rr, 0, TAU, 40, Color(0.12, 0.5, 0.2, 0.8), 2.0)
			icon("home", q, r)
			if text:
				_say(q + Vector2(0, r * 2.5), GD.BUILD[b["kind"]]["name"], 15, Color(0.42, 0.18, 0.05))
	for i: int in game.prints.seen:              # tire tracks, as far as you've seen them, and what's at the end
		var t: Dictionary = game.world.trucks[i]
		var line: PackedVector3Array = t["trail"]
		for k: int in game.prints.seen[i]:
			var a: Vector2 = put.call(line[mini(k * 5, line.size() - 1)])
			var b: Vector2 = put.call(line[mini(k * 5 + 5, line.size() - 1)])
			if not inside.call(a) or not inside.call(b) or a.distance_to(b) < 0.5:
				continue
			var side := (b - a).normalized().orthogonal() * maxf(1.8, r * 0.25)
			for s: float in ([-1.0, 1.0] if t["kind"] == "truck" else [0.0]):
				draw_line(a + side * s, b + side * s, Color(0.2, 0.1, 0.04), maxf(1.5, r * 0.19))
		var q: Vector2 = put.call(t["pos"])
		if game.prints.seen[i].has((line.size() - 1) / 5) and inside.call(q):
			icon("car", q, r * 0.7, 0.75)
			if text:
				_say(q + Vector2(0, r * 2.2), "Crashed truck" if t["what"] == "crash" else ("Old truck" if t["kind"] == "truck" else "Old motorbike"), 14, Color(0.06, 0.22, 0.36))
	var e: Vector2 = put.call(Vector3.ZERO)
	if inside.call(e) and _zone() == 0:
		icon("elevator", e, r * 1.05)
		if text:
			_say(e + Vector2(0, -r * 1.7), "ELEVATOR" + (" (shut)" if game.shut() else ""), 16, Color(0.5, 0.05, 0.03))
	if game.hud.book.secret_count() >= 13 and game.up(game.me.id, "gold") == 0 and inside.call(put.call(game.world.hidden)):
		icon("x", put.call(game.world.hidden), r * 0.9)
	var pal: Node3D = game.foes.get(int(game.my()["pal_uid"]))
	if pal and inside.call(put.call(pal.global_position)):
		icon("pal", put.call(pal.global_position), r)
		if text:
			_say((put.call(pal.global_position) as Vector2) + Vector2(0, r * 2.6), "Bigfoot", 14, Color(0.3, 0.15, 0.06))
	var big: Node3D = game.boss()
	if big and inside.call(put.call(big.global_position)):
		icon("boss", put.call(big.global_position), r * 1.3)
		if text:
			_say((put.call(big.global_position) as Vector2) + Vector2(0, r * 3.4), "THE SWALLOWER", 16, Color(0.4, 0.05, 0.4))
	for uid: int in seen:
		if seen[uid][2] in ["zombie", "giant"] and game.life and game.life.clean():
			continue
		var ago := (Time.get_ticks_msec() - int(seen[uid][1])) / 1000.0
		var q: Vector2 = put.call(seen[uid][0])
		if inside.call(q):
			var a := clampf(1.15 - ago / 120.0, 0.25, 1.0)
			icon("clockjaw" if seen[uid][2] == "clockjaw" else "creature", q, r * 1.15, a)
			if text and seen[uid][2] != "zombie":          # (there are too many of those)
				_say(q + Vector2(0, r * 2.9), "%s, %s" % [GD.creature_name(seen[uid][2]), "now" if ago < 1.0 else "%d s ago" % int(ago)], 14, Color(0.6, 0.04, 0.02))
	for id: int in game.vit:
		var m: Vector3 = game.vit[id].get("mark", Vector3.ZERO)
		if m != Vector3.ZERO and inside.call(put.call(m)):
			var q: Vector2 = put.call(m)
			icon("mark", q, r)
			if text:
				_say(q + Vector2(0, r * 1.8), "%s's mark" % Net.player_name(id) if id != game.me.id else "Your mark", 14, _team(id).darkened(0.45))
	if goal != null and inside.call(put.call(goal)):
		icon("go", put.call(goal), r * 0.8 + sin(_t * 5.0))


## In a cave: the way out, and what you've seen of the ore.
func _cave_marks(put: Callable, inside: Callable, r: float, text: bool) -> void:
	var caves: Caves = game.world.caves
	var c: int = _zone() - 2
	var mark := func(what: String, at: Vector3, name_: String, k := 1.0) -> void:
		var q: Vector2 = put.call(at)
		if inside.call(q):
			icon(what, q, r * k)
			if text and name_ != "":
				_say(q + Vector2(0, r * 2.6), name_, 15, INK)
	mark.call("cave", caves.world(caves.caves[c]["e"]), "The way out", 1.1)
	for i: int in caves.caves[c]["ores"]:
		if not game.deep.gone(i) and _drawn(Caves.local(caves.ores[i]["pos"])):
			mark.call("gem", caves.ores[i]["pos"], "", 0.6)
	if c == Caves.BIG:
		for i in caves.landings.size():
			if _drawn(Caves.local(caves.landings[i]["pos"])):
				mark.call("boat", caves.landings[i]["boat"], "", 0.9)
		if _drawn(Caves.local(caves.cage)):
			mark.call("elevator", caves.cage, "The old lift", 0.8)
		if _drawn(Caves.local(caves.cage_top)):
			mark.call("elevator", caves.cage_top, "The old lift", 0.8)


## Out in the forest: caves you've found, and the strange things.
func _odd_marks(put: Callable, inside: Callable, r: float, text: bool) -> void:
	var m: Dictionary = game.st["myst"]
	var w: Mysteries = game.world.myst
	var list: Array = []
	for c: Dictionary in game.world.caves.caves:
		if game.st["deep"]["found"].has(c["i"]) or (c["i"] == Caves.BIG and game.st["deep"]["map"]):
			list.append(["cave", c["door"], c["name"]])
	for i: int in m["clocks"]:
		list.append(["clock", w.clocks[i]["at"], "Old clock"])
	if int(m["stones"]) > 0:
		list.append(["strange", w.stones, "Painted stones"])
	if int(m["ufo"]) > 0:
		list.append(["strange", w.ufo, "It fell from the sky"])
	if int(m["door"]) > 0:
		list.append(["strange", w.door["at"], "The tiny door"])
	for e: Array in list:
		var q: Vector2 = put.call(e[1])
		if inside.call(q):
			icon(e[0], q, r * (1.1 if e[0] == "cave" else 0.85))
			if text:
				_say(q + Vector2(0, r * 2.7), e[2], 15, Color(0.25, 0.12, 0.35))


## Have you been near enough to draw this bit of the cave?
func _drawn(q: Vector2) -> bool:
	return walked.has(Vector2i((q / 4.0).floor()))


## A cave's map: you draw it yourself, as far as you've been.
func _draw_tunnels(on: Control) -> void:
	var caves: Caves = game.world.caves
	var c: Dictionary = caves.caves[_there - 2]
	var far := _reach()
	var k := PAPER / (far * 2.0)
	var from: Vector2 = (c["lo"] + c["hi"]) * 0.5 - Vector2.ONE * far
	on.draw_rect(Rect2(0, 0, PAPER, PAPER), Color(0.72, 0.65, 0.5))
	var r := RandomNumberGenerator.new()
	r.seed = 9
	for i in 26:
		on.draw_circle(Vector2(r.randf(), r.randf()) * PAPER, r.randf_range(10.0, 60.0), Color(0.3, 0.22, 0.12, 0.07))
	var step := 1.0
	for pass_ in 2:                                  # first a dark edge all round, then the floor on top of it
		for x in range(int(c["lo"].x), int(c["hi"].x)):
			for z in range(int(c["lo"].y), int(c["hi"].y)):
				var q := Vector2(x, z)
				if not _drawn(q) or caves.inside(q) < 0.0:
					continue
				var at := (q - from) * k
				if pass_ == 0:
					on.draw_rect(Rect2(at - Vector2.ONE * (step * k * 0.5 + 4.0), Vector2.ONE * (step * k + 8.0)), Color(0.2, 0.13, 0.07))
				else:
					var col := Color(0.88, 0.8, 0.62) if not caves.wet(q) else Color(0.42, 0.58, 0.62)
					on.draw_rect(Rect2(at - Vector2.ONE * step * k * 0.5, Vector2.ONE * (step * k + 0.7)), col.darkened(clampf(-caves.floor_at(q) / 60.0, 0.0, 0.4)))
	if _there == 5:
		for i in range(0, caves.rail.size() - 3, 3):
			var a := Caves.local(caves.rail[i])
			var b := Caves.local(caves.rail[i + 3])
			if _drawn(a) and _drawn(b):
				on.draw_line((a - from) * k, (b - from) * k, Color(0.35, 0.2, 0.1), 3.0)


## What's in the city: the plane, the people you've met, the giant, and what there is to pick up near you.
func _city_marks(put: Callable, inside: Callable, r: float, text: bool) -> void:
	var life: Node = game.life
	var city: City = game.world.city
	var s: Dictionary = game.st["city"]
	var mark := func(what: String, at: Vector3, name_: String, c: Color, k := 1.0) -> void:
		var q: Vector2 = put.call(at)
		if inside.call(q):
			icon(what, q, r * k)
			if text and name_ != "":
				_say(q + Vector2(0, r * 2.6), name_, 15, c)
	mark.call("plane", game.plane.global_position, "The plane", INK, 1.2)
	for i in city.traders.size():
		if met.has(i):
			mark.call("person", city.traders[i]["pos"], GD.TRADERS[i]["name"], Color(0.06, 0.22, 0.36))
		elif text:
			mark.call("person", city.traders[i]["pos"], "Somebody lives here", Color(0.05, 0.16, 0.3))
	for i in 3:
		if int(s["people"][i]) != 0:
			mark.call("person", life._pos[i], life.NAMES[i], Color(0.1, 0.35, 0.1))
	if not life.clean():
		mark.call("creature", City.world(City.SQUARE), "THE GIANT SLEEPS HERE", Color(0.6, 0.04, 0.02), 1.5)
		for i in 6:
			if int(s["ring"][i]) == 1:
				mark.call("go", city.ring[i], "", INK, 0.5)
		for i in city.cans.size():
			if not i in s["cans"] and (text or game.me.global_position.distance_to(city.cans[i]) < 60.0):
				mark.call("can", city.cans[i], "", INK, 0.7)
	if not "flamer" in game.my()["guns"]:
		mark.call("can", city.arms["flamer"], "Army truck", Color(0.5, 0.2, 0.02), 1.0)


func _draw_big() -> void:
	var r := _sheet()
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.02, 0.02, 0.72))
	draw_rect(r.grow(16.0), Color(0.33, 0.24, 0.15))
	draw_rect(r.grow(13.0), Color(0.83, 0.75, 0.58))
	draw_texture_rect(_paper.get_texture(), r, false)
	var step := r.size.x / 8.0
	for i in 9:                                  # squares, so you can say "B4" to a friend
		draw_line(r.position + Vector2(i * step, 0), r.position + Vector2(i * step, r.size.y), Color(INK, 0.22), 1.0)
		draw_line(r.position + Vector2(0, i * step), r.position + Vector2(r.size.x, i * step), Color(INK, 0.22), 1.0)
	for i in 8:
		_say(r.position + Vector2((i + 0.5) * step, 15), "ABCDEFGH"[i], 15, Color(INK, 0.7))
		_say(r.position + Vector2(9, (i + 0.5) * step + 5), str(i + 1), 15, Color(INK, 0.7))
	var far := _reach()
	var k := r.size.x / (far * 2.0)
	var mid := _mid()
	var there := _city()
	var zone_ := _zone()
	var put := func(p: Vector3) -> Vector2:
		if zone(p) != zone_:                 # (that's in the other place: off the map)
			return Vector2(-9000, -9000)
		return r.position + Vector2(clampf(p.x - mid.x, -far, far) + far, clampf(p.z - mid.z, -far, far) + far) * k
	var me: Node3D = game.me
	if goal != null:
		draw_dashed_line(put.call(me.global_position), put.call(goal), Color(0.55, 0.32, 0.03, 0.9), 2.5, 9.0)
	_marks(put, func(q: Vector2) -> bool: return q.x > -5000.0, 9.5, true)
	for id: int in game.people_nodes:
		var p: Node3D = game.people_nodes[id]
		var q: Vector2 = put.call(shown_at(p.global_position))
		_arrow(q, p.yaw, 14.0, Color.WHITE if p == me else _team(id).lightened(0.25))
		_say(q + Vector2(0, 31), "YOU" if p == me else Net.player_name(id) + (" IS DOWN" if game.vit.has(id) and game.vit[id]["dead"] else ""), 16, Color(0.05, 0.05, 0.05) if p == me else _team(id).darkened(0.4))
	# what's what
	var x := r.end.x + 40.0
	var y := r.position.y + 26.0
	_say(Vector2(x, y), "THE FOREST" if zone_ == 0 else ("THE DEAD CITY" if there else str(game.world.caves.caves[zone_ - 2]["name"]).to_upper()), 30, Ui.ACID, Color(0, 0, 0, 0.8), false)
	_say(Vector2(x, y + 28), "Day %d. You're in square %s." % [game.st["day"], square(me.global_position)] if zone_ < 2 else "You draw this map yourself, as you go.", 17, Ui.INK, Color(0, 0, 0, 0.8), false)
	y += 66.0
	for e: Array in [["cave", "The way out"], ["gem", "Rocks with ore in them"], ["boat", "Boats"], ["elevator", "The old lift"], ["creature", "Something's been seen here"]] if zone_ >= 2 else ([["plane", "The plane: fly home in the daytime"], ["home", "Your huts"], ["ladder", "Ladders up to the roofs"], ["person", "Survivors"], ["can", "Fuel cans"], ["scrap", "Scrap you've seen"], ["creature", "The giant, and zombies you've seen"], ["mark", "Marks"], ["go", "Where to go now"]] if there else []) + [["elevator", "Elevator to the bunker"], ["home", "Huts and tree houses (%d)" % game.builds.values().filter(func(b: Dictionary) -> bool: return GD.BUILD[b["kind"]]["safe"]).size()], ["place", "Places you've found"], ["plane", "The old airstrip"], ["car", "Buggies and bikes"],
			["tracks", "Tire tracks you've found"], ["scrap", "Scrap you've seen (%d)" % scrap.keys().filter(func(i: int) -> bool: return not game.got.has(i)).size()], ["bag", "Bags left behind"], ["clockjaw", "Clockjaw, last seen"], ["creature", "Other creatures, last seen"], ["mark", "Marks"], ["go", "Where to go now"]].slice(99 if there else 0):
		icon(e[0], Vector2(x + 13, y - 5 + (8 if e[0] == "mark" else 0)), 9.0)
		_say(Vector2(x + 36, y), e[1], 17, Ui.INK, Color(0, 0, 0, 0.8), false)
		y += 33.0
	if zone_ != 0:
		y -= 33.0
	else:
		_say(Vector2(x + 8, y + 2), "?", 24, Color(1.0, 0.75, 0.45), Color(0, 0, 0, 0.8), false)
	if zone_ == 0:
		_say(Vector2(x + 36, y), "Not found yet", 17, Ui.INK, Color(0, 0, 0, 0.8), false)
	y += 50.0
	for t: String in ["Click: put a mark everybody sees", "Right click: take it away", "M: fold the map up"]:
		_say(Vector2(x, y), t, 16, Ui.DIM, Color(0, 0, 0, 0.8), false)
		y += 25.0


## The trees round here as one little mesh (drawing them one by one every frame took longer than the rest of the game).
func _make_dots(here: Vector3) -> void:
	_dots_cave = false
	_dots_at = Vector2(here.x, here.z)
	_dots_cut = game.world.cut.size()
	var v := PackedVector2Array()
	for id: int in game.world.trees_near(here, CORNER_SEES - 7.0):
		var q := Vector2(game.world.tree_pos[id].x, game.world.tree_pos[id].z) - _dots_at
		for i in 6:
			v.append_array([q, q + Vector2.from_angle(TAU * i / 6.0), q + Vector2.from_angle(TAU * (i + 1) / 6.0)])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	if v.is_empty():
		v = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
	a[Mesh.ARRAY_VERTEX] = v
	_dots = ArrayMesh.new()
	_dots.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)


## The floor of the cave round here, as one little mesh.
func _make_floor(here: Vector3) -> void:
	_dots_cave = true
	_dots_at = Vector2(here.x, here.z)
	var caves: Caves = game.world.caves
	var o := Caves.local(here)
	var v := PackedVector2Array()
	for x in range(-int(CORNER_SEES), int(CORNER_SEES), 2):
		for z in range(-int(CORNER_SEES), int(CORNER_SEES), 2):
			var q := Vector2(x, z)
			if q.length() < CORNER_SEES - 3.0 and caves.inside(o + q) > 0.2:
				v.append_array([q + Vector2(-1.05, -1.05), q + Vector2(1.05, -1.05), q + Vector2(1.05, 1.05), q + Vector2(-1.05, -1.05), q + Vector2(1.05, 1.05), q + Vector2(-1.05, 1.05)])
	if v.is_empty():
		v = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	_dots = ArrayMesh.new()
	_dots.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)


## The small round map: you in the middle, the way you're looking is up.
func _draw_corner() -> void:
	var c := Vector2(size.x - CORNER - 24.0, 100.0 + CORNER + 28.0)
	var me: Node3D = game.me
	var k := CORNER / CORNER_SEES
	draw_circle(c, CORNER + 5.0, Color(0.05, 0.045, 0.035, 0.85))
	draw_circle(c, CORNER, Color(0.17, 0.2, 0.13, 0.88))
	var turn: float = me.yaw
	var here: Vector3 = me.global_position
	var put := func(p: Vector3) -> Vector2: return c + (Vector2(p.x - here.x, p.z - here.z) * k).rotated(turn)
	var inside := func(q: Vector2) -> bool: return q.distance_to(c) < CORNER - 6.0
	if Caves.here(here):                           # the cave round you: there are no trees or roads here
		if _dots == null or not _dots_cave or Vector2(here.x, here.z).distance_to(_dots_at) > 2.0:
			_make_floor(here)
		var by := _dots_at - Vector2(here.x, here.z)
		draw_mesh(_dots, null, Transform2D(turn, Vector2.ONE * k, 0.0, c + (by * k).rotated(turn)), Color(0.55, 0.5, 0.42, 0.9))
	if City.here(here):                            # the houses round you
		for h: Dictionary in game.world.city.houses:
			var m: Vector2 = (h["lo"] + h["hi"]) * 0.5
			if m.distance_to(City.local(here)) < CORNER_SEES + 4.0 and h["kind"] != "gas":
				var pts := PackedVector2Array()
				for v: Vector2 in [h["lo"], Vector2(h["hi"].x, h["lo"].y), h["hi"], Vector2(h["lo"].x, h["hi"].y)]:
					var q: Vector2 = put.call(City.world(v))
					pts.append(c + (q - c).limit_length(CORNER - 3.0))
				if Geometry2D.triangulate_polygon(pts).size() > 0:
					draw_colored_polygon(pts, {"roof": Color(0.42, 0.37, 0.29), "loft": Color(0.3, 0.38, 0.44)}.get(h["kind"], Color(0.29, 0.26, 0.21)))
		for l: Dictionary in game.world.city.ladders:
			var q: Vector2 = put.call(l["pos"])
			if inside.call(q):
				draw_circle(q, 3.4, Color(0.95, 0.75, 0.1))
	for road: Array in (game.world.roads if not Caves.here(here) else []):
		var a: Vector2 = put.call(Vector3(road[0].x, 0, road[0].y))
		var b: Vector2 = put.call(Vector3(road[1].x, 0, road[1].y))
		var u := (b - a).normalized()
		var mid := a + u * (c - a).dot(u)          # the nearest point on the whole line, then only the part inside the circle
		var d := mid.distance_to(c)
		if d < CORNER - 3.0:
			var half := sqrt((CORNER - 3.0) * (CORNER - 3.0) - d * d)
			var t0 := maxf(-half, (a - mid).dot(u))
			var t1 := minf(half, (b - mid).dot(u))
			if t0 < t1:
				draw_line(mid + u * t0, mid + u * t1, Color(0.6, 0.49, 0.32, 0.8), 6.0)
	if not Caves.here(here) and (_dots == null or _dots_cave or Vector2(here.x, here.z).distance_to(_dots_at) > 3.0 or _dots_cut != game.world.cut.size()):
		_make_dots(here)
	var off := _dots_at - Vector2(here.x, here.z)
	if not _dots_cave:
		draw_mesh(_dots, null, Transform2D(turn, Vector2.ONE * k, 0.0, c + (off * k).rotated(turn)), Color(0.36, 0.45, 0.24, 0.85))
	_marks(put, inside, 6.5, false)
	for e: Array in ([[game.world.caves.world(game.world.caves.caves[_zone() - 2]["e"]), "cave"]] if Caves.here(here) else [[Vector3.ZERO, "elevator"]] if not City.here(here) else [[game.plane.global_position, "plane"]]) + ([] if goal == null else [[goal, "go"]]):          # too far away: on the edge
		var q: Vector2 = put.call(e[0])
		if not inside.call(q):
			icon(e[1], c + (q - c).normalized() * (CORNER - 9.0), 6.0)
	for id: int in game.people_nodes:
		var p: Node3D = game.people_nodes[id]
		var q: Vector2 = put.call(shown_at(p.global_position))
		if p != me and not inside.call(q):
			q = c + (q - c).normalized() * (CORNER - 9.0)
		_arrow(q, p.yaw - turn, 9.0 if p == me else 7.5, Color.WHITE if p == me else _team(id).lightened(0.25))
	draw_arc(c, CORNER + 2.0, 0, TAU, 64, Color(0.45, 0.36, 0.22), 4.0, true)
	var n := c + Vector2(0, -(CORNER + 1.0)).rotated(turn)
	draw_circle(n, 10.0, Color(0.05, 0.045, 0.035))
	_say(n + Vector2(0, 5), "N", 14, Ui.ACID, Color(0, 0, 0, 0.0))
	_say(c + Vector2(0, CORNER + 24.0), "%s   M: map" % (square(here) if not Caves.here(here) else str(game.world.caves.caves[_zone() - 2]["name"])), 14, Ui.DIM, Color(0, 0, 0, 0.7))
