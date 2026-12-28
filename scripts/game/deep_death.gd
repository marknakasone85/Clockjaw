extends RefCounted
## How the things in the caves get you (death.gd plays it; d is the scene). One function for each. LONG says how long.

const Caves := preload("res://scripts/game/caves.gd")
const Deep := preload("res://scripts/game/deep_model.gd")
const LONG := {"hanger": 4.2, "miner": 4.3, "stoneman": 4.0, "bats": 4.0, "lurker": 4.2, "borer": 4.4}


static func make(d: Node, k: String) -> Node3D:
	var m := Deep.new()
	d.add_child(m)
	var c: Node3D = d.game.world.caves
	m.roof = func(x: float, z: float) -> float: return c.ceiling_at(Vector2(x - Caves.ORIGIN.x, z - Caves.ORIGIN.z))
	m.setup(k, d.game.world.ground)
	return m


static func play(d: Node, k: String, delta: float) -> void:
	match k:
		"hanger": _hanger(d, delta)
		"miner": _miner(d, delta)
		"stoneman": _stoneman(d, delta)
		"bats": _bats(d, delta)
		"lurker": _lurker(d, delta)
		"borer": _borer(d, delta)


static func _roof(d: Node, p: Vector3) -> float:
	return d.game.world.caves.ceiling_at(Caves.local(p))


## It comes down headfirst, takes hold of you, and up you go, into the dark.
static func _hanger(d: Node, delta: float) -> void:
	var t: float = d.t
	var top := _roof(d, d.at)
	var room := maxf(0.6, top - d.at.y - 2.4)
	var grab := smoothstep(0.9, 1.2, t)
	var up := pow(maxf(0.0, t - 1.9), 2.0) * 1.7
	var p: Vector3 = d.at + d.to * 0.35
	p.y = top - 0.02
	var drop := lerpf(0.3, room, smoothstep(0.3, 1.15, t)) - up
	d.it.show_at(p, atan2(d.to.x, d.to.z), {"wind": t > 0.3, "drop": maxf(-1.5, drop), "look_at": d.at + Vector3(0, 1.4, 0), "angry": t > 1.0}, delta)
	d._put_body(d.at + Vector3(0, minf(up + 0.25 * grab, top - d.at.y + 1.0), 0), atan2(-d.to.x, -d.to.z), 0.0, 0.16 * sin(t * 13.0) * grab * (1.0 - smoothstep(3.0, 3.6, t)))
	d._flail = 1.0 if t < 3.3 else 0.2
	if d.cue("click", 0.05):
		Sfx.play3d("clicks", p, 6.0, 0.7)
	for i in 3:
		if d.cue("g%d" % i, 1.15 + 0.4 * i):
			d._blow(d._chest() + Vector3(0, 0.3, 0), ["claw", "bite", "claw"][i], 0.6)
	if d.cue("up", 2.0):
		Sfx.play3d("shriek", p, 4.0, 1.2)
	if t < 1.2:                                    # you look up
		d._own_eyes(d.at + Vector3(0, 1.6, 0), (p - Vector3(0, 0.6 + drop, 0)).lerp(d.at + d.to * 3.0 + Vector3(0, 1.4, 0), 1.0 - smoothstep(0.1, 0.6, t)), 72.0)
	elif t < 3.0:
		d._shot(0.25 * t, 3.4, 0.7, d.at + Vector3(0, 1.4 + 0.6 * up, 0), 62.0)
	else:                                          # only the mask comes back down
		if d.cue("mask", 3.0):
			d._drop_mask(d.at + Vector3(0, top - d.at.y - 0.6, 0), Vector3(0.4, 0, 0.2))
		d._shot_mask(0.3)


