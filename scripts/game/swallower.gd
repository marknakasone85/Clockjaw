extends "res://scripts/game/foe.gd"
## The Swallower: the boss of day 10 (chosen by the designer). Bullets bounce off it. The only way to hurt it is to shoot
## the harpoon into it, climb up its back and chop the glowing spot on its head.
##   UNDER   swims through the ground towards somebody      WARN   the ground bulges right under them
##   LEAP    bursts out, over the treetops, and dives in    RISE   comes up out of its hole and stays up (climb it now!)
##   REAR    looks round; shakes itself if anybody's on it  SLAM   brings its head down on somebody
##   SINK    back into its hole                             DYING, DEAD
## Three times: every third of its health it's lost, it dives and gets angrier.

enum { UNDER, WARN, LEAP, RISE, REAR, SLAM, SINK, DYING, DEAD }
const Model := preload("res://scripts/game/swallower_model.gd")
const Bunker := preload("res://scripts/game/bunker.gd")
const B := GD.SWALLOWER

var model: Model
var left := 4.0                   # time left in this state
var prog := 0.0                   # how far through it: metres leapt, or 0 to 1
var stage := 0
var shake := 0                    # 1: about to shake itself, 2: shaking
var leaps := 2                    # before it rears up again
var target := 0                   # who it's after
var rising := false               # what's coming out of this bulge: a leap, or the whole neck
var angry := 1.0                  # the second time you meet it, it hits harder
var _shake_t := 5.0
var _slam_t := 3.0
var _hit := {}                    # who this leap or slam has already hit
var _crashed := false
var _bounce_t := 0.0
var _was := -1
var _was_shake := 0
var _loud := false


func _init() -> void:
	set_physics_process(false)


func start(g: Node, id: int, at: Vector3, is_puppet: bool) -> void:
	radius = 2.0
	height = 16.0
	max_hp = B["hp"]
	hp = max_hp
	setup(g, id, "swallower", at, is_puppet)
	collision_layer = 0
	collision_mask = 0
	model = Model.new()
	model.setup(game.world.ground)
	add_child(model)


func out() -> bool:
	return mode in [LEAP, RISE, REAR, SLAM]


## Can somebody hold on to it this far back from its mouth?
func can_hold(u: float) -> bool:
	if not out():
		return false
	var p: Vector3 = model.hold(u, 0.0)[0]
	return p.y > float(game.world.ground(p.x, p.z)) + 0.2


## Does a shot from here to there hit it? {} or {at, u, ang, far}. Worked out from its shape: it's too big and too quick for
## the physics engine's own colliders. fat: more than 1 is kinder to somebody who isn't a very good shot.
func ray(from: Vector3, to: Vector3, fat := 1.0) -> Dictionary:
	if not out():
		return {}
	var best := {}
	var far := INF
	for i in Model.N:
		var q := Geometry3D.get_closest_points_between_segments(from, to, model.c[i], model.c[i + 1])
		var r := Model.thick((i + 0.5) * Model.GAP) * fat
		var off := q[0].distance_to(q[1])
		var d := from.distance_to(q[0]) - sqrt(maxf(0.0, r * r - off * off))
		if off < r and d < far and q[1].y > float(game.world.ground(q[1].x, q[1].z)) + 0.4:
			far = d
			best = {"at": q[1] + (q[0] - q[1]).normalized() * r if off > 0.3 else q[1], "far": d}
	if not best.is_empty():
		var on := model.nearest(best["at"] if (best["at"] as Vector3).distance_to(from) < far + 1.0 else from.move_toward(best["at"], far))
		best["u"] = on[0]
		best["ang"] = on[1]
	return best


func spot() -> Vector3:
	return model.hold(Model.SPOT, 0.0)[0]


func is_head(_end: Vector3) -> bool:
	return false


# ---------------------------------------------------------------- thinking (host)
func _pick() -> Node3D:
	var up: Array = game.people().filter(func(p: Node3D) -> bool: return not Bunker.below(p.global_position) and game.shelter_at(p.global_position) == 0)
	if up.is_empty():
		return null
	up.shuffle()
	if up.size() > 1 and up[0].id == target:          # not the same one twice running
		return up[1]
	return up[0]


func _who() -> Node3D:
	var p: Node3D = game.people_nodes.get(target)
	return p if p != null and p in game.people() and not Bunker.below(p.global_position) else null


func riders() -> Array:
	return game.people().filter(func(p: Node3D) -> bool: return p.clinging())


