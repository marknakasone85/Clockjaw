extends "res://scripts/game/foe.gd"
## What lives in the caves: hanger (walks on the roof, hates light), miner (his lamp looks for you), stoneman (a rock, until you hit
## him), bats (asleep, until it's too loud) and lurker (in the lake, feels you rowing). One function each. The Iron Digger is borer.gd.
## They walk on caves.grid. cave_life.gd says when there are any, and gets rid of them when nobody's down there.

enum { REST, WALK, SEEK, HUNT, WIND, STRIKE, BACK, DOWN }
const Model := preload("res://scripts/game/deep_model.gd")
const Caves := preload("res://scripts/game/caves.gd")
const LOUD := ["run", "gun", "chop", "land", "hammer", "harpoon", "box", "boom", "flame", "mine", "cart"]

var d: Dictionary
var model: Model
var caves: Caves
var deep: Node
var cave := 0
var home := Vector2.ZERO
var goal := Vector2.ZERO
var prey: Node3D = null
var left := 0.0
var hit_t := 0.0
var swing := 0.0
var ore := -1                     # a stone man: which rock he was
var stir := 0.0                   # the bats: how restless they are (1 = awake)
var _swung := false
var _path := PackedVector2Array()
var _path_to := Vector2.INF
var _path_t := 0.0
var _look_t := 0.0
var _seen_t := 0.0
var _voice := 0.0
var _lit := false
var _fed_up := 0                  # how often the crawler's been lit up lately: three times, and it leaves you alone for a while
var _calm := 0.0
var _was := -1
var _in := 0.0                    # seconds in this mode (on this computer)
var _lag := 0.0


func start(g: Node, id: int, at: Vector3, is_puppet: bool, k := "miner") -> void:
	d = GD.BEASTS[k]
	radius = d["radius"]
	height = d["height"]
	max_hp = d["hp"]
	hp = max_hp
	setup(g, id, k, at, is_puppet)
	collision_layer = 0
	collision_mask = 0
	caves = g.world.caves
	deep = g.deep
	cave = maxi(0, caves.cave_at(at))
	home = Caves.local(at)
	goal = home
	yaw = randf() * TAU
	_look_t = randf() * 0.3
	_voice = randf_range(2.0, 9.0)
	match k:
		"hanger":
			hit_box(0.55, 1.5).position.y = -0.75
		"miner": hit_box(0.42, 1.95)
		"stoneman": hit_box(0.75, 2.3)
		"bats": hit_box(1.1, 2.2).position.y = 0.0
		"lurker": hit_box(0.8, 2.6)
	model = Model.new()
	model.roof = func(x: float, z: float) -> float: return caves.ceiling_at(Vector2(x - Caves.ORIGIN.x, z - Caves.ORIGIN.z))
	model.setup(k, g.world.ground)
	add_child(model)
	if k == "stoneman":
		mode = WIND
		left = 1.7


## Is it after somebody right now? (For the screen.)
func after() -> bool:
	return mode in [HUNT, WIND, STRIKE] and not (kind == "lurker" and mode == HUNT and left > 0.0)


# ---------------------------------------------------------------- thinking (host)
func think(delta: float) -> void:
	t += delta
	hit_t -= delta
	_path_t -= delta
	_voice -= delta
	_look_t -= delta
	if swing > 0.0:
		swing += delta / 0.6
		if swing >= 0.45 and not _swung:
			_swung = true
			_blow()
		if swing >= 1.0:
			swing = 0.0
	if mode == DOWN:
		left -= delta
		if left <= 0.0:
			game.remove_foe(self)
		return
	call("_" + kind, delta)
	flags = (1 if swing > 0.0 else 0) | (2 if mode == WIND else 0) | (4 if kind == "miner" and mode in [REST, SEEK] and speed_now < 0.2 else 0) | (8 if _lit else 0) | (int(clampf(stir, 0.0, 1.0) * 15.0) << 4)


func _be(m: int, time := 0.0) -> void:
	if m in [HUNT, WIND] and not mode in [HUNT, WIND, STRIKE] and game.st != null:
		game.met(kind)
	mode = m
	left = time


