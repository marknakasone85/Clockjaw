extends Node3D
## The old bush plane at the airstrip. How it is now is in st["plane"] (the host's): holes and engines mended, batteries in, who's
## sitting in it, and mode: PARKED, WARM (the engines are running: everybody get in!) or FLYING. The flight is a scene that every
## computer works out by itself from how long it's been going (t): take-off, a loop over the forest, and back. Everybody aboard
## sees it: from outside, and in the middle through their own eyes. {} in st["plane"] = no airstrip in this forest.

const GD := preload("res://scripts/data/game_data.gd")
const Airfield := preload("res://scripts/game/airfield.gd")
const Model := preload("res://scripts/game/plane_model.gd")
const SkyView := preload("res://scripts/game/sky_view.gd")
enum { PARKED, WARM, FLYING }
const RIDE := 99                  # player.riding while you're in it
const LIFT_OFF := 84.0            # metres along the runway
const FADE := 1.3

var game: Node
var model: Model
var yaw := 0.0
var turned := 0.0                 # how much it turned this frame (your eyes turn with it)
var speed := 0.0
var t := 0.0                      # seconds since the engines were started, or since it began to roll
var long := 60.0                  # how long the flight is (s)
var _homes: Array = []            # where it stands: [in the forest, in the city]
var _ways: Array = []             # and how it flies from each: {curve, when, up, down, all, leg, leg2, cut_out, cut_in}
var _from := 0                    # where this flight began
var _leg := 0                     # 0: still at the place it left, 1: coming in at the other one
var _swapped := false
var _body: StaticBody3D
var _mode := -1
var _engine: AudioStreamPlayer3D
var _smoke: Array = []
var _dust: CPUParticles3D
var _view: SkyView
var _noise_t := 0.0
var _roll := 0.0
var _shot := ""
var _cam := Transform3D()
var _wheels := 0.0
var _said := {}
var _skip: Array = []             # (the host) who'd like to skip it
var _sway := 0.0


static func fresh() -> Dictionary:
	return {"holes": [0, 0, 0, 0, 0], "eng": [0, 0], "bat": 0, "in": [0, 0, 0, 0], "mode": PARKED, "t": 0, "flights": 0, "skip": 0, "from": 0}


func start(g: Node) -> void:
	game = g
	name = "Plane"
	process_priority = -10            # (before the players, who sit in it)
	for place in 2:
		var s := _strip(place)
		var u := Vector3((s["u"] as Vector2).x, (float(s["h1"]) - float(s["h0"])) / float(GD.STRIP["long"]), (s["u"] as Vector2).y).normalized()
		_homes.append(Transform3D(Basis.looking_at(u), s["plane"]))
		_ways.append(_make_way(s, Vector2.ZERO if place == 0 else Vector2(1600, 0)))
	transform = _home()
	yaw = _strip(_at())["yaw"]
	model = Model.new()
	add_child(model)
	_body = StaticBody3D.new()
	_body.collision_layer = 1
	_body.collision_mask = 0
	add_child(_body)
	for e: Array in [[Vector3(0, 1.28, -3.42), Vector3(1.2, 0.95, 1.7)], [Vector3(0, 1.55, -0.5), Vector3(1.54, 1.66, 4.2)], [Vector3(0, 1.6, 2.4), Vector3(1.0, 1.1, 1.9)], [Vector3(0, 1.75, 4.4), Vector3(0.5, 0.6, 2.3)],
			[Vector3(0, 2.6, -0.72), Vector3(13.4, 0.2, 1.6)], [Vector3(-2.25, 2.22, -1.0), Vector3(0.74, 0.7, 2.3)], [Vector3(2.25, 2.22, -1.0), Vector3(0.74, 0.7, 2.3)],
			[Vector3(-1.3, 0.42, 0.42), Vector3(0.3, 0.84, 0.84)], [Vector3(1.3, 0.42, 0.42), Vector3(0.3, 0.84, 0.84)], [Vector3(0, 0.4, -3.05), Vector3(0.36, 0.8, 0.66)], [Vector3(0, 2.6, 5.0), Vector3(0.1, 1.5, 1.2)], [Vector3(0, 1.8, 5.1), Vector3(4.3, 0.08, 1.0)]]:
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = e[1]
		cs.shape = sh
		cs.position = e[0]
		_body.add_child(cs)
	for i in 2:
		var o := Vector3((-1.0 if i == 0 else 1.0) * 1.98, 1.76, -0.6)
		_smoke.append(_puffs(o, Color(0.1, 0.1, 0.1, 0.5), 34, 1.7, 1.5, Vector3(0, 0.5, 2.6)))
	_dust = _puffs(Vector3(0, 0.3, 1.2), Color(0.4, 0.31, 0.2, 0.32), 44, 2.4, 2.6, Vector3(0, 0.7, 3.5))
	_dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_dust.emission_box_extents = Vector3(2.4, 0.1, 0.4)


