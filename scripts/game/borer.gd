extends "res://scripts/game/foe.gd"
## The Iron Digger: the boss at the bottom of the old mine. A digging machine that roots have grown into; it thinks the shift never
## ended. It sleeps among the crystals: every hit with the pickaxe wakes it a little (cave_life.gd: st["deep"]["wake"]).
## Awake, it aims and charges. Get it to charge into one of the big crystals and it's stuck, with the bars over its heart open: that's
## where bullets count. From two thirds down it also goes into the rock: you hear it drilling in the walls, and then it breaks out.
## Beaten, it lies still for a moment: somebody has to pull the lever at its back (OFF), or it starts up again.

enum { SLEEP, WAKE, STALK, AIM, CHARGE, STUCK, DIVE, UNDER, BREAK, ROAR, STOPPED, OFF }
const Model := preload("res://scripts/game/deep_model.gd")
const Caves := preload("res://scripts/game/caves.gd")
const SAYS := ["BACK TO WORK", "THE SHIFT IS NOT OVER", "NOBODY GOES HOME", "ONE MORE MINUTE", "DIG DEEPER", "WHO STOPPED DIGGING?", "LIGHTS OUT. DIG.", "THE ROOTS WANT YOU", "BREAK TIME IS OVER"]          # (sounds_cave.gd says them)

var d: Dictionary
var model: Model
var caves: Caves
var deep: Node
var home := Vector2.ZERO
var prey: Node3D = null
var left := 0.0
var hit_t := 0.0
var goal := Vector2.ZERO
var way := Vector2.ZERO
var stage := 0                    # 0, 1 (it goes into the rock), 2 (roots come out of the floor)
var _path := PackedVector2Array()
var _path_t := 0.0
var _hit := {}
var _say_t := 6.0
var _gone_t := 0.0
var _root_t := 6.0
var _spikes: Array = []           # [where, how long until it comes up]
var _was := -1
var _in := 0.0
var _off := 0.0
var _awake := 0.0
var _beat := 0.0


func start(g: Node, id: int, at: Vector3, is_puppet: bool) -> void:
	d = GD.BEASTS["borer"]
	radius = d["radius"]
	height = d["height"]
	max_hp = float(d["hp"]) * (1.0 + float(d["more"]) * (g.people_nodes.size() - 1)) * {"easy": 0.7, "normal": 1.0, "hard": 1.35}.get(Net.cfg["difficulty"], 1.0)
	hp = max_hp
	setup(g, id, "borer", at, is_puppet)
	collision_layer = 0
	collision_mask = 0
	caves = g.world.caves
	deep = g.deep
	home = Caves.local(at)
	yaw = -PI * 0.5                                  # (it looks towards the tunnel from the lake: to +X)
	var a := Area3D.new()                            # what bullets can hit: its body, and its heart by itself
	a.name = "Hit"
	a.collision_layer = 4
	a.collision_mask = 0
	a.monitoring = false
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(3.6, 3.4, 6.2)
	cs.shape = sh
	cs.position = Vector3(0, 1.7, -0.2)
	a.add_child(cs)
	add_child(a)
	var body := AnimatableBody3D.new()               # you can't walk through it
	body.name = "Solid"
	body.collision_layer = 1
	body.collision_mask = 0
	body.sync_to_physics = false
	body.set_meta("borer", true)
	var cb := CollisionShape3D.new()
	var sb := BoxShape3D.new()
	sb.size = Vector3(2.9, 2.8, 5.2)
	cb.shape = sb
	cb.position = Vector3(0, 1.4, 0)
	body.add_child(cb)
	add_child(body)
	model = Model.new()
	model.roof = func(x: float, z: float) -> float: return caves.ceiling_at(Vector2(x - Caves.ORIGIN.x, z - Caves.ORIGIN.z))
	model.setup("borer", g.world.ground)
	add_child(model)


func after() -> bool:
	return not mode in [SLEEP, OFF, STOPPED]


