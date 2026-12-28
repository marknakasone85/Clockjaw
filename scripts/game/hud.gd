extends CanvasLayer
## Everything on the screen: what to do now, the compass, your health and pack, how much noise you're making, messages,
## the map, and the shop, chest, pause and game-over panels.

const GD := preload("res://scripts/data/game_data.gd")
const Ui := preload("res://scripts/game/ui.gd")
const V := preload("res://scripts/data/vehicles.gd")
const Bunker := preload("res://scripts/game/bunker.gd")
const Atlas := preload("res://scripts/game/atlas.gd")
const BookPages := preload("res://scripts/game/book.gd")
const Goals := preload("res://scripts/game/goals.gd")
const Builds := preload("res://scripts/game/builds.gd")
const City := preload("res://scripts/game/city.gd")
const Caves := preload("res://scripts/game/caves.gd")
const CaveLife := preload("res://scripts/game/cave_life.gd")
const Missions := preload("res://scripts/game/missions.gd")

const GO := Color(1.0, 0.88, 0.2)
var game: Node
var face: Control               # everything that's drawn
var post: ColorRect             # the mask, hurt, blood (shaders/screen.gdshader)
var black: ColorRect            # asleep
var panel: Control              # the open menu, if any
var panel_kind := ""
var atlas: Atlas                # both maps
var book: BookPages             # the creature book
var _book_note := ["", 0.0]
var _friend_t := 2.0
var _edge_t := 0.0
var _opened := 0.0
var _msgs: Array = []           # [text, kind, time left]
var _note := ["", true, 0.0]
var _goal: Variant = null       # where the thing to do now is (a Vector3), or null
var _pings := {}                # peer id -> [where, seconds left]
var _dead := 0.0
var _t := 0.0
var _font: Font


var goals := Goals.new()        # things to try
var _near_him := false          # Clockjaw's close (it takes a few metres more to be far away again: the line mustn't flicker)
var _tried_t := 1.0
var _hello := 0                 # the first words of somebody's very first game
var _here_t := 0.0
## [when (s), what]
const HELLO := [[4.0, "Something very tall is out there. Listen: it ticks."], [11.0, "It can't see you. It can HEAR you."], [18.0, "Walk or crouch (C). Running, chopping and shooting are loud."], [27.0, "The top left of the screen always says what to do. L shows things to try."]]
var _line := ["", 0.0, 0.0]          # what's said during the flight: [words, how long it's been there, how long it stays]
var _shout := ""
var _shout_k := 0.0
var _shout_t := 0.0


func _ready() -> void:
	layer = 5
	process_mode = Node.PROCESS_MODE_ALWAYS
	_font = ThemeDB.fallback_font
	var under := CanvasLayer.new()
	under.layer = 1
	add_child(under)
	post = ColorRect.new()
	post.set_anchors_preset(Control.PRESET_FULL_RECT)
	post.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/screen.gdshader")
	m.set_shader_parameter("mask", 1.0)          # you can't take it off
	post.material = m
	under.add_child(post)
	black = ColorRect.new()
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	black.color = Color(0, 0, 0, 0)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	under.add_child(black)
	face = Control.new()
	face.set_anchors_preset(Control.PRESET_FULL_RECT)
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.draw.connect(_draw_all)
	add_child(face)
	goals.game = game
	atlas = Atlas.new()
	atlas.game = game
	add_child(atlas)
	book = BookPages.new()
	book.game = game
	add_child(book)
	_grab()


func _grab() -> void:
	if not Settings.has_arg("shots") and not Settings.has_arg("test") and DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


# ---------------------------------------------------------------- messages
func message(text: String, kind: String) -> void:
	_msgs.append([text, kind, 6.0 if kind in ["bad", "big"] else 4.5])
	while _msgs.size() > 4:
		_msgs.pop_front()


## What a monster says, in big shaky letters. k: how loud (0 to 1).
func shout(text: String, k: float) -> void:
	_shout = text
	_shout_k = k
	_shout_t = 1.7


func _draw_shout(s: Vector2) -> void:
	if _shout_t <= 0.0:
		return
	var words := _shout.split(" ")
	for i in words.size():                                # one word after the other, like the voice
		var on := 1.7 - _shout_t - i * 0.62
		if on < 0.0:
			continue
		var a := clampf(on * 9.0, 0.0, 1.0) * clampf(_shout_t * 2.4, 0.0, 1.0) * _shout_k * randf_range(0.75, 1.0)
		var size := int(92.0 + 16.0 * exp(-on * 7.0))
		var q := Vector2(s.x * 0.5 + (i - (words.size() - 1) * 0.5) * 255.0, s.y * 0.36) + Vector2(randf_range(-3, 3), randf_range(-3, 3)) * _shout_k
		_text(q + Vector2(5, 5), words[i], size, Color(0, 0, 0, a * 0.7), HORIZONTAL_ALIGNMENT_CENTER)
		_text(q, words[i], size, Color(0.86, 0.09, 0.05, a), HORIZONTAL_ALIGNMENT_CENTER)


## Words under the picture during the flight.
func say(text: String) -> void:
	_line = [text, 0.0, 5.2]


## The flight begins: nothing in front of the picture.
func clear_for_scene() -> void:
	if atlas.big:
		atlas.close()
	if book.visible:
		book.close()
	if panel and panel_kind != "over":
		close_panel()
	_msgs.clear()
	_note[2] = 0.0
	_line = ["", 0.0, 0.0]


## You've flown over all of it: every camp and every old truck is on your map now.
func seen_from_above() -> void:
	var new_ := 0
	for i in game.world.places.size():
		if not atlas.found.has(i):
			atlas.found[i] = true
			new_ += 1
	message("You flew the %s, and landed it in one piece!" % GD.PLANE_NAME, "good")
	if game.in_city():
		tried("city")
		message("The plane waits here. Fly home whenever you like (in the daytime).", "warn")
	else:
		message("From up there you saw every camp and cabin. They're on your map now (M)." if new_ > 0 else "Home again.", "warn")


## The flight: black bars, and what's said. Space skips it.
func _draw_scene(s: Vector2) -> void:
	var bar := s.y * 0.09
	face.draw_rect(Rect2(0, 0, s.x, bar), Color.BLACK)
	face.draw_rect(Rect2(0, s.y - bar, s.x, bar), Color.BLACK)
	if _line[1] < _line[2]:
		_text(Vector2(s.x * 0.5, s.y - bar - 26.0), _line[0], 30, Color(1, 1, 1, clampf(minf(_line[1] * 3.0, (_line[2] - _line[1]) * 2.0), 0.0, 1.0)), HORIZONTAL_ALIGNMENT_CENTER)
	if game.life.scene():
		_text(Vector2(s.x - 30.0, s.y - bar * 0.38), "Space: skip", 19, Ui.DIM, HORIZONTAL_ALIGNMENT_RIGHT)
		return
	var many: int = (game.st["plane"]["in"] as Array).filter(func(id: int) -> bool: return id != 0).size()
	var skip: int = int(game.st["plane"]["skip"])
	_text(Vector2(s.x - 30.0, s.y - bar * 0.38), "Space: skip" + (" (%d of %d want to)" % [skip, many] if many > 1 and skip > 0 else ""), 19, Ui.DIM, HORIZONTAL_ALIGNMENT_RIGHT)
	if game.plane.eyes():
		_text(Vector2(30.0, s.y - bar * 0.38), "Move the mouse to look around", 19, Ui.DIM)


func note(text: String, good: bool) -> void:
	_note = [text, good, 2.8]


func ping(id: int, at: Vector3) -> void:
	_pings[id] = [at, 12.0]
	Sfx.play2d("ping")


func _process(delta: float) -> void:
	_shout_t -= delta
	_t += delta
	for i in range(_msgs.size() - 1, -1, -1):
		_msgs[i][2] -= delta
		if _msgs[i][2] <= 0.0:
			_msgs.remove_at(i)
	_note[2] -= delta
	_line[1] += delta
	if game.me == null:
		return
	var up: bool = game.plane != null and (game.plane.scene() or game.life.scene())          # (watching the flight: only Esc and Space do anything)
	if Input.is_action_just_pressed("menu") and game.death == null:
		if book.visible:
			book.close()
		elif atlas.big:
			atlas.close()
		elif panel_kind == "over":
			pass
		elif panel:
			close_panel()
		else:
			open_pause()
	if Input.is_action_just_pressed("book") and panel == null and not up:
		if book.visible:
			book.close()
		elif not game.my()["dead"]:
			if atlas.big:
				atlas.close()
			book.open()
	_book_note[1] -= delta
	if Input.is_action_just_pressed("map") and panel == null and not book.visible and not up:
		if atlas.big:
			atlas.close()
		elif not game.my()["dead"]:
			atlas.open()
	if Input.is_action_just_pressed("help") and panel == null:
		Settings.show_help = not Settings.show_help
		Settings.save()
	if Input.is_action_just_pressed("list") and not up and not book.visible and not atlas.big and not game.my()["dead"] and game.death == null:
		if panel_kind == "list":
			close_panel()
		elif panel == null:
			open_list()
	_here_t += delta
	if _hello < HELLO.size() and _here_t > float(HELLO[_hello][0]) and not Settings.has_arg("test"):
		if Goals.count() == 0 and int(game.st["day"]) == 1:
			message(HELLO[_hello][1], "warn")
		_hello += 1
	_tried_t -= delta
	if _tried_t <= 0.0:
		_tried_t = 0.5
		_notice_tried()
	if panel_kind in ["shop", "chest", "jobs", "told"] and _t - _opened > 0.3 and Input.is_action_just_pressed("use"):
		close_panel()
	var v: Dictionary = game.my()
	if atlas.big and v["dead"]:
		atlas.close()
	if book.visible and v["dead"]:
		book.close()
	atlas.goal = _goal
	_edge_t -= delta
	var here: Vector3 = game.me.global_position
	if _edge_t <= 0.0 and not up and not City.here(here) and not Caves.here(here) and maxf(absf(here.x), absf(here.z)) > GD.EDGE - 1.0 and not v["dead"]:
		_edge_t = 6.0
		note("This is the edge of the map. The forest's too thick to go on.", false)
	_friend_t -= delta
	if _friend_t <= 0.0:                     # you know every secret: Bigfoot's your friend, in every forest
		_friend_t = 1.5
		if int(v["pal"]) < 0 and not v["dead"] and (game.host or game._got_state) and book.secret_count() >= 13:
			game.do("friend")
	_dead = move_toward(_dead, 1.0 if v["dead"] else 0.0, delta * 2.0)
	black.color.a = move_toward(black.color.a, 0.93 if game.st["sleep"] else (0.35 if v["bed"] != 0 else 0.0), delta * 1.4)
	var me: Node3D = game.me
	var m := post.material as ShaderMaterial
	m.set_shader_parameter("hurt", clampf(me.hurt_v + (0.4 * (1.0 - v["hp"] / 35.0) if v["hp"] < 35.0 else 0.0), 0.0, 1.0))
	m.set_shader_parameter("blood", me.blood if Settings.gore and not v["dead"] else 0.0)
	m.set_shader_parameter("dead", _dead)
	m.set_shader_parameter("mode", game.goggles.mode if game.death == null and not up else 0)
	m.set_shader_parameter("level", 2.0)
	var scene: Node3D = game.death
	m.set_shader_parameter("mask", 1.0 if (scene == null or scene.eyes) and not (up and (game.life.scene() or not game.plane.eyes())) else 0.0)
	m.set_shader_parameter("crack", 0.0 if scene == null else (scene.crack if scene.eyes else 0.0))
	if scene:                                # (how you died: see death.gd)
		m.set_shader_parameter("dead", 0.0)
		m.set_shader_parameter("hurt", 0.35 if scene.eyes else 0.0)
		m.set_shader_parameter("blood", scene.crack * 0.8 if scene.eyes and Settings.gore else 0.0)
	for i in game.world.places.size():
		var p: Dictionary = game.world.places[i]
		if not atlas.found.has(i) and Vector2(me.global_position.x, me.global_position.z).distance_to(p["pos"]) < float(p["r"]) + 18.0 or (p["kind"] == "strip" and not atlas.found.has(i) and game.world.strip_gap(Vector2(me.global_position.x, me.global_position.z)) < 6.0):
			atlas.found[i] = true
			if not up:
				note("Found: %s" % p["name"], true)
	face.queue_redraw()