func info() -> Dictionary:
	return game.st["plane"]


## Where everybody is now, and the plane with them: 0 = the forest, 1 = the city.
func _at() -> int:
	return int(game.st["place"])


func _strip(place: int) -> Dictionary:
	return game.world.strip if place == 0 else game.world.city.strip


func _home() -> Transform3D:
	return _homes[_at()]


func ready_to_fly() -> bool:
	return left().is_empty()


## What's still to do: [[kind, which], ...]
func left() -> Array:
	var s := info()
	var out: Array = []
	for i in GD.PLANE["holes"]:
		if int(s["holes"][i]) == 0:
			out.append(["patch", i])
	for i in 2:
		if int(s["eng"][i]) == 0:
			out.append(["engine", i])
	for i in range(int(s["bat"]), 2):
		out.append(["battery", i])
	return out


## "3 holes, 1 engine and 2 batteries to go"
func to_do() -> String:
	var n := {"patch": 0, "engine": 0, "battery": 0}
	for e: Array in left():
		n[e[0]] += 1
	var parts: PackedStringArray = []
	for e: Array in [["patch", "hole", "holes"], ["engine", "engine", "engines"], ["battery", "battery", "batteries"]]:
		if n[e[0]] > 0:
			parts.append("%d %s" % [n[e[0]], e[1] if n[e[0]] == 1 else e[2]])
	return "" if parts.is_empty() else (", ".join(parts.slice(0, -1)) + " and " + parts[-1] if parts.size() > 1 else parts[0]) + " to go"


## Where the hand goes for this job (in the world).
func spot(kind: String, i: int) -> Vector3:
	match kind:
		"patch": return _home() * (Model.HOLES[i][0] as Vector3)
		"engine": return _home() * Vector3((-1.0 if i == 0 else 1.0) * Model.ENGINE.x, Model.ENGINE.y - 0.12, -1.55)
		"battery": return _home() * Model.BATTERY
	return _home() * Model.DOOR


func seat_point(i: int) -> Vector3:
	return global_transform * (Model.SEATS[i] as Vector3)


func aboard(id: int) -> int:
	return (info().get("in", []) as Array).find(id)


func flying(id: int) -> bool:
	return int(info().get("mode", 0)) == FLYING and aboard(id) >= 0


## Is my screen showing the flight?
func scene() -> bool:
	return _mode == FLYING and game.me != null and game.me.riding == RIDE


## Through your own eyes just now?
func eyes() -> bool:
	return _shot in ["", "seat"]


## Everybody who could come along and hasn't got in.
func missing() -> Array:
	return game.vit.keys().filter(func(id: int) -> bool: return game.people_nodes.has(id) and not game.vit[id]["dead"] and aboard(id) < 0)


