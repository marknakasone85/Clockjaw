extends "res://scripts/game/foe.gd"
## The giant zombie. By day he sleeps in the square; at night he walks the streets. You beat him in four steps: a ring of six barrels
## round him while he sleeps (he can't get out of it), all of them blown up at once, shot until he falls, and burnt before he gets up.
## st["city"]["giant"] is how far you've got: 0 nothing yet, 1 blown up (he can be hurt), 2 burnt. Bullets before that just sink in.

enum { SLEEP, WALK, TRAPPED, FIGHT, BLAST, FALLEN, DOWN, BURN, WAKE }
const Model := preload("res://scripts/game/beast_model.gd")
const City := preload("res://scripts/game/city.gd")
const LOUD := ["run", "gun", "chop", "fall", "hammer", "harpoon", "horn", "zip", "box", "boom", "flame"]
const DOWN_FOR := 30.0            # he gets up again after this long, if nobody burns him
const HEAT := 1.3                 # this many seconds of flames set him alight

var d: Dictionary
var model: Model
var city: City
var life: Node
var home := Vector2.ZERO
var goal := Vector2.ZERO
var prey: Node3D = null
var left := 0.0
var hit_t := 0.0
var swing := 0.0
var heat := 0.0
var _swung := false
var _path := PackedVector2Array()
var _path_t := 0.0
var _spit_t := 4.0
var _voice := 2.0
var _called := 4
var _seen_t := 0.0
var _flames: Array = []
var _burnt := 0.0
var _by := 0
var _was := -1
var _bubble := 0.0


func start(g: Node, id: int, at: Vector3, is_puppet: bool) -> void:
	d = GD.BEASTS["giant"]
	radius = d["radius"]
	height = d["height"]
	max_hp = _full(g)
	hp = max_hp * (float(g.st["city"]["hp"]) if int(g.st["city"]["giant"]) == 1 else 1.0)
	setup(g, id, "giant", at, is_puppet)
	collision_layer = 0
	collision_mask = 0
	city = g.world.city
	life = g.life
	home = City.SQUARE
	yaw = PI * 0.75
	hit_box(1.7, 6.6)
	model = Model.new()
	model.setup("giant", g.world.ground)
	model.stepped.connect(func(_i: int, p: Vector3) -> void: game.giant_step(p, 0.7))
	add_child(model)


func hurtable() -> bool:
	return int(game.st["city"]["giant"]) == 1


# ---------------------------------------------------------------- thinking (host)
func think(delta: float) -> void:
	t += delta
	hit_t -= delta
	_path_t -= delta
	_spit_t -= delta
	_voice -= delta
	if swing > 0.0:
		swing += delta / 0.9
		if swing >= 0.5 and not _swung:
			_swung = true
			_slam()
		if swing >= 1.0:
			swing = 0.0
	flags = (1 if swing > 0.0 else 0) | (2 if mode == BURN or _burnt > 0.0 else 0) | (4 if mode in [SLEEP, FALLEN] else 0)
	var here := City.local(global_position)
	var night: bool = game.is_night()
	match mode:
		SLEEP:
			speed_now = 0.0
			if _voice <= 0.0:
				_voice = 5.2
				game.sound("mother", global_position + Vector3(0, 3, 0), -9.0, 0.45)
			if night and not life.ring_closed():
				_wake(false)
			elif hurtable():
				_be(FIGHT)
		WAKE:
			left -= delta
			if left <= 0.0:
				_be(FIGHT if prey else WALK)
				_seen_t = 14.0
		WALK:
			_roar_now(9.0)
			if _see(24.0):
				_be(FIGHT)
				_seen_t = 9.0
			elif not night:
				if _go(home, d["walk"], delta) < 1.5 and here.distance_to(home) < 3.0:
					_be(SLEEP)
			elif _go(goal, d["walk"], delta) < 3.0:
				goal = Vector2([-99, -53, 0, 53, 99].pick_random(), [-115, -69, -23, 23, 69, 115].pick_random())
		TRAPPED:
			speed_now = 0.0
			_roar_now(4.0)
			var p: Node3D = game.nearest_person(global_position, 60.0)
			if p:
				face(p.global_position - global_position, delta, 1.4)
				if hit_t <= 0.0 and flat(p.global_position, global_position) < float(d["reach"]) + 1.5:
					_strike()
				_spit(p)
		BLAST:
			left -= delta
			speed_now = 0.0
			if left <= 0.0:
				_be(FIGHT)
		FIGHT:
			_fight(delta, here)
		FALLEN:
			left -= delta
			speed_now = 0.0
			heat = maxf(0.0, heat - delta * 0.15)
			if _voice <= 0.0:
				_voice = 3.0
				game.sound("mother", global_position + Vector3(0, 1, 0), -2.0, 0.7)
			if left <= 0.0:
				hp = max_hp * 0.35
				_be(FIGHT)
				game.tell("msg", ["HE'S GETTING UP AGAIN! Burn him next time he falls!", "bad"])
				game.sound("roar", global_position + Vector3(0, 5, 0), 6.0, 0.6)
		BURN:
			left -= delta
			speed_now = 0.0
			if _voice <= 0.0:
				_voice = 1.1
				game.sound("shriek", global_position + Vector3(0, 2, 0), 4.0, 0.4)
			if left <= 0.0:
				_be(DOWN, 17.0)
				life.cleanse()
		DOWN:
			left -= delta
			if left <= 0.0:                          # (nothing but ash)
				game.remove_foe(self)
				return
	if hurtable():
		game.st["city"]["hp"] = snappedf(hp / max_hp, 0.01)