## What it hits when it swings.
func _blow() -> void:
	for p: Node3D in game.people():
		if flat(p.global_position, global_position) < float(d["reach"]) + 0.4 and absf(p.global_position.y - global_position.y) < 2.6:
			game.hurt_person(p, float(d["hit"]) * float(game.diff["hit"]), global_position, d["by"])
			if kind == "stoneman":
				var way: Vector3 = (p.global_position - global_position) * Vector3(1, 0, 1)
				game.tell("shove", [way.normalized() * 7.0 + Vector3(0, 3.0, 0)], p.id)
			break
	if kind == "stoneman":
		game.sound("stone_step", global_position, 6.0, 0.7)


## Everybody who's in this cave, and on their feet.
func _people() -> Array:
	return game.people().filter(func(p: Node3D) -> bool: return caves.cave_at(p.global_position) == cave)


## Is somebody shining a light on it (or a flare)?
func _in_light(up := 0.0) -> bool:
	var at := global_position + Vector3(0, up, 0)
	if game.flare_lit(at):
		return true
	for p: Node3D in _people():
		if not p.torch_on():
			continue
		var to: Vector3 = at - (p.global_position + Vector3(0, 1.5, 0))
		if to.length() < 21.0 and to.normalized().dot(p.aim_dir()) > (0.9 if to.length() > 3.0 else 0.8) and caves.sees(Caves.local(p.global_position), Caves.local(at)):
			return true
	return false


## Towards here along the tunnels. Returns how far it still is.
func _go(to: Vector2, speed: float, delta: float, high := false) -> float:
	var here := Caves.local(global_position)
	var far := here.distance_to(to)
	if far < 0.35:
		speed_now = 0.0
		return far
	var next := to
	if not (far < 22.0 and caves.clear(here, to)):
		if (_path.is_empty() or to.distance_to(_path_to) > 2.5 or _path_t <= 0.0) and deep.may_think():
			_path = caves.way(here, to)
			_path_to = to
			_path_t = randf_range(1.5, 3.0)
		while not _path.is_empty() and here.distance_to(_path[0]) < 0.6:
			_path.remove_at(0)
		if _path.is_empty():
			speed_now = 0.0
			return 0.0 if _path_to.distance_to(to) < 0.1 else far
		next = _path[0]
	else:
		_path = PackedVector2Array()
	var dir := (next - here).normalized()
	var p := here + dir * minf(speed * delta, here.distance_to(next))
	if not caves.open_at(p) and not caves.open_at(here):
		p = here.move_toward(Vector2(caves.nearest_free(here)), speed * delta * 1.5)
	_stand(p, high)
	speed_now = speed
	face(Vector3(dir.x, 0, dir.y), delta, 5.0)
	return far


func _stand(p: Vector2, high := false) -> void:
	global_position = caves.world(p)
	if high:
		global_position.y = caves.ceiling_at(p) - 0.02


func _somewhere(r0: float, r1: float) -> Vector2:
	for i in 12:
		var q := home + Vector2.from_angle(randf() * TAU) * randf_range(r0, r1)
		if caves.open_at(q):
			return q
	return home


