extends RefCounted
## The bodies of the dead city: three looks of zombie, and the giant. Sculpted with flesh.gd like shapes.gd (one function call for
## each part; beast_model.gd moves them). Limbs hang down -Y from their joint; heads face -Z.

const Flesh := preload("res://scripts/game/flesh.gd")
const NAIL := Color(0.06, 0.05, 0.03)
const RAW := Color(0.2, 0.022, 0.018)
const BONE := Color(0.56, 0.5, 0.37)
## shirt, trousers, skin, hair ("" = bald, "long", "short")
const LOOKS := {
	"zombie": [Color(0.19, 0.2, 0.23), Color(0.1, 0.095, 0.09), Color(0.36, 0.38, 0.28), "bald"],
	"zombie2": [Color(0.33, 0.12, 0.09), Color(0.1, 0.12, 0.18), Color(0.42, 0.4, 0.33), "long"],
	"zombie3": [Color(0.3, 0.27, 0.15), Color(0.16, 0.14, 0.11), Color(0.3, 0.34, 0.27), "short"],
}
const BOIL := Color(0.62, 0.55, 0.12)


static func _a(c: Color, a: float) -> Color:
	return Color(c.r, c.g, c.b, a)


static func shape(b, kind: String, part: String, d: Dictionary) -> void:
	if kind == "giant":
		_giant(b, part, d)
	else:
		_zombie(b, kind, part, d)


