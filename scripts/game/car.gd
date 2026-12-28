extends CharacterBody3D
## A buggy or a bike. Whoever's driving moves it on their own computer (so it feels quick) and tells the host; everybody
## else sees it glide along. Where it is, its seats and its lights are in game.st["cars"][id].

const GD := preload("res://scripts/data/game_data.gd")
const V := preload("res://scripts/data/vehicles.gd")
const Models := preload("res://scripts/game/car_models.gd")
const Kit := preload("res://scripts/game/kit.gd")

var game: Node
var id := 0
var kind := ""
var d: Dictionary
var model: Node3D
var yaw := 0.0
var turned := 0.0               # how much it turned this frame (the riders' eyes turn with it)
var speed := 0.0                # along its nose, m/s
var vel := Vector3.ZERO
var steer := 0.0
var _net_pos := Vector3.ZERO
var _net_yaw := 0.0
var _have_net := false
var _wheels: Array = []
var _spin := 0.0
var _lean := Vector2.ZERO
var _lamps: Array = []
var _engine: Node
var _last := Vector3.ZERO
var _bump_t := 0.0
var _rest_t := 0.0
var _fast := 0.0
var _was_on := false
var _up := Vector3.UP              # which way the ground under it faces


func setup(g: Node, n: int, k: String) -> void:
	game = g
	id = n
	kind = k
	name = "Car%d" % n
	process_priority = -10                   # before the players, who sit in it
	process_physics_priority = -10
	collision_layer = 16
	collision_mask = 1 | 16 | 32          # the ground, trees and buildings, other vehicles, and the bar across the elevator
	floor_snap_length = 0.6
	floor_max_angle = deg_to_rad(55.0)
	d = V.stat(k)
	var half: Vector2 = d["half"]
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(half.x * 2.0, float(d["tall"]) * 0.6, half.y * 1.7)
	cs.shape = sh
	cs.position.y = float(d["tall"]) * 0.3 + 0.42
	add_child(cs)
	var foot := CollisionShape3D.new()       # a small round foot, so it rests on the ground
	var fs := SphereShape3D.new()
	fs.radius = 0.3
	foot.shape = fs
	foot.position.y = 0.3
	add_child(foot)
	for s: float in ([-1.0, 1.0] if k == "buggy" else [0.0]):
		var l := SpotLight3D.new()
		l.position = Vector3(s * half.x * 0.65, 0.95, -half.y - 0.1)
		l.rotation.x = -0.05
		l.light_color = Color(1.0, 0.93, 0.78)
		l.light_energy = 7.0
		l.spot_range = 38.0
		l.spot_angle = 27.0
		l.light_volumetric_fog_energy = 1.6
		l.shadow_enabled = s >= 0.0 and Settings.shadows >= 1
		l.visible = false
		add_child(l)
		_lamps.append(l)


func info() -> Dictionary:
	return game.st["cars"][id]


func fwd() -> Vector3:
	return Vector3(-sin(yaw), 0, -cos(yaw))


func driver() -> int:
	return int(info()["seats"][0])


## Who decides where it goes: the driver's computer, or the host when nobody's driving.
func mine() -> bool:
	var who := driver()
	return who == multiplayer.get_unique_id() or (who == 0 and game.host)


func seat_point(i: int) -> Vector3:
	return global_transform * (V.ALL[kind]["seats"][i][1] as Vector3)


## The nearest bit of bodywork to this point, at door-handle height.
func side_of(from: Vector3) -> Vector3:
	var l := global_transform.affine_inverse() * from
	var h: Vector2 = d["half"]
	return global_transform * Vector3(clampf(l.x, -h.x, h.x), clampf(l.y, 0.6, minf(float(d["tall"]), 1.3)), clampf(l.z, -h.y, h.y * 0.55))


# ---------------------------------------------------------------- driving
func _physics_process(delta: float) -> void:
	if not mine():
		return
	var i := info()
	var driving: bool = driver() != 0 and not game.st["over"]
	var gas := 0.0
	var wheel := 0.0
	var hand := false
	if driving and not game.me.busy:
		gas = Input.get_action_strength("forward") - Input.get_action_strength("back")
		wheel = Input.get_action_strength("left") - Input.get_action_strength("right")
		hand = Input.is_action_pressed("jump")
	_bump_t -= delta
	var top: float = d["speed"]
	if not on_road(global_position):
		top *= d["rough"]
	if absf(gas) < 0.05:
		speed = move_toward(speed, 0.0, delta * (1.2 + absf(speed) * 0.22 + (6.0 if not driving else 0.0)))
	elif gas > 0.0:
		speed += float(d["pull"]) * gas * delta * (2.4 if speed < 0.0 else maxf(0.0, 1.0 - speed / top) * 1.35)
	elif speed > 0.6:
		speed = maxf(0.0, speed - 15.0 * delta)
	else:
		speed = maxf(-top * 0.35, speed - float(d["pull"]) * 0.7 * delta)
	if speed > top:
		speed = move_toward(speed, top, delta * 7.0)
	if hand:
		speed = move_toward(speed, 0.0, delta * 8.0)
	steer = move_toward(steer, wheel, delta * (3.4 if absf(wheel) > 0.05 else 5.5))
	var rate: float = steer * float(d["turn"]) * clampf(absf(speed) / 4.5, 0.0, 1.0) * signf(speed) / (1.0 + absf(speed) * 0.04)
	var dy := rate * delta * (1.55 if hand else 1.0)
	yaw = wrapf(yaw + dy, -PI, PI)
	turned += dy
	rotation.y = yaw
	_rest_t -= delta
	if absf(speed) < 0.02 and vel.length() < 0.05 and is_on_floor() and _rest_t > 0.0:
		vel = Vector3.ZERO
		return
	_rest_t = 0.7                            # (parked: now and then it checks there's still something under it)
	vel = vel.lerp(fwd() * speed, clampf(delta * float(d["grip"]) * (0.2 if hand else 1.0), 0.0, 1.0))
	velocity = Vector3(vel.x, velocity.y - 18.0 * delta if not is_on_floor() else -0.5, vel.z)
	var before := vel
	move_and_slide()
	var real := get_real_velocity()
	real.y = 0.0
	_fast = maxf(_fast - delta * 25.0, before.length())      # how fast it was going a moment ago: stopping can take two frames
	if is_on_wall() and before.length() > 1.5:
		var hit := maxf((before - real).length(), _fast - real.length())
		_fast = real.length()
		vel = real * 0.7
		speed = vel.dot(fwd())
		if hit > 4.5 and _bump_t <= 0.0:
			_bump_t = 0.6
			if driver() == multiplayer.get_unique_id():
				game.do("bump", [id, hit])
				game.me.shake(hit * 0.09)
	var g: float = game.world.ground(global_position.x, global_position.z)
	if global_position.y < g - 1.0:
		global_position.y = g + 0.2
	i["pos"] = global_position
	i["yaw"] = yaw