# ---------------------------------------------------------------- the ceiling crawler
func _hanger(delta: float) -> void:
	var here := Caves.local(global_position)
	if _look_t <= 0.0:
		_look_t = 0.15
		_lit = _in_light(-0.6)
		var best := 24.0 if mode == REST else 34.0
		prey = null
		for p: Node3D in _people():
			var far := here.distance_to(Caves.local(p.global_position))
			if far < best and (mode != REST or far < 9.0 or caves.sees(here, Caves.local(p.global_position))):
				best = far
				prey = p
	if _voice <= 0.0:
		_voice = randf_range(3.0, 8.0) if mode == REST else randf_range(1.2, 3.0)
		game.sound("clicks", global_position - Vector3(0, 0.6, 0), -8.0 if mode == REST else -1.0, randf_range(0.8, 1.25))
	if _lit and (mode in [HUNT, WIND] or mode == REST and _calm <= 0.0):
		game.met("hanger")
		game.sound("shriek", global_position, -4.0, 1.5)
		_be(BACK, randf_range(4.0, 7.0))
		_fed_up += 1
		if _fed_up >= 3:
			_fed_up = 0
			_calm = randf_range(35.0, 60.0)
		if prey:
			var from := Caves.local(prey.global_position)
			goal = Vector2(caves.nearest_free(here + (here - from).normalized().rotated(randf_range(-0.7, 0.7)) * 13.0))
	match mode:
		REST:
			speed_now = 0.0
			_calm -= delta
			if prey and _calm <= 0.0:
				_be(HUNT)
		HUNT:
			if prey == null:
				_be(REST)
				return
			var to := Caves.local(prey.global_position)
			if _go(to, float(d["run"]) * (1.25 if game.is_night() else 1.0) * float(game.diff["crawl"]), delta, true) < 0.9 and hit_t <= 0.0 and not deep.riding(prey):
				_be(WIND, 1.25)
				game.sound("clicks", global_position - Vector3(0, 0.8, 0), 5.0, 0.6)
				game.tell("above", [], prey.id)
		WIND:                                        # right over your head: it's coming down
			left -= delta
			speed_now = 0.0
			if prey:
				var to := Caves.local(prey.global_position)
				if here.distance_to(to) > 0.3 and caves.inside(to) > 0.4:
					_stand(here.move_toward(to, delta * 1.9), true)
			if left <= 0.0:
				_be(STRIKE, 0.75)
				_swung = false
				game.sound("snarl", global_position - Vector3(0, 1.4, 0), 3.0, 1.3)
		STRIKE:
			left -= delta
			if left < 0.5 and not _swung:
				_swung = true
				for p: Node3D in _people():
					if flat(p.global_position, global_position) < float(d["reach"]) and not (p.crouched and flat(p.global_position, global_position) > 0.8):
						game.hurt_person(p, float(d["hit"]) * float(game.diff["hit"]), global_position, d["by"])
						break
			if left <= 0.0:
				hit_t = d["every"]
				_be(BACK, randf_range(2.0, 3.5))
				goal = _somewhere(4.0, 12.0)
		BACK:
			left -= delta
			_go(goal, 6.2, delta, true)
			if left <= 0.0:
				_be(HUNT if prey and _calm <= 0.0 else REST)


# ---------------------------------------------------------------- the lost miner
func _miner(delta: float) -> void:
	var here := Caves.local(global_position)
	if _look_t <= 0.0:
		_look_t = 0.2
		var best := 26.0
		var saw: Node3D = null
		var ahead := Vector2(-sin(yaw), -cos(yaw))
		for p: Node3D in _people():
			var q := Caves.local(p.global_position)
			var far := here.distance_to(q)
			var in_beam := far < 26.0 and ahead.dot((q - here).normalized()) > (0.9 if mode != HUNT else 0.6)
			if far < best and (in_beam or far < 2.6) and absf(p.global_position.y - global_position.y) < 5.0 and caves.sees(here, q):
				best = far
				saw = p
		if saw:
			prey = saw
			_seen_t = 3.6
			goal = Caves.local(saw.global_position)
			if not mode in [HUNT, WIND]:
				_be(WIND, 0.7)                        # his light stops on you
				game.sound("wail", global_position + Vector3(0, 1.7, 0), 2.0, 0.55)
		elif mode == HUNT:
			_seen_t -= 0.2
			if _seen_t <= 0.0:
				_be(SEEK, 9.0)
	if _voice <= 0.0:
		_voice = randf_range(5.0, 11.0) if mode != HUNT else randf_range(1.6, 3.0)
		game.sound("mine_hit" if mode in [WALK, REST] and randf() < 0.5 else "whisper", global_position + Vector3(0, 1.2, 0), -6.0, randf_range(0.6, 0.8))
	match mode:
		REST:                                        # he stands and looks about: his light goes from side to side
			left -= delta
			speed_now = 0.0
			yaw += sin(t * 0.7) * delta * 0.55
			if left <= 0.0:
				_be(WALK)
				var spots: Array = caves.caves[cave]["spots"].filter(func(s: Vector2) -> bool: return s.distance_to(home) < 40.0)
				goal = Vector2(caves.nearest_free((spots.pick_random() as Vector2) + Vector2(randf_range(-3, 3), randf_range(-3, 3)))) if not spots.is_empty() else _somewhere(5.0, 16.0)
		WALK:
			if _go(goal, d["walk"], delta) < 1.2:
				_be(REST, randf_range(3.0, 7.0))
		SEEK:
			left -= delta
			if _go(goal, 3.0, delta) < 1.2:
				speed_now = 0.0
				yaw += delta * 1.5 * sin(t * 0.9)
			if left <= 0.0:
				_be(REST, 2.0)
		WIND:
			left -= delta
			speed_now = 0.0
			if prey:
				face(prey.global_position - global_position, delta, 6.0)
			if left <= 0.0:
				_be(HUNT)
		HUNT:
			if not is_instance_valid(prey) or not prey in game.people():
				_be(SEEK, 5.0)
				return
			var far := here.distance_to(Caves.local(prey.global_position))
			if far < float(d["reach"]):
				speed_now = 0.0
				face(prey.global_position - global_position, delta, 8.0)
				if hit_t <= 0.0 and swing <= 0.0:
					swing = 0.001
					_swung = false
					hit_t = d["every"]
			elif _go(goal if _seen_t < 3.2 else Caves.local(prey.global_position), float(d["run"]) * float(game.diff["crawl"]), delta) < 1.0 and _seen_t < 3.0:
				_seen_t = minf(_seen_t, 0.4)