static func _zombie(b, kind: String, part: String, d: Dictionary) -> void:
	var look: Array = LOOKS[kind]
	var shirt: Color = look[0]
	var jeans: Color = look[1]
	var skin: Color = look[2]
	var sd := float(LOOKS.keys().find(kind)) * 3.7 + 1.0
	var pale := Flesh.PALE
	var r0: float = d["r"][0]
	var r1: float = d["r"][1]
	b.prm = Color(0.85, 0.0, 0.0, 0.0)
	# cloth down to `to`, then skin; dirt, and dried blood
	var torn := func(cloth: Color, to: float, l: float) -> Callable: return func(k: float, _o: Vector3, v: Vector3) -> Color:
		var edge := to + 0.09 * sin(v.x * 70.0 + sd) + 0.07 * sin(v.z * 90.0 + sd * 2.0)
		var stain := smoothstep(0.35, 0.8, sin(v.y * 19.0 / l + sd) * sin(v.x * 23.0 + v.z * 17.0 + sd * 1.3))
		if k < edge:
			return _a(cloth.lerp(Color(0.12, 0.02, 0.015), stain * 0.75), 0.0)
		return _a(skin.lerp(RAW, stain * 0.9), pale)
	match part:
		"thigh":
			var l: float = d["thigh"]
			Flesh.limb(b, [[Vector3(0, 0.05, 0), r0 * 0.6, r0 * 0.7], [Vector3.ZERO, r0 * 1.02, r0 * 1.12], [Vector3(0, -l * 0.45, 0), r0 * 0.84, r0 * 0.94], [Vector3(0, -l * 0.95, 0), r0 * 0.66, r0 * 0.74], [Vector3(0, -l * 1.06, 0), r0 * 0.5, r0 * 0.5]], jeans, 0.0, 0.07, sd, 10, 3, torn.call(jeans, 1.1 if kind != "zombie3" else 0.82, l))
		"shin":
			var l: float = d["shin"]
			Flesh.limb(b, [[Vector3(0, 0.03, 0), r0 * 0.5, r0 * 0.5], [Vector3.ZERO, r0 * 0.66, r0 * 0.74], [Vector3(0, -l * 0.35, 0.01), r0 * 0.62, r0 * 0.74], [Vector3(0, -l * 0.8, 0), r0 * 0.5, r0 * 0.54], [Vector3(0, -l * 0.95, 0), r0 * 0.42, r0 * 0.46]], jeans, 0.0, 0.09, sd + 2.0, 10, 3, torn.call(jeans * 0.9, 0.6 if kind != "zombie" else 0.95, l))
			Flesh.limb(b, [[Vector3(0, -l + 0.03, 0.08), 0.03, 0.03], [Vector3(0, -l + 0.02, 0.04), 0.048, 0.045], [Vector3(0, -l + 0.01, -0.06), 0.05, 0.042], [Vector3(0, -l - 0.005, -0.15), 0.052, 0.03], [Vector3(0, -l - 0.01, -0.19), 0.03, 0.018]], Color(0.06, 0.05, 0.045), 0.0, 0.05, 1.0, 9, 2)
		"upper":
			var l: float = d["upper"]
			Flesh.limb(b, [[Vector3(0, 0.05, 0), r0 * 0.5, r0 * 0.5], [Vector3.ZERO, r0 * 0.86, r0 * 0.9], [Vector3(0, -l * 0.5, 0), r0 * 0.66, r0 * 0.72], [Vector3(0, -l, 0), r0 * 0.5, r0 * 0.52], [Vector3(0, -l * 1.05, 0), r0 * 0.3, r0 * 0.3]], shirt, 0.0, 0.08, sd + 4.0, 10, 3, torn.call(shirt, 0.62 if kind == "zombie2" else 0.95, l))
		"fore":
			var l: float = d["fore"]
			Flesh.limb(b, [[Vector3(0, 0.03, 0), r1 * 0.6, r1 * 0.6], [Vector3.ZERO, r1 * 0.95, r1], [Vector3(0, -l * 0.3, 0), r1 * 0.92, r1 * 0.86], [Vector3(0, -l * 0.8, 0), r1 * 0.55, r1 * 0.6], [Vector3(0, -l, 0), r1 * 0.6, r1 * 0.5]], skin, pale, 0.12, sd + 6.0, 10, 3, torn.call(shirt, 0.35 if kind == "zombie" else -0.2, l))
			Flesh.hand(b, Vector3(0, -l + 0.01, 0), 0.05, 0.11, 0.035, skin * 0.75, NAIL, pale, 4, sd)
		"torso":
			var t: float = d["torso"]
			var w: float = d["wide"]
			var hole := func(v: Vector3) -> float: return exp(-pow((v.y - t * 0.52) / 0.075, 2.0) - pow((v.x - 0.05) / 0.06, 2.0)) * (1.0 if v.z < 0.0 else 0.0)
			var paint := func(_k: float, _o: Vector3, v: Vector3) -> Color:
				if hole.call(v) > 0.45:                       # something's bitten a piece out: ribs
					return _a(BONE if sin(v.y * 130.0) > 0.25 else RAW, pale)
				if v.y < t * 0.12 + 0.03 * sin(v.x * 60.0 + sd):
					return _a(jeans, 0.0)
				var stain := smoothstep(0.2, 0.75, sin(v.y * 13.0 + sd) * sin(v.x * 17.0 + v.z * 11.0 + sd * 1.3) + hole.call(v))
				return _a(shirt.lerp(Color(0.13, 0.018, 0.014), stain * 0.85), 0.0)
			var push := func(_k: float, _o: Vector3, v: Vector3) -> float: return 1.0 - 0.16 * hole.call(v) + 0.03 * sin(v.y * 40.0 + v.x * 20.0)
			Flesh.limb(b, [[Vector3(0, -0.12, 0), 0.07, 0.06], [Vector3(0, -0.05, 0), 0.155, 0.115], [Vector3(0, t * 0.1, 0), 0.15, 0.11], [Vector3(0, t * 0.35, 0.01), 0.15, 0.115], [Vector3(0, t * 0.65, 0), w * 0.92, 0.128], [Vector3(0, t * 0.88, 0.01), w * 0.98, 0.11], [Vector3(0, t * 1.0, 0.015), w * 0.62, 0.08], [Vector3(0, t * 1.05, 0.01), 0.055, 0.055]], shirt, 0.0, 0.05, sd, 18, 4, paint, push)
			Flesh.limb(b, [[Vector3(0, t * 0.96, 0.01), 0.055, 0.058], [Vector3(0, t * 1.0 + 0.06, -0.01), 0.048, 0.052], [Vector3(0, t * 1.0 + 0.13, -0.02), 0.048, 0.05]], skin, pale, 0.08, sd, 9, 2)
		"head":
			_face(b, kind, skin, look[3], sd)


