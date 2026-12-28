extends "res://scripts/game/foe.gd"
## The other creatures. The host thinks for them; each kind has its own way (one function each, below), out of the same
## few states. What they look like is beast_model.gd; their numbers and advice are GD.BEASTS.

enum { CALM, STALK, WIND, HUNT, BACK, SPECIAL, DOWN }
const Model := preload("res://scripts/game/beast_model.gd")
const CRIES := ["Help! Help me!", "Over here! Come here!", "Hello? Is that you?", "Quick! I found something!"]
## flags (the Stranger waves with 2):
## flags: 1 hitting, 2 special (calling, charging, biting, reaching up, shooting), 4 as still as a statue, 8 under the ground, 16 the saucer's with this one

var d: Dictionary
var model: Model
var left := 0.0                  # time left in this state
var hit_t := 0.0
var swing := 0.0
var goal := Vector3.ZERO
var home := Vector3.ZERO
var cry_t := 6.0
var leaving := false             # morning (or evening): off it goes
var hurt := 0.0                  # hurt since it last ran away
var angry := false               # bigfoot: somebody's hurt him
var hidden := false              # under the ground: not on anybody's map
var dir := Vector3.ZERO          # the stag's charge
var prey: Node3D = null
var saucer := false
var _swung := false
var _side := 1.0
var _voice_t := 3.0
var _seen := false
var _stopped := false
var _was_down := false


func _init() -> void:
	set_physics_process(false)


func start(g: Node, id: int, k: String, at: Vector3, is_puppet: bool) -> void:
	d = GD.BEASTS[k]
	radius = d["radius"]
	height = d["height"]
	max_hp = d["hp"]
	hp = max_hp
	setup(g, id, k, at, is_puppet)
	home = at
	goal = at
	yaw = randf() * TAU
	cry_t = randf_range(3.0, 9.0)
	_side = 1.0 if id % 2 == 0 else -1.0
	if k in ["longlegs", "stag", "worm", "digger"]:          # they don't bump into things
		collision_mask = 0
		collision_layer = 0
	else:
		var cs := CollisionShape3D.new()
		var sh := CapsuleShape3D.new()
		sh.radius = minf(radius, 0.45)
		sh.height = maxf(minf(height, 1.9), sh.radius * 2.0 + 0.05)
		cs.shape = sh
		cs.position.y = sh.height * 0.5
		add_child(cs)
	if k == "worm":                  # its sides are as solid as a tunnel's
		collision_layer = 1
		for s: float in [-1.0, 1.0]:
			_wall(Vector3(s * 2.65, 1.2, 4.5), Vector3(0.8, 4.0, 9.0))
		_wall(Vector3(0, 3.9, 4.5), Vector3(5.4, 0.9, 9.0))
		_wall(Vector3(0, 0.6, 12.0), Vector3(5.6, 4.0, 11.0))          # (as wide as the sides: no crack between them to get wedged in)
	hit_box(radius, height)
	if k == "longlegs":
		get_node("Hit").get_child(0).position.y = 4.4
	model = Model.new()
	model.setup(k, game.world.ground)
	add_child(model)


func _wall(at: Vector3, s: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = s
	cs.shape = b
	cs.position = at
	add_child(cs)


func is_head(end: Vector3) -> bool:
	return kind != "worm" and end.y > global_position.y + height * 0.78


# ---------------------------------------------------------------- shared
## The nearest person it could get at.
func near(r: float) -> Node3D:
	var best: Node3D = null
	for p: Node3D in game.people():
		var dist := flat(p.global_position, global_position)
		if dist < r and game.reachable(p) and absf(p.global_position.y - global_position.y) < 5.0:
			r = dist
			best = p
	return best


func sees(p: Node3D, from_up := -1.0) -> bool:
	var a := global_position + Vector3(0, from_up if from_up >= 0.0 else height * 0.85, 0)
	var r := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, p.global_position + Vector3(0, 1.1, 0), 1, [get_rid()]))
	return r.is_empty() or (r["position"] as Vector3).distance_to(p.global_position + Vector3(0, 1.1, 0)) < 0.7


func _strike() -> void:
	if swing <= 0.0 and hit_t <= 0.0:
		swing = 0.001
		_swung = false
		hit_t = d["every"]


