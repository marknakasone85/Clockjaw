extends "res://scripts/game/foe.gd"
## Clockjaw. It's blind: it only knows what it hears (hear()). Nothing hurts it.
##   WANDER  walks through the forest, and stands as still as a tree for a while
##   LISTEN  heard something: the ticking stops, it tilts its head and says WAKE UP
##   SEEK    walks to where the noise was
##   CHASE   heard somebody run (or worse) close by: the alarm goes off; drops down and crawls at the last noise, fast
##   SEARCH  nobody's making a noise any more: feels around on the ground
##   LURK    you got into a hut or tree house: it stands over you, listening
##   CRUSH   steps on the hut
##   REST    it's just hit somebody: rears up and screams
##   REACH   you're in a LOW tree house: its face comes down to look in, and then its hand (the far side is out of reach)

enum { WANDER, LISTEN, SEEK, CHASE, SEARCH, LURK, CRUSH, REST, REACH }
const Model := preload("res://scripts/game/clockjaw_model.gd")
const S := GD.CLOCKJAW
const LOUD := ["run", "gun", "chop", "fall", "land", "hammer", "harpoon", "car", "horn", "zip", "plane"]

var model: Model
var goal := Vector3.ZERO
var wait := 3.0
var heard_at := Vector3.ZERO
var quiet := 0.0                  # since it last heard the one it's after
var left := 0.0                   # time left in this state
var hit_t := 0.0
var swing := 0.0
var call_t := 0.0                 # screaming for this much longer
var next_call := 25.0
var next_voice := 12.0
var hut := 0                      # the building it's standing over or stepping on
var pace := 0.0
var lonely := -40.0               # seconds since it was last near anybody (it starts below 0: a quiet first minute)
var reach_t := 0.0                # how long it's been reaching into the elevator
var chased := false               # it's been after somebody since it last gave up
var stamping := false             # its foot is on the way up (and then down)
var _passed := {}                 # hut -> when it last walked by it
var _swung := false
var _box: CollisionShape3D
var _attack := 0.0                # what you see (every computer runs its own)
var _attack_at := Vector3.ZERO
var _crush := 0.0
var _crush_at := Vector3.ZERO
var _stamped := false
var _creak := 3.0
var _woke := -60.0                # when it last said WAKE UP (t)
var _wake_in := 0.0
var _alarm_in := 0.0
var still := 0.0                  # somebody's turned the winding key: he stands still for so long


func _init() -> void:
	set_physics_process(false)


func start(g: Node, id: int, at: Vector3, is_puppet: bool) -> void:
	radius = 1.0
	height = S["height"]
	setup(g, id, "clockjaw", at, is_puppet)
	collision_layer = 0
	collision_mask = 0
	_box = hit_box(0.9, S["height"])
	yaw = randf() * TAU
	goal = at
	next_call = randf_range(18.0, 45.0)
	model = _make_model()
	model.ground = game.world.ground
	model.keep_off = game.world.off_tree
	model.stomp.connect(game.giant_step)
	add_child(model)


func _make_model() -> Model:
	return Model.new()


# ---------------------------------------------------------------- hearing (host)
func hear(at: Vector3, what: String, _who: int) -> void:
	if mode in [CRUSH, REST, REACH] or still > 0.0:
		return
	var d := flat(at, global_position)
	if mode == CHASE:
		heard_at = at
		quiet = 0.0
	elif mode == LURK:
		if what in LOUD:                 # you made a noise in there, with it standing over you
			left = minf(left, 1.2)
			swing = 0.0
			_passed[hut] = -1.0
	elif d < S["near"] and what in LOUD:
		heard_at = at
		_chase()
	elif mode == SEEK or mode == SEARCH:
		heard_at = at
		_be(SEEK)
	else:
		heard_at = at
		_be(LISTEN)
		left = 1.8
		game.sound("clock_chirp", head(), 0.0, randf_range(0.8, 1.1))
		if t - _woke > 9.0:
			_wake_in = 0.5


func _chase() -> void:
	if mode != CHASE:                       # always in this order: WAKE UP, and then the alarm
		if kind == "clockjaw" and t - _woke > 4.0:
			_wake_in = 0.01
			_alarm_in = 0.8
		else:
			roar(2.0, randf_range(0.92, 1.06))
	_be(CHASE)
	chased = true
	quiet = 0.0
	reach_t = 0.0
	hut = 0