# ---------------------------------------------------------------- the host's rules
func act(id: int, v: Dictionary, p: Node3D, kind: String, arg: Variant) -> void:
	var s := info()
	var near := func(k: String, i: int) -> bool: return p.global_position.distance_to(spot(k, i)) < 4.6
	match kind:
		"patch", "engine":
			var list: Array = s["holes" if kind == "patch" else "eng"]
			if typeof(arg) != TYPE_INT or arg < 0 or arg >= list.size() or int(list[arg]) == 1 or int(s["mode"]) != PARKED or not near.call(kind, arg):
				return
			var cost: int = GD.PLANE[kind]
			if int(v["pack"]["scrap"]) < cost:
				game.tell("no", ["You need %d scrap for that. You've got %d." % [cost, v["pack"]["scrap"]]], id)
				return
			v["pack"]["scrap"] -= cost
			list[arg] = 1
			game.noise("hammer", spot(kind, arg), id)
			game.tell("mended", [kind, arg, Net.player_name(id), to_do()])
		"battery":
			if int(s["bat"]) >= 2 or int(s["mode"]) != PARKED or not near.call(kind, 0):
				return
			if int(v["pack"].get("battery", 0)) <= 0:
				game.tell("no", ["You need a battery: %d scrap, from the man in the mask" % _price()], id)
				return
			v["pack"]["battery"] -= 1
			s["bat"] = int(s["bat"]) + 1
			game.tell("mended", [kind, int(s["bat"]) - 1, Net.player_name(id), to_do()])
		"board":
			if aboard(id) >= 0 or int(s["mode"]) == FLYING or p.riding != 0 or not near.call("door", 0):
				return
			if not ready_to_fly():
				game.tell("no", ["It can't fly yet: " + to_do()], id)
				return
			var at: int = (s["in"] as Array).find(0)
			if at < 0:
				game.tell("no", ["No seats left"], id)
				return
			s["in"][at] = id
		"out":
			if aboard(id) >= 0 and int(s["mode"]) != FLYING:
				s["in"][aboard(id)] = 0
		"engines":
			if aboard(id) < 0 or int(s["mode"]) != PARKED or not ready_to_fly():
				return
			var why := cant_go()
			if why != "":
				game.tell("no", [why], id)
				return
			s["mode"] = WARM
			s["t"] = 0
			t = 0.0
			game.tell("msg", ["THE ENGINES ARE RUNNING! Everybody get in!", "warn"])
		"skip":
			if flying(id) and not id in _skip:
				_skip.append(id)
				s["skip"] = _skip.size()


static func _price() -> int:
	for e: Array in GD.SHOP:
		if e[0] == "battery":
			return e[2]
	return 0


## Why it can't take off now ("" = it can).
func cant_go() -> String:
	var h: float = game.st["hour"]
	if h < GD.PLANE["from"] or h > GD.PLANE["until"]:
		return "It's too dark to see the runway. You can fly from %02d:00." % int(GD.PLANE["from"])
	for c: int in game.st["cars"]:
		var at: Vector3 = game.st["cars"][c]["pos"]
		if Airfield.on_runway(_strip(_at()), Vector2(at.x, at.z), -3.0):
			return "There's a %s on the runway. Move it first." % ("buggy" if game.st["cars"][c]["kind"] == "buggy" else "bike")
	return ""


func _think(delta: float) -> void:
	var s := info()
	var seats: Array = s["in"]
	for i in seats.size():                         # somebody who's left the game, or gone down, isn't in it any more
		if int(seats[i]) != 0 and (not game.people_nodes.has(seats[i]) or game.vit[seats[i]]["dead"]):
			seats[i] = 0
	var some := seats.any(func(id: int) -> bool: return id != 0)
	match int(s["mode"]):
		WARM:
			_noise_t -= delta
			if _noise_t <= 0.0:
				_noise_t = 0.5
				game.noise("plane", global_position)
			if not some:                             # (everybody's got out again: they stop)
				s["mode"] = PARKED
			elif t >= float(GD.PLANE["warm"]) and missing().is_empty():
				var why := cant_go()
				if why != "":
					s["mode"] = PARKED
					game.tell("msg", [why, "warn"])
					return
				_clear_runway()
				_skip = []
				s["skip"] = 0
				s["mode"] = FLYING
				s["from"] = _at()
				_swapped = false
				_leg = 0
				t = 0.0
		FLYING:
			if _leg == 1 and not _swapped:
				_swap()
			if t >= long or not some or (t > 2.0 and seats.all(func(id: int) -> bool: return id == 0 or id in _skip)):
				_land()
	s["t"] = int(t)