## Somewhere it can come up: not under a hut, not by the elevator.
func _fits(at: Vector3) -> bool:
	return maxf(absf(at.x), absf(at.z)) < GD.EDGE - 6.0 and Vector2(at.x, at.z).length() > 15.0 and (game.near_builds(at, 7.5) as Array).is_empty()


func _site(at: Vector3) -> Vector3:
	for i in 60:
		var a := randf() * TAU
		var q := at + Vector3(cos(a), 0, sin(a)) * i * 0.4
		if _fits(q):
			return game.world.on_ground(q)
	return game.world.on_ground(at + Vector3(24, 0, 0))


func _be(m: int, time := 0.0) -> void:
	mode = m
	left = time
	prog = 0.0
	_hit = {}
	_crashed = false


func think(delta: float) -> void:
	t += delta
	left -= delta
	_bounce_t -= delta
	match mode:
		UNDER: _swim(delta)
		WARN:
			prog = clampf(1.0 - left / float(B["warn"]), 0.0, 1.0)
			if left <= 0.0:
				_burst()
		LEAP:
			prog += float(B["speed"]) * (1.0 + 0.12 * stage) * delta
			if not _crashed and prog >= model.arch:
				_crashed = true
				var e: Vector3 = global_position + Vector3(-sin(yaw), 0, -cos(yaw)) * float(B["leap"])
				_strike(e, 4.6, B["land"], "land")
				_flatten(e, 3.2)
			if prog > model.arch + Model.N * Model.GAP * 0.8:
				var e: Vector3 = global_position + Vector3(-sin(yaw), 0, -cos(yaw)) * float(B["leap"])
				global_position = game.world.on_ground(e)
				leaps -= 1
				_be(UNDER, float(B["under"]) - 0.5 * stage)
		RISE:
			prog += delta / 1.7
			if prog >= 1.0:
				_be(REAR, B["rear"])
				_shake_t = 4.5
				_slam_t = 2.2
		REAR: _look_round(delta)
		SLAM:
			prog += delta / 2.7
			if prog >= 0.54 and not _crashed:
				_crashed = true
				_strike(game.st["boss"]["aim"], 4.0, B["slam"], "slam")
			if prog >= 1.0:
				var l: float = float(game.st["boss"]["left"])
				_be(REAR, l - 2.7)
				_slam_t = randf_range(2.4, 4.0) - 0.4 * stage
		SINK:
			shake = 0
			prog += delta / 1.3
			if prog >= 1.0:
				leaps = 2 + mini(stage, 1)
				_be(UNDER, 3.5)
		DYING:
			prog += delta / 6.0
			if prog >= 1.0:
				_be(DEAD, 45.0)
				game.boss_down(self)
		DEAD:                                # (then it sinks into the ground)
			prog = clampf(1.0 - left / 7.0, 0.0, 1.0)
			if left <= 0.0:
				game.remove_foe(self)
	flags = clampi(int((prog + 10.0) * 20.0) if mode == LEAP else int(clampf(prog, 0.0, 1.0) * 4000.0), 0, 4095) | (stage << 12) | (shake << 14)


func _swim(delta: float) -> void:
	var p := _who()
	if p == null:
		p = _pick()
		target = p.id if p else 0
	var to: Vector3 = p.global_position if p else global_position
	if p == null:                            # everybody's indoors: it circles, and leaps where they can see it
		var q: Node3D = game.nearest_person(global_position, 400.0)
		if q:
			to = q.global_position + Vector3(cos(t * 0.4), 0, sin(t * 0.4)) * 26.0
	var d := (to - global_position) * Vector3(1, 0, 1)
	speed_now = 0.0
	if d.length() > 2.0:
		speed_now = minf(13.0 + 2.0 * stage, d.length() * 2.0)
		if d.length() > 90.0:                # a long way off: it's quicker than you'd think
			speed_now = 40.0
		yaw = lerp_angle(yaw, atan2(-d.x, -d.z), clampf(delta * 4.0, 0.0, 1.0))
		global_position = game.world.on_ground(global_position + d.normalized() * speed_now * delta)
	if left > 0.0 or d.length() > 30.0:
		return
	if p == null and game.nearest_person(global_position, 400.0) == null:          # nobody up here at all
		left = 2.0
		return
	rising = leaps <= 0 and p != null
	var at := to
	if p:
		at += p.moving * (0.35 + 0.25 * stage)
		if rising:                           # it comes up beside somebody, not under them
			var a := randf() * TAU
			at = p.global_position + Vector3(cos(a), 0, sin(a)) * 13.0
	global_position = _site(at)
	_be(WARN, float(B["warn"]) - 0.2 * stage)