func _be(m: int) -> void:
	mode = m


## Its alarm goes off (or the Searchlight shrieks).
func roar(db: float, pitch: float) -> void:
	game.sound("clock_blast" if kind == "clockjaw" else "light_shriek", head(), db, pitch)


func head() -> Vector3:
	return model.head_at if model.head_at != Vector3.ZERO else global_position + Vector3(0, 11, 0)


# ---------------------------------------------------------------- thinking (host)
func think(delta: float) -> void:
	if still > 0.0:
		still -= delta
		mode = WANDER
		swing = 0.0
		speed_now = 0.0
		wait = 2.0
		goal = global_position
		flags = 4                                 # (listening: the ticking's stopped)
		return
	t += delta
	hit_t -= delta
	call_t -= delta
	left -= delta
	flags = (1 if swing > 0.0 else 0) | (2 if call_t > 0.0 else 0) | (4 if mode in [LISTEN, LURK, SEARCH] else 0) | (8 if mode == CRUSH and stamping else 0) | (16 if mode in [LURK, REACH] and game.low(hut) else 0)
	if swing > 0.0:
		swing += delta / 0.8
		if swing >= 0.5 and not _swung:
			_swung = true
			if mode == REACH:
				_land_reach()
			else:
				_land_hit()
		if swing >= 1.0:
			swing = 0.0
	var bad: Vector3 = game.scare_from(global_position)          # The Swallower's head is on a hut here: off it goes
	if bad != Vector3.INF and mode in [WANDER, LISTEN, SEEK, CHASE, SEARCH, LURK, REACH]:
		if mode != WANDER:
			_leave()
		wait = 0.0
		goal = game.world.on_ground(global_position + ((global_position - bad) * Vector3(1, 0, 1)).normalized() * 16.0)
	lonely = 0.0 if game.nearest_person(global_position, 38.0) else minf(lonely + delta, 200.0)
	_voices(delta)
	if _wake_in > 0.0:
		_wake_in -= delta
		if _wake_in <= 0.0:
			_woke = t
			call_t = maxf(call_t, 1.3)
			game.sound("clock_wake", head(), 0.0, randf_range(0.95, 1.04))
	if _alarm_in > 0.0:
		_alarm_in -= delta
		if _alarm_in <= 0.0 and mode == CHASE:
			roar(2.0, randf_range(0.92, 1.06))
	match mode:
		WANDER: _wander(delta)
		LISTEN:
			_turn_to(heard_at, delta, 1.0)
			_go(Vector3.INF, 0.0, delta)
			if left <= 0.0:
				_be(SEEK)
		SEEK:
			if _go(heard_at, S["seek"], delta) < 4.0 or left < -40.0:          # (or it just can't get there)
				_search()
		CHASE: _hunt(delta)
		SEARCH:
			if _go(goal, S["walk"], delta) < 1.5:
				var a := randf() * TAU
				goal = heard_at + Vector3(cos(a), 0, sin(a)) * randf_range(1.0, 6.5)
			_grab(S["touch"])
			if left <= 0.0:
				_leave()
		LURK: _lurk(delta)
		REACH: _reaching(delta)
		CRUSH:
			if not game.builds.has(hut) and not _swung:
				_leave()
				return
			if not stamping:                     # right up to it first
				if _go(game.builds[hut]["pos"], S["seek"], delta) < 3.2 or left <= 0.0:
					stamping = true
					left = 2.6
				return
			_go(Vector3.INF, 0.0, delta)
			if left <= 0.62 and not _swung:
				_swung = true
				game.crush(hut)
			if left <= 0.0:
				_leave()
		REST:
			_go(Vector3.INF, 0.0, delta)
			if left <= 0.0:
				_search()
				left = 3.0