func _hit(p: Node3D, much: float, push := 0.0) -> void:
	game.hurt_person(p, much * float(game.diff["hit"]), global_position, d["by"])
	if push > 0.0:
		var away := ((p.global_position - global_position) * Vector3(1, 0, 1)).normalized()
		game.tell("shove", [away * push + Vector3(0, push * 0.35, 0)], p.id)


func _be(m: int, time := 0.0) -> void:
	if m in [WIND, HUNT, SPECIAL] and mode in [CALM, STALK, BACK]:
		game.met(kind)
	mode = m
	left = time


func say(n: String, db := 0.0, pitch := 1.0) -> void:
	game.sound(n, global_position + Vector3(0, height * 0.8, 0), db, pitch * randf_range(0.93, 1.07))


## Straight over the ground, no bumping (the big ones, and the digger).
func glide_to(to: Vector3, speed: float, delta: float, turn := 2.4) -> float:
	var here := global_position
	var far := flat(here, to)
	var want := speed if far > 0.4 else 0.0
	if want > 0.0:
		var v := ((to - here) * Vector3(1, 0, 1)).normalized()
		var ty := atan2(-v.x, -v.z)
		yaw += clampf(wrapf(ty - yaw, -PI, PI), -turn * delta, turn * delta)
		want *= clampf(1.2 - absf(wrapf(ty - yaw, -PI, PI)) * 0.8, 0.1, 1.0)
	speed_now = move_toward(speed_now, want, delta * 8.0)
	_slide(Vector3(-sin(yaw), 0, -cos(yaw)) * speed_now * delta)
	return far


func _slide(v: Vector3) -> void:
	var p := global_position + v
	p.x = clampf(p.x, -GD.EDGE, GD.EDGE)
	p.z = clampf(p.z, -GD.EDGE, GD.EDGE)
	var q := Vector2(p.x, p.z)
	if q.length() < 4.0:
		q = q.normalized() * 4.0
		p.x = q.x
		p.z = q.y
	p.y = game.world.ground(p.x, p.z)
	global_position = p


func _roam(delta: float, how_far := 18.0) -> void:
	left -= delta
	if left > 0.0:
		_stand(delta)
	elif walk_to(goal, d["walk"], delta) < 1.4:
		left = randf_range(2.0, 7.0)
		var a := randf() * TAU
		goal = home + Vector3(cos(a), 0, sin(a)) * randf_range(3.0, how_far)


func _stand(delta: float) -> void:
	if collision_mask != 0:
		step(Vector3.ZERO, delta)
	speed_now = 0.0


# ---------------------------------------------------------------- thinking (host)
func think(delta: float) -> void:
	t += delta
	hit_t -= delta
	if swing > 0.0:
		swing += delta / 0.55
		if swing >= 0.45 and not _swung:
			_swung = true
			_land()
		if swing >= 1.0:
			swing = 0.0
	flags = (1 if swing > 0.0 else 0) | (2 if _special() else 0) | (4 if _stopped else 0) | (8 if hidden else 0) | (16 if saucer else 0)
	if mode == DOWN:
		left -= delta
		if left <= 0.0:
			game.remove_foe(self)
		return
	var bad: Vector3 = game.scare_from(global_position)
	if bad != Vector3.INF and kind != "worm" and mode != SPECIAL:          # The Swallower's head! They run from it
		var to := global_position + ((global_position - bad) * Vector3(1, 0, 1)).normalized() * 12.0
		home = bad + ((global_position - bad) * Vector3(1, 0, 1)).normalized() * (GD.SCARED + 22.0)          # (and it lives out there from now on)
		goal = home
		_stopped = false
		if collision_mask != 0:
			walk_to(to, d["run"], delta)
		else:
			glide_to(to, d["run"], delta)
		return
	if leaving and mode in [CALM, STALK, BACK]:
		_go_away(delta)
		return
	_voice_t -= delta
	call("_" + kind, delta)


func _special() -> bool:
	match kind:
		"stranger": return mode == CALM and cry_t < 0.0
		"copycat": return mode == CALM and cry_t < 0.0
		"bonehowl", "bigfoot": return mode == WIND
		"longlegs": return mode == SPECIAL
	return mode == SPECIAL


