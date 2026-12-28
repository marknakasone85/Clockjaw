extends Node3D
## The main menu, with something standing among the trees behind it.

const GD := preload("res://scripts/data/game_data.gd")
const Ui := preload("res://scripts/game/ui.gd")
const World := preload("res://scripts/game/world.gd")
const ClockjawModel := preload("res://scripts/game/clockjaw_model.gd")
const BookPages := preload("res://scripts/game/book.gd")
const Licences := preload("res://scripts/menu/licences.gd")

var world: World
var cam: Camera3D
var ui: CanvasLayer
var page: Control
var _clockjaw: ClockjawModel
var _book: BookPages
var _spot := Vector3(8.5, 0, -17.0)
var _call := 9.0
var _t := 0.0
var _status: Label
var _list: VBoxContainer
var _roster: VBoxContainer
var _page_name := ""
var _code_row: Control    # the box for a host's code: only there when a host asks for one
var _fix: Button          # "open the Mac's Local Network setting", shown while the Mac keeps the game off the Wi-Fi


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = false
	if _flags():
		return
	world = World.new()
	add_child(world)
	Net.cfg["seed"] = 7
	world.build(7, false)
	cam = Camera3D.new()
	cam.fov = 55.0
	add_child(cam)
	cam.current = true
	_clockjaw = ClockjawModel.new()
	_clockjaw.ground = world.ground
	add_child(_clockjaw)
	ui = CanvasLayer.new()
	add_child(ui)
	Net.roster_changed.connect(_refresh)
	Net.hosts_changed.connect(_refresh)
	Net.status.connect(func(s: String) -> void:
		if _status:
			_status.text = s
		if not Net.is_online() and _page_name == "lobby":
			show_together()
		elif _page_name == "together" and Net.need_code:          # (turned away for the code: the box appears)
			_refresh())
	Sfx.music_play("menu")
	if Net.is_online():
		show_lobby()
	else:
		show_main()
		if Net.last_status != "" and _status:
			_status.text = Net.last_status
			Net.last_status = ""
	var p := Settings.arg("page")
	if p == "lobby" and not Net.is_online():          # (a picture of the host's lobby)
		Net.host_game()
	if p != "":
		call("show_" + p)
	if Settings.has_arg("shots"):
		_shot()


## Straight into a game, for tests: --solo, --host, --join=ip, --continue (the saved forest)
func _flags() -> bool:
	var c := {"difficulty": Settings.arg("difficulty", "normal"), "seed": int(Settings.arg("seed", "7")), "load": Settings.has_arg("load"), "start": int(Settings.arg("start", "1"))}
	if Settings.has_arg("continue"):          # (the same as the Continue button)
		Settings.args.erase("continue")
		Net.start_offline.call_deferred(_save_cfg(Profile.read_save()))
		return true
	if Settings.has_arg("solo"):
		Settings.args.erase("solo")
		Net.start_offline.call_deferred(c)
		return true
	if Settings.has_arg("host"):
		Settings.args.erase("host")
		Net.host_game()
		Net.start_game.call_deferred(c)
		return true
	if Settings.has_arg("join"):
		var ip := Settings.arg("join")
		Settings.args.erase("join")
		Net.join_game(ip)
		return true
	return false


func _shot() -> void:
	await get_tree().create_timer(float(Settings.arg("shot-delay", "4"))).timeout
	get_viewport().get_texture().get_image().save_png(Settings.arg("shots") + "/menu_%s.png" % _page_name)
	Settings.quit_game()