# ---------------------------------------------------------------- the stone man
func _stoneman(delta: float) -> void:
	var here := Caves.local(global_position)
	if _look_t <= 0.0:
		_look_t = 0.25
		var best := 17.0
		var was := prey
		prey = null
		for p: Node3D in _people():
			var far := here.distance_to(Caves.local(p.global_position))
			if far < best and (far < 5.0 or p == was or caves.sees(here, Caves.local(p.global_position))):
				best = far
				prey = p
		_seen_t = 12.0 if prey else _seen_t - 0.25
	match mode:
		WIND:                                        # getting up
			left -= delta
			speed_now = 0.0
			if prey:
				face(prey.global_position - global_position, delta, 2.0)
			if left <= 0.0:
				_be(HUNT)
				_seen_t = 12.0
				game.sound("roar", global_position + Vector3(0, 1.5, 0), 0.0, 0.5)
		HUNT:
			if _seen_t <= 0.0:                        # nobody here any more: he sits down, and he's a rock again
				_be(BACK, 40.0)
				return
			if prey == null:
				speed_now = 0.0
				return
			var far := here.distance_to(Caves.local(prey.global_position))
			if far < float(d["reach"]) - 0.3 or swing > 0.0:
				speed_now = 0.0
				face(prey.global_position - global_position, delta, 3.0)
				if hit_t <= 0.0 and swing <= 0.0:
					swing = 0.001
					_swung = false
					hit_t = d["every"]
			else:
				_go(Caves.local(prey.global_position), float(d["run"]) * float(game.diff["crawl"]), delta)
		BACK:                                        # home, and he sits down
			left -= delta
			if prey and here.distance_to(Caves.local(prey.global_position)) < 7.0 and left > 2.0:
				_be(HUNT)
			elif left > 2.0:
				if _go(home, d["walk"], delta) < 1.0:
					left = 2.0
			else:
				speed_now = 0.0
				if left <= 0.0:
					deep.sat_down(self)
					game.remove_foe(self)


