extends RefCounted
## The creatures' bodies, sculpted with flesh.gd: every function here makes the mesh of one part, once, while the forest
## loads (beast_model.gd moves them). Limbs hang down -Y from their joint; heads face -Z.

const Flesh := preload("res://scripts/game/flesh.gd")
const NAIL := Color(0.05, 0.04, 0.032)
const BONE := Color(0.56, 0.48, 0.35)
const RAW := Color(0.2, 0.025, 0.02)          # what's under the skin
const HAIR := Color(0.025, 0.02, 0.018)


static func _rgb(c: Color, a: float) -> Color:
	return Color(c.r, c.g, c.b, a)


static func _wet(b, rough: float) -> void:
	b.prm = Color(rough, 0.0, 0.0, 0.0)


static func _bone(b, k := 1.0) -> void:
	b.raw(BONE * k, 0.55)


## Ribs pushing through the skin of a chest between y0 and y1 (they slope down to the front), and a spine down its back.
static func _ribs(y0: float, y1: float, gap: float, deep := 0.1) -> Callable:
	return func(_k: float, out: Vector3, v: Vector3) -> float:
		var on := smoothstep(y0, y0 + 0.03, v.y) * (1.0 - smoothstep(y1 - 0.03, y1, v.y)) * smoothstep(0.98, 0.7, absf(out.z))
		var rib := pow(absf(sin((v.y + 0.1 * out.z * gap * 6.0) / gap * PI)), 0.7)
		return 1.0 + deep * (rib - 0.6) * on + 0.13 * smoothstep(0.9, 1.0, out.z) * (0.6 + 0.4 * sin(v.y * 95.0))


## Skin that goes dark in the hollows between the ribs.
static func _rib_paint(c: Color, dark: Color, y0: float, y1: float, gap: float, pattern: float) -> Callable:
	return func(_k: float, out: Vector3, v: Vector3) -> Color:
		var on := smoothstep(y0, y0 + 0.03, v.y) * (1.0 - smoothstep(y1 - 0.03, y1, v.y))
		var rib := pow(absf(sin((v.y + 0.1 * out.z * gap * 6.0) / gap * PI)), 0.7)
		return _rgb(dark.lerp(c, clampf(rib * 1.25, 0.0, 1.0)).lerp(c, 1.0 - on), pattern)


# ---------------------------------------------------------------- the ones on two legs
static func two(b, kind: String, part: String, d: Dictionary) -> void:
	var c: Color = {"copycat": Color(0.6, 0.47, 0.4), "watcher": Color(0.74, 0.73, 0.69), "bonehowl": Color(0.2, 0.155, 0.125), "grey": Color(0.4, 0.43, 0.4)}[kind]
	var pat := Flesh.HIDE if kind == "bonehowl" else Flesh.PALE
	var r0: float = d["r"][0]
	var r1: float = d["r"][1]
	_wet(b, {"copycat": 0.55, "watcher": 0.5, "bonehowl": 0.8, "grey": 0.55}[kind])
	# the watcher's hands and feet are black, as if burnt
	var fade := func(from: float, to: float) -> Callable: return func(_k: float, _o: Vector3, v: Vector3) -> Color:
		return _rgb(c.lerp(Color(0.02, 0.018, 0.018), smoothstep(from, to, -v.y) if kind == "watcher" else 0.0), pat)
	match part:
		"thigh":
			var l: float = d["thigh"]
			Flesh.limb(b, [[Vector3(0, 0.06, 0), r0 * 0.5, r0 * 0.5], [Vector3.ZERO, r0 * 1.0, r0 * 1.12], [Vector3(0, -l * 0.3, -0.004), r0 * 0.86, r0 * 1.0], [Vector3(0, -l * 0.72, 0), r0 * 0.5, r0 * 0.58], [Vector3(0, -l * 0.95, -0.006), r0 * 0.68, r0 * 0.78], [Vector3(0, -l * 1.05, 0), r0 * 0.4, r0 * 0.4]], c, pat, 0.09, 2.0)
		"shin":
			var l: float = d["shin"]
			Flesh.limb(b, [[Vector3(0, 0.03, 0), r0 * 0.4, r0 * 0.4], [Vector3(0, -0.01, -0.006), r0 * 0.66, r0 * 0.74], [Vector3(0, -l * 0.25, r0 * 0.2), r0 * 0.52, r0 * 0.72], [Vector3(0, -l * 0.62, 0), r0 * 0.36, r0 * 0.4], [Vector3(0, -l * 0.93, 0), r0 * 0.36, r0 * 0.44], [Vector3(0, -l, 0), r0 * 0.3, r0 * 0.3]], c, pat, 0.09, 5.0, 11, 3, fade.call(l * 0.4, l * 0.95))
			var ink: Color = Color(0.02, 0.018, 0.018) if kind == "watcher" else c * 0.8
			var f := r0 * 1.0
			Flesh.limb(b, [[Vector3(0, -l + 0.03, f * 0.9), f * 0.3, f * 0.25], [Vector3(0, -l + 0.02, f * 0.4), f * 0.42, f * 0.45], [Vector3(0, -l + 0.02, -f * 0.6), f * 0.46, f * 0.4], [Vector3(0, -l - 0.005, -f * 1.7), f * 0.62, f * 0.22], [Vector3(0, -l - 0.01, -f * 2.0), f * 0.5, f * 0.14]], ink, pat, 0.1, 1.0, 9, 2)
			for i in 4:
				var x := (i - 1.5) * f * 0.32
				b.raw(ink, 0.6)
				b.col.a = pat
				b.cyl(Vector3(x, -l, -f * 1.8), Vector3(x * 1.35, -l - 0.012, -f * 2.7), f * 0.14, 5, false, f * 0.1)
				b.raw(NAIL, 0.35)
				b.cyl(Vector3(x * 1.35, -l - 0.012, -f * 2.7), Vector3(x * 1.5, -l - 0.03, -f * (3.3 if kind != "grey" else 2.9)), f * 0.09, 4, false, 0.001)
		"upper":
			var l: float = d["upper"]
			Flesh.limb(b, [[Vector3(0, 0.05, 0), r0 * 0.4, r0 * 0.4], [Vector3.ZERO, r0 * 0.86, r0 * 0.9], [Vector3(0, -l * 0.3, 0), r0 * 0.56, r0 * 0.64], [Vector3(0, -l * 0.72, 0), r0 * 0.38, r0 * 0.42], [Vector3(0, -l * 0.97, 0.004), r0 * 0.52, r0 * 0.56], [Vector3(0, -l * 1.05, 0), r0 * 0.3, r0 * 0.3]], c, pat, 0.1, 3.0)
			if kind == "bonehowl":
				_shreds(b, c, l, 7, 4)
		"fore":
			var l: float = d["fore"]
			Flesh.limb(b, [[Vector3(0, 0.03, 0), r1 * 0.5, r1 * 0.5], [Vector3.ZERO, r1 * 0.92, r1 * 0.96], [Vector3(0, -l * 0.28, 0), r1 * 0.95, r1 * 0.86], [Vector3(0, -l * 0.72, 0), r1 * 0.56, r1 * 0.58], [Vector3(0, -l, 0), r1 * 0.66, r1 * 0.5], [Vector3(0, -l - 0.03, 0), r1 * 0.4, r1 * 0.3]], c, pat, 0.09, 7.0, 11, 3, fade.call(l * 0.25, l * 0.85))
			var ink: Color = Color(0.02, 0.018, 0.018) if kind == "watcher" else (c.lerp(RAW, 0.35) if kind != "grey" else c * 0.85)
			var e: Array = {"copycat": [0.05, 0.16, 0.08], "watcher": [0.05, 0.27, 0.12], "bonehowl": [0.066, 0.2, 0.15], "grey": [0.032, 0.13, 0.0]}[kind]
			Flesh.hand(b, Vector3(0, -l + 0.01, 0), e[0], e[1], e[2], ink, NAIL, pat, 4 if kind != "grey" else 3)
			if kind == "bonehowl":
				_shreds(b, c, l * 0.6, 6, 8)
		"torso":
			_torso(b, kind, c, pat, d)
		"head":
			var w: float = d["wide"]
			Flesh.limb(b, [[Vector3(0, -float(d["neck"]) * 1.1, 0.012), w * 0.17, w * 0.19], [Vector3(0, -0.02, 0.012), w * 0.18, w * 0.2], [Vector3(0, 0.09, 0.02), w * 0.2, w * 0.22]], c, pat, 0.05, 2.0, 10, 3)
			match kind:
				"copycat": _copycat(b, c)
				"watcher": _watcher(b, c)
				"bonehowl": _bonehowl(b)
				"grey": _grey(b, c)