func _go_away(delta: float) -> void:
	var p: Node3D = game.nearest_person(global_position, 300.0)
	left -= delta
	_stopped = false
	if p == null or flat(p.global_position, global_position) > 60.0 or left < -25.0 or kind == "worm":
		game.remove_foe(self)
		return
	var to := global_position + ((global_position - p.global_position) * Vector3(1, 0, 1)).normalized() * 12.0
	if collision_mask != 0:
		walk_to(to, d["run"], delta)
	else:
		hidden = kind == "digger"
		glide_to(to, d["run"], delta)


## What a swing does when it lands.
func _land() -> void:
	match kind:
		"longlegs":
			if is_instance_valid(prey) and prey in game.people() and flat(prey.global_position, global_position) < 6.5 and game.leg_reach(prey):
				_hit(prey, d["hit"], 3.0)
				say("stab", 2.0, 0.7)
			return
		"digger":
			for p: Node3D in game.people():
				if flat(p.global_position, global_position) < 2.6 and game.reachable(p):
					_hit(p, float(d["hit"]) * 0.6, 4.0)
			return
	var p := near(float(d["reach"]) + 0.7)
	if p:
		_hit(p, d["hit"], 9.0 if kind == "bigfoot" else 0.0)
		say("claw", 0.0)
		if kind == "watcher":                    # and it's gone again
			_vanish()
		elif kind == "bonehowl":
			_be(BACK, 5.0)


# ---------------------------------------------------------------- the small ones
## Crawlers live to run at a noise, all together.
func _crawler(delta: float) -> void:
	match mode:
		CALM:
			_roam(delta)
			if near(9.0):
				_be(HUNT, 4.0)
		STALK:                                   # towards the noise
			left -= delta
			if near(15.0):
				_be(HUNT, 4.0)
				say("chitter", 2.0)
			elif walk_to(goal, d["run"], delta) < 2.0 or left <= 0.0:
				home = global_position
				_be(CALM, 3.0)
		HUNT:
			var p := near(24.0)
			left = 4.0 if p else left - delta
			if left <= 0.0:
				home = global_position
				_be(CALM, 1.0)
			elif p:
				if walk_to(p.global_position, d["run"] if swing <= 0.0 else 1.5, delta) < d["reach"]:
					_strike()
			else:
				_stand(delta)
			if _voice_t <= 0.0:
				_voice_t = randf_range(1.2, 3.5)
				say("chitter")


## The Copycat waits in the dark and calls in somebody's voice. Go and look, and it's got you.
func _copycat(delta: float) -> void:
	match mode:
		CALM:
			_stand(delta)
			var p: Node3D = game.nearest_person(global_position, 60.0)
			cry_t -= delta
			if p:
				face(p.global_position - global_position, delta, 2.0)
				if cry_t < -1.8:
					cry_t = randf_range(8.0, 15.0)
				elif cry_t < 0.0 and cry_t + delta >= 0.0 and flat(p.global_position, global_position) > 8.0:
					game.cry(self, p, randi() % CRIES.size())
			elif cry_t < 0.0:                    # nobody about: somewhere nearer
				cry_t = 5.0
				var q: Node3D = game.nearest_person(global_position, 400.0)
				if q:
					_appear(q, 24.0, 36.0)
			if near(8.5):
				_be(WIND, 0.35)
				say("shriek", 3.0)
		WIND:
			left -= delta
			_stand(delta)
			if left <= 0.0:
				_be(HUNT, 3.0)
		HUNT: _run_down(delta, 26.0, 3.0)
		BACK: _away(delta)


