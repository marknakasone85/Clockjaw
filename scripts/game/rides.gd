extends Node3D
## The mine cart and the rowing boat. You ride on your own computer (like a zip line): there's always a cart at both stations and a
## boat at every landing, so nobody can take the last one. The others only see you sitting in it (two bits of player.to_net()).

const GD := preload("res://scripts/data/game_data.gd")
const Caves := preload("res://scripts/game/caves.gd")
const Look := preload("res://scripts/game/cave_look.gd")

var p: Node3D                     # the player it belongs to
var game: Node
var on := ""                      # "", "cart" or "boat"
var s := 0.0                      # cart: metres along the rails
var dir := 1.0                    # ... and which way it goes
var v := 0.0
var lean := 0.0
var heading := 0.0                # boat
var brake := false                # there's a sharp turn coming (hud.gd says so)
var row := 0.0                    # how hard you're rowing, for the oars
var _tip := 0.0
var _node: Node3D
var _kind := ""
var _t := 0.0
var _stroke := 0.0
var _spark := 0.0
var _at := Vector2.ZERO


func _caves() -> Caves:
	return game.world.caves


func start(what: String, which: int) -> void:
	var c := _caves()
	if on != "" or c == null:
		return
	p.stop_building()
	p.drop_rope()
	p.climbing = 0
	on = what
	v = 0.0
	_tip = 0.0
	if what == "cart":
		s = 2.4 if which == 0 else c.rail.size() - 3.4
		dir = 1.0 if which == 0 else -1.0
		var f := _along(s) * dir
		p.yaw = atan2(-f.x, -f.z)
		p.pitch = -0.08
		Sfx.play3d("cart_hit", p.global_position)
	else:
		var l: Dictionary = c.landings[which]
		_at = Caves.local(l["boat"])
		var out: Vector3 = (l["boat"] - l["pos"]) * Vector3(1, 0, 1)
		heading = atan2(-out.x, -out.z)
		p.yaw = heading
		p.pitch = -0.1
		Sfx.play3d("splash", l["boat"], -8.0, 1.3)


## Which way the rails go here.
func _along(at: float) -> Vector3:
	var r: PackedVector3Array = _caves().rail
	var i := clampi(int(at), 0, r.size() - 2)
	return (r[i + 1] - r[i]).normalized()


func _on_rail(at: float) -> Vector3:
	var r: PackedVector3Array = _caves().rail
	var i := clampi(int(at), 0, r.size() - 2)
	return r[i].lerp(r[i + 1], clampf(at - i, 0.0, 1.0))


## How sharply they turn (1 / the radius; more than 0 = to the left, going up the list).
func _bend(at: float) -> float:
	var a := _along(at - 2.0)
	var b := _along(at + 2.0)
	return angle_difference(atan2(-a.x, -a.z), atan2(-b.x, -b.z)) / 4.0


## Moves you (player._physics_process). Returns false if you're not in anything.
func move(delta: float, can: bool) -> bool:
	if on == "":
		return false
	if game.my()["dead"] or not Caves.here(p.global_position) and _t > 0.5:
		leave()
		return false
	_t += delta
	var i := Input.get_vector("left", "right", "forward", "back") if can else Vector2.ZERO
	if on == "cart":
		_cart(delta, i)
	else:
		_boat(delta, i, can)
	p.velocity = Vector3.ZERO
	if can and on != "" and _t > 0.4 and (Input.is_action_just_pressed("use") or Input.is_action_just_pressed("jump")):
		get_out()
	return true