## Strips of old hide hanging off an arm.
static func _shreds(b, c: Color, l: float, n: int, sd: int) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = sd
	for i in n:
		var a := r.randf() * TAU
		var o := Vector3(cos(a), 0, sin(a))
		var p := Vector3(0, -l * r.randf_range(0.05, 0.9), 0) + o * 0.045
		b.raw(c * r.randf_range(0.5, 1.2), 0.95)
		Flesh.strand(b, [p, p + o * 0.03 + Vector3(0, -0.08, 0), p + o * 0.04 + Vector3(0.01, -r.randf_range(0.16, 0.34), 0)], 0.018, 0.002, 4)


static func _torso(b, kind: String, c: Color, pat: float, d: Dictionary) -> void:
	var t: float = d["torso"]
	var w: float = d["wide"]
	var hip: float = float(d["hips"]) + float(d["r"][0])
	var y0 := t * 0.36
	var y1 := t * 0.92
	var gap := t * 0.085
	var dark: Color = {"copycat": RAW * 1.1, "watcher": Color(0.3, 0.28, 0.29), "bonehowl": Color(0.09, 0.012, 0.01), "grey": Color(0.16, 0.18, 0.17)}[kind]
	Flesh.limb(b, [[Vector3(0, -0.13, 0), hip * 0.4, hip * 0.35], [Vector3(0, -0.05, 0), hip * 1.02, hip * 0.72], [Vector3(0, t * 0.08, 0.01), hip * 0.86, hip * 0.56], [Vector3(0, t * 0.24, 0.02), w * 0.5, w * 0.34], [Vector3(0, t * 0.42, 0.0), w * 0.74, w * 0.52], [Vector3(0, t * 0.62, -0.01), w * 0.95, w * 0.68], [Vector3(0, t * 0.82, 0.0), w * 0.98, w * 0.66], [Vector3(0, t * 0.96, 0.02), w * 0.86, w * 0.44], [Vector3(0, t * 1.03, 0.02), w * 0.3, w * 0.26]],
		c, pat, 0.05, 4.0, 22, 5, _rib_paint(c, dark, y0, y1, gap, pat), _ribs(y0, y1, gap, 0.2 if kind != "grey" else 0.1))
	var n: float = d["neck"]
	Flesh.limb(b, [[Vector3(0, t * 0.94, 0.02), w * 0.3, w * 0.3], [Vector3(0, t + n * 0.3, 0.005), w * 0.2, w * 0.22], [Vector3(0, t + n * 1.1, 0), w * 0.18, w * 0.2]], c, pat, 0.05, 2.0, 10, 3)
	b.raw(c * 0.9, 0.5)
	b.col.a = pat
	for s: float in [-1.0, 1.0]:
		Flesh.strand(b, [Vector3(s * 0.015, t * 0.94, -w * 0.4), Vector3(s * w * 0.55, t * 0.99, -w * 0.38), Vector3(s * w * 1.0, t * 0.985, -0.01)], 0.015, 0.013, 6)          # collar bones
		Flesh.strand(b, [Vector3(s * w * 0.12, t * 0.95, -w * 0.3), Vector3(s * w * 0.14, t + n * 0.9, -w * 0.12)], 0.011, 0.009, 5)          # and the cords of its neck
	if kind == "bonehowl":
		var r := RandomNumberGenerator.new()
		r.seed = 5
		for i in 110:                             # matted fur on its shoulders and down its back
			var a := r.randf_range(-0.4, PI + 0.4)
			var y := t * r.randf_range(0.45, 1.06)
			var p := Vector3(cos(a) * w * 1.05, y, sin(a) * w * 0.7)
			b.raw(Color(0.1, 0.075, 0.055) * r.randf_range(0.5, 1.5), 0.98)
			Flesh.strand(b, [p, p + Vector3(cos(a) * 0.05, -0.1, sin(a) * 0.07 + 0.02), p + Vector3(cos(a) * 0.05, -r.randf_range(0.2, 0.36), sin(a) * 0.07)], 0.026, 0.002, 4)