## His light finds you, and stays on you. Then the pickaxe.
static func _miner(d: Node, delta: float) -> void:
	var t: float = d.t
	var far := lerpf(6.5, 1.35, smoothstep(0.2, 1.3, t))
	var p: Vector3 = d.game.world.on_ground(d.at + d.to * far)
	var fall: float = d.ease_(t, 1.95, 2.35)
	d._put_body(d.at, atan2(-d.to.x, -d.to.z), fall, 0.08 * sin(t * 12.0) * fall * d._flail)
	d.it.show_at(p, atan2(d.to.x, d.to.z), {"run": t < 2.6, "swing": absf(t - 1.55) < 0.03 or absf(t - 2.55) < 0.03}, delta)
	if d.cue("see", 0.05):
		Sfx.play3d("wail", p, 6.0, 0.55)
	if d.cue("h1", 1.85):
		d._blow(d._chest(), "bite", 1.0)
		Sfx.play3d("mine_hit", d._chest(), 4.0, 0.8)
	if d.cue("h2", 2.85):
		d._blow(d._chest(), "bite", 0.9)
		d._flail = 0.0
	if t < 1.8:
		d._own_eyes(d.at + Vector3(0, 1.6, 0), p + Vector3(0, 1.65, 0), 66.0)
	elif t < 3.1:
		d._shot(0.2 * t, 3.3, 1.0, d.at + d.to * 0.7 + Vector3(0, 0.9, 0), 58.0)
	else:                                          # he bends over you, to see who it was
		d._own_eyes(d.at + Vector3(0, 0.35, 0) - d.to * 1.3, p + Vector3(0, 1.5, 0), lerpf(70.0, 46.0, d.ease_(t, 3.1, 4.3)))
		if d.cue("end", 3.4):
			Sfx.play2d("machine_say4", -4.0)


## Both fists. Then he sits down on you, and he's a rock again.
static func _stoneman(d: Node, delta: float) -> void:
	var t: float = d.t
	var on: float = d.ease_(t, 2.3, 2.8)
	var p: Vector3 = d.game.world.on_ground(d.at + d.to * lerpf(3.2, 1.6, d.ease_(t, 0.0, 0.9)) * (1.0 - on))
	var fall: float = d.ease_(t, 1.25, 1.42)
	d._put_body(d.at, atan2(-d.to.x, -d.to.z), fall, 0.1 * sin(t * 12.0) * fall * d._flail)
	d.it.show_at(p + Vector3(0, 0.25 * on, 0), atan2(d.to.x, d.to.z), {"wind": t > 0.4 and t < 1.0, "swing": absf(t - 1.0) < 0.03, "rise": 1.0 - d.ease_(t, 2.4, 3.3)}, delta)
	if d.cue("roar", 0.2):
		Sfx.play3d("roar", p, 4.0, 0.5)
	if d.cue("hit", 1.25):
		d._blow(d._chest(), "bite", 1.3)
		Sfx.play3d("stone_step", d.at, 8.0, 0.8)
	if d.cue("sit", 2.75):
		d._shake = 1.6
		Sfx.play3d("rockfall", d.at, 6.0, 0.8)
		d.game.fx.dust(d.at + Vector3(0, 0.6, 0), 1.6)
		d._flail = 0.0
	if t < 1.2:
		d._own_eyes(d.at + Vector3(0, 1.6, 0), p + Vector3(0, 2.0, 0), 70.0)
	else:
		d._shot(0.12 * t, 4.4, 1.1, d.at + Vector3(0, 0.8, 0), 56.0)


## A cloud of wings, and when it's gone there's nobody in it.
static func _bats(d: Node, delta: float) -> void:
	var t: float = d.t
	var gone: float = d.ease_(t, 2.6, 3.4)
	var p: Vector3 = d.at + Vector3(0, 1.3 + 4.0 * gone, 0) + d.to * lerpf(5.0, 0.0, d.ease_(t, 0.0, 0.7))
	d._put_body(d.at, atan2(-d.to.x, -d.to.z) + t * 2.5, d.ease_(t, 2.0, 2.4) * 0.9, 0.2 * sin(t * 15.0))
	d.it.show_at(p, 0.0, {"run": true}, delta)
	for i in 5:
		if d.cue("b%d" % i, 0.5 + 0.42 * i):
			d._blow(d._chest(), "bite", 0.3)
			Sfx.play3d("bat_swarm", p, 4.0, 0.9 + 0.05 * i)
	if t < 1.1:
		d._own_eyes(d.at + Vector3(0, 1.6, 0), p, 74.0)
	elif t < 2.7:
		d._shot(0.3 * t, 3.2, 1.2, d.at + Vector3(0, 1.1, 0), 58.0)
	else:
		if d.cue("mask", 2.7):
			d.body.visible = false
			d._drop_mask(d.at + Vector3(0, 1.2, 0), Vector3(0.3, 0.5, 0.1))
		d._shot_mask(0.2)