func _cart(delta: float, i: Vector2) -> void:
	var r: PackedVector3Array = _caves().rail
	var k: Dictionary = GD.CART
	var before := _along(s) * dir
	var left := (r.size() - 1.2 - s) if dir > 0.0 else s - 0.2
	var acc := -before.y * 9.0 - v * 0.05
	if i.y < -0.2 and v < float(k["push"]):
		acc += 4.6
	if i.y > 0.2:
		acc -= float(k["brake"])
		if v > 2.0 and fmod(_t, 0.12) < delta:
			game.fx.impact(p.global_position + Vector3(0.4, 0.05, 0), Vector3.UP, "spark")
	v = clampf(v + acc * delta, 0.0, float(k["top"]))
	v = minf(v, sqrt(maxf(0.0, 2.0 * 7.0 * maxf(0.0, left - 1.2))) + 0.6)
	if v < 0.05 and i.y > -0.2:
		v = 0.0
	s += dir * v * delta
	# the turns: too fast, and it tips. Leaning into them (A and D) helps
	lean = move_toward(lean, i.x, delta * 4.0)
	var side := v * v * _bend(s) * dir              # (more than 0: the turn's to the left)
	var hard := absf(side) - (4.0 * absf(lean) if signf(-lean) == signf(side) and absf(lean) > 0.3 else 0.0)
	var grip: float = k["grip"]
	brake = false
	for m: float in [4.0, 8.0, 13.0, 18.0]:
		if absf(_bend(s + dir * m)) * v * v > grip * 0.92 and m < v * 1.7 + 3.0:
			brake = true
	if hard > grip * 0.75:
		p.shake(0.35)
		_spark -= delta
		if _spark <= 0.0:
			_spark = 0.06
			game.fx.impact(p.global_position + before.cross(Vector3.UP) * (0.45 if side > 0.0 else -0.45) + Vector3(0, 0.12, 0), Vector3.UP, "spark")
	_tip = clampf(_tip + (hard / grip - 1.0) * delta * 2.4 if hard > grip else _tip - delta * 1.6, 0.0, 1.0)
	if _tip >= 0.42:                               # over it goes
		_tip = 0.0
		v = 1.2
		p.shake(2.0)
		Sfx.play3d("cart_hit", p.global_position, 6.0, 0.7)
		game.do("bumped", 0)
		game.hud.note("Too fast! Brake in the turns (S), and lean into them (A and D).", false)
	var after := _along(s) * dir
	p.yaw = wrapf(p.yaw + angle_difference(atan2(-before.x, -before.z), atan2(-after.x, -after.z)), -PI, PI)
	p.global_position = _on_rail(s) + Vector3(0, -0.02, 0)
	p.moving = after * v
	Sfx.loop3d("cart%d" % p.id, "cart_roll", p.global_position, -14.0 + 15.0 * clampf(v / 12.0, 0.0, 1.0), 0.7 + v * 0.045)
	p._make_noise(clampf(v / 14.0, 0.1, 0.8))
	if left < 1.3 or (left < 2.6 and v < 0.7):
		game.hud.tried("cart")
		get_out()


func _boat(delta: float, i: Vector2, can: bool) -> void:
	var c := _caves()
	var k: Dictionary = GD.BOAT
	var most: float = float(k["quiet"]) if can and Input.is_action_pressed("crouch") else (float(k["fast"]) if can and Input.is_action_pressed("sprint") else float(k["row"]))
	v = move_toward(v, most * clampf(-i.y, -0.5, 1.0), delta * (2.2 if absf(i.y) > 0.1 else 1.5))
	heading = wrapf(heading - i.x * delta * 1.15 * (1.0 if i.y < 0.5 else -1.0), -PI, PI)
	p.yaw = wrapf(p.yaw - i.x * delta * 1.15 * (1.0 if i.y < 0.5 else -1.0), -PI, PI)
	var f := Vector2(-sin(heading), -cos(heading))
	var next := _at + f * v * delta
	var nose := next + f * signf(v) * 1.5
	if _deep(next) and _deep(nose):
		_at = next
	else:                                          # bumped into the shore: it slides along it
		var was := v
		v = move_toward(v, 0.0, delta * 9.0)
		for a: float in [0.6, -0.6, 1.2, -1.2]:
			var q := _at + f.rotated(a) * was * delta * 0.7
			if _deep(q) and _deep(q + f.rotated(a) * signf(was) * 1.0):
				_at = q
				heading = rotate_toward(heading, heading - a, delta * 1.2)
				break
	row = move_toward(row, absf(i.y), delta * 3.0)
	_stroke += delta * (1.1 + absf(v) * 0.5) * row
	if row > 0.2 and int(_stroke * 1.4) != int((_stroke - delta * (1.1 + absf(v) * 0.5) * row) * 1.4):
		Sfx.play3d("oar", p.global_position, -9.0 + absf(v) * 2.5, randf_range(0.9, 1.1))
	p.global_position = Vector3(_at.x + Caves.ORIGIN.x, Caves.WATER - 0.55, _at.y + Caves.ORIGIN.z)
	p.moving = Vector3(f.x, 0, f.y) * v
	p._make_noise(clampf(absf(v) / 5.0, 0.0, 0.8))