## It has somebody else's face on, and it's put it on a bit crooked.
static func _copycat(b, c: Color) -> void:
	_wet(b, 0.42)
	var smile := func(x: float) -> float: return -0.52 + 0.62 * x * x
	var shape := func(d: Vector3) -> float:
		var m := 1.0 - 0.16 * smoothstep(-0.1, -0.95, d.y)
		for s: float in [-1.0, 1.0]:
			m += -0.2 * Flesh.near(d, s * 0.37, 0.16, 0.19, 0.15) + 0.07 * Flesh.near(d, s * 0.62, -0.06, 0.17, 0.12) - 0.09 * Flesh.near(d, s * 0.6, -0.42, 0.16, 0.2)
		m += 0.07 * Flesh.near(d, 0.0, 0.4, 0.6, 0.1) + 0.1 * Flesh.near(d, 0.0, 0.0, 0.09, 0.22) + 0.1 * Flesh.near(d, 0.0, -0.17, 0.13, 0.08) + 0.08 * Flesh.near(d, 0.0, -0.86, 0.22, 0.14)
		if d.z < 0.0:
			m -= 0.3 * exp(-pow((d.y - float(smile.call(d.x))) / 0.1, 2.0)) * smoothstep(0.74, 0.6, absf(d.x))
		return m
	var paint := func(d: Vector3, far: float) -> Color:
		var k := c * 1.12
		for s: float in [-1.0, 1.0]:
			k = k.lerp(Color(0.07, 0.02, 0.025), 0.93 * Flesh.near(d, s * 0.37, 0.16, 0.2, 0.17))
		if d.z < 0.0:
			var off := absf(d.y - float(smile.call(d.x)))
			k = k.lerp(Color(0.16, 0.012, 0.012), smoothstep(0.24, 0.13, off) * smoothstep(0.84, 0.7, absf(d.x)))
			k = k.lerp(Color(0.012, 0.0, 0.0), smoothstep(0.9, 0.72, far) * smoothstep(0.16, 0.08, off))
		return _rgb(k.lerp(RAW * 0.8, smoothstep(0.02, 0.16, d.z)), Flesh.PALE if d.z < 0.08 else Flesh.HIDE)
	var at := Vector3(0, 0.13, 0)
	var egg := Vector3(0.1, 0.15, 0.12)
	Flesh.sculpt(b, at, egg, shape, paint, 40, 28)
	for i in 21:                                  # far too many teeth
		var x := (i - 10) / 10.0 * 0.62
		var y: float = smile.call(x)
		for up: float in [1.0, -1.0]:
			var d := Vector3(x, y + up * 0.075, -sqrt(maxf(0.01, 1.0 - x * x - y * y)))
			var e := Vector3(x, y - up * 0.012, d.z)
			b.raw(Color(0.66, 0.57, 0.38) * (0.75 + 0.3 * absf(sin(i * 3.1 + up))), 0.3)
			b.cyl(at + d.normalized() * egg * 0.9, at + e.normalized() * egg * (0.9 + 0.012 * sin(i * 2.0)), 0.0064, 6, true, 0.0054)
	for s: float in [-1.0, 1.0]:                  # eyes that never shut
		var p := at + Vector3(s * 0.037, 0.023, -0.089)
		b.raw(Color(0.72, 0.68, 0.6), 0.12)
		b.sphere(p, 0.0135, 12, 8)
		b.raw(Color(0.005, 0.005, 0.005), 0.08)
		b.sphere(p + Vector3(-s * 0.002, 0.0, -0.0112), 0.0042, 8, 5)
	b.raw(HAIR, 0.8)                             # stitches where the face ends
	for i in 15:
		for s: float in [-1.0, 1.0]:
			var a := 0.45 + 2.2 * i / 14.0
			var p := at + Vector3(s * sin(a), cos(a), 0.04) * egg * 1.02
			b.cyl(p + Vector3(0, 0.003, -0.014), p + Vector3(0, -0.003, 0.014), 0.0022, 4)


## Thin wet hair from the top and the back of a head, hanging l long.
static func _hair(b, at: Vector3, egg: Vector3, n: int, short: float, long: float, sd: int) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = sd
	for i in n:
		var a := r.randf_range(-0.35, PI + 0.35)
		var up := r.randf_range(0.35, 0.95)
		var d := Vector3(cos(a) * sqrt(1.0 - up * up), up, sin(a) * sqrt(1.0 - up * up))
		var p := at + d * egg * 1.0
		var o := (d * Vector3(1, 0, 1)).normalized()
		var side := at + Vector3(o.x * egg.x, 0.02, o.z * egg.z) * 1.12
		var l := r.randf_range(short, long)
		b.raw(HAIR * r.randf_range(0.6, 2.0), 0.4)
		Flesh.strand(b, [p, p.lerp(Vector3(side.x, p.y, side.z), 0.7) + Vector3(0, 0.012, 0), Vector3(side.x, at.y - 0.02, side.z), Vector3(side.x * 1.05, at.y - l * 0.6, side.z * 1.05 + 0.01), Vector3(side.x * 0.95 + r.randf_range(-0.02, 0.02), at.y - l, side.z)], 0.0085, 0.0015, 4)