## More for every friend who helps, and on Hard.
func _full(g: Node) -> float:
	return float(d["hp"]) * float({"easy": 0.65, "normal": 1.0, "hard": 1.4}[Net.cfg["difficulty"]]) * (1.0 + float(d["more"]) * maxi(0, g.vit.size() - 1))


func _be(m: int, time := 0.0) -> void:
	if m in [WALK, FIGHT, WAKE, TRAPPED]:
		game.met("giant")
	mode = m
	left = time
	_path = PackedVector2Array()


func _wake(angry: bool) -> void:
	if not angry:
		prey = null
	_be(WAKE, 2.2)
	game.sound("boss_roar", global_position + Vector3(0, 5, 0), 5.0, 1.35)
	game.tell("msg", ["YOU WOKE THE GIANT!" if angry else "THE GIANT'S AWAKE. Get up on a roof!", "bad"])


func _roar_now(every: float) -> void:
	if _voice <= 0.0:
		_voice = every * randf_range(0.8, 1.3)
		game.sound("roar", global_position + Vector3(0, 6, 0), 3.0, randf_range(0.5, 0.62))


func _see(far: float) -> bool:
	var best: Node3D = null
	for p: Node3D in game.people():
		if City.here(p.global_position) and p.global_position.y < 7.0 and flat(p.global_position, global_position) < far and city.clear(City.local(global_position), City.local(p.global_position)):
			far = flat(p.global_position, global_position)
			best = p
	if best:
		prey = best
	return best != null


func _fight(delta: float, here: Vector2) -> void:
	_roar_now(6.0)
	if _see(70.0):
		_seen_t = 12.0
	_seen_t -= delta
	if not hurtable() and _seen_t <= 0.0:          # (you only woke him up: he goes back to bed)
		prey = null
		_be(WALK)
		return
	if not is_instance_valid(prey) or not prey in game.people():
		prey = game.nearest_person(global_position, 300.0)
		if prey == null:
			speed_now = 0.0
			return
	var to := City.local(prey.global_position)
	var far := flat(prey.global_position, global_position)
	if far < float(d["reach"]) - 0.4 and prey.global_position.y < 7.0:
		speed_now = 0.0
		face(prey.global_position - global_position, delta, 2.6)
		_strike()
	else:
		_go(to, float(d["run"]) * float(game.diff["crawl"]) * (1.0 if hurtable() else 1.15), delta)
	if far > 8.0:
		_spit(prey)
	if hurtable() and hp < max_hp * (0.2 * _called) and _called > 0:          # every fifth of his health, he calls for more
		_called -= 1
		game.sound("howl", global_position + Vector3(0, 6, 0), 6.0, 0.5)
		life.call_more(5, here)


func _strike() -> void:
	if swing <= 0.0 and hit_t <= 0.0:
		swing = 0.001
		_swung = false
		hit_t = d["every"]


## Both fists come down.
func _slam() -> void:
	var at := global_position + Vector3(-sin(yaw), 0, -cos(yaw)) * 3.0
	game.tell("slam", [at])
	for p: Node3D in game.people():
		var o := flat(p.global_position, at)
		if o < 4.2 and p.global_position.y < 6.5:
			game.hurt_person(p, float(d["hit"]) * float(game.diff["hit"]) * (1.0 if o < 2.6 else 0.6), global_position, d["by"])
			game.tell("shove", [((p.global_position - global_position) * Vector3(1, 0, 1)).normalized() * 8.0 + Vector3(0, 3.5, 0)], p.id)


## He throws up at whoever's too far away (or up on a roof). It takes a moment to get there: move!
func _spit(p: Node3D) -> void:
	if _spit_t > 0.0 or swing > 0.0 or flat(p.global_position, global_position) > float(d["spits"]):
		return
	_spit_t = randf_range(3.6, 5.6)
	var from := global_position + Vector3(0, 6.6, 0) + Vector3(-sin(yaw), 0, -cos(yaw)) * 1.6
	var to: Vector3 = p.global_position + p.moving * 0.5
	var time := clampf(from.distance_to(to) / 17.0, 0.7, 1.9)
	game.tell("slime", [from, to, time])
	get_tree().create_timer(time, false).timeout.connect(func() -> void:
		if not is_inside_tree():
			return
		for q: Node3D in game.people():
			if q.global_position.distance_to(to) < 2.4:
				game.hurt_person(q, float(d["slime"]) * float(game.diff["hit"]), to, d["by"]))