## The Stranger: somebody in a red jacket, waving at you from between the trees. Come close enough to see the face, and there
## isn't one. It splits open, runs at you and tries to swallow you. Hit it (anybody can) and it lets go.
func _stranger(delta: float) -> void:
	match mode:
		CALM:
			var p: Node3D = game.nearest_person(global_position, 55.0)
			cry_t -= delta
			if cry_t < -2.4:
				cry_t = randf_range(2.5, 6.0)
			if p == null:
				cry_t = maxf(cry_t, 0.1)
				left -= delta
				_roam(delta)
				if _voice_t < -30.0:             # nobody's come by for half a minute: somewhere nearer
					_voice_t = 0.0
					var q: Node3D = game.nearest_person(global_position, 400.0)
					if q:
						_appear(q, 30.0, 42.0)
				return
			_stand(delta)
			face(p.global_position - global_position, delta, 2.0)
			_voice_t = maxf(_voice_t, 0.0)
			if near(9.5):
				_be(WIND, 1.15)
				say("bite", 3.0, 0.6)
		WIND:                                    # the face opens
			left -= delta
			_stand(delta)
			var p := near(16.0)
			if p:
				face(p.global_position - global_position, delta, 5.0)
			if left <= 0.0:
				_be(HUNT, 5.0)
				say("shriek", 3.0, 0.75)
		HUNT:
			var p := near(26.0)
			left = 5.0 if p else left - delta
			if left <= 0.0:
				home = global_position
				_be(CALM, 3.0)
			elif p == null:
				_stand(delta)
			elif walk_to(p.global_position, d["run"], delta) < d["reach"] and hit_t <= 0.0 and absf(p.global_position.y - global_position.y) < 1.3:
				hit_t = d["every"]
				if p.riding != 0 or p.clinging() or game.holder(p) != null:
					_hit(p, d["hit"], 5.0)
				else:                            # got you: in you go
					prey = p
					_be(SPECIAL, d["hold"])
					_voice_t = 0.35
					say("gulp", 4.0, 0.8)
		SPECIAL:
			left -= delta
			if not is_instance_valid(prey) or not prey in game.people() or not game.reachable(prey) or prey.riding != 0 or flat(prey.global_position, global_position) > 2.8 or left <= 0.0:
				_drop_prey(1.0 if left > 0.0 else 3.5)
				return
			var to: Vector3 = prey.global_position - global_position
			face(to, delta, 9.0)
			if flat(prey.global_position, global_position) > 0.95:
				walk_to(prey.global_position, 3.0, delta)
			else:
				_stand(delta)
			if _voice_t <= 0.0:                  # chewing
				_voice_t = 0.6
				say("bite", 0.0, 1.1)
				_hit(prey, d["bite"])
		BACK:                                    # reeling
			left -= delta
			_stand(delta)
			if left <= 0.0:
				_be(HUNT, 4.0)


## It lets go of whoever it's swallowing (they get a push), and staggers for a bit.
func _drop_prey(dizzy: float) -> void:
	if is_instance_valid(prey):
		var away: Vector3 = ((prey.global_position - global_position) * Vector3(1, 0, 1)).normalized()
		game.tell("shove", [away * 5.0 + Vector3(0, 2.0, 0)], prey.id)
	prey = null
	_be(BACK, dizzy)
	hit_t = dizzy + 0.4


## Chase the nearest; give up when they're out of reach for a while.
func _run_down(delta: float, r: float, patience: float) -> void:
	var p := near(r)
	left = patience if p else left - delta
	if left <= 0.0:
		_be(BACK, 6.0)
	elif p:
		if walk_to(p.global_position, d["run"] if swing <= 0.0 else 1.6, delta) < d["reach"]:
			_strike()
	else:
		_stand(delta)


func _away(delta: float) -> void:
	left -= delta
	var p: Node3D = game.nearest_person(global_position, 60.0)
	if p and left > 0.0:
		walk_to(global_position + ((global_position - p.global_position) * Vector3(1, 0, 1)).normalized() * 9.0, d["run"], delta)
	else:
		home = global_position
		hurt = 0.0
		cry_t = randf_range(3.0, 8.0)
		_be(CALM if kind != "bonehowl" else STALK, randf_range(8.0, 14.0))


## Pop up somewhere near this person, where nobody's looking.
func _appear(p: Node3D, lo: float, hi: float) -> void:
	for i in 30:
		var a := randf() * TAU
		var at: Vector3 = p.global_position + Vector3(cos(a), 0, sin(a)) * randf_range(lo, hi)
		if maxf(absf(at.x), absf(at.z)) > GD.EDGE - 5.0 or Vector2(at.x, at.z).length() < 9.0 or not game.world.trees_near(at, 1.4).is_empty() or game.watched(at + Vector3(0, 1.5, 0)):
			continue
		global_position = game.world.on_ground(at) + Vector3(0, 0.1, 0)
		home = global_position
		return