## White as china, with its mouth pulled open in a scream you can't hear, and black tears.
static func _watcher(b, c: Color) -> void:
	_wet(b, 0.3)
	var shape := func(d: Vector3) -> float:
		var m := 1.0 - 0.14 * smoothstep(0.0, -1.0, d.y)
		for s: float in [-1.0, 1.0]:
			m += -0.34 * Flesh.near(d, s * 0.37, 0.12, 0.16, 0.19) + 0.05 * Flesh.near(d, s * 0.62, -0.12, 0.16, 0.12) - 0.1 * Flesh.near(d, s * 0.5, -0.5, 0.13, 0.24)
		return m + 0.05 * Flesh.near(d, 0.0, 0.4, 0.6, 0.1) + 0.05 * Flesh.near(d, 0.0, 0.02, 0.07, 0.16) - 0.5 * Flesh.near(d, 0.0, -0.58, 0.17, 0.27)
	var paint := func(d: Vector3, far: float) -> Color:
		var k := c * 1.08
		if d.z < 0.0:
			var tear := exp(-pow((absf(d.x) - 0.37 - 0.03 * sin(d.y * 9.0)) / 0.05, 2.0)) * smoothstep(0.1, 0.0, d.y) * smoothstep(-0.98, -0.5, d.y)
			k = k.lerp(Color(0.02, 0.015, 0.02), 0.9 * tear)
			k = k.lerp(Color(0.3, 0.26, 0.28), 0.8 * smoothstep(1.0, 0.92, far))
			k = k.lerp(Color(0.004, 0.003, 0.004), smoothstep(0.92, 0.78, far))
		return _rgb(k, Flesh.PALE)
	var at := Vector3(0, 0.17, 0)
	var egg := Vector3(0.118, 0.215, 0.13)
	Flesh.sculpt(b, at, egg, shape, paint, 40, 34)
	b.raw(Color(0.85, 0.85, 0.9), 0.1, 0.0, 0.05)
	for s: float in [-1.0, 1.0]:                  # deep in there, two pinpricks
		b.sphere(at + Vector3(s * 0.042, 0.024, -0.082), 0.0038, 6, 4)
	b.raw(Color(0.5, 0.45, 0.36), 0.4)
	for i in 9:                                   # little teeth, all the way round
		var a := TAU * i / 9.0
		var p := at + Vector3(sin(a) * 0.017, -0.125 + cos(a) * 0.05, -0.082)
		b.cyl(p, p - Vector3(sin(a) * 0.006, cos(a) * 0.012, 0.004), 0.0035, 4, false, 0.001)
	_hair(b, at, egg, 110, 0.45, 0.95, 4)


## A deer's skull, picked clean: the bonehowl wears it, and so does the stag (bigger). k: how big. mess: blood on its muzzle.
static func skull(b, k: float, mess := 1.0) -> void:
	_wet(b, 0.6)
	var stain := func(v: Vector3) -> float: return 0.55 + 0.45 * Flesh.lumps(v / k * 1.4, 3.0)
	var shape := func(d: Vector3) -> float:
		var m := 1.0
		for s: float in [-1.0, 1.0]:
			m += -0.42 * Flesh.near(d, s * 0.62, 0.06, 0.24, 0.24) + 0.1 * Flesh.near(d, s * 0.6, 0.42, 0.25, 0.1) + 0.07 * Flesh.near(d, s * 0.68, -0.32, 0.2, 0.1)
		return m
	var paint := func(d: Vector3, far: float) -> Color:
		var c := BONE * (0.6 + 0.45 * float(stain.call(d * 0.12 * k)))
		return _rgb(c.lerp(Color(0.006, 0.003, 0.003), smoothstep(0.94, 0.74, far)), 0.0)
	Flesh.sculpt(b, Vector3(0, 0.12, -0.02) * k, Vector3(0.115, 0.115, 0.14) * k, shape, paint, 32, 22)
	var snout := func(u: float, out: Vector3, v: Vector3) -> Color:
		var c := BONE * (0.6 + 0.45 * float(stain.call(v)))
		c = c.lerp(Color(0.006, 0.003, 0.003), 0.95 * smoothstep(0.62, 0.86, u) * smoothstep(0.55, 0.85, out.y))          # the hole of its nose
		return _rgb(c.lerp(Color(0.13, 0.008, 0.006), mess * smoothstep(0.45, 1.0, u) * smoothstep(0.35, -0.5, out.y)), 0.0)
	Flesh.limb(b, [[Vector3(0, 0.12, -0.06) * k, 0.06 * k, 0.06 * k], [Vector3(0, 0.095, -0.13) * k, 0.072 * k, 0.062 * k], [Vector3(0, 0.05, -0.22) * k, 0.05 * k, 0.046 * k], [Vector3(0, 0.005, -0.33) * k, 0.037 * k, 0.033 * k], [Vector3(0, -0.028, -0.41) * k, 0.042 * k, 0.022 * k], [Vector3(0, -0.04, -0.44) * k, 0.025 * k, 0.01 * k]], BONE, 0.0, 0.05, 2.0, 16, 4, snout)
	for s: float in [-1.0, 1.0]:                  # the lower jaw: two thin blades of bone, hanging open
		b.raw(BONE * 0.72, 0.6)
		Flesh.strand(b, [Vector3(s * 0.085, 0.1, -0.02) * k, Vector3(s * 0.075, 0.0, -0.06) * k, Vector3(s * 0.055, -0.055, -0.18) * k, Vector3(s * 0.028, -0.105, -0.32) * k, Vector3(s * 0.012, -0.125, -0.385) * k], 0.018 * k, 0.011 * k, 6)
		for i in 9:
			var u := i / 8.0
			_bone(b, 1.05 - 0.3 * mess * u)
			var p := Vector3(s * lerpf(0.058, 0.03, u), lerpf(0.045, -0.035, u), lerpf(-0.14, -0.385, u)) * k
			var l := (0.022 if i < 6 else 0.05) * k
			b.cyl(p, p + Vector3(-s * 0.003 * k, -l, 0), 0.0085 * k, 5, false, 0.0015 * k)
			var q := Vector3(s * lerpf(0.062, 0.016, u), lerpf(-0.038, -0.115, u), lerpf(-0.14, -0.375, u)) * k
			b.cyl(q, q + Vector3(0, l * 0.9, 0), 0.0075 * k, 5, false, 0.0012 * k)


