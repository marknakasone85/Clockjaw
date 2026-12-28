extends "res://scripts/game/foe.gd"
## A zombie of the dead city. Slow by day, fast at night. It can't climb, and it can't stand fire: once it's alight it burns right up,
## and sets fire to whatever's next to it. It walks on city.grid (no bumping into things: there can be two dozen of them).

enum { CALM, SEEK, SPARE, HUNT, WAIT, ROAST, DOWN, BURN }
const Model := preload("res://scripts/game/beast_model.gd")
const City := preload("res://scripts/game/city.gd")
const LOUD := ["run", "gun", "chop", "fall", "land", "hammer", "harpoon", "horn", "zip", "box", "plane", "boom", "flame"]

var d: Dictionary
var model: Model
var city: City
var life: Node
var goal := Vector2.ZERO
var prey: Node3D = null
var left := 0.0
var hit_t := 0.0
var swing := 0.0
var _swung := false
var _path := PackedVector2Array()
var _path_to := Vector2.INF
var _path_t := 0.0
var _look_t := 0.0
var _seen_t := 0.0
var _voice := 0.0
var _by := 0
var _spread := 0.0
var _flames: CPUParticles3D
var _lag := 0.0
var _burnt := 0.0
var _pace := 1.0


func start(g: Node, id: int, at: Vector3, is_puppet: bool) -> void:
	d = GD.BEASTS["zombie"]
	radius = d["radius"]
	height = d["height"]
	max_hp = d["hp"]
	hp = max_hp
	setup(g, id, "zombie", at, is_puppet)
	collision_layer = 0
	collision_mask = 0
	city = g.world.city
	life = g.life
	goal = City.local(at)
	yaw = randf() * TAU
	_look_t = randf()
	_voice = randf_range(2.0, 14.0)
	_pace = randf_range(0.85, 1.15)
	hit_box(0.36, 1.85)
	model = Model.new()
	model.setup(["zombie", "zombie2", "zombie3"][id % 3], g.world.ground)
	add_child(model)


# ---------------------------------------------------------------- thinking (host)
func think(delta: float) -> void:
	t += delta
	hit_t -= delta
	_path_t -= delta
	if swing > 0.0:
		swing += delta / 0.6
		if swing >= 0.45 and not _swung:
			_swung = true
			for p: Node3D in game.people():
				if flat(p.global_position, global_position) < float(d["reach"]) + 0.45 and p.global_position.y < 1.7:
					game.hurt_person(p, float(d["hit"]) * float(game.diff["hit"]), global_position, d["by"])
					break
		if swing >= 1.0:
			swing = 0.0
	flags = (1 if swing > 0.0 else 0) | (2 if mode == BURN or (mode == DOWN and _burnt > 0.0) else 0)
	match mode:
		DOWN:
			left -= delta
			if left <= 0.0:
				game.remove_foe(self)
			return
		BURN:
			_burn(delta)
			return
	_look_t -= delta
	if _look_t <= 0.0:
		_look_t = 0.35 + randf() * 0.2
		_look()
	var night: bool = game.is_night()
	var here := City.local(global_position)
	_voice -= delta
	if _voice <= 0.0:
		_voice = randf_range(5.0, 16.0) if mode == CALM else randf_range(2.0, 6.0)
		game.sound(["growl", "snarl", "whisper"].pick_random() if mode != HUNT else ["snarl", "wail", "shriek"].pick_random() if night else "growl", global_position + Vector3(0, 1.5, 0), -5.0, randf_range(0.55, 0.85))
	match mode:
		CALM:
			left -= delta
			if left > 0.0:
				speed_now = 0.0
			elif _go(goal, float(d["walk"]) * (1.7 if night else 1.0) * _pace, delta) < 1.0:
				left = randf_range(1.0, 7.0)
				goal = Vector2(city.nearest_free(here + Vector2.from_angle(randf() * TAU) * randf_range(4.0, 20.0)))
		SEEK, WAIT:
			left -= delta
			if _go(goal, float(d["run"]) * (2.6 if night else 0.85) * _pace, delta) < (1.4 if mode == SEEK else 3.2):
				speed_now = 0.0
				if mode == WAIT:                      # right under them, looking up
					face(Vector3(goal.x - here.x, 0, goal.y - here.y), delta, 3.0)
			if left <= 0.0:
				_be(CALM)
		HUNT:
			if not is_instance_valid(prey) or not prey in game.people():
				_be(CALM)
				return
			var to := City.local(prey.global_position)
			var far := here.distance_to(to)
			if far < d["reach"]:
				speed_now = 0.0
				face(prey.global_position - global_position, delta, 8.0)
				if hit_t <= 0.0 and swing <= 0.0:
					swing = 0.001
					_swung = false
					hit_t = d["every"]
			else:
				_go(to, float(d["run"]) * (3.55 if night else 1.0) * _pace * float(game.diff["crawl"]), delta)