## The Digger feels your footsteps through the ground. Stand still, or crouch, and it can't find you.
func _digger(delta: float) -> void:
	match mode:
		CALM, STALK:
			hidden = true
			var feet: Node3D = null
			var far := 46.0
			for p: Node3D in game.people():
				if p.riding == 0 and p.feet() != "" and game.reachable(p) and flat(p.global_position, global_position) < far:
					far = flat(p.global_position, global_position)
					feet = p
			if feet:
				goal = feet.global_position + feet.moving * 0.35
				if mode == CALM:
					_be(STALK)
				left = 5.0
			left -= delta
			if mode == STALK and _voice_t <= 0.0:
				_voice_t = 0.55
				game.sound("giant_hand", global_position, -9.0, 1.5)
			var d2 := glide_to(goal, d["run"] if mode == STALK else 1.6, delta, 5.0)
			if mode == STALK and d2 < 1.0 and near(3.2):
				_be(WIND, 0.8)
				game.sound("giant_hand", global_position, 2.0, 0.9)
			elif left <= 0.0:
				var a := randf() * TAU
				goal = global_position + Vector3(cos(a), 0, sin(a)) * randf_range(5.0, 14.0)
				_be(CALM, 7.0)
		WIND:                                    # the ground bulges: get off it!
			speed_now = 0.0
			left -= delta
			if left <= 0.0:
				hidden = false
				_be(SPECIAL, 5.0)
				say("roar", 0.0, 1.25)
				game.sound("giant_step", global_position, 0.0, 1.2)
				for p: Node3D in game.people():
					if flat(p.global_position, global_position) < 2.4 and game.reachable(p):
						_hit(p, d["hit"], 7.0)
		SPECIAL:                                 # out in the open, and soft
			speed_now = 0.0
			left -= delta
			var p := near(8.0)
			if p:
				face(p.global_position - global_position, delta, 5.0)
				if flat(p.global_position, global_position) < 2.6:
					_strike()
			if left <= 0.0:
				hidden = true
				_be(CALM, 3.0)


## The Pale Watcher moves only when nobody's looking.
func _watcher(delta: float) -> void:
	var p: Node3D = game.nearest_person(global_position, 75.0)
	var looked: bool = game.watched(global_position + Vector3(0, 1.6, 0)) or game.flare_lit(global_position)
	if looked and not _stopped:
		if p and flat(p.global_position, global_position) < 25.0:
			game.met(kind)
		game.sound("creak", global_position + Vector3.UP, -8.0, 1.7)
	_stopped = looked
	if looked:
		velocity = Vector3.ZERO
		speed_now = 0.0
		return
	left -= delta
	if p == null or left > 0.0:
		_stand(delta)
		if p == null and left < -20.0:
			left = 0.0
			var q: Node3D = game.nearest_person(global_position, 400.0)
			if q:
				_appear(q, 30.0, 45.0)
	elif not game.reachable(p):                  # you're indoors: it stands outside, facing you
		if flat(p.global_position, global_position) > 5.0:
			walk_to(p.global_position, d["walk"], delta)
		else:
			_stand(delta)
	elif walk_to(p.global_position, d["run"], delta) < d["reach"]:
		_strike()
	mode = HUNT


func _vanish() -> void:
	left = 7.0
	_stopped = false
	var p: Node3D = game.nearest_person(global_position, 100.0)
	if p:
		_appear(p, 32.0, 46.0)


## The Bonehowl circles you among the trees, then comes. Fire and flares keep it off.
func _bonehowl(delta: float) -> void:
	var p := near(70.0)
	match mode:
		CALM:
			_be(STALK, randf_range(9.0, 15.0))
		STALK:
			left -= delta
			if p == null:
				_roam(delta)
				if left < -20.0:
					var q: Node3D = game.nearest_person(global_position, 400.0)
					if q:
						_appear(q, 34.0, 46.0)
					left = 10.0
				return
			var away: Vector3 = ((global_position - p.global_position) * Vector3(1, 0, 1)).normalized()
			walk_to(p.global_position + away.rotated(Vector3.UP, 0.5 * _side) * 25.0, 4.4, delta)
			face(p.global_position - global_position, delta, 3.0)
			if _voice_t <= 0.0:
				_voice_t = randf_range(6.0, 12.0)
				_side = -_side
				say("wail", 2.0, 0.8)
			if left <= 0.0 and flat(p.global_position, global_position) < 45.0 and not game.flare_lit(p.global_position):
				_be(WIND, 1.1)
				say("shriek", 4.0, 0.7)
		WIND:
			left -= delta
			_stand(delta)
			if p:
				face(p.global_position - global_position, delta, 6.0)
			if left <= 0.0:
				_be(HUNT, 3.0)
				hurt = 0.0
		HUNT:
			if p and (game.flare_lit(p.global_position) or game.flare_lit(global_position)):          # it can't bear the light
				say("yelp", 2.0, 0.6)
				_be(BACK, 7.0)
				return
			_run_down(delta, 40.0, 2.5)
		BACK: _away(delta)


