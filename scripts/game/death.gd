extends Node3D
## How you died. When a monster gets you, the picture cuts away and you see it happen: a short scene for each kind, on your
## own computer only (the game goes on for the others). Then who it was, or which group of them, and what to do next time.
## Space skips it. Settings.deaths turns the scenes off. There's blood if Settings.gore is on, but nobody comes apart.
## Every scene is one function, _s_<kind>, called every frame with how long it's been going (t). cue(n, when) is true once.

const City := preload("res://scripts/game/city.gd")
const GD := preload("res://scripts/data/game_data.gd")
const Ui := preload("res://scripts/game/ui.gd")
const People := preload("res://scripts/game/people.gd")
const Props := preload("res://scripts/game/props.gd")
const Beast := preload("res://scripts/game/beast_model.gd")
const ClockjawModel := preload("res://scripts/game/clockjaw_model.gd")
const SearchlightModel := preload("res://scripts/game/searchlight_model.gd")
const FakerModel := preload("res://scripts/game/faker_model.gd")
const SwallowerModel := preload("res://scripts/game/swallower_model.gd")
## How long each scene is, before it goes black.
const Caves := preload("res://scripts/game/caves.gd")
const DeepDeath := preload("res://scripts/game/deep_death.gd")
const LONG := {"clockjaw": 4.3, "searchlight": 4.3, "faker": 4.0, "crawler": 4.2, "copycat": 4.4, "watcher": 3.5, "bonehowl": 4.1, "bigfoot": 4.0, "digger": 3.8, "grey": 4.6, "stag": 4.0, "worm": 3.6, "longlegs": 4.4, "swallower": 4.4, "stranger": 4.3, "zombie": 4.2, "giant": 4.3,
	"hanger": 4.2, "miner": 4.3, "stoneman": 4.0, "bats": 4.0, "lurker": 4.2, "borer": 4.4}          # (these are in deep_death.gd)
const CARD := 3.4                 # and then who it was, for this long
const TIPS := {"clockjaw": "Crouch (C) and sneak away from the last noise you made.", "faker": "If a tree looks odd, walk round it. Or bring an axe.", "swallower": "Run the moment the ground bulges."}

var game: Node
var kind := ""
var group := {}                   # kind -> how many of them
var t := 0.0
var crack := 0.0                  # the glass of your mask
var eyes := false                 # through your own eyes now
var at := Vector3.ZERO            # where you're standing when it begins
var to := Vector3.FORWARD         # from you towards it
var cam: Camera3D
var body: Node3D
var it: Node3D                    # the one that got you
var pack: Array = []              # the others: [model, kind, where]
var _hidden: Array = []
var _cues := {}
var _shake := 0.0
var _black := 0.0
var _white := 0.0
var _key: OmniLight3D
var _rim: OmniLight3D
var _side := 0.0                  # which way round the camera has a clear view
var _face: Control
var _font: Font
var _flail := 1.0
var _mask: Node3D
var _mask_v := Vector3.ZERO
var _beam: MeshInstance3D
var _last := Vector3.ZERO
var _done := false
var _been_dead := false


func play(g: Node, k: String, who: Dictionary, where: Vector3, from: Vector3) -> void:
	game = g
	kind = k
	group = who
	name = "Death"
	process_mode = Node.PROCESS_MODE_ALWAYS
	var big := k in ["clockjaw", "searchlight", "longlegs", "swallower", "stag", "worm", "giant", "borer"]
	at = game.free_spot(where, 1.6 if big else 1.1, 0.0, 16.0)          # (somewhere near with room to see it)
	if at.distance_to(where) > 20.0:
		at = game.world.on_ground(where)
	if k == "lurker":                         # (out in the water, right where you were)
		at = Vector3(where.x, Caves.WATER - 1.0, where.z)
	elif Caves.here(at):                      # with room round it: not in a tunnel
		var c: Node3D = game.world.caves
		var q := Caves.local(at)
		for i in 60:
			var p := q + Vector2.from_angle(i * 2.4) * (0.18 * i)
			if c.open_at(p) and c.inside(p) > (5.0 if big else 2.6) and c.sees(q, p):
				at = c.world(p)
				break
	to = (from - where) * Vector3(1, 0, 1)
	to = to.normalized() if to.length() > 0.3 else Vector3.FORWARD
	if City.here(at):                         # between houses: from a side where there's room for it
		var fat := k == "giant"
		if fat:
			at = City.world(Vector2(game.world.city.nearest_free(City.local(at), true)))
		for i in 16:
			var way := to.rotated(Vector3.UP, (i + 1) / 2 * TAU / 16.0 * (1.0 if i % 2 == 0 else -1.0))
			if game.world.city.clear(City.local(at), City.local(at + way * (7.0 if fat else 4.0)), fat):
				to = way
				break
	elif Caves.here(at) and k != "lurker":
		for i in 16:
			var way := to.rotated(Vector3.UP, (i + 1) / 2 * TAU / 16.0 * (1.0 if i % 2 == 0 else -1.0))
			if game.world.caves.inside(Caves.local(at + way * (9.0 if big else 4.5))) > (2.5 if big else 0.8):
				to = way
				break
	for uid: int in game.foes:                # the real ones are out of the picture for a moment
		var f: Node3D = game.foes[uid]
		if f.visible and f.global_position.distance_to(at) < 45.0:
			f.visible = false
			_hidden.append(f)
	body = People.build("assault", Net.players.keys().find(game.me.id) % 4, "woodland")
	add_child(body)
	People.set_mask(body, true)
	_put_body(at, atan2(-to.x, -to.z))
	it = _make(k)
	cam = Camera3D.new()
	cam.fov = 58.0
	cam.near = 0.05
	cam.far = 300.0
	add_child(cam)
	_key = _lamp(Color(1.0, 0.84, 0.66), 9.0)
	_rim = _lamp(Color(0.5, 0.66, 1.0), 11.0)
	_find_side()
	var n := 0
	for other: String in who:                 # the rest of them stand round, or come running
		var many := int(who[other]) - (1 if other == k else 0)
		if other in ["clockjaw", "searchlight", "swallower", "worm", "longlegs"] and other != k:
			many = mini(many, 1)
		for i in mini(many, 4 - n):
			var a := _out_of_the_way(1.1 + n * 1.35)
			pack.append([_make(other), other, a, randf_range(2.0, 3.2) * (4.0 if other in ["clockjaw", "searchlight"] else 1.0)])
			n += 1
	var layer := CanvasLayer.new()
	layer.layer = 9
	add_child(layer)
	_face = Control.new()
	_face.set_anchors_preset(Control.PRESET_FULL_RECT)
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face.draw.connect(_draw_card)
	layer.add_child(_face)
	_font = ThemeDB.fallback_font
	cam.current = true
	Sfx.play2d("alarm", -6.0, 0.5)
	_run(0.0001)


func stop() -> void:
	if _done:
		return
	_done = true
	for f: Variant in _hidden:
		if is_instance_valid(f):
			(f as Node3D).visible = true
	if game.me and is_instance_valid(game.me):
		game.me.cam.current = true
	game.death = null
	queue_free()


func length() -> float:
	return float(LONG.get(kind, 4.0))