func _be(m: int, time := 0.0) -> void:
	if m == HUNT and mode != HUNT:
		game.met("zombie")
	mode = m
	left = time


## Who can it see (or smell, right next to it)?
func _look() -> void:
	var night: bool = game.is_night()
	var far := 25.0 if night else 14.0
	var best: Node3D = null
	var above: Node3D = null
	var least := far
	var here := City.local(global_position)
	for p: Node3D in game.people():
		if not City.here(p.global_position):
			continue
		var q := City.local(p.global_position)
		var dist := here.distance_to(q)
		if City.high_up(p.global_position):
			if dist < 17.0 and (mode == HUNT or mode == WAIT):          # it knows you're up there
				above = p
			continue
		var quiet: bool = p.crouched or (p.id != game.me.id and p._flags & 1 != 0)
		var ahead := Vector2(-sin(yaw), -cos(yaw)).dot((q - here).normalized()) > 0.1
		if dist < least * (0.5 if quiet else 1.0) and (ahead or dist < (2.2 if quiet else 6.0) or mode == HUNT) and city.clear(here, q):
			least = dist
			best = p
	if best:
		prey = best
		_seen_t = 5.0
		if mode != HUNT:
			_be(HUNT)
	elif mode == HUNT:
		_seen_t -= 0.45
		if above:
			goal = Vector2(city.nearest_free(City.local(above.global_position)))
			_be(WAIT, randf_range(9.0, 20.0))
		elif _seen_t <= 0.0:
			goal = City.local(prey.global_position) if is_instance_valid(prey) else here
			_be(SEEK, 8.0)
	elif mode == WAIT and above:
		left = maxf(left, 4.0)


## Towards here, round the houses. Returns how far it still is.
func _go(to: Vector2, speed: float, delta: float) -> float:
	var here := City.local(global_position)
	var far := here.distance_to(to)
	if far < 0.3:
		speed_now = 0.0
		return far
	var next := to
	if not (far < 26.0 and city.clear(here, to, false, true)):
		if (_path.is_empty() or to.distance_to(_path_to) > 3.0 or _path_t <= 0.0) and life.may_think():
			_path = city.way(here, to)
			_path_to = to
			_path_t = randf_range(2.0, 4.0)
		while not _path.is_empty() and here.distance_to(_path[0]) < 0.6:
			_path.remove_at(0)
		if _path.is_empty():
			speed_now = 0.0
			return 0.0 if _path_to.distance_to(to) < 0.1 else far
		next = _path[0]
	else:
		_path = PackedVector2Array()
	var dir := (next - here).normalized()
	var straight := dir                           # (this way's been looked at: always free, unless it's been pushed far off it)
	for uid: int in game.foes:                    # not all in one heap
		var f: Node3D = game.foes[uid]
		if f != self and f.kind == "zombie" and f.mode != DOWN:
			var o := here - City.local(f.global_position)
			if o.length() < 0.95 and o.length() > 0.001:
				dir += o.normalized() * (0.95 - o.length()) * 1.6
	var hot: Vector2 = life.fire_near(here)
	if hot != Vector2.INF:                        # fire! It keeps well away
		dir = dir * 0.2 + (here - hot).normalized() * 1.4
	dir = dir.normalized()
	var move := dir * speed * delta
	var p := here + move
	if not city.open_at(p):
		if hot == Vector2.INF and (_path.is_empty() or here.distance_to(next) < 2.2):
			p = here + straight * speed * delta
		elif city.open_at(here + Vector2(move.x, 0)):
			p = here + Vector2(move.x, 0)
		elif city.open_at(here + Vector2(0, move.y)):
			p = here + Vector2(0, move.y)
		elif city.open_at(here):
			p = here
			_path_t = 0.0
		else:
			p = here.move_toward(Vector2(city.nearest_free(here)), speed * delta * 1.5)
	global_position = City.world(p)
	speed_now = speed
	face(Vector3(dir.x, 0, dir.y), delta, 5.0)
	return far