## Bigfoot wants to be left alone. Come too close and he warns you first.
func _bigfoot(delta: float) -> void:
	match mode:
		CALM:
			_roam(delta, 40.0)
			if near(7.0) or (angry and near(28.0)):
				_be(WIND, 1.7)
				say("roar", 3.0, 0.8)
		WIND:
			left -= delta
			_stand(delta)
			var p := near(30.0)
			if p:
				face(p.global_position - global_position, delta, 5.0)
			if left <= 0.0:
				if near(9.5) or angry:
					_be(HUNT, 5.0)
				else:
					_be(CALM, 3.0)
		HUNT:
			left -= delta
			var p := near(26.0 if angry else 13.0)
			if p == null or left <= 0.0:
				home = global_position
				_be(CALM, 4.0)
			elif walk_to(p.global_position, d["run"] if swing <= 0.0 else 1.0, delta) < d["reach"]:
				_strike()
		_: _be(CALM, 2.0)


## The Greys walk about under their saucer and shoot at anybody they see. They shoot badly at somebody running.
func _grey(delta: float) -> void:
	var p := near(30.0)
	if p and not sees(p, 1.1):
		p = null
	match mode:
		SPECIAL:
			left -= delta
			_stand(delta)
			if p:
				face(p.global_position - global_position, delta, 7.0)
			if left <= 0.0:
				if p:
					var miss: float = 0.16 + 0.1 * p.moving.length()
					var from := global_position + Vector3(0, 1.0, 0)
					var to: Vector3 = p.global_position + Vector3(randfn(0, miss), 1.0 + randfn(0, miss), randfn(0, miss)) * Vector3(1, 1, 1)
					var end := from + (to - from).normalized() * 34.0
					var r := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, end, 1 | 2, [get_rid()]))
					if not r.is_empty():
						end = r["position"]
						var o: Object = r["collider"]
						if o and "riding" in o:
							_hit(o as Node3D, d["hit"])
					game.tell("zap", [from + Vector3(-sin(yaw), 0, -cos(yaw)) * 0.4, end])
				_be(CALM, randf_range(0.6, 1.4))
		_:
			left -= delta
			if p and hit_t <= 0.0:
				hit_t = randf_range(1.6, 2.6)
				_be(SPECIAL, 0.55)               # it lifts the zapper: you've half a second to move
				return
			if p and flat(p.global_position, global_position) < 8.0:
				walk_to(global_position + (global_position - p.global_position) * Vector3(1, 0, 1), d["run"], delta)
			elif p and flat(p.global_position, global_position) > 17.0:
				walk_to(p.global_position, d["run"], delta)
			else:
				_roam(delta, 9.0)
			if _voice_t <= 0.0:
				_voice_t = randf_range(4.0, 9.0)
				say("vision", 4.0, 1.6)


