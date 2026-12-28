extends "res://scripts/game/beast_model.gd"
## How the things in the caves look and move: hanger (walks on the roof), miner, stoneman, bats, lurker (swims), borer (the machine).
## The bodies are in deep_shapes.gd. ground is the cave's floor; roof is its ceiling.

const Deep := preload("res://scripts/game/deep_shapes.gd")
const MEN := {
	"miner": {"hip": 0.95, "thigh": 0.48, "shin": 0.48, "torso": 0.52, "neck": 0.12, "upper": 0.31, "fore": 0.31, "wide": 0.21, "hips": 0.1, "stoop": 0.2, "r": [0.088, 0.052], "col": Color(0.2, 0.2, 0.2)},
	"stoneman": {"hip": 1.0, "thigh": 0.5, "shin": 0.52, "torso": 0.72, "neck": 0.3, "upper": 0.62, "fore": 0.78, "wide": 0.66, "hips": 0.28, "stoop": 0.16, "r": [0.2, 0.2], "col": Color(0.2, 0.2, 0.2)},
}
const BATS := 44
const SEGS := 9

var roof := Callable()
var lamp: SpotLight3D
var lamps: Array = []             # the machine's eyes
var heart: MeshInstance3D
var beats := 1.0
var _mm: Array = []
var _bats: Array = []
var _trail := PackedVector3Array()
var _spin := 0.0
var _turned := 0.0
var _gape := 0.0
var _roll := 0.0
var _plates: MultiMesh
var _head_at := Vector3.ZERO
var _arm := 0.0
var _smoke: CPUParticles3D


static func men(k: String) -> bool:
	return MEN.has(k)


func setup(k: String, g: Callable) -> void:
	kind = k
	ground = g
	name = "Model"
	top_level = true
	_eyes = Kit.eye_material()
	match k:
		"miner", "stoneman":
			for n: String in ["torso", "head"]:
				_part(n)
			for s: String in ["L", "R"]:
				for n: String in ["thigh", "shin", "upper", "fore"]:
					_part(n + s, n)
			_plant(2)
			if k == "miner":
				_part("pick", "pick")
				lamp = SpotLight3D.new()
				lamp.light_color = Color(1.0, 0.72, 0.36)
				lamp.light_energy = 9.0
				lamp.spot_range = 27.0
				lamp.spot_angle = 23.0
				lamp.spot_attenuation = 0.9
				lamp.shadow_enabled = true
				lamp.light_volumetric_fog_energy = 1.8
				lamp.position = Vector3(0, 0.1, -0.16)
				(_b["head"] as Node3D).add_child(lamp)
				_eyes.set_shader_parameter("col", Color(1.0, 0.7, 0.3))
				_eye(_b["head"], Vector3(0, 0.1, -0.13), 0.06)
		"hanger":
			_part("body")
			_part("neck")
			_part("head")
			for i in 8:
				_part("up%d" % i, "up")
				_part("low%d" % i, "low")
			_plant(8)
		"bats":
			for i in 3:
				var m := MultiMesh.new()
				m.transform_format = MultiMesh.TRANSFORM_3D
				var key := "bats_%s" % ("body" if i == 0 else "wing")
				if not _meshes.has(key):
					var b := Kit.MM.MB.new()
					b.dirt = 0.0
					Deep.bat(b, "body" if i == 0 else "wing")
					var me := b.commit(key)
					for q in me.get_surface_count():
						me.surface_set_material(q, Kit.creature_material())
					_meshes[key] = me
				m.mesh = _meshes[key]
				m.instance_count = BATS
				var mi := MultiMeshInstance3D.new()
				mi.multimesh = m
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.custom_aabb = AABB(Vector3.ONE * -16.0, Vector3.ONE * 32.0)
				add_child(mi)
				_mm.append(m)
			for i in BATS:
				_bats.append({"p": Vector3.INF, "v": Vector3.ZERO, "o": Vector3(randfn(0, 1.5), 0, randfn(0, 1.5)), "s": randf() * TAU, "f": randf_range(16.0, 24.0), "h": randf_range(0.8, 1.35)})
		"lurker":
			_part("head")
			_part("jaw")
			for i in SEGS:
				_part("seg%d" % i, "seg")
			_part("tail")
			for i in 80:
				_trail.append(Vector3.INF)
		"borer":
			_borer_parts()