## A dead face: sunken eyes, no nose to speak of, and a mouth that doesn't shut.
static func _face(b, kind: String, c: Color, hair: String, sd: float) -> void:
	b.prm = Color(0.6, 0.0, 0.0, 0.0)
	var open_ := {"zombie": 0.2, "zombie2": 0.11, "zombie3": 0.15}[kind] as float
	var skull := kind == "zombie3"
	var shape := func(d: Vector3) -> float:
		var m := 1.0 - 0.16 * smoothstep(-0.1, -0.9, d.y) + 0.02 * sin(d.x * 11.0 + sd) * sin(d.y * 13.0)
		for s: float in [-1.0, 1.0]:
			m -= 0.17 * Flesh.near(d, s * 0.36, 0.06, 0.17, 0.13)
			m += 0.06 * Flesh.near(d, s * 0.36, 0.3, 0.24, 0.08) + 0.05 * Flesh.near(d, s * 0.6, -0.16, 0.18, 0.12) - 0.09 * Flesh.near(d, s * 0.5, -0.48, 0.17, 0.16)
		return m + 0.1 * Flesh.near(d, 0.0, -0.08, 0.1, 0.16) - 0.2 * Flesh.near(d, 0.0, -0.58, 0.25, open_)
	var paint := func(d: Vector3, _far: float) -> Color:
		var k := c * (0.85 + 0.2 * sin(d.x * 9.0 + d.y * 7.0 + sd))
		if skull and d.x > 0.12 + 0.08 * sin(d.y * 14.0) and d.y > -0.35:
			k = BONE.lerp(RAW, 0.5 + 0.5 * sin(d.y * 21.0 + d.x * 15.0) * 0.8)
		for s: float in [-1.0, 1.0]:
			k = k.lerp(Color(0.035, 0.02, 0.02), 0.92 * Flesh.near(d, s * 0.36, 0.06, 0.19, 0.15))
		k = k.lerp(Color(0.1, 0.012, 0.01), clampf(1.5 * Flesh.near(d, 0.0, -0.58, 0.3, open_ * 1.15), 0.0, 1.0))
		k = k.lerp(Color(0.16, 0.02, 0.015), 0.8 * smoothstep(-0.6, -0.95, d.y))
		if hair == "short" and d.y > 0.42 + 0.1 * sin(d.x * 17.0) and not skull:
			k = Color(0.05, 0.04, 0.03)
		return _a(k, Flesh.PALE)
	Flesh.sculpt(b, Vector3(0, 0.13, 0.0), Vector3(0.088, 0.128, 0.104), shape, paint, 30, 22)
	b.prm = Color(0.6, 0.0, 0.0, 0.0)
	Flesh.limb(b, [[Vector3(0, -0.13, 0.02), 0.046, 0.05], [Vector3(0, -0.03, 0.012), 0.044, 0.05], [Vector3(0, 0.07, 0.012), 0.05, 0.056]], c, Flesh.PALE, 0.08, sd, 10, 3)
	b.raw(Color(0.42, 0.43, 0.35), 0.25, 0.0, 0.02)                       # milky eyes (one's gone)
	for s: float in [-1.0, 1.0]:
		if kind == "zombie" and s > 0.0:
			continue
		b.sphere(Vector3(s * 0.034, 0.138, -0.079), 0.0135, 9, 6)
	b.raw(Color(0.5, 0.43, 0.26), 0.5)                                    # teeth
	for i in 9:
		var a := (i - 4) * 0.2
		if (i * 7 + int(sd)) % 5 == 0:
			continue
		b.cyl(Vector3(sin(a) * 0.05, 0.064 + open_ * 0.1, -0.055 - cos(a) * 0.03), Vector3(sin(a) * 0.05, 0.046 + open_ * 0.1, -0.057 - cos(a) * 0.03), 0.0055, 5, true, 0.003)
		b.cyl(Vector3(sin(a) * 0.045, 0.052 - open_ * 0.13, -0.05 - cos(a) * 0.028), Vector3(sin(a) * 0.045, 0.068 - open_ * 0.13, -0.052 - cos(a) * 0.028), 0.005, 5, true, 0.003)
	if hair == "long":
		var r := RandomNumberGenerator.new()
		r.seed = 5
		b.raw(Color(0.07, 0.05, 0.035), 0.95)
		for i in 90:
			var a := r.randf_range(-2.4, 2.4)
			var up := r.randf_range(0.25, 1.0)
			var p := Vector3(sin(a) * 0.087 * sqrt(1.0 - up * up * 0.8), 0.13 + 0.124 * up, cos(a) * 0.1 * sqrt(1.0 - up * up * 0.8))
			var l := r.randf_range(0.12, 0.3)
			Flesh.strand(b, [p, p + Vector3(p.x * 0.35, -l * 0.4, p.z * 0.35), p + Vector3(p.x * 0.4, -l, p.z * 0.25 + r.randf_range(-0.03, 0.03))], 0.007, 0.002, 3)


