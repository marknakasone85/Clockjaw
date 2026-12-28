extends Control
## The creature book (J, and in the main menu): an old field notebook. A creature's page fills in when you meet it, and its
## secret when you've beaten it or got away. It belongs to this computer's player and stays when a game's lost
## (Profile.data["book"]: kind -> {met: the day, beat, down, escape, gift: how often, new: not read yet}).

signal closed

const GD := preload("res://scripts/data/game_data.gd")
const Book := preload("res://scripts/data/book.gd")
const Ui := preload("res://scripts/game/ui.gd")
const Beast := preload("res://scripts/game/beast_model.gd")
const DeepModel := preload("res://scripts/game/deep_model.gd")
const DEEP := ["hanger", "miner", "stoneman", "bats", "lurker", "borer"]          # what lives in the caves
const ClockjawModel := preload("res://scripts/game/clockjaw_model.gd")
const SearchlightModel := preload("res://scripts/game/searchlight_model.gd")
const FakerModel := preload("res://scripts/game/faker_model.gd")
const SwallowerModel := preload("res://scripts/game/swallower_model.gd")
const Sites := preload("res://scripts/game/sites.gd")
const Atlas := preload("res://scripts/game/atlas.gd")
const Prints := preload("res://scripts/game/prints.gd")
const RULE := 33.0                # between the ruled lines
const INK := Color(0.16, 0.13, 0.2)
const RED := Color(0.62, 0.08, 0.05)
const PALE := Color(0.45, 0.39, 0.33)
## For the picture: how far away the camera is, how high it looks, how high it is.
const VIEW := {"clockjaw": [17.5, 7.0, 2.2], "faker": [5.4, 2.0, 1.6], "crawler": [2.5, 0.45, 1.0], "copycat": [2.7, 1.05, 1.4], "bigfoot": [4.7, 1.4, 1.6], "digger": [4.6, 0.9, 1.7], "watcher": [3.7, 1.4, 1.5], "grey": [2.3, 0.8, 1.1],
	"stag": [9.4, 3.0, 2.0], "worm": [11.5, 2.0, 2.0], "searchlight": [18.5, 5.9, 2.6], "bonehowl": [5.0, 1.8, 1.5], "longlegs": [14.5, 3.8, 2.2], "swallower": [27.0, 8.6, 5.0], "stranger": [2.6, 1.15, 1.5], "zombie": [2.7, 1.05, 1.5], "giant": [15.0, 4.6, 3.6],
	"hanger": [4.6, 2.5, 1.2], "miner": [2.9, 1.1, 1.5], "stoneman": [4.4, 1.25, 1.7], "bats": [4.4, 1.7, 1.6], "lurker": [7.5, 0.8, 2.6], "borer": [8.6, 1.9, 2.3], "secret": [9.2, 0.9, 3.6]}

var at := 0                       # which page
var game: Node = null             # the game it's open in (none in the menu)
var _hand: SystemFont             # handwriting, if the computer has some
var _room: SubViewport
var _cam: Camera3D
var _sun: DirectionalLight3D
var _model: Node3D
var _photo: TextureRect
var _t := 0.0
var _tabs: Array = []             # [where, page] on the screen now
var _paused := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_hand = SystemFont.new()
	_hand.font_names = PackedStringArray(["Bradley Hand", "Noteworthy", "Segoe Print", "Ink Free", "Comic Sans MS", "Comic Neue"])
	_hand.font_weight = 700
	_photo = TextureRect.new()
	_photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_photo.stretch_mode = TextureRect.STRETCH_SCALE
	_photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = """shader_type canvas_item;
// An old photograph: a bit brown, dark at the corners, with some grain.
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	vec3 c = texture(TEXTURE, UV).rgb;
	float g = dot(c, vec3(0.3, 0.59, 0.11));
	c = mix(c, vec3(g) * vec3(1.12, 1.0, 0.8), 0.4);
	c *= 1.0 - 0.75 * smoothstep(0.35, 0.8, length(UV - 0.5));
	c += (hash(floor(UV * 420.0) + fract(TIME) * 9.0) - 0.5) * 0.045;
	COLOR = vec4(c * 1.12, 1.0);
}"""
	m.shader = sh
	_photo.material = m
	add_child(_photo)