func _process(delta: float) -> void:
	if world == null:
		return
	if is_instance_valid(_fix):
		var deaf: bool = _page_name == "together" and Net.found_hosts.values().any(func(h: Dictionary) -> bool: return h["warned"] and not h["direct"])
		_fix.visible = (Net.lan_blocked or deaf) and OS.get_name() == "macOS" and _page_name in ["together", "lobby"]
		if _fix.visible and Net.lan_blocked and is_instance_valid(_status) and _status.text == "":
			_status.text = Net.lan_help()
	_t += delta
	world.show_time(19.25, false, delta)
	world.bunker.show_state(0.0, delta, cam.position, null)
	world.grow(cam.position, 8 if _t < 2.0 else 1)
	cam.position = Vector3(5.0 + sin(_t * 0.07) * 1.0, world.ground(5, 13) + 1.7 + sin(_t * 0.11) * 0.12, 13.5)
	cam.look_at(Vector3(-4.2, 4.6, -16))
	if _book and _book.visible and (Input.is_action_just_pressed("menu") or Input.is_action_just_pressed("book")):
		_book.close()
	_call -= delta
	if _call < 0.0:                       # now and then it lifts its head and wails
		if _call < -5.0:
			_call = randf_range(14.0, 30.0)
	elif _call < delta:
		Sfx.play3d("clock_wail", _clockjaw.head_at, -7.0)
	_clockjaw.show_at(Vector3(_spot.x, world.ground(_spot.x, _spot.z), _spot.z), PI - 0.1, {"call": _call < 0.0, "listen": fmod(_t, 17.0) > 11.0}, delta)
	Sfx.loop3d("wind", "wind", cam.position, -3.0)
	Sfx.loop3d("tick", "clock_tick", _clockjaw.head_at, 3.0)
	Sfx.loop3d("crickets", "crickets", cam.position + Vector3(3, 0, -2), -8.0)


# ---------------------------------------------------------------- pages
func _show(n: String, items: Array, wide := 460.0) -> void:
	_page_name = n
	if page:
		page.queue_free()
	page = MarginContainer.new()
	page.theme = Ui.theme()
	page.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	for side: String in ["left", "top", "bottom"]:
		page.add_theme_constant_override("margin_" + side, 56)
	var v := Ui.column([], 14)
	v.custom_minimum_size.x = wide
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	var title := Ui.label("CLOCKJAW\nWAKE UP" if n == "main" else "CLOCKJAW: WAKE UP", 76 if n == "main" else 34, Ui.ACID)
	title.add_theme_constant_override("line_spacing", -16)
	title.add_theme_constant_override("outline_size", 14)
	title.add_theme_color_override("font_outline_color", Color(0.03, 0.04, 0.04))
	v.add_child(title)
	for i: Control in items:
		v.add_child(i)
	_status = Ui.label("", 19, Ui.AMBER, wide)
	v.add_child(_status)
	_fix = Ui.button("Open that setting", func() -> void: Net.open_lan_settings(), 300)
	_fix.visible = false
	v.add_child(_fix)
	page.add_child(v)
	ui.add_child(page)


