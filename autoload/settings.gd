extends Node
## Controls, options and command-line flags (for testing).
## Flags go after "--" on the command line, e.g.  godot --path . -- --solo --hour=21

const SAVE_PATH := "user://settings.cfg"

var mouse_sensitivity := 0.0025
var invert_y := false
var master_volume := 0.85
var music_volume := 0.5
## The picture. quality is the last ready-made choice (0 low, 1 high, 2 ultra); each part can also be set by itself, 0 to 2 (light: 3 is Max):
var quality := 2
var sharp := 2            # how many dots it's drawn with, and how smooth the edges are
var shadows := 2
var light := 2            # beams of light in the fog, soft corners, bounced light, puddles that reflect
var plants := 2           # how much grass and fern, and how far you see it
var bright := 1.0
var full := false         # full screen
var vsync := true
var show_fps := false
var small_map := true     # the round one in the corner
var goals := true         # suggest things to try
var fov := 78.0
var show_help := true     # H hides the keys box
var difficulty := "normal"
var deaths := true        # the scene of how you died
var gore := true          # blood on your mask when you get hurt
var args := {}

## Every action, its keys and buttons. Mouse buttons: 1 left, 2 right, 3 middle.
const BINDINGS := {
	"forward": {"keys": [KEY_W, KEY_UP]},
	"back": {"keys": [KEY_S, KEY_DOWN]},
	"left": {"keys": [KEY_A, KEY_LEFT]},
	"right": {"keys": [KEY_D, KEY_RIGHT]},
	"jump": {"keys": [KEY_SPACE], "joy": [JOY_BUTTON_A]},
	"sprint": {"keys": [KEY_SHIFT], "joy": [JOY_BUTTON_LEFT_STICK]},
	"crouch": {"keys": [KEY_C, KEY_CTRL], "joy": [JOY_BUTTON_RIGHT_STICK]},
	"fire": {"mouse": [MOUSE_BUTTON_LEFT]},
	"aim": {"mouse": [MOUSE_BUTTON_RIGHT]},
	"use": {"keys": [KEY_E], "joy": [JOY_BUTTON_X]},
	"reload": {"keys": [KEY_R], "joy": [JOY_BUTTON_B]},
	"light": {"keys": [KEY_F], "joy": [JOY_BUTTON_DPAD_DOWN]},
	"build": {"keys": [KEY_B], "joy": [JOY_BUTTON_Y]},
	"heal": {"keys": [KEY_T], "joy": [JOY_BUTTON_DPAD_UP]},
	"slot1": {"keys": [KEY_1]},
	"slot2": {"keys": [KEY_2]},
	"slot3": {"keys": [KEY_3]},
	"slot4": {"keys": [KEY_4]},
	"slot5": {"keys": [KEY_5]},
	"slot6": {"keys": [KEY_6]},
	"slot7": {"keys": [KEY_7]},
	"slot8": {"keys": [KEY_8]},
	"slot9": {"keys": [KEY_9]},
	"slot10": {"keys": [KEY_0]},
	"goggles": {"keys": [KEY_Z]},
	"wind": {"keys": [KEY_K]},
	"seat": {"keys": [KEY_X]},
	"box": {"keys": [KEY_G]},
	"flare": {"keys": [KEY_N]},
	"ping": {"keys": [KEY_Y], "mouse": [MOUSE_BUTTON_MIDDLE]},
	"map": {"keys": [KEY_M], "joy": [JOY_BUTTON_DPAD_RIGHT]},
	"next": {"mouse": [MOUSE_BUTTON_WHEEL_DOWN], "joy": [JOY_BUTTON_RIGHT_SHOULDER]},
	"prev": {"mouse": [MOUSE_BUTTON_WHEEL_UP], "joy": [JOY_BUTTON_LEFT_SHOULDER]},
	"help": {"keys": [KEY_H]},
	"list": {"keys": [KEY_L]},
	"book": {"keys": [KEY_J]},
	"whistle": {"keys": [KEY_V]},
	"menu": {"keys": [KEY_ESCAPE], "joy": [JOY_BUTTON_START]},
}


signal picture_changed