## Branching antlers, growing out to one side, with what they've been dragged through still hanging in them.
static func antler(b, o: Vector3, side: float, size: float, sd: int) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = sd
	var last := o
	var dir := Vector3(side * 0.8, 0.7, 0.2).normalized()
	for i in 7:
		var p := last + dir * size * 0.23
		b.raw(Color(0.3, 0.22, 0.14).lerp(BONE, i / 6.0), 0.7)
		b.cyl(last, p, 0.034 * size * (1.0 - i * 0.12), 7, false, 0.034 * size * (0.88 - i * 0.12))
		b.sphere(p, 0.034 * size * (0.9 - i * 0.12), 6, 4)
		if i > 0:
			var tine := (Vector3(side * r.randf_range(-0.25, 0.1), 1.0, -0.7 + 0.24 * i) + dir * 0.3).normalized()
			var m := p + tine * size * (0.2 - i * 0.014)
			b.cyl(p, m, 0.021 * size, 5, false, 0.014 * size)
			b.cyl(m, m + (tine + Vector3(0, 0.6, -0.2)).normalized() * size * (0.17 - i * 0.012), 0.014 * size, 5, false, 0.0015)
			if r.randf() < 0.75:                  # a strip of something
				var l := size * r.randf_range(0.18, 0.5)
				b.raw([Color(0.13, 0.03, 0.025), Color(0.09, 0.1, 0.04), Color(0.12, 0.1, 0.08)][i % 3], 0.95)
				Flesh.strand(b, [p, p + Vector3(0.02 * size, -l * 0.5, 0.01), p + Vector3(-0.01 * size, -l, 0)], 0.017 * size, 0.003, 4)
		last = p
		dir = (dir + Vector3(side * (0.05 if i < 3 else -0.4), 0.25, -0.05)).normalized()


static func _bonehowl(b) -> void:
	skull(b, 1.0)
	for s: float in [-1.0, 1.0]:
		antler(b, Vector3(s * 0.065, 0.205, 0.02), s, 0.98, 7 if s < 0.0 else 12)
	_hair(b, Vector3(0, 0.1, 0.03), Vector3(0.09, 0.1, 0.1), 50, 0.2, 0.42, 21)


## Its eyes take up half its face, and you can see yourself in them.
static func _grey(b, c: Color) -> void:
	_wet(b, 0.5)
	var shape := func(d: Vector3) -> float:
		var m := 1.0 - 0.38 * smoothstep(0.1, -0.95, d.y) + 0.04 * sin(d.x * 9.0 + 1.0) * smoothstep(0.4, 0.9, d.y)
		for s: float in [-1.0, 1.0]:
			m += -0.13 * Flesh.near(d, s * 0.45, -0.08, 0.26, 0.22) + 0.06 * Flesh.near(d, s * 0.45, 0.26, 0.3, 0.09) - 0.07 * Flesh.near(d, s * 0.4, -0.6, 0.12, 0.16)
		return m - 0.07 * Flesh.near(d, 0.0, -0.78, 0.2, 0.035)
	var paint := func(d: Vector3, _far: float) -> Color:
		var k := c * (1.0 - 0.3 * smoothstep(0.2, 0.9, d.y) * absf(sin(d.x * 7.0)))
		for s: float in [-1.0, 1.0]:
			k = k.lerp(Color(0.07, 0.07, 0.075), 0.85 * Flesh.near(d, s * 0.45, -0.08, 0.3, 0.26))
		return _rgb(k.lerp(Color(0.02, 0.01, 0.01), Flesh.near(d, 0.0, -0.78, 0.17, 0.03)), Flesh.PALE)
	Flesh.sculpt(b, Vector3(0, 0.17, 0.01), Vector3(0.155, 0.185, 0.175), shape, paint, 36, 26)
	b.raw(Color(0.004, 0.004, 0.007), 0.05, 0.2)
	for s: float in [-1.0, 1.0]:
		b.push_at(Vector3(s * 0.062, 0.148, -0.118), Basis(Vector3.BACK, s * 0.6) * Basis(Vector3.UP, -s * 0.35))
		b.sphere(Vector3.ZERO, 0.052, 16, 10, Vector3(1.0, 0.72, 0.52))
		b.pop()
	b.raw(Color(0.05, 0.05, 0.05), 0.6)
	for s: float in [-1.0, 1.0]:
		b.sphere(Vector3(s * 0.01, 0.078, -0.122), 0.0035, 6, 4)