func _eye(to: Node3D, at: Vector3, r: float) -> void:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 12
	sm.rings = 6
	mi.mesh = sm
	mi.material_override = _eyes
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = at
	to.add_child(mi)


func _shape(b, part: String) -> void:
	match kind:
		"miner": Deep.miner(b, part, MEN[kind])
		"stoneman": Deep.stoneman(b, part, MEN[kind])
		"hanger": Deep.hanger(b, part)
		"lurker": Deep.lurker(b, part)
		"borer": Deep.borer(b, part)


# ---------------------------------------------------------------- moving
func show_at(pos: Vector3, yaw: float, st: Dictionary, delta: float) -> void:
	delta = maxf(delta, 0.0001)
	if _was == Vector3.INF or _was.distance_to(pos) > 10.0:
		_was = pos
		for f: Dictionary in _feet:
			f["at"] = Vector3.INF
		for i in _trail.size():
			_trail[i] = pos + Vector3(sin(yaw), 0, cos(yaw)) * i * 0.15
	_t += delta
	_vel = _vel.lerp((pos - _was) / delta * Vector3(1, 0, 1), clampf(delta * 9.0, 0.0, 1.0))
	_was = pos
	if st.get("swing", false) and _swing <= 0.0:
		_swing = 0.001
	if _swing > 0.0:
		_swing += delta / 0.55
		if _swing >= 1.0:
			_swing = 0.0
	_wind = move_toward(_wind, 1.0 if st.get("wind", false) else 0.0, delta * 2.5)
	_down = minf(1.0, _down + delta / 0.7) if st.get("down", false) else 0.0
	var f := Vector3(-sin(yaw), 0, -cos(yaw))
	var r := Vector3(cos(yaw), 0, -sin(yaw))
	if _down > 0.0 and MEN.has(kind):
		var b := Basis(f, 1.45 * _down * _down)
		_fall = Transform3D(b, pos - b * pos + Vector3(0, -0.6 * maxf(0.0, _down - 0.9), 0))
	else:
		_fall = Transform3D.IDENTITY
	_eyes.set_shader_parameter("power", 1.0 - _down)
	match kind:
		"miner", "stoneman": _man(pos, f, r, st, delta)
		"hanger": _hang(pos, f, r, st, delta)
		"bats": _swarm(pos, st, delta)
		"lurker": _swim(pos, yaw, st, delta)
		"borer": _machine(pos, yaw, f, r, st, delta)