## The host says something got in the way: lose some speed.
func slow(by: float) -> void:
	speed *= by
	vel *= by


func on_road(p: Vector3) -> bool:
	return game.world.road_gap(Vector2(p.x, p.z)) < 3.0


# ---------------------------------------------------------------- over the network
func to_net(a: PackedFloat32Array) -> void:
	for v: float in [float(id), global_position.x, global_position.y, global_position.z, yaw, speed, steer]:
		a.append(v)


func apply_net(p: Vector3, y: float, s: float, w: float) -> void:
	_net_pos = p
	_net_yaw = y
	_have_net = true
	speed = s
	steer = w
	if global_position.distance_to(p) > 12.0:
		global_position = p
		yaw = y


# ---------------------------------------------------------------- what you see
func _build() -> void:
	model = Models.build(kind)
	add_child(model)
	var n := 0
	while model.has_node("Wheel%d" % n):
		_wheels.append(model.get_node("Wheel%d" % n))
		n += 1


func show_me(delta: float) -> void:
	var i := info()
	if model == null:
		_build()
	if not mine():
		var was := yaw
		if _have_net:
			var ahead := Vector3(-sin(_net_yaw), 0, -cos(_net_yaw)) * speed * 0.07
			global_position = global_position.lerp(_net_pos + ahead, clampf(delta * 11.0, 0.0, 1.0))
			yaw = lerp_angle(yaw, _net_yaw, clampf(delta * 11.0, 0.0, 1.0))
		turned += wrapf(yaw - was, -PI, PI)
		rotation.y = yaw
	# the body leans into it and shakes off the road
	var acc := (speed - _last.x) / maxf(delta, 0.001)
	_last.x = speed
	var bumpy := 0.0 if on_road(global_position) else clampf(absf(speed) / 14.0, 0.0, 1.0)
	_last.y += absf(speed) * delta
	_lean = _lean.lerp(Vector2(clampf(acc * 0.006, -0.07, 0.07), clampf(steer * speed * 0.0065, -0.09, 0.09)), clampf(delta * 5.0, 0.0, 1.0))
	# it lies along the ground it's on, and the bike leans into its turns
	var here := global_position
	_up = _up.lerp(game.world.slope(here.x, here.z), clampf(delta * 8.0, 0.0, 1.0)).normalized()
	var lean := _lean.y * (-4.5 if kind == "bike" else 1.0) + (0.13 if kind == "bike" and driver() == 0 else 0.0)
	var on := Basis(Vector3.UP, yaw).inverse() * Basis(Quaternion(Vector3.UP, _up)) * Basis(Vector3.UP, yaw)
	model.basis = on * Basis.from_euler(Vector3(_lean.x + 0.012 * bumpy * sin(_last.y * 2.1), 0, lean + 0.014 * bumpy * sin(_last.y * 1.7 + 1.0)))
	model.position.y = 0.02 * bumpy * sin(_last.y * 3.1)
	_spin = fmod(_spin - speed * delta / float(d["wheel"]), TAU)
	for w in _wheels.size():
		var turn := steer * 0.5 if w < (2 if kind == "buggy" else 1) else 0.0
		(_wheels[w] as Node3D).basis = Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, _spin)
	# lamps and engine
	for l: SpotLight3D in _lamps:
		l.visible = i["lights"]
	var going := driver() != 0
	if going and not _was_on:
		Sfx.play3d("starter", global_position + Vector3.UP, 0.0, 1.0 if kind == "buggy" else 1.3)
	_was_on = going
	if going and _engine == null:
		_engine = Sfx.engine(d["engine"])
		add_child(_engine)
		(_engine as AudioStreamPlayer3D).position = Vector3(0, 0.8, 0)
		(_engine as AudioStreamPlayer3D).play()
	elif not going and _engine:
		_engine.queue_free()
		_engine = null
	if _engine:
		var r := clampf(absf(speed) / float(d["speed"]), 0.0, 1.0)
		var gear := fmod(r * 3.2, 1.0) * 0.45 + r * 0.5        # it changes up
		Sfx.set_engine(_engine, clampf(gear, 0.04, 1.0) * float(d["pitch"]), clampf(acc * 0.14, 0.1, 1.0))