# ---------------------------------------------------------------- the cast
func _make(k: String) -> Node3D:
	var m: Node3D
	if DeepDeath.LONG.has(k):
		return DeepDeath.make(self, k)
	match k:
		"clockjaw", "searchlight":
			m = ClockjawModel.new() if k == "clockjaw" else SearchlightModel.new()
			m.set("ground", game.world.ground)
			m.set("keep_off", game.world.off_tree)
		"faker": m = FakerModel.new()
		"swallower": m = SwallowerModel.new()
		_: m = Beast.new()
	add_child(m)
	match k:
		"clockjaw", "searchlight": pass
		"faker": m.call("setup", 0, game.world.ground)
		"swallower": m.call("setup", game.world.ground)
		_: m.call("setup", k, game.world.ground)
	return m


func _lamp(c: Color, r: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = c
	l.omni_range = r
	l.shadow_enabled = false
	l.light_volumetric_fog_energy = 0.4
	add_child(l)
	return l


func _put_body(p: Vector3, yaw: float, lie := 0.0, roll := 0.0) -> void:
	body.global_transform = Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, roll) * Basis(Vector3.RIGHT, PI * 0.5 * lie), p)


## Where the middle of you is.
func _chest() -> Vector3:
	return body.global_transform * Vector3(0, 1.25, 0)


func _eyes_at() -> Vector3:
	return body.global_transform * Vector3(0, 1.62, -0.1)


## Its face.
func _its_face() -> Vector3:
	match kind:
		"clockjaw", "searchlight": return it.get("head_at")
		"swallower": return (it.get("c") as PackedVector3Array)[0]
		"faker": return at + to * 1.6 + Vector3(0, 2.4, 0)
	var b: Dictionary = it.get("_b")
	for n: String in ["head", "body", "tube", "throat"]:
		if b.has(n):
			return (b[n] as Node3D).global_position
	return at + Vector3(0, 1.6, 0)


func _beast(m: Node3D, p: Vector3, yaw: float, st: Dictionary, delta: float) -> void:
	var full := {"speed": 0.0, "run": false, "swing": false, "special": false, "wind": false, "down": false, "still": false, "still_under": false, "saucer": false}
	full.merge(st, true)
	m.call("show_at", p, yaw, full, delta)


# ---------------------------------------------------------------- tricks of the trade
func cue(n: String, when: float) -> bool:
	if t >= when and not _cues.has(n):
		_cues[n] = true
		return true
	return false


## 0 before a, 1 after b, smooth in between.
static func ease_(x: float, a: float, b: float) -> float:
	return smoothstep(a, b, x)


## It lands one: a jolt, a sound, blood, and the glass cracks a bit more.
func _blow(where: Vector3, sound := "claw", hard := 1.0) -> void:
	_shake = maxf(_shake, 0.9 * hard)
	crack = minf(1.0, crack + 0.3 * hard)
	Sfx.play3d(sound, where, 4.0, randf_range(0.8, 1.0))
	Sfx.play2d("hurt", -4.0, randf_range(0.85, 1.0))
	if not Settings.gore or eyes:            # (through your own eyes, it's on the glass)
		return
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = int(70 * hard)
	p.lifetime = 0.9
	p.direction = Vector3.UP
	p.spread = 80.0
	p.initial_velocity_min = 1.5
	p.initial_velocity_max = 5.5
	p.gravity = Vector3(0, -11.0, 0)
	p.scale_amount_min = 0.4
	p.scale_amount_max = 1.5
	var s := SphereMesh.new()
	s.radius = 0.022
	s.height = 0.044
	s.radial_segments = 6
	s.rings = 3
	p.mesh = s
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.32, 0.01, 0.01)
	m.roughness = 0.25
	p.material_override = m
	add_child(p)
	p.global_position = where
	p.emitting = true


## Which way round you there's the clearest view.
func _find_side() -> void:
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	var best := -1.0
	for i in 14:
		var a := TAU * i / 14.0
		var d := Vector3(sin(a), 0, cos(a))
		var free := 7.0
		for h: float in [0.6, 1.8, 3.0]:
			var r := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3(0, h, 0), at + Vector3(0, h, 0) + d * 7.0, 1))
			if not r.is_empty():
				free = minf(free, (r["position"] as Vector3).distance_to(at + Vector3(0, h, 0)))
		free += 1.5 * absf(d.dot(to.rotated(Vector3.UP, PI * 0.5)))          # (from the side is best: you see both)
		if free > best:
			best = free
			_side = a


## An angle round from `to` for somebody to stand at: moved on if it's where the camera is.
func _out_of_the_way(a: float) -> float:
	for i in 8:
		var d := to.rotated(Vector3.UP, a)
		if absf(wrapf(atan2(d.x, d.z) - _side - 0.35, -PI, PI)) > 0.95:
			break
		a += 0.6
	return a


## The camera: round from the clear side by `turn`, this far off, this high, looking there.
func _shot(turn: float, far: float, high: float, look: Vector3, fov := 58.0) -> void:
	eyes = false
	var p := at + Vector3(sin(_side + turn), 0, cos(_side + turn)) * far
	p.y = maxf(at.y, float(game.world.ground(p.x, p.z))) + high
	var r: Dictionary = game.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(look, p, 1))
	if not r.is_empty():
		p = (r["position"] as Vector3).lerp(look, 0.12)
	cam.global_position = p
	if p.distance_to(look) > 0.05:
		cam.look_at(look, Vector3.UP if absf((look - p).normalized().y) < 0.98 else Vector3.FORWARD)
	cam.fov = fov


## The mask on the ground, from above (rocks and grass hide it from lower down).
func _shot_mask(turn: float) -> void:
	eyes = false
	var q := _mask.global_position if _mask else at
	cam.global_position = q + Vector3(sin(_side + turn), 0, cos(_side + turn)) * 1.25 + Vector3(0, 1.55 - 0.1 * (t - length() + 1.0), 0)
	cam.look_at(q)
	cam.fov = 44.0


## Following you: `off` from the middle of you.
func _follow(off: Vector3, look: Vector3, fov: float) -> void:
	eyes = false
	var p := _chest() + off
	var hit: Dictionary = game.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(_chest(), p, 1))
	if not hit.is_empty():
		p = (hit["position"] as Vector3).lerp(_chest(), 0.12)
	p.y = maxf(p.y, float(game.world.ground(p.x, p.z)) + 0.5)
	cam.global_position = p
	cam.look_at(look)
	cam.fov = fov


## Through your own eyes: this is the last thing you see.
func _own_eyes(from: Vector3, look: Vector3, fov := 74.0) -> void:
	eyes = true
	body.visible = false
	cam.global_position = from
	if from.distance_to(look) > 0.05:
		cam.look_at(look, Vector3.UP if absf((look - from).normalized().y) < 0.98 else to)
	cam.fov = fov


## All that's left of you: the mask drops, and the camera stays on it.
func _drop_mask(from: Vector3, v: Vector3) -> void:
	_mask = Props.gas_mask()
	_mask.scale = Vector3.ONE * 1.25
	add_child(_mask)
	_mask.global_position = from
	_mask_v = v


