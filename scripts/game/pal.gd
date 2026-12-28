extends "res://scripts/game/foe.gd"
## Bigfoot, when he's somebody's friend: the prize for learning all 13 secrets in the creature book. He walks with you,
## fights the creatures that come for you, and carries wood. Fighting makes him tired: then he sits down for a while.
## His tricks: he throws rocks, V sends him to fetch scrap, and holding E gets you up on his shoulders (then he goes where
## you walk; his big soft feet make no noise).
## Nobody can hurt him, and he's as scared of Clockjaw as you are.

enum { FOLLOW, FIGHT, REST, HAPPY, FETCH, CARRY }
const Model := preload("res://scripts/game/beast_model.gd")
const Beast := preload("res://scripts/game/beast.gd")
const Faker := preload("res://scripts/game/faker.gd")
const Bunker := preload("res://scripts/game/bunker.gd")
const P := GD.PAL
## flags: 1 hitting, 2 pleased, 4 sitting down or hiding, 8 carrying wood

var model: Model
var owner_id := 0
var left := 0.0
var hit_t := 0.0
var swing := 0.0
var foe: Node3D = null
var _swung := false
var _look_t := 0.0
var _logs: Node3D
var _low := 0.0
var rock_t := 0.0
var heap := -1                    # the heap of scrap he's after
var found := 0                   # and what he's bringing back
var _sniff := 0.0


func _init() -> void:
	set_physics_process(false)


func start(g: Node, id: int, at: Vector3, is_puppet: bool) -> void:
	radius = 0.7
	height = 2.6
	max_hp = P["energy"]
	hp = max_hp
	setup(g, id, "pal", at, is_puppet)
	collision_layer = 0                      # (you never get stuck on him)
	var cs := CollisionShape3D.new()
	var sh := CapsuleShape3D.new()
	sh.radius = 0.45
	sh.height = 1.9
	cs.shape = sh
	cs.position.y = 0.95
	add_child(cs)
	model = Model.new()
	model.setup("bigfoot", game.world.ground)
	add_child(model)
	_dress(model)


## A red scarf, so nobody takes him for the wild one, and room for logs on his back.
func _dress(m: Model) -> void:
	var red := StandardMaterial3D.new()
	red.albedo_color = Color(0.62, 0.06, 0.05)
	red.roughness = 1.0
	var scarf := MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = 0.2
	t.outer_radius = 0.36
	scarf.mesh = t
	scarf.material_override = red
	scarf.position = Vector3(0, -0.02, 0.0)
	(m._b["head"] as Node3D).add_child(scarf)
	var end := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.17, 0.5, 0.05)
	end.mesh = bm
	end.material_override = red
	end.position = Vector3(0.14, -0.26, -0.36)
	end.rotation = Vector3(0.25, 0, 0.12)
	(m._b["head"] as Node3D).add_child(end)
	_logs = Node3D.new()
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.36, 0.24, 0.13)
	wood.roughness = 1.0
	for i in 6:
		var l := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = 0.1
		c.bottom_radius = 0.1
		c.height = 1.25
		c.radial_segments = 9
		l.mesh = c
		l.material_override = wood
		l.rotation.z = PI * 0.5
		l.position = Vector3(0.05 * sin(i * 2.0), 0.42 + 0.19 * (i % 3), 0.62 + 0.18 * (i / 3))
		_logs.add_child(l)
	(m._b["torso"] as Node3D).add_child(_logs)
	_logs.visible = false