# ---------------------------------------------------------------- bats
func _bats(delta: float) -> void:
	var here := Caves.local(global_position)
	match mode:
		REST:
			speed_now = 0.0
			stir = maxf(0.0, stir - delta * 0.035)
			if _look_t <= 0.0:                        # somebody running right underneath
				_look_t = 0.3
				for p: Node3D in _people():
					if here.distance_to(Caves.local(p.global_position)) < 5.0 and p.feet() == "run":
						stir += 0.07
			if _voice <= 0.0:
				_voice = randf_range(2.0, 5.0) * (1.2 - stir)
				game.sound("bat_squeak", global_position - Vector3(0, 0.5, 0), -10.0 + 9.0 * stir, randf_range(0.9, 1.2))
			if stir >= 1.0:
				_be(HUNT, 14.0)
				game.sound("bat_swarm", global_position - Vector3(0, 1.0, 0), 5.0)
		HUNT:
			left -= delta
			stir = 1.0
			var best := 999.0
			prey = null
			for p: Node3D in _people():
				var far := here.distance_to(Caves.local(p.global_position))
				if far < best:
					best = far
					prey = p
			if prey == null or left <= 0.0 or game.flare_lit(global_position):
				_be(BACK)
				game.tell("book", ["escape", "bats"])
				return
			var to := prey.global_position + Vector3(0, 1.6, 0)
			var quiet: bool = prey.moving.length() < 0.3
			global_position = global_position.move_toward(to, float(d["run"]) * (0.45 if quiet else 1.0) * delta)
			speed_now = 5.0
			if quiet:                                 # (keep still, and they lose interest)
				left -= delta * 0.8
			if _voice <= 0.0:
				_voice = 1.7
				game.sound("bat_swarm", global_position, 0.0, randf_range(0.9, 1.1))
			if hit_t <= 0.0 and global_position.distance_to(to) < float(d["reach"]):
				hit_t = d["every"]
				game.hurt_person(prey, float(d["hit"]) * float(game.diff["hit"]), global_position, d["by"])
		BACK:
			stir = maxf(0.0, stir - delta * 0.3)
			var up := caves.world(home)
			up.y = caves.ceiling_at(home)
			global_position = global_position.move_toward(up, delta * 6.0)
			if global_position.distance_to(up) < 0.1 and stir <= 0.0:
				_be(REST)


# ---------------------------------------------------------------- what swims in the lake
## It feels the water move. Row fast (or swim) and it comes; keep still and it goes right by, underneath you.
func _lurker(delta: float) -> void:
	var here := Vector2(global_position.x - Caves.ORIGIN.x, global_position.z - Caves.ORIGIN.z)
	if _look_t <= 0.0:
		_look_t = 0.2
		prey = null
		var best := 46.0
		for p: Node3D in _people():
			if deep.on_lake(p) and here.distance_to(Caves.local(p.global_position)) < best:
				best = here.distance_to(Caves.local(p.global_position))
				prey = p
	var splash: float = Vector2(prey.moving.x, prey.moving.z).length() if prey else 0.0
	if prey and not deep.riding(prey):               # swimming: that's much worse
		splash = splash * 2.0 + 0.8
	var loud := splash > float(GD.BOAT["calm"])
	stir = clampf(stir + (delta * 0.5 * clampf(splash / 2.5, 0.6, 2.0) if loud else -delta * 0.3), 0.0, 1.0)
	var deepness := -3.6
	match mode:
		REST:
			var a := t * 0.16
			var round_ := Caves.local(caves.island) + Vector2(cos(a) * 15.0, sin(a) * 13.0)
			_swim(round_, 1.8, delta)
			if prey and stir > 0.3:
				_be(HUNT, 1.0)
				game.sound("lake_moan", global_position, 2.0)
				game.tell("ripple", [], prey.id)
		HUNT:                                        # coming to have a look. left: how long before it could strike
			left -= delta
			if prey == null or stir <= 0.02:
				_be(BACK, 5.0)
				game.sound("lake_moan", global_position, -4.0, 0.8)
				return
			var to := Caves.local(prey.global_position)
			var far := here.distance_to(to)
			_swim(to + Vector2(cos(t * 0.9), sin(t * 0.9)) * (3.4 if stir < 0.7 else 0.6), 9.0 if far > 8.0 else 3.6, delta)
			deepness = -2.9 if far > 9.0 else lerpf(-2.4, -1.0, stir)
			if far < 5.5 and stir > 0.88 and left <= 0.0 and hit_t <= 0.0:
				_be(WIND, 1.1)
				goal = to
				game.sound("lake_moan", global_position, 6.0, 1.5)
		WIND:                                        # straight up from below
			left -= delta
			_swim(Caves.local(prey.global_position) if prey else goal, 4.0, delta)
			deepness = lerpf(-0.6, -3.2, clampf(left / 1.1, 0.0, 1.0))
			if left <= 0.0:
				_be(STRIKE, 0.9)
				hit_t = d["every"]
				game.tell("splash", [Vector3(global_position.x, Caves.WATER, global_position.z), 1.0])
				for p: Node3D in _people():
					if deep.on_lake(p) and flat(p.global_position, global_position) < float(d["reach"]):
						game.hurt_person(p, float(d["hit"]) * float(game.diff["hit"]), global_position, d["by"])
						game.tell("overboard", [], p.id)
		STRIKE:
			left -= delta
			deepness = 0.9 * sin(clampf(1.0 - left / 0.9, 0.0, 1.0) * PI) - 0.4
			if left <= 0.0:
				stir = 0.0
				_be(BACK, 11.0)
		BACK:
			left -= delta
			_swim(Caves.local(caves.island) + (here - Caves.local(caves.island)).normalized().rotated(0.5) * 19.0, 4.5, delta)
			if left <= 0.0:
				_be(REST)
	var y := maxf(Caves.WATER + deepness, caves.floor_at(here) + 0.5)
	global_position.y = move_toward(global_position.y, y, delta * (9.0 if mode in [WIND, STRIKE] else 1.6))