# ---------------------------------------------------------------- every frame
func _process(delta: float) -> void:
	if _done or get_tree().paused:
		return
	t += delta
	var dead: bool = game.my()["dead"]
	_been_dead = _been_dead or dead          # (a friend: this scene can get here just before the news that you're dead)
	if (not dead and (_been_dead or t > 2.5)) or (t > 0.8 and (Input.is_action_just_pressed("jump") or Input.is_action_just_pressed("menu"))) or t > length() + CARD:
		stop()                                # (a friend got you up again, or you've seen enough)
		return
	if t < length():
		_run(delta)
	_black = move_toward(_black, 1.0 if t > length() - 0.1 else 0.0, delta * 9.0)
	_white = move_toward(_white, 0.0, delta * 2.2)
	_face.queue_redraw()


func _run(delta: float) -> void:
	People.animate(body, {"speed": 5.0 * _flail, "move": Vector2(0, 1), "aim_pitch": 0.3 * sin(t * 9.0) * _flail, "sprint": true, "air": _flail > 0.3, "firing": false, "dead": false, "weapon": "smg"}, delta)
	if DeepDeath.LONG.has(kind):
		DeepDeath.play(self, kind, delta)
	else:
		call("_s_" + kind, delta)
	for e: Array in pack:                     # the others close in, and do their worst too
		_other(e, delta)
	if _mask:
		_mask_v.y -= 12.0 * delta
		_mask.global_position += _mask_v * delta
		_mask.rotation += Vector3(3.0, 1.0, 5.0) * delta * minf(_mask_v.length() * 0.4, 1.0)
		var g: float = maxf(game.world.ground(_mask.global_position.x, _mask.global_position.z), at.y - 1.0) + 0.1
		if _mask.global_position.y < g:
			_mask.global_position.y = g
			if _mask_v.y < -1.2:
				Sfx.play3d("impact_dirt", _mask.global_position, 2.0, 1.3)
			_mask_v = Vector3(_mask_v.x * 0.45, -_mask_v.y * 0.3, _mask_v.z * 0.45) if _mask_v.y < -1.2 else Vector3.ZERO
	# light, so you can see it at night too
	var night: float = 1.0 - clampf(preload("res://scripts/game/world.gd").daylight(game.st["hour"]), 0.0, 1.0)
	var f := _its_face()
	var c := _chest() if body.visible else f
	_key.global_position = c.lerp(cam.global_position, 0.45) + Vector3(0, 0.9, 0)
	_key.light_energy = 0.9 + 1.5 * night
	if _mask and cam.global_position.distance_to(_mask.global_position) < 4.5:          # a light on what's left of you
		_key.global_position = _mask.global_position + Vector3(0.5, 1.1, 0.4)
		_key.light_energy = 2.6
	_rim.global_position = c.lerp(f, 0.5) + (c - cam.global_position).normalized() * 2.0 + Vector3(0, 1.8, 0)
	_rim.light_energy = (1.0 + 1.9 * night) * (0.15 if kind == "worm" else 1.0)          # (it shone blue on its gums)
	_shake = maxf(0.0, _shake - delta * 2.0)
	var ms := t * 1000.0
	cam.rotation += Vector3(sin(ms * 0.05), cos(ms * 0.043), 0.7 * sin(ms * 0.037)) * _shake * 0.035
	cam.global_position += cam.global_basis * Vector3(sin(ms * 0.061), cos(ms * 0.053), 0) * _shake * 0.035


func _other(e: Array, delta: float) -> void:
	var a: float = e[2]
	var far := lerpf(9.0, e[3], ease_(t, 0.2, 1.5))
	var p: Vector3 = game.world.on_ground(at + to.rotated(Vector3.UP, a) * far)
	var yaw := atan2(p.x - at.x, p.z - at.z)
	match e[1]:
		"clockjaw", "searchlight": e[0].call("show_at", p, yaw, {"listen": t < 2.0, "call": t > 2.0}, delta)
		"faker": e[0].call("show_at", p, yaw, {"awake": true, "swing": fmod(t + a, 1.0) < 0.05, "speed": 1.0, "down": false}, delta)
		"swallower": pass
		_: _beast(e[0], p, yaw, {"run": t < 1.5, "swing": t > 1.4 and fmod(t + a, 0.8) < 0.05, "wind": t > 1.5 and e[1] in ["bigfoot", "stag"], "still": e[1] == "watcher" and t > 1.5}, delta)


# ================================================================= the scenes
## Down comes the hand. It lifts you to its face, screams at you from both sides, and slams you into the ground.
func _s_clockjaw(delta: float) -> void:
	var foot := at + to * 3.4
	foot.y = game.world.ground(foot.x, foot.z)
	var yaw := atan2(to.x, to.z)              # (facing you)
	var f := -to
	var r := Vector3(cos(yaw), 0, -sin(yaw))
	var head: Vector3 = it.get("head_at")
	if head == Vector3.ZERO:
		head = foot + Vector3(0, 11, 0)
	var up_there := head + f * 2.3 - Vector3(0, 1.5, 0) - r * 0.4
	var down_there := at - to * 2.6 + r * 1.2
	down_there.y = game.world.ground(down_there.x, down_there.z)
	var lift := ease_(t, 0.85, 2.1)
	var slam := pow(clampf((t - 3.3) / 0.32, 0.0, 1.0), 2.0)
	var hand := (at + Vector3(0, 0.6, 0)).lerp(up_there, lift).lerp(down_there + Vector3(0, 0.2, 0), slam)
	it.call("show_at", foot, yaw, {"attack": 0.4348 * ease_(t, 0.05, 0.6), "attack_at": hand - Vector3(0, 0.6, 0), "call": t > 2.2 and t < 3.3, "listen": t < 0.4}, delta)
	var palm: Node3D = (it.get("_b") as Dictionary)["HandR"]
	if t < 0.62:
		_put_body(at, atan2(-to.x, -to.z))
	else:                                     # in its fist
		var q := palm.global_position - palm.global_basis.y.normalized() * 0.75
		_put_body(q - Vector3(0, 1.15, 0), yaw + PI, 0.25 * sin(t * 13.0) * (1.0 - slam) + slam, 0.3 * sin(t * 9.0) * (1.0 - slam))
	if cue("grab", 0.62):
		_blow(_chest(), "giant_hand", 0.7)
	if kind == "clockjaw" and cue("wake", 1.05):
		Sfx.play3d("clock_wake", head, 8.0)
	if cue("blast", 2.25):
		Sfx.play3d("clock_blast" if kind == "clockjaw" else "light_shriek", head, 8.0, 0.95)
		crack = 0.75
	if t > 2.25 and t < 3.3:
		_shake = maxf(_shake, 0.65)
	if cue("slam", 3.6):
		Sfx.play3d("giant_step", down_there, 10.0, 0.7)
		game.fx.earth(down_there, 0.5)
		_blow(down_there + Vector3(0, 0.4, 0), "impact_dirt", 1.6)
		_flail = 0.0
	if t < 1.5:
		_shot(0.25 - 0.2 * t, 5.2, 0.5, _chest() + Vector3(0, 0.6 + t, 0), 66.0)
	elif t < 2.75:                            # up there with it
		eyes = false
		var o := (r * 1.0 + f * 1.1).normalized()
		cam.global_position = _chest() + o * (3.6 - 0.5 * (t - 1.5)) + Vector3(0, 0.5, 0)
		cam.look_at(head.lerp(_chest(), 0.42))
		cam.fov = 64.0
	elif t < 3.3:                             # and then what you see
		_own_eyes(up_there + f * 0.2 + Vector3(0, 0.4, 0), head, 78.0)
	else:
		body.visible = true
		_shot(-0.3, 6.5, 0.45, down_there.lerp(_chest(), 0.6) + Vector3(0, 0.5, 0), 62.0)


