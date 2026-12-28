extends CharacterBody3D
## Anything that walks about and isn't a player: shared by Clockjaw and the fake trees. The host thinks for them
## (think()); everybody else only shows where they are (puppets, moved by apply_net()).

const GD := preload("res://scripts/data/game_data.gd")
const KINDS := ["clockjaw", "faker", "crawler", "copycat", "digger", "watcher", "bonehowl", "bigfoot", "grey", "searchlight", "longlegs", "stag", "worm", "swallower", "pal", "stranger", "zombie", "giant", "hanger", "miner", "stoneman", "bats", "lurker", "borer"]      # (new ones at the END: the index is what's sent)

var game: Node                  # game.gd
var uid := 0
var kind := ""
var hp := 100.0
var max_hp := 100.0
var mode := 0                   # each kind has its own list
var flags := 0
var puppet := false
var yaw := 0.0
var speed_now := 0.0
var radius := 0.4
var height := 1.8
var t := 0.0

var _net_pos := Vector3.ZERO
var _net_yaw := 0.0
var _stuck_t := 0.0
var _stuck_at := Vector3.ZERO
var _dodge_t := 0.0
var _dodge := 1.0
var _spot := Vector3.ZERO         # getting nowhere: see _way()
var _spot_t := 0.0
var _lost := Vector3.ZERO
var _lost_t := 0.0
var _round := Vector3.ZERO
var _round_t := 0.0
var _tries := 0


func setup(g: Node, id: int, k: String, at: Vector3, is_puppet: bool) -> void:
	game = g
	uid = id
	kind = k
	puppet = is_puppet
	name = "Foe%d" % id
	collision_layer = 4
	collision_mask = 0 if is_puppet else 1
	floor_max_angle = deg_to_rad(52.0)
	floor_snap_length = 0.5
	position = at
	_net_pos = at
	_stuck_at = at
	t = randf() * 5.0


## A capsule that only bullets, the axe and the harpoon can hit.
func hit_box(r: float, h: float) -> CollisionShape3D:
	var a := Area3D.new()
	a.name = "Hit"
	a.collision_layer = 4
	a.collision_mask = 0
	a.monitoring = false
	var cs := CollisionShape3D.new()
	var sh := CapsuleShape3D.new()
	sh.radius = r
	sh.height = h
	cs.shape = sh
	cs.position.y = h * 0.5
	a.add_child(cs)
	add_child(a)
	return cs


static func flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


# ---------------------------------------------------------------- walking (host)
## Walk towards `to`, sliding round what's in the way. Returns the distance still to go.
func walk_to(to: Vector3, speed: float, delta: float) -> float:
	var here := global_position
	var dir := _way(to, speed, delta) - here
	dir.y = 0.0
	dir = dir.normalized() if dir.length() > 0.05 else Vector3.ZERO
	for id: int in game.world.trees_near(here + dir * 1.4, 1.7):          # round the trees
		var q: Vector3 = here - game.world.tree_pos[id]
		q.y = 0.0
		if q.length() > 0.01:
			dir += q.normalized() * clampf(1.5 - q.length() * 0.5, 0.0, 1.0) * 0.7
	_stuck_t += delta
	if _stuck_t > 1.0:
		if here.distance_to(_stuck_at) < 0.5 and speed > 0.5:
			_dodge_t = 0.8
			_dodge = 1.0 if randf() < 0.5 else -1.0
		_stuck_t = 0.0
		_stuck_at = here
	if _dodge_t > 0.0:
		_dodge_t -= delta
		dir = dir.rotated(Vector3.UP, _dodge * 1.4)
	dir = dir.normalized() if dir.length() > 0.05 else Vector3.ZERO
	step(dir * speed, delta)
	if dir != Vector3.ZERO:
		face(dir, delta)
	return flat(here, to)


## Where to walk now to get there. Normally straight at it; but if it's been in the same few metres for a while (inside a
## cabin, behind a hut), off to one side first, further each time. If that goes on for long, and nobody's looking, it's
## simply out of there.
func _way(to: Vector3, speed: float, delta: float) -> Vector3:
	var here := global_position
	if speed < 0.5 or flat(here, to) < 3.5:
		_round_t = 0.0
		_spot_t = 0.0
		_lost_t = 0.0
		return to
	if flat(here, _spot) > 2.6:
		_spot = here
		_spot_t = 0.0
	if flat(here, _lost) > 7.0:
		_lost = here
		_lost_t = 0.0
		_tries = 0
	_spot_t += delta
	_lost_t += delta
	if _round_t > 0.0:
		_round_t -= delta
		if flat(here, _round) > 1.0:
			return _round
		_round_t = 0.0
	if _spot_t > 1.8:
		_spot_t = 0.0
		_tries += 1
		var a := atan2(to.x - here.x, to.z - here.z) + (1.0 if _tries % 2 == 0 else -1.0) * randf_range(0.9, 2.9)
		_round = here + Vector3(sin(a), 0, cos(a)) * (3.5 + 1.2 * mini(_tries, 6))
		_round_t = 1.4 + 0.3 * mini(_tries, 6)
		return _round
	if _lost_t > 13.0 and game.nearest_person(here, 14.0) == null and not game.watched(here + Vector3(0, 1, 0)):
		_lost_t = 0.0
		global_position = game.free_spot(here, 0.6, 3.0, 18.0) + Vector3(0, 0.1, 0)
		velocity = Vector3.ZERO
	return to


func step(v: Vector3, delta: float) -> void:
	velocity.x = move_toward(velocity.x, v.x, delta * 18.0)
	velocity.z = move_toward(velocity.z, v.z, delta * 18.0)
	velocity.y = 0.0 if is_on_floor() else velocity.y - 20.0 * delta
	move_and_slide()
	speed_now = Vector2(velocity.x, velocity.z).length()
	var g: float = game.world.ground(global_position.x, global_position.z)
	if global_position.y < g - 1.0:
		global_position.y = g + 0.1


func face(dir: Vector3, delta: float, quick := 7.0) -> void:
	if Vector2(dir.x, dir.z).length() > 0.01:
		yaw = lerp_angle(yaw, atan2(-dir.x, -dir.z), clampf(delta * quick, 0.0, 1.0))


# ---------------------------------------------------------------- over the network
func to_net(a: PackedFloat32Array) -> void:
	var p := global_position
	for v: float in [float(uid), float(KINDS.find(kind)), p.x, p.y, p.z, yaw, float(mode), float(flags), hp / max_hp]:
		a.append(v)


func apply_net(p: Vector3, y: float, m: int, f: int, h: float) -> void:
	if global_position.distance_to(p) > 9.0:
		global_position = p
	_net_pos = p
	_net_yaw = y
	mode = m
	flags = f
	hp = h * max_hp


func glide(delta: float) -> void:
	var before := global_position
	global_position = global_position.lerp(_net_pos, clampf(delta * 10.0, 0.0, 1.0))
	yaw = lerp_angle(yaw, _net_yaw, clampf(delta * 10.0, 0.0, 1.0))
	speed_now = lerpf(speed_now, Vector2(global_position.x - before.x, global_position.z - before.z).length() / maxf(delta, 0.001), 0.2)


func think(_delta: float) -> void:
	pass


func show_me(_delta: float) -> void:
	pass


## A noise it could hear (the host works out who's near enough).
func hear(_at: Vector3, _what: String, _who: int) -> void:
	pass


func take_hit(_dmg: float, _from: Vector3, _by: int, _head := false) -> void:
	pass


## Did a bullet that ended here hit its head?
func is_head(end: Vector3) -> bool:
	return end.y > global_position.y + 1.4 and end.y < global_position.y + 2.4
