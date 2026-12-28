extends "res://scripts/game/clockjaw.gd"
## The Searchlight: an old army searchlight on six insect legs, nearly as tall as Clockjaw. It's deaf, and it sees whatever its lamp shines on.
## Stay out of the light, get behind a tree, or shoot the lamp: that blinds it for a while.

const L := GD.LIGHT
const Body := preload("res://scripts/game/searchlight_model.gd")
var seen_t := 0.0                 # how long somebody's been in its light
var blind := 0.0
var look := 0.0                   # which way the lamp points, to one side of straight ahead (-1.2 to 1.2)
var _see_t := 0.0


func start(g: Node, id: int, at: Vector3, is_puppet: bool) -> void:
	super(g, id, at, is_puppet)
	kind = "searchlight"


func _make_model() -> Model:
	return Body.new()


func hear(_at: Vector3, _what: String, _who: int) -> void:
	pass


func is_head(end: Vector3) -> bool:
	return end.distance_to(model.head_at) < 1.7


func think(delta: float) -> void:
	blind -= delta
	look = 0.85 * sin(t * 0.55) if mode != CHASE else 0.0
	hp = max_hp * clampf(look / 2.4 + 0.5, 0.01, 1.0)          # (nothing hurts it: its health carries the lamp's angle to the others)
	_see_t -= delta
	if _see_t <= 0.0:
		_see_t = 0.2
		if blind <= 0.0:
			_look()
	super(delta)
	flags = flags | (16 if blind > 0.0 else 0)


## Whoever's in the light, and not behind anything.
func _look() -> void:
	var from := model.head_at
	if from == Vector3.ZERO:
		return
	var f := Vector3(-sin(yaw + look), -0.3 if mode != CHASE else -0.1, -cos(yaw + look)).normalized()
	var best: Node3D = null
	var far: float = L["sees"]
	for p: Node3D in game.people():
		var to: Vector3 = p.global_position + Vector3(0, 1.0, 0) - from
		var flat_off := absf(Vector2(f.x, f.z).angle_to(Vector2(to.x, to.z)))
		if to.length() > far or flat_off > float(L["wide"]) * (2.2 if mode == CHASE else 1.0) or not game.reachable(p):
			continue
		var r := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, p.global_position + Vector3(0, 1.0, 0), 1))
		if r.is_empty() or (r["position"] as Vector3).distance_to(p.global_position + Vector3(0, 1.0, 0)) < 0.8:
			far = to.length()
			best = p
	if best == null:
		seen_t = maxf(0.0, seen_t - 0.2)
		return
	seen_t += 0.2
	if mode == CHASE:
		heard_at = best.global_position
		quiet = 0.0
	elif seen_t >= float(L["notice"]) and mode != REST:
		game.met("searchlight")
		heard_at = best.global_position
		_chase()


func take_hit(_dmg: float, _from: Vector3, _by: int, head := false) -> void:
	if head and blind <= 0.0:
		blind = L["blind"]
		game.sound("glass", model.head_at, 8.0, 0.6)
		roar(0.0, 1.3)
		if mode == CHASE:
			_search()


func show_me(delta: float) -> void:
	model.look = look if not puppet else (hp / max_hp - 0.5) * 2.4
	model.dark = flags & 16 != 0
	super(delta)
	var sh := _box.shape as CapsuleShape3D          # what a bullet can hit: its body and the lamp, all in the middle
	sh.height = lerpf(11.0, 6.6, model.crawl)
	sh.radius = 1.3
	_box.position.y = sh.height * 0.5