# ---------------------------------------------------------------- what's in it
static func pages() -> Dictionary:
	return Profile.data["book"]


static func knows(kind: String) -> bool:
	return pages().has(kind)


static func secret(kind: String) -> bool:
	var p: Dictionary = pages().get(kind, {})
	return int(p.get("beat", 0)) + int(p.get("escape", 0)) + int(p.get("gift", 0)) > 0


static func secret_count() -> int:
	return Book.ORDER.filter(func(k: String) -> bool: return secret(k)).size()


## The pages there are now: the 13, page 14 once you know all their secrets, and the Stranger and the boss once you've met them
## (they came later: the 13 secrets that make Bigfoot your friend stay the same 13).
static func order() -> Array:
	return Book.ORDER + (["secret"] if secret_count() >= Book.ORDER.size() else []) + (["stranger", "zombie", "giant"] + DEEP + ["swallower"]).filter(func(k: String) -> bool: return knows(k))


static func met_count() -> int:
	return Book.ORDER.filter(func(k: String) -> bool: return knows(k)).size()


static func unread() -> int:
	return pages().values().filter(func(p: Dictionary) -> bool: return p.get("new", false) == true).size()


## Something happened with a creature: "met", "beat", "down" (it got you), "escape" or "gift". Says so on the screen when
## there's something new to read. Returns what it said.
func event(what: String, kind: String, day := 1) -> String:
	if not Book.PAGES.has(kind):
		return ""
	var fresh := not knows(kind)
	var had := secret(kind)
	if fresh:
		pages()[kind] = {"met": day, "beat": 0, "down": 0, "escape": 0, "gift": 0, "new": true}
	elif what == "met":
		return ""
	var p: Dictionary = pages()[kind]
	if what != "met":
		p[what] = int(p.get(what, 0)) + 1
	var say := ""
	if fresh:
		say = "New page in your creature book: %s (J)" % GD.creature_name(kind)
	elif secret(kind) and not had:
		p["new"] = true
		say = "You've learned a secret: %s (J)" % GD.creature_name(kind)
	if secret_count() >= Book.ORDER.size() and not knows("secret"):
		pages()["secret"] = {"new": true}
		say = "YOU KNOW ALL 13 SECRETS! There's a new page in your book... (J)"
	Profile.save()
	return say


# ---------------------------------------------------------------- opening and closing
func open(kind := "") -> void:
	if kind == "":                               # the first page you haven't read yet, or where you were
		for k: String in ["secret"] + order():
			if pages().get(k, {}).get("new", false) == true:
				kind = k
				break
	if kind != "":
		at = maxi(0, order().find(kind))
	_build_room()
	visible = true
	if game:
		game.me.busy = true
		if not Settings.has_arg("test"):
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		if not Net.is_online():                  # on your own, the forest waits while you read
			get_tree().paused = true
			_paused = true
	Sfx.play2d("wipe", -2.0, 0.9)
	_turn_to(at)


func close() -> void:
	if not visible:
		return
	visible = false
	if _room:
		_room.queue_free()                       # (nothing's drawn while it's shut)
		_room = null
		_model = null
	if _paused:
		_paused = false
		get_tree().paused = false
	if game:
		game.me.busy = false
		game.hud._grab()
	Sfx.play2d("wipe", -4.0, 1.2)
	closed.emit()