func _gap(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size.y = h
	return c


func show_main() -> void:
	Net.stop_listening()
	var items: Array = [Ui.label("It can't see you. It can hear you.", 22, Ui.INK), _gap(10)]
	var save := Profile.read_save()
	var back := Net.rejoin_info()
	if not back.is_empty():          # dropped out? one click and you're back in, with your things
		var jb := Ui.button("Join %s's forest again" % str(back.get("host", "the host")).substr(0, 16), func() -> void:
			var err := Net.rejoin()
			_status.text = err if err != "" else "Joining again...", 400)
		jb.add_theme_color_override("font_color", Ui.ACID)
		items.append(jb)
	if not save.is_empty():
		items.append(Ui.button("Continue (day %d)" % int(save["st"]["day"]), func() -> void: Net.start_offline(_save_cfg(save)), 400))
	items.append(Ui.button("New game on your own", func() -> void: show_new(), 400))
	items.append(Ui.button("Play together on the Wi-Fi", func() -> void: show_together(), 400))
	items.append(Ui.button("Creature book (%d of 13)" % BookPages.met_count(), func() -> void: show_book(), 400))
	items.append(Ui.button("How to play", func() -> void: show_how(), 400))
	items.append(Ui.button("Settings", func() -> void: show_settings(), 400))
	items.append(Ui.button("Quit", func() -> void: Settings.quit_game(), 400))
	if int(Profile.data["best_day"]) > 1:
		items.append(Ui.label("Your best: day %d" % int(Profile.data["best_day"]), 20, Ui.DIM))
	_show("main", items)


func _save_cfg(save: Dictionary) -> Dictionary:
	return {"difficulty": save["difficulty"], "seed": save["seed"], "load": true, "air": bool(save.get("air", false)), "avoid": save.get("avoid", (save.get("builds", []) as Array).map(func(b: Array) -> Vector2: return Vector2((b[1] as Vector3).x, (b[1] as Vector3).z)))}


func _difficulty_row() -> Control:
	var g := ButtonGroup.new()
	var h := Ui.row([])
	for d: String in ["easy", "normal", "hard"]:
		var b := Ui.button(GD.DIFFICULTY[d]["name"], func() -> void:
			Settings.difficulty = d
			Settings.save(), 130)
		b.toggle_mode = true
		b.button_group = g
		b.button_pressed = Settings.difficulty == d
		h.add_child(b)
	return h


var _start := 1

## Which day to begin on: later ones have more creatures from the first minute.
func _start_row() -> Control:
	var g := ButtonGroup.new()
	var h := Ui.row([])
	for d: int in [1, 4, 7, 10]:
		var b := Ui.button("Day %d" % d, func() -> void: _start = d, 98)
		b.toggle_mode = true
		b.button_group = g
		b.button_pressed = _start == d
		h.add_child(b)
	return h


func show_new() -> void:
	var items: Array = [Ui.label("How hard?", 24), _difficulty_row(), Ui.label("Start on", 24), _start_row(), Ui.label("Later days have more creatures (day 10 has the boss!), and you begin with some scrap. Only games from day 1 count for your best.", 17, Ui.DIM, 440), _gap(4)]
	if Profile.has_save():
		items.append(Ui.label("This replaces your saved game.", 18, Ui.AMBER, 440))
	items.append(Ui.button("Start", func() -> void: Net.start_offline({"difficulty": Settings.difficulty, "seed": randi() % 100000, "load": false, "start": _start}), 400))
	items.append(Ui.button("Back", show_main, 400))
	_show("new", items)


func _name_row() -> Control:
	var e := LineEdit.new()
	e.text = Profile.player_name()
	e.max_length = 16
	e.custom_minimum_size.x = 260
	e.text_changed.connect(func(s: String) -> void:
		Profile.data["name"] = s
		Profile.save())
	return Ui.row([Ui.label("Your name", 22), e])


func show_together() -> void:
	_list = Ui.column([], 8)
	var ip := LineEdit.new()
	ip.placeholder_text = "192.168.1.20"
	ip.text = str(Profile.data["last_ip"])
	ip.custom_minimum_size.x = 230
	var code := LineEdit.new()
	code.placeholder_text = "1234"
	code.text = Net.typed_code
	code.max_length = 4
	code.custom_minimum_size.x = 110
	code.text_changed.connect(func(s: String) -> void: Net.typed_code = s.strip_edges())
	_code_row = Ui.row([Ui.label("This host asks for a code (it's on their screen):", 20), code])
	_code_row.visible = false
	var items: Array = [_name_row(), _gap(6),
		Ui.button("Host: open my forest to friends", func() -> void:
			var err := Net.host_game()
			if err == "":
				show_lobby()
			else:
				_status.text = err, 440),
		_gap(6), Ui.label("Games on this Wi-Fi (click one to join):", 22), _list, _code_row,
		Ui.row([ip, Ui.button("Join this address", func() -> void:
			Profile.data["last_ip"] = ip.text
			Profile.save()
			var err := Net.join_game(ip.text)
			if err != "":
				_status.text = err, 240)]),
		Ui.row([Ui.button("Back", func() -> void:
			Net.leave(false)
			show_main(), 200),
			# (for working out what went wrong: connection.log says what the connection did, with the time)
			Ui.button("Show the connection log", func() -> void: OS.shell_show_in_file_manager(ProjectSettings.globalize_path(Net.log_path())), 320)])]
	_show("together", items, 560)
	if not Net.start_listening():
		_status.text = "Can't look for games (is the game open twice?). Use the address instead."
	_refresh()
	if Settings.has_arg("find"):
		_find_test()


## Tests (--find): joins the first game that turns up, by pressing its own button in the list, the way a kid does.
## (Goat War Front's lesson: a test that calls the function behind a button doesn't notice a button that does nothing.)
func _find_test() -> void:
	for i in 300:
		await get_tree().create_timer(0.1).timeout
		if not is_inside_tree() or _page_name != "together" or not is_instance_valid(_list):
			return
		for c: Node in _list.get_children():
			if c is Button and not c.is_queued_for_deletion() and not (c as Button).disabled:
				print("ok     found a game on the list and pressed its button: %s" % (c as Button).text)
				(c as Button).pressed.emit()
				return
	print("FAILED no game turned up on the list")


func show_lobby() -> void:
	_roster = Ui.column([], 6)
	var items: Array = [Ui.label("WHO'S COMING", 26), _roster, _gap(6)]
	if Net.is_host():
		if Net.join_code != "":
			items.append(Ui.label("JOIN CODE:  %s" % Net.join_code, 40, Ui.ACID))
		items.append(Ui.label("Friends on your Wi-Fi pick Play together, then click your forest%s.\nYour address: %s" % [" and type this code" if Net.join_code != "" else "", ", ".join(Net.local_addresses())], 19, Ui.DIM, 560))
		var ask := CheckBox.new()
		ask.text = "Ask friends for a code"
		ask.button_pressed = Net.join_code != ""
		ask.toggled.connect(func(on: bool) -> void:
			Net.set_ask_code(on)
			show_lobby.call_deferred())
		items.append(ask)
		items.append(_difficulty_row())
		items.append(Ui.row([Ui.label("Start on", 20), _start_row()]))
		var save := Profile.read_save()
		if not save.is_empty():
			items.append(Ui.button("Continue (day %d)" % int(save["st"]["day"]), func() -> void: Net.start_game(_save_cfg(save)), 440))
		items.append(Ui.button("Start a new game", func() -> void: Net.start_game({"difficulty": Settings.difficulty, "seed": randi() % 100000, "load": false, "start": _start}), 440))
	else:
		items.append(Ui.label("Waiting for the host to start...", 22, Ui.AMBER))
	items.append(Ui.button("Leave", func() -> void:
		Net.leave(false)
		show_together(), 200))
	_show("lobby", items, 580)
	_refresh()


func _refresh() -> void:
	if not is_inside_tree() or ui == null:
		return
	if Net.is_online() and _page_name in ["together", "main"] and not Net.is_host():
		show_lobby()
		return
	if _page_name == "together" and is_instance_valid(_list):
		for c in _list.get_children():
			c.queue_free()
		if Net.found_hosts.is_empty():
			_list.add_child(Ui.label("Looking...", 20, Ui.DIM))
		var coded := Net.need_code
		for k: String in Net.found_hosts:
			var h: Dictionary = Net.found_hosts[k]
			coded = coded or (h["code"] and h["same"])
			var b := Ui.button("%s's forest  (%d/%d%s%s)" % [h["host"], h["players"], GD.MAX_PLAYERS, ", playing now" if h["in_game"] else "", ", needs a code" if h["code"] else ""], func() -> void:
				if h["code"] and Net._my_code() == "":
					_status.text = "That host asks for a code. It's on their screen: type it in the box, then click the forest again."
				else:
					Net.join_game(h["ip"], h["port"]), 440)
			b.disabled = not h["same"] or h["players"] >= GD.MAX_PLAYERS
			if not h["same"]:
				b.text = "%s's forest: a different version" % h["host"]
			_list.add_child(b)
			if not h["same"]:
				_list.add_child(Ui.label("Put the newest version on both computers.", 18, Ui.AMBER, 540))
			elif h["warned"] and not h["direct"]:
				_list.add_child(Ui.label(Net.cant_reach(), 18, Ui.AMBER, 540))
		if is_instance_valid(_code_row):
			_code_row.visible = coded
	elif _page_name == "lobby" and is_instance_valid(_roster):
		for c in _roster.get_children():
			c.queue_free()
		var i := 0
		for id: int in Net.players:
			_roster.add_child(Ui.label("%s%s" % [Net.player_name(id), "  (host)" if id == 1 else ""], 24, GD.TEAM_COLORS[i % 4].lightened(0.3)))
			i += 1


## The same book as in the game, open over the menu.
func show_book() -> void:
	if _book == null:
		_book = BookPages.new()
		ui.add_child(_book)
	ui.move_child(_book, -1)
	_page_name = "book"
	page.visible = false
	_book.open()
	if not _book.closed.is_connected(show_main):
		_book.closed.connect(show_main)


func show_settings() -> void:
	_show("settings", [Ui.settings_rows(), Ui.row([Ui.button("Back", show_main, 200), Ui.button("Credits and licences", show_licences, 280)], 16)], 560)


func show_licences() -> void:
	var t := RichTextLabel.new()
	t.threaded = true
	t.selection_enabled = true
	t.custom_minimum_size = Vector2(1000, 560)
	t.add_theme_font_size_override("normal_font_size", 16)
	t.text = Licences.ours() + "\n\n" + Licences.godot()
	var pc := PanelContainer.new()
	pc.add_child(t)
	_show("licences", [pc, Ui.button("Back", show_settings, 200)], 1060)


func show_how() -> void:
	var t := [["Clockjaw", "It's blind, and it never stops listening. Run near it, its alarm goes off, and it crawls after you, fast. Nothing hurts it."],
		["Being quiet", "If its ticking stops, it heard you. Hold C to crouch: it can't hear that. Walking is quiet. Running, chopping, shooting and driving are loud."],
		["If it chases you", "It goes to the last noise it heard. Stop, crouch and sneak away, or get into a hut or a high tree house. It can't get in."],
		["Huts", "Chop trees for wood (1 is the axe), then press B. Sleep in the bed, keep things in the chest. It might step on a hut: that takes half your health."],
		["Tree houses", "Put a ladder on a tree, then a tree house. W and S choose how high. Lower than 6 m it's cheap, but Clockjaw can reach in. Then go round the tree!"],
		["Tracks", "Two lines in the ground are a truck, one is a motorbike: follow them. Footprints show who walked here. Somebody hurt? Hold E with a medikit."],
		["The old plane", "Patch it with scrap, buy it two batteries, get in, and fly to the dead city!"],
		["Bridges and zip lines", "Stand in a tree house and look at another one. A zip line goes much further, and down to the ground too, but its motor is noisy. E rides it."],
		["Scrap", "Your money: little heaps that glint. The big red button takes you down to a man in a mask who sells guns and upgrades. He shuts when it's dark."],
		["Harpoon gun", "Click and you fly to what you hit. Hang from trees. Space leaps off, C lets go."],
		["Caves and missions", "Rocks with a dark hole? Dig for ore with a pickaxe, and sell it. The board in the bunker has missions."],
		["Noise box and flares", "G throws a box that makes a racket, and Clockjaw goes to that instead. N throws a flare: some things hate light."],
		["The map", "M unfolds it. Click to put a mark that everybody sees. Clockjaw is only where you last saw it."],
		["The days", "Another Clockjaw joins every 3 days. On day 10 The Swallower comes: harpoon it, climb it (W), hold Space when it shakes, chop the glowing spot."],
		["The creature book", "J opens it. It fills in as you meet each creature, and every creature has a secret. Some trees aren't trees!"],
		["Medikits", "Hold E next to a friend who's down. T patches you up. If everybody's down, it's back to day 1."]]
	var sides: Array = [[], []]                  # two columns, so it all fits on the screen
	for i in t.size():
		(sides[0 if i < t.size() / 2 else 1] as Array).append(Ui.column([Ui.label(t[i][0], 19, Ui.ACID), Ui.label(t[i][1], 17, Ui.INK, 660)], 1))
	var pc := PanelContainer.new()
	pc.add_child(Ui.row([Ui.column(sides[0], 5), Ui.column(sides[1], 5)], 34))
	_show("how", [pc, Ui.button("Back", show_main, 200)], 1400)