## Nothing stands about on the runway when it goes.
func _clear_runway() -> void:
	var r := _strip(_at())
	for uid: int in game.foes.keys():
		var f: Node3D = game.foes[uid]
		var q := Vector2(f.global_position.x, f.global_position.z)
		if Airfield.on_runway(r, q, 0.0):
			if _at() == 1:
				game.remove_foe(f)
				continue
			var p := Airfield.at(r, Airfield.along(r, q), (17.0 if Airfield.across(r, q) >= 0.0 else -17.0))
			f.global_position = Vector3(p.x, game.world.ground(p.x, p.y), p.y)


## Half way: from here on everybody's at the other place.
func _swap() -> void:
	_swapped = true
	game.st["place"] = 1 - int(info().get("from", 0))
	game.arrive()


func _land() -> void:
	var s := info()
	if not _swapped:                               # (they skipped it)
		_swap()
	for id: int in game.vit:                       # somebody who's down comes along, lying in the back
		if game.vit[id]["dead"] and game.people_nodes.has(id):
			game.tell("put", [beside(3)], id)
	var who: Array = (s["in"] as Array).filter(func(id: int) -> bool: return id != 0)
	s["in"] = [0, 0, 0, 0]
	s["mode"] = PARKED
	s["flights"] = int(s["flights"]) + 1
	game.tell("landed", [who])