## Is this spot right at its heart? (From behind, not too far to the side.)
func at_heart(p: Vector3) -> bool:
	var l := (p - global_position).rotated(Vector3.UP, -yaw)
	return l.z > 2.0 and absf(l.x) < 1.25 and l.y > 0.4 and l.y < 3.3


func lever() -> Vector3:
	return global_position + Vector3(0.95, 2.1, 3.3).rotated(Vector3.UP, yaw)


# ---------------------------------------------------------------- thinking (host)
func think(delta: float) -> void:
	t += delta
	hit_t -= delta
	_path_t -= delta
	_say_t -= delta
	var here := Caves.local(global_position)
	var up: Array = game.people().filter(func(p: Node3D) -> bool: return caves.cave_at(p.global_position) == Caves.BIG and Caves.local(p.global_position).distance_to(Caves.local(caves.hall)) < 34.0)
	prey = null
	var best := INF
	for p: Node3D in up:
		var far := here.distance_to(Caves.local(p.global_position))
		if far < best:
			best = far
			prey = p
	_roots(delta, up)
	flags = stage | (4 if _off > 0.0 else 0)
	speed_now = 0.0
	if not mode in [SLEEP, OFF, STOPPED]:
		_gone_t = 0.0 if prey else _gone_t + delta
		if _gone_t > 22.0:                            # everybody's gone: it goes back to its place, and mends
			_be(SLEEP)
			stage = 0
			hp = max_hp
			_stand(home)
			yaw = -PI * 0.5
			game.st["deep"]["wake"] = 0.0
			game.st["deep"]["boss"] = 0
			return
		if _say_t <= 0.0 and mode in [STALK, UNDER]:
			_say_t = randf_range(9.0, 15.0)
			game.tell("speaker", [randi() % 6])
		if hp < max_hp * (0.67 if stage == 0 else 0.34) and stage < 2 and not mode in [STUCK, WAKE, ROAR]:
			stage += 1
			_be(ROAR, 2.4)
			game.sound("machine_wake", global_position + Vector3(0, 2, 0), 8.0, 0.85)
			game.tell("speaker", [5 + stage])
	match mode:
		SLEEP:
			if float(game.st["deep"]["wake"]) >= 1.0:
				_be(WAKE, 3.4)
				game.st["deep"]["boss"] = 1
				game.met("borer")
				game.tell("digger_up", [])
				game.sound("machine_wake", global_position + Vector3(0, 2, 0), 10.0)
		WAKE, ROAR:
			left -= delta
			if prey:
				_turn(prey.global_position, delta, 0.6)
			if left <= 0.0:
				_be(STALK, 2.0)
		STALK:                                       # it rolls towards you, and gets you in its lights
			left -= delta
			if prey == null:
				return
			var to := Caves.local(prey.global_position)
			var facing := _turn(prey.global_position, delta, 1.05 + 0.2 * stage)
			if best > 6.0:
				_roll(to, float(d["walk"]) * (1.0 + 0.25 * stage), delta)
			elif hit_t <= 0.0 and facing > 0.8 and best < float(d["reach"]) + 1.6:          # too close: the drill
				_bite(0.6)
			if left <= 0.0 and facing > 0.93 and best > 5.0:
				_be(AIM, 1.2 - 0.2 * stage)
				game.sound("drill", global_position + Vector3(0, 2, 0), 5.0, 1.25)
			elif left < -7.0:
				_be(DIVE if stage > 0 else AIM, 1.5)
		AIM:
			left -= delta
			if prey and left > 0.35:
				_turn(prey.global_position, delta, 1.5)
			if left <= 0.0:
				way = Vector2(-sin(yaw), -cos(yaw))
				_hit.clear()
				_be(CHARGE, 4.0)
				game.sound("machine_wake", global_position + Vector3(0, 2, 0), 4.0, 1.5)
		CHARGE:
			left -= delta
			var speed := (float(d["run"]) + 1.3 * stage) * float(game.diff["crawl"])
			var next := here + way * speed * delta
			_bite(1.0)
			speed_now = speed
			var nose := here + way * 3.2
			for e: Dictionary in caves.pillars:
				if Caves.local(e["pos"]).distance_to(nose) < float(e["r"]) + 1.5:
					_be(STUCK, float(GD.BORER["stuck"]) - 0.7 * stage)
					game.tell("stuck", [e["pos"] + Vector3(0, 1.8, 0), global_position])
					return
			if caves.inside(next + way * 2.4) < 1.0 or left <= 0.0:
				game.tell("thud", [global_position + Vector3(way.x, 0.6, way.y) * 3.4])
				_stand(here)
				if stage > 0 and randf() < 0.6:
					_be(DIVE, 1.5)                          # it just keeps on going, into the wall
				else:
					_be(STALK, 2.2)
				return
			_stand(next)
		STUCK:
			left -= delta
			if left <= 0.0:
				_be(STALK if stage == 0 else DIVE, 1.6)          # (from two thirds down, straight into the ground with it)
				_stand(Vector2(caves.nearest_free(here - way * 1.5, true)))
		DIVE:                                        # into the rock (or the floor)
			left -= delta
			if left <= 0.0:
				_be(UNDER, randf_range(3.0, 5.0))
				goal = here
		UNDER:                                       # round and round in the walls; you hear where
			left -= delta
			var c := Caves.local(caves.hall)
			var a := (here - c).angle() + delta * 0.75 * (1.0 if uid % 2 == 0 else -1.0)
			var q := c + Vector2.from_angle(a) * 26.0
			global_position = Vector3(q.x + Caves.ORIGIN.x, caves.hall.y + 2.0, q.y + Caves.ORIGIN.z)
			if left <= 0.0 and prey:
				var out := (Caves.local(prey.global_position) - q)          # the nearest bit of wall on the way to you
				for k in 40:
					if caves.inside(q) > 2.2:
						break
					q += out.normalized() * 0.5
				_stand(q)
				yaw = atan2(-out.x, -out.y)
				_be(BREAK, 1.5)
				game.tell("crack", [Vector3(q.x + Caves.ORIGIN.x, caves.floor_at(q) + 1.7, q.y + Caves.ORIGIN.z)])
		BREAK:
			left -= delta
			if left <= 0.0:
				way = Vector2(-sin(yaw), -cos(yaw))
				_hit.clear()
				_be(CHARGE, 3.0)
				game.tell("burst", [global_position + Vector3(0, 1.7, 0)])
		STOPPED:
			left -= delta
			if left <= 0.0:                          # nobody switched it off
				hp = max_hp * float(GD.BORER["back"])
				_be(ROAR, 2.4)
				game.tell("speaker", [8])
				game.sound("machine_wake", global_position + Vector3(0, 2, 0), 9.0)
	hp = minf(hp, max_hp)
	game.st["deep"]["hp"] = snappedf(hp / max_hp, 0.004)