func _swim(to: Vector2, speed: float, delta: float) -> void:
	var here := Vector2(global_position.x - Caves.ORIGIN.x, global_position.z - Caves.ORIGIN.z)
	var dir := to - here
	if dir.length() < 0.3:
		speed_now = 0.0
		return
	dir = dir.normalized()
	for k: float in [0.0, 0.6, -0.6, 1.3, -1.3, 2.2, -2.2, PI]:          # round the island, and away from the shore
		var q := here + dir.rotated(k) * 1.6
		if caves.wet(q) and caves.floor_at(q) < Caves.WATER - 1.1 or k == PI:
			dir = dir.rotated(k)
			break
	face(Vector3(dir.x, 0, dir.y), delta, 2.2)
	var move := Vector2(-sin(yaw), -cos(yaw)) * speed * delta
	if caves.wet(here + move * 3.0) or not caves.wet(here):
		here += move
	else:
		here += dir * speed * delta
	global_position.x = here.x + Caves.ORIGIN.x
	global_position.z = here.y + Caves.ORIGIN.z
	speed_now = speed


# ---------------------------------------------------------------- noise, bullets, fire
func hear(at: Vector3, what: String, _who: int) -> void:
	if not what in LOUD or caves.cave_at(at) != cave:
		return
	match kind:
		"bats":
			if mode == REST:
				stir += {"gun": 0.9, "boom": 1.0, "mine": 0.13, "land": 0.08, "box": 0.35, "flame": 0.2, "cart": 0.12, "chop": 0.2}.get(what, 0.02) * (1.3 if flat(at, global_position) < 12.0 else 0.7)
		"miner":
			if mode in [REST, WALK, SEEK]:
				goal = Vector2(caves.nearest_free(Caves.local(at)))
				_be(SEEK, 14.0)
		"hanger":
			if mode == REST and _calm <= 0.0 and flat(at, global_position) < 26.0:
				_be(HUNT)
				_look_t = 0.0
				goal = Caves.local(at)


func is_head(end: Vector3) -> bool:
	return kind == "miner" and end.y > global_position.y + 1.5


func take_hit(dmg: float, from: Vector3, by: int, head := false) -> void:
	if mode == DOWN:
		return
	match kind:
		"bats":                                       # (you can't hit forty bats, but they don't like it)
			if mode == HUNT:
				left -= dmg * 0.09
			else:
				stir = 1.0
			return
		"stoneman":
			dmg *= 0.28
			game.sound("ricochet", global_position + Vector3(0, 1.2, 0), -2.0, 0.6)
		_:
			game.sound("squelch", global_position, 0.0, randf_range(0.8, 1.1))
	_hurt(dmg * (2.2 if head else 1.0), from, by)


## The pickaxe: what stone men are afraid of.
func struck(dmg: float, from: Vector3, by: int) -> void:
	if mode == DOWN:
		return
	if kind == "stoneman":
		game.sound("ore_break", global_position + Vector3(0, 1.0, 0), 2.0, 0.8)
		_hurt(dmg * float(GD.PICK["rock"]), from, by)
	else:
		take_hit(dmg, from, by)