func _turn_to(i: int) -> void:
	at = posmod(i, order().size())
	var kind: String = order()[at]
	if knows(kind) and pages()[kind].get("new", false) == true:
		pages()[kind]["new"] = false
		Profile.save()
	_t = 0.0
	if _model:
		_model.queue_free()
	match kind:
		"clockjaw", "searchlight":
			_model = ClockjawModel.new() if kind == "clockjaw" else SearchlightModel.new()
			_model.set("ground", _flat)
		"faker": _model = FakerModel.new()
		"swallower": _model = SwallowerModel.new()
		"secret": _model = Node3D.new()
		_:
			_model = Beast.new() if not kind in DEEP else DeepModel.new()
			if kind in DEEP:
				_model.set("roof", func(_x: float, _z: float) -> float: return 3.6)
	_room.add_child(_model)
	if kind == "secret":
		Sites.hidden(_model, Vector3.ZERO)
	elif kind == "swallower":
		_model.call("setup", _flat)
	if kind == "faker":
		_model.call("setup", 0, _flat)
	elif _model is Beast:
		_model.call("setup", kind, _flat)
	if not knows(kind) and kind != "secret":
		_blacken(_model)
	_sun.light_energy = 0.6 if kind == "grey" else 1.5          # (or they'd come out white)
	var v: Array = VIEW[kind]
	var side := Vector3(0.3, 0, 0.95).normalized() * float(v[0])
	_cam.position = side + Vector3(0, v[2], 0)
	_cam.look_at(Vector3(0, v[1], 0) if kind != "worm" else Vector3(0, v[1], 2.5))


## Which creature's in the picture.
func model_kind() -> String:
	if _model is Beast:
		return _model.kind
	if _model is SwallowerModel:
		return "swallower"
	if order()[at] == "secret":
		return "secret"
	return "faker" if _model is FakerModel else ("searchlight" if _model is SearchlightModel else "clockjaw")


static func _flat(_x: float, _z: float) -> float:
	return 0.0


## Not met yet: only a black shape.
static var _black: StandardMaterial3D
static func _blacken(n: Node) -> void:
	if _black == null:
		_black = StandardMaterial3D.new()
		_black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_black.albedo_color = Color(0.015, 0.015, 0.02)
	if n is MeshInstance3D:
		(n as MeshInstance3D).material_override = _black
		for i in (n as MeshInstance3D).mesh.get_surface_count():
			(n as MeshInstance3D).set_surface_override_material(i, _black)
	elif n is Light3D:
		(n as Light3D).visible = false
	for c in n.get_children():
		_blacken(c)


## A little world of its own for the picture: some ground, some light, a pale mist.
func _build_room() -> void:
	if _room:
		return
	_room = SubViewport.new()
	_room.size = Vector2i(900, 720)
	_room.own_world_3d = true
	_room.msaa_3d = Viewport.MSAA_2X
	_room.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_room)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.4, 0.43, 0.4)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.8, 0.8)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.25
	env.fog_enabled = true
	env.fog_light_color = Color(0.4, 0.43, 0.4)
	env.fog_density = 0.012
	var we := WorldEnvironment.new()
	we.environment = env
	_room.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.75, 0.75, 0)
	sun.light_energy = 1.5
	sun.light_color = Color(1.0, 0.92, 0.78)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 45.0
	_room.add_child(sun)
	_sun = sun
	var floor_ := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(160, 160)
	floor_.mesh = pm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.2, 0.17, 0.11)
	fm.roughness = 1.0
	floor_.material_override = fm
	_room.add_child(floor_)
	_cam = Camera3D.new()
	_cam.fov = 52.0
	_room.add_child(_cam)
	_cam.current = true
	_photo.texture = _room.get_texture()


# ---------------------------------------------------------------- every frame
func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta
	if Input.is_action_just_pressed("right") or Input.is_action_just_pressed("next"):
		flip(1)
	elif Input.is_action_just_pressed("left") or Input.is_action_just_pressed("prev"):
		flip(-1)
	_pose(delta)
	queue_redraw()


func flip(by: int) -> void:
	Sfx.play2d("wipe", -6.0, 1.3)
	_turn_to(at + by)