func _be(m: int, time := 0.0) -> void:
	mode = m
	left = time
	var off := m in [DIVE, UNDER]
	(get_node("Hit") as Area3D).collision_layer = 0 if off or m in [OFF, STOPPED] else 4


func _stand(p: Vector2) -> void:
	global_position = caves.world(p)


## Turns towards this. Returns how straight it's looking at it (1 = exactly).
func _turn(at: Vector3, delta: float, quick: float) -> float:
	var want := atan2(global_position.x - at.x, global_position.z - at.z)
	yaw = rotate_toward(yaw, want, quick * delta)
	return cos(angle_difference(yaw, want))


func _roll(to: Vector2, speed: float, delta: float) -> void:
	var here := Caves.local(global_position)
	var next := to
	if not caves.clear(here, to, true):
		if _path_t <= 0.0:
			_path = caves.way(here, to, true)
			_path_t = 1.5
		while not _path.is_empty() and here.distance_to(_path[0]) < 1.0:
			_path.remove_at(0)
		if _path.is_empty():
			return
		next = _path[0]
	var p := here + (next - here).normalized() * speed * delta
	if caves.open_at(p, true) or not caves.open_at(here, true):
		_stand(p)
		speed_now = speed


## The drill gets whoever's in front of it.
func _bite(k: float) -> void:
	var f := Vector3(-sin(yaw), 0, -cos(yaw))
	for p: Node3D in game.people():
		var o := p.global_position - global_position
		var ahead := o.dot(f)
		if _hit.has(p.id) or ahead < 0.5 or ahead > 4.6 or absf(o.dot(Vector3(f.z, 0, -f.x))) > 1.75 or absf(o.y) > 3.0:
			continue
		_hit[p.id] = true
		hit_t = d["every"]
		game.hurt_person(p, float(d["hit"]) * k * float(game.diff["hit"]), global_position, d["by"])
		var side := Vector3(f.z, 0, -f.x) * (1.0 if o.dot(Vector3(f.z, 0, -f.x)) > 0.0 else -1.0)
		game.tell("shove", [side * 9.0 + Vector3(0, 4.0, 0)], p.id)
	if mode == STALK and hit_t > 0.0:
		_hit.clear()