func _voices(delta: float) -> void:
	var p: Node3D = game.nearest_person(global_position, 150.0)
	if p == null:
		return
	next_call -= delta
	next_voice -= delta
	if kind != "clockjaw":
		return
	if next_call <= 0.0 and mode in [WANDER, SEEK]:
		next_call = randf_range(38.0, 80.0)
		call_t = 5.5
		game.sound("clock_wail", head(), 0.0, randf_range(0.85, 1.05))
	elif next_voice <= 0.0 and call_t <= 0.0 and mode in [WANDER, SEEK] and flat(p.global_position, global_position) < 75.0:
		next_voice = randf_range(16.0, 38.0)
		game.sound("clock_voice", head(), 0.0, randf_range(0.8, 0.98))


func _wander(delta: float) -> void:
	if wait > 0.0:                           # as still as a tree
		wait -= delta
		_go(Vector3.INF, 0.0, delta)
		return
	if _go(goal, S["walk"], delta) < 3.0:
		wait = randf_range(3.0, 13.0)
		goal = game.clockjaw_goal(self)
	if kind != "clockjaw":
		return
	for id: int in game.builds:              # a hut in the way: over it, or on it
		var b: Dictionary = game.builds[id]
		if b["kind"] in ["hut", "house"] and flat(b["pos"], global_position) < 4.0 and t - float(_passed.get(id, -99.0)) > 40.0:
			_passed[id] = t
			if randf() < S["crush_pass"]:
				_step_on(id)
				return


func _search() -> void:
	var nest: int = game.shelter_at(heard_at)
	if kind == "clockjaw" and mode != REST and nest != 0 and game.low(nest):          # the noise came from up in a low tree house
		hut = nest
		_be(LURK)
		left = randf_range(4.0, 6.0)
		return
	_be(SEARCH)
	left = S["search"]
	goal = heard_at
	quiet = 0.0


func _leave() -> void:
	if chased:                               # it gave up: whoever it was after has got away
		chased = false
		game.got_away(self)
	_be(WANDER)
	wait = 1.0
	hut = 0
	goal = game.clockjaw_goal(self, true)
	next_call = minf(next_call, 6.0)


func _hunt(delta: float) -> void:
	quiet += delta
	var d := _go(heard_at, float(S["crawl"]) * float(game.diff["crawl"]), delta)
	_grab(S["reach"])
	var safe: int = game.shelter_at(heard_at)
	if safe != 0 and d < (5.0 if not game.low(safe) else 8.0) and kind == "clockjaw":
		hut = safe
		_be(LURK)
		left = randf_range(5.0, 8.0)
		return
	if Vector2(heard_at.x, heard_at.z).length() < CAGE and d < 2.6 and reach_t < 3.5:          # they're in the elevator: it reaches in for a while
		reach_t += delta
		_turn_to(heard_at, delta, 6.0)
		_grab(S["reach"] + 0.8)
		return
	if (d < 2.2 and quiet > 0.8) or quiet > S["lost"] * 4.0:          # (it always gets to the last noise first)
		_search()


## Somebody close enough to grab? (It's blind, but it has hands.)
func _grab(reach: float) -> void:
	if swing > 0.0 or hit_t > 0.0:
		return
	var p: Node3D = _in_reach(reach)
	if p:
		swing = 0.001
		_swung = false
		hit_t = S["every"]


func _in_reach(reach: float) -> Node3D:
	var hands := global_position + Vector3(-sin(yaw), 0, -cos(yaw)) * 2.2
	var best: Node3D = null
	for p: Node3D in game.people():
		if not game.reachable(p):
			continue
		var d := minf(flat(p.global_position, hands), flat(p.global_position, global_position))
		if d < reach:
			reach = d
			best = p
	return best


func _land_hit() -> void:
	var p := _in_reach(S["reach"] + 1.2)
	if p == null:
		return
	game.hurt_person(p, float(S["hit"]) * float(game.diff["hit"]), global_position, "Clockjaw" if kind == "clockjaw" else str(GD.BEASTS["searchlight"]["by"]))
	game.sound("giant_hand", p.global_position, 2.0)
	_be(REST)                               # a moment to get away
	left = 2.6
	call_t = 2.4
	heard_at = p.global_position
	roar(0.0, 0.8)