func _s_searchlight(delta: float) -> void:
	_s_clockjaw(delta)
	if t > 2.3 and t < 3.3:                   # its lamp, right in your face
		_white = maxf(_white, ease_(t, 2.3, 3.2) * 0.85)


## It stands up behind you, grabs you with its branches, and puts you in its mouth.
func _s_faker(delta: float) -> void:
	var p := at + to * 1.7
	p.y = game.world.ground(p.x, p.z)
	var yaw := atan2(to.x, to.z)
	it.call("show_at", p, yaw, {"awake": t > 0.25, "swing": (t > 0.9 and t < 0.95) or (t > 1.7 and t < 1.75) or (t > 2.5 and t < 2.55), "speed": 0.0, "down": false}, delta)
	var mouth := p + Vector3(0, 2.35, 0) - to * 0.35
	var up := ease_(t, 1.0, 1.7)
	var into := ease_(t, 2.3, 3.3)
	var q := at.lerp(mouth - to * 0.75 - Vector3(0, 0.95, 0), up).lerp(mouth + to * 0.9 - Vector3(0, 0.6, 0), into)
	_put_body(q, atan2(-to.x, -to.z) if t > 0.6 else atan2(to.x, to.z), -0.75 * into, 0.35 * sin(t * 14.0) * up * (1.0 - into))
	if cue("up", 0.25):
		Sfx.play3d("faker", p + Vector3(0, 2, 0), 6.0, 0.8)
	for i in 3:
		if cue("hit%d" % i, [1.1, 1.9, 2.7][i]):
			_blow(_chest(), ["claw", "creak", "bite"][i], 0.6 + 0.3 * i)
	if cue("gone", 3.2):
		body.visible = false
		_blow(mouth, "bite", 1.3)
		_drop_mask(mouth - to * 0.5, -to * 1.6 + Vector3(0, 1.0, 0))
	if t < 1.2:
		_shot(0.5, 4.2 - 0.6 * t, 1.1, at.lerp(p, 0.5) + Vector3(0, 1.5, 0))
	elif t < 3.2:
		_shot(0.5 + 0.25 * (t - 1.2), 3.6, 1.7, mouth - to * 0.3, 52.0)
	else:
		_shot(0.9, 3.4, 1.5, (_mask.global_position if _mask else mouth).lerp(mouth, 0.35), 52.0)


## A pack of them. One knocks you down, and they drag you away into the trees by your legs.
## They come from every side, slowly, and there's nowhere left to go.
func _s_zombie(delta: float) -> void:
	var fall := ease_(t, 1.7, 2.3)
	_put_body(at, atan2(-to.x, -to.z), fall, 0.12 * sin(t * 12.0) * (1.0 if t > 1.2 else 0.0))
	if pack.is_empty():
		for i in 4:
			pack.append([_make(["zombie2", "zombie3", "zombie", "zombie2"][i]), "ring", 0.0, 0.0])
	var all: Array = [[it, "ring"]] + pack
	for i in all.size():
		if all[i][1] != "ring" and all[i][1] != "zombie":
			continue
		var a := to.rotated(Vector3.UP, i * TAU / all.size())
		var w: Vector3 = game.world.on_ground(at + a * lerpf(3.6 + 0.4 * (i % 2), 0.75, ease_(t, 0.0, 1.5)))
		_beast(all[i][0], w, atan2(a.x, a.z), {"run": true, "swing": fmod(t + 0.31 * i, 0.8) < 0.04 and t > 1.2, "wind": t > 1.9}, delta)
	if cue("moan", 0.1):
		Sfx.play3d("wail", at + to * 2.0, 6.0, 0.6)
	for i in 4:
		if cue("grab%d" % i, 1.3 + 0.45 * i):
			_blow(_chest(), ["claw", "bite", "claw", "bite"][i], 0.5)
	if t < 1.6:
		_own_eyes(at + Vector3(0, 1.6, 0), at + to.rotated(Vector3.UP, 0.9 * sin(t * 2.3)) * 3.0 + Vector3(0, 1.4, 0), 68.0)
	else:                                     # from above: they close over you
		eyes = false
		var o := at + to.rotated(Vector3.UP, 0.7) * 1.3 + Vector3(0, 4.6 + (t - 1.6) * 0.5, 0)
		cam.global_position = o
		cam.look_at(at + Vector3(0, 0.3, 0))
		cam.fov = 60.0


func _s_crawler(delta: float) -> void:
	var away := to
	var gone := pow(maxf(0.0, t - 1.5), 1.7) * 1.5
	var q := at + away * gone
	q.y = game.world.ground(q.x, q.z) + 0.2
	var fall := ease_(t, 0.35, 0.65)
	var yaw := atan2(-away.x, -away.z)
	_put_body(q, yaw, fall, 0.14 * sin(t * 11.0) * fall)
	var legs := q + away * 0.55
	var come := ease_(t, 0.0, 0.5)
	var p: Vector3 = game.world.on_ground(legs.lerp(at + away * 6.0, 1.0 - come) + away * 0.5)
	_beast(it, p, atan2(away.x, away.z), {"run": true, "swing": fmod(t, 0.62) < 0.04 and t > 0.4}, delta)
	if pack.is_empty():
		for i in 2:                           # (they're never alone)
			pack.append([_make("crawler"), "drag", 0.7 + 1.9 * i, 0.0])
	for i in pack.size():
		var e: Array = pack[i]
		if e[1] == "crawler" or e[1] == "drag":
			e[1] = "drag"
			var side := away.rotated(Vector3.UP, PI * 0.5) * (0.85 if i % 2 == 0 else -0.85) * (1.0 + 0.35 * (i / 2))
			var w := q + away * (0.15 - 0.6 * (i / 2)) + side
			w = game.world.on_ground(w.lerp(at + side * 6.0 + away * 3.0, 1.0 - ease_(t, 0.15 + 0.1 * i, 0.8 + 0.1 * i)))
			_beast(e[0], w, atan2(w.x - q.x, w.z - q.z), {"run": true, "swing": fmod(t + 0.23 * (i + 1), 0.7) < 0.04 and t > 0.8}, delta)
	for i in 4:
		if cue("bite%d" % i, 0.5 + 0.42 * i):
			_blow(_chest() - Vector3(0, 0.1, 0), ["claw", "bite", "claw", "bite"][i], 0.55)
	if cue("drag", 1.55):
		Sfx.play3d("chitter", q, 6.0, 0.8)
	if t < 1.5:
		_shot(0.3 * t, 3.4, 0.75, _chest() + Vector3(0, 0.25, 0), 60.0)
	else:                                     # left behind on the ground, watching them take you
		var o := at - away * 2.0
		eyes = false
		cam.global_position = game.world.on_ground(o) + Vector3(0, 0.42, 0)
		cam.look_at(_chest() + Vector3(0, 0.2, 0))
		cam.fov = 56.0
	if cue("one", 3.7):                       # and one of them comes back for a look
		Sfx.play3d("shriek", cam.global_position, 4.0, 1.3)