## Until 28 December 2026 the game was called Alarm Head, and kept its files under that name: bring somebody's settings, creature
## book, saved forest and pictures along, once. Never in a test (--profile): that would copy them long before they start this version.
func _bring_old() -> void:
	if has_arg("profile") or DisplayServer.get_name() == "headless":          # (nor when a tool runs without a window: nobody plays like that)
		return
	bring(OS.get_user_data_dir().get_base_dir().path_join("Alarm Head The Forest"), OS.get_user_data_dir())


## What isn't here yet comes from the old folder; the old one stays as it is.
static func bring(old: String, here: String) -> void:
	if not DirAccess.dir_exists_absolute(old):
		return
	DirAccess.make_dir_recursive_absolute(here)
	for f: String in ["settings.cfg", "profile.json", "forest.save"]:
		if FileAccess.file_exists(old.path_join(f)) and not FileAccess.file_exists(here.path_join(f)):
			DirAccess.copy_absolute(old.path_join(f), here.path_join(f))
	var pics := "photos_player"
	if DirAccess.dir_exists_absolute(old.path_join(pics)) and not DirAccess.dir_exists_absolute(here.path_join(pics)):
		DirAccess.make_dir_recursive_absolute(here.path_join(pics))
		for f: String in DirAccess.get_files_at(old.path_join(pics)):
			DirAccess.copy_absolute(old.path_join(pics).path_join(f), here.path_join(pics).path_join(f))


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--"):
			var s := a.substr(2)
			var eq := s.find("=")
			args[s.substr(0, eq) if eq >= 0 else s] = s.substr(eq + 1) if eq >= 0 else "1"
	if has_arg("shots"):               # test windows never take the keyboard or the mouse
		get_window().set_flag(Window.FLAG_NO_FOCUS, true)
	_bring_old()
	_setup_inputs()
	if not "apple" in RenderingServer.get_video_adapter_name().to_lower():
		# (a laptop with no graphics card of its own starts on Low, as in Goat War Front)
		set_quality(0 if RenderingServer.get_video_adapter_type() == RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU else 1)
	_load()
	if has_arg("quality"):
		set_quality(clampi(int(arg("quality")), 0, 2))
	apply_window()
	apply_audio()
	apply_picture()
	get_tree().root.size_changed.connect(apply_picture)
	if has_arg("exit-after"):
		get_tree().create_timer(float(arg("exit-after")), true, false, true).timeout.connect(quit_game)


func has_arg(n: String) -> bool:
	return args.has(n)


func arg(n: String, fallback := "") -> String:
	return str(args.get(n, fallback))


## Quit cleanly: sounds stopped first (sounds still playing at quit show up as leak warnings).
func quit_game() -> void:
	if has_arg("probe"):
		printerr("BYE")          # (for timing how long closing takes)
	Sfx.stop_all()
	_make_sure()
	await get_tree().create_timer(0.12, true, false, true).timeout
	if has_arg("hang"):              # (tests/closes.sh: as if it had frozen)
		OS.delay_msec(60000)
	get_tree().quit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:          # (the window's red button, or Cmd+Q)
		_make_sure()


## Now and then Godot itself freezes while closing (all its threads wait for each other; seen on the first start of a new
## version). Everything's saved by now, so a little helper ends the game if it's still there after 8 seconds.
func _make_sure() -> void:
	if not OS.has_feature("template") or not OS.get_name() in ["macOS", "Linux"]:
		return
	var id := OS.get_process_id()
	OS.create_process("/bin/sh", ["-c", "sleep 8; case \"$(ps -o command= -p %d)\" in *Clockjaw*) kill -9 %d;; esac" % [id, id]])


# ---------------------------------------------------------------- what's written on the keys
## The game finds its keys by their place, so W, A, S and D are together on every keyboard. But on a German one the key where Z would be says Y, and
## on a French one the key where W would be says Z. key_names: what an American keyboard says -> what this one says, where that's different.
var key_names := {}
var _named := {}
const PRETEND := {"de": {"Y": "Z", "Z": "Y"}, "fr": {"A": "Q", "W": "Z", "Z": "W", "M": ","}}          # (--keys=de: tests)

func name_keys() -> void:
	key_names.clear()
	_named.clear()
	for action: String in BINDINGS:
		for k: int in BINDINGS[action].get("keys", []):
			if k < KEY_A or k > KEY_Z:
				continue
			var us := String.chr(k)
			var here := us
			if has_arg("keys"):
				here = PRETEND.get(arg("keys"), {}).get(us, us)
			elif DisplayServer.get_name() != "headless":
				var l := DisplayServer.keyboard_get_label_from_physical(k as Key)
				if l > 32 and l < 0x250:          # (Greek or Russian keys have the American letters on them as well)
					here = String.chr(l).to_upper()
			if here != us:
				key_names[us] = here