## From below. The water goes quiet, and then it's all teeth.
static func _lurker(d: Node, delta: float) -> void:
	var t: float = d.t
	var rise: float = d.ease_(t, 1.35, 1.75)
	var sink: float = d.ease_(t, 2.2, 3.4)
	var w := Caves.WATER
	var p: Vector3 = Vector3(d.at.x, w - 4.2 + 4.6 * rise - 5.5 * sink, d.at.z) + d.to * (1.0 - rise) * 1.5
	d._put_body(Vector3(d.at.x, w - 1.05 + 0.06 * sin(t * 2.4) + 0.9 * rise * (1.0 - sink) - 5.0 * sink, d.at.z), atan2(-d.to.x, -d.to.z), 0.25 * rise, 0.1 * sin(t * 9.0))
	d.it.show_at(p, atan2(-d.to.x, -d.to.z), {"gape": 1.0 if t > 1.1 and t < 1.85 else 0.15, "pitch": 1.25 * (1.0 - 1.8 * sink)}, delta)
	if d.cue("moan", 0.1):
		Sfx.play3d("lake_moan", p, 6.0, 1.2)
	if d.cue("up", 1.4):
		d.game.fx.splash(Vector3(d.at.x, w, d.at.z), 1.4)
		Sfx.play3d("splash", d.at, 8.0, 0.7)
	if d.cue("bite", 1.75):
		d._blow(d._chest(), "bite", 1.2)
	if d.cue("down", 2.5):
		d.game.fx.splash(Vector3(d.at.x, w, d.at.z), 0.8)
		Sfx.play3d("gulp", d.at, 4.0, 0.8)
		d.body.visible = false
	if t < 1.3:                                    # you're looking down past your feet
		d._own_eyes(Vector3(d.at.x, w + 0.55, d.at.z), Vector3(d.at.x, w - 3.0, d.at.z) + d.to * lerpf(5.0, 0.6, d.ease_(t, 0.1, 0.9)), 70.0)
	else:
		d.eyes = false
		d.body.visible = t < 2.5
		var a: Vector3 = d.to.rotated(Vector3.UP, 1.3 + 0.1 * t)
		d.cam.global_position = Vector3(d.at.x, w + 1.5, d.at.z) + a * 5.4
		d.cam.look_at(Vector3(d.at.x, w + 0.5 * (1.0 - sink), d.at.z))
		d.cam.fov = 54.0


## Its lights, its drill... and then it opens up behind the drill, and swallows you whole. The door shuts. It's got a new worker.
static func _borer(d: Node, delta: float) -> void:
	var t: float = d.t
	var into: float = d.ease_(t, 2.0, 2.75)
	var p: Vector3 = d.game.world.on_ground(d.at + d.to * lerpf(12.0, 4.6, d.ease_(t, 0.0, 1.3)))
	var mouth: Vector3 = p + Vector3(0, 1.75, 0) - d.to * 2.0
	d._put_body((d.at as Vector3).lerp(mouth - Vector3(0, 1.2, 0), into), atan2(-d.to.x, -d.to.z), 0.55 * into, 0.12 * sin(t * 14.0))
	d.body.scale = Vector3.ONE * (1.0 - 0.45 * into)
	d.body.visible = t < 2.75
	d.it.show_at(p, atan2(d.to.x, d.to.z), {"awake": 1.0, "spin": 1.0 if t < 1.5 else 0.25, "gape": 1.0 if t > 1.35 and t < 2.7 else 0.0, "rage": 1.0, "aim": d._chest()}, delta)
	if d.cue("wake", 0.02):
		Sfx.play3d("machine_wake", p, 8.0, 1.2)
	if d.cue("drill", 0.5):
		Sfx.play3d("rockfall", p, 4.0, 0.7)
	if d.cue("in", 2.2):
		d._blow(d._chest(), "claw", 0.8)
	if d.cue("shut", 2.75):
		d._shake = 1.8
		Sfx.play3d("cart_hit", mouth, 8.0, 0.5)
		Sfx.play3d("gulp", mouth, 6.0, 0.6)
	if d.cue("say", 3.0):
		Sfx.play2d("machine_say0", 0.0)
	if t < 1.35:
		d._own_eyes(d.at + Vector3(0, 1.6, 0), p + Vector3(0, 1.9, 0), 70.0)
	else:
		d._shot(0.14 * t, 7.2, 1.5, d.at + d.to * 2.0 + Vector3(0, 1.5, 0), 58.0)