## On two legs. rise: a stone man getting up (0 = still a heap of rock, 1 = up).
func _man(pos: Vector3, f: Vector3, r: Vector3, st: Dictionary, delta: float) -> void:
	var d: Dictionary = MEN[kind]
	var rock := kind == "stoneman"
	var up: float = st.get("rise", 1.0)
	var sp := _vel.length()
	var hot: bool = st.get("run", false)
	_phase = fmod(_phase + delta * (1.0 + sp * 1.7 / float(d["hip"])), TAU)
	var mv := clampf(sp / 2.0, 0.0, 1.0)
	var hip: float = d["hip"]
	var feet: Array = []
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		feet.append(_step(i, pos + r * s * (float(d["hips"]) + 0.03) + _vel * 0.12, 0.12 + sp * 0.09 * hip, clampf(0.42 - sp * 0.035, 0.15, 0.42) * (1.5 if rock else 1.0), 0.16 * hip, [1 - i], delta))
	var sw := sin(clampf(_swing, 0.0, 1.0) * PI)
	var stoop: float = float(d["stoop"]) + (0.3 if hot else 0.1) * mv + 0.3 * _wind + 1.1 * (1.0 - up)
	var limp := 0.1 * sin(_phase) if not rock else 0.0
	var spine := (Vector3.UP + f * (stoop + 0.4 * sw) + r * (0.05 * sin(_phase) + limp)).normalized()
	var hips := pos + Vector3(0, hip * (0.94 - 0.08 * mv - 0.62 * (1.0 - up)) + 0.04 * hip * absf(sin(_phase)) * mv, 0)
	var chest := hips + spine * float(d["torso"])
	_put("torso", hips, hips - spine, f)
	var look := (f + r * (0.7 * sin(_t * 0.55) if st.get("look", false) else 0.12 * sin(_t * 0.7))).normalized()
	var nod := (0.1 * sin(_t * 0.8) + 0.2 * sw + 0.9 * (1.0 - up)) if rock else (0.12 + 0.05 * sin(_t * 0.9))
	var twitch := 0.25 * signf(sin(_t * 0.9)) if not rock and sin(_t * 1.3) * sin(_t * 2.1 + 1.0) > 0.7 else 0.0
	var top := chest + (spine + Vector3.UP * 0.6).normalized() * float(d["neck"])
	_put("head", top, top - (Vector3.UP + look * nod + r * twitch).normalized(), look - Vector3(0, 0.12, 0))
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		var lr := "L" if i == 0 else "R"
		var a := hips + r * s * float(d["hips"]) - Vector3(0, 0.02, 0)
		var j := ClockjawModel.ik(a, (feet[i] as Vector3) + Vector3(0, float(d["r"][0]) * (0.5 if not rock else 0.25), 0), d["thigh"], d["shin"], f + r * s * (0.12 if up > 0.5 else 0.8))
		_put("thigh" + lr, a, j[0], f)
		_put("shin" + lr, j[0], j[1], f)
		var sh := chest + r * s * float(d["wide"]) - spine * (0.03 if not rock else 0.14)
		var l: float = float(d["upper"]) + float(d["fore"])
		var swing := sin(_phase + (0.0 if i == 0 else PI)) * mv
		var hand := sh + Vector3.DOWN * l * 0.9 + f * (0.12 + 0.35 * swing) * l + r * s * (0.12 if not rock else 0.3)
		if not rock and i == 1:                       # the pickaxe over his shoulder, or up for a blow
			hand = sh + (f * 0.55 + Vector3.DOWN * 0.42 + r * 0.1) * l * 0.9
			if hot:
				hand = sh + (Vector3.UP * 0.55 + f * 0.35 + r * 0.25) * l * 0.92
		elif not rock and hot:
			hand = sh + (f * 0.8 + Vector3.DOWN * (0.3 + 0.1 * sin(_t * 8.0))) * l * 0.85
		if rock:
			hand = hand.lerp(sh + (Vector3.UP * 0.85 + f * 0.25 + r * s * 0.2) * l * 0.94, _wind)
			hand = (hips + f * 0.5 + r * s * 0.35 - Vector3(0, 0.1, 0)).lerp(hand, up)
		if _swing > 0.0 and (i == 1 or rock):
			var high_ := sh + (Vector3.UP * 0.85 + f * 0.3) * l * 0.92
			var low_ := sh + (f * 0.92 + Vector3.DOWN * 0.6) * l * 0.94
			hand = high_.lerp(low_, smoothstep(0.25, 0.5, _swing)) if _swing < 0.75 else low_.lerp(hand, (_swing - 0.75) * 4.0)
		var k := ClockjawModel.ik(sh, hand, d["upper"], d["fore"], -f * 0.8 + r * s * 0.7 + Vector3.DOWN * 0.2)
		_put("upper" + lr, sh, k[0], f)
		_put("fore" + lr, k[0], k[1], f)
	if kind == "miner":
		var h: Transform3D = (_b["foreR"] as Node3D).global_transform
		var tilt := 1.75 if hot or _swing > 0.0 else 0.75
		(_b["pick"] as Node3D).global_transform = h * Transform3D(Basis(Vector3.RIGHT, -tilt), Vector3(0, -0.4, 0))
		lamp.visible = _down < 0.5
		lamp.light_energy = 9.0 * (0.15 if sin(_t * 1.1) * sin(_t * 2.7) > 0.86 else 1.0)