## The mauling the thin ones do: it knocks you flat and gets on top of you. from: when it starts.
func _maul(delta: float, start: float, sound: String) -> void:
	var fall := ease_(t, start, start + 0.3)
	var yaw := atan2(-to.x, -to.z)
	_put_body(at + Vector3(0, 0.2 * fall, 0), yaw, fall, 0.12 * sin(t * 12.0) * fall * _flail)
	var near := at - to * (0.35 * fall) + to * lerpf(1.5, 0.35, fall)
	near.y = game.world.ground(near.x, near.z)
	var end := t > start + 1.75
	_beast(it, near - Vector3(0, 0.75 * fall + (0.25 if end else 0.0), 0), atan2(to.x, to.z), {"run": true, "swing": t > start and fmod(t - start, 0.52) < 0.04, "special": end and kind == "bonehowl"}, delta)
	for i in 4:
		if cue("maul%d" % i, start + 0.22 + 0.5 * i):
			_blow(_chest(), "claw" if i % 2 == 0 else "stab", 0.6 + 0.15 * i)
	if cue("scream", start + 1.75):
		Sfx.play3d(sound, _its_face(), 8.0, 0.75)
	if not end:
		_shot(0.35 - 0.25 * (t - start), 3.1 - 0.35 * (t - start), 0.55, _chest().lerp(_its_face(), 0.35), 56.0)
	else:                                     # lying there, looking up at it
		_shake = maxf(_shake, 0.4)
		var e := at - to * 1.55 + Vector3(0, 0.4, 0)
		_own_eyes(e.lerp(_its_face(), 0.35 * ease_(t, start + 1.75, start + 2.6)), _its_face(), 70.0)


## It comes out of the trees at a run.
func _s_bonehowl(delta: float) -> void:
	if t < 1.2:
		var far := lerpf(11.0, 1.5, t / 1.2)
		var p: Vector3 = game.world.on_ground(at + to * far)
		_beast(it, p, atan2(to.x, to.z), {"run": true}, delta)
		_put_body(at, atan2(-to.x, -to.z))
		_shot(0.55, 4.4, 1.2, at.lerp(p, 0.35) + Vector3(0, 1.4, 0), 60.0)
		if cue("wail", 0.05):
			Sfx.play3d("wail", p, 8.0, 0.8)
	else:
		_maul(delta, 1.2, "shriek")


## "Over here!" You walk up to somebody in a red jacket. The face opens, and in you go, head first.
func _s_stranger(delta: float) -> void:
	var p: Vector3 = game.world.on_ground(at + to * (2.5 if t < 1.2 else lerpf(2.5, 0.95, ease_(t, 1.2, 1.5))))
	var yaw := atan2(to.x, to.z)
	_beast(it, p, yaw, {"special": t < 0.65, "wind": t > 0.7 and t < 3.55, "run": t > 1.2 and t < 2.4, "swing": t > 1.5 and t < 1.55}, delta)
	var mouth := p + Vector3(0, 1.62, 0) - to * 0.1
	var up := ease_(t, 1.6, 2.25)
	var into := ease_(t, 2.35, 3.4)
	if t < 1.6:
		_put_body(at, atan2(-to.x, -to.z))
	else:                                     # upside down over its head, and down its throat
		var small := lerpf(1.0, 0.42, into)
		var feet := (mouth + Vector3(0, 1.95, 0)).lerp(mouth + Vector3(0, 0.62, 0), into)
		_put_body(at.lerp(feet, up), atan2(-to.x, -to.z), 2.0 * up, 0.22 * sin(t * 15.0) * (1.0 - into))
		body.scale = Vector3(small, lerpf(1.0, 0.85, into), small)
	if cue("open", 0.7):
		Sfx.play3d("bite", mouth, 6.0, 0.6)
	if cue("run", 1.2):
		Sfx.play3d("shriek", mouth, 8.0, 0.75)
	if cue("grab", 1.6):
		_blow(_chest(), "claw", 0.6)
	for i in 3:
		if cue("gulp%d" % i, [2.45, 2.85, 3.3][i]):
			Sfx.play3d("gulp", mouth, 6.0 + i, 1.0 - 0.12 * i)
			_shake = maxf(_shake, 0.4)
	if cue("gone", 3.42):
		body.visible = false
		_drop_mask(mouth + to * -0.25, -to * 1.4 + Vector3(0, 1.2, 0))
	if t < 0.72:                              # over your shoulder: somebody's waving
		eyes = false
		cam.global_position = at - to * 1.5 + to.rotated(Vector3.UP, PI * 0.5) * 0.55 + Vector3(0, 1.75, 0)
		cam.look_at(p + Vector3(0, 1.5, 0))
		cam.fov = 46.0 - 8.0 * t
	elif t < 1.55:                            # through your own eyes
		_own_eyes(at + Vector3(0, 1.62, 0), mouth, 62.0 - 14.0 * (t - 0.72))
	else:
		body.visible = t < 3.42
		_shot(0.5 + 0.12 * (t - 1.6), 4.3, 1.5, p + Vector3(0, 1.75, 0), 58.0)


## "Help! Help me!" It's got your voice. Then it's got you.
func _s_copycat(delta: float) -> void:
	if t < 1.55:
		var p: Vector3 = game.world.on_ground(at + to * (3.4 if t < 1.15 else lerpf(3.4, 1.4, (t - 1.15) / 0.4)))
		_beast(it, p, atan2(to.x, to.z), {"special": t > 0.3 and t < 1.1, "run": t > 1.15}, delta)
		_put_body(at, atan2(-to.x, -to.z))
		_flail = 0.0
		if t < 1.0:                           # over your shoulder
			eyes = false
			cam.global_position = at - to * 1.5 + to.rotated(Vector3.UP, PI * 0.5) * 0.55 + Vector3(0, 1.75, 0)
			cam.look_at(p + Vector3(0, 1.5, 0))
			cam.fov = 48.0 - 6.0 * t
		else:
			_shot(0.6, 3.6, 1.2, at.lerp(p, 0.4) + Vector3(0, 1.2, 0))
		if cue("cry", 0.25):
			Sfx.play3d("cry", p + Vector3(0, 1.6, 0), 8.0, 0.8)
		if cue("run", 1.15):
			_flail = 1.0
			Sfx.play3d("shriek", p, 8.0, 1.1)
	else:
		_maul(delta, 1.55, "shriek")


## The light goes, and comes back, and each time it's nearer.
func _s_watcher(delta: float) -> void:
	var steps := [0.0, 0.7, 1.25, 1.7, 2.05, 2.35]
	var fars := [9.0, 6.0, 3.8, 2.2, 1.15, 0.62]
	var i := 0
	while i < 5 and t > steps[i + 1]:
		i += 1
	var p: Vector3 = game.world.on_ground(at + to * float(fars[i]))
	_flail = 0.0
	_put_body(at, atan2(-to.x, -to.z) + 0.25 * sin(t * 2.0))
	_beast(it, p, atan2(to.x, to.z), {"swing": t > 2.5 and t < 2.55}, delta)
	for k in range(1, 6):
		if cue("dark%d" % k, float(steps[k]) - 0.09):
			_black = 1.0
			Sfx.play3d("creak", p + Vector3.UP, 6.0, 1.5 - 0.1 * k)
	if t < 1.7:                               # over your shoulder
		eyes = false
		cam.global_position = at - to * 1.7 + to.rotated(Vector3.UP, PI * 0.5) * 0.6 + Vector3(0, 1.85, 0)
		cam.look_at(p.lerp(at, 0.3) + Vector3(0, 1.7, 0))
		cam.fov = 50.0
	else:
		_own_eyes(at + Vector3(0, 1.62, 0), _its_face() + Vector3(0, 0.05, 0), 62.0 - 10.0 * ease_(t, 2.35, 3.2))
	if cue("hit", 2.65):
		Sfx.play3d("shriek", _its_face(), 10.0, 0.6)
		_blow(at + Vector3(0, 1.5, 0), "stab", 1.7)
	if t > 2.65:
		_shake = maxf(_shake, 0.8)