# ---------------------------------------------------------------- the way it flies
## Up from a runway, round and down again: leaving uses the first half of it, and coming in the second. mid: what it flies round.
func _make_way(s: Dictionary, mid: Vector2) -> Dictionary:
	var l: float = GD.STRIP["long"]
	var c := Airfield.across(s, mid)
	var side := 1.0 if c >= 0.0 else -1.0
	var wide := clampf(absf(c), 125.0, 185.0)
	var up := maxf(float(s["h0"]), float(s["h1"]))
	var pts := PackedVector3Array()
	var put := func(x: float, y: float, h: float) -> void:
		var p := Airfield.at(s, x, y * side)
		var g := Airfield.height(s, p)
		if h > 30.0:
			g = maxf(up, float(game.world.ground(p.x, p.y)) + 2.0)
		pts.append(Vector3(p.x, g + h, p.y))
	for x: float in [Airfield.PLANE_AT, 32.0, 50.0, 68.0, LIFT_OFF]:
		put.call(x, 0.0, 0.0)
	for e: Array in [[104, 0, 3.4], [130, 0, 12], [156, 0, 21.5], [184, 0, 30.2], [222, 6, 39], [262, 34, 46], [284, wide * 0.42, 52], [272, wide * 0.8, 56], [228, wide, 58], [150, wide * 1.04, 58], [70, wide, 58], [-10, wide, 57],
			[-90, wide * 0.94, 55], [-142, wide * 0.7, 53], [-158, wide * 0.38, 50], [-140, wide * 0.1, 46], [-104, 0, 40.5], [-68, 0, 34], [-32, 0, 26.5], [0, 0, 14.5], [26, 0, 5.4], [44, 0, 1.0], [56, 0, 0.0]]:
		put.call(float(e[0]), float(e[1]), float(e[2]))
	for x: float in [72.0, 90.0, 110.0, l - 14.0]:
		put.call(x, 0.0, 0.0)
	var curve := Curve3D.new()
	curve.bake_interval = 0.5
	for i in pts.size():
		var k := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]) / 6.0
		if i < 5 or i > pts.size() - 5:                       # (dead straight on the ground)
			k = (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized() * 3.0
		curve.add_point(pts[i], -k, k)
	var all := curve.get_baked_length()
	var down := curve.get_closest_offset(pts[pts.size() - 5])          # (the runway's used twice: this is where the wheels touch)
	if down < all * 0.5:
		down = all - (l - 14.0 - 56.0)
	var up_ := LIFT_OFF - Airfield.PLANE_AT
	var way := {"curve": curve, "up": up_, "down": down, "all": all, "cut_out": up_ + 330.0, "cut_in": down - 340.0}
	var d := 0.05
	var when := PackedFloat32Array([0.0])         # how far along the way it is, ten times a second
	while d < all - 0.3 and when.size() < 1400:
		var v := minf(sqrt(2.0 * 3.7 * d) + 0.4, 30.0)           # it gathers speed...
		if d > down:
			v = minf(v, 2.2 + 21.0 * sqrt(maxf(0.0, 1.0 - (d - down) / (all - down))))          # ... and the brakes go on
		elif d > down - 190.0:
			v = minf(v, lerpf(23.2, 30.0, (down - d) / 190.0))
		d += v * 0.1
		when.append(minf(d, all))
	way["when"] = when
	way["t_out"] = when.bsearch(way["cut_out"]) * 0.1
	way["t_in"] = when.bsearch(way["cut_in"]) * 0.1
	way["t_all"] = (when.size() - 1) * 0.1
	return way


## The way it's on now, and which place that is.
func _way() -> Dictionary:
	return _ways[_place()]


func _place() -> int:
	return _from if _leg == 0 else 1 - _from


func _far_at(time: float) -> float:
	var w := _way()
	if _leg == 1:
		time += float(w["t_in"]) - float(_ways[_from]["t_out"])
	var when: PackedFloat32Array = w["when"]
	var k := clampf(time * 10.0, 0.0, when.size() - 1.001)
	return lerpf(when[int(k)], when[int(k) + 1], fmod(k, 1.0))


func _on_way(d: float) -> Vector3:
	var w := _way()
	return (w["curve"] as Curve3D).sample_baked(clampf(d, 0.0, w["all"]), true)


## Where it is and how it leans, this far along the way.
func pose(d: float) -> Transform3D:
	var _way := _way()
	var _home: Transform3D = _homes[_place()]
	var at := _on_way(d)
	var a := _on_way(d - 5.0)
	var b := _on_way(d + 5.0)
	var way := (b - a).normalized() if d > 5.0 and d < float(_way["all"]) - 5.0 else -_home.basis.z
	var up := smoothstep(0.0, 26.0, d - float(_way["up"])) * (1.0 - smoothstep(-22.0, 0.0, d - float(_way["down"])))
	if up <= 0.0:
		way = -_home.basis.z
	else:                                                       # nose up a bit when it lifts off, and just before it touches down
		var flare := 0.12 * smoothstep(-12.0, 14.0, d - float(_way["up"])) * (1.0 - smoothstep(14.0, 60.0, d - float(_way["up"]))) + 0.13 * smoothstep(-60.0, -12.0, d - float(_way["down"])) * (1.0 - smoothstep(-12.0, 3.0, d - float(_way["down"])))
		way = (way * Vector3(1, 0.85, 1) + Vector3(0, flare, 0)).normalized()
	var a2 := (_on_way(d) - _on_way(d - 14.0)) * Vector3(1, 0, 1)
	var b2 := (_on_way(d + 14.0) - _on_way(d)) * Vector3(1, 0, 1)
	var bank := clampf(a2.signed_angle_to(b2, Vector3.UP) * 2.3, -0.62, 0.62) * up if a2.length() > 1.0 and b2.length() > 1.0 else 0.0
	return Transform3D(Basis.looking_at(way) * Basis(Vector3.BACK, bank), at)


# ---------------------------------------------------------------- every frame, on every computer
func _process(delta: float) -> void:
	if game == null or info().is_empty():
		return
	var s := info()
	if game.host and not game.st["over"]:
		if int(s["mode"]) != PARKED:
			t += delta
		_think(delta)
	elif int(s["mode"]) != PARKED:
		t += delta
		if absf(t - float(s["t"]) - 0.5) > 1.1:             # (the host's clock wins)
			t = float(s["t"]) + 0.5
	if int(s["mode"]) != _mode:
		_change(int(s["mode"]))
	if _mode != FLYING and global_position.distance_to(_home().origin) > 5.0:          # (somebody who's just joined, or a saved game: it's at the other place)
		transform = _home()
		yaw = _strip(_at())["yaw"]
	turned = 0.0
	speed = 0.0
	var going := [0.0, 0.0]
	if _mode == WARM:
		going = [1.0 if t > 1.0 else 0.0, 1.0 if t > 4.2 else 0.0]
		_cough()
	elif _mode == FLYING:
		going = [1.0, 1.0]
		_from = int(s.get("from", 0))
		_leg = 1 if t > float(_ways[_from]["t_out"]) else 0
		long = float(_ways[_from]["t_out"]) + float(_ways[1 - _from]["t_all"]) - float(_ways[1 - _from]["t_in"])
		var _way := _way()
		var d := _far_at(minf(t, long))
		speed = (_far_at(minf(t + 0.05, long)) - _far_at(maxf(t - 0.05, 0.0))) / 0.1
		var was := yaw
		global_transform = pose(d)
		yaw = global_rotation.y
		turned = wrapf(yaw - was, -PI, PI)
		_wheels -= speed * delta / 0.42 * (1.0 if d < float(_way["up"]) + 4.0 or d > float(_way["down"]) else 0.3)
		model.turn_wheels(_wheels)
		_events(d)
	_sway += delta
	var shake: float = 0.006 * float(model.spin[0]) + (0.012 * clampf(speed / 20.0, 0.0, 1.0) if _mode == FLYING and _on_ground() else 0.0)
	model.position.y = sin(_sway * 41.0) * shake
	model.rotation.z = (0.045 if (s["holes"] as Array).any(func(h: int) -> bool: return h == 0) else 0.0) + sin(_sway * 33.0) * shake * 0.35          # (it stands crooked until it's patched)
	model.show_state(s, going, _mode != PARKED, delta)
	_sound(delta)
	for i in 2:
		_smoke[i].emitting = _mode == WARM and t > 0.6 + i * 3.2 and t < 7.0 + i * 3.2
	_dust.emitting = (_mode == WARM and model.spin[1] > 0.5) or (_mode == FLYING and _on_ground())
	if scene():
		_watch(delta)
	elif game.world.aloft > 0.0:
		game.world.aloft = 0.0


func _on_ground() -> bool:
	var _way := _way()
	var d := _far_at(minf(t, long))
	return d < float(_way["up"]) or d > float(_way["down"])


func _change(m: int) -> void:
	var was := _mode
	_mode = m
	if m == WARM:
		t = 0.0
		_said = {}
		Sfx.play3d("starter", global_position + Vector3.UP * 2.0, 4.0, 0.7)
		if _view == null and game.me and game.me.riding == RIDE:
			_view = SkyView.new()
			_view.make(game.world)
			game.add_child(_view)
	elif m == FLYING:
		t = 0.0
		_said = {}
		_shot = ""
		for cs in _body.get_children():
			(cs as CollisionShape3D).set_deferred("disabled", true)
		if game.me and aboard(game.me.id) >= 0:
			if _view == null:
				_view = SkyView.new()
				_view.make(game.world)
				game.add_child(_view)
			_view.visible = true
			game.world.see_far(true)
			game.hud.clear_for_scene()
			Sfx.music_play("menu")
	elif m == PARKED:
		transform = _home()
		yaw = _strip(_at())["yaw"]
		for cs in _body.get_children():
			(cs as CollisionShape3D).set_deferred("disabled", false)
		if _view:
			_view.visible = false
		game.world.see_far(false)
		game.world.aloft = 0.0
		_shot = ""
		if was == FLYING:
			Sfx.music_play("battle")


## The engines don't want to, at first.
func _cough() -> void:
	for e: Array in [[0.7, 0], [1.6, 0], [3.9, 1], [4.8, 1]]:
		if t > e[0] and not _said.has(e[0]):
			_said[e[0]] = true
			Sfx.play3d("bang", global_transform * Vector3((-1.0 if e[1] == 0 else 1.0) * 2.0, 2.0, -0.6), -3.0, randf_range(1.2, 1.5))
			game.fx.flash(global_transform * Vector3((-1.0 if e[1] == 0 else 1.0) * 1.98, 1.74, -0.35), Color(1.0, 0.6, 0.2), 3.0, 5.0)
	if t > 3.8 and not _said.has("second"):
		_said["second"] = true
		Sfx.play3d("starter", global_position + Vector3.UP * 2.0, 2.0, 0.75)


func _once(k: String, now: bool) -> bool:
	if now and not _said.has(k):
		_said[k] = true
		return true
	return false


## What happens on the way (d: metres along it).
func _events(d: float) -> void:
	var on := scene()
	var _way := _way()
	if on:                                                 # black for a moment, half way
		var cut: float = _ways[_from]["t_out"]
		if absf(t - cut) < 0.8:
			game.hud.black.color.a = maxf(game.hud.black.color.a, smoothstep(0.8, 0.12, absf(t - cut)))
	if _leg == 1:
		if _once("there", d > float(_way["cut_in"]) + 25.0) and on:
			game.hud.say("The city. What happened here?" if _from == 0 and not game.st["city"]["clean"] else ("The city's quiet now." if _from == 0 else "Home again. You can hear the ticking from up here."))
		_landing(d, on, _way)
		return
	if _once("up", d > float(_way["up"]) + 6.0) and on:
		game.hud.say("You're flying!")
	if _once("city", d > float(_way["up"]) + 62.0) and on:
		game.hud.say(("There's the city. Not one light is on." if not game.st["city"]["clean"] else "There's the city, in the sun.") if _from == 0 else "Goodbye, city. Back to the trees.")


func _landing(d: float, on: bool, _way: Dictionary) -> void:
	if _once("down", d > float(_way["down"]) - 1.0):
		Sfx.play3d("thud", global_position, 3.0, 0.8)
		Sfx.play3d("creak", global_position, 0.0, 1.5)
		if on:
			game.me.shake(1.0)
	if on and t > long - FADE:
		game.hud.black.color.a = maxf(game.hud.black.color.a, smoothstep(long - FADE, long - 0.15, t))


func _sound(delta: float) -> void:
	var k := maxf(model.spin[0], model.spin[1])
	if k > 0.02 and _engine == null:
		_engine = Sfx.engine("plane")
		add_child(_engine)
		_engine.position = Vector3(0, 2.0, -1.5)
		_engine.play()
	elif k <= 0.02 and _engine:
		_engine.queue_free()
		_engine = null
	if _engine:
		var far := 0.0
		if _mode == FLYING:
			var d := _far_at(t)
			var _way := _way()
			far = 0.45 + 0.35 * (1.0 - smoothstep(150.0, 420.0, d)) - 0.32 * smoothstep(float(_way["down"]) - 130.0, float(_way["down"]) + 20.0, d)
		_roll = move_toward(_roll, k * 0.28 + far * 0.8, delta * 0.4)
		Sfx.set_engine(_engine, _roll, clampf(0.3 + far, 0.0, 1.0))


# ---------------------------------------------------------------- what you see of it
## Which shot it is at this point, and where the camera goes.
func _watch(delta: float) -> void:
	var d := _far_at(minf(t, long))
	var _way := _way()
	var _home: Transform3D = _homes[_place()]
	var up: float = _way["up"]
	var down: float = _way["down"]
	var shot := "stop"
	for e: Array in ([["wheel", 20.0], ["grass", up + 26.0], ["chase", up + 190.0], ["wing", INF]] if _leg == 0 else [["seat" if _from == 0 else "tip", down - 176.0], ["in", down - 78.0], ["land", down + 52.0]]):
		if d < float(e[1]):
			shot = e[0]
			break
	var fresh_ := shot != _shot
	_shot = shot
	var here := global_position
	match shot:
		"wheel":                                               # close by, as it starts to roll
			_cam = _look(_home * Vector3(-5.6, 1.2, -6.2) + (here - _home.origin) * 0.55, here + Vector3(0, 1.6, 0))
		"grass":                                               # down in the grass, where the wheels come off the ground
			_cam = _look(_beside(70.0, 8.2, 0.75), here + Vector3(0, 1.5, 0))
		"chase":
			var want := here + global_basis.z * Vector3(1, 0.4, 1) * 17.0 + Vector3(0, 4.6, 0) - global_basis.x * 4.0
			var at := want if fresh_ else _cam.origin.lerp(want, clampf(delta * 3.5, 0.0, 1.0))
			_cam = _look(at, here - global_basis.z * 14.0 + Vector3(0, 1.0, 0))
		"seat":
			if fresh_:
				var i_: int = game.me.seat                       # (out of your own window, and down)
				game.me.yaw = yaw + (0.95 if i_ % 2 == 0 else -0.95)
				game.me.pitch = -0.4
			var i: int = game.me.seat
			_cam = Transform3D(global_basis * Basis.from_euler(Vector3(game.me.pitch, game.me.yaw - yaw, 0.0)), seat_point(i) + global_basis.y * 0.84)
		"wing":                                                # beside it, over the trees
			var k := (d - up - 190.0) / (float(_way["cut_out"]) - up - 190.0)
			var a := lerpf(-0.5, 0.95, k)
			var side := -_turn_side()
			_cam = _look(here + Basis(Vector3.UP, yaw) * Vector3(side * 12.5 * cos(a), 3.4 - 1.8 * k, -12.5 * sin(a)), here + Vector3(0, 0.8, 0))
		"tip":                                                 # out on the end of the wing, with everything tipping over
			var s := -_turn_side()
			_cam = global_transform * _look(Vector3(s * 6.5, 3.5, 1.9), Vector3(-s * 0.6, 1.2, -5.0))
		"in":
			var want := here + global_basis.z * Vector3(1, 0.3, 1) * 15.0 + Vector3(0, 5.2, 0)
			var at := want if fresh_ else _cam.origin.lerp(want, clampf(delta * 4.0, 0.0, 1.0))
			_cam = _look(at, here - global_basis.z * 22.0)
		"land":
			_cam = _look(_beside(70.0, -8.8, 1.1), here + Vector3(0, 1.3, 0))
		"stop":
			_cam = _look(_beside(float(GD.STRIP["long"]) - 4.0, 7.4, 1.3), here + Vector3(0, 1.4, 0))
	var g: float = game.world.ground(_cam.origin.x, _cam.origin.z)
	_cam.origin.y = maxf(_cam.origin.y, g + 0.45)
	game.world.aloft = smoothstep(7.0, 34.0, _cam.origin.y - g)
	_view.visible = _place() == 0
	_view.show_it(game.world, _cam.origin)


## Which way round it flies (1 = to the right).
func _turn_side() -> float:
	return 1.0 if Airfield.across(_strip(_place()), Vector2.ZERO if _place() == 0 else Vector2(1600, 0)) >= 0.0 else -1.0


func _look(from: Vector3, to: Vector3) -> Transform3D:
	return Transform3D(Basis.looking_at(to - from), from)


func _beside(along: float, across: float, up: float) -> Vector3:
	var p := Airfield.at(_strip(_place()), along, across)
	return Vector3(p.x, float(game.world.ground(p.x, p.y)) + up, p.y)


func camera() -> Transform3D:
	return _cam


## Where you stand when you get out of this seat.
func beside(i: int) -> Vector3:
	return game.world.on_ground(_home() * Vector3(-2.0 - 0.7 * float(i / 2), 0, 0.9 + 0.8 * (i % 2)))


# ---------------------------------------------------------------- smoke and dust
func _puffs(at: Vector3, c: Color, n: int, life: float, size: float, push: Vector3) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = n
	p.lifetime = life
	p.emitting = false
	p.local_coords = false
	p.direction = push.normalized()
	p.spread = 16.0
	p.gravity = Vector3(0, 0.5, 0)
	p.initial_velocity_min = push.length() * 0.6
	p.initial_velocity_max = push.length() * 1.3
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.2
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.25))
	grow.add_point(Vector2(1, 1.0))
	p.scale_amount_curve = grow
	var g := Gradient.new()
	g.set_color(0, Color(c, 0.0))
	g.set_color(1, Color(c, 0.0))
	g.add_point(0.12, c)
	p.color_ramp = g
	var q := QuadMesh.new()
	q.size = Vector2.ONE * size
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	var f := GradientTexture2D.new()
	f.fill = GradientTexture2D.FILL_RADIAL
	f.fill_from = Vector2(0.5, 0.5)
	f.fill_to = Vector2(0.5, 0.02)
	f.width = 32
	f.height = 32
	var fg := Gradient.new()
	fg.set_color(0, Color(1, 1, 1, 1))
	fg.set_color(1, Color(1, 1, 1, 0))
	f.gradient = fg
	m.albedo_texture = f
	q.material = m
	p.mesh = q
	p.position = at
	add_child(p)
	return p