## Along the roof, back up, head down. drop (0..1): letting itself down at you.
func _hang(pos: Vector3, f: Vector3, r: Vector3, st: Dictionary, delta: float) -> void:
	var sp := _vel.length()
	_phase = fmod(_phase + delta * (1.0 + sp * 2.0), TAU)
	_high_up = st.get("drop", 0.0)
	var dead := _down
	var mid := pos - Vector3(0, 0.42 + 0.05 * sin(_phase), 0)
	var body: Node3D = _b["body"]
	var tilt := (f + r * 0.12 * sin(_phase) + Vector3(0, 0.05 * sin(_t * 1.7) - 0.5 * _wind, 0)).normalized()
	var side := tilt.cross(Vector3.UP).normalized()
	var bs := Basis(side, side.cross(tilt), -tilt)
	if dead > 0.0:                                 # it's fallen off: on its back, legs folded
		mid = Vector3(pos.x, lerpf(pos.y, float(ground.call(pos.x, pos.z)) + 0.2, dead * dead), pos.z)
		bs = bs * Basis(Vector3.BACK, PI * dead)
	mid.y -= _high_up
	body.global_transform = Transform3D(bs, mid)
	var down := bs.y * -1.0
	var n0 := mid + tilt * 0.62 + down * 0.05
	var look: Vector3 = st.get("look_at", mid + tilt * 3.0 - Vector3(0, 2.0, 0)) - n0
	look = look.normalized() if look.length() > 0.1 else tilt
	var n1 := n0 + (down * 0.62 + tilt * 0.5 + look * 0.45 + r * 0.12 * sin(_t * 2.3)).normalized() * 0.5
	_put("neck", n0, n1, f)
	var shake := r * 0.2 * sin(_t * 37.0) if sin(_t * 0.8) * sin(_t * 1.9) > 0.75 or st.get("angry", false) else Vector3.ZERO
	var h: Node3D = _b["head"]
	var z := -(look + shake).normalized()          # (its head hangs upside down)
	var x := Vector3.DOWN.cross(z).normalized()
	h.global_transform = Transform3D(Basis(x, z.cross(x), z), n1)
	for i in 8:
		var s := -1.0 if i % 2 == 0 else 1.0
		var row := i / 2                            # 0 at the front: these two reach down for you
		var a := mid + tilt * (0.5 - 0.42 * row) + side * s * 0.17
		var foot := Vector3.ZERO
		if row == 0 and (_wind > 0.0 or _high_up > 0.3):
			foot = a + (Vector3.DOWN * 1.1 + look * 0.8 + side * s * 0.35 * (1.2 - _wind)).normalized() * 1.5
		elif dead > 0.0:
			foot = a + (Vector3.UP * (0.4 + 0.2 * sin(i * 2.0)) + side * s * (0.7 - 0.3 * dead)) * 1.0
		else:
			var want := pos + r * s * (0.72 + 0.1 * row) + f * (0.95 - 0.62 * row) + _vel * 0.1
			foot = _roof_step(i, want, 0.22 + sp * 0.07, clampf(0.3 - sp * 0.02, 0.1, 0.3), [i ^ 1], delta)
		if _high_up > 0.3 and row > 0 and dead <= 0.0:      # it's only holding on with the last ones
			foot = foot if row == 3 else a + (side * s * 0.8 + down * 0.4 + tilt * 0.2 * sin(_t * 5.0 + i)) * 0.9
			foot = a + (foot - a).limit_length(1.55)
		var j := ClockjawModel.ik(a, foot, 0.74, 0.86, down * 0.8 + side * s * 0.9)
		ClockjawModel._aim(_b["up%d" % i], a, j[0], f)
		ClockjawModel._aim(_b["low%d" % i], j[0], j[1], f)


var _high_up := 0.0

func _roof_step(i: int, want: Vector3, far: float, time: float, others: Array, delta: float) -> Vector3:
	var e: Dictionary = _feet[i]
	want.y = roof.call(want.x, want.z) if roof.is_valid() else want.y
	if e["at"] == Vector3.INF:
		e["at"] = want
	if float(e["k"]) < 1.0:
		e["k"] = float(e["k"]) + delta / time
		if e["k"] >= 1.0:
			e["at"] = e["to"]
	elif (e["at"] as Vector3).distance_to(want) > far and others.all(func(o: int) -> bool: return float(_feet[o]["k"]) >= 0.8):
		e["from"] = e["at"]
		var to := want + _vel * time * 0.7
		to.y = roof.call(to.x, to.z) if roof.is_valid() else to.y
		e["to"] = to
		e["k"] = 0.0
	if float(e["k"]) >= 1.0:
		return e["at"]
	return (e["from"] as Vector3).lerp(e["to"], e["k"]) - Vector3(0, sin(float(e["k"]) * PI) * 0.2, 0)