# ---------------------------------------------------------------- the giant
## Fat, rotten and full of boils. (d's sizes are in metres: he's over eight of them tall.)
static func _giant(b, part: String, d: Dictionary) -> void:
	var c := Color(0.4, 0.37, 0.24)
	var pale := Flesh.PALE
	var r0: float = d["r"][0]
	var r1: float = d["r"][1]
	b.prm = Color(0.45, 0.0, 0.0, 0.0)
	var rot := func(_k: float, _o: Vector3, v: Vector3) -> Color:
		var q := v * 1.7
		var n := sin(q.x * 3.1 + 1.0) * sin(q.y * 2.3 + q.z * 2.0) + 0.5 * sin(q.x * 7.0 + q.y * 9.0)
		var k := c.lerp(Color(0.24, 0.27, 0.13), smoothstep(-0.2, 0.7, n)).lerp(Color(0.33, 0.13, 0.1), smoothstep(0.55, 1.1, -n))
		return _a(k * (0.85 + 0.2 * sin(q.y * 13.0 + q.x * 5.0)), pale)
	match part:
		"thigh":
			var l: float = d["thigh"]
			Flesh.limb(b, [[Vector3(0, 0.3, 0), r0 * 0.7, r0 * 0.7], [Vector3.ZERO, r0 * 1.05, r0 * 1.1], [Vector3(0, -l * 0.4, 0), r0 * 0.98, r0 * 1.05], [Vector3(0, -l * 0.85, 0), r0 * 0.76, r0 * 0.8], [Vector3(0, -l * 1.08, 0), r0 * 0.6, r0 * 0.6]], c, pale, 0.12, 2.0, 16, 4, rot)
			_boils(b, 7, 3, func(a: float, k: float) -> Vector3: return Vector3(cos(a) * r0 * 0.95, -l * (0.1 + 0.75 * k), sin(a) * r0 * 0.98), 0.13)
		"shin":
			var l: float = d["shin"]
			Flesh.limb(b, [[Vector3(0, 0.15, 0), r0 * 0.6, r0 * 0.6], [Vector3.ZERO, r0 * 0.78, r0 * 0.84], [Vector3(0, -l * 0.4, 0.05), r0 * 0.78, r0 * 0.9], [Vector3(0, -l * 0.8, 0), r0 * 0.6, r0 * 0.66], [Vector3(0, -l, 0), r0 * 0.66, r0 * 0.7]], c, pale, 0.12, 5.0, 16, 4, rot)
			Flesh.limb(b, [[Vector3(0, -l + 0.2, 0.55), 0.25, 0.25], [Vector3(0, -l + 0.18, 0.25), 0.44, 0.36], [Vector3(0, -l + 0.12, -0.4), 0.5, 0.34], [Vector3(0, -l + 0.02, -0.95), 0.56, 0.22], [Vector3(0, -l, -1.15), 0.44, 0.13]], c * 0.7, pale, 0.12, 1.0, 14, 3, rot)
			for i in 5:
				var x := (i - 2) * 0.22
				Flesh.limb(b, [[Vector3(x, -l + 0.04, -1.0), 0.11, 0.1], [Vector3(x * 1.1, -l + 0.02, -1.25), 0.1, 0.09], [Vector3(x * 1.12, -l, -1.36), 0.05, 0.04]], c * 0.65, pale, 0.1, i, 8, 2)
				b.raw(NAIL, 0.4)
				b.sphere(Vector3(x * 1.12, -l + 0.06, -1.33), 0.07, 7, 4, Vector3(1.0, 0.5, 1.2))
				b.prm = Color(0.45, 0.0, 0.0, 0.0)
		"upper":
			var l: float = d["upper"]
			Flesh.limb(b, [[Vector3(0, 0.3, 0), r0 * 0.5, r0 * 0.5], [Vector3.ZERO, r0 * 0.92, r0 * 0.95], [Vector3(0, -l * 0.45, 0), r0 * 0.78, r0 * 0.84], [Vector3(0, -l, 0), r0 * 0.6, r0 * 0.64], [Vector3(0, -l * 1.08, 0), r0 * 0.4, r0 * 0.4]], c, pale, 0.13, 3.0, 16, 4, rot)
			_boils(b, 6, 9, func(a: float, k: float) -> Vector3: return Vector3(cos(a) * r0 * 0.82, -l * k * 0.8, sin(a) * r0 * 0.86), 0.12)
		"fore":
			var l: float = d["fore"]
			Flesh.limb(b, [[Vector3(0, 0.15, 0), r1 * 0.7, r1 * 0.7], [Vector3.ZERO, r1, r1 * 1.05], [Vector3(0, -l * 0.35, 0), r1 * 1.06, r1], [Vector3(0, -l * 0.8, 0), r1 * 0.72, r1 * 0.74], [Vector3(0, -l, 0), r1 * 0.76, r1 * 0.6]], c, pale, 0.13, 7.0, 16, 4, rot)
			Flesh.hand(b, Vector3(0, -l + 0.05, 0), 0.52, 1.0, 0.32, c * 0.75, NAIL, pale, 4, 3.0)
			_boils(b, 4, 21, func(a: float, k: float) -> Vector3: return Vector3(cos(a) * r1, -l * (0.1 + 0.6 * k), sin(a) * r1), 0.11)
		"torso":
			var t: float = d["torso"]
			var w: float = d["wide"]
			var slit := func(v: Vector3) -> float: return exp(-pow((v.x - 0.35 - 0.12 * v.y) / 0.13, 2.0)) * smoothstep(0.05, 0.35, v.y / t) * smoothstep(0.62, 0.45, v.y / t) * (1.0 if v.z < 0.0 else 0.0)
			var paint := func(k: float, o: Vector3, v: Vector3) -> Color:
				var g := slit.call(v) as float
				return (rot.call(k, o, v) as Color) if g < 0.3 else _a(RAW * (1.0 + 0.5 * sin(v.y * 9.0)), pale)
			var push := func(_k: float, _o: Vector3, v: Vector3) -> float: return 1.0 - 0.1 * slit.call(v) + 0.025 * sin(v.y * 5.0) * smoothstep(0.7, 0.2, v.y / t)
			Flesh.limb(b, [[Vector3(0, -0.6, 0), 0.6, 0.5], [Vector3(0, -0.35, 0), 1.35, 1.1], [Vector3(0, t * 0.1, -0.3), 1.72, 1.72], [Vector3(0, t * 0.32, -0.36), 1.85, 1.95], [Vector3(0, t * 0.55, -0.16), 1.72, 1.55], [Vector3(0, t * 0.78, 0.05), w * 1.0, 1.15], [Vector3(0, t * 0.96, 0.15), w * 0.82, 0.9], [Vector3(0, t * 1.08, 0.05), 0.7, 0.66]], c, pale, 0.07, 4.0, 26, 6, paint, push)
			_boils(b, 26, 31, func(a: float, k: float) -> Vector3:
				var y := t * (0.05 + 0.85 * k)
				var bulge := 1.0 - pow(absf(k - 0.32) * 1.1, 2.0)
				return Vector3(cos(a) * 1.78 * bulge, y, sin(a) * (1.9 if sin(a) < 0.0 else 1.35) * bulge - 0.2), 0.24)
			for i in 7:                                                    # what's hanging out of him
				b.raw(Color(0.3, 0.06, 0.05), 0.3)
				var x := 0.2 + 0.09 * i
				Flesh.strand(b, [Vector3(x, t * 0.3, -2.05), Vector3(x + 0.1 * sin(i * 2.0), t * 0.16, -2.25), Vector3(x + 0.18 * sin(i * 3.1), t * (0.05 - 0.06 * (i % 3)), -2.15)], 0.085, 0.05, 7)
			b.raw(Color(0.12, 0.1, 0.08), 0.95)                              # rags round his middle
			for i in 30:
				var a := TAU * i / 30.0
				var p := Vector3(cos(a) * 1.62, -0.1, sin(a) * (1.75 if sin(a) < 0.0 else 1.35) - 0.2)
				Flesh.strand(b, [p, p + Vector3(cos(a) * 0.1, -0.5, sin(a) * 0.1), p + Vector3(cos(a) * 0.05, -0.8 - 0.3 * fmod(i * 0.37, 1.0), sin(a) * 0.05)], 0.17, 0.05, 4)
		"head":
			_giant_head(b, c)