# ---------------------------------------------------------------- the ones on four
## Skin and bones, and a mouth like a drain.
static func crawler(b, part: String, d: Dictionary) -> void:
	var c := Color(0.43, 0.34, 0.31)
	var r: float = d["r"] * 0.86
	_wet(b, 0.52)
	match part:
		"up":
			var l: float = d["l1"]
			Flesh.limb(b, [[Vector3(0, 0.05, 0), r * 0.7, r * 0.7], [Vector3.ZERO, r * 1.5, r * 1.6], [Vector3(0, -l * 0.35, 0), r * 0.95, r * 1.1], [Vector3(0, -l * 0.8, 0), r * 0.55, r * 0.6], [Vector3(0, -l, 0), r * 0.85, r * 0.9], [Vector3(0, -l - 0.05, 0.01), r * 0.3, r * 0.3]], c, Flesh.PALE, 0.13, 2.0)
		"low":
			var l: float = d["l2"]
			Flesh.limb(b, [[Vector3(0, 0.03, 0), r * 0.4, r * 0.4], [Vector3.ZERO, r * 0.75, r * 0.8], [Vector3(0, -l * 0.3, 0), r * 0.7, r * 0.62], [Vector3(0, -l * 0.8, 0), r * 0.4, r * 0.4], [Vector3(0, -l + 0.03, 0), r * 0.5, r * 0.45]], c.lerp(RAW, 0.12), Flesh.PALE, 0.13, 6.0)
			b.push_at(Vector3(0, -l + 0.03, 0), Basis(Vector3.RIGHT, 0.95))
			Flesh.hand(b, Vector3.ZERO, 0.045, 0.13, 0.09, c.lerp(RAW, 0.4), NAIL, Flesh.PALE)
			b.pop()
		"body":
			var ribs := func(_k: float, out: Vector3, v: Vector3) -> float:
				var on := smoothstep(-0.62, -0.5, v.z) * smoothstep(0.12, 0.0, v.z) * smoothstep(1.0, 0.75, out.y)
				return 1.0 + 0.34 * on * (pow(absf(sin((v.z - 0.12 * out.y) * 38.0)), 0.7) - 0.6)
			var paint := func(_k: float, out: Vector3, v: Vector3) -> Color:
				var on := smoothstep(-0.62, -0.5, v.z) * smoothstep(0.12, 0.0, v.z)
				var rib := pow(absf(sin((v.z - 0.12 * out.y) * 38.0)), 0.7)
				return _rgb(c.lerp(RAW, on * clampf(1.0 - rib * 1.3, 0.0, 0.85)).lerp(c * 0.55, 0.6 * smoothstep(0.4, 1.0, out.y)), Flesh.PALE)
			Flesh.limb(b, [[Vector3(0, 0.02, -0.7), 0.05, 0.06], [Vector3(0, 0.0, -0.58), 0.13, 0.11], [Vector3(0, -0.02, -0.4), 0.19, 0.185], [Vector3(0, -0.02, -0.15), 0.165, 0.17], [Vector3(0, 0.06, 0.08), 0.07, 0.065], [Vector3(0, 0.08, 0.28), 0.07, 0.065], [Vector3(0, 0.03, 0.46), 0.15, 0.11], [Vector3(0, -0.02, 0.6), 0.06, 0.05]], c, Flesh.PALE, 0.07, 3.0, 20, 5, paint, ribs)
			for i in 15:                                # its spine comes through its back
				var k := i / 14.0
				var p := Vector3(0, lerpf(0.12, 0.15, sin(k * PI)) + 0.035 * sin(k * PI), lerpf(-0.62, 0.5, k))
				_bone(b, 0.7)
				b.cyl(p - Vector3(0, 0.05, 0), p + Vector3(0, 0.07 + 0.05 * sin(k * PI), 0.05), 0.019, 5, false, 0.003)
		"head":
			var mouth := Vector2(0.0, -0.16)
			var shape := func(v: Vector3) -> float:
				var off := Vector2(v.x, v.y).distance_to(mouth) if v.z < 0.0 else 9.0
				var m := 1.0 + 0.09 * exp(-pow((off - 0.62) / 0.12, 2.0)) - 0.62 * smoothstep(0.52, 0.3, off)
				return m + 0.05 * sin(atan2(v.y - mouth.y, v.x) * 11.0) * smoothstep(1.1, 0.6, off) * smoothstep(0.45, 0.6, off)
			var paint := func(v: Vector3, _far: float) -> Color:
				var off := Vector2(v.x, v.y).distance_to(mouth) if v.z < 0.0 else 9.0
				return _rgb(c.lerp(RAW, smoothstep(0.78, 0.55, off)).lerp(Color(0.02, 0.002, 0.002), smoothstep(0.5, 0.22, off)), Flesh.PALE)
			Flesh.sculpt(b, Vector3(0, 0.02, -0.08), Vector3(0.13, 0.125, 0.185), shape, paint, 36, 26)
			for ring in 3:
				var n := 16 - ring * 4
				for i in n:
					var a := TAU * (i + 0.5 * ring) / n
					var o := Vector3(cos(a), sin(a), 0)
					var p := Vector3(0, 0.0, -0.225 + 0.035 * ring) + o * Vector3(0.076, 0.072, 0) * (1.0 - 0.27 * ring)
					_bone(b, 1.2 - 0.2 * ring)
					b.cyl(p, p - o * 0.03 + Vector3(0, 0, -0.032 if i % 2 == 0 else -0.02), 0.0095, 5, false, 0.001)