# ---------------------------------------------------------------- thinking (host)
func think(delta: float) -> void:
	t += delta
	hit_t -= delta
	rock_t -= delta
	left -= delta
	if swing > 0.0:
		swing += delta / 0.55
		if swing >= 0.45 and not _swung:
			_swung = true
			_land()
		if swing >= 1.0:
			swing = 0.0
	var who: Node3D = game.people_nodes.get(owner_id)
	var wood: int = int(game.vit.get(owner_id, {}).get("pal", 0))
	flags = (1 if swing > 0.0 else 0) | (2 if mode == HAPPY else 0) | (4 if mode == REST or (mode in [FOLLOW, CARRY] and _afraid()) else 0) | (8 if wood > 0 else 0)
	if who == null:
		return
	if who.on_pal and mode != CARRY and mode != REST:
		mode = CARRY
		foe = null
	elif mode == CARRY and not who.on_pal:
		mode = FOLLOW
	_look_t -= delta
	if _look_t <= 0.0 and mode in [FOLLOW, FIGHT]:
		_look_t = 0.35
		foe = _find(who)
		if foe and mode == FOLLOW:
			game.sound("roar", global_position + Vector3(0, 2, 0), 1.0, 0.8)
		mode = FIGHT if foe else FOLLOW
	match mode:
		REST:
			step(Vector3.ZERO, delta)
			hp = minf(max_hp, hp + max_hp / float(P["rest"]) * delta)
			if hp >= max_hp or flat(who.global_position, global_position) > 60.0:
				mode = FOLLOW
		HAPPY:
			step(Vector3.ZERO, delta)
			face(who.global_position - global_position, delta, 5.0)
			if left <= 0.0:
				mode = FOLLOW
		FIGHT:
			if not is_instance_valid(foe) or not game.foes.has(foe.uid):
				foe = null
				mode = FOLLOW
			elif rock_t <= 0.0 and flat(foe.global_position, global_position) > 6.0 and flat(foe.global_position, global_position) < float(P["rock_far"]):
				_throw_rock()
			elif walk_to(foe.global_position, P["run"] if swing <= 0.0 else 1.0, delta) < float(P["reach"]) + foe.radius:
				if swing <= 0.0 and hit_t <= 0.0:
					swing = 0.001
					_swung = false
					hit_t = P["every"]
		FETCH: _fetch(who, delta)
		CARRY:                               # wherever they'd walk, he walks; but not towards Clockjaw
			if _afraid():
				step(Vector3.ZERO, delta)
			else:
				var v: Vector3 = who.moving
				step(v, delta)
				if v.length() > 0.3:
					face(v, delta, 6.0)
		_: _follow(who, delta)


## A rock, in a curve, at whatever's coming.
func _throw_rock() -> void:
	rock_t = P["rock_every"]
	swing = 0.001
	_swung = true                            # (it's a throw, not a punch)
	var from := global_position + Vector3(0, 2.4, 0)
	var time := clampf(flat(foe.global_position, global_position) / 17.0, 0.35, 1.3)
	var to: Vector3 = foe.global_position + Vector3(0, minf(foe.height * 0.5, 2.0), 0)
	face(foe.global_position - global_position, 1.0, 10.0)
	game.tell("rock", [from, to, time])
	get_tree().create_timer(time, false).timeout.connect(_rock_hits.bind(foe.uid, to))


func _rock_hits(at_uid: int, to: Vector3) -> void:
	if not is_inside_tree():
		return
	var f: Node3D = game.foes.get(at_uid)
	if f and flat(f.global_position, to) < 2.4 + f.radius:
		f.take_hit(P["rock"], global_position, owner_id)


## "Fetch!": the nearest scrap he can smell. Returns why not ("" = off he goes).
func fetch(who: Node3D) -> String:
	if mode == REST:
		return "He's too tired. Let him sit for a bit."
	if mode == FETCH:
		return "He's already looking for scrap"
	if mode == CARRY or who.on_pal:
		return "Get down first (E)"
	var best: float = P["smells"]
	heap = -1
	for i in game.world.scrap_spots.size():
		var q: Vector3 = game.world.scrap_spots[i]
		if not game.got.has(i) and flat(q, who.global_position) < best and Vector2(q.x, q.z).length() > 5.0:
			best = flat(q, who.global_position)
			heap = i
	if heap < 0:
		return "He can't smell any scrap round here"
	mode = FETCH
	found = 0
	left = 55.0
	_sniff = 0.0
	pat()
	return ""