## You were warned. He picks you up over his head and throws you down.
func _s_giant(delta: float) -> void:
	var p: Vector3 = game.world.on_ground(at + to * 4.2)
	var yaw := atan2(to.x, to.z)
	_beast(it, p, yaw, {"wind": t < 1.0 or (t > 1.9 and t < 2.9), "special": t < 0.9, "swing": (t > 1.0 and t < 1.05) or (t > 2.95 and t < 3.0)}, delta)
	var face := p + Vector3(0, 6.9, 0) - to * 1.7
	var up := ease_(t, 1.35, 2.1)
	var down := pow(clampf((t - 3.05) / 0.26, 0.0, 1.0), 2.0)
	var ground := at - to * 1.2 + Vector3(0, 0.22, 0)
	_put_body(at.lerp(face - to * 1.1 - Vector3(0, 1.0, 0), up).lerp(ground, down), atan2(-to.x, -to.z), 0.4 * up + 0.9 * down, 0.22 * sin(t * 9.0) * up * (1.0 - down))
	if cue("roar", 0.02):
		Sfx.play3d("boss_roar", face, 4.0, 1.3)
	if cue("grab", 1.32):
		_blow(_chest(), "thud", 0.9)
	if cue("sniff", 2.2):                      # he has a good look at you first
		Sfx.play3d("mother", face, 6.0, 0.6)
	if cue("slam", 3.3):
		_flail = 0.0
		_blow(ground, "thud", 1.8)
		Sfx.play3d("giant_step", ground, 4.0, 0.9)
	if t < 1.35:
		_shot(0.5 - 0.1 * t, 12.0, 1.0, p.lerp(at, 0.4) + Vector3(0, 3.6, 0), 58.0)
	elif t < 3.0:
		_own_eyes(_chest() + Vector3(0, 0.5, 0), face, 66.0)
	else:
		_shot(0.75, 10.0, 1.2, p.lerp(at, 0.6) + Vector3(0, 2.2, 0), 58.0)


func _s_bigfoot(delta: float) -> void:
	var p: Vector3 = game.world.on_ground(at + to * 1.5)
	var yaw := atan2(to.x, to.z)
	_beast(it, p, yaw, {"wind": t < 0.9 or (t > 1.6 and t < 2.7), "special": t < 0.8, "swing": (t > 0.95 and t < 1.0) or (t > 2.72 and t < 2.77) or (t > 3.3 and t < 3.35)}, delta)
	var over := p + Vector3(0, 3.0, 0)
	var ground := at - to * 0.8 + Vector3(0, 0.22, 0)
	var up := ease_(t, 1.25, 1.75)
	var down := pow(clampf((t - 2.7) / 0.22, 0.0, 1.0), 2.0)
	_put_body(at.lerp(over + to * 0.8, up).lerp(ground, down), atan2(-to.x, -to.z), up, 0.2 * sin(t * 10.0) * up * (1.0 - down))
	if cue("roar", 0.02):
		Sfx.play3d("roar", p + Vector3(0, 2, 0), 9.0, 0.75)
	if cue("hit", 1.15):
		_blow(_chest(), "thud", 0.7)
	if cue("slam", 2.9):
		_flail = 0.0
		_blow(ground, "thud", 1.6)
		Sfx.play3d("giant_step", ground, 2.0, 1.2)
	if cue("stamp", 3.5):
		_blow(ground, "thud", 1.4)
	if t < 3.2:
		_shot(0.45 - 0.12 * t, 5.0, 0.9, p.lerp(_chest(), 0.5) + Vector3(0, 1.0, 0), 58.0)
	else:
		_own_eyes(ground + Vector3(0, 0.25, 0) - to * 0.6, _its_face(), 72.0)


## The ground opens under you and it pulls you in.
func _s_digger(delta: float) -> void:
	var p: Vector3 = game.world.on_ground(at + to * 0.75)
	var sink := pow(clampf((t - 1.5) / 1.7, 0.0, 1.0), 1.4)
	_beast(it, p - Vector3(0, 1.9 * sink, 0), atan2(to.x, to.z), {"still_under": t < 0.75, "wind": t < 0.75, "swing": t > 0.9 and fmod(t, 0.7) < 0.04}, delta)
	var held := ease_(t, 0.8, 1.3)
	_put_body(at + to * 0.25 * held + Vector3(0, 0.35 * held - 2.4 * sink, 0), atan2(-to.x, -to.z) + 0.5 * sin(t * 5.0) * held, 0.1 * held, 0.22 * sin(t * 12.0) * held)
	if cue("bulge", 0.02):
		Sfx.play3d("giant_hand", p, 6.0, 0.8)
		_shake = 0.6
	if cue("out", 0.75):
		game.fx.earth(p, 0.42)
		Sfx.play3d("roar", p, 8.0, 1.2)
		_shake = 1.2
	for i in 3:
		if cue("hit%d" % i, 1.1 + 0.55 * i):
			_blow(_chest(), ["claw", "bite", "claw"][i], 0.7)
	if cue("under", 3.0):
		body.visible = false
		game.fx.splinters(p, 14)
		_drop_mask(p + Vector3(0, 0.9, 0), Vector3(0, 3.4, 0) - to * 2.6)
		Sfx.play3d("gulp", p, 6.0, 0.7)
	if t < 2.9:
		_shot(0.4 - 0.15 * t, 4.0 - 0.3 * t, 0.9 + 0.3 * sink, p + Vector3(0, 1.25 - 0.7 * sink, 0), 56.0)
	else:
		_shot_mask(0.2)