## A cloud of bats round pos; asleep they hang from the roof under pos. stir: 0..1, how restless they are.
func _swarm(pos: Vector3, st: Dictionary, delta: float) -> void:
	var fly: bool = st.get("run", false)
	for c in get_children():
		(c as Node3D).position = pos
	var stir: float = st.get("stir", 0.0)
	for i in BATS:
		var e: Dictionary = _bats[i]
		var home := pos + (e["o"] as Vector3)
		var hung := true
		if fly or (e["p"] as Vector3) == Vector3.INF:
			hung = false
		if not fly:
			home.y = (float(roof.call(home.x, home.z)) if roof.is_valid() else pos.y) - 0.16
		if (e["p"] as Vector3) == Vector3.INF:
			e["p"] = home
			hung = true
		var s: float = e["s"]
		if fly:
			var a := _t * (2.2 + 0.05 * i) * (1.0 if i % 2 else -1.0) + s
			var want := pos + Vector3(cos(a) * (0.9 + 0.045 * i), 0.55 * sin(a * 1.7 + s) + 0.012 * i, sin(a) * (0.9 + 0.045 * i))
			e["v"] = (e["v"] as Vector3).lerp((want - e["p"]) * 5.0, clampf(delta * 7.0, 0.0, 1.0)).limit_length(15.0)
			e["p"] = (e["p"] as Vector3) + (e["v"] as Vector3) * delta
		elif (e["p"] as Vector3).distance_to(home) > 0.12:
			e["v"] = (e["v"] as Vector3).lerp((home - e["p"]) * 3.0, clampf(delta * 5.0, 0.0, 1.0)).limit_length(9.0)
			e["p"] = (e["p"] as Vector3) + (e["v"] as Vector3) * delta
			hung = false
		var at: Vector3 = e["p"]
		var k: float = e["h"]
		var b := Basis.IDENTITY
		var flap := 0.0
		var fold := 1.0
		if hung:                                       # upside down, wings round itself
			b = Basis(Vector3.UP, s) * Basis(Vector3.RIGHT, -PI * 0.5 + 0.14 * sin(_t * (2.0 + 9.0 * stir) + s) * (0.3 + stir))
			flap = -1.15 + (0.7 * absf(sin(_t * 11.0 + s)) if sin(_t * 0.7 + s * 5.0) < -1.0 + 1.6 * stir else 0.0)
			fold = 0.42
		else:
			var v: Vector3 = e["v"]
			if v.length() > 0.2:
				b = Basis.looking_at(v.normalized() + Vector3(0.001, 0, 0), Vector3.UP)
			flap = 0.95 * sin(_t * float(e["f"]) + s)
		b = b.scaled(Vector3.ONE * k)
		at -= pos
		(_mm[0] as MultiMesh).set_instance_transform(i, Transform3D(b, at))
		(_mm[1] as MultiMesh).set_instance_transform(i, Transform3D(b * Basis(Vector3.BACK, flap) * Basis.from_scale(Vector3(fold, 1, 1)), at))
		(_mm[2] as MultiMesh).set_instance_transform(i, Transform3D(b * Basis.from_scale(Vector3(-1, 1, 1)) * Basis(Vector3.BACK, flap) * Basis.from_scale(Vector3(fold, 1, 1)), at))