## It breathes, looks about, and every few seconds does what it does.
func _pose(delta: float) -> void:
	if _model == null:
		return
	var kind: String = order()[at]
	if kind == "secret":
		_model.rotation.y = _t * 0.12
		return
	var c := fmod(_t, 8.0)
	var act := c > 4.6 and c < 7.0
	var yaw := PI + 0.3 + 0.35 * sin(_t * 0.5)          # (towards the camera, more or less)
	match kind:
		"clockjaw", "searchlight":
			_model.call("show_at", Vector3.ZERO, yaw, {"call": act and kind == "clockjaw", "listen": not act}, delta)
			if kind == "searchlight":
				_model.set("look", 0.5 * sin(_t * 0.7))
		"swallower": _model.call("show_at", {"what": "neck", "hole": Vector3(0, 0, -4), "yaw": yaw - 0.5, "s": 0.0, "out": clampf(_t / 2.0, 0.0, 1.0), "slam": 0.0, "aim": Vector3.ZERO, "shake": 2 if act else 0, "fallen": 0.0, "stage": 0, "speed": 0.0}, delta)
		"faker": _model.call("show_at", Vector3.ZERO, yaw, {"awake": knows(kind) and c > 1.2, "swing": c > 5.0 and c < 5.1, "speed": 0.0, "down": false}, delta)
		"hanger": _model.call("show_at", Vector3(0, 3.6, 0), yaw, {"drop": 1.1 * smoothstep(4.6, 5.4, c) * (1.0 - smoothstep(6.6, 7.2, c)), "wind": act, "look_at": _cam.position}, delta)
		"miner": _model.call("show_at", Vector3.ZERO, yaw, {"run": act, "swing": c > 5.4 and c < 5.5, "look": not act}, delta)
		"stoneman": _model.call("show_at", Vector3.ZERO, yaw, {"rise": smoothstep(1.4, 3.0, c), "wind": act, "swing": c > 6.0 and c < 6.1}, delta)
		"bats": _model.call("show_at", Vector3(0, 1.7, 0), yaw, {"run": true}, delta)
		"lurker": _model.call("show_at", Vector3(0, 0.9 + 0.2 * sin(_t), 1.5) + Vector3(sin(_t * 0.5), 0, cos(_t * 0.5)) * 1.6, _t * 0.5 - PI * 0.5, {"gape": 1.0 if act else 0.15}, delta)
		"borer": _model.call("show_at", Vector3.ZERO, yaw, {"awake": 1.0, "spin": 1.0 if act else 0.2, "gape": 1.0 if c > 2.0 and c < 4.0 else 0.0}, delta)
		_:
			var st := {"speed": 0.0, "run": false, "swing": c > 5.0 and c < 5.1 and kind in ["crawler", "copycat", "bonehowl", "longlegs", "digger"], "special": (act and kind in ["grey", "worm", "copycat"]) or (kind == "stranger" and c < 3.0), "wind": act and kind in ["bigfoot", "stag", "stranger"], "still_under": c < 1.6, "down": false}
			_model.call("show_at", Vector3.ZERO, yaw if kind != "worm" else PI + 0.3, st, delta)


func _gui_input(e: InputEvent) -> void:
	if not (e is InputEventMouseButton and (e as InputEventMouseButton).pressed and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT):
		return
	var p: Vector2 = (e as InputEventMouseButton).position
	for t: Array in _tabs:
		if (t[0] as Rect2).has_point(p):
			if int(t[1]) < 0:
				close()
			elif int(t[1]) >= 100:
				flip(1 if int(t[1]) == 101 else -1)
			else:
				Sfx.play2d("wipe", -6.0, 1.3)
				_turn_to(t[1])
			accept_event()
			return


# ---------------------------------------------------------------- drawing
## Handwriting, wrapped to a width. Returns how far down it went.
func _write(p: Vector2, text: String, px: int, wide: float, c := INK) -> float:
	text = Settings.keys(text)
	draw_multiline_string(_hand, p + Vector2(0, px), text, HORIZONTAL_ALIGNMENT_LEFT, wide, px, -1, c)
	return _hand.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, wide, px).y


## Handwriting on the ruled lines: y is the first line it goes on. Returns the next free one.
func _lines(x: float, y: float, text: String, px: int, wide: float, c := INK) -> float:
	for l: String in _wrap(Settings.keys(text), px, wide):
		draw_string(_hand, Vector2(x, y - 5.0), l, HORIZONTAL_ALIGNMENT_LEFT, -1, px, c)
		y += RULE
	return y