func _lurk(delta: float) -> void:
	if not game.builds.has(hut):
		_leave()
		return
	var at := _nest()
	if flat(at, global_position) > (_stand_off() if game.low(hut) else 5.5):
		_go(at, S["seek"], delta)
	else:
		_go(Vector3.INF, 0.0, delta)
		_turn_to(at, delta, 1.5)
		if game.low(hut):
			_back_off(at, delta)
	if left <= 0.0:
		var noisy: bool = float(_passed.get(hut, 0.0)) < 0.0
		_passed[hut] = t
		if game.low(hut) and randf() < (1.0 if noisy else float(S["reach_in"])):
			_be(REACH)
			left = 7.0
			_swung = false
			swing = 0.0
			game.tell("reach", [hut])
		elif game.builds[hut]["kind"] in ["hut", "house"] and randf() < (0.95 if noisy else float(S["crush_hunt"])):
			_step_on(hut)
		else:
			_leave()


## The middle of the tree house it's at (or the nearest bit of the bridge).
func _nest() -> Vector3:
	var b: Dictionary = game.builds[hut]
	var at: Vector3 = b["pos"]
	if b["kind"] == "bridge" and not (b.get("line", PackedVector3Array()) as PackedVector3Array).is_empty():
		var l: PackedVector3Array = b["line"]
		var q := Geometry2D.get_closest_point_to_segment(Vector2(heard_at.x, heard_at.z), Vector2(l[0].x, l[0].z), Vector2(l[l.size() - 1].x, l[l.size() - 1].z))
		at = Vector3(q.x, at.y, q.y)
	return at


## How far from the middle of it to stand, so its face is right at the wall.
func _stand_off() -> float:
	return float(GD.BUILD[game.builds[hut]["kind"]].get("room", 0.6)) + 3.4


## Too close to get its head in: it shuffles back.
func _back_off(at: Vector3, delta: float) -> void:
	var away := (global_position - at) * Vector3(1, 0, 1)
	if away.length() < _stand_off() - 0.4:
		var p := global_position + (away.normalized() if away.length() > 0.05 else Vector3(sin(yaw), 0, cos(yaw))) * 3.0 * delta
		p.y = game.world.ground(p.x, p.z)
		global_position = p


## First its face, and then its hand. You've got a moment to get to the far side of the tree, or down the ladder.
func _reaching(delta: float) -> void:
	if not game.builds.has(hut):
		_leave()
		return
	var at := _nest()
	if swing <= 0.0 and not _swung:
		if flat(at, global_position) > _stand_off() + 0.4 and left > 2.0:          # (left only runs down once it's there)
			_go(at, S["seek"], delta)
			left = maxf(left, 2.4)
			quiet += delta
			if quiet > 9.0:
				left = 2.0
			return
		quiet = 0.0
		_back_off(at, delta)
		left = minf(left, 2.4)
		_go(Vector3.INF, 0.0, delta)
		_turn_to(at, delta, 3.0)
		if left <= 0.6:
			swing = 0.001
		return
	_go(Vector3.INF, 0.0, delta)
	_turn_to(at, delta, 3.0)
	if swing <= 0.0:
		_leave()


## Its hand gets as far as just past the middle: anybody on this side is caught.
func _land_reach() -> void:
	var fwd := Vector3(-sin(yaw), 0, -cos(yaw))
	var got: Node3D = null
	var best: float = _stand_off() + float(S["reach_far"])
	for p: Node3D in game.people():
		if game.scared(p.global_position) or not game.low(game.shelter_at(p.global_position)):
			continue
		var to: Vector3 = (p.global_position - global_position) * Vector3(1, 0, 1)
		var ahead := to.dot(fwd)
		if ahead > 0.0 and ahead < best and absf(to.dot(fwd.cross(Vector3.UP))) < 3.0:
			best = ahead
			got = p
	game.sound("giant_hand", global_position + fwd * (_stand_off() + 0.4) + Vector3(0, 3.5, 0), 2.0)
	if got == null:
		game.tell("missed", [])
		return
	game.hurt_person(got, float(S["hit"]) * float(game.diff["hit"]), global_position, "Clockjaw")
	_be(REST)
	left = 3.2
	call_t = 2.4
	heard_at = got.global_position
	roar(0.0, 0.8)


func _step_on(id: int) -> void:
	hut = id
	_be(CRUSH)
	stamping = false
	left = 5.0
	_swung = false
	roar(0.0, 0.7)
	game.warn_hut(id)