## Its body follows where its head's been. gape (0..1): how wide its mouth is.
func _swim(pos: Vector3, yaw: float, st: Dictionary, delta: float) -> void:
	var last := _trail[0]
	if last == Vector3.INF:
		last = pos
	while last.distance_to(pos) > 0.15:
		last = last.move_toward(pos, 0.15)
		_trail.insert(0, last)
		_trail.remove_at(_trail.size() - 1)
	_gape = move_toward(_gape, float(st.get("gape", 0.12 + 0.08 * sin(_t * 1.3))), delta * 4.0)
	var pitch: float = st.get("pitch", 0.0)
	var h := Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch) * (Basis(Vector3.BACK, PI * _down) if _down > 0.0 else Basis.IDENTITY), pos)
	(_b["head"] as Node3D).global_transform = h * Transform3D(Basis(Vector3.RIGHT, 0.35 * _gape), Vector3.ZERO)
	(_b["jaw"] as Node3D).global_transform = h * Transform3D(Basis(Vector3.RIGHT, -0.75 * _gape), Vector3(0, -0.02, 0.1))
	for i in SEGS + 1:
		var q := mini(4 + i * 7, _trail.size() - 2)
		var a := _trail[q]
		var c := _trail[q - 1]
		var d := (c - a).normalized() if c.distance_to(a) > 0.01 else h.basis.z * -1.0
		var wig := sin(_t * 3.4 - i * 0.75) * 0.13 * (0.4 + i * 0.12)
		var x := d.cross(Vector3.UP).normalized() if absf(d.y) < 0.95 else Vector3.RIGHT
		var k := 1.0 - 0.055 * i
		var bs := Basis(x, x.cross(d), -d)
		if _down > 0.0:
			bs = bs * Basis(Vector3.BACK, PI * _down)
		(_b["seg%d" % i if i < SEGS else "tail"] as Node3D).global_transform = Transform3D(bs.scaled_local(Vector3.ONE * k), a + x * wig)


# ---------------------------------------------------------------- the machine
func _borer_parts() -> void:
	for n: String in ["hull", "drill", "ring", "throat", "heart", "bars", "lever"]:
		_part(n)
	for s: String in ["L", "R"]:
		_part("track" + s, "track")
		_part("lamp" + s, "lamp")
		_part("glass" + s, "glass")
		var l := SpotLight3D.new()
		l.light_color = Color(1.0, 0.62, 0.25)
		l.light_energy = 12.0
		l.spot_range = 34.0
		l.spot_angle = 19.0
		l.light_volumetric_fog_energy = 1.3
		l.shadow_enabled = s == "L"
		l.position = Vector3(0, 0, -0.3)
		(_b["lamp" + s] as Node3D).add_child(l)
		lamps.append(l)
		(_b["glass" + s] as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		(_b["glass" + s] as MeshInstance3D).material_override = _eyes
	for i in 6:
		_part("petal%d" % i, "petal")
	for a in 4:
		for i in 4:
			_part("root%d_%d" % [a, i], "root")
		_part("claw%d" % a, "claw")
	_eyes.set_shader_parameter("col", Color(1.0, 0.55, 0.16))
	heart = _b["heart"]
	var glow := OmniLight3D.new()
	glow.name = "Glow"
	glow.light_color = Color(1.0, 0.3, 0.06)
	glow.omni_range = 7.0
	glow.position = Vector3(0, 0, 0.6)
	heart.add_child(glow)
	var maw := OmniLight3D.new()                     # (so that you see its teeth)
	maw.name = "Maw"
	maw.light_color = Color(1.0, 0.36, 0.1)
	maw.omni_range = 5.5
	maw.position = Vector3(0, -0.9, -2.6)
	(_b["throat"] as Node3D).add_child(maw)
	_plates = MultiMesh.new()
	_plates.transform_format = MultiMesh.TRANSFORM_3D
	var key := "borer_plate"
	if not _meshes.has(key):
		var b := Kit.MM.MB.new()
		Deep.borer(b, "plate")
		var m := b.commit(key)
		for q in m.get_surface_count():
			m.surface_set_material(q, Kit.creature_material())
		_meshes[key] = m
	_plates.mesh = _meshes[key]
	_plates.instance_count = 68
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = _plates
	mi.name = "Plates"
	mi.top_level = true
	mi.custom_aabb = AABB(Vector3.ONE * -5.0, Vector3.ONE * 10.0)
	add_child(mi)
	_b["plates"] = mi
	_smoke = CPUParticles3D.new()
	_smoke.amount = 22
	_smoke.lifetime = 2.4
	_smoke.direction = Vector3.UP
	_smoke.spread = 16.0
	_smoke.gravity = Vector3(0, 0.6, 0)
	_smoke.initial_velocity_min = 0.8
	_smoke.initial_velocity_max = 2.0
	_smoke.scale_amount_min = 0.7
	_smoke.scale_amount_max = 1.8
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.1, 0.09, 0.085, 0.45))
	ramp.set_color(1, Color(0.06, 0.055, 0.05, 0.0))
	_smoke.color_ramp = ramp
	var qm := QuadMesh.new()
	qm.size = Vector2.ONE * 0.8
	_smoke.mesh = qm
	_smoke.material_override = preload("res://scripts/game/cave_look.gd").mist()
	_smoke.top_level = true
	add_child(_smoke)