## A line for the screen, with this keyboard's names for the keys: "Goggles (Z)" -> "Goggles (Y)". A key is a capital letter by itself.
func keys(t: String) -> String:
	if key_names.is_empty() or t == "":
		return t
	if _named.has(t):
		return _named[t]
	var out := ""
	for i in t.length():
		var c := t[i]
		if key_names.has(c) and not _wordy(t, i - 1) and not _wordy(t, i + 1) and not (i > 0 and t[i - 1] in ["'", "\u2019"]) and not t.substr(i, 3) == "M. " and not (c == "A" and _article(t, i)):
			c = key_names[c]
		out += c
	if _named.size() > 1500:
		_named.clear()
	_named[t] = out
	return out


static func _wordy(t: String, i: int) -> bool:
	if i < 0 or i >= t.length():
		return false
	var u := t.unicode_at(i)
	return (u >= 48 and u <= 57) or (u >= 65 and u <= 90) or (u >= 97 and u <= 122) or u > 191


## "A box of ammo", not the key.
static func _article(t: String, i: int) -> bool:
	return t.length() > 1 and not (t.substr(i).begins_with("A or D") or t.substr(i).begins_with("A and D") or t.substr(i).begins_with("A S D"))


func _setup_inputs() -> void:
	name_keys()
	for action: String in BINDINGS:
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.2)
		var b: Dictionary = BINDINGS[action]
		for k: int in b.get("keys", []):
			var e := InputEventKey.new()
			e.physical_keycode = k as Key
			InputMap.action_add_event(action, e)
		for m: int in b.get("mouse", []):
			var e := InputEventMouseButton.new()
			e.button_index = m as MouseButton
			InputMap.action_add_event(action, e)
		for j: int in b.get("joy", []):
			var e := InputEventJoypadButton.new()
			e.button_index = j as JoyButton
			InputMap.action_add_event(action, e)
	for ax: Array in [["forward", JOY_AXIS_LEFT_Y, -1.0], ["back", JOY_AXIS_LEFT_Y, 1.0], ["left", JOY_AXIS_LEFT_X, -1.0],
			["right", JOY_AXIS_LEFT_X, 1.0], ["fire", JOY_AXIS_TRIGGER_RIGHT, 1.0], ["aim", JOY_AXIS_TRIGGER_LEFT, 1.0]]:
		var e := InputEventJoypadMotion.new()
		e.axis = ax[1]
		e.axis_value = ax[2]
		InputMap.action_add_event(ax[0], e)


func _load() -> void:
	var c := ConfigFile.new()
	if c.load(SAVE_PATH) != OK:
		return
	mouse_sensitivity = clampf(float(c.get_value("controls", "mouse_sensitivity", mouse_sensitivity)), 0.0003, 0.01)
	invert_y = bool(c.get_value("controls", "invert_y", invert_y))
	show_help = bool(c.get_value("controls", "show_help", show_help))
	master_volume = clampf(float(c.get_value("audio", "master", master_volume)), 0.0, 1.0)
	music_volume = clampf(float(c.get_value("audio", "music", music_volume)), 0.0, 1.0)
	set_quality(clampi(int(c.get_value("video", "quality", quality)), 0, 2))
	sharp = clampi(int(c.get_value("video", "sharp", sharp)), 0, 2)
	shadows = clampi(int(c.get_value("video", "shadows", shadows)), 0, 2)
	light = clampi(int(c.get_value("video", "light", light)), 0, 3)
	plants = clampi(int(c.get_value("video", "plants", plants)), 0, 2)
	bright = clampf(float(c.get_value("video", "bright", bright)), 0.6, 1.6)
	full = bool(c.get_value("video", "full", full))
	vsync = bool(c.get_value("video", "vsync", vsync))
	small_map = bool(c.get_value("video", "small_map", small_map))
	goals = bool(c.get_value("video", "goals", goals))
	show_fps = bool(c.get_value("video", "show_fps", show_fps))
	fov = clampf(float(c.get_value("video", "fov", fov)), 60.0, 100.0)
	difficulty = str(c.get_value("game", "difficulty", difficulty))
	gore = bool(c.get_value("game", "gore", gore))
	deaths = bool(c.get_value("game", "deaths", deaths))
	if not difficulty in ["easy", "normal", "hard"]:
		difficulty = "normal"