# ---------------------------------------------------------------- moving
func _turn_to(at: Vector3, delta: float, quick: float) -> void:
	face(at - global_position, delta, quick)


## It strides over everything except trees (it goes round those) and the elevator. to = INF: stop.
const CAGE := 4.7                 # how close to the middle of the elevator it can come (its hands reach all of the cage)

func _go(to: Vector3, speed: float, delta: float) -> float:
	var here := global_position
	if to != Vector3.INF and Vector2(to.x, to.z).length() < CAGE:          # by the elevator: as near as it can get
		var side := to if Vector2(to.x, to.z).length() > 0.8 else here
		to = (side * Vector3(1, 0, 1)).normalized() * CAGE
	var far := 0.0 if to == Vector3.INF else flat(here, to)
	var want := speed if to != Vector3.INF and far > 0.6 else 0.0
	if want > 0.0:
		var dir := (to - here) * Vector3(1, 0, 1)
		dir = dir.normalized()
		var ahead := here + Vector3(-sin(yaw), 0, -cos(yaw)) * 2.6
		for id: int in game.world.trees_near(ahead, 2.6):
			var q: Vector3 = (ahead - game.world.tree_pos[id]) * Vector3(1, 0, 1)
			if q.length() > 0.01:
				dir += q.normalized() * clampf(1.0 - q.length() / 2.6, 0.0, 1.0) * 0.9
		var c := Vector3(here.x, 0, here.z)
		if c.length() < CAGE + 3.0:                # not over the elevator: round it
			var o := c.normalized()
			var k := clampf((CAGE + 3.0 - c.length()) / 2.6, 0.0, 1.0)
			if dir.dot(o) < 0.0 and flat(here, to) > 2.5:
				var round_it := Vector3(-o.z, 0, o.x)
				dir = dir - o * dir.dot(o) * k + round_it * (1.0 if round_it.dot(to - here) >= 0.0 else -1.0) * k * 0.8
		for b: int in game.builds:                 # round a tree house (unless it's crawling under a high one)
			var h: Dictionary = game.builds[b]
			if not GD.is_treehouse(h["kind"]) or (mode in [CHASE, SEARCH] and h["high"] > 5.5):
				continue
			var wide: float = float(GD.BUILD[h["kind"]]["room"]) + 2.0
			var q: Vector3 = (ahead - h["pos"]) * Vector3(1, 0, 1)
			if q.length() < wide and q.length() > 0.01 and flat(to, h["pos"]) > wide + 0.5:
				dir += q.normalized() * clampf((wide - q.length()) / 2.0, 0.0, 1.0) * 1.1
		for b: int in game.builds:                 # round a bridge, not through it
			var l: PackedVector3Array = game.builds[b].get("line", PackedVector3Array())
			if l.is_empty():
				continue
			var p0 := Vector2(l[0].x, l[0].z)
			var p1 := Vector2(l[l.size() - 1].x, l[l.size() - 1].z)
			var h2 := Vector2(here.x, here.z)
			var t2 := Vector2(to.x, to.z)
			var q2 := Geometry2D.get_closest_point_to_segment(h2, p0, p1)
			var gap := h2.distance_to(q2)
			if gap > 4.2 or gap < 0.3 or Geometry2D.segment_intersects_segment(h2, t2, p0, p1) == null:
				continue
			var off2 := Vector3(h2.x - q2.x, 0, h2.y - q2.y) / gap
			var end := p0 if h2.distance_to(p0) + p0.distance_to(t2) < h2.distance_to(p1) + p1.distance_to(t2) else p1
			var side2 := Vector3(end.x - q2.x, 0, end.y - q2.y).normalized() if end.distance_to(q2) > 0.5 else Vector3(-off2.z, 0, off2.x)
			var k2 := clampf((4.2 - gap) / 2.0, 0.0, 1.0)
			if dir.dot(off2) < 0.0:
				dir = dir - off2 * dir.dot(off2) * k2 + side2 * k2
		for uid2: int in game.foes:
			var o: Node3D = game.foes[uid2]
			if o != self and o.kind in ["clockjaw", "searchlight"] and flat(o.global_position, here) < 9.0:
				dir += ((here - o.global_position) * Vector3(1, 0, 1)).normalized() * 0.8
		var ty := atan2(-dir.x, -dir.z)
		var quick: float = S["turn"] * (2.4 if mode == CHASE else 1.0)
		yaw += clampf(wrapf(ty - yaw, -PI, PI), -quick * delta, quick * delta)
		var off := absf(wrapf(ty - yaw, -PI, PI))
		want *= clampf(1.25 - off * 0.8, 0.12, 1.0)
	pace = move_toward(pace, want, delta * (9.0 if mode == CHASE else 3.0))
	var p := here + Vector3(-sin(yaw), 0, -cos(yaw)) * pace * delta
	p.x = clampf(p.x, -GD.EDGE, GD.EDGE)
	p.z = clampf(p.z, -GD.EDGE, GD.EDGE)
	var q := Vector2(p.x, p.z)
	if q.length() < CAGE - 0.4:
		q = q.normalized() * (CAGE - 0.4)
		p.x = q.x
		p.z = q.y
	p.y = game.world.ground(p.x, p.z)
	global_position = p
	speed_now = pace
	return far