# ---------------------------------------------------------------- noise, bullets, fire
func hear(at: Vector3, what: String, _who: int) -> void:
	if not mode in [CALM, SEEK, WAIT] or not what in LOUD or not City.here(at):
		return
	goal = Vector2(city.nearest_free(City.local(at) + Vector2(randf_range(-2, 2), randf_range(-2, 2))))
	_be(SEEK, 16.0)


func is_head(end: Vector3) -> bool:
	return end.y > global_position.y + 1.42


func take_hit(dmg: float, from: Vector3, by: int, head := false) -> void:
	if mode in [DOWN, BURN]:
		return
	hp -= dmg * (2.6 if head else 1.0)
	game.sound("squelch", global_position + Vector3(0, 1.3, 0), 0.0, randf_range(0.8, 1.1))
	if hp <= 0.0:
		_die(by)
	elif mode != HUNT:
		goal = City.local(from) if City.here(from) else goal
		_be(SEEK, 12.0)


func _die(by: int) -> void:
	mode = DOWN
	left = 5.0
	(get_node("Hit") as Area3D).collision_layer = 0
	game.sound("deathcry", global_position + Vector3(0, 1.0, 0), -4.0, 0.7)
	life.zombie_down(self, by)


## Alight! There's no stopping it now.
func burn(by: int) -> void:
	if mode in [DOWN, BURN]:
		return
	_by = by
	_be(BURN, randf_range(2.0, 3.0))
	goal = City.local(global_position) + Vector2.from_angle(randf() * TAU) * 9.0
	game.sound("shriek", global_position + Vector3(0, 1.5, 0), -3.0, randf_range(0.6, 0.8))


func _burn(delta: float) -> void:
	left -= delta
	_burnt = 1.0
	_spread -= delta
	_go(goal, 2.6, delta)
	if _spread <= 0.0:
		_spread = 0.35
		for f: Node3D in game.foes.values():
			if f != self and f.kind == "zombie" and flat(f.global_position, global_position) < 1.9 and randf() < 0.55:
				f.burn(_by)
	if left <= 0.0:
		_die(_by)


# ---------------------------------------------------------------- what you see
func show_me(delta: float) -> void:
	if puppet:
		glide(delta)
	var eye: Vector3 = game.me.cam.global_position if game.me else global_position
	var far := eye.distance_to(global_position)
	visible = far < 150.0 and not (game.death != null and self in game.death._hidden)          # (not in the picture of how you died)
	if not visible:
		return
	_lag += delta
	if far > 42.0 and _lag < (0.05 if far < 80.0 else 0.1):          # (far off, it moves a few times less often)
		return
	model.show_at(global_position, yaw, {"speed": speed_now, "run": mode in [HUNT, BURN], "swing": flags & 1 != 0, "down": mode == DOWN}, _lag)
	_lag = 0.0
	if flags & 2 != 0:
		if _flames == null:
			_flames = game.fx.flames(1.0)
			_flames.position.y = 0.9
			add_child(_flames)
		_burnt = minf(1.0, _burnt + delta * 0.8)
		var melt := clampf((5.0 - left) / 4.0, 0.0, 1.0) if mode == DOWN and not puppet else (minf(1.0, _spread) if mode == DOWN else 0.0)
		if puppet and mode == DOWN:
			_spread += delta * 0.25
		_flames.emitting = melt < 0.6
		for c in model.get_children():
			if c is MeshInstance3D:
				(c as MeshInstance3D).set_instance_shader_parameter("burnt", _burnt)
				(c as MeshInstance3D).set_instance_shader_parameter("melt", melt)