## A light comes on over your head, and up you go.
func _s_grey(delta: float) -> void:
	var p: Vector3 = game.world.on_ground(at + to * 2.4)
	_beast(it, p, atan2(to.x, to.z), {"special": t > 0.4 and t < 2.6, "saucer": false}, delta)
	if pack.size() < 2:
		pack.append([_make("grey"), "grey", _out_of_the_way(2.2 + 1.9 * pack.size()), 2.6])
	if _beam == null:                         # the saucer's light: a cone of green
		_beam = MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = 0.7
		c.bottom_radius = 1.9
		c.height = 12.0
		c.cap_top = false
		c.cap_bottom = false
		_beam.mesh = c
		var m := ShaderMaterial.new()
		var sh := Shader.new()
		sh.code = """shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never;
// Light in mist: soft at the edges, drifting, brighter towards the top.
varying float up;
void vertex() { up = UV.y; }
void fragment() {
	float edge = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 1.8);
	float bands = 0.75 + 0.25 * sin(up * 40.0 - TIME * 9.0) * sin(up * 13.0 + TIME * 3.0);
	ALBEDO = vec3(0.16, 0.9, 0.42);
	ALPHA = edge * bands * mix(0.34, 0.06, smoothstep(0.0, 1.0, up)) * smoothstep(1.0, 0.92, up);
}"""
		m.shader = sh
		_beam.material_override = m
		_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_beam)
		_beam.global_position = at + Vector3(0, 6.0, 0)
	_beam.visible = t > 0.7 and t < 3.75
	_beam.scale = Vector3(1, 1, 1) * (1.0 + 0.04 * sin(t * 31.0))
	_key.light_color = Color(0.4, 1.0, 0.55) if _beam.visible else Color(1.0, 0.84, 0.66)
	if _beam.visible:
		_key.light_energy = 3.0
	var up := pow(clampf((t - 1.2) / 2.4, 0.0, 1.0), 1.7)
	_put_body(at + Vector3(0, 9.5 * up, 0), atan2(-to.x, -to.z) + 2.4 * t * ease_(t, 1.2, 2.2), 0.5 * ease_(t, 1.2, 2.4), 0.2 * sin(t * 6.0) * ease_(t, 1.0, 1.6))
	if cue("light", 0.7):
		Sfx.play3d("vision", at + Vector3(0, 4, 0), 8.0, 0.6)
		_white = 0.4
	if cue("up", 1.2):
		Sfx.play3d("vision", at + Vector3(0, 5, 0), 8.0, 1.4)
	if cue("gone", 3.6):
		body.visible = false
		_white = 1.0
		crack = 0.6
		Sfx.play2d("plasma", 0.0, 0.5)
		_drop_mask(at + Vector3(0, 8.0, 0), Vector3(0.3, 0, 0.2))
	if t < 1.4:
		_shot(0.5, 5.4, 0.8, at.lerp(p, 0.4) + Vector3(0, 1.4, 0), 62.0)
	elif t < 3.7:                             # from the ground, looking up
		_shot(0.7, 4.0, 0.35, _chest(), 66.0)
	else:
		_shot(0.7, 2.4, 0.4, Vector3(at.x, maxf(_mask.global_position.y, at.y), at.z) if _mask else at, 52.0)


## It hits you at a run, carries you off on its antlers, and tosses you.
func _s_stag(delta: float) -> void:
	var run := clampf(t / 1.0, 0.0, 1.0) * 15.0 if t < 1.0 else 15.0 + 11.0 * minf(t - 1.0, 0.8) + 3.0 * ease_(t, 1.8, 2.4)
	var p: Vector3 = game.world.on_ground(at + to * (16.5 - run))
	var stop := t > 2.4
	_beast(it, p, atan2(to.x, to.z), {"run": not stop, "special": t < 1.9, "wind": t > 1.8 and t < 2.2 or t > 3.0, "swing": t > 3.2 and t < 3.25}, delta)
	var horns := _its_face() + Vector3(0, 0.75, 0) - to * 0.8
	if t < 1.0:
		_put_body(at, atan2(-to.x, -to.z))
	elif t < 1.85:                            # on its antlers
		_last = horns
		_put_body(horns - Vector3(0, 0.5, 0), atan2(-to.x, -to.z), 0.75, 0.3 * sin(t * 17.0))
	else:                                     # and over you go
		var k := minf(t - 1.85, 1.0)
		var q := _last - to * 6.0 * k + Vector3(0, 6.5 * k - 8.6 * k * k, 0)
		var g: float = game.world.ground(q.x, q.z) + 0.2
		q.y = maxf(q.y, g)
		_put_body(q, atan2(-to.x, -to.z) + 5.0 * k, 0.75 + 0.25 * k, 5.0 * k if q.y > g + 0.05 else 0.0)
	if cue("gallop", 0.02):
		Sfx.play3d("roar", p, 8.0, 0.6)
	if cue("hit", 1.0):
		_blow(at + Vector3(0, 1.2, 0), "stab", 1.6)
	if cue("toss", 1.85):
		_blow(_chest(), "swipe", 0.6)
	if cue("land", 2.75):
		_flail = 0.0
		_blow(_chest(), "thud", 1.2)
	if t < 0.95:
		eyes = false
		cam.global_position = at - to * 2.2 + to.rotated(Vector3.UP, PI * 0.5) * 0.9 + Vector3(0, 1.5, 0)
		cam.look_at(p + Vector3(0, 1.8, 0))
		cam.fov = 52.0
	elif t < 3.0:
		var side := to.rotated(Vector3.UP, PI * 0.5) * (1.0 if sin(_side - atan2(to.x, to.z)) > 0.0 else -1.0)
		_follow(side * 5.2 - to * (1.6 - 1.2 * (t - 1.0)) + Vector3(0, 0.3 if t < 1.85 else -0.8, 0), _chest().lerp(_its_face(), 0.25 if t < 1.9 else 0.0), 60.0)
	else:                                     # it comes over for the last word
		var q := _chest()
		_own_eyes(Vector3(q.x, float(game.world.ground(q.x, q.z)) + 0.5, q.z), _its_face() - to * 0.5, 70.0)


## There are no tunnels in this forest.
func _s_worm(delta: float) -> void:
	var p: Vector3 = game.world.on_ground(at + to * 2.6)
	_beast(it, p, atan2(to.x, to.z), {"special": t > 0.95 and t < 2.6}, delta)
	var into := ease_(t, 0.0, 1.0)
	_put_body(game.world.on_ground(at.lerp(p + to * 0.9, into)) + Vector3(0, 0.1, 0), atan2(-to.x, -to.z), 0.0, 0.3 * sin(t * 12.0) * ease_(t, 0.9, 1.1))
	_flail = 0.0 if t < 0.9 else 1.0
	if cue("bite", 1.0):
		_blow(p + Vector3(0, 1.5, 0), "bite", 1.6)
		Sfx.play3d("roar", p, 8.0, 0.55)
	if cue("chew", 1.6):
		_blow(p + Vector3(0, 1.5, 0), "bite", 1.0)
	if cue("gone", 1.75):
		body.visible = false
	if cue("spit", 2.6):
		Sfx.play3d("gulp", p, 8.0, 0.8)
		_drop_mask(p + Vector3(0, 1.7, 0) - to * 0.8, -to * 5.0 + Vector3(0, 2.6, 0))
	if t < 2.6:
		eyes = false
		cam.global_position = game.world.on_ground(at - to * (3.4 - 0.5 * t) + to.rotated(Vector3.UP, PI * 0.5) * 1.3) + Vector3(0, 1.5, 0)
		cam.look_at(p + Vector3(0, 1.6, 0))
		cam.fov = 60.0
	else:
		_shot_mask(0.0)


