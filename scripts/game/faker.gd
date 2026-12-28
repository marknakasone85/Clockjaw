extends "res://scripts/game/foe.gd"
## A fake tree: it stands there looking just like a tree until somebody walks too close.

enum { ROOTED, WAKE, CHASE, BACK, DOWN }
const Model := preload("res://scripts/game/faker_model.gd")
const F := GD.FAKER

var model: Model
var left := 0.0
var hit_t := 0.0
var swing := 0.0
var bored := 0.0
var goal := Vector3.ZERO
var _swung := false
var _was := -1


func _init() -> void:
	set_physics_process(false)


func start(g: Node, id: int, at: Vector3, is_puppet: bool) -> void:
	radius = F["radius"]
	height = F["height"]
	max_hp = F["hp"]
	hp = max_hp
	setup(g, id, "faker", at, is_puppet)
	collision_layer = 1 | 4                  # (you bump into it like any tree)
	var cs := CollisionShape3D.new()
	var sh := CapsuleShape3D.new()
	sh.radius = 0.36
	sh.height = 2.2
	cs.shape = sh
	cs.position.y = 1.1
	add_child(cs)
	hit_box(0.55, F["height"])
	yaw = fmod(id * 1.93, TAU)
	model = Model.new()
	model.setup(id, game.world.ground)
	add_child(model)


func think(delta: float) -> void:
	t += delta
	hit_t -= delta
	left -= delta
	flags = 1 if swing > 0.0 else 0
	if swing > 0.0:
		swing += delta / 0.6
		if swing >= 0.45 and not _swung:
			_swung = true
			var p := _near(F["reach"] + 0.7)
			if p:
				game.hurt_person(p, float(F["hit"]) * float(game.diff["hit"]), global_position, "a fake tree")
				game.sound("claw", p.global_position + Vector3.UP)
		if swing >= 1.0:
			swing = 0.0
	match mode:
		ROOTED:
			speed_now = 0.0
			if _near(F["wake"]):
				wake()
		WAKE:
			speed_now = 0.0
			var p := _near(20.0)
			if p:
				face(p.global_position - global_position, delta, 4.0)
			if left <= 0.0:
				mode = CHASE
				bored = 0.0
		CHASE:
			var p := _near(F["lose"])
			bored = 0.0 if p else bored + delta
			if p == null:
				step(Vector3.ZERO, delta)
				if bored > 3.0:
					mode = BACK
					left = 14.0
					var a := randf() * TAU
					goal = global_position + Vector3(cos(a), 0, sin(a)) * randf_range(8.0, 16.0)
				return
			if walk_to(p.global_position, F["speed"] if swing <= 0.0 else 1.0, delta) < F["reach"] and hit_t <= 0.0 and swing <= 0.0:
				swing = 0.001
				_swung = false
				hit_t = F["every"]
				game.sound("swipe", global_position + Vector3(0, 2, 0))
		BACK:
			if _near(8.0):
				mode = CHASE
			elif walk_to(goal, 2.2, delta) < 1.0 or left <= 0.0:
				if game.world.trees_near(global_position, 1.6).is_empty():
					mode = ROOTED                # and it's a tree again
				else:
					goal = global_position + Vector3(randf_range(-6, 6), 0, randf_range(-6, 6))
					left = 6.0
		DOWN:
			if left <= 0.0:
				game.remove_foe(self)


func _near(r: float) -> Node3D:
	var best: Node3D = null
	for p: Node3D in game.people():
		var d := flat(p.global_position, global_position)
		if d < r and game.reachable(p) and p.global_position.y - global_position.y < 4.0:
			r = d
			best = p
	return best


func wake() -> void:
	if mode == ROOTED:
		mode = WAKE
		left = 0.75
		game.sound("faker", global_position + Vector3(0, 2, 0), 3.0)


func hear(at: Vector3, what: String, _who: int) -> void:
	if mode == ROOTED and what == "chop" and flat(at, global_position) < 9.0:
		wake()


func take_hit(dmg: float, _from: Vector3, by: int, head := false) -> void:
	if mode == DOWN:
		return
	dmg *= 1.6 if head else 1.0
	hp -= dmg
	game.sound("chop", global_position + Vector3(0, 1.5, 0), -4.0, 0.8)
	if hp <= 0.0:
		mode = DOWN
		left = 5.0
		collision_layer = 0
		game.faker_down(self, by)
	elif mode == ROOTED:
		wake()
	elif mode == BACK:
		mode = CHASE


func show_me(delta: float) -> void:
	if puppet:
		glide(delta)
	if mode == DOWN and collision_layer != 0:
		collision_layer = 0
	if mode == DOWN and has_node("Hit"):
		get_node("Hit").queue_free()
		get_node("Hit").name = "Gone"
	if _was != mode and mode == DOWN:
		Sfx.play3d("tree_fall", global_position + Vector3(0, 3, 0))
	_was = mode
	model.show_at(global_position, yaw, {"awake": mode in [WAKE, CHASE, BACK], "swing": flags & 1 != 0, "speed": speed_now, "down": mode == DOWN}, delta)