## st: awake (0..1), spin (how fast the drill turns, 0..1), gape (0..1: it opens its mouth), open (0..1: the bars over its heart are
## up), tilt (nose up or down), under (0..1: in the rock), down, off (switched off), lever (0..1), aim (where its roots reach)
func _machine(pos: Vector3, yaw: float, f: Vector3, r: Vector3, st: Dictionary, delta: float) -> void:
	var awake: float = st.get("awake", 0.0)
	var spin: float = st.get("spin", 0.0)
	_spin = move_toward(_spin, spin, delta * 0.9)
	_turned = fmod(_turned + _spin * delta * 15.0, TAU)
	_gape = move_toward(_gape, float(st.get("gape", 0.0)), delta * 2.2)
	_arm = move_toward(_arm, float(st.get("open", 0.0)), delta * 1.6)
	var sp := _vel.dot(f)
	_roll = fposmod(_roll + sp * delta, 0.29)
	var rattle := (0.012 + 0.05 * _spin) * awake
	var sag := smoothstep(0.0, 1.0, _down) if st.get("down", false) else 0.0
	var b := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, float(st.get("tilt", 0.0)) - 0.09 * sag) * Basis(Vector3.BACK, rattle * sin(_t * 43.0) + 0.05 * sag)
	var o := Transform3D(b, pos + Vector3(0, rattle * absf(sin(_t * 37.0)) - 0.14 * sag, 0))
	(_b["hull"] as Node3D).global_transform = o
	var nose := o * Transform3D(Basis.IDENTITY, Vector3(0, 1.75, -2.3))
	(_b["throat"] as Node3D).global_transform = nose
	(_b["ring"] as Node3D).global_transform = nose * Transform3D(Basis(Vector3.BACK, -_turned * 0.6), Vector3.ZERO)
	var e := _gape * _gape * (3.0 - 2.0 * _gape)
	(_b["drill"] as Node3D).global_transform = nose * Transform3D(Basis(Vector3.BACK, _turned).scaled(Vector3.ONE * (1.0 - 0.12 * e)), Vector3(0, 0, -0.55 + 1.05 * e))
	for i in 6:                                     # (shut, they lie round the foot of the drill; open, like a flower)
		var a := TAU * (i + 0.5) / 6.0
		var turn := Basis(Vector3.BACK, a)
		(_b["petal%d" % i] as Node3D).global_transform = nose * Transform3D(turn * Basis(Vector3.RIGHT, -0.62 + (-1.75 + 0.1 * sin(_t * 21.0 + i)) * e), turn * Vector3(0, 1.3, -0.12))
	for s: float in [-1.0, 1.0]:
		var lr := "L" if s < 0.0 else "R"
		(_b["track" + lr] as Node3D).global_transform = o * Transform3D(Basis.IDENTITY, Vector3(s * 1.55, 0, 0.6))
		var blink := 1.0 if awake > 0.9 or sin(_t * 2.0 + s) > -0.2 else 0.3
		var look := Basis(Vector3.UP, 0.16 * -s + 0.25 * sin(_t * 0.7 + s) * (1.0 - _spin)) * Basis(Vector3.RIGHT, -0.12 + 0.1 * sin(_t * 0.9 + s * 2.0))
		var at := o * Transform3D(look, Vector3(s * 0.95, 3.38, -0.75))
		(_b["lamp" + lr] as Node3D).global_transform = at
		(_b["glass" + lr] as Node3D).global_transform = at
		var l: SpotLight3D = lamps[0 if s < 0.0 else 1]
		var on := awake * blink * (0.0 if st.get("off", false) else 1.0)
		l.light_energy = 12.0 * on
		l.light_color = Color(1.0, 0.62, 0.25).lerp(Color(1.0, 0.16, 0.05), float(st.get("rage", 0.0)))
	_eyes.set_shader_parameter("power", (0.12 + awake) * (0.0 if st.get("off", false) else 1.0))
	_eyes.set_shader_parameter("col", Color(1.0, 0.55, 0.16).lerp(Color(1.0, 0.12, 0.04), float(st.get("rage", 0.0))))
	var beat := pow(maxf(0.0, sin(_t * (3.0 + 5.0 * awake))), 6.0) * beats
	(_b["heart"] as Node3D).global_transform = o * Transform3D(Basis.from_scale(Vector3.ONE * (0.92 + 0.12 * beat)), Vector3(0, 1.8, 2.98))
	(_b["bars"] as Node3D).global_transform = o * Transform3D(Basis(Vector3.RIGHT, -1.5 * _arm), Vector3(0, 1.8 + 0.85 * _arm, 2.98 + 0.5 * _arm))
	((_b["heart"] as Node3D).get_node("Glow") as OmniLight3D).light_energy = (0.25 + 1.6 * beat) * beats
	heart.visible = beats > 0.02
	((_b["throat"] as Node3D).get_node("Maw") as OmniLight3D).light_energy = (0.0 if st.get("off", false) else 1.0) * awake * (1.1 + 1.6 * e + 0.3 * sin(_t * 17.0))
	(_b["lever"] as Node3D).global_transform = o * Transform3D(Basis(Vector3.RIGHT, -0.7 + 1.5 * float(st.get("lever", 0.0))), Vector3(0.95, 2.35, 3.0))
	for i in 68:                                    # the tracks go round
		var s := -1.0 if i < 34 else 1.0
		var u := fposmod((i % 34) * 0.29 - _roll, 34 * 0.29)
		var p := Vector3.ZERO
		var a := 0.0
		if u < 3.7:
			p = Vector3(0, 0.05, -1.85 + u)
			a = PI
		elif u < 4.93:
			var k := (u - 3.7) / 1.23
			p = Vector3(0, 0.55 - 0.5 * cos(k * PI), 1.85 + 0.5 * sin(k * PI))
			a = PI + k * PI
		elif u < 8.63:
			p = Vector3(0, 1.05, 1.85 - (u - 4.93))
		else:
			var k := (u - 8.63) / 1.23
			p = Vector3(0, 0.55 + 0.5 * cos(k * PI), -1.85 - 0.5 * sin(k * PI))
			a = k * PI
		_plates.set_instance_transform(i, Transform3D(Basis(Vector3.RIGHT, -a), p + Vector3(s * 1.55, 0, 0.6)))
	(_b["plates"] as Node3D).global_transform = o
	for a in 4:                                     # four arms of roots, that never keep still
		var s := -1.0 if a % 2 == 0 else 1.0
		var front := a < 2
		var from := o * Vector3(s * 1.15, 2.7 if front else 2.9, -1.0 if front else 1.9)
		var rest := pos + r * s * (2.5 + 0.4 * sin(_t * 0.8 + a)) + f * ((2.6 if front else -1.6) + 0.5 * sin(_t * 1.1 + a * 2.0)) + Vector3(0, lerpf(0.25, 1.5 + 0.8 * sin(_t * 1.6 + a), awake), 0)
		var to: Vector3 = rest.lerp(st.get("aim", rest), (0.75 * sin(_t * 2.0 + a) * 0.5 + 0.4) * awake if front else 0.0)
		if st.get("off", false) or sag > 0.0:
			to = Vector3(to.x, float(ground.call(to.x, to.z)) + 0.15, to.z)
		var d := (to - from).limit_length(4.1)
		var last := from
		for i in 4:
			var k := (i + 1) / 4.0
			var p := from + d * k + Vector3(0, sin(k * PI) * (1.1 - 0.5 * sag), 0) + r * 0.22 * sin(_t * 2.1 + a * 1.7 + i) * awake
			var n: Node3D = _b["root%d_%d" % [a, i]]
			ClockjawModel._aim(n, last, p, f)
			n.global_transform = n.global_transform.scaled_local(Vector3(1.25 - 0.22 * i, last.distance_to(p), 1.25 - 0.22 * i))
			last = p
		ClockjawModel._aim(_b["claw%d" % a], last, last + (d.normalized() + Vector3(0, -0.6, 0)).normalized(), f)
	_smoke.global_position = o * Vector3(0.9, 4.2, 2.6)
	_smoke.emitting = awake > 0.3 and not st.get("off", false)