func _deep(q: Vector2) -> bool:
	return _caves().wet(q) and _caves().inside(q) > 0.6 and _caves().floor_at(q) < Caves.WATER - 0.35


## The landing you could get out at now (-1 = none).
func landing() -> int:
	var c := _caves()
	for i in c.landings.size():
		if on == "boat" and Vector2(p.global_position.x, p.global_position.z).distance_to(Vector2(c.landings[i]["boat"].x, c.landings[i]["boat"].z)) < 3.8:
			return i
	return -1


## E (or Space): out, if there's somewhere to stand.
func get_out() -> void:
	var c := _caves()
	if on == "cart":
		var end := s < 4.5 or s > c.rail.size() - 6.0
		var at := p.global_position + Vector3(0, 0.25, 0)
		if end:                                     # onto the platform
			var q := Vector2(c.nearest_free(Caves.local(_on_rail(s) + _along(s).cross(Vector3.UP) * (1.9 if s < 5.0 else -1.9))))
			at = c.world(q, 0.1)
		elif v > 5.0:
			game.hud.note("Slow down first! (S)", false)
			return
		leave()
		p.global_position = at
	elif on == "boat":
		var i := landing()
		if i < 0:
			game.hud.note("Row to a landing to get out", false)
			return
		var l: Dictionary = c.landings[i]
		var d: Vector3 = ((l["pos"] - l["boat"]) * Vector3(1, 0, 1)).normalized()
		leave()
		p.global_position = Vector3(l["boat"].x, Caves.WATER + 0.42, l["boat"].z) + d * 1.7
		if i == 1:
			game.hud.tried("lake")
	p.velocity = Vector3.ZERO


func leave() -> void:
	on = ""
	v = 0.0
	_t = 0.0
	brake = false
	Sfx.stop_loop("cart%d" % p.id)


## The thing in the lake has tipped your boat over.
func overboard() -> void:
	if on == "boat":
		leave()
		p.global_position.y = Caves.WATER - 0.9
		p.velocity = Vector3(randf_range(-2, 2), 3.0, randf_range(-2, 2))
		p.shake(2.0)


## What's under them (mine or somebody else's).
func show_it(delta: float, what: String) -> void:
	if what != _kind:
		_kind = what
		if _node:
			_node.queue_free()
			_node = null
		if what != "":
			_node = Look.cart_node() if what == "cart" else Look.boat_node()
			_node.top_level = true
			add_child(_node)
	if _node == null:
		return
	var at := p.global_position
	if what == "cart":
		var k := s
		if not p.mine:
			var best := INF
			var r: PackedVector3Array = _caves().rail
			for i in range(0, r.size(), 1):
				var far := r[i].distance_squared_to(at)
				if far < best:
					best = far
					k = i
			Sfx.loop3d("cart%d" % p.id, "cart_roll", at, -8.0, 1.0)
		var f := _along(k)
		var x := f.cross(Vector3.UP).normalized()
		_node.global_transform = Transform3D(Basis(x, x.cross(f), -f) * Basis(Vector3.BACK, 0.1 * lean + 0.35 * _tip * (1.0 if _bend(k) * dir > 0.0 else -1.0)), at + Vector3(0, 0.03, 0))
	else:
		if not p.mine:
			if p.moving.length() > 0.4:
				heading = lerp_angle(heading, atan2(-p.moving.x, -p.moving.z), clampf(delta * 3.0, 0.0, 1.0))
			row = clampf(p.moving.length() / 2.0, 0.0, 1.0)
			_stroke += delta * 2.0 * row
		_node.global_position = Vector3(at.x, Caves.WATER + 0.02 * sin(_stroke), at.z)
		_node.rotation = Vector3(0.02 * sin(_stroke * 2.8), heading, 0.02 * sin(_stroke * 1.9))
		for e: Array in [["L", -1.0], ["R", 1.0]]:
			var o: Node3D = _node.get_node(e[0])
			var a := _stroke * 2.8
			o.rotation = Vector3(0, (0.0 if e[1] > 0.0 else PI) + float(e[1]) * (0.35 + 0.55 * sin(a) * row), (-0.3 + 0.24 * cos(a) * row))