## At the end: roots that come up through the floor, right where you were standing.
func _roots(delta: float, up: Array) -> void:
	for i in range(_spikes.size() - 1, -1, -1):
		_spikes[i][1] -= delta
		if _spikes[i][1] <= 0.0:
			var at: Vector3 = _spikes[i][0]
			_spikes.remove_at(i)
			for p: Node3D in game.people():
				if flat(p.global_position, at) < 1.35 and absf(p.global_position.y - at.y) < 1.6:
					game.hurt_person(p, float(GD.BORER["root"]) * float(game.diff["hit"]), at, d["by"])
	if stage < 2 or not mode in [STALK, AIM, UNDER]:
		return
	_root_t -= delta
	if _root_t <= 0.0:
		_root_t = 2.9
		for p: Node3D in up:
			var at := caves.world(Caves.local(p.global_position))
			_spikes.append([at, 1.15])
			game.tell("root", [at])


## Pulled the lever. Out it goes.
func switch_off() -> void:
	if mode == STOPPED:
		_be(OFF)
		_off = 1.0


# ---------------------------------------------------------------- bullets
func take_hit(dmg: float, from: Vector3, by: int, head := false) -> void:
	if mode in [OFF, STOPPED, DIVE, UNDER]:
		return
	if mode == SLEEP:
		game.st["deep"]["wake"] = minf(1.0, float(game.st["deep"]["wake"]) + float(GD.BORER["gun"]))
		return
	if mode == STUCK and head:                       # (head: whoever shot says it was the heart)
		game.sound("squelch", global_position + Vector3(0, 1.8, 0), 3.0, 0.5)
	else:
		dmg *= float(GD.BORER["armour"])
	hp -= dmg
	if hp <= 0.0:
		hp = 1.0
		_be(STOPPED, GD.BORER["stop"])
		_settle()
		_spikes.clear()
		game.tell("stopped", [])
		game.sound("machine_wake", global_position + Vector3(0, 2, 0), 6.0, 0.5)


## Its lever mustn't end up in the rock, wherever it was beaten (it breaks out of the wall with its back still in it): then nobody could ever
## switch it off. It turns as little as it can.
func _settle() -> void:
	var here := Caves.local(global_position)
	if not caves.open_at(here, true):
		here = Vector2(caves.nearest_free(here, true))
		_stand(here)
	var was := yaw
	var best := -INF
	var turn := was
	for k in 17:
		yaw = was + ceilf(k / 2.0) * TAU / 16.0 * (1.0 if k % 2 == 0 else -1.0)
		var l := Caves.local(lever())
		var room := minf(caves.inside(l), 1.1)
		if range(12).any(func(i: int) -> bool: return caves.open_at(l + Vector2.from_angle(i * TAU / 12.0) * 1.5)):
			room += 1.0
		if room > best + 0.01:
			best = room
			turn = yaw
		if best >= 2.1:
			break
	yaw = turn