func save() -> void:
	if has_arg("profile"):
		return                       # test runs never change the real settings
	var c := ConfigFile.new()
	c.set_value("controls", "mouse_sensitivity", mouse_sensitivity)
	c.set_value("controls", "invert_y", invert_y)
	c.set_value("controls", "show_help", show_help)
	c.set_value("audio", "master", master_volume)
	c.set_value("audio", "music", music_volume)
	for k: String in ["quality", "sharp", "shadows", "light", "plants", "bright", "full", "vsync", "show_fps", "small_map", "goals"]:
		c.set_value("video", k, get(k))
	c.set_value("video", "fov", fov)
	c.set_value("game", "difficulty", difficulty)
	c.set_value("game", "gore", gore)
	c.set_value("game", "deaths", deaths)
	c.save(SAVE_PATH)


## Low, High or Ultra: every part of the picture at once.
func set_quality(q: int) -> void:
	quality = q
	sharp = q
	shadows = q
	light = q
	plants = q


## Is everything on the same ready-made choice? (-1: a mixture of your own)
func preset() -> int:
	return sharp if sharp == shadows and shadows == light and light == plants else -1


## What every picture setting does to the whole window (the forest does its own part: world.apply_picture). From Goat
## War Front's look.gd and battle.gd: drawn a bit smaller and sharpened on screens with very small dots, smooth edges,
## ground that stays sharp far away.
func apply_picture() -> void:
	var fine := [48, 56, 64, 80][light] as int
	RenderingServer.environment_set_volumetric_fog_volume_size(fine, fine)
	RenderingServer.directional_shadow_atlas_set_size([1024, 2048, 4096][shadows], true)
	RenderingServer.directional_soft_shadow_filter_set_quality([RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW, RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_LOW][shadows])
	RenderingServer.positional_soft_shadow_filter_set_quality([RenderingServer.SHADOW_QUALITY_HARD, RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM][shadows])
	# corners' soft shade and bounced light at half size, as in Goat War Front: hard to tell apart, and far cheaper
	RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_LOW if light < 2 else RenderingServer.ENV_SSAO_QUALITY_MEDIUM, true, 0.5, 2, 40.0, 120.0)
	RenderingServer.environment_set_ssil_quality(RenderingServer.ENV_SSIL_QUALITY_LOW, true, 0.5, 3, 40.0, 120.0)
	var vp := get_tree().root
	vp.positional_shadow_atlas_size = [1024, 2048, 4096][shadows]
	vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_DISABLED, Viewport.MSAA_2X][sharp]
	vp.screen_space_aa = [Viewport.SCREEN_SPACE_AA_FXAA, Viewport.SCREEN_SPACE_AA_SMAA, Viewport.SCREEN_SPACE_AA_SMAA][sharp]
	vp.anisotropic_filtering_level = [Viewport.ANISOTROPY_4X, Viewport.ANISOTROPY_16X, Viewport.ANISOTROPY_16X][sharp]
	vp.use_debanding = true
	var tall: float = [640.0, 820.0, 1000.0][sharp]
	var scale := clampf(tall / maxf(float(vp.size.y), 1.0), 0.4, 1.0)
	if has_arg("render-scale"):
		scale = clampf(float(arg("render-scale")), 0.3, 1.0)
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if scale < 0.99 else Viewport.SCALING_3D_MODE_BILINEAR
	vp.scaling_3d_scale = scale
	vp.fsr_sharpness = 0.25
	vp.texture_mipmap_bias = clampf(log(scale) / log(2.0), -0.5, 0.0)
	picture_changed.emit()


## Full screen and smooth frames. Test windows are left as they are.
func apply_window() -> void:
	if has_arg("shots") or has_arg("test") or DisplayServer.get_name() == "headless":
		return
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)
	var now := get_window().mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]
	if now != full:
		get_window().mode = Window.MODE_FULLSCREEN if full else Window.MODE_WINDOWED


func apply_audio() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(master_volume, 0.0001)))
	var sfx := get_node_or_null("/root/Sfx")
	if sfx and sfx.is_node_ready():
		sfx.set_music_volume(music_volume)