## Something that used to be a deer.
static func stag(b, part: String, d: Dictionary) -> void:
	var c := Color(0.23, 0.165, 0.115)
	var r: float = d["r"]
	_wet(b, 0.8)
	match part:
		"up":
			var l: float = d["l1"]
			Flesh.limb(b, [[Vector3(0, 0.2, 0), r * 0.9, r * 1.2], [Vector3.ZERO, r * 1.45, r * 2.0], [Vector3(0, -l * 0.4, 0), r * 0.95, r * 1.25], [Vector3(0, -l * 0.85, 0), r * 0.55, r * 0.65], [Vector3(0, -l, 0), r * 0.7, r * 0.8], [Vector3(0, -l - 0.06, 0), r * 0.4, r * 0.4]], c, Flesh.HIDE, 0.1, 2.0, 13)
		"low":
			var l: float = d["l2"]
			Flesh.limb(b, [[Vector3(0, 0.06, 0), r * 0.4, r * 0.4], [Vector3.ZERO, r * 0.66, r * 0.74], [Vector3(0, -l * 0.3, 0), r * 0.42, r * 0.46], [Vector3(0, -l * 0.8, 0), r * 0.38, r * 0.4], [Vector3(0, -l * 0.9, 0), r * 0.55, r * 0.6], [Vector3(0, -l + 0.06, 0), r * 0.5, r * 0.5]], c, Flesh.HIDE, 0.1, 5.0, 11, 3, func(k: float, _o: Vector3, _v: Vector3) -> Color: return _rgb(c.lerp(Color(0.05, 0.035, 0.03), k), Flesh.HIDE))
			b.raw(Color(0.03, 0.026, 0.022), 0.4)
			for s: float in [-1.0, 1.0]:              # hooves, split
				b.cyl(Vector3(s * 0.035, -l + 0.12, 0), Vector3(s * 0.05, -l - 0.02, -0.06), 0.05, 7, true, 0.062)
		"body":
			var gone := func(v: Vector3) -> float: return smoothstep(-0.62, -0.42, v.z) * smoothstep(0.82, 0.6, v.z)          # where you see its ribs
			var ribs := func(_k: float, out: Vector3, v: Vector3) -> float:
				return 1.0 + 0.13 * float(gone.call(v)) * smoothstep(1.0, 0.7, out.y) * (pow(absf(sin((v.z - 0.14 * out.y) * 17.0)), 0.6) - 0.65)
			var paint := func(_k: float, out: Vector3, v: Vector3) -> Color:
				var rib := pow(absf(sin((v.z - 0.14 * out.y) * 17.0)), 0.6)
				var on: float = float(gone.call(v)) * smoothstep(0.86, 0.55, absf(out.y))
				var k := c.lerp(Color(0.05, 0.004, 0.004), on * clampf(1.5 - rib * 1.7, 0.0, 1.0)).lerp(BONE * 0.75, on * smoothstep(0.82, 0.97, rib))
				return _rgb(k, Flesh.HIDE if on < 0.4 else 0.0)
			Flesh.limb(b, [[Vector3(0, -0.02, -1.22), 0.12, 0.2], [Vector3(0, 0, -1.02), 0.34, 0.46], [Vector3(0, -0.03, -0.68), 0.43, 0.56], [Vector3(0, 0.0, -0.2), 0.41, 0.5], [Vector3(0, 0.05, 0.3), 0.36, 0.4], [Vector3(0, 0.06, 0.72), 0.35, 0.36], [Vector3(0, 0.02, 1.1), 0.36, 0.42], [Vector3(0, -0.02, 1.32), 0.14, 0.2]], c, Flesh.HIDE, 0.05, 3.0, 26, 6, paint, ribs)
			Flesh.limb(b, [[Vector3(0, 0.0, -0.8), 0.2, 0.3], [Vector3(0, 0.35, -1.12), 0.23, 0.3], [Vector3(0, 0.72, -1.42), 0.15, 0.2], [Vector3(0, 1.0, -1.62), 0.12, 0.15]], c, Flesh.HIDE, 0.09, 6.0, 14, 4)
			for i in 13:                                # its backbone
				var k := i / 12.0
				var p := Vector3(0, lerpf(0.5, 0.36, k) + 0.05 * sin(k * 7.0), lerpf(-0.95, 1.1, k))
				_bone(b, 0.62)
				b.cyl(p - Vector3(0, 0.06, 0), p + Vector3(0, 0.12, 0.05), 0.045, 5, false, 0.014)
			var r2 := RandomNumberGenerator.new()
			r2.seed = 9
			for i in 150:                               # a black mane, and hide hanging in strips
				var mane := i < 105
				var k := r2.randf()
				var a := r2.randf_range(-0.6, PI + 0.6) if mane else (r2.randf_range(-0.7, 0.1) if i % 2 == 0 else r2.randf_range(PI - 0.1, PI + 0.7))
				var mid := Vector3(0, 0.05, -0.8).lerp(Vector3(0, 1.0, -1.6), k) if mane else Vector3(0, 0.0, r2.randf_range(-0.8, 0.9))
				var p := mid + Vector3(cos(a) * lerpf(0.26, 0.12, k), sin(a) * lerpf(0.3, 0.13, k), 0) if mane else mid + Vector3(cos(a) * 0.38, sin(a) * 0.4, 0)
				var l := r2.randf_range(0.3, 0.62) if mane else r2.randf_range(0.2, 0.55)
				b.raw(Color(0.05, 0.04, 0.035) * r2.randf_range(0.6, 1.8) if mane else c * r2.randf_range(0.4, 0.9), 0.97)
				Flesh.strand(b, [p, p + Vector3(cos(a) * 0.09, -l * 0.4, 0.02), p + Vector3(cos(a) * 0.07, -l, 0.03)], 0.034 if mane else 0.04, 0.003, 4)
		"head":
			skull(b, 1.62, 0.5)
			for s: float in [-1.0, 1.0]:
				antler(b, Vector3(s * 0.1, 0.33, 0.02), s, 2.35, 3 if s < 0.0 else 8)