## It picks you up, and winds you round and round in silk, until there's only a bundle.
func _s_longlegs(delta: float) -> void:
	var p: Vector3 = game.world.on_ground(at + to * 2.6)
	_beast(it, p, atan2(to.x, to.z), {"swing": (t > 0.35 and t < 0.4) or (t > 3.6 and t < 3.65), "run": t < 0.5}, delta)
	var fangs := _its_face() - to * 1.7 - Vector3(0, 0.75, 0)
	var up := ease_(t, 0.8, 1.7)
	var spin := 16.0 * maxf(0.0, t - 1.5) * ease_(t, 1.5, 2.0)
	_put_body(at.lerp(fangs - Vector3(0, 1.3, 0), up), atan2(-to.x, -to.z) + spin, 0.0, 0.25 * sin(t * 10.0) * up * (1.0 - ease_(t, 2.0, 2.8)))
	_flail = 1.0 - ease_(t, 2.0, 3.0)
	if cue("stab", 0.65):
		_blow(_chest(), "stab", 1.1)
	if cue("silk", 1.6):
		Sfx.play3d("chitter", _chest(), 6.0, 0.6)
	var wrap := ease_(t, 1.7, 3.1)
	if wrap > 0.0:
		if _beam == null:                     # the silk: a bundle that grows round you
			_beam = MeshInstance3D.new()
			var c := CapsuleMesh.new()
			c.radius = 0.36
			c.height = 2.0
			c.radial_segments = 28
			c.rings = 20
			_beam.mesh = c
			var m := ShaderMaterial.new()
			var sh := Shader.new()
			sh.code = """shader_type spatial;
render_mode cull_disabled;
// Silk: thousands of threads wound round, with a person showing through where it's thin. wound: 0 to 1, from the feet up.
uniform float wound = 0.0;
varying vec3 o;
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void vertex() {
	o = VERTEX;
	float a = atan(VERTEX.x, VERTEX.z);
	float waist = 1.0 - 0.2 * smoothstep(0.35, 0.95, abs(VERTEX.y - 0.1)) + 0.09 * sin(VERTEX.y * 9.0) + 0.05 * sin(VERTEX.y * 23.0 + a * 2.0);
	VERTEX.xz *= waist;
}
void fragment() {
	float a = atan(o.x, o.z) / 6.2832;
	float t1 = abs(fract(o.y * 46.0 + a * 3.0 + 0.4 * sin(a * 12.0)) - 0.5) * 2.0;
	float t2 = abs(fract(o.y * 31.0 - a * 5.0 + 0.3 * sin(a * 19.0)) - 0.5) * 2.0;
	float n = hash(floor(vec2(o.y * 46.0 + a * 3.0, 1.0)));
	float thread = max(smoothstep(0.35, 0.95, t1) * (0.6 + 0.4 * n), smoothstep(0.55, 0.98, t2) * 0.9);
	float here = (o.y + 1.0) * 0.5;
	float thick = clamp((wound * 1.5 - here) * 2.2, 0.0, 1.0);
	if (thread < 1.0 - thick * 1.05) { discard; }
	ALBEDO = mix(vec3(0.3, 0.29, 0.26), vec3(0.8, 0.79, 0.74), thread);
	ROUGHNESS = 0.55;
}"""
			m.shader = sh
			_beam.material_override = m
			add_child(_beam)
		(_beam.material_override as ShaderMaterial).set_shader_parameter("wound", wrap)
		_beam.global_transform = Transform3D(body.global_basis, body.global_position + Vector3(0, 0.92, 0))
	if cue("bite", 3.75):
		_blow(_chest(), "bite", 1.5)
	if t < 1.4:
		_shot(0.4, 6.0, 0.9, at.lerp(p, 0.4) + Vector3(0, 2.0, 0), 64.0)
	else:
		eyes = false
		var o := (-to + to.rotated(Vector3.UP, PI * 0.5) * 0.32).normalized()
		cam.global_position = fangs + o * (3.1 - 0.35 * (t - 1.4)) + Vector3(0, -1.0, 0)
		cam.look_at(fangs + to * 0.3 + Vector3(0, -0.15, 0))
		cam.fov = 68.0


## Up out of the ground with you in its jaws, higher than the trees, and shut.
func _s_swallower(delta: float) -> void:
	var s := -2.0 + 26.0 * pow(clampf((t - 0.85) / 2.6, 0.0, 1.0), 0.75)
	var what := "warn" if t < 0.85 else "leap"
	it.call("show_at", {"what": what, "hole": at, "yaw": atan2(to.x, to.z), "s": s, "out": clampf(t / 0.85, 0.0, 1.0), "slam": 0.0, "aim": at, "shake": 0, "fallen": 0.0, "stage": 1, "speed": 1.0}, delta)
	var mouth := (it.get("c") as PackedVector3Array)[0]
	if t < 0.85:
		_put_body(at + Vector3(0, 0.5 * t, 0), atan2(-to.x, -to.z), 0.0, 0.2 * sin(t * 20.0))
		_shake = maxf(_shake, 0.7)
	else:
		_put_body(mouth + Vector3(0, 0.6 - 2.6 * ease_(t, 1.7, 2.5), 0), atan2(-to.x, -to.z) + t, 0.15, 0.4 * sin(t * 11.0))
	if cue("burst", 0.85):
		game.fx.earth(at)
		Sfx.play3d("boss_roar", at + Vector3(0, 4, 0), 8.0, 0.9)
		_blow(_chest(), "bite", 1.3)
	if cue("shut", 2.4):
		body.visible = false
		_blow(mouth, "bite", 1.6)
		Sfx.play3d("gulp", mouth, 10.0, 0.6)
		var beside := Vector3(sin(_side + 0.5), 0, cos(_side + 0.5))
		_drop_mask(at + beside * 4.2 + Vector3(0, 7.0, 0), beside * 0.6)
	if t < 0.85:
		_shot(0.4, 4.6, 0.7, at + Vector3(0, 0.9, 0), 60.0)
	elif t < 3.3:
		_shot(0.5, 11.0, 1.5, mouth.lerp(at, 0.3), 74.0)
	else:                                     # and the mask comes down
		_shot_mask(0.5)


# ---------------------------------------------------------------- what's written over it
func _text(p: Vector2, s: String, px: int, c: Color) -> void:
	p.x -= _font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x * 0.5
	_face.draw_string_outline(_font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 8, Color(0, 0, 0, 0.8 * c.a))
	_face.draw_string(_font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, c)


func _draw_card() -> void:
	var s := _face.size
	if _white > 0.0:
		_face.draw_rect(Rect2(Vector2.ZERO, s), Color(1, 1, 0.94, _white))
	if _black > 0.0:
		_face.draw_rect(Rect2(Vector2.ZERO, s), Color(0, 0, 0, _black))
	var bar := s.y * 0.085 * ease_(t, 0.0, 0.35)
	_face.draw_rect(Rect2(0, 0, s.x, bar), Color.BLACK)
	_face.draw_rect(Rect2(0, s.y - bar, s.x, bar), Color.BLACK)
	var k := t - length()
	if k > 0.0:
		var a := ease_(k, 0.0, 0.35)
		_text(Vector2(s.x * 0.5, s.y * 0.36), "KILLED BY", 26, Color(0.7, 0.68, 0.62, a))
		var names := GD.names_of(group).to_upper()
		var px := 84
		while px > 34 and _font.get_string_size(names, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > s.x * 0.86:
			px -= 4
		_text(Vector2(s.x * 0.5, s.y * 0.36 + 92.0), names, px, Color(0.82, 0.09, 0.05, a))
		var tip: String = TIPS.get(kind, GD.BEASTS[kind]["tip"] if GD.BEASTS.has(kind) else "")
		if tip != "" and k > 0.7:
			_text(Vector2(s.x * 0.5, s.y * 0.36 + 168.0), "Next time: " + tip, 25, Color(0.93, 0.9, 0.82, ease_(k, 0.7, 1.1)))
	if t > 0.8:
		_text(Vector2(s.x * 0.5, s.y - bar * 0.5 + 6.0), "Space: skip", 17, Color(0.6, 0.6, 0.55, 0.8))