func struck(dmg: float, from: Vector3, by: int) -> void:
	take_hit(dmg * 1.3, from, by, at_heart(from + (global_position - from).normalized() * 1.5) or at_heart(from))


func burn(by: int) -> void:
	take_hit(5.0, global_position, by, mode == STUCK)


func is_head(end: Vector3) -> bool:
	return at_heart(end)


# ---------------------------------------------------------------- what you see
func show_me(delta: float) -> void:
	if puppet:
		glide(delta)
		stage = flags & 3
	if mode != _was:
		_was = mode
		_in = 0.0
		if mode == OFF:
			deep.lights_on()
	_in += delta
	var eye: Vector3 = game.me.cam.global_position if game.me else global_position
	var hid: bool = mode == UNDER or (mode == DIVE and _in > 1.4)
	model.visible = eye.distance_to(global_position) < 110.0 and not hid and not (game.death != null and self in game.death._hidden)
	(get_node("Solid") as Node3D).rotation.y = yaw
	(get_node("Hit") as Node3D).rotation.y = yaw
	((get_node("Solid") as Node3D).get_child(0) as CollisionShape3D).disabled = mode in [DIVE, UNDER, BREAK]
	if mode == UNDER:
		Sfx.loop3d("borer", "drill_far", global_position, 6.0)
		if game.me and randf() < delta * 5.0:
			game.fx.dust(global_position + Vector3(0, 2.0, 0))
		return
	if not mode in [SLEEP, OFF, STOPPED]:
		Sfx.loop3d("borer", "drill", global_position + Vector3(0, 1.8, 0), 0.0 if mode in [AIM, CHARGE, BREAK] else -8.0, 1.2 if mode == CHARGE else 0.75)
		if game.me and mode in [CHARGE, BREAK]:
			game.me.shake(clampf(0.7 - eye.distance_to(global_position) / 40.0, 0.0, 0.7))
	elif mode == SLEEP:
		Sfx.loop3d("borer", "clock_tick", global_position + Vector3(0, 2.0, 0), -6.0, 0.7)
	if not model.visible:
		return
	var stir: float = game.st["deep"]["wake"]
	_awake = move_toward(_awake, 1.0 if not mode in [SLEEP, OFF, STOPPED] else (0.3 * stir if mode == SLEEP else 0.0), delta * 0.8)
	model.beats = move_toward(model.beats, 0.0 if mode == OFF else (0.25 if mode in [SLEEP, STOPPED] else 1.0), delta * 0.5)
	var f := Vector3(-sin(yaw), 0, -cos(yaw))
	var at := global_position
	var tilt := 0.0
	if mode == DIVE:                                 # nose down, and into the ground
		var k := smoothstep(0.0, 1.5, _in)
		at += f * 2.0 * k - Vector3(0, 4.6 * k * k, 0)
		tilt = -0.75 * smoothstep(0.0, 0.6, _in)
	elif mode == BREAK:
		at -= f * 5.5 * (1.0 - smoothstep(0.9, 1.5, _in))
	model.show_at(at, yaw, {"awake": _awake, "spin": 1.0 if mode in [AIM, CHARGE, DIVE, BREAK] else (0.2 if mode in [STALK, ROAR, WAKE] else 0.0),
		"gape": 1.0 if mode in [ROAR, WAKE] or mode == STALK and sin(t * 0.9 + _in) > 0.55 else 0.0, "open": 1.0 if mode in [STUCK, STOPPED, OFF] else 0.0,
		"rage": 0.4 * stage + (0.3 if mode in [AIM, CHARGE] else 0.0), "tilt": tilt, "down": mode in [STOPPED, OFF], "off": mode == OFF, "lever": 1.0 if mode == OFF else 0.0,
		"aim": prey.global_position + Vector3(0, 1.0, 0) if is_instance_valid(prey) and prey else (game.me.global_position + Vector3(0, 1.0, 0) if game.me and eye.distance_to(global_position) < 9.0 else at + f * 4.0)}, delta)