## Boils: yellow, shiny and full. Shoot them. at: Callable(angle, how far along) -> where.
static func _boils(b, n: int, sd: int, at: Callable, size: float) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = sd
	for i in n:
		var p: Vector3 = at.call(r.randf() * TAU, r.randf())
		var s := size * r.randf_range(0.5, 1.25)
		b.raw(Color(0.34, 0.13, 0.08), 0.35)
		b.sphere(p, s * 1.15, 11, 7, Vector3(1.0, 0.95, 1.0))
		b.raw(BOIL * r.randf_range(0.8, 1.2), 0.12, 0.0, 0.05)
		b.sphere(p * 1.0 + Vector3(p.x, 0, p.z).normalized() * s * 0.45, s * 0.85, 11, 7)


static func _giant_head(b, c: Color) -> void:
	b.prm = Color(0.42, 0.0, 0.0, 0.0)
	var shape := func(d: Vector3) -> float:
		var m := 1.0 + 0.2 * smoothstep(0.0, -0.75, d.y) + 0.04 * sin(d.x * 7.0) * sin(d.y * 9.0 + 1.0)
		for s: float in [-1.0, 1.0]:
			m += -0.2 * Flesh.near(d, s * 0.36, 0.2, 0.15, 0.11) + 0.09 * Flesh.near(d, s * 0.36, 0.4, 0.25, 0.09) + 0.12 * Flesh.near(d, s * 0.66, -0.25, 0.24, 0.2)
		return m + 0.09 * Flesh.near(d, 0.0, 0.02, 0.14, 0.12) - 0.36 * Flesh.near(d, 0.0, -0.45, 0.42, 0.22)
	var paint := func(d: Vector3, _far: float) -> Color:
		var k := c.lerp(Color(0.24, 0.27, 0.13), 0.5 + 0.5 * sin(d.x * 6.0 + d.y * 8.0)) * (0.9 + 0.15 * sin(d.y * 19.0))
		for s: float in [-1.0, 1.0]:
			k = k.lerp(Color(0.05, 0.02, 0.015), 0.9 * Flesh.near(d, s * 0.36, 0.2, 0.18, 0.13))
		return _a(k.lerp(Color(0.11, 0.012, 0.01), clampf(1.6 * Flesh.near(d, 0.0, -0.45, 0.44, 0.23), 0.0, 1.0)), Flesh.PALE)
	Flesh.sculpt(b, Vector3(0, 0.62, -0.18), Vector3(0.68, 0.72, 0.72), shape, paint, 40, 30)
	b.raw(Color(0.75, 0.7, 0.35), 0.2, 0.0, 0.5)
	for s: float in [-1.0, 1.0]:
		b.sphere(Vector3(s * 0.25, 0.78, -0.72), 0.085 if s < 0.0 else 0.13, 12, 8)
	b.raw(Color(0.02, 0.01, 0.01), 0.2)
	for s: float in [-1.0, 1.0]:
		b.sphere(Vector3(s * 0.25, 0.78, -0.8 if s < 0.0 else -0.84), 0.03, 8, 5)
	b.raw(Color(0.5, 0.42, 0.2), 0.45)
	for i in 15:                                                            # teeth like old gravestones
		var a := (i - 7) * 0.155
		var l := 0.17 + 0.09 * absf(sin(i * 2.7))
		if i % 4 == 2:
			continue
		var p := Vector3(sin(a) * 0.46, 0.45, -0.34 - cos(a) * 0.4)
		b.push_at(p, Basis(Vector3.UP, -a) * Basis(Vector3.BACK, 0.2 * sin(i * 5.0)))
		b.bbox(Vector3(0, -l * 0.4, 0), Vector3(0.075, l, 0.05), 0.015)
		b.pop()
		p.y = 0.1
		b.push_at(p, Basis(Vector3.UP, -a) * Basis(Vector3.BACK, 0.24 * sin(i * 3.0)))
		b.bbox(Vector3(0, l * 0.35, 0), Vector3(0.08, l * 0.9, 0.05), 0.015)
		b.pop()
	b.raw(Color(0.42, 0.4, 0.1), 0.15)                                      # and he dribbles
	for i in 5:
		var x := -0.3 + i * 0.15
		Flesh.strand(b, [Vector3(x, 0.14, -0.78), Vector3(x + 0.02, -0.1, -0.86), Vector3(x, -0.3 - 0.12 * (i % 3), -0.84)], 0.03, 0.008, 6)
	_boils(b, 9, 77, func(a: float, k: float) -> Vector3: return Vector3(cos(a) * 0.62 * sqrt(1.0 - k * k * 0.7), 0.6 + 0.6 * k, sin(absf(a)) * 0.6 * sqrt(1.0 - k * k * 0.7) - 0.12), 0.13)