# ---------------------------------------------------------------- the big ones
## The Stag lowers its head, paws the ground, and comes in a straight line. Trees don't stop it. Step aside.
func _stag(delta: float) -> void:
	match mode:
		CALM:
			left -= delta
			var p := near(33.0)
			if p and left <= 0.0 and sees(p, 2.0):
				_be(WIND, 1.7)
				say("growl", 6.0, 0.6)
				return
			if flat(goal, global_position) < 2.0:
				var a := randf() * TAU
				goal = home + Vector3(cos(a), 0, sin(a)) * randf_range(8.0, 34.0)
			glide_to(_round_trees(goal), d["walk"], delta, 1.4)
		WIND:
			left -= delta
			speed_now = 0.0
			var p := near(50.0)
			if p:
				face(p.global_position - global_position, delta, 4.0)
				goal = p.global_position
			if left <= 0.0:
				dir = ((goal - global_position) * Vector3(1, 0, 1)).normalized()
				yaw = atan2(-dir.x, -dir.z)
				_be(SPECIAL, clampf((flat(goal, global_position) + 14.0) / float(d["run"]), 1.2, 3.4))
				say("roar", 4.0, 0.7)
				_swung = false
		SPECIAL:
			left -= delta
			speed_now = d["run"]
			_slide(dir * speed_now * delta)
			for p: Node3D in game.people():
				if hit_t <= 0.0 and flat(p.global_position, global_position + dir * 1.2) < 1.9 and game.reachable(p):
					hit_t = 1.0
					_hit(p, d["hit"], 13.0)
					say("thud", 4.0)
			var stop := false
			for id: int in game.world.trees_near(global_position + dir * 1.6, 1.3):
				if game.on_tree(id).is_empty():
					game.knock_down(id, dir)
				else:
					stop = true                  # (there's a tree house on that one)
			for id: int in game.builds:
				if not GD.BUILD[game.builds[id]["kind"]]["tree"] and flat(game.builds[id]["pos"], global_position + dir * 2.0) < 3.4:
					stop = true
			if stop:
				game.sound("bang", global_position + Vector3.UP, 4.0, 0.7)
			if left <= 0.0 or stop or maxf(absf(global_position.x), absf(global_position.z)) > GD.EDGE - 2.0:
				speed_now = 0.0
				_be(BACK, 2.6 if stop else 1.2)
		BACK:                                    # getting its breath back: shoot it now
			left -= delta
			speed_now = 0.0
			if left <= 0.0:
				home = global_position
				goal = global_position
				_be(CALM, 2.5)


## A point on the way to `to` that isn't through the middle of a tree.
func _round_trees(to: Vector3) -> Vector3:
	var here := global_position
	var v := ((to - here) * Vector3(1, 0, 1)).normalized()
	for id: int in game.world.trees_near(here + v * 2.4, 2.4):
		var q: Vector3 = (here + v * 2.4 - game.world.tree_pos[id]) * Vector3(1, 0, 1)
		if q.length() > 0.01:
			v += q.normalized() * clampf(1.0 - q.length() / 2.4, 0.0, 1.0)
	return here + v.normalized() * maxf(3.0, minf(flat(here, to), 6.0))


## Long Legs walks over everything, and can reach into a tree house. It can't get you in a hut. Hurt it enough and it goes.
func _longlegs(delta: float) -> void:
	var best := 85.0
	if mode != BACK:
		prey = null
		for p: Node3D in game.people():
			var far := flat(p.global_position, global_position)
			if far < best and game.leg_reach(p):
				best = far
				prey = p
	match mode:
		BACK:
			left -= delta
			var p: Node3D = game.nearest_person(global_position, 80.0)
			if p:
				glide_to(global_position + ((global_position - p.global_position) * Vector3(1, 0, 1)).normalized() * 12.0, d["run"], delta)
			if left <= 0.0:
				_be(CALM)
		_:
			if prey == null:
				if mode != CALM:
					_be(CALM)
				if flat(goal, global_position) < 3.0:
					goal = game.clockjaw_goal(self)
				glide_to(goal, d["walk"], delta, 1.2)
				return
			var up: bool = prey.global_position.y - game.world.ground(prey.global_position.x, prey.global_position.z) > 3.0
			var far := glide_to(prey.global_position, float(d["run"]) if best > 5.0 else 0.0, delta, 1.8) if best > 3.6 else best
			if best <= 3.6:
				speed_now = 0.0
				face(prey.global_position - global_position, delta, 2.0)
			var want := SPECIAL if up and best < 12.0 else HUNT
			if mode != want:
				_be(want)
			if far < 5.0:
				_strike()
			if _voice_t <= 0.0:
				_voice_t = randf_range(2.5, 6.0)
				say("chitter", 5.0, 0.5)