func _go(to: Vector2, speed: float, delta: float) -> float:
	var here := City.local(global_position)
	var far := here.distance_to(to)
	var next := to
	if not city.clear(here, to, true):
		if (_path.is_empty() or _path_t <= 0.0) and life.may_think():
			_path = city.way(here, to, true)
			_path_t = 2.0
		while not _path.is_empty() and here.distance_to(_path[0]) < 1.3:
			_path.remove_at(0)
		if _path.is_empty():
			speed_now = 0.0
			return 0.0
		next = _path[0]
	var dir := (next - here).normalized()
	global_position = City.world(here + dir * speed * delta)          # (both ways, straight or along the path, have been looked at: another check at every step only gets him stuck on corners)
	speed_now = speed
	face(Vector3(dir.x, 0, dir.y), delta, 2.4)
	return far


# ---------------------------------------------------------------- what you do to him
func hear(at: Vector3, what: String, who: int) -> void:
	if not City.here(at) or not what in LOUD:
		return
	if mode == SLEEP and flat(at, global_position) < 21.0 and not life.ring_closed():
		prey = game.people_nodes.get(who)
		_wake(true)
	elif mode == WALK:
		goal = City.local(at)


## The ring's closed: he can't get out.
func trap() -> void:
	_be(TRAPPED)
	_spit_t = 3.0
	game.sound("boss_roar", global_position + Vector3(0, 5, 0), 6.0, 1.1)


func blast() -> void:
	_be(BLAST, 3.4)
	max_hp = _full(game)                              # (somebody may have come or gone since he turned up)
	hp = max_hp * (1.0 - float(d["blast"]))
	_called = 4


func is_head(end: Vector3) -> bool:
	return end.y > global_position.y + 5.4


func take_hit(dmg: float, _from: Vector3, by: int, head := false) -> void:
	if not hurtable():
		if mode == SLEEP:
			prey = game.people_nodes.get(by)
			_wake(true)
		if t - _bubble > 6.0:
			_bubble = t
			game.tell("no", ["The bullets just sink in. You need a ring of barrels round him!"], by)
		return
	if not mode in [FIGHT, BLAST]:
		return
	hp -= dmg * (1.5 if head else 1.0)
	game.sound("squelch", global_position + Vector3(0, 3.5, 0), 2.0, 0.6)
	if hp <= 0.0:
		hp = 1.0
		heat = 0.0
		_by = by
		_be(FALLEN, DOWN_FOR)
		game.sound("boss_roar", global_position + Vector3(0, 5, 0), 5.0, 0.8)
		game.tell("fell_giant", [])


## Flames on him (or a flare). Only when he's lying down does it get hold of him.
func burn(by: int, much := 0.12) -> void:
	if mode == FALLEN:
		heat += much
		if heat >= HEAT:
			_by = by
			_be(BURN, 5.5)
			game.tell("msg", ["HE'S BURNING!", "good"])
	elif mode == SLEEP or not hurtable():
		take_hit(1.0, global_position, by)
	elif mode == FIGHT:
		take_hit(9.0, global_position, by)


# ---------------------------------------------------------------- what you see
func show_me(delta: float) -> void:
	if puppet:
		glide(delta)
	model.show_at(global_position, yaw, {"speed": speed_now, "run": mode == FIGHT, "swing": flags & 1 != 0, "sit": mode == SLEEP, "wind": mode in [WAKE, TRAPPED, BLAST], "special": mode in [WAKE, TRAPPED], "down": mode in [FALLEN, BURN, DOWN]}, delta)
	if mode != _was:
		_was = mode
		if mode == FALLEN:
			get_tree().create_timer(1.1).timeout.connect(func() -> void: game.giant_step(global_position, 1.6))
	if mode == BURN or (mode == DOWN and _burnt > 0.0):
		if _flames.is_empty():
			for i in 7:
				var f: CPUParticles3D = game.fx.flames(3.2)
				f.position = Vector3(sin(i * 2.4) * 1.7, 0.8 + 0.3 * (i % 3), (i - 1.5) * 1.1)
				add_child(f)
				_flames.append(f)
		for f: CPUParticles3D in _flames:
			f.position = Basis(Vector3.UP, yaw) * Vector3(sin(_flames.find(f) * 2.4) * 1.7, 1.2, (_flames.find(f) - 1.0) * 1.15)
		_burnt = minf(1.0, _burnt + delta * 0.25)
		Sfx.loop3d("giantfire", "fire", global_position + Vector3(0, 1.5, 0), 6.0)
		for c in model.get_children():
			if c is MeshInstance3D:
				(c as MeshInstance3D).set_instance_shader_parameter("burnt", _burnt)
				if mode == DOWN:
					(c as MeshInstance3D).set_instance_shader_parameter("melt", clampf((_burnt - 1.0) + life.since_clean() / 14.0, 0.0, 1.0))