## A star of raw feelers with a mouth in the middle, on a body like a wet sack.
static func digger(b, part: String) -> void:
	var c := Color(0.33, 0.235, 0.2)
	match part:
		"mound":                                                   # the ground, heaved up
			b.raw(Color(0.11, 0.075, 0.045), 1.0)
			b.col.a = 0.8
			var r := RandomNumberGenerator.new()
			r.seed = 3
			for i in 17:
				var a := r.randf() * TAU
				var q := r.randf() * 0.75
				b.sphere(Vector3(cos(a) * q, 0.02, sin(a) * q), r.randf_range(0.2, 0.42) * (1.1 - q), 7, 5, Vector3(1.1, 0.8, 1.0))
		"body":                                                    # +Y: up out of the ground
			_wet(b, 0.34)
			var folds := func(_k: float, _o: Vector3, v: Vector3) -> float: return 1.0 + 0.075 * pow(absf(sin(v.y * 12.5)), 0.6)
			var paint := func(_k: float, out: Vector3, v: Vector3) -> Color:
				var dirt := smoothstep(0.55, -0.35, v.y + 0.12 * sin(out.x * 6.0))
				return _rgb((c * (0.35 + 0.75 * pow(absf(sin(v.y * 12.5)), 0.6))).lerp(Color(0.075, 0.05, 0.032), dirt * 0.8), Flesh.PALE)
			Flesh.limb(b, [[Vector3(0, -1.7, 0), 0.3, 0.3], [Vector3(0, -1.4, 0), 0.5, 0.5], [Vector3(0, -0.3, 0), 0.55, 0.52], [Vector3(0, 0.35, 0.02), 0.58, 0.54], [Vector3(0, 0.9, 0.0), 0.5, 0.46], [Vector3(0, 1.3, -0.06), 0.4, 0.4], [Vector3(0, 1.62, -0.12), 0.2, 0.2]], c, Flesh.PALE, 0.05, 2.0, 26, 9, paint, folds)
			var r := RandomNumberGenerator.new()
			r.seed = 12
			b.raw(Color(0.04, 0.03, 0.025), 0.9)
			for i in 90:                                           # bristles
				var a := r.randf() * TAU
				var o := Vector3(cos(a), 0, sin(a))
				var p := o * 0.52 + Vector3(0, r.randf_range(-0.4, 1.1), 0)
				b.cyl(p, p + (o + Vector3(0, r.randf_range(-0.5, 0.6), 0)).normalized() * r.randf_range(0.1, 0.24), 0.009, 4, false, 0.001)
			b.push_at(Vector3(0, 1.4, -0.3), Basis(Vector3.RIGHT, -0.95))
			for ring in 2:                                         # two rows of feelers, the inner ones with hooks
				var n := 13 if ring == 0 else 9
				for i in n:
					var a := TAU * (i + 0.5 * ring) / n
					var o := Vector3(cos(a), 0, sin(a))
					var l := (0.44 + 0.09 * sin(i * 2.3)) * (1.0 - 0.36 * ring)
					_wet(b, 0.22)
					var flesh := Color(0.33, 0.07, 0.065) if ring == 0 else Color(0.27, 0.03, 0.03)
					Flesh.limb(b, [[o * 0.13 + Vector3(0, 0.02, 0), 0.045, 0.04], [o * (0.16 + l * 0.35) + Vector3(0, 0.12, 0), 0.052, 0.034], [o * (0.16 + l * 0.75) + Vector3(0, 0.13 + 0.05 * sin(i * 3.0), 0), 0.033, 0.022], [o * (0.16 + l) + Vector3(0, 0.06 + 0.08 * sin(i * 1.7), 0), 0.006, 0.006]], flesh, Flesh.HIDE, 0.12, float(i), 7, 3)
					if ring == 1:
						for j in 3:
							_bone(b, 1.1)
							var p := o * (0.2 + l * 0.2 * (j + 1)) + Vector3(0, 0.13, 0)
							b.cyl(p, p + Vector3(0, 0.07, 0) - o * 0.03, 0.011, 4, false, 0.001)
			b.raw(Color(0.05, 0.004, 0.004), 0.25)
			b.sphere(Vector3(0, 0.05, 0), 0.19, 14, 7, Vector3(1.0, 0.45, 1.0))
			for ring in 2:
				for i in 12 - ring * 4:
					var a := TAU * (i + 0.5 * ring) / (12 - ring * 4)
					var o := Vector3(cos(a), 0, sin(a))
					_bone(b, 1.2 - 0.2 * ring)
					b.cyl(o * (0.17 - 0.06 * ring) + Vector3(0, 0.09, 0), o * (0.07 - 0.04 * ring) + Vector3(0, 0.22 - 0.03 * ring, 0), 0.02, 5, false, 0.0015)
			b.pop()
		"claw":                                                    # a spade of a hand, down its -Y
			_wet(b, 0.4)
			Flesh.limb(b, [[Vector3(0, 0.12, 0), 0.1, 0.1], [Vector3.ZERO, 0.19, 0.19], [Vector3(0, -0.4, 0), 0.16, 0.15], [Vector3(0, -0.72, 0), 0.13, 0.11], [Vector3(0, -0.92, -0.02), 0.27, 0.13], [Vector3(0, -1.06, -0.04), 0.2, 0.08]], c, Flesh.PALE, 0.09, 4.0, 14, 4)
			for i in 5:
				var x := (i - 2) * 0.1
				b.raw(BONE * 0.55, 0.45)
				var p := Vector3(x, -0.98, -0.03)
				var m := Vector3(x * 1.3, -1.3 + 0.05 * absf(i - 2), -0.1)
				b.cyl(p, m, 0.05, 6, true, 0.04)
				b.raw(NAIL * 1.4, 0.35)
				b.cyl(m, Vector3(x * 1.45, -1.62 + 0.07 * absf(i - 2), -0.26), 0.04, 6, false, 0.004)