## The Fake Tunnel (`worm` in the code) lies across the track, looking just like a tunnel.
func _worm(delta: float) -> void:
	left -= delta
	speed_now = 0.0
	if mode == SPECIAL:
		if left <= 0.0:
			_be(CALM, 3.5)
		return
	if left > 0.0:
		return
	var f := Vector3(-sin(yaw), 0, -cos(yaw))
	for p: Node3D in game.people():
		var l := (p.global_position - global_position).rotated(Vector3.UP, -yaw)
		if absf(l.x) < 2.2 and l.z > -1.6 and l.z < 9.5 and l.y < 3.6:
			_be(SPECIAL, 1.5)
			say("bite", 6.0, 0.4)
			say("roar", 4.0, 0.55)
			_hit(p, d["hit"])
			var out := global_position + f * 9.0               # yuck: it spits you out
			game.tell("spat", [game.world.on_ground(out), f * 7.0 + Vector3(0, 4.0, 0)], p.id)
			return


# ---------------------------------------------------------------- hearing and being hit
func hear(at: Vector3, what: String, _who: int) -> void:
	if kind == "crawler" and mode in [CALM, STALK] and what in ["gun", "chop", "fall", "car", "horn", "box", "hammer", "run", "plane"] and not leaving:
		if mode == CALM and flat(at, global_position) > 12.0:
			game.met(kind)
			say("chitter", 3.0)
		goal = at
		mode = STALK
		left = 14.0


func take_hit(dmg: float, from: Vector3, by: int, head := false) -> void:
	if mode == DOWN or hidden:
		return
	if head:
		dmg *= 1.6
	if kind == "watcher" and _stopped:
		dmg *= 0.5                               # (hard as china while it's still)
	elif kind == "stag" and mode == BACK:
		dmg *= 1.5
	hp -= dmg
	hurt += dmg
	game.sound("impact_dirt", global_position + Vector3(0, height * 0.6, 0), 2.0, 0.8)
	if hp <= 0.0:
		_die(by)
		return
	match kind:
		"crawler", "copycat":
			if mode in [CALM, STALK]:
				_be(HUNT, 4.0)
		"stranger":
			if mode == SPECIAL:
				say("yelp", 3.0, 0.8)
				_drop_prey(1.0)
			elif mode == CALM:
				_be(WIND, 0.7)
				say("bite", 3.0, 0.6)
		"bonehowl":
			if hurt > 90.0 and mode == HUNT:
				say("yelp", 4.0, 0.6)
				_be(BACK, 8.0)
			elif mode == STALK:
				left = minf(left, 1.0)
		"bigfoot":
			if not angry:
				say("roar", 5.0, 0.9)
			angry = true
			game.st["angry"] = true          # (no more presents by the hut)
			if mode == CALM:
				_be(HUNT, 14.0)
		"longlegs":
			if hurt > 150.0:
				hurt = 0.0
				say("shriek", 5.0, 0.5)
				_be(BACK, 14.0)
		"worm":
			if hurt > 200.0:                     # it's had enough: down it goes
				hurt = 0.0
				_die(by)
		"stag":
			if mode == CALM:
				home = from
				left = 0.0


func _die(by: int) -> void:
	if kind == "stranger" and mode == SPECIAL:
		_drop_prey(1.0)
	mode = DOWN
	left = 3.2
	collision_layer = 0
	_stopped = false
	say({"bigfoot": "yelp", "worm": "roar", "longlegs": "deathcry", "grey": "yelp"}.get(kind, "deathcry"), 3.0, {"grey": 1.8, "longlegs": 0.5, "worm": 0.5, "stag": 0.6}.get(kind, 0.8))
	game.beast_down(self, by)


# ---------------------------------------------------------------- what you see (every computer)
func show_me(delta: float) -> void:
	if puppet:
		glide(delta)
		hidden = flags & 8 != 0
	if mode == DOWN and not _was_down:
		_was_down = true
		collision_layer = 0
		if has_node("Hit"):
			(get_node("Hit") as Area3D).collision_layer = 0
	elif has_node("Hit") and kind == "digger":
		(get_node("Hit") as Area3D).collision_layer = 0 if hidden else 4
	rotation.y = yaw if kind == "worm" else 0.0
	model.show_at(global_position, yaw, {"speed": speed_now, "run": mode == HUNT or (kind == "bonehowl" and mode == BACK), "swing": flags & 1 != 0, "special": flags & 2 != 0, "wind": mode == WIND or (kind == "grey" and mode == SPECIAL) or (kind == "stranger" and mode in [HUNT, SPECIAL, BACK]),
		"down": mode == DOWN, "still": flags & 4 != 0, "still_under": hidden, "saucer": flags & 16 != 0 and mode != DOWN}, delta)