## Up it comes.
func _burst() -> void:
	_strike(global_position, B["near"], B["swallow"], "swallow")
	_flatten(global_position, 8.0 if rising else 3.0)
	if rising:
		var p := _who()
		if p:
			yaw = atan2(-(p.global_position.x - global_position.x), -(p.global_position.z - global_position.z))
		_be(RISE)
		return
	for i in 60:                             # off over the trees, to somewhere it fits
		yaw = randf() * TAU
		if _fits(global_position + Vector3(-sin(yaw), 0, -cos(yaw)) * float(B["leap"])):
			break
	target = 0
	_be(LEAP)


## Everybody near this spot is hit, once.
func _strike(at: Vector3, r: float, dmg: float, how: String) -> void:
	for p: Node3D in game.people():
		if _hit.has(p.id) or p.clinging() or flat(p.global_position, at) > r or Bunker.below(p.global_position) or game.shelter_at(p.global_position) != 0 or p.global_position.y - at.y > 6.0:
			continue
		_hit[p.id] = true
		game.hurt_person(p, dmg * angry * float(game.diff["hit"]), at, "The Swallower")
		var away := (p.global_position - at) * Vector3(1, 0, 1)
		away = away.normalized() if away.length() > 0.2 else Vector3(-sin(yaw), 0, -cos(yaw)).rotated(Vector3.UP, 1.3)
		if how == "swallow":
			game.tell("spat", [game.world.on_ground(at + away * 6.5), away * 7.0 + Vector3(0, 6.5, 0)], p.id)
			game.sound("gulp", at + Vector3.UP, 4.0)
		else:
			game.tell("shove", [away * 11.0 + Vector3(0, 5.0, 0)], p.id)


func _flatten(at: Vector3, r: float) -> void:
	for id: int in game.world.trees_near(at, r):
		if game.on_tree(id).is_empty():
			game.knock_down(id, ((game.world.tree_pos[id] - at) * Vector3(1, 0, 1)).normalized())


func _look_round(delta: float) -> void:
	var on := riders()
	if left <= 0.0 and shake == 0 and on.is_empty() or left < -9.0:
		_be(SINK)
		return
	_shake_t -= delta
	if not on.is_empty() or shake != 0:
		if _shake_t <= 0.0:                  # hold on!
			shake = (shake + 1) % 3
			_shake_t = [randf_range(4.2, 5.6) - 0.5 * stage, 1.25, 1.5][shake]
		return
	_shake_t = maxf(_shake_t, 2.4)           # (whoever gets on has a moment first)
	var p: Node3D = null
	var best: float = B["reach"]
	for q: Node3D in game.people():
		if flat(q.global_position, global_position) < best and not Bunker.below(q.global_position) and game.shelter_at(q.global_position) == 0:
			best = flat(q.global_position, global_position)
			p = q
	var look: Node3D = p if p else game.nearest_person(global_position, 90.0)
	if look:
		var d := look.global_position - global_position
		yaw += clampf(wrapf(atan2(-d.x, -d.z) - yaw, -PI, PI), -0.8 * delta, 0.8 * delta)
	_slam_t -= delta
	if p and _slam_t <= 0.0 and best > 4.0:
		var d: Vector3 = (p.global_position + p.moving * 0.5 - global_position) * Vector3(1, 0, 1)
		game.st["boss"]["aim"] = game.world.on_ground(global_position + d)
		game.st["boss"]["left"] = left
		_be(SLAM)
		yaw = atan2(-d.x, -d.z)


# ---------------------------------------------------------------- getting hurt (host)
func take_hit(_dmg: float, _from: Vector3, by: int, _head := false) -> void:
	if _bounce_t <= 0.0 and mode != DYING and mode != DEAD:
		_bounce_t = 5.0
		game.tell("no", ["It just bounces off! Climb it, and chop the glowing spot."], by)