# ---------------------------------------------------------------- what you see and hear (every computer)
func show_me(delta: float) -> void:
	if puppet:
		glide(delta)
	var here := global_position
	here.y = game.world.ground(here.x, here.z)
	if flags & 1 and _attack <= 0.0:
		var p: Node3D = game.nearest_person(here, 9.0)
		_attack = 0.001
		_attack_at = p.global_position if p else here + Vector3(-sin(yaw), 0, -cos(yaw)) * 3.0
	if _attack > 0.0:
		_attack += delta / 0.8
		if _attack >= 1.0:
			_attack = 0.0
	if flags & 8 and not _stamped:
		_crush = 0.001
		var id: int = game.nearest_hut(here)
		_crush_at = game.builds[id]["pos"] if id != 0 else here
	_stamped = flags & 8 != 0
	if _crush > 0.0:
		_crush += delta / 2.6
		if _crush >= 1.0:
			_crush = 0.0
	var low := mode == CHASE or mode == SEARCH or flags & 16 != 0
	model.show_at(here, yaw, {"crawl": low, "mad": mode == CHASE, "attack": _attack, "attack_at": _attack_at, "crush": _crush, "crush_at": _crush_at, "call": flags & 2 != 0, "listen": flags & 4 != 0}, delta)
	var sh := _box.shape as CapsuleShape3D
	sh.height = lerpf(S["height"], 4.6, model.crawl)
	sh.radius = lerpf(0.9, 1.7, model.crawl)
	_box.position.y = sh.height * 0.5
	if low and kind != "clockjaw":
		Sfx.loop3d("hunt%d" % uid, "hum_big", model.head_at, 0.0, 1.0 if mode == CHASE else 0.75)
	elif mode == REACH and kind == "clockjaw":
		Sfx.loop3d("tick%d" % uid, "clock_tick", model.head_at, 3.0, 2.4)          # (very fast, right in your ear)
	elif mode == CHASE:                       # the alarm: faster and higher the closer it is
		var ear := get_viewport().get_camera_3d()
		var d := 40.0 if ear == null else ear.global_position.distance_to(model.head_at)
		Sfx.loop3d("hunt%d" % uid, "clock_hunt", model.head_at, 0.0, lerpf(1.3, 0.86, clampf((d - 5.0) / 40.0, 0.0, 1.0)))
	elif kind == "clockjaw" and (mode == SEARCH or mode == REST or flags & 4 == 0):          # tick, tock: when it stops, it's heard you
		Sfx.loop3d("tick%d" % uid, "clock_tick", model.head_at, 0.0, 1.7 if mode == SEARCH else 1.0)
	_creak -= delta
	if _creak <= 0.0:
		_creak = randf_range(2.5, 8.0)
		Sfx.play3d("creak", model.head_at - Vector3(0, 4, 0), -4.0, 0.6)


func take_hit(_dmg: float, from: Vector3, by: int, _head := false) -> void:          # it doesn't feel a thing, but it heard that
	hear(from, "gun", by)