func _wrap(text: String, px: int, wide: float) -> PackedStringArray:
	var out := PackedStringArray([""])
	for w: String in text.split(" "):
		var with := w if out[-1] == "" else out[-1] + " " + w
		if out[-1] != "" and _hand.get_string_size(with, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > wide:
			out.append(w)
		else:
			out[-1] = with
	return out


func _wavy(a: Vector2, l: float, c: Color) -> void:
	var pts := PackedVector2Array()
	for i in 25:
		pts.append(a + Vector2(l * i / 24.0, 1.8 * sin(i * 1.1)))
	draw_polyline(pts, c, 2.0, true)


func _draw() -> void:
	_tabs.clear()
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.02, 0.02, 0.86))
	var w := minf(size.x - 90.0, 1260.0)
	var h := minf(size.y - 130.0, 720.0)
	var r := Rect2((size.x - w) * 0.5, (size.y - h) * 0.5 - 14.0, w, h)
	draw_rect(r.grow(18.0), Color(0.2, 0.11, 0.06))                    # leather, and the pages under this one
	draw_rect(r.grow(13.0), Color(0.29, 0.17, 0.09))
	for i in 4:
		draw_rect(Rect2(r.position + Vector2(-7.0 + i * 2.0, 7.0 - i * 2.0), r.size + Vector2(14.0 - i * 4.0, 0)), Color(0.72, 0.65, 0.5).darkened(0.12 * (3 - i) * 0.6))
	draw_rect(r, Color(0.87, 0.81, 0.66))
	var mid := r.position.x + w * 0.5
	var top := r.position.y + 58.0
	for i in int((h - 72.0) / RULE):                                    # ruled lines
		var y := top + i * RULE
		draw_line(Vector2(mid + 30, y), Vector2(r.end.x - 26, y), Color(0.35, 0.45, 0.6, 0.16), 1.0)
	for i in 26:                                                        # the fold down the middle
		draw_line(Vector2(mid - 26 + i * 2, r.position.y), Vector2(mid - 26 + i * 2, r.end.y), Color(0.25, 0.17, 0.08, 0.2 * (1.0 - absf(i - 13) / 13.0)), 2.0)
	for s: Array in [[0.13, 0.86, 44.0], [0.9, 0.12, 60.0], [0.62, 0.9, 30.0]]:
		draw_arc(r.position + r.size * Vector2(s[0], s[1]), s[2], 0.3, TAU, 40, Color(0.45, 0.3, 0.12, 0.14), 6.0, true)      # a cup stood here
	var kind: String = order()[at]
	var page: Dictionary = Book.PAGES.get(kind, {})
	var have := knows(kind) or kind == "secret"
	var p: Dictionary = pages().get(kind, {})
	# left: the photograph, its name, and what's happened between you
	var pw := w * 0.5 - 92.0
	var ph := minf(pw * 0.8, h - 210.0)
	pw = ph / 0.8
	var photo := Rect2(r.position.x + (w * 0.5 - pw) * 0.5, r.position.y + 34.0, pw, ph)
	draw_rect(Rect2(photo.position + Vector2(5, 7), photo.size).grow(11.0), Color(0, 0, 0, 0.22))
	draw_rect(photo.grow(11.0), Color(0.95, 0.93, 0.87))
	_photo.position = photo.position
	_photo.size = photo.size
	for c: Vector2 in [photo.position + Vector2(-6, -8), Vector2(photo.end.x + 6, photo.position.y - 8)]:          # tape
		draw_set_transform(c, -0.7 if c.x < photo.get_center().x else 0.7)
		draw_rect(Rect2(-34, -11, 68, 22), Color(0.88, 0.82, 0.55, 0.72))
		draw_set_transform(Vector2.ZERO)
	var y := photo.end.y + 20.0
	var x := r.position.x + 48.0
	var nm: String = GD.creature_name(kind) if have else "? ? ?"
	_write(Vector2(x, y), nm, 42, w * 0.5 - 70.0, RED if have else PALE)
	_wavy(Vector2(x, y + 56.0), minf(_hand.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 42).x, w * 0.5 - 90.0), Color(RED if have else PALE, 0.7))
	if knows(kind):                                                     # its footprint, in pencil
		var foot: Array = {"clockjaw": ["root", "iron"]}.get(kind, [kind])
		for i in foot.size():
			if Prints.SHAPES.has(foot[i]):
				var c: int = Prints.SHAPES[foot[i]][0]
				draw_texture_rect_region(Prints.picture(), Rect2(r.position.x + w * 0.5 - 88.0 - 56.0 * (foot.size() - 1 - i), y + 2.0, 54.0, 60.0), Rect2(72 * (c % 4), 72 * (c / 4), 72, 72), Color(INK, 0.6))
	y += 68.0
	if kind == "secret":
		_write(Vector2(x, y), "This page was here all the time.", 20, w * 0.5 - 80.0, INK)
	elif have:
		var bits: PackedStringArray = ["Met on day %d." % int(p.get("met", 1))]
		for e: Array in [["beat", "Beaten once.", "Beaten %d times."], ["escape", "Got away once.", "Got away %d times."], ["gift", "Left you a present.", "Left you %d presents."], ["down", "It got you once.", "It got you %d times."]]:
			var n := int(p.get(e[0], 0))
			if n > 0:
				bits.append(e[1] if n == 1 else e[2] % n)
		_write(Vector2(x, y), " ".join(bits), 20, w * 0.5 - 80.0, INK)
	else:
		_write(Vector2(x, y), "Not met yet.", 20, w * 0.5 - 80.0, PALE)
	# right: what you know
	x = mid + 38.0
	var wide := r.end.x - x - 34.0
	y = top
	if kind == "secret":
		_draw_secret(x, y, wide, r.end.y - 34.0)
	elif have:
		var used := 4
		for t: String in [page["when"], page["does"], page["do"], page["secret"]]:
			used += _wrap(t, 23, wide).size()
		var roomy := used + 3 <= int((h - 72.0) / RULE)                 # a line left empty between the parts, if there's room
		for e: Array in [["When?", page["when"]], ["What does it do?", page["does"]], ["What should I do?", page["do"]]]:
			y = _lines(x, y, e[0], 24, wide, RED)
			y = _lines(x, y, e[1], 23, wide) + (RULE if roomy else 0.0)
		var box := Rect2(x - 12.0, y - RULE + 3.0, wide + 22.0, 0.0)
		var open_ := secret(kind)
		var t: String = page["secret"] if open_ else page["earn"]
		box.size.y = (1 + _wrap(t, 23, wide).size()) * RULE + 4.0
		draw_rect(box, Color(0.96, 0.84, 0.42, 0.5) if open_ else Color(0.3, 0.25, 0.18, 0.12))
		draw_rect(box, Color(RED if open_ else PALE, 0.55), false, 2.0)
		y = _lines(x, y, "Secret!" if open_ else "Secret", 24, wide, RED if open_ else PALE)
		_lines(x, y, t, 23, wide, INK if open_ else PALE)
	else:
		y = _lines(x, y + 4.0 * RULE, "\"%s\"" % page["hint"], 30, wide, PALE)
		_lines(x, y + RULE, "This page fills in when you meet it.", 21, wide, Color(PALE, 0.8))
	# tabs along the bottom, one for each creature
	var all := order()
	var tw := w / all.size()
	for i in all.size():
		var k: String = all[i]
		var known: bool = knows(k) or k == "secret"
		var tab := Rect2(r.position.x + i * tw + 2.0, r.end.y + (14.0 if i != at else 9.0), tw - 4.0, 34.0)
		draw_rect(tab, Color(0.87, 0.81, 0.66) if i == at else (Color(0.7, 0.62, 0.46) if known else Color(0.4, 0.34, 0.26)))
		var tt: String = "14" if k == "secret" else (Book.PAGES[k]["tab"] if known else "?")
		var px := 15
		while px > 9 and _hand.get_string_size(tt, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > tab.size.x - 6.0:
			px -= 1
		draw_string(_hand, Vector2(tab.position.x, tab.position.y + 23.0), tt, HORIZONTAL_ALIGNMENT_CENTER, tab.size.x, px, INK if known or i == at else Color(0.8, 0.72, 0.56))
		if known and pages().get(k, {}).get("new", false) == true:
			draw_circle(Vector2(tab.end.x - 7.0, tab.position.y + 6.0), 6.0, Color(0.9, 0.16, 0.1))
		elif known and secret(k):
			_star(Vector2(tab.end.x - 8.0, tab.position.y + 7.0), 7.0)
		_tabs.append([tab, i])
	var f := ThemeDB.fallback_font
	draw_string(f, Vector2(r.position.x, r.position.y - 26.0), "CREATURE BOOK    %d of %d met,  %d secrets" % [met_count(), Book.ORDER.size(), secret_count()], HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Ui.ACID)
	var shut := Rect2(r.end.x - 118.0, r.position.y - 50.0, 118.0, 30.0)
	draw_string(f, Vector2(shut.position.x, shut.position.y + 23.0), "J: close", HORIZONTAL_ALIGNMENT_RIGHT, shut.size.x, 19, Ui.INK)
	_tabs.append([shut, -1])
	for s: int in [0, 1]:                                               # arrows at the sides
		var c := Vector2(r.position.x - 31.0 if s == 0 else r.end.x + 31.0, r.get_center().y)
		var d := -1.0 if s == 0 else 1.0
		draw_colored_polygon(PackedVector2Array([c + Vector2(d * 11, 0), c + Vector2(-d * 8, -17), c + Vector2(-d * 8, 17)]), Ui.ACID)
		_tabs.append([Rect2(c - Vector2(24, 42), Vector2(48, 84)), 100 + s])


## Page 14: thank you, and a map of this forest with a cross on it.
func _draw_secret(x: float, y: float, wide: float, bottom: float) -> void:
	y = _lines(x, y, "You know every secret in this forest.", 24, wide, RED)
	y = _lines(x, y, "So Bigfoot is your friend now. V: he fetches scrap. Hold E: you ride on his shoulders, and nobody hears you. And here's my secret: long ago somebody left a chest in a ring of 13 stones. Only you can open it.", 23, wide) + 8.0
	if game == null:
		_lines(x, y + RULE, "(Open this page in a forest, and there's a map here.)", 21, wide, PALE)
		return
	var side := minf(wide, bottom - y)
	var m := Rect2(x + (wide - side) * 0.5, y, side, side)
	draw_rect(m.grow(5.0), Color(0.35, 0.24, 0.12))
	draw_texture_rect(game.hud.atlas._paper.get_texture(), m, false, Color(1.0, 0.95, 0.85))
	var k := side / (GD.EDGE * 2.0)
	var put := func(p: Vector3) -> Vector2: return m.position + (Vector2(p.x, p.z) + Vector2.ONE * GD.EDGE) * k
	var e: Vector2 = put.call(Vector3.ZERO)
	var q: Vector2 = put.call(game.world.hidden)
	draw_circle(e, 6.0, Color(0.88, 0.1, 0.06))
	draw_string_outline(_hand, e + Vector2(-34, 24), "elevator", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, 6, Color(0.93, 0.87, 0.7, 0.9))
	draw_string(_hand, e + Vector2(-34, 24), "elevator", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, INK)
	var u: Vector2 = put.call(game.me.global_position)
	draw_circle(u, 5.0, Color(0.05, 0.05, 0.05))
	draw_circle(u, 3.2, Color.WHITE)
	draw_dashed_line(e, q, Color(RED, 0.75), 2.5, 8.0)
	draw_arc(q, 15.0, 0, TAU, 28, RED, 2.5, true)
	for s: float in [-1.0, 1.0]:
		draw_line(q + Vector2(-8, -8 * s), q + Vector2(8, 8 * s), RED, 4.0, true)
	draw_string_outline(_hand, q + Vector2(-20, -20), "here! (%s)" % Atlas.square(game.world.hidden), HORIZONTAL_ALIGNMENT_LEFT, -1, 19, 6, Color(0.93, 0.87, 0.7, 0.95))
	draw_string(_hand, q + Vector2(-20, -20), "here! (%s)" % Atlas.square(game.world.hidden), HORIZONTAL_ALIGNMENT_LEFT, -1, 19, RED)


func _star(c: Vector2, r: float) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		pts.append(c + Vector2.from_angle(-PI * 0.5 + i * PI / 5.0) * (r if i % 2 == 0 else r * 0.45))
	draw_colored_polygon(pts, Color(0.93, 0.66, 0.1))