## Somebody who's up there swings their axe.
func chop(p: Node3D, by: int) -> bool:
	if not out() or not p.clinging() or (p.global_position + Vector3(0, 1.62, 0)).distance_to(spot()) > 5.5:          # (their eyes: that's what's next to its skin)
		return false
	var n: int = game.people_nodes.size()
	var dmg: float = float(B["chop"]) * float(game.diff["chop"]) * float(GD.UP_AXE_DMG[game.up(by, "axe")]) * (2.0 if game.up(by, "gold") > 0 else 1.0) / (1.0 + float(B["friends"]) * (n - 1)) / (1.0 + 0.3 * int(game.st["boss"]["won"]))
	var floor_ := max_hp * (2 - stage) / 3.0
	hp = maxf(hp - dmg, floor_)
	game.st["boss"]["hp"] = hp / max_hp
	game.sound("chop", spot(), 2.0, 0.7)
	if hp <= floor_ + 0.01:
		if stage >= 2:
			_be(DYING)
			shake = 0
			game.sound("boss_roar", spot(), 4.0, 0.7)
		else:
			stage += 1
			_be(SINK)
			game.sound("boss_roar", spot(), 3.0, 1.0 + 0.1 * stage)
			game.tell("msg", ["IT DIVES! %s" % ["Once more like that... and once more after that.", "ONE MORE TIME!"][stage - 1], "good"])
	return true


# ---------------------------------------------------------------- over the network, and what you see (every computer)
func show_me(delta: float) -> void:
	if puppet:
		stage = (flags >> 12) & 3
		shake = (flags >> 14) & 3
		var x := (flags & 4095) / 20.0 - 10.0 if mode == LEAP else (flags & 4095) / 4000.0
		if mode != _was or absf(x - prog) > (4.0 if mode == LEAP else 0.4):
			prog = x
		else:
			prog = lerpf(prog + (float(B["speed"]) * (1.0 + 0.12 * stage) * delta if mode == LEAP else 0.0), x, clampf(delta * (3.0 if mode == LEAP else 9.0), 0.0, 1.0))
		if mode == UNDER and _was == UNDER:
			glide(delta)
		else:
			global_position = _net_pos
			yaw = _net_yaw if mode == LEAP or mode != _was else lerp_angle(yaw, _net_yaw, clampf(delta * 8.0, 0.0, 1.0))
	if mode != _was:
		_changed()
		_was = mode
	var here := global_position
	model.show_at({"what": {UNDER: "under", WARN: "warn", LEAP: "leap"}.get(mode, "neck"), "hole": here, "yaw": yaw, "s": prog, "out": 1.0 - prog if mode == SINK else (prog if mode in [WARN, RISE] else 1.0),
		"slam": prog if mode == SLAM else 0.0, "aim": game.st["boss"]["aim"], "shake": shake, "fallen": prog if mode == DYING else (1.0 if mode == DEAD else 0.0), "stage": stage, "speed": speed_now, "sink": prog * 4.5 if mode == DEAD else 0.0}, delta)
	if mode in [UNDER, WARN] and (speed_now > 0.5 or mode == WARN):
		Sfx.loop3d("quake", "quake", here, 2.0 if mode == WARN else -3.0, 1.15 if mode == WARN else 1.0)
	if shake != _was_shake:
		_was_shake = shake
		if shake > 0:
			Sfx.play3d("boss_roar", model.c[0], 1.0 if shake == 2 else -4.0, 1.25)
	# the ground shakes, wherever you are
	var me: Node3D = game.me
	if me == null or Bunker.below(me.global_position):
		return
	var d: float = flat(me.global_position, here)
	if mode in [UNDER, WARN] and speed_now > 0.5 or mode in [WARN, RISE]:
		me.shake(clampf(1.0 - d / 45.0, 0.0, 0.55 if mode == UNDER else 0.9))
	if mode == LEAP and not _loud and prog >= model.arch:
		_loud = true
		_thud(here + Vector3(-sin(yaw), 0, -cos(yaw)) * float(B["leap"]))
	if mode == SLAM and not _loud and prog >= 0.54:
		_loud = true
		_thud(game.st["boss"]["aim"])
	if mode == DYING and not _loud and prog >= 0.7:
		_loud = true
		_thud(here + model.fwd * 12.0)


func _changed() -> void:
	_loud = false
	if mode in [LEAP, RISE]:
		_thud(global_position)
		Sfx.play3d("boss_roar", global_position + Vector3(0, 6, 0), 4.0, randf_range(0.92, 1.05))
	elif mode == SLAM:
		Sfx.play3d("boss_roar", model.c[0], -2.0, 1.4)


func _thud(at: Vector3) -> void:
	at = game.world.on_ground(at)
	Sfx.play3d("giant_step", at, 8.0, 0.55)
	game.fx.earth(at)
	if game.me:
		game.me.shake(clampf(2.4 - flat(game.me.global_position, at) / 26.0, 0.0, 2.0))