# ---------------------------------------------------------------- drawing
func _text(at: Vector2, s: String, size: int, c: Color, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	s = Settings.keys(s)
	var w := _font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	if align == HORIZONTAL_ALIGNMENT_CENTER:
		at.x -= w * 0.5
	elif align == HORIZONTAL_ALIGNMENT_RIGHT:
		at.x -= w
	face.draw_string_outline(_font, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 5, Color(0, 0, 0, 0.75 * c.a))
	face.draw_string(_font, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, c)


func _box(r: Rect2, c := Color(0.02, 0.03, 0.03, 0.6)) -> void:
	face.draw_rect(r, c)


func _wide(s: String, size: int) -> float:
	return _font.get_string_size(Settings.keys(s), HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


func _draw_all() -> void:
	if game.me == null or panel_kind == "over" or atlas.big or book.visible or game.death != null:
		return
	var s := face.size
	var v: Dictionary = game.my()
	var me: Node3D = game.me
	if (game.plane != null and game.plane.scene()) or (game.life != null and game.life.scene()):
		_goal = null
		_draw_scene(s)
		return
	_draw_marks()
	if v["dead"]:
		_goal = null
		_draw_dead(s, v)
	else:
		_draw_jaws(s, me)                         # (first: what to do about it goes on top)
		_draw_todo(v, me)
		_draw_goal(s, me)
		if panel == null and v["bed"] == 0:
			_draw_cross(s, me)
			_draw_prompt(s, me, v)
		_draw_you(s, v, me)
		_draw_book(s)
		if me.hands_free() and v["bed"] == 0:
			_draw_hands(s, v, me)
		if game.cars.has(me.riding):
			_text(Vector2(s.x - 30, s.y - 40), "%d km/h" % int(absf(game.cars[me.riding].speed) * 3.6), 34, Ui.INK, HORIZONTAL_ALIGNMENT_RIGHT)
		_draw_keys(s, me)
	_draw_compass(s, me)
	_draw_boss(s)
	_draw_clock(s)
	_draw_tools(s, v, me)
	if Settings.show_fps:
		_text(Vector2(s.x * 0.5 + 306, 66), "%d frames a second" % Engine.get_frames_per_second(), 15, Ui.DIM, HORIZONTAL_ALIGNMENT_RIGHT)
	_draw_msgs(s)
	_draw_shout(s)


## The Swallower's health, in the three parts it's beaten in.
func _draw_boss(s: Vector2) -> void:
	var b: Node3D = game.boss()
	var name_ := "THE SWALLOWER"
	if b == null and game.me.deep() and game.deep.boss() and int(game.st["deep"]["boss"]) == 1:
		b = game.deep.boss()
		name_ = "THE IRON DIGGER"
	if b == null and game.in_city() and int(game.st["city"]["giant"]) == 1 and not game.life.clean() and City.here(game.me.global_position):
		b = game.life.giant()
		name_ = "THE GIANT"
		if b != null and not b.mode in [2, 3, 4, 5]:
			return
	elif b != null and b.mode >= 7 and name_ == "THE SWALLOWER":
		return
	if b == null:
		return
	var w := 460.0
	var at := Vector2(s.x * 0.5 - w * 0.5, 88.0)
	_text(Vector2(s.x * 0.5, at.y - 8), name_, 22, Color(1.0, 0.72, 0.35), HORIZONTAL_ALIGNMENT_CENTER)
	face.draw_rect(Rect2(at - Vector2(4, 4), Vector2(w + 8, 22)), Color(0, 0, 0, 0.7))
	var hp := clampf(float(game.st["city"]["hp"]) if name_ == "THE GIANT" else b.hp / b.max_hp, 0.0, 1.0)
	for i in 3:
		var part := clampf(hp * 3.0 - i, 0.0, 1.0)
		var r := Rect2(at + Vector2(i * w / 3.0 + 1.5, 0), Vector2(w / 3.0 - 3.0, 14))
		face.draw_rect(r, Color(0.2, 0.09, 0.04))
		face.draw_rect(Rect2(r.position, Vector2(r.size.x * part, 14)), Color(1.0, 0.5, 0.12))


## What to do about The Swallower ([] = nothing special).
func _boss_advice(b: Node3D, me: Node3D, safe: int) -> Array:
	var d: float = Vector2(b.global_position.x - me.global_position.x, b.global_position.z - me.global_position.z).length()
	if not me.grip.is_empty():
		if b.shake > 0:
			return ["HOLD ON! HOLD SPACE!", "It's going to shake itself" if b.shake == 1 else "It's shaking!", Ui.RED]
		if me.at_spot():
			return ["CHOP THE GLOWING SPOT!", "Hold the mouse button", Ui.ACID]
		return ["CLIMB!", "W: up its back, to the glowing spot on its head", Ui.ACID]
	if b.mode >= 7:
		return ["YOU DID IT!", "It's falling. Keep back!" if b.mode == 7 else "Pick up what it swallowed", Ui.ACID]
	if safe != 0:
		return ["IT CAN'T GET YOU IN HERE", "But you can't beat it from in here either", Ui.INK]
	if me.hook.has("foe"):
		return ["HERE WE GO!", "Get ready to climb with W", Ui.ACID]
	var at: Vector3 = b.global_position
	match b.mode:
		0: return ["IT'S UNDER THE GROUND", "Keep moving. Run when the ground bulges!", Ui.AMBER]
		1: return ["RUN! IT'S RIGHT UNDER YOU!", "Get away from the bulge", Ui.RED] if d < 11.0 else ["IT'S COMING UP!", "Keep away from the bulge", Ui.AMBER]
		2: return ["LOOK UP!", "Don't be there when it comes down", Ui.RED]
		5:
			if Vector2(game.st["boss"]["aim"].x - me.global_position.x, game.st["boss"]["aim"].z - me.global_position.z).length() < 6.5 and b.prog < 0.56:
				return ["LOOK OUT! MOVE!", "It's bringing its head down on you", Ui.RED]
		6: return ["IT'S GOING BACK DOWN", "Get ready to run again", Ui.AMBER]
	if me.held != "harpoon":
		return ["NOW! CLIMB IT!", "Press %d for the harpoon" % (me.owned().find("harpoon") + 1), Ui.ACID, at]
	return ["SHOOT IT WITH THE HARPOON!", "Anywhere on its body, and it pulls you up there", Ui.ACID, at]


func _draw_cross(s: Vector2, me: Node3D) -> void:
	var c := s * 0.5
	if not me.hands_free() or me.building != "":
		return
	if me.gun() != "" and me._aim_f < 0.7:
		var g: float = 5.0 + me.moving.length() * 1.6
		for d: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			face.draw_line(c + d * g, c + d * (g + 7), Color(0, 0, 0, 0.6), 4.0)
			face.draw_line(c + d * g, c + d * (g + 7), Color(1, 1, 1, 0.8), 2.0)
	elif me.held == "harpoon":
		face.draw_arc(c, 9, 0, TAU, 24, Color(1, 1, 1, 0.75), 2.0)
		face.draw_circle(c, 2.0, Color(1, 1, 1, 0.9))
	else:
		face.draw_circle(c, 2.5, Color(1, 1, 1, 0.7))
	if me.hit_mark > 0.0:
		for d: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			face.draw_line(c + d * 8, c + d * 15, Color(1, 1, 1, me.hit_mark), 2.5)
	var r: float = me.reloading()
	if r > 0.0:
		face.draw_arc(c, 24, -PI / 2, -PI / 2 + TAU * r, 32, Ui.ACID, 4.0)
		_text(c + Vector2(0, 52), "Reloading", 17, Ui.INK, HORIZONTAL_ALIGNMENT_CENTER)


func _key(at: Vector2, k: String, big := 24) -> float:
	var w := _wide(k, big) + 16.0
	face.draw_rect(Rect2(at + Vector2(0, -big), Vector2(w, big + 10)), Color(0.9, 0.9, 0.82))
	face.draw_rect(Rect2(at + Vector2(0, 6), Vector2(w, 4)), Color(0.55, 0.55, 0.48))
	face.draw_string(_font, at + Vector2(8, 0), Settings.keys(k), HORIZONTAL_ALIGNMENT_LEFT, -1, big, Color(0.08, 0.09, 0.07))
	return w


## A key and what it does, in the middle of the screen.
func _keyline(s: Vector2, y: float, k: String, t: String, c := Ui.INK) -> void:
	var x := s.x * 0.5 - (_wide(t, 24) + _wide(k, 24) + 28.0) * 0.5
	var kw := _key(Vector2(x, y), k)
	_text(Vector2(x + kw + 12, y), t, 24, c)


func _draw_prompt(s: Vector2, me: Node3D, v: Dictionary) -> void:
	var t: Dictionary = me.target
	var y := s.y * 0.62
	if me.building != "":
		_draw_building(s, me, v)
	elif not me.grip.is_empty():
		var b: Node3D = game.boss()
		if b and b.shake > 0 and not me.holding:
			_keyline(s, y, "Space", "HOLD ON!", Ui.RED if fmod(_t, 0.3) < 0.15 else Ui.INK)
		else:
			_text(Vector2(s.x * 0.5, s.y * 0.79), "W: climb     hold Space: hold on tight     C: let go", 22, Ui.INK, HORIZONTAL_ALIGNMENT_CENTER)
	elif not me.zip.is_empty():
		_text(Vector2(s.x * 0.5, s.y * 0.79), "Space or C: let go", 22, Ui.INK, HORIZONTAL_ALIGNMENT_CENTER)
	elif me.on_pal:
		_text(Vector2(s.x * 0.5, s.y * 0.79), "Walk as usual: he goes where you go     E: get down", 22, Ui.INK, HORIZONTAL_ALIGNMENT_CENTER)
	elif game.plane != null and me.riding == game.plane.RIDE:
		if int(game.st["plane"]["mode"]) == 0:
			_keyline(s, y + 60.0, "Space", "start the engines (they're LOUD!)", Ui.ACID)
		_text(Vector2(s.x * 0.5, s.y * 0.79), "E: get out", 22, Ui.INK, HORIZONTAL_ALIGNMENT_CENTER)
	elif me.climbing != 0:
		_text(Vector2(s.x * 0.5, y), "W: up     S: down     Space: jump off", 22, Ui.INK, HORIZONTAL_ALIGNMENT_CENTER)
	elif not me.hook.is_empty() and me.hook["hang"]:
		var can := int(me.hook["tree"]) >= 0
		_text(Vector2(s.x * 0.5, y), "Space: leap off     C: let go" + ("     B: build a tree house here" if can else ""), 22, Ui.INK, HORIZONTAL_ALIGNMENT_CENTER)
	elif not t.is_empty():
		if t["text"] != "":
			_keyline(s, y, "E", t["text"])
		if t["long"] != "":
			_keyline(s, y + (40.0 if t["text"] != "" else 0.0), "E", "hold to " + t["long"])
		if me.hold > 0.0:
			face.draw_arc(s * 0.5, 34, -PI / 2, -PI / 2 + TAU * me.hold, 40, Ui.ACID, 7.0)
	if _note[2] > 0.0:
		_text(Vector2(s.x * 0.5, s.y * (0.73 if me.building == "" else 0.6)), _note[0], 25, Color(Ui.ACID if _note[1] else Ui.AMBER, minf(1.0, _note[2] * 2.0)), HORIZONTAL_ALIGNMENT_CENTER)


## The inside of the Stranger's face, closing on you from both sides.
func _draw_jaws(s: Vector2, me: Node3D) -> void:
	if me.held_by() == null:
		return
	var k: float = clampf(me._jaws / 0.35, 0.0, 1.0) * (0.72 + 0.1 * sin(_t * 9.0) + minf(me._jaws * 0.05, 0.2))
	var deep := s.x * 0.23 * k
	for side: float in [-1.0, 1.0]:
		var edge := 0.0 if side < 0.0 else s.x
		var gum := PackedVector2Array([Vector2(edge, 0)])
		for i in 13:
			var y := s.y * i / 12.0
			gum.append(Vector2(edge - side * deep * (0.55 + 0.45 * sin(PI * i / 12.0) + 0.04 * sin(i * 2.7 + _t * 6.0)), y))
		gum.append(Vector2(edge, s.y))
		face.draw_colored_polygon(gum, Color(0.16, 0.012, 0.012, 0.96))
		for i in 11:
			var y := s.y * (i + 0.6) / 12.0
			var x := edge - side * deep * (0.5 + 0.45 * sin(PI * (i + 0.6) / 12.0))
			var l := s.x * (0.075 if i % 3 == 1 else 0.05) * k
			face.draw_colored_polygon(PackedVector2Array([Vector2(x, y - s.y * 0.03), Vector2(x - side * l, y + s.y * 0.012 * sin(i * 2.0)), Vector2(x, y + s.y * 0.03)]), Color(0.78, 0.7, 0.52))


## The things you can build, along the bottom, with what each one costs.
func _draw_building(s: Vector2, me: Node3D, v: Dictionary) -> void:
	var n: int = game.build_order().size()
	var w := minf(196.0, (s.x - 40.0) / n)
	var x := s.x * 0.5 - n * w * 0.5
	var y := s.y - 268.0
	for i in n:
		var k: String = game.build_order()[i]
		var d: Dictionary = GD.BUILD[k]
		var on: bool = me.building == k
		var cost: int = me.build_cost() if on else GD.build_cost(k)
		var rich: bool = game.wood_of(me.id) >= cost
		_box(Rect2(x + i * w + 4, y, w - 8, 66), Color(0.24, 0.3, 0.14, 0.9) if on else Color(0.02, 0.03, 0.03, 0.65))
		if on:
			face.draw_rect(Rect2(x + i * w + 4, y, w - 8, 66), Ui.ACID, false, 2.0)
		_text(Vector2(x + i * w + 16, y + 28), "%d  %s" % [i + 1, d["name"]], 21 if w > 190.0 else 18, Ui.INK if on else Ui.DIM)
		_text(Vector2(x + i * w + 16, y + 53), "%d wood" % cost, 17, Ui.ACID if rich else Ui.RED)
	if not me.picking:
		_text(Vector2(s.x * 0.5, y - 48), GD.BUILD[me.building]["info"], 20, Ui.INK, HORIZONTAL_ALIGNMENT_CENTER)
	if me.build_why != "":
		_text(Vector2(s.x * 0.5, y - 18), me.build_why, 22, Ui.AMBER, HORIZONTAL_ALIGNMENT_CENTER)
	else:
		var how := "Click to build it"
		if me.picking:
			how = "W: higher     S: lower     " + how
		elif not GD.BUILD[me.building]["tree"]:
			how += "     R: turn it"
		elif me.building in ["zip", "rzip"] and me._spot.has("way"):
			var down: int = (me._spot["way"].get("clear", []) as Array).size()
			how = "%d metres%s     " % [int(me._spot["long"]), "" if down == 0 else (", and a tree comes down for it" if down == 1 else ", and %d trees come down for it" % down)] + how
		_text(Vector2(s.x * 0.5, y - 18), how + "     B: stop", 22, Ui.ACID, HORIZONTAL_ALIGNMENT_CENTER)
	if me.picking:
		_draw_height(s, me)


## How high the tree house will be, next to a tree and a Clockjaw of the same size.
func _draw_height(s: Vector2, me: Node3D) -> void:
	var foot := s.y * 0.565
	var one := s.y * 0.41 / 15.0                 # a metre
	var x := s.x * 0.635 + 26.0
	var top: float = game.world.highest(me._pick_tree) if me._pick_tree >= 0 else GD.TREE_HIGH
	_box(Rect2(x - 26, foot - one * 15.6 - 44, 320, one * 15.6 + 128), Color(0.02, 0.03, 0.03, 0.72))
	_text(Vector2(x - 10, foot - one * 15.6 - 14), "HOW HIGH?", 22, Ui.INK)
	var bar := x + 26.0
	var up := func(m: float) -> float: return foot - m * one
	face.draw_rect(Rect2(bar - 9, up.call(top), 18, (top - GD.TREE_SAFE) * one), Color(0.3, 0.75, 0.35, 0.55))
	face.draw_rect(Rect2(bar - 9, up.call(GD.TREE_SAFE), 18, (GD.TREE_SAFE - GD.TREE_LOW) * one), Color(0.95, 0.3, 0.15, 0.6))
	face.draw_rect(Rect2(bar - 9, up.call(GD.TREE_LOW), 18, GD.TREE_LOW * one), Color(0.4, 0.4, 0.4, 0.3))
	for m: int in [3, 6, 9, 12]:
		if m <= top:
			face.draw_line(Vector2(bar - 14, up.call(m)), Vector2(bar + 14, up.call(m)), Color(1, 1, 1, 0.5), 1.5)
			_text(Vector2(bar - 18, up.call(m) + 6), str(m), 15, Ui.DIM, HORIZONTAL_ALIGNMENT_RIGHT)
	# the tree, with the house in it
	var tx := bar + 78.0
	face.draw_line(Vector2(tx, foot), Vector2(tx, up.call(top + 1.3)), Color(0.42, 0.3, 0.2), 9.0)
	face.draw_colored_polygon(PackedVector2Array([Vector2(tx - 30, up.call(top + 1.0)), Vector2(tx + 30, up.call(top + 1.0)), Vector2(tx, up.call(15.6))]), Color(0.16, 0.3, 0.14))
	var h: float = snappedf(me.high, 0.1)
	var low := h < GD.TREE_SAFE
	var c: Color = Ui.RED if low else Ui.ACID
	var wide := 30.0 if me.building == "bigtree" else 21.0
	var fy: float = up.call(h)
	face.draw_rect(Rect2(tx - wide, fy - one * 1.6, wide * 2.0, one * 1.6), Color(0.62, 0.45, 0.27))
	face.draw_colored_polygon(PackedVector2Array([Vector2(tx - wide - 6, fy - one * 1.6), Vector2(tx + wide + 6, fy - one * 1.6), Vector2(tx, fy - one * 2.9)]), Color(0.38, 0.27, 0.17))
	face.draw_rect(Rect2(tx - 5, fy - one * 1.3, 10, one * 1.0), Color(1.0, 0.8, 0.4))
	face.draw_line(Vector2(bar - 14, fy), Vector2(tx - wide, fy), c, 3.0)
	face.draw_colored_polygon(PackedVector2Array([Vector2(bar + 12, fy), Vector2(bar + 26, fy - 9), Vector2(bar + 26, fy + 9)]), c)
	# and him
	var ax := tx + 104.0
	var dark := Color(0.52, 0.12, 0.08, 0.95)
	for side: float in [-1.0, 1.0]:
		face.draw_line(Vector2(ax + side * 13, foot), Vector2(ax + side * 5, up.call(6.4)), dark, 5.0)
		face.draw_line(Vector2(ax + side * 7, up.call(9.6)), Vector2(ax + side * 24, up.call(6.6)), dark, 4.0)
		face.draw_line(Vector2(ax + side * 24, up.call(6.6)), Vector2(ax + side * 20, up.call(3.6)), dark, 4.0)
		face.draw_circle(Vector2(ax + side * 12, up.call(12.9)), 7.0, dark)
	face.draw_line(Vector2(ax, up.call(6.2)), Vector2(ax, up.call(10.4)), dark, 13.0)
	face.draw_circle(Vector2(ax, up.call(11.6)), 1.35 * one, dark)
	face.draw_circle(Vector2(ax, up.call(11.6)), 1.0 * one, Color(0.93, 0.86, 0.7))
	face.draw_line(Vector2(ax, up.call(11.6)), Vector2(ax, up.call(12.3)), Color(0.1, 0.08, 0.06), 2.5)
	face.draw_line(Vector2(ax, up.call(11.6)), Vector2(ax + 0.5 * one, up.call(11.3)), Color(0.1, 0.08, 0.06), 2.5)
	face.draw_line(Vector2(x - 14, foot), Vector2(x + 282, foot), Color(0.5, 0.42, 0.3), 3.0)
	_text(Vector2(x - 10, foot + 36), "%.1f m   %d wood" % [h, me.build_cost()], 25, c)
	_text(Vector2(x - 10, foot + 66), "Clockjaw can reach in!" if low else ("Too high for him, and for Long Legs" if h >= GD.TREE_LEGS else "Too high for Clockjaw"), 17, Ui.INK)


## The one thing to do now: [title, how, colour, where (or nothing)]
func _advice(v: Dictionary, me: Node3D) -> Array:
	var s: Dictionary = game.st
	var here := me.global_position
	var ins: bool = me.inside()
	var p: Dictionary = v["pack"]
	if Net.silence() > 3.0:          # a friend: the Wi-Fi has gone quiet, or the host's game has stopped
		return ["NO WORD FROM THE HOST", "%d seconds. Waiting for the Wi-Fi..." % int(Net.silence()), Ui.RED]
	if v["bed"] != 0:
		return ["GOOD NIGHT" if s["sleep"] else "IN BED", "Waiting for everybody to lie down. E gets you up." if not s["sleep"] else "Sleep tight...", Ui.INK]
	if City.here(here):
		return _city_advice(v, me)
	if me.deep():
		return _cave_advice(v, me)
	var safe: int = game.shelter_at(here)
	var big: Node3D = game.boss()
	if big and not ins:
		return _boss_advice(big, me, safe)
	var near: Node3D = null
	var d := INF
	for uid: int in game.foes:
		var f: Node3D = game.foes[uid]
		var dist := f.global_position.distance_to(here)
		if f.kind == "clockjaw" and dist < d:
			d = dist
			near = f
		if f.kind == "faker" and f.mode in [1, 2] and dist < 22.0 and safe == 0:
			return ["THAT TREE IS ALIVE!", "Shoot it, chop it, or run (but running is loud)", Ui.RED]
	if me.held_by() != null:
		return ["IT'S SWALLOWING YOU!", "Shoot it or chop it, now!", Ui.RED]
	var beast: Node3D = null
	var bd := INF
	for uid: int in game.foes:                  # the other creatures: the nearest one that's after somebody
		var f: Node3D = game.foes[uid]
		var dist := f.global_position.distance_to(here)
		var far: float = {"searchlight": 60.0, "worm": 14.0, "longlegs": 45.0, "stag": 45.0, "digger": 16.0}.get(f.kind, 30.0)
		var on: bool = f.mode in [2, 3, 5] or (f.kind == "digger" and f.mode == 1) or (f.kind == "bigfoot" and f.mode == 0 and dist < 14.0)
		if f.kind == "searchlight":
			on = f.mode == 3
		if GD.BEASTS.has(f.kind) and on and dist < far and dist < bd:
			bd = dist
			beast = f
	if beast and not ins and (safe == 0 or beast.kind == "longlegs") and not (near and near.mode == 3 and d < 40.0):
		return [GD.BEASTS[beast.kind]["title"], GD.BEASTS[beast.kind]["tip"], Ui.RED if beast.mode != 0 else Ui.AMBER]
	if near and not ins:
		if near.mode == 8 and d < 30.0 and safe != 0:
			return ["IT'S REACHING IN!", "Get to the far side of the tree, or down the ladder", Ui.RED]
		if near.mode in [3, 5] and d < 70.0 and safe != 0 and game.low(safe):
			return ["TOO LOW! IT CAN REACH IN HERE", "Keep still. If its face comes in, go round the tree.", Ui.RED]
		if near.mode == 6 and d < 26.0:
			return ["IT'S STEPPING ON THE HUT!", "Get out!" if safe != 0 else "Get back!", Ui.RED]
		if near.mode == 3 and d < 70.0:
			if safe != 0:
				return ["KEEP STILL. IT CAN'T GET IN.", "Don't make a sound", Ui.AMBER]
			if me.loud > 0.5:
				return ["IT'S CHASING YOU!", "It follows the noise. Get to a hut, or stop and crouch (C)", Ui.RED]
			return ["CROUCH AND KEEP STILL", "It's going to the last noise it heard. Sneak away from there.", Ui.RED]
		if near.mode == 5 and d < 30.0 and safe != 0:
			return ["SHHH...", "It's right outside, listening", Ui.RED]
		if near.mode == 1 and d < 60.0:
			return ["THE TICKING STOPPED", "It heard something. Hold C and keep still.", Ui.AMBER]
		if near.mode in [2, 4] and d < 40.0:
			return ["IT HEARD SOMETHING", "Hold C and sneak away. Don't run.", Ui.AMBER]
		_near_him = d < (33.0 if _near_him else 25.0)
		if _near_him:
			return ["CLOCKJAW IS CLOSE", "It's blind. Hold C to sneak: it can't hear you crouching.", Ui.AMBER]
	if v["hp"] < 45.0 and p["medikit"] > 0:
		return ["YOU'RE HURT", "Press T to use a medikit", Ui.AMBER]
	for who: int in game.vit:
		if who != me.id and game.vit[who]["dead"] and game.people_nodes.has(who):
			return ["%s IS DOWN" % Net.player_name(who).to_upper(), "Hold E next to them with a medikit" if p["medikit"] > 0 else ("You need a medikit. The man in the bunker sells them." if not game.shut() else "You need a medikit, and the bunker's shut until morning. Try the scrap heaps."), Ui.RED, game.people_nodes[who].global_position if p["medikit"] > 0 else lift_at(here)]
	if ins:
		if s["hour"] >= GD.SHUT_WARN:
			return ["HE'S CLOSING!", "%d seconds. Take the elevator up." % int(maxf(0.0, GD.SHUT_FROM - s["hour"]) / 14.0 * GD.DAY_LEN), Ui.AMBER, Vector3(0, -13.0, 0)]
		if not game.st["jobs"]["ready"].is_empty():
			return ["GET PAID FOR YOUR MISSION", "Press E at the board", Ui.ACID, Missions.BOARD]
		if CaveLife.pieces(v) > 0:
			return ["SELL YOUR ORE", "%d scrap for all of it. Press E at the counter, and look under Caves" % CaveLife.worth(v), Ui.ACID, Bunker.SHOP]
		if game.plane != null and goals.now == "plane" and int(s["plane"]["bat"]) + int(p.get("battery", 0)) < 2 and p["scrap"] >= game.plane._price():
			return ["BUY A BATTERY", "%d scrap. The old plane needs %s." % [game.plane._price(), "one more" if int(s["plane"]["bat"]) + int(p.get("battery", 0)) == 1 else "two"], Ui.ACID, Bunker.SHOP]
		if Settings.goals and not Goals.done("mission") and (game.st["jobs"]["on"] as Array).is_empty() and Goals.done("shop"):
			return ["LOOK AT THE BOARD", "The man in the mask has a mission for you. Press E", Ui.ACID, Missions.BOARD]
		if p["scrap"] >= 4:
			return ["SPEND YOUR SCRAP", "Press E at the counter", Ui.ACID, Bunker.SHOP]
		return ["THE BUNKER", "Bring scrap from the forest and he'll sell you things", Ui.INK]
	var home := Vector3.INF
	var bed := INF
	for id: int in game.builds:
		var b: Dictionary = game.builds[id]
		if GD.BUILD[b["kind"]]["safe"] and here.distance_to(b["pos"]) < minf(bed, 800.0):
			bed = here.distance_to(b["pos"])
			home = b["pos"]
	if int(s["heads"]) > 0:
		for id: int in game.builds:
			if game.builds[id]["kind"] in ["hut", "house"] and not game.builds[id].get("head", false):
				return ["HANG UP ITS HEAD", "Press E at the door of a hut, and creatures keep away", Ui.ACID, game.builds[id]["pos"]]
		return ["BUILD A HUT FOR ITS HEAD", "%d wood. With The Swallower's head on it, creatures keep away." % GD.BUILD["hut"]["cost"], Ui.ACID]
	if game.plane != null and (me.riding == game.plane.RIDE or int(s["plane"]["mode"]) == 1):          # (you're in it: that comes before going to bed)
		return _plane_advice(p, me)
	if game.bedtime():
		if home != Vector3.INF:
			return ["GO TO BED", "Press E on a bed, and the night goes by", Ui.INK, home]
		if p["wood"] >= int(GD.BUILD["hut"]["cost"]):
			return ["BUILD A HUT, QUICK", "Press B, then click", Ui.AMBER]
		return ["IT'S DARK", "The bunker's shut. Keep crouching (C), and chop wood for a hut if it's quiet.", Ui.AMBER]
	if game.boss_day() and s["hour"] < GD.SWALLOWER["until"] and s["boss"]["came"] != s["day"]:
		return ["SOMETHING HUGE IS COMING", "The ground's shaking. Get your harpoon and your axe ready!", Ui.RED]
	for i: int in s["crash"]:                   # somebody who's crashed, close enough to see
		var who: Dictionary = game.world.trucks[i]
		if int(s["crash"][i]["s"]) == 0 and here.distance_to(who["driver"]) < 32.0:
			if p["medikit"] > 0:
				return ["SOMEBODY'S HURT", "Hold E next to them: they need a medikit", Ui.AMBER, who["driver"]]
			if here.distance_to(who["driver"]) < 12.0:
				return ["SOMEBODY'S HURT", "They need a medikit: 7 scrap, from the man in the mask. Come back with one!", Ui.AMBER]
		if int(s["crash"][i]["s"]) == 0 and here.distance_to(who["pos"]) < 16.0:
			return ["THERE'S NOBODY IN IT", "Follow the footprints", Ui.AMBER]
	var fly := _plane_advice(p, me)
	if not fly.is_empty():
		return fly
	var work: Array = game.jobs.advice(here)
	if not work.is_empty():
		return work
	if CaveLife.pieces(v) >= game.deep.ore_max(me.id) * 0.6 and not game.shut():
		return ["SELL YOUR ORE", "The man in the mask pays %d scrap for what you've got" % CaveLife.worth(v), Ui.ACID, lift_at(here)]
	if game.prints.near_trail >= 0:
		return ["TIRE TRACKS", "Two lines: a truck. Follow them!" if game.world.trucks[game.prints.near_trail]["kind"] == "truck" else "One line: a motorbike. Follow it!", Ui.ACID, game.prints.near_at]
	if home == Vector3.INF:
		if p["wood"] >= int(GD.BUILD["hut"]["cost"]):
			return ["BUILD A HUT", "Press B. Where it's green it fits: click. R turns it.", Ui.ACID]
		if me.held != "axe":
			return ["CHOP DOWN TREES FOR WOOD", "Press 1 for the axe. %d of %d wood for a hut." % [p["wood"], GD.BUILD["hut"]["cost"]], Ui.INK]
		return ["CHOP DOWN A TREE", "Hold the mouse button. It's noisy! %d of %d wood for a hut." % [p["wood"], GD.BUILD["hut"]["cost"]], Ui.INK]
	if book.secret_count() >= 13 and game.up(me.id, "gold") == 0 and fmod(_t, 24.0) < 12.0:
		return ["FIND THE TREASURE", "Page 14 of your creature book has a map (J)", Ui.ACID]
	if Settings.goals:
		var try_ := goals.next(me, v)
		if not try_.is_empty():
			return try_
	if p["scrap"] >= 14 and s["hour"] < GD.SHUT_WARN - 0.5:
		return ["BUY OR UPGRADE SOMETHING", "Take the elevator down: press the big red button", Ui.ACID, lift_at(here)]
	var at := nearest_scrap(here)
	if at != Vector3.INF:
		return ["LOOK FOR SCRAP", "It glints. The man in the mask sells things and upgrades for it.", Ui.INK, at]
	return ["STAY ALIVE", "More scrap turns up in the morning", Ui.INK]


## The nearest of these places ([] = none).
static func _nearest(here: Vector3, list: Array) -> Array:
	var best: Array = []
	for p: Vector3 in list:
		if best.is_empty() or here.distance_to(p) < here.distance_to(best[0]):
			best = [p]
	return best


## The one thing to do now, in the dead city.
func _city_advice(v: Dictionary, me: Node3D) -> Array:
	var p: Dictionary = v["pack"]
	var s: Dictionary = game.st["city"]
	var city: City = game.world.city
	var here := me.global_position
	var up := City.high_up(here)
	var h: float = game.st["hour"]
	var ladder := _nearest(here, city.ladders.map(func(l: Dictionary) -> Vector3: return Builds.world(l, Vector3(0, 0, 1.0))))
	var g: Node3D = game.life.giant()
	if me.riding == game.plane.RIDE or int(game.st["plane"]["mode"]) == 1:
		return _plane_advice(p, me)
	var beds: Array = []
	for b: Dictionary in game.builds.values():
		if GD.BUILD[b["kind"]]["safe"] and City.here(b["pos"]):
			beds.append(b["pos"])
	var home := _nearest(here, beds)
	if g != null and not game.life.clean():
		var d := g.global_position.distance_to(here)
		var at := g.global_position
		match int(g.mode):
			5: return ["BURN HIM, QUICK!", "The flamethrower, or throw flares at him (N), before he gets up again", Ui.RED, at]
			7, 6: return ["HE'S BURNING!", "Get back, and watch", Ui.ACID]
			2:
				if d < 17.0 and here.y < 3.0:
					return ["GET BACK!", "Away from the barrels, and then shoot one: they all blow up at once", Ui.RED]
				return ["SHOOT A BARREL!", "They all go up at once. (Or light the fuse with E, and run.)", Ui.ACID, _nearest(here, city.ring)[0]]
			3, 4:
				if int(s["giant"]) == 1:
					var shots := 0
					for w: String in v["guns"]:
						shots += int(v["ammo"].get(w, 0)) + int(me.mags.get(w, 0))
					if shots == 0:
						return ["NO BULLETS LEFT!", "Climb up to a survivor and buy ammo. The giant stays hurt", Ui.RED] + _nearest(here, city.traders.map(func(t: Dictionary) -> Vector3: return t["pos"]))
					return ["SHOOT THE GIANT!", "Aim for his head, and keep moving", Ui.RED, at]
				if d < 60.0:
					return ["THE GIANT'S AFTER YOU!", "You can't hurt him yet. Run, or get up on a high roof", Ui.RED] + (_nearest(here, city.ladders.filter(func(l: Dictionary) -> bool: return float(l["high"]) > 8.0 and Vector2(l["pos"].x - at.x, l["pos"].z - at.z).length() > minf(d, 20.0)).map(func(l: Dictionary) -> Vector3: return Builds.world(l, Vector3(0, 0, 1.0)))) if not up else [])
			1, 8:
				if d < (45.0 if home.is_empty() or not game.bedtime() else (14.0 if not up else 0.0)):
					return ["THE GIANT'S WALKING ABOUT", "Keep out of his way. He goes back to sleep in the morning", Ui.AMBER] + (ladder if not up else [])
	if not up and me.climbing == 0:
		for f: Node3D in game.foes.values():
			if f.kind == "zombie" and f.mode == 3 and f.global_position.distance_to(here) < 16.0:
				return ["ZOMBIES!", "They can't climb: get up a yellow ladder. Shoot their heads, or burn them", Ui.RED] + ladder
	if v["hp"] < 45.0 and p["medikit"] > 0:
		return ["YOU'RE HURT", "Press T to use a medikit", Ui.AMBER]
	for who: int in game.vit:
		if who != me.id and game.vit[who]["dead"] and game.people_nodes.has(who):
			return ["%s IS DOWN" % Net.player_name(who).to_upper(), "Hold E next to them with a medikit" if p["medikit"] > 0 else "You need a medikit. The survivors sell them.", Ui.RED, game.people_nodes[who].global_position]
	var roof: Dictionary = game.Roofs.mine(game, here)
	var clean: bool = game.life.clean()
	if game.bedtime() and not home.is_empty():
		return ["GO TO BED", "Press E on a bed, and the night goes by", Ui.INK, home[0]]
	if h > 18.2 and not up and not clean:
		return ["GET OFF THE STREET!", "At night they RUN. Climb a yellow ladder", Ui.RED] + ladder
	for i in 3:                                   # somebody's following you
		if int(s["people"][i]) == me.id:
			var to: Array = home + city.traders.map(func(t: Dictionary) -> Vector3: return t["pos"])
			return ["BRING %s TO SAFETY" % str(game.life.NAMES[i]).to_upper(), "Up to a survivors' place, or to the roof with your hut on it", Ui.ACID] + _nearest(here, to)
	if home.is_empty():                           # first of all: somewhere to sleep
		var enough := int(p["wood"]) >= int(GD.BUILD["hut"]["cost"])
		var looked: bool = city.junk.any(func(j: Dictionary) -> bool: return j["pos"].y > 2.0 and city.junk.find(j) in s["broke"])          # (been up there already: it's only wood that's missing)
		if not up and (enough or not looked):
			var first: Array = city.houses.filter(func(e: Dictionary) -> bool: return e.get("first", false))
			var l: Dictionary = city.ladders[city.houses.filter(func(e: Dictionary) -> bool: return e["kind"] in ["roof", "loft"]).find(first[0])]
			return ["CLIMB UP ON A ROOF", "Zombies can't climb. Yellow ladders go up", Ui.ACID, Builds.world(l, Vector3(0, 0, 1.0))]
		if enough:
			return ["BUILD A HUT UP HERE", "Press B. Where it's green it fits: click. R turns it.", Ui.ACID]
		var wood := _nearest(here, range(city.junk.size()).filter(func(i: int) -> bool: return not i in s["broke"]).map(func(i: int) -> Vector3: return city.junk[i]["pos"] + (Vector3.ZERO if absf(city.junk[i]["pos"].y - here.y) < 1.0 else Vector3(0, 40, 0))))
		if not wood.is_empty() and wood[0].y > 30.0:
			wood[0].y -= 40.0
		return ["YOU NEED WOOD FOR A HUT", "Break up old furniture: hold E. %d of %d" % [p["wood"], GD.BUILD["hut"]["cost"]], Ui.INK] + wood
	if clean:
		return ["THE CITY'S YOURS", "No more zombies. Build what you like on the roofs, or fly home", Ui.ACID]
	if game.is_night():
		return ["WAIT FOR MORNING", "They're fast in the dark, and the giant's awake. Stay up here.", Ui.INK]
	if atlas.met.is_empty():
		return ["SOMEBODY LIVES UP THERE", "Survivors. Climb up and trade with them", Ui.ACID] + _nearest(here, city.traders.map(func(t: Dictionary) -> Vector3: return t["pos"]))
	if not "flamer" in v["guns"]:
		return ["FIND THE FLAMETHROWER", "It's at the back of the army truck. Zombies can't stand fire!", Ui.ACID, city.arms["flamer"]]
	for i in 3:
		if int(s["people"][i]) == 0 and here.distance_to(city.lost[i]["pos"]) < 45.0:
			return ["SOMEBODY'S CALLING FOR HELP", "Hold E next to them, and they'll follow you", Ui.AMBER, city.lost[i]["pos"]]
	var set_: int = (s["ring"] as Array).count(1)
	var fuel := int(p.get("fuel", 0))
	for id: int in game.vit:
		if id != me.id:
			fuel += int(game.vit[id]["pack"].get("fuel", 0))
	if fuel == 0 or (set_ + fuel < 6 and int(p.get("fuel", 0)) < game.pack_max(me.id, "fuel")):
		var left := range(city.cans.size()).filter(func(i: int) -> bool: return not i in s["cans"])
		if left.is_empty():
			return ["YOU NEED MORE FUEL", "%d of 6 barrels. Ben and Kim sell fuel cans, and more turn up in the morning" % (set_ + fuel), Ui.INK, city.traders[1]["pos"]]
		return ["COLLECT FUEL CANS", "For a ring of six barrels round the giant: %d of 6" % (set_ + fuel), Ui.ACID] + _nearest(here, left.map(func(i: int) -> Vector3: return city.cans[i]))
	if int(p["scrap"]) < GD.BARREL:
		var heap := nearest_scrap(here)
		return ["PICK UP SCRAP", "Every barrel takes %d scrap as well. You've got %d." % [GD.BARREL, p["scrap"]], Ui.INK] + ([heap] if heap != Vector3.INF else [])
	var spots := range(6).filter(func(i: int) -> bool: return int(s["ring"][i]) == 0).map(func(i: int) -> Vector3: return city.ring[i])
	return ["RING THE GIANT WITH BARRELS", "He's asleep. Crouch (C), and hold E at each chalk mark: %d of 6" % set_, Ui.ACID] + _nearest(here, spots)


func _city_asides(v: Dictionary, me: Node3D) -> Array:
	var out: Array = []
	var h: float = game.st["hour"]
	var here := me.global_position
	if game.life.clean():
		return out
	if v["hp"] < 45.0 and int(v["pack"]["medikit"]) > 0:
		out.append(["You're hurt! Press T for a medikit", Ui.RED])
	if h > 16.8 and h <= 18.2:
		out.append(["It'll be dark soon. At night they run!", Ui.BLUE])
	var g: Node3D = game.life.giant()
	if g != null and int(g.mode) == 0 and not game.life.ring_closed() and City.local(here).distance_to(City.local(g.global_position)) < 26.0:
		out.append(["Quiet! Running and shooting wake him", Ui.RED])
	var many: int = game.foes.values().filter(func(f: Node3D) -> bool: return f.kind == "zombie" and f.mode == 4 and f.global_position.distance_to(here) < 24.0).size()
	if many > 0 and City.high_up(here):
		out.append(["%d of them %s waiting for you down there" % [many, "is" if many == 1 else "are"], Ui.AMBER])
	if h > GD.PLANE["until"] - 1.2 and h < GD.PLANE["until"] and here.distance_to(game.plane.global_position) < 40.0:
		out.append(["The plane can't fly in the dark: last chance today", Ui.AMBER])
	return out.slice(0, 2)


## At the airstrip: what's still wrong with the plane, or that it's ready.
func _plane_advice(p: Dictionary, me: Node3D) -> Array:
	var pl: Node3D = game.plane
	if pl == null:
		return []
	var s: Dictionary = game.st["plane"]
	var here := me.global_position
	if me.riding == pl.RIDE or int(s["mode"]) == 1:
		var who: Array = pl.missing()
		if int(s["mode"]) == 0:
			var why: String = pl.cant_go()
			if why != "":
				return ["YOU CAN'T TAKE OFF NOW", why, Ui.AMBER]
			return ["START THE ENGINES", ("Press Space. They're loud: Clockjaw will come, so everybody get in quickly!" if not game.in_city() else "Press Space, and it flies you home. It's loud: they'll come!"), Ui.ACID]
		if me.riding != pl.RIDE:
			return ["GET IN THE PLANE!", "It can't go without you. Press E at the door!", Ui.AMBER, pl.spot("door", 0)]
		if not who.is_empty():
			return ["WAITING FOR %s" % ", ".join(who.map(func(id: int) -> String: return Net.player_name(id).to_upper())), "Everybody has to be in the plane", Ui.AMBER]
		return ["HOLD ON!", "The engines are warming up. Off in %d..." % ceili(maxf(1.0, float(GD.PLANE["warm"]) - pl.t)), Ui.ACID]
	var far := 17.0
	if _by_plane:                                # (it sends you off for scrap: until you've got to the old truck, that isn't leaving. Or you'd walk to and fro for ever)
		far = 34.0
		var last: int = game.world.trucks.size() - 1
		if last >= 0 and game.world.trucks[last].has("strip") and not last in game.st["loads"]:
			far = maxf(far, pl.global_position.distance_to(back_of(game.world.trucks[last])) + 14.0)
	_by_plane = here.distance_to(pl.global_position) <= far
	if not _by_plane:
		return []
	if pl.ready_to_fly():
		if Goals.done("plane"):                 # (you know all about it: the door says what E does)
			return []
		return ["IT'S READY TO FLY!", "Get in: press E at the door. Everybody has to come along.", Ui.ACID, pl.spot("door", 0)]
	var todo: Array = pl.left()
	todo.sort_custom(func(a: Array, b: Array) -> bool: return here.distance_squared_to(pl.spot(a[0], a[1])) < here.distance_squared_to(pl.spot(b[0], b[1])))
	for e: Array in todo:                       # the nearest thing you've got what it takes for
		if e[0] == "battery" and int(p.get("battery", 0)) > 0:
			return ["FIX THE OLD PLANE", "Put the battery in: there's a hatch in its nose. " + pl.to_do(), Ui.ACID, pl.spot("battery", 0)]
		if e[0] != "battery" and int(p["scrap"]) >= int(GD.PLANE[e[0]]):
			return ["FIX THE OLD PLANE", "Hold E on the %s (%d scrap). %s" % ["hole" if e[0] == "patch" else "broken engine", GD.PLANE[e[0]], pl.to_do()], Ui.ACID, pl.spot(e[0], e[1])]
	if todo.all(func(e: Array) -> bool: return e[0] == "battery"):
		var bat: int = todo.size() * pl._price()
		var more := nearest_scrap(here)
		if int(p["scrap"]) < bat and more != Vector3.INF:
			return ["IT ONLY NEEDS BATTERIES", "%s. The man in the mask sells them: that's %d scrap, and you've got %d." % [pl.to_do(), bat, p["scrap"]], Ui.AMBER, more]
		return ["IT ONLY NEEDS BATTERIES", "%s. The man in the mask sells them: %d scrap each." % [pl.to_do(), pl._price()], Ui.AMBER, lift_at(here)]
	var need := 99                              # not enough scrap: where's some more?
	for e: Array in todo:
		if e[0] != "battery":
			need = mini(need, int(GD.PLANE[e[0]]))
	var words := "%s. You need %d scrap for the next bit, and you've got %d. " % [pl.to_do(), need, p["scrap"]]
	var n: int = game.world.trucks.size() - 1
	if n >= 0 and game.world.trucks[n].has("strip") and not n in game.st["loads"]:
		return ["YOU COULD FIX THE OLD PLANE", words + "There's some in that old truck!", Ui.AMBER, back_of(game.world.trucks[n])]
	var heap := nearest_scrap(here)
	return ["YOU COULD FIX THE OLD PLANE", words + "Look for some more.", Ui.AMBER] + ([heap] if heap != Vector3.INF else [])


## Where to point for the elevator: its door first (there are bars on the other three sides), and then inside.
static func lift_at(here: Vector3) -> Vector3:
	return Vector3(0, 0, 1.0) if absf(here.x) < 1.6 and here.z > -2.0 and here.z < 5.0 else Vector3(0, 0, 3.6)


## Where you stand to get at what's in the back of a truck.
static func back_of(e: Dictionary) -> Vector3:
	return (e["pos"] as Vector3) + Vector3(0, 0, 3.1).rotated(Vector3.UP, e["yaw"])


## The nearest heap of scrap that's still there (INF = there are none).
func nearest_scrap(here: Vector3) -> Vector3:
	var at := Vector3.INF
	for i in game.world.scrap_spots.size():
		var q: Vector3 = game.world.scrap_spots[i]
		if City.here(q) and not game.life.clean() and City.local(q).distance_to(City.SQUARE) < 24.0:          # (not right beside the giant)
			continue
		if not game.got.has(i) and here.distance_to(q) + (4.0 * absf(q.y - here.y) if City.here(q) else 0.0) < here.distance_to(at) + (4.0 * absf(at.y - here.y) if at != Vector3.INF and City.here(at) else 0.0):          # (up on another roof counts as further away)
			at = q
	return at if here.distance_to(at) < 800.0 else Vector3.INF          # (never one in the other place)


## Good to know, but no reason to stop what you're doing: small lines under the big one.
func _asides(v: Dictionary, me: Node3D) -> Array:
	var out: Array = []
	var here := me.global_position
	if me.inside() or v["bed"] != 0 or game.boss() != null:
		return out
	if me.deep():
		if v["hp"] < 55.0 and int(v["pack"]["medikit"]) > 0:
			out.append(["You're hurt! Press T", Ui.RED])
		var g: String = me.gun()
		if g != "" and me.reserve(g) == 0 and int(me.mags.get(g, 0)) <= 3:
			out.append(["Nearly out of bullets for this one", Ui.AMBER])
		return _mission_lines(out).slice(0, 2)
	if City.here(here):
		return _city_asides(v, me)
	var safe: int = game.shelter_at(here)
	for uid: int in game.foes:
		var f: Node3D = game.foes[uid]
		var d := f.global_position.distance_to(here)
		if f.kind == "clockjaw" and f.mode in [0, 2, 4] and d < 60.0 and out.is_empty() and (d >= 40.0 or (f.mode == 0 and not _near_him)):
			out.append(["Clockjaw is about. Walk or crouch: don't run, don't chop." if f.mode == 0 else "Clockjaw heard something. Walk or crouch, and keep away from there.", Ui.AMBER])
	for uid: int in game.foes:                  # somebody's standing there...
		var f: Node3D = game.foes[uid]
		if f.kind == "stranger" and f.mode == 0 and safe == 0 and f.global_position.distance_to(here) < 34.0 and me.aim_dir().dot((f.global_position - here).normalized()) > 0.8:
			out.append(["Is that a person? Look at the face before you go any closer." if BookPages.knows("stranger") else "Somebody's over there, waving at you. Do you know them?", Ui.INK])
	var h: float = game.st["hour"]
	if h >= 17.8 and h < GD.BED_FROM:
		var home: bool = game.builds.values().any(func(b: Dictionary) -> bool: return GD.BUILD[b["kind"]]["safe"])
		out.append(["It'll be dark soon. " + ("Start going back to your bed." if home else "Build a hut to sleep in!"), Ui.BLUE])
	var g: String = me.gun()
	if g != "" and me.reserve(g) == 0 and int(me.mags.get(g, 0)) <= 4 and me.riding == 0:
		out.append(["Nearly out of bullets. The man in the mask sells ammo: 4 scrap.", Ui.AMBER])
	if int(v["pack"]["wood"]) >= game.pack_max(me.id, "wood"):
		out.append(["Your pack's full of wood. Build something, or put some in a chest.", Ui.INK])
	var c: Dictionary = near_mouth(here)
	if not c.is_empty():
		out.append(["There's a cave: %s. Walk into the dark." % (c["name"] if game.st["deep"]["found"].has(c["i"]) else "cold air's coming out of it"), Color(0.62, 0.86, 1.0)])
	return _mission_lines(out).slice(0, 2)


## A cave's mouth close by ({} = none).
func near_mouth(here: Vector3) -> Dictionary:
	for c: Dictionary in game.world.caves.caves:
		if here.distance_to(c["door"]) < 22.0:
			return c
	return {}


## The missions you've taken, one after the other: how to do them, and how far you are.
func _mission_lines(out: Array) -> Array:
	var on: Array = game.st["jobs"].get("on", [])
	if not on.is_empty():
		var e: Dictionary = Missions.get_job(on[int(_t / 9.0) % on.size()])
		var n: Array = game.jobs.so_far(e)
		out.append(["Mission: %s%s" % [e["how"], "  (%d of %d)" % n if n[1] > 1 else ""], Color(1.0, 0.86, 0.55)])
	return out


## Down in a cave: the one thing to do now.
func _cave_advice(v: Dictionary, me: Node3D) -> Array:
	var here := me.global_position
	var deep: Node = game.deep
	var caves: Caves = game.world.caves
	var c := caves.cave_at(here)
	var q := Caves.local(here)
	var way_out: Vector3 = caves.world(caves.caves[c]["e"] - Vector2(2.0, 0))
	var s: Dictionary = game.st["deep"]
	var ride: String = me.ride_kind()
	if ride == "cart":
		if me.rides.brake:
			return ["BRAKE! (S)", "There's a sharp turn. Lean into it with A or D", Ui.RED]
		return ["THE MINE CART", "W goes faster, S brakes, E gets you out", Ui.INK]
	var near: Node3D = null
	var bd := INF
	for f: Node3D in game.foes.values():
		if f.has_method("after") and f.after() and f.kind != "borer" and f.global_position.distance_to(here) < minf(bd, 30.0 if f.kind != "lurker" else 22.0):
			bd = f.global_position.distance_to(here)
			near = f
	if ride == "boat" or me.swimming():
		if near and near.kind == "lurker" or deep.rippling():
			return ["SOMETHING'S UNDER YOU!", "STOP rowing. Keep still until it's gone" if ride == "boat" else "Get out of the water!", Ui.RED]
		var there: Array = _nearest(here, caves.landings.map(func(l: Dictionary) -> Vector3: return l["boat"]))
		if ride == "boat":
			var l: int = me.rides.landing()
			if l >= 0 and me.rides._t > 6.0:
				return ["GET OUT HERE", "Press E", Ui.ACID, caves.landings[l]["pos"]]
			return ["ROW ACROSS THE LAKE", "W rows, A and D steer. Hold C to row without a sound", Ui.INK, caves.landings[2]["boat"] if int(s["boss"]) != 2 else there[0]]
		return ["SWIM TO THE SHORE", "Space pulls you up onto a landing", Ui.AMBER] + there
	if near:
		if near.kind == "hanger" and deep.overhead():
			return ["IT'S RIGHT ABOVE YOU!", "Shine your light straight up (F), or run!", Ui.RED]
		return [GD.BEASTS[near.kind]["title"], GD.BEASTS[near.kind]["tip"], Ui.RED]
	var b: Node3D = deep.boss()
	var hall: bool = c == Caves.BIG and q.distance_to(Caves.local(caves.hall)) < caves.hall_r + 5.0
	if b and hall and b.mode != 11:
		match b.mode:
			0:
				if float(s["wake"]) > 0.02:
					return ["SHHH... IT'S STIRRING", "%d%% awake. Every hit on a crystal wakes it a bit more." % int(float(s["wake"]) * 100.0), Ui.AMBER]
				return ["THE IRON DIGGER IS ASLEEP", "Dig its crystals, and it wakes up. Ready? Then dig!", Ui.INK]
			5: return ["SHOOT THE GLOWING HEART!", "It's at its back. Quick, before it gets loose!", Ui.ACID, b.global_position + Vector3(0, 0, 3.0).rotated(Vector3.UP, b.yaw)]
			3, 4: return ["IT'S CHARGING!", "Out of the way! If it hits a big crystal, it's stuck", Ui.RED]
			6, 7: return ["IT'S IN THE WALLS", "Listen where it is, and keep moving", Ui.RED]
			8: return ["IT'S COMING THROUGH THE WALL!", "Get away from the light!", Ui.RED]
			10: return ["SWITCH IT OFF!", "Hold E at the red lever at its back. %d seconds!" % maxi(0, int(b.left) if game.host else int(GD.BORER["stop"] - b._in)), Ui.ACID, b.lever()]
		var g: String = me.gun()
		if g == "" or me.reserve(g) == 0 and int(me.mags.get(g, 0)) == 0:
			return ["TAKE A GUN", "Your bullets only count at its heart, when it's stuck in a crystal", Ui.AMBER]
		return ["MAKE IT HIT A CRYSTAL", "Stand so that a big crystal is between you and it, and let it charge", Ui.RED] + _nearest(here, caves.pillars.map(func(e: Dictionary) -> Vector3: return e["pos"]))
	if v["hp"] < 45.0 and v["pack"]["medikit"] > 0:
		return ["YOU'RE HURT", "Press T to use a medikit", Ui.AMBER]
	for who: int in game.vit:
		if who != me.id and game.vit[who]["dead"] and game.people_nodes.has(who):
			return ["%s IS DOWN" % Net.player_name(who).to_upper(), "Hold E next to them with a medikit" if v["pack"]["medikit"] > 0 else "You need a medikit", Ui.RED] + ([game.people_nodes[who].global_position] if game.people_nodes[who].deep() else [])
	if not me.light_on and game.goggles.mode == 0:
		return ["IT'S PITCH DARK", "Press F for your flashlight", Ui.AMBER]
	if CaveLife.pieces(v) >= deep.ore_max(me.id):
		return ["YOUR BAG'S FULL OF ORE", "Take it to the man in the mask: he pays %d scrap for it" % CaveLife.worth(v), Ui.ACID, way_out]
	if game.is_night() and c != Caves.BIG:
		return ["IT'S NIGHT OUTSIDE", "More and more of them come out of the cracks. Go and find your bed!", Ui.AMBER, way_out]
	if not "pick" in v["guns"]:
		return ["YOU NEED A PICKAXE", "The man in the mask sells one for 12 scrap", Ui.INK, way_out]
	if c == Caves.BIG:
		for i in caves.lockers.size():
			if not i in s["opened"] and here.distance_to(caves.lockers[i]["pos"]) < 22.0:
				return ["LOOK IN THE LOCKERS", "The miners left their things behind", Ui.ACID, deep.in_front(i)]
	_ore_t -= 1
	if _ore_t <= 0:
		_ore_t = 45
		_ore_at = _ore_near(c, q)
	if _ore_at != Vector3.INF and not (hall and int(s["boss"]) != 2):
		return ["DIG FOR ORE", "Hit the rocks that shine with your pickaxe. %d of %d in your bag." % [CaveLife.pieces(v), deep.ore_max(me.id)], Ui.ACID, _ore_at]
	if c == Caves.BIG and int(s["boss"]) != 2:
		if hall:
			return ["THE CRYSTAL HALL", "Something's asleep in here...", Ui.INK]
		var on_rail := 0                            # (how far down the rails you are)
		for i in range(0, caves.rail.size(), 4):
			if Caves.local(caves.rail[i]).distance_squared_to(q) < Caves.local(caves.rail[on_rail]).distance_squared_to(q):
				on_rail = i
		if q.x < 252.0 and on_rail > 55 and on_rail < caves.rail.size() - 10 and q.distance_to(Vector2(240, 184)) > 9.0:
			return ["FOLLOW THE RAILS", "Down to the lower station. There's a cart back up there, too", Ui.ACID, caves.rail[mini(on_rail + 24, caves.rail.size() - 1)]]
		if q.x < 215.0 and q.y > 74.0:
			return ["TAKE THE MINE CART", "Press E next to it. It goes all the way down", Ui.ACID, caves.look.carts[0].global_position]
		if q.y > 165.0:
			return ["GET IN THE BOAT", "The crystals are on the other side of the lake", Ui.ACID, caves.landings[0]["boat"]]
		if here.distance_to(caves.island) < 13.0:
			return ["ROW ON", "To the other side of the lake", Ui.ACID, caves.landings[1]["boat"]]
		return ["GO ON", "There's a purple light at the end of the tunnel", Ui.ACID, caves.hall + Vector3(20, 0, -2)]
	if c == Caves.BIG:
		return ["THE SHIFT'S OVER", "The lift takes you up", Ui.INK, caves.cage if q.x > 200.0 else way_out]
	return ["NOTHING LEFT IN HERE", "There'll be new ore in a few days", Ui.INK, way_out]


var _ore_t := 0
var _ore_i := -1
var _ore_at := Vector3.INF

## The nearest rock with ore in it that you can walk to.
func _ore_near(c: int, q: Vector2) -> Vector3:
	var caves: Caves = game.world.caves
	var list: Array = (caves.caves[c]["ores"] as Array).filter(func(i: int) -> bool: return not game.deep.gone(i) and Caves.local(caves.ores[i]["pos"]).distance_to(q) < 60.0)
	list.sort_custom(func(a: int, b: int) -> bool: return Caves.local(caves.ores[a]["pos"]).distance_squared_to(q) < Caves.local(caves.ores[b]["pos"]).distance_squared_to(q))
	var stay := _ore_i in list                       # (it sticks to the one it said, or it would keep changing its mind half way)
	for i: int in ([_ore_i] if stay else []) + list.slice(0, 5):
		var at := Caves.local(caves.ores[i]["pos"])
		var way := caves.way(q, at)
		var long := 0.0
		for k in way.size() - 1:
			long += way[k].distance_to(way[k + 1])
		if not way.is_empty() and way[-1].distance_to(at) < 3.0 and long < (120.0 if i == _ore_i else 70.0):
			_ore_i = i
			return caves.ores[i]["pos"]
	_ore_i = -1
	return Vector3.INF


## You've tried something new.
func tried(k: String) -> void:
	var say := Goals.tick(k)
	if say != "":
		_book_note = [say, 6.0]
		Sfx.play2d("levelup", -4.0)


func _notice_tried() -> void:
	var me: Node3D = game.me
	if game.cars.has(me.riding) and me.seat == 0 and absf(game.cars[me.riding].speed) > 4.0:
		tried("drive")
	var in_: int = game.shelter_at(me.global_position)
	if in_ != 0 and game.builds[in_]["kind"] in ["bridge", "rbridge"]:
		tried("bridge")
	if BookPages.met_count() >= 5:
		tried("meet")
	var b: Dictionary = Profile.data["book"]
	if int(b.get("clockjaw", {}).get("escape", 0)) > 0:
		tried("escape")
	if int(b.get("swallower", {}).get("beat", 0)) > 0:
		tried("boss")
	if b.values().any(func(p: Dictionary) -> bool: return int(p.get("beat", 0)) > 0):
		tried("beat")


## L: everything there is to try, and what you've done.
func open_list() -> void:
	var cols: Array = [[], [], []]
	for i in Goals.ALL.size():
		var e: Array = Goals.ALL[i]
		var ok := Goals.done(e[0])
		cols[i / ceili(Goals.ALL.size() / 3.0)].append(Ui.label(("[x]  " if ok else "[  ]  ") + str(e[1]), 20, Ui.ACID if ok else Ui.INK))
	_open("list", Ui.column([Ui.label("THINGS TO TRY", 34, Ui.ACID), Ui.label("%d of %d done. You keep this list when you start again." % [Goals.count(), Goals.ALL.size()], 19, Ui.DIM),
		Ui.row([Ui.column(cols[0], 9), Ui.column(cols[1], 9), Ui.column(cols[2], 9)], 44),
		Ui.tick("Suggest them on the screen while I play", Settings.goals, func(on: bool) -> void:
			Settings.goals = on
			Settings.save()), Ui.button("Back to the game (L)", close_panel, 420)], 16))


var _said: Array = []              # what the top left says now
var _before := ""                 # what it said before that, and since when it's said this
var _since := -99.0
var _wants_t := -1.0              # since when it would like to go back to that
var _by_plane := false            # you're at the plane, or on your way to the scrap it sent you for

## The line for the screen. Something new comes at once, but it doesn't flip back and forth when you're standing just where one of them stops: what it
## said a moment ago has to have been true again for a while. (Found by a robot that does what it says: it changed nine times a second.)
func says(v: Dictionary, me: Node3D) -> Array:
	var a := _advice(v, me)
	if _said.is_empty() or a[0] == _said[0]:
		_said = a
		_wants_t = -1.0
		return _said
	if a[0] == _before and _t - _since < 3.0 and a[2] != Ui.RED:
		if _wants_t < 0.0:
			_wants_t = _t
		if _t - _wants_t < 0.7:
			return _said
	_before = str(_said[0])
	_since = _t
	_said = a
	_wants_t = -1.0
	return _said


func _draw_todo(v: Dictionary, me: Node3D) -> void:
	var a := says(v, me)
	_goal = a[3] if a.size() > 3 else null
	var far := "" if _goal == null else "%d m" % int(me.global_position.distance_to(_goal))
	var lead := _wide(far, 19) + 34.0 if far != "" else 0.0
	var lines: PackedStringArray = [""]           # (long ones go on a second line, so that the compass stays free)
	var most := face.size.x * 0.5 - 310.0 - 20.0 - 40.0
	for word: String in str(a[1]).split(" "):
		var i := lines.size() - 1
		if lines[i] != "" and _wide(lines[i] + " " + word, 19) + lead > most:
			lines.append(word)
		else:
			lines[i] = (lines[i] + " " + word).strip_edges()
	var w := _wide(a[0], 27)
	for l in lines:
		w = maxf(w, _wide(l, 19) + lead)
	w += 34.0
	var high := 76.0 + 24.0 * (lines.size() - 1)
	_box(Rect2(20, 20, w, high))
	var c: Color = a[2]
	if c == Ui.RED and fmod(_t, 0.8) < 0.4:
		c = Color(1.0, 0.75, 0.7)
	face.draw_rect(Rect2(20, 20, 5, high), a[2])
	_text(Vector2(38, 52), a[0], 27, c)
	if far != "":
		_diamond(Vector2(46, 75), 7.0)
		_text(Vector2(60, 82), far, 19, GO)
	for i in lines.size():
		_text(Vector2(38 + lead, 82 + 24 * i), lines[i], 19, Ui.INK)
	var y := 26.0 + high
	for e: Array in _asides(v, me):
		_box(Rect2(20, y, _wide(e[0], 17) + 34.0, 28), Color(0.02, 0.03, 0.03, 0.5))
		face.draw_rect(Rect2(20, y, 5, 28), e[1])
		_text(Vector2(38, y + 20), e[0], 17, Color(e[1]).lightened(0.25))
		y += 32.0


func _diamond(q: Vector2, r: float, c := GO) -> void:
	face.draw_colored_polygon(PackedVector2Array([q + Vector2(0, -r - 3), q + Vector2(r + 3, 0), q + Vector2(0, r + 3), q + Vector2(-r - 3, 0)]), Color(0, 0, 0, 0.7))
	face.draw_colored_polygon(PackedVector2Array([q + Vector2(0, -r), q + Vector2(r, 0), q + Vector2(0, r), q + Vector2(-r, 0)]), c)


## The yellow marker in the world: where the thing to do now is, and how far.
func _draw_goal(s: Vector2, me: Node3D) -> void:
	if _goal == null or panel != null:
		return
	var g: Vector3 = _goal
	var d := me.global_position.distance_to(g)
	if d < 2.2:
		return
	var cam: Camera3D = me.cam
	var at := g + Vector3(0, 1.2, 0)
	var q := cam.unproject_position(at)
	if not cam.is_position_behind(at) and Rect2(70, 110, s.x - 140, s.y - 260).has_point(q):
		_diamond(q + Vector2(0, 4.0 * sin(_t * 4.0) - 14), 9.0)
		_text(q + Vector2(0, 22), "%d m" % int(d), 17, GO, HORIZONTAL_ALIGNMENT_CENTER)
		return
	var to := Vector2(g.x - me.global_position.x, g.z - me.global_position.z)
	var side := 1.0 if to.dot(Vector2(cos(me.yaw), -sin(me.yaw))) >= 0.0 else -1.0          # +1: it's to my right
	var e := Vector2(s.x * 0.5 + side * (s.x * 0.5 - 300.0), s.y * 0.5 - 40.0)
	var k := 1.0 + 0.15 * sin(_t * 6.0)
	face.draw_colored_polygon(PackedVector2Array([e + Vector2(side * 26 * k, 0), e + Vector2(-side * 8, -20 * k), e + Vector2(-side * 8, 20 * k)]), GO)
	_text(e + Vector2(0, 46), "%d m" % int(d), 17, GO, HORIZONTAL_ALIGNMENT_CENTER)


func _draw_you(s: Vector2, v: Dictionary, me: Node3D) -> void:
	var y := s.y - 142.0
	_box(Rect2(20, y, 330, 122))
	for e: Array in [["box", "G", "noise box", 0], ["flare", "N", "flares", 1]]:          # tools you can throw
		var tx := 362.0 + 92.0 * int(e[3])
		_box(Rect2(tx, y + 62, 86, 60), Color(0.02, 0.03, 0.03, 0.5))
		var n2: int = v["pack"][e[0]]
		_text(Vector2(tx + 8, y + 80), e[1], 14, Ui.ACID if n2 > 0 else Ui.DIM)
		_text(Vector2(tx + 78, y + 96), str(n2), 26, Ui.INK if n2 > 0 else Color(0.5, 0.5, 0.48), HORIZONTAL_ALIGNMENT_RIGHT)
		_text(Vector2(tx + 43, y + 115), e[2], 13, Ui.DIM, HORIZONTAL_ALIGNMENT_CENTER)
	if int(v["pal"]) >= 0:
		_text(Vector2(28, y - 12), ("Bigfoot: %d wood" if me.on_pal else "Bigfoot: %d wood     V: fetch scrap" if fmod(_t, 14.0) < 7.0 else "Bigfoot: %d wood     hold E: ride on his shoulders") % v["pal"], 17, Color(0.85, 0.62, 0.36))
	if game.scared(me.global_position):
		_text(Vector2(28, y - (34 if int(v["pal"]) >= 0 else 12)), "Safe here: nothing dares to come near its head", 17, Color(0.45, 0.85, 0.5))
	var low: bool = v["hp"] < 35.0 and fmod(_t, 0.7) < 0.35
	_text(Vector2(32, y + 27), "Health", 18, Ui.RED if low else Ui.INK)
	face.draw_rect(Rect2(112, y + 13, 226, 17), Color(0, 0, 0, 0.6))
	face.draw_rect(Rect2(114, y + 15, 222.0 * clampf(v["hp"] / GD.HP, 0.0, 1.0), 13), Ui.RED if low else Color(0.75, 0.22, 0.17))
	# how loud you are: the thing that matters most with something blind about
	var n: float = me.loud
	var c := Color(0.4, 0.75, 0.45) if n < 0.4 else (Ui.AMBER if n < 0.65 else Ui.RED)
	_text(Vector2(32, y + 54), "Noise", 18, Ui.INK)
	for i in 12:
		var on := n * 12.0 > i + 0.3
		var h := 5.0 + i * 1.0
		face.draw_rect(Rect2(114 + i * 10.5, y + 56 - h, 8, h), c if on else Color(1, 1, 1, 0.13))
	_text(Vector2(338, y + 54), "silent" if n < 0.06 else ("quiet" if n < 0.4 else ("LOUD" if n < 0.8 else "VERY LOUD")), 16, c if n >= 0.06 else Ui.DIM, HORIZONTAL_ALIGNMENT_RIGHT)
	var p: Dictionary = v["pack"]
	var x := 32.0
	var bx := 654.0
	for e: Array in [["battery", "battery", "batteries", Color(1.0, 0.78, 0.25)], ["fuel", "fuel can", "fuel cans", Color(1.0, 0.42, 0.3)]]:          # for the plane, and for the giant
		var n3 := int(p.get(e[0], 0))
		if n3 > 0:
			_box(Rect2(bx, y + 62, 92, 60), Color(0.02, 0.03, 0.03, 0.5))
			_text(Vector2(bx + 46, y + 96), str(n3), 26, e[3], HORIZONTAL_ALIGNMENT_CENTER)
			_text(Vector2(bx + 46, y + 115), e[1] if n3 == 1 else e[2], 13, Ui.DIM, HORIZONTAL_ALIGNMENT_CENTER)
			bx += 98.0
	var ore := CaveLife.pieces(v)
	if ore > 0:
		_box(Rect2(bx, y + 62, 92, 60), Color(0.02, 0.03, 0.03, 0.5))
		_text(Vector2(bx + 46, y + 96), "%d" % ore, 26, Color(0.78, 0.6, 1.0), HORIZONTAL_ALIGNMENT_CENTER)
		_text(Vector2(bx + 46, y + 115), "ore", 13, Ui.DIM, HORIZONTAL_ALIGNMENT_CENTER)
	for e: Array in [["wood", "wood", Color(0.85, 0.62, 0.36)], ["scrap", "scrap", Color(0.72, 0.78, 0.82)], ["medikit", "medikits" if p["medikit"] != 1 else "medikit", Color(0.95, 0.42, 0.36)]]:
		var t := str(p[e[0]])
		_text(Vector2(x, y + 98), t, 30, e[2] if p[e[0]] > 0 else Color(0.5, 0.5, 0.48))
		_text(Vector2(x + _wide(t, 30) + 6, y + 98), e[1], 16, Ui.DIM)
		x += 104.0


func _draw_hands(s: Vector2, v: Dictionary, me: Node3D) -> void:
	if me.building != "":
		return
	var x := s.x - 20.0
	var y := s.y - 34.0
	var g: String = me.gun()
	if g != "":
		var low: bool = me.mags[g] <= game.mag_size(me.id, g) * 0.25
		_text(Vector2(x, y), "%d / %d" % [me.mags[g], int(v["ammo"].get(g, 0))], 38, Ui.RED if low else Ui.INK, HORIZONTAL_ALIGNMENT_RIGHT)
	else:
		_text(Vector2(x, y), {"axe": "Click to chop", "pick": "Click to dig", "camera": "Click: take a picture.  Right click: closer"}.get(me.held, "Click: fly there, or hang on a tree"), 20, Ui.DIM, HORIZONTAL_ALIGNMENT_RIGHT)
	var have: Array = me.owned()
	var wide := 96.0 if have.size() < 9 else 88.0
	var sx := x - have.size() * wide
	for i in have.size():
		var r := Rect2(sx + i * wide, y - 88, wide - 6.0, 42)
		_box(r, Color(0.25, 0.3, 0.14, 0.85) if me.held == have[i] else Color(0.02, 0.03, 0.03, 0.55))
		_text(r.position + Vector2(5, 15), str(i + 1), 13, Ui.DIM)
		_text(r.position + Vector2(wide * 0.5, 32), GD.HAND_NAMES[have[i]], 16 if wide > 90.0 else 15, Ui.INK, HORIZONTAL_ALIGNMENT_CENTER)


## What each button does. The short list sits at the side of the screen; all = true is every button, for the Esc menu.
func keys(riding: bool, all := false) -> Array:
	var k: Array = [["W S", "drive, brake, reverse"], ["A D", "steer"], ["Space", "handbrake"], ["F", "headlights"], ["Click", "horn"], ["C", "change the view"], ["X", "the other seat"], ["E", "get off"], ["M", "map"]] if riding \
		else [["E", "use, pick up"], ["C", "crouch (silent)"], ["B", "build"], ["F", "flashlight"], ["T", "use a medikit"], ["G", "throw a noise box"], ["N", "throw a flare"], ["R", "reload"], ["M", "map"], ["J", "creature book"], ["Z", "goggles"], ["L", "things to try"], ["Y", "mark a spot"]] + ([["V", "Bigfoot, fetch!"]] if int(game.my()["pal"]) >= 0 else [])
	if not all:
		return k + [["H", "hide this"]]
	var first: Array = [["Mouse", "look around"]] if riding else [["W A S D", "walk"], ["Shift", "run (loud!)"], ["Space", "jump"], ["Mouse", "look around"], ["Click", "chop, shoot, hook, build"], ["Right click", "aim"], ["1 to 0, wheel", "what's in your hands"]]
	return first + k + [["H", "this list on the screen, or off"], ["Esc", "this menu"]]


func _draw_keys(s: Vector2, me: Node3D) -> void:
	if not Settings.show_help:
		return
	if game.plane != null and me.riding == game.plane.RIDE:
		return
	var k := keys(me.riding != 0)
	var y := s.y * 0.5 - k.size() * 11.5
	_box(Rect2(20, y - 20, 226, k.size() * 23 + 12), Color(0.02, 0.03, 0.03, 0.4))
	for e: Array in k:
		_text(Vector2(30, y), e[0], 16, Ui.ACID)
		_text(Vector2(80, y), e[1], 16, Ui.INK)
		y += 23.0


func _draw_compass(s: Vector2, me: Node3D) -> void:
	var w := 620.0
	var x0 := s.x * 0.5 - w * 0.5
	_box(Rect2(x0, 14, w, 34))
	var look: float = me.yaw
	var here := me.global_position
	var put := func(dir: Vector3, text: String, c: Color, size: int, y: float) -> void:
		var a := wrapf(atan2(-dir.x, -dir.z) - look, -PI, PI)
		if absf(a) < 1.15:
			_text(Vector2(s.x * 0.5 - a / 1.15 * w * 0.5, y), text, size, Color(c, 1.0 - absf(a) / 1.3), HORIZONTAL_ALIGNMENT_CENTER)
	for e: Array in [["N", Vector3.FORWARD], ["E", Vector3.RIGHT], ["S", Vector3.BACK], ["W", Vector3.LEFT]]:
		put.call(e[1], e[0], Ui.DIM, 18, 38.0)
	if _goal != null:
		var ga := wrapf(atan2(-(_goal.x - here.x), -(_goal.z - here.z)) - look, -PI, PI)
		_diamond(Vector2(s.x * 0.5 - clampf(ga / 1.15, -1.0, 1.0) * w * 0.5, 15.0), 6.0)
	if me.inside() or (game.boss() != null and game.boss().mode < 7) or (City.here(here) and int(game.st["city"]["giant"]) == 1 and not game.life.clean()):          # (its health bar is there now)
		return
	var rows: Array = [[], [], [], []]          # names that would overlap go on the next line
	var name_it := func(to: Vector3, text: String, c: Color) -> void:
		var a := wrapf(atan2(-to.x, -to.z) - look, -PI, PI)
		if absf(a) >= 1.15:
			return
		var cx := -a / 1.15 * w * 0.5
		var half := _wide(text, 17) * 0.5 + 8.0
		for r in rows.size():
			if (rows[r] as Array).all(func(e: Vector2) -> bool: return absf(e.x - cx) > e.y + half):
				rows[r].append(Vector2(cx, half))
				put.call(to, text, c, 17, 68.0 + 20.0 * r)
				return
	if me.deep():
		var c: Dictionary = game.world.caves.caves[game.world.caves.cave_at(here)]
		var to: Vector3 = game.world.caves.world(c["e"]) - here
		if int(game.st["deep"]["boss"]) != 1:      # (the machine's health bar is there then)
			name_it.call(to, "WAY OUT %d m" % int(to.length()), Ui.ACID)
		return
	for c: Dictionary in game.world.caves.caves:
		if (game.st["deep"]["found"].has(c["i"]) or (c["i"] == Caves.BIG and game.st["deep"]["map"])) and not City.here(here) and here.distance_to(c["door"]) < (130.0 if c["i"] < 3 else 400.0):
			name_it.call(c["door"] - here, "%s %d m" % [str(c["name"]).to_upper(), int(here.distance_to(c["door"]))], Color(0.72, 0.62, 1.0))
	if City.here(here):
		name_it.call(game.plane.global_position - here, "THE PLANE %d m" % int(here.distance_to(game.plane.global_position)), Ui.ACID)
		if not game.life.clean():
			var sq := City.world(City.SQUARE)
			name_it.call(sq - here, "THE GIANT'S SQUARE %d m" % int(here.distance_to(sq)), Color(1.0, 0.52, 0.42))
		for i in 3:
			var to: Vector3 = game.world.city.traders[i]["pos"] - here
			if atlas.met.has(i):
				name_it.call(to, "%s %d m" % [str(GD.TRADERS[i]["name"]).to_upper(), int(to.length())], Ui.BLUE)
	elif here.length() > 8.0:
		name_it.call(-here, "ELEVATOR %d m" % int(here.length()), Ui.ACID)
	for id: int in game.builds:
		var b: Dictionary = game.builds[id]
		if GD.BUILD[b["kind"]]["safe"] and here.distance_to(b["pos"]) > 7.0 and here.distance_to(b["pos"]) < 800.0:
			name_it.call(b["pos"] - here, "%s %d m" % [GD.BUILD[b["kind"]]["name"], int(here.distance_to(b["pos"]))], Color(0.95, 0.72, 0.45))
	if me.riding == 0:
		for c: int in game.cars:
			var to: Vector3 = game.st["cars"][c]["pos"] - here
			if to.length() > 7.0 and to.length() < 75.0:
				name_it.call(to, "%s %d m" % [V.ALL[game.st["cars"][c]["kind"]]["name"], int(to.length())], Ui.BLUE)


## The camera's frame and the picture you've just taken, the goggles' battery, and the ticking watch.
func _draw_tools(s: Vector2, v: Dictionary, me: Node3D) -> void:
	if v["dead"]:
		return
	if me.held == "camera" and me.aiming:
		var r := Rect2(s.x * 0.5 - s.y * 0.6, s.y * 0.13, s.y * 1.2, s.y * 0.75)
		for c: Array in [[r.position, Vector2(1, 1)], [Vector2(r.end.x, r.position.y), Vector2(-1, 1)], [r.end, Vector2(-1, -1)], [Vector2(r.position.x, r.end.y), Vector2(1, -1)]]:
			face.draw_line(c[0], c[0] + Vector2(c[1].x * 60, 0), Color(1, 1, 1, 0.8), 3.0)
			face.draw_line(c[0], c[0] + Vector2(0, c[1].y * 60), Color(1, 1, 1, 0.8), 3.0)
		face.draw_arc(s * 0.5, 26.0, 0, TAU, 30, Color(1, 1, 1, 0.5), 2.0)
		if _view_t <= 0.0:
			_view_t = 0.15
			_view = game.photos.in_view()
		_view_t -= get_process_delta_time()
		if not _view.is_empty():
			var n: String = "The red drawing" if _view[0][0] == "strange" else GD.creature_name(_view[0][0])
			_text(Vector2(s.x * 0.5, r.end.y - 18), "%s, %d m" % [n, int(_view[0][1])], 22, Ui.ACID, HORIZONTAL_ALIGNMENT_CENTER)
	var ph: Node = game.photos
	if ph.white > 0.0:
		face.draw_rect(Rect2(Vector2.ZERO, s), Color(1, 1, 1, ph.white * 0.85))
	if ph.shown > 0.0 and ph.last:
		var k := minf(1.0, ph.shown * 2.0) * minf(1.0, (4.5 - ph.shown) * 3.0)
		var at := Vector2(s.x - 400.0, s.y * 0.5 - 130.0 + 40.0 * (1.0 - k))
		face.draw_set_transform(at, 0.045)
		face.draw_rect(Rect2(0, 0, 350, 262), Color(0.94, 0.92, 0.86, k))
		face.draw_texture_rect(ph.last, Rect2(13, 13, 324, 202), false, Color(1, 1, 1, k))
		face.draw_string(_font, Vector2(15, 243), ph.last_says, HORIZONTAL_ALIGNMENT_LEFT, 322, 15, Color(0.15, 0.13, 0.12, k))
		face.draw_set_transform(Vector2.ZERO)
	var g: Node = game.goggles
	if g.mode != 0 or (g.charge < 0.995 and not g.owned().is_empty()):
		var at := Vector2(s.x - 218.0, 396.0)        # (under the small map)
		_box(Rect2(at - Vector2(12, 20), Vector2(204, 32)), Color(0.02, 0.03, 0.03, 0.5))
		_text(at + Vector2(0, 2), "Z", 15, Ui.ACID)
		face.draw_rect(Rect2(at + Vector2(20, -9), Vector2(152, 12)), Color(0, 0, 0, 0.6))
		face.draw_rect(Rect2(at + Vector2(21, -8), Vector2(150.0 * g.charge, 10)), Color(0.35, 0.9, 0.45) if g.mode == 1 else (Color(1.0, 0.55, 0.2) if g.mode == 2 else Color(0.5, 0.5, 0.5)))
	if game.jobs.has("watch") and not me.deep() and not me.inside() and not game.in_city():
		var far := INF
		for f: Node3D in game.foes.values():
			if f.kind == "clockjaw":
				far = minf(far, f.global_position.distance_to(me.global_position))
		if far < INF:
			_box(Rect2(s.x - 230.0, 92, 210, 30))
			_text(Vector2(s.x - 216.0, 113), "Clockjaw: %d m" % int(far), 18, Ui.RED if far < 35.0 else (Ui.AMBER if far < 70.0 else Ui.INK))


var _view: Array = []
var _view_t := 0.0


func _draw_clock(s: Vector2) -> void:
	var st: Dictionary = game.st
	var x := s.x - 230.0
	_box(Rect2(x, 20, 210, 68))
	var night: bool = game.is_night()
	var h: float = st["hour"]
	_text(Vector2(x + 14, 50), ("NIGHT %d" if night else "DAY %d") % st["day"], 26, Ui.BLUE if night else Ui.AMBER)
	_text(Vector2(x + 196, 50), "%02d:%02d" % [int(h), int(fmod(h, 1.0) * 60.0)], 24, Ui.INK, HORIZONTAL_ALIGNMENT_RIGHT)
	var left := (fposmod(GD.DAWN - h, 24.0) / 10.0 * GD.NIGHT_LEN) if night else (GD.DUSK - h) / 14.0 * GD.DAY_LEN
	_text(Vector2(x + 14, 76), "%s in %d:%02d" % ["Morning" if night else "Dark", int(left) / 60, int(left) % 60], 17, Ui.DIM)


## Friends' names through the trees, and the spots they've marked.
func _draw_marks() -> void:
	var cam: Camera3D = game.me.cam
	var dt := get_process_delta_time()
	for id: int in _pings.keys():
		var e: Array = _pings[id]
		e[1] -= dt
		if e[1] <= 0.0 or not Net.players.has(id):
			_pings.erase(id)
			continue
		if not cam.is_position_behind(e[0]) and cam.global_position.distance_to(e[0]) < 700.0:
			var q := cam.unproject_position(e[0])
			var c: Color = GD.TEAM_COLORS[Net.players.keys().find(id) % 4].lightened(0.3)
			c.a = minf(1.0, e[1])
			face.draw_colored_polygon(PackedVector2Array([q + Vector2(0, -3), q + Vector2(-11, -24), q + Vector2(11, -24)]), c)
			_text(q + Vector2(0, -30), "%s  %d m" % [Net.player_name(id), int(cam.global_position.distance_to(e[0]))], 16, c, HORIZONTAL_ALIGNMENT_CENTER)
	for id: int in game.vit:                # marks put on the map, as little flags in the forest
		var m: Vector3 = game.vit[id].get("mark", Vector3.ZERO)
		var at: Vector3 = m + Vector3(0, 2.4, 0)
		if m == Vector3.ZERO or cam.global_position.distance_to(m) > 700.0 or cam.is_position_behind(at) or cam.global_position.distance_to(m) < 5.0:
			continue
		var q := cam.unproject_position(at)
		var c: Color = GD.TEAM_COLORS[maxi(0, Net.players.keys().find(id)) % 4].lightened(0.3)
		face.draw_line(q, q + Vector2(0, -26), Color(0, 0, 0, 0.8), 4.0)
		face.draw_line(q, q + Vector2(0, -26), c, 2.0)
		face.draw_colored_polygon(PackedVector2Array([q + Vector2(0, -27), q + Vector2(17, -20), q + Vector2(0, -13)]), c)
		_text(q + Vector2(0, 17), "%d m" % int(cam.global_position.distance_to(m)), 15, c, HORIZONTAL_ALIGNMENT_CENTER)
	for id: int in game.people_nodes:
		var p: Node3D = game.people_nodes[id]
		if p == game.me or not game.vit.has(id):
			continue
		var dead: bool = game.vit[id]["dead"]
		var where: Vector3 = atlas.shown_at(p.global_position)          # (in a cave: its mouth)
		var at: Vector3 = where + Vector3(0, 2.05 if not dead else 0.9, 0)
		if cam.is_position_behind(at):
			continue
		var d := cam.global_position.distance_to(at)
		_text(cam.unproject_position(at), Net.player_name(id) + (" (in a cave)" if where != p.global_position and not game.me.deep() else (" (outside)" if where != p.global_position else "")) + ("  %d m" % int(d) if d > 12.0 else "") + ("  NEEDS A MEDIKIT" if dead else ""), 18, Ui.RED if dead else GD.TEAM_COLORS[Net.players.keys().find(id) % 4].lightened(0.35), HORIZONTAL_ALIGNMENT_CENTER)


func _draw_msgs(s: Vector2) -> void:
	var y := 170.0
	for m: Array in _msgs:
		var c: Color = {"bad": Ui.RED, "warn": Ui.AMBER, "good": Ui.ACID, "big": Ui.INK, "say": Color(1.0, 1.0, 1.0)}.get(m[1], Ui.DIM)
		_text(Vector2(s.x * 0.5, y), m[0], 34 if m[1] in ["bad", "big"] else 26, Color(c, minf(1.0, m[2])), HORIZONTAL_ALIGNMENT_CENTER)
		y += 40.0


func _draw_dead(s: Vector2, v: Dictionary) -> void:
	_text(Vector2(s.x * 0.5, s.y * 0.42), "YOU'RE DOWN", 64, Ui.RED, HORIZONTAL_ALIGNMENT_CENTER)
	var t := "A friend with a medikit can bring you back. If everybody goes down, it's back to day 1."
	if game.vit.size() == 1:
		t = "Press E to use your medikit, quick!" if v["pack"]["medikit"] > 0 else "No medikit..."
	var who: int = game.life.who_comes() if game.life else -1
	if who >= 0 and (game.vit.size() > 1 or v["pack"]["medikit"] == 0):
		t = "%s is coming to get you..." % game.life.NAMES[who] if game.vit.size() == 1 else "A friend with a medikit can bring you back. If everybody goes down, %s comes to get you." % game.life.NAMES[who]
	_text(Vector2(s.x * 0.5, s.y * 0.42 + 46), t, 26, Ui.INK, HORIZONTAL_ALIGNMENT_CENTER)


# ---------------------------------------------------------------- panels
func _open(kind: String, inner: Control) -> void:
	close_panel()
	panel_kind = kind
	var root := CenterContainer.new()
	root.theme = Ui.theme()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	var pc := PanelContainer.new()
	pc.add_child(inner)
	root.add_child(pc)
	add_child(root)
	panel = root
	_opened = _t
	game.me.busy = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func close_panel() -> void:
	if panel:
		panel.queue_free()
		panel = null
	panel_kind = ""
	game.me.busy = false
	get_tree().paused = false
	_grab()


## Keep an open panel up to date.
func _every(sec: float, f: Callable) -> void:
	f.call()
	var tm := Timer.new()
	tm.wait_time = sec
	tm.autostart = true
	tm.timeout.connect(f)
	panel.add_child(tm)


## The man in the mask: things for scrap, on two pages.
func open_shop(page := "Buy") -> void:
	var tabs: Array = [Ui.label("THE MAN IN THE MASK   ", 32, Ui.ACID)]
	for t: String in ["Buy", "Caves", "Upgrade"]:
		var b := Ui.button(t, func() -> void: open_shop.call_deferred(t), 130)
		b.toggle_mode = true
		b.button_pressed = t == page
		if t == page:
			b.add_theme_color_override("font_pressed_color", Ui.ACID)
		tabs.append(b)
	var money := Ui.label("", 24, Ui.AMBER)
	var rows: Array = [Ui.row(tabs), money]
	var live: Array = []                    # [button, its line, what it is]
	var list: Array = GD.UPGRADES.keys()
	if page != "Upgrade":                  # (what you need for exploring has its own page)
		list = range(GD.SHOP.size()).filter(func(i: int) -> bool: return (GD.SHOP[i][0] in ["pick", "night", "thermal", "minemap"]) == (page == "Caves"))
	if page == "Caves":
		var sell := Ui.button("Sell all your ore", func() -> void: game.do("sellore"), 330)
		sell.alignment = HORIZONTAL_ALIGNMENT_LEFT
		sell.add_theme_font_size_override("font_size", 19)
		rows.append(Ui.row([sell, Ui.label("Copper %d, silver %d, gold %d, crystal %d scrap each." % GD.ORE_ORDER.map(func(k: String) -> int: return GD.ORES[k]["pay"]), 17, Ui.DIM, 520)], 18))
		live.append([sell, null, "ore"])
	for k: Variant in list:
		var b := Ui.button("", func() -> void: game.do("buy" if page != "Upgrade" else "upgrade", k), 330)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_size_override("font_size", 19)
		var l := Ui.label("", 17, Ui.DIM, 520)
		live.append([b, l, k])
		rows.append(Ui.row([b, l], 18))
	rows.append(Ui.button("Goodbye (E)", close_panel, 200))
	_open("shop", Ui.column(rows, 7))
	_every(0.15, func() -> void:
		var v: Dictionary = game.my()
		var have: int = v["pack"]["scrap"]
		money.text = "You have %d scrap" % have
		for e: Array in live:
			var b: Button = e[0]
			if e[1] == null:
				var ore: Dictionary = game.my()["ore"]
				b.text = "Sell your ore   +%d scrap" % CaveLife.worth(v) if CaveLife.pieces(v) > 0 else "You've got no ore"
				b.disabled = CaveLife.pieces(v) == 0
				continue
			if page != "Upgrade":
				var it: Array = GD.SHOP[e[2]]
				var nm: String = GD.HAND_NAMES.get(it[0], {"medikit": "Medikit", "ammo": "Ammo", "wood": "%d wood" % it[1], "battery": "Battery", "box": "Noise box", "flare": "%d flares" % it[1], "night": "Night vision", "thermal": "Thermal vision", "minemap": "Map of the mine"}.get(it[0], it[0]))
				var mine: bool = it[0] in v["guns"] or int(v["ups"].get(it[0], 0)) > 0 or (it[0] == "minemap" and game.st["deep"]["map"])
				b.text = "%s   %s" % [nm, "(yours)" if mine else "%d scrap" % it[2]]
				b.disabled = mine or have < int(it[2])
				(e[1] as Label).text = "\"%s\"" % it[3]
			else:
				var d: Dictionary = GD.UPGRADES[e[2]]
				var lv := int(v["ups"].get(e[2], 0))
				var top: int = (d["prices"] as Array).size()
				var no: bool = d.has("needs") and not d["needs"] in v["guns"]
				b.text = "%s  %s   %s" % [d["name"], "I".repeat(lv) if lv > 0 else "", "(best)" if lv >= top else "%d scrap" % d["prices"][lv]]
				b.disabled = lv >= top or no or have < int(d["prices"][mini(lv, top - 1)])
				(e[1] as Label).text = "Buy the harpoon gun first." if no else str(d["info"][mini(lv, top - 1)]))


## The board in the bunker: up to three missions, your newest pictures, what you've won, and the secret so far.
func open_jobs() -> void:
	var j: Missions = game.jobs
	var s: Dictionary = game.st["jobs"]
	var cards: Array = []
	for e: Dictionary in j.board():
		var n: Array = j.so_far(e)
		var ready: bool = e["id"] in s["ready"]
		var on: bool = e["id"] in s["on"]
		var pay := "%d scrap for everybody" % e["pay"]
		if e.has("prize"):
			pay += "\nand %s:\n%s" % [str(Missions.PRIZES[e["prize"]]["name"]).to_lower(), Missions.PRIZES[e["prize"]]["info"]]
		var b := Ui.button("GET PAID!" if ready else ("%d of %d done" % n if on and n[1] > 1 else ("Not done yet" if on else "Take this one")), func() -> void:
			game.do("job", e["id"])
			if not ready:
				open_jobs.call_deferred(), 380)
		b.disabled = on
		var card := PanelContainer.new()
		card.add_child(Ui.column([Ui.label(e["name"], 24, Ui.ACID if ready else Ui.AMBER, 380), Ui.label(e["ask"], 18, Ui.INK, 380), Ui.label(str(e["how"]) + ".", 16, Color(0.62, 0.86, 1.0), 380), Ui.label(pay, 16, Color(1.0, 0.86, 0.55), 380), b], 9))
		cards.append(card)
	if cards.is_empty():
		cards.append(Ui.label("There's nothing left on the board. You've done all %d of them." % Missions.ALL.size(), 24, Ui.INK, 900))
	var rows: Array = [Ui.label("MISSIONS", 32, Ui.ACID), Ui.row(cards, 16)]
	var pics: Array = []
	var files: Array = game.photos.files()
	for f: String in files.slice(maxi(0, files.size() - 6)):
		var im := Image.load_from_file(f)
		if im == null or im.is_empty():
			continue
		var t := TextureRect.new()
		t.texture = ImageTexture.create_from_image(im)
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.custom_minimum_size = Vector2(176, 110)
		pics.append(t)
	if not pics.is_empty():
		rows.append(Ui.label("Your newest pictures", 17, Ui.DIM))
		rows.append(Ui.row(pics, 12))
	if not (s["prizes"] as Array).is_empty():
		rows.append(Ui.label("You've won: " + ", ".join((s["prizes"] as Array).map(func(p: String) -> String: return str(Missions.PRIZES[p]["name"]).to_lower())), 17, Color(1.0, 0.86, 0.55), 1180))
	rows.append(Ui.row([Ui.button("What he's told you so far (%d of %d)" % [s["done"].size(), Missions.ALL.size()], open_secret, 420), Ui.button("Goodbye (E)", close_panel, 220)], 16))
	_open("jobs", Ui.column(rows, 12))


## The secret of Clockjaw, as far as he's told it.
func open_secret() -> void:
	var done: Array = game.st["jobs"]["done"]
	var rows: Array = [Ui.label("WHAT THE MAN IN THE MASK HAS TOLD YOU", 30, Ui.ACID)]
	for e: Dictionary in Missions.ALL:
		rows.append(Ui.label(e["piece"] if e["id"] in done else "...   (%s)" % str(e["name"]).capitalize(), 18, Ui.INK if e["id"] in done else Ui.DIM, 1050))
	rows.append(Ui.row([Ui.button("Back to the board", open_jobs, 300), Ui.button("Goodbye (E)", close_panel, 220)], 16))
	_open("told", Ui.column(rows, 11))


## A mission's been paid. At the board he tells you the next piece of the secret; anywhere else you only hear that it's done.
func job_done(e: Dictionary) -> void:
	message("MISSION PAID: %d scrap for everybody" % e["pay"], "good")
	if e.has("prize"):
		message("YOU'VE WON %s. %s" % [str(Missions.PRIZES[e["prize"]]["name"]).to_upper(), Missions.PRIZES[e["prize"]]["info"]], "good")
	if game.me.global_position.distance_to(Missions.BOARD) > 9.0 or game.my()["dead"]:
		return
	var rows: Array = [Ui.label("MISSION PAID: +%d SCRAP" % e["pay"], 32, Ui.ACID)]
	if e.has("prize"):
		rows.append(Ui.label("You've won %s! %s" % [str(Missions.PRIZES[e["prize"]]["name"]).to_lower(), Missions.PRIZES[e["prize"]]["info"]], 22, Color(1.0, 0.86, 0.55), 900))
	rows.append(Ui.label("He looks round, and says quietly:", 18, Ui.DIM))
	rows.append(Ui.label("\"%s\"" % e["piece"], 25, Ui.INK, 900))
	rows.append(Ui.row([Ui.button("Back to the board", open_jobs, 300), Ui.button("Thank you (E)", close_panel, 240)], 16))
	_open("told", Ui.column(rows, 18))


## A survivor in the city who trades. i: which one.
func open_trader(i: int) -> void:
	atlas.met[i] = true
	var t: Dictionary = GD.TRADERS[i]
	var money := Ui.label("", 24, Ui.AMBER)
	var rows: Array = [Ui.label(str(t["name"]).to_upper(), 32, Ui.ACID), money]
	var live: Array = []
	for k in (t["goods"] as Array).size():
		var it: Array = t["goods"][k]
		var b := Ui.button("", func() -> void: game.do("trade", [i, k]), 330)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_size_override("font_size", 19)
		live.append([b, it])
		rows.append(Ui.row([b, Ui.label("\"%s\"" % it[3], 17, Ui.DIM, 520)], 18))
	rows.append(Ui.label(["\"They can't climb, and they can't stand fire. That's all you need to know.\"", "\"The big one sleeps in the square all day. At night he walks.\"", "\"There are people stuck down there. Bring them up here, if you find them.\""][i], 17, Ui.INK, 860))
	rows.append(Ui.button("Goodbye (E)", close_panel, 200))
	_open("shop", Ui.column(rows, 9))
	_every(0.15, func() -> void:
		var v: Dictionary = game.my()
		var have: int = v["pack"]["scrap"]
		money.text = "You have %d scrap" % have
		for e: Array in live:
			var it: Array = e[1]
			var nm: String = GD.HAND_NAMES.get(it[0], {"medikit": "Medikit", "ammo": "Ammo", "wood": "%d wood" % it[1], "fuel": "Fuel can", "box": "Noise box", "flare": "%d flares" % it[1]}.get(it[0], it[0]))
			var mine: bool = it[0] in v["guns"]
			(e[0] as Button).text = "%s   %s" % [nm, "(yours)" if mine else "%d scrap" % it[2]]
			(e[0] as Button).disabled = mine or have < int(it[2]))


## A chest: put things in, take them out.
func open_chest(id: int) -> void:
	var rows: Array = [Ui.label("CHEST", 34, Ui.ACID)]
	var labels: Array = []
	for k: String in GD.PACK:
		var l := Ui.label("", 21)
		l.custom_minimum_size.x = 330
		labels.append([l, k])
		var n := 10 if k in ["wood", "scrap"] else 1
		rows.append(Ui.row([l, Ui.button("Put in", func() -> void: game.do("chest", [id, k, n]), 120), Ui.button("Take out", func() -> void: game.do("chest", [id, k, -n]), 130)], 12))
	rows.append(Ui.label("If the hut gets crushed, what's in here is left in a bag." if not GD.is_treehouse(game.builds[id]["kind"]) else "This one holds %d of each thing. Nothing can crush it up here." % GD.chest_max(game.builds[id]["kind"]), 17, Ui.DIM))
	rows.append(Ui.button("Close (E)", close_panel, 180))
	_open("chest", Ui.column(rows, 12))
	_every(0.12, func() -> void:
		if not game.builds.has(id):
			close_panel.call_deferred()
			return
		for e: Array in labels:
			(e[0] as Label).text = "%s:  %d in here,  %d on you" % [str({"box": "noise boxes", "flare": "flares", "medikit": "medikits", "battery": "batteries", "fuel": "fuel cans"}.get(e[1], e[1])).capitalize(), game.builds[id]["store"][e[1]], game.my()["pack"][e[1]]])


## Something for the creature book: a line at the side of the screen when there's something new to read.
func book_event(what: String, kind: String) -> void:
	var say := book.event(what, kind, int(game.st["day"]))
	if say != "":
		_book_note = [say, 6.0]
		Sfx.play2d("levelup", -8.0, 1.2)


## The little book at the bottom: how many pages you haven't read.
func _draw_book(s: Vector2) -> void:
	var at := Vector2(562, s.y - 80)
	_box(Rect2(at, Vector2(86, 60)), Color(0.02, 0.03, 0.03, 0.5))
	_text(at + Vector2(8, 18), "J", 14, Ui.ACID)
	face.draw_rect(Rect2(at + Vector2(33, 9), Vector2(28, 32)), Color(0.42, 0.24, 0.12))
	face.draw_rect(Rect2(at + Vector2(37, 9), Vector2(24, 29)), Color(0.86, 0.79, 0.62))
	face.draw_rect(Rect2(at + Vector2(33, 9), Vector2(7, 32)), Color(0.32, 0.17, 0.08))
	_text(at + Vector2(43, 53), "creatures", 13, Ui.DIM, HORIZONTAL_ALIGNMENT_CENTER)
	var n := BookPages.unread()
	if n > 0:
		face.draw_circle(at + Vector2(66, 14), 10.0, Color(0.85, 0.14, 0.08))
		_text(at + Vector2(66, 19), str(n), 14, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	if _book_note[1] > 0.0:
		var a := minf(1.0, _book_note[1])
		var w := _wide(_book_note[0], 19)
		face.draw_rect(Rect2(at + Vector2(-190, -98), Vector2(w + 28, 34)), Color(0.86, 0.79, 0.62, 0.94 * a))
		face.draw_string(_font, at + Vector2(-176, -75), _book_note[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color(0.3, 0.12, 0.06, a))


func close_shop() -> void:
	if panel_kind == "shop":
		close_panel()


func open_pause() -> void:
	var alone: bool = not Net.is_online()
	_open("pause", Ui.column([
		Ui.label("PAUSED" if alone else "MENU (the game goes on)", 34, Ui.ACID),
		Ui.button("Back to the game", close_panel, 420),
		Ui.row([Ui.button("What the buttons do", open_keys, 290), Ui.button("Things to try (%d of %d)" % [Goals.count(), Goals.ALL.size()], open_list, 290), Ui.button("I'm stuck! Get me out", func() -> void:
			close_panel()
			game.me.unstick(), 290)], 14),
		Ui.settings_rows(),
		Ui.label("The game saves itself every morning, and when you leave." + ("   Join code for friends: %s" % Net.join_code if Net.is_host() and Net.join_code != "" else ""), 18, Ui.DIM),
		Ui.button("Leave the game", func() -> void:
			get_tree().paused = false
			Net.leave(), 420)], 14))
	if alone:
		get_tree().paused = true


## Every button, from the Esc menu; the tick keeps the short list at the side of the screen while you play.
func open_keys() -> void:
	var alone: bool = not Net.is_online()
	var cols: Array = []
	for part: Array in [["ON FOOT", keys(false, true)], ["DRIVING", keys(true, true)]]:
		var g := GridContainer.new()
		g.columns = 2
		g.add_theme_constant_override("h_separation", 18)
		g.add_theme_constant_override("v_separation", 2)
		for e: Array in part[1]:
			g.add_child(Ui.label(e[0], 19, Ui.ACID))
			g.add_child(Ui.label(e[1], 19))
		cols.append(Ui.column([Ui.label(part[0], 22, Ui.AMBER), g], 8))
	_open("keys", Ui.column([Ui.label("WHAT THE BUTTONS DO", 34, Ui.ACID), Ui.row(cols, 44), Ui.keys_tick(), Ui.button("Back", open_pause, 420)], 16))
	if alone:
		get_tree().paused = true


func game_over(a: Array, best: bool) -> void:
	var rows: Array = [Ui.label("CLOCKJAW WINS" if game.killers.is_empty() else "%s GOT YOU" % GD.names_of(game.killers).to_upper(), 58 if GD.names_of(game.killers).length() < 22 else 38, Ui.RED),
		Ui.label("You got to day %d.%s" % [a[0], "  That's your best ever!" if best and int(a[0]) > 1 else "  Your best: day %d" % int(Profile.data["best_day"])], 28, Ui.AMBER),
		Ui.label("%d trees chopped down, %d creatures beaten" % [a[1], a[2]], 21, Ui.DIM)]
	if game.host:
		rows.append(Ui.button("A new forest, from day 1", func() -> void:
			Net.restart({"difficulty": Net.cfg["difficulty"], "seed": randi() % 100000, "load": false, "start": int(game.st["start"])}), 420))
	else:
		rows.append(Ui.label("Waiting for the host...", 22, Ui.DIM))
	rows.append(Ui.button("Main menu", func() -> void: Net.leave(), 420))
	_open("over", Ui.column(rows, 18))