func burn(by: int) -> void:
	if kind == "bats":
		if mode == HUNT:
			_be(BACK)
	elif kind != "stoneman":
		take_hit(9.0, global_position, by)
		if kind == "hanger" and mode in [HUNT, WIND]:
			_be(BACK, 3.0)


func _hurt(dmg: float, from: Vector3, by: int) -> void:
	hp -= dmg
	if hp <= 0.0:
		mode = DOWN
		left = 9.0
		swing = 0.0
		speed_now = 0.0
		(get_node("Hit") as Area3D).collision_layer = 0
		game.sound("deathcry" if kind != "stoneman" else "rockfall", global_position, 0.0, 0.7)
		deep.beaten(self, by)
		return
	if kind == "hanger" and mode in [WIND, HUNT, REST] and randf() < 0.6:
		_be(BACK, 2.4)
		goal = _somewhere(6.0, 14.0)
	elif kind == "miner" and not mode in [HUNT, WIND]:
		goal = Vector2(caves.nearest_free(Caves.local(from)))
		_be(SEEK, 10.0)
	elif kind == "lurker" and mode in [HUNT, WIND] and dmg > 12.0:
		stir = maxf(0.0, stir - 0.3)
		if hp < max_hp * 0.5 or randf() < 0.3:
			_be(BACK, 12.0)


# ---------------------------------------------------------------- what you see
func show_me(delta: float) -> void:
	if puppet:
		glide(delta)
	if mode != _was:
		_was = mode
		_in = 0.0
	_in += delta
	var eye: Vector3 = game.me.cam.global_position if game.me else global_position
	var far := eye.distance_to(global_position)
	visible = far < 90.0 and not (game.death != null and self in game.death._hidden)
	model.visible = visible
	if not visible:
		return
	_lag += delta
	if far > 45.0 and _lag < 0.06:
		return
	var st := {"speed": speed_now, "run": mode == HUNT or mode == STRIKE, "swing": flags & 1 != 0, "wind": mode == WIND, "down": mode == DOWN, "look": flags & 4 != 0, "angry": flags & 8 != 0}
	match kind:
		"hanger":
			var room := maxf(0.0, caves._of(caves._h, Caves.local(global_position)) - 2.4)
			st["run"] = false
			st["drop"] = 0.0
			if mode == WIND:
				st["drop"] = minf(room, 0.9) * smoothstep(0.0, 1.0, _in)
			elif mode == STRIKE:
				st["drop"] = lerpf(minf(room, 0.9), room, smoothstep(0.0, 0.2, _in)) * (1.0 - 0.5 * smoothstep(0.5, 0.75, _in))
			elif mode == BACK:
				st["drop"] = minf(room, 1.4) * (1.0 - smoothstep(0.0, 0.5, _in)) if _in < 0.5 and model._high_up > 0.05 else 0.0
			if game.me and far < 26.0:
				st["look_at"] = eye
		"stoneman":
			st["wind"] = flags & 1 == 0 and mode == HUNT and far < 4.0
			st["rise"] = smoothstep(0.0, 1.6, _in) if mode == WIND else (clampf(left * 0.55, 0.0, 1.0) if mode == BACK and not puppet else (0.3 if mode == BACK and speed_now < 0.3 else 1.0))
		"bats":
			st["run"] = mode == HUNT or (mode == BACK and global_position.distance_to(_perch()) > 1.0)
			st["stir"] = float(flags >> 4) / 15.0
			if not st["run"]:
				_lag = minf(_lag, 0.05)
		"lurker":
			st["gape"] = 1.0 if mode == STRIKE else (0.5 if mode == WIND else 0.1)
			st["pitch"] = 0.8 * sin(clampf(_in / 0.9, 0.0, 1.0) * PI + 0.6) if mode == STRIKE else (0.9 * smoothstep(0.3, 1.0, _in) if mode == WIND else 0.0)
	model.show_at(global_position, yaw, st, _lag)
	_lag = 0.0


func _perch() -> Vector3:
	var q := Caves.local(global_position)
	return Vector3(global_position.x, caves.ceiling_at(q), global_position.z)