func _fetch(who: Node3D, delta: float) -> void:
	if found == 0:
		if game.got.has(heap) or left <= 0.0:          # somebody else took it
			mode = FOLLOW
			return
		if walk_to(game.world.scrap_spots[heap], P["run"], delta) < 1.7:
			_sniff += delta
			if _sniff > 0.7:                   # got it
				game.got[heap] = true
				game._lists_dirty = true
				found = randi_range(P["fetch"][0], P["fetch"][1])
				left = 60.0
				game.sound("rummage", global_position, 0.0)
		return
	if Bunker.below(who.global_position):
		step(Vector3.ZERO, delta)
	elif walk_to(who.global_position, P["run"], delta) < 3.2 or left <= 0.0:          # and back to you
		var has := {"scrap": found}
		found = 0
		game._give(owner_id, has)
		if has["scrap"] > 0:
			game.drop_bag(global_position + Vector3(0.8, 0, 0), has)
		mode = HAPPY
		left = 1.4
		pat()


func _follow(who: Node3D, delta: float) -> void:
	hp = minf(max_hp, hp + 1.5 * delta)
	var d := flat(who.global_position, global_position)
	if Bunker.below(who.global_position):          # he waits for you up here
		step(Vector3.ZERO, delta)
		return
	if d > 55.0:                                    # (he knows the forest: he's never far behind)
		for i in 30:
			var a := randf() * TAU
			var at: Vector3 = who.global_position + Vector3(cos(a), 0, sin(a)) * randf_range(15.0, 22.0)
			if maxf(absf(at.x), absf(at.z)) < GD.EDGE - 3.0 and Vector2(at.x, at.z).length() > 7.0 and game.world.trees_near(at, 1.8).is_empty() and not game.watched(at + Vector3(0, 1.5, 0)):
				global_position = game.world.on_ground(at) + Vector3(0, 0.1, 0)
				velocity = Vector3.ZERO
				return
	var inside: bool = game.shelter_at(who.global_position) != 0
	if d > (6.0 if inside else 3.6):
		walk_to(who.global_position, P["walk"] if d < 7.0 else P["run"], delta)
	else:
		step(Vector3.ZERO, delta)
		face(who.global_position - global_position, delta, 2.0)


func _afraid() -> bool:
	return mode in [FOLLOW, CARRY] and game.foes.values().any(func(f: Node3D) -> bool: return f.kind in ["clockjaw", "searchlight"] and flat(f.global_position, global_position) < 26.0)


## Where you sit, up on his shoulders.
func shoulders() -> Vector3:
	return global_position + Vector3(0, 1.42 - _low, 0) + Vector3(sin(yaw), 0, cos(yaw)) * 0.12


## Something that's after his friend.
func _find(who: Node3D) -> Node3D:
	var best: Node3D = null
	var r: float = P["sees"]
	for f: Node3D in game.foes.values():
		var bad: bool = (f is Beast and not f.kind in ["worm", "bigfoot"] and f.mode != Beast.DOWN and not f.hidden and not f.leaving) or (f is Faker and f.mode in [Faker.WAKE, Faker.CHASE])
		if bad and flat(f.global_position, who.global_position) < r and flat(f.global_position, global_position) < r + 8.0:
			r = flat(f.global_position, who.global_position)
			best = f
	return best


func _land() -> void:
	if foe == null or not is_instance_valid(foe) or flat(foe.global_position, global_position) > float(P["reach"]) + foe.radius + 1.2:
		return
	foe.take_hit(P["hit"], global_position, owner_id)
	game.sound("thud", foe.global_position + Vector3.UP, 2.0, 0.8)
	hp -= float(P["tires"])
	if hp <= 0.0:
		hp = 1.0
		mode = REST
		foe = null
		game.tell("msg", ["Bigfoot's tired. He needs to sit down for a bit.", "warn"], owner_id)


func pat() -> void:
	if mode == FOLLOW:
		mode = HAPPY
		left = 1.6
	game.sound("happy", global_position + Vector3(0, 2, 0), 2.0, randf_range(0.93, 1.07))


# ---------------------------------------------------------------- what you see (every computer)
func show_me(delta: float) -> void:
	if puppet:
		glide(delta)
	_low = move_toward(_low, 0.5 if flags & 4 else 0.0, delta * 0.9)
	_logs.visible = flags & 8 != 0
	model.show_at(global_position - Vector3(0, _low, 0), yaw, {"speed": speed_now, "run": mode == FIGHT or speed_now > 4.5, "swing": flags & 1 != 0, "special": flags & 2 != 0, "wind": false, "down": false}, delta)
