extends RefCounted
## The bodies of what lives in the caves: one function for each part (deep_model.gd moves them). Limbs hang down -Y from their
## joint; heads face -Z. Sculpted with flesh.gd, like shapes.gd and rotten.gd.

const Flesh := preload("res://scripts/game/flesh.gd")
const Look := preload("res://scripts/game/cave_look.gd")
const PALE := Color(0.62, 0.57, 0.55)
const RAW := Color(0.24, 0.035, 0.035)
const TOOTH := Color(0.66, 0.6, 0.46)
const ROCK := Color(0.2, 0.185, 0.17)
const IRON := Color(0.24, 0.2, 0.17)
const YELLOW := Color(0.5, 0.33, 0.06)
const ROOT := Color(0.15, 0.09, 0.05)


static func _a(c: Color, a: float) -> Color:
	return Color(c.r, c.g, c.b, a)


# ---------------------------------------------------------------- the ceiling crawler
static func hanger(b, part: String) -> void:
	b.prm = Color(0.42, 0.0, 0.0, 0.0)
	match part:
		"body":                                      # (long, along -Z; its back is up against the roof)
			var ribs := func(k: float, o: Vector3, _v: Vector3) -> float: return 1.0 + 0.07 * sin(k * 60.0) * smoothstep(0.15, 0.3, k) * (1.0 - smoothstep(0.55, 0.7, k)) * (1.0 - 0.6 * absf(o.y)) + 0.16 * exp(-pow(o.x / 0.25, 2.0)) * maxf(0.0, o.y) * (0.6 + 0.4 * sin(k * 42.0))
			var paint := func(k: float, o: Vector3, v: Vector3) -> Color:
				var c := PALE.lerp(Color(0.4, 0.28, 0.3), 0.5 + 0.5 * sin(v.z * 9.0 + v.x * 13.0))
				c = c.lerp(Color(0.2, 0.13, 0.14), 0.7 * maxf(0.0, o.y))
				return _a(c.lerp(RAW, 0.35 * smoothstep(0.8, 1.0, k)), Flesh.PALE)
			Flesh.limb(b, [[Vector3(0, 0.02, 0.86), 0.02, 0.02], [Vector3(0, 0.03, 0.72), 0.13, 0.1], [Vector3(0, 0.0, 0.42), 0.2, 0.16], [Vector3(0, 0.02, 0.12), 0.15, 0.12], [Vector3(0, 0.0, -0.2), 0.22, 0.18], [Vector3(0, 0.0, -0.5), 0.24, 0.17], [Vector3(0, -0.04, -0.66), 0.12, 0.11], [Vector3(0, -0.06, -0.7), 0.06, 0.06]], PALE, Flesh.PALE, 0.07, 3.0, 18, 5, paint, ribs)
		"up", "low":
			var l := 0.74 if part == "up" else 0.86
			var r := 0.058 if part == "up" else 0.042
			Flesh.limb(b, [[Vector3(0, 0.05, 0), r * 0.7, r * 0.7], [Vector3.ZERO, r * 1.25, r * 1.2], [Vector3(0, -l * 0.3, 0.01), r * 0.95, r], [Vector3(0, -l * 0.7, 0), r * 0.6, r * 0.66], [Vector3(0, -l, 0), r * 0.85, r * 0.8], [Vector3(0, -l - 0.03, 0), r * 0.4, r * 0.4]], PALE * 0.92, Flesh.PALE, 0.13, 2.0, 9, 4)
			if part == "low":
				Flesh.hand(b, Vector3(0, -l + 0.02, 0), 0.055, 0.2, 0.06, PALE * 0.8, Color(0.05, 0.04, 0.04), Flesh.PALE, 4, 2.0)
		"neck":
			Flesh.limb(b, [[Vector3(0, 0.04, 0), 0.06, 0.06], [Vector3.ZERO, 0.075, 0.075], [Vector3(0, -0.24, 0.02), 0.052, 0.056], [Vector3(0, -0.5, 0), 0.06, 0.06], [Vector3(0, -0.54, 0), 0.03, 0.03]], PALE * 0.9, Flesh.PALE, 0.16, 5.0, 10, 4)
		"head":                                      # no eyes at all: only skin where they were, and a mouth that goes round to its ears
			var shape := func(d: Vector3) -> float:
				var m := 1.0 + 0.1 * smoothstep(0.1, 0.9, d.y) - 0.1 * smoothstep(-0.4, -1.0, d.y)
				for s: float in [-1.0, 1.0]:
					m -= 0.12 * Flesh.near(d, s * 0.4, 0.22, 0.22, 0.12)
					m += 0.05 * Flesh.near(d, s * 0.45, 0.42, 0.26, 0.08)
				return m - 0.3 * Flesh.near(d, 0.0, -0.4, 0.75, 0.2) - 0.05 * Flesh.near(d, 0.0, 0.02, 0.06, 0.12)
			var paint := func(d: Vector3, _far: float) -> Color:
				var c := PALE * (0.95 + 0.1 * sin(d.x * 14.0 + d.y * 9.0))
				for s: float in [-1.0, 1.0]:
					c = c.lerp(Color(0.4, 0.24, 0.26), 0.8 * Flesh.near(d, s * 0.4, 0.22, 0.24, 0.13))
				c = c.lerp(Color(0.09, 0.008, 0.01), clampf(1.6 * Flesh.near(d, 0.0, -0.4, 0.78, 0.2), 0.0, 1.0))
				return _a(c, Flesh.PALE)
			Flesh.sculpt(b, Vector3(0, -0.06, -0.02), Vector3(0.125, 0.155, 0.15), shape, paint, 34, 24)
			b.raw(TOOTH, 0.35)
			for i in 15:                             # long thin teeth, not quite in rows
				var a := lerpf(-1.05, 1.05, i / 14.0)
				var o := Vector3(sin(a) * 0.104, 0.0, -cos(a) * 0.125 - 0.012)
				b.cyl(o + Vector3(0, -0.075, 0), o * 0.95 + Vector3(0, -0.13 - 0.02 * sin(i * 5.0), 0), 0.006, 5, false, 0.001)
				b.cyl(o * 0.98 + Vector3(0, -0.165, 0), o * 0.94 + Vector3(0, -0.115 + 0.016 * sin(i * 3.7), 0), 0.006, 5, false, 0.001)


# ---------------------------------------------------------------- the lost miner
static func miner(b, part: String, d: Dictionary) -> void:
	var r0: float = d["r"][0]
	var r1: float = d["r"][1]
	var cloth := Color(0.06, 0.07, 0.095)
	var strap := Color(0.16, 0.1, 0.05)
	b.prm = Color(0.95, 0.0, 0.0, 0.0)
	var dusty := func(c: Color) -> Callable: return func(_k: float, _o: Vector3, v: Vector3) -> Color: return _a(c.lerp(Color(0.13, 0.115, 0.1), clampf(0.25 + 0.5 * sin(v.y * 17.0 + v.x * 23.0) * sin(v.z * 19.0 + 1.0), 0.0, 0.8)), 0.0)
	match part:
		"thigh":
			var l: float = d["thigh"]
			Flesh.limb(b, [[Vector3(0, 0.05, 0), r0 * 0.7, r0 * 0.7], [Vector3.ZERO, r0 * 1.15, r0 * 1.25], [Vector3(0, -l * 0.5, 0), r0 * 1.0, r0 * 1.08], [Vector3(0, -l, 0), r0 * 0.85, r0 * 0.92], [Vector3(0, -l * 1.06, 0), r0 * 0.5, r0 * 0.5]], cloth, 0.0, 0.1, 2.0, 12, 3, dusty.call(cloth))
		"shin":
			var l: float = d["shin"]
			Flesh.limb(b, [[Vector3(0, 0.03, 0), r0 * 0.5, r0 * 0.5], [Vector3.ZERO, r0 * 0.85, r0 * 0.92], [Vector3(0, -l * 0.5, 0), r0 * 0.86, r0 * 0.9], [Vector3(0, -l * 0.72, 0), r0 * 0.9, r0 * 0.95], [Vector3(0, -l * 0.75, 0), r0 * 0.6, r0 * 0.6]], cloth, 0.0, 0.1, 4.0, 12, 3, dusty.call(cloth))
			b.prm = Color(0.6, 0.0, 0.0, 0.0)
			Flesh.limb(b, [[Vector3(0, -l * 0.66, 0), 0.05, 0.055], [Vector3(0, -l * 0.7, 0), 0.066, 0.072], [Vector3(0, -l + 0.03, 0.02), 0.062, 0.072]], strap * 0.7, 0.0, 0.04, 1.0, 11, 2)
			Flesh.limb(b, [[Vector3(0, -l + 0.03, 0.1), 0.03, 0.03], [Vector3(0, -l + 0.02, 0.06), 0.058, 0.05], [Vector3(0, -l + 0.015, -0.07), 0.062, 0.048], [Vector3(0, -l, -0.17), 0.065, 0.04], [Vector3(0, -l - 0.005, -0.23), 0.04, 0.024]], strap * 0.7, 0.0, 0.03, 3.0, 11, 3)
		"upper":
			var l: float = d["upper"]
			Flesh.limb(b, [[Vector3(0, 0.05, 0), r0 * 0.6, r0 * 0.6], [Vector3.ZERO, r0 * 1.02, r0 * 1.05], [Vector3(0, -l * 0.5, 0), r0 * 0.8, r0 * 0.86], [Vector3(0, -l, 0), r0 * 0.66, r0 * 0.7], [Vector3(0, -l * 1.05, 0), r0 * 0.3, r0 * 0.3]], cloth, 0.0, 0.1, 5.0, 11, 3, dusty.call(Color(0.17, 0.13, 0.095)))
		"fore":
			var l: float = d["fore"]
			Flesh.limb(b, [[Vector3(0, 0.03, 0), r1 * 0.8, r1 * 0.8], [Vector3.ZERO, r1 * 1.25, r1 * 1.3], [Vector3(0, -l * 0.5, 0), r1 * 1.15, r1 * 1.15], [Vector3(0, -l * 0.62, 0), r1 * 1.22, r1 * 1.2], [Vector3(0, -l * 0.64, 0), r1 * 0.7, r1 * 0.7]], cloth, 0.0, 0.1, 6.0, 11, 3, dusty.call(Color(0.17, 0.13, 0.095)))
			Flesh.limb(b, [[Vector3(0, -l * 0.6, 0), r1 * 0.6, r1 * 0.6], [Vector3(0, -l * 0.95, 0), r1 * 0.5, r1 * 0.46]], Color(0.12, 0.115, 0.11), Flesh.PALE, 0.15, 2.0, 9, 2)          # black with coal
			Flesh.hand(b, Vector3(0, -l + 0.02, 0), 0.052, 0.12, 0.02, Color(0.13, 0.12, 0.115), Color(0.03, 0.03, 0.03), Flesh.PALE, 4, 1.0)
		"torso":
			var t: float = d["torso"]
			var w: float = d["wide"]
			var paint := func(_k: float, _o: Vector3, v: Vector3) -> Color:
				var c := cloth if v.y < t * 0.62 and absf(v.x) < 0.13 + 0.1 * smoothstep(t * 0.4, 0.0, v.y) or v.y < t * 0.3 else Color(0.17, 0.13, 0.095)
				return _a(c.lerp(Color(0.12, 0.105, 0.09), clampf(0.2 + 0.5 * sin(v.y * 21.0 + v.x * 13.0), 0.0, 0.7)), 0.0)
			Flesh.limb(b, [[Vector3(0, -0.14, 0), 0.09, 0.08], [Vector3(0, -0.07, 0), 0.175, 0.14], [Vector3(0, t * 0.2, 0), 0.165, 0.13], [Vector3(0, t * 0.6, 0.0), w * 1.02, 0.15], [Vector3(0, t * 0.88, 0.01), w * 1.08, 0.135], [Vector3(0, t * 1.02, 0.01), w * 0.6, 0.1], [Vector3(0, t * 1.06, 0.0), 0.06, 0.06]], cloth, 0.0, 0.05, 3.0, 20, 4, paint)
			b.raw(strap, 0.7)                                      # braces, a belt, and a lamp battery on it
			for s: float in [-1.0, 1.0]:
				Flesh.strand(b, [Vector3(s * 0.11, t * 0.98, 0.08), Vector3(s * 0.115, t * 1.02, -0.02), Vector3(s * 0.11, t * 0.8, -0.14), Vector3(s * 0.1, t * 0.55, -0.155)], 0.02, 0.02, 5)
			b.raw(Color(0.1, 0.1, 0.1), 0.5, 0.3)
			b.bbox(Vector3(0.16, -0.02, 0.1), Vector3(0.12, 0.17, 0.09), 0.015)
			b.raw(Color(0.04, 0.04, 0.04), 0.6)
			Flesh.strand(b, [Vector3(0.16, 0.06, 0.12), Vector3(0.12, t * 0.6, 0.18), Vector3(0.06, t * 1.05, 0.13), Vector3(0.03, t * 1.0 + 0.2, 0.12)], 0.011, 0.011, 5)
		"head":                                      # the helmet, and a lamp burning where there should be a face
			var shape := func(p: Vector3) -> float: return 1.0 - 0.42 * smoothstep(0.35, 0.9, -p.z) * smoothstep(-0.95, -0.6, -absf(p.y)) - 0.12 * smoothstep(-0.2, -1.0, p.y)
			var paint := func(p: Vector3, _far: float) -> Color:
				var deep := smoothstep(0.1, 0.6, -p.z)
				return _a(Color(0.17, 0.155, 0.145).lerp(Color(0.012, 0.01, 0.01), deep), Flesh.PALE)
			Flesh.sculpt(b, Vector3(0, 0.12, 0.0), Vector3(0.1, 0.135, 0.115), shape, paint, 28, 20)
			Flesh.limb(b, [[Vector3(0, -0.12, 0.02), 0.05, 0.05], [Vector3(0, 0.02, 0.015), 0.048, 0.052]], Color(0.13, 0.12, 0.115), Flesh.PALE, 0.1, 3.0, 10, 2)
			b.prm = Color(0.42, 0.35, 0.0, 0.0)                    # a dented tin helmet
			Flesh.limb(b, [[Vector3(0, 0.32, 0.01), 0.004, 0.004], [Vector3(0, 0.315, 0.01), 0.05, 0.056], [Vector3(0, 0.27, 0.01), 0.108, 0.122], [Vector3(0, 0.205, 0.005), 0.13, 0.148], [Vector3(0, 0.19, 0.0), 0.165, 0.19], [Vector3(0, 0.183, 0.0), 0.165, 0.19], [Vector3(0, 0.186, 0.0), 0.1, 0.11]], YELLOW * 0.75, 0.0, 0.05, 7.0, 22, 3)
			b.raw(Color(0.3, 0.2, 0.09), 0.3, 0.9)                 # the lamp: a brass ring, and wires that go into what's left of him
			b.cyl(Vector3(0, 0.1, -0.03), Vector3(0, 0.1, -0.125), 0.066, 16, false, 0.082)
			b.raw(Color(1.0, 0.75, 0.35), 0.3, 0.0, 1.0)
			b.cyl(Vector3(0, 0.1, -0.1), Vector3(0, 0.1, -0.122), 0.068, 16, false, 0.066)
			b.raw(Color(0.05, 0.03, 0.03), 0.5)
			for i in 7:
				var a := TAU * i / 7.0
				Flesh.strand(b, [Vector3(cos(a) * 0.07, 0.1 + sin(a) * 0.07, -0.075), Vector3(cos(a) * 0.105, 0.1 + sin(a) * 0.115, -0.04), Vector3(cos(a) * 0.09, 0.1 + sin(a) * 0.12, 0.03)], 0.007, 0.004, 5)
		"pick":
			pickaxe(b)


## A pickaxe, held at the origin, its head up along +Y, the long point to -Z.
static func pickaxe(b, metal := Color(0.3, 0.29, 0.28)) -> void:
	b.raw(Color(0.3, 0.2, 0.11), 0.75)
	b.cyl(Vector3(0, -0.22, 0), Vector3(0, 0.62, 0), 0.02, 8, false, 0.024)
	b.raw(metal, 0.35, 0.85)
	b.bbox(Vector3(0, 0.62, 0), Vector3(0.06, 0.08, 0.1), 0.012)
	var last := Vector3(0, 0.63, -0.03)
	for i in 5:
		var k := (i + 1) / 5.0
		var p := Vector3(0, 0.63 - 0.1 * k * k, -0.03 - 0.36 * k)
		b.cyl(last, p, 0.026 * (1.0 - 0.85 * (k - 0.2)), 6, false, 0.026 * (1.0 - 0.85 * k))
		last = p
	last = Vector3(0, 0.63, 0.03)
	for i in 4:
		var k := (i + 1) / 4.0
		var p := Vector3(0, 0.63 - 0.07 * k * k, 0.03 + 0.25 * k)
		b.push_at((last + p) * 0.5, Basis(Vector3.RIGHT, 0.12 + 0.25 * k))
		b.box(Vector3.ZERO, Vector3(0.03 + 0.055 * k, 0.034 * (1.0 - 0.6 * k), last.distance_to(p) + 0.01))
		b.pop()
		last = p


# ---------------------------------------------------------------- the stone man: boulders that hold on to each other
static func stone(b, at: Vector3, s: Vector3, sd: float, gold := 0.0) -> void:
	b.prm = Color(0.9, 0.1, 0.0, 0.0)
	Flesh.sculpt(b, at, s, func(d: Vector3) -> float: return 1.0 + 0.17 * sin(d.x * 4.3 + sd) * sin(d.y * 3.9 + sd * 2.0) + 0.1 * sin(d.z * 7.1 + d.x * 5.0 + sd) + 0.04 * sin(d.y * 15.0 + sd),
		func(d: Vector3, _far: float) -> Color:
			var v := absf(sin(d.x * 5.0 + sin(d.y * 6.0 + sd) * 1.2) + sin(d.z * 5.6 + sd)) * 0.6
			var k := smoothstep(0.075, 0.03, v) * smoothstep(0.2, 0.6, sin(d.x * 2.3 + d.z * 3.1 + sd * 1.7)) * gold
			var c := ROCK * (0.8 + 0.45 * sin(d.x * 9.0 + d.y * 7.0 + sd))
			return _a(c.lerp(Look.METAL["gold"], k), 0.8 if k < 0.4 else 0.0), 16, 12)


static func stoneman(b, part: String, d: Dictionary) -> void:
	match part:
		"thigh":
			stone(b, Vector3(0, -0.2, 0), Vector3(0.25, 0.32, 0.26), 1.0)
		"shin":
			stone(b, Vector3(0, -0.18, 0), Vector3(0.21, 0.28, 0.22), 2.0, 0.6)
			stone(b, Vector3(0, -0.42, -0.08), Vector3(0.24, 0.15, 0.33), 3.0)
		"upper":
			stone(b, Vector3(0, 0.0, 0), Vector3(0.3, 0.26, 0.28), 4.0, 0.8)
			stone(b, Vector3(0, -0.36, 0), Vector3(0.17, 0.28, 0.18), 5.0)
		"fore":
			stone(b, Vector3(0, -0.2, 0), Vector3(0.21, 0.3, 0.22), 6.0, 0.5)
			stone(b, Vector3(0, -0.62, 0), Vector3(0.3, 0.29, 0.31), 7.0, 1.0)
		"torso":
			stone(b, Vector3(0, 0.02, 0.0), Vector3(0.36, 0.26, 0.3), 8.0)
			stone(b, Vector3(0, 0.46, -0.02), Vector3(0.62, 0.5, 0.46), 9.0, 1.0)
			stone(b, Vector3(-0.28, 0.72, 0.12), Vector3(0.34, 0.3, 0.34), 10.0)
			stone(b, Vector3(0.3, 0.68, 0.12), Vector3(0.36, 0.32, 0.36), 11.0, 0.7)
			b.raw(Color(1.0, 0.36, 0.08), 0.6, 0.0, 0.6)           # it glows in the cracks, where the stones meet
			for i in 9:
				var a := TAU * i / 9.0
				b.sphere(Vector3(cos(a) * 0.36, 0.2 + 0.05 * sin(i * 3.0), sin(a) * 0.29), 0.05, 6, 4, Vector3(1.3, 0.4, 1.3))
		"head":
			stone(b, Vector3(0, 0.12, -0.05), Vector3(0.25, 0.22, 0.24), 12.0, 0.5)
			stone(b, Vector3(0, -0.02, -0.12), Vector3(0.21, 0.11, 0.19), 13.0)
			b.raw(Color(1.0, 0.42, 0.1), 0.6, 0.0, 0.9)
			for s: float in [-1.0, 1.0]:
				b.sphere(Vector3(s * 0.095, 0.13, -0.262), 0.032, 8, 5, Vector3(1.3, 0.55, 0.6))


# ---------------------------------------------------------------- bats
static func bat(b, part: String) -> void:
	b.prm = Color(0.95, 0.0, 0.0, 0.0)
	if part == "body":
		Flesh.limb(b, [[Vector3(0, 0, 0.11), 0.005, 0.005], [Vector3(0, 0, 0.06), 0.035, 0.03], [Vector3(0, 0, -0.03), 0.045, 0.04], [Vector3(0, 0.01, -0.09), 0.036, 0.034], [Vector3(0, 0.012, -0.13), 0.012, 0.012]], Color(0.07, 0.05, 0.045), 0.0, 0.1, 1.0, 8, 2)
		b.raw(Color(0.09, 0.06, 0.055), 0.9)
		for s: float in [-1.0, 1.0]:
			b.cyl(Vector3(s * 0.02, 0.03, -0.09), Vector3(s * 0.035, 0.085, -0.085), 0.017, 5, false, 0.002)
		b.raw(Color(1.0, 0.3, 0.12), 0.4, 0.0, 0.7)
		for s: float in [-1.0, 1.0]:
			b.sphere(Vector3(s * 0.016, 0.02, -0.12), 0.006, 5, 3)
	else:                                            # a wing (to +X), folded or flapping round the shoulder
		b.raw(Color(0.085, 0.055, 0.05), 0.85)
		var tips := [Vector3(0.05, 0, -0.07), Vector3(0.2, 0, -0.1), Vector3(0.4, 0, -0.03), Vector3(0.32, 0, 0.06), Vector3(0.21, 0, 0.055), Vector3(0.16, 0, 0.12), Vector3(0.09, 0, 0.08), Vector3(0.03, 0, 0.1)]
		for i in tips.size() - 1:
			b.tri(Vector3(0.02, 0, 0), tips[i], tips[i + 1], Vector3.UP)
			b.tri(Vector3(0.02, 0, 0), tips[i], tips[i + 1], Vector3.DOWN)
		b.cyl(Vector3(0.02, 0, -0.03), Vector3(0.2, 0, -0.1), 0.007, 4)
		b.cyl(Vector3(0.2, 0, -0.1), Vector3(0.4, 0, -0.03), 0.006, 4, false, 0.002)


# ---------------------------------------------------------------- what swims in the lake
static func lurker(b, part: String) -> void:
	b.prm = Color(0.14, 0.0, 0.0, 0.0)
	var skin := Color(0.13, 0.15, 0.16)
	match part:
		"seg":                                       # one piece of its body: they overlap
			var paint := func(_k: float, o: Vector3, _v: Vector3) -> Color: return _a(skin.lerp(Color(0.42, 0.4, 0.36), smoothstep(0.1, -0.8, o.y)), Flesh.PALE)
			Flesh.limb(b, [[Vector3(0, 0, -0.62), 0.12, 0.12], [Vector3(0, 0, -0.45), 0.4, 0.44], [Vector3(0, 0, 0), 0.46, 0.5], [Vector3(0, 0, 0.5), 0.42, 0.46], [Vector3(0, 0, 0.75), 0.12, 0.12]], skin, Flesh.PALE, 0.05, 2.0, 14, 3, paint)
			b.raw(Color(0.1, 0.11, 0.12), 0.4)
			b.tri(Vector3(0, 0.42, -0.35), Vector3(0, 0.86, 0.2), Vector3(0, 0.42, 0.45), Vector3.RIGHT)
			b.tri(Vector3(0, 0.42, -0.35), Vector3(0, 0.86, 0.2), Vector3(0, 0.42, 0.45), Vector3.LEFT)
			b.raw(Color(0.2, 0.9, 1.0), 0.4, 0.0, 0.8)          # lights along its sides
			for s: float in [-1.0, 1.0]:
				b.sphere(Vector3(s * 0.43, 0.08, 0.0), 0.045, 7, 5, Vector3(0.5, 1, 1.6))
		"head":
			var shape := func(d: Vector3) -> float: return 1.0 + 0.3 * smoothstep(0.3, 1.0, -d.z) * (1.0 - absf(d.y)) - 0.2 * Flesh.near(d, 0.0, -0.12, 1.2, 0.12)
			var paint := func(d: Vector3, _far: float) -> Color:
				return _a(skin.lerp(Color(0.45, 0.42, 0.38), smoothstep(0.0, -0.8, d.y)).lerp(Color(0.15, 0.02, 0.025), clampf(1.5 * Flesh.near(d, 0.0, -0.12, 1.3, 0.12), 0.0, 1.0)), Flesh.PALE)
			Flesh.sculpt(b, Vector3(0, 0.1, -0.3), Vector3(0.62, 0.42, 0.95), shape, paint, 30, 20)
			b.raw(Color(0.75, 0.78, 0.7), 0.15, 0.0, 0.12)       # eyes that have never seen anything
			for s: float in [-1.0, 1.0]:
				b.sphere(Vector3(s * 0.43, 0.3, -0.72), 0.085, 10, 7)
			b.raw(TOOTH, 0.3)
			for i in 17:
				var a := lerpf(-1.3, 1.3, i / 16.0)
				var o := Vector3(sin(a) * 0.6, 0.0, -0.3 - cos(a) * 1.12)
				b.cyl(o + Vector3(0, 0.1, 0), o * Vector3(0.97, 1, 0.98) + Vector3(0, -0.17 - 0.07 * sin(i * 4.0), 0), 0.028, 5, false, 0.003)
		"jaw":                                       # (hinged at the back)
			var paint := func(d: Vector3, _far: float) -> Color: return _a(Color(0.4, 0.38, 0.34).lerp(Color(0.16, 0.02, 0.025), smoothstep(0.2, 0.7, d.y)), Flesh.PALE)
			Flesh.sculpt(b, Vector3(0, -0.12, -0.72), Vector3(0.54, 0.2, 0.78), func(d: Vector3) -> float: return 1.0 - 0.35 * smoothstep(0.1, 0.9, d.y), paint, 24, 14)
			b.raw(TOOTH, 0.3)
			for i in 15:
				var a := lerpf(-1.25, 1.25, i / 14.0)
				var o := Vector3(sin(a) * 0.5, -0.06, -0.66 - cos(a) * 0.76)
				b.cyl(o, o * Vector3(0.95, 1, 0.98) + Vector3(0, 0.2 + 0.09 * sin(i * 3.0), 0), 0.026, 5, false, 0.003)
		"tail":
			Flesh.limb(b, [[Vector3(0, 0, -0.6), 0.12, 0.12], [Vector3(0, 0, -0.3), 0.36, 0.38], [Vector3(0, 0, 0.7), 0.18, 0.24], [Vector3(0, 0, 1.6), 0.03, 0.1], [Vector3(0, 0, 1.7), 0.01, 0.02]], skin, Flesh.PALE, 0.05, 3.0, 12, 3)
			b.raw(Color(0.1, 0.11, 0.12), 0.4)
			for s: float in [-1.0, 1.0]:
				b.tri(Vector3(0, 0, 0.9), Vector3(0, s * 0.62, 2.1), Vector3(0, 0, 1.75), Vector3.RIGHT)
				b.tri(Vector3(0, 0, 0.9), Vector3(0, s * 0.62, 2.1), Vector3(0, 0, 1.75), Vector3.LEFT)


# ---------------------------------------------------------------- the Iron Digger
## The mine's old digging machine. Its front is a drill with a mouth behind it; roots have grown into everything, like in Clockjaw.
static func borer(b, part: String) -> void:
	match part:
		"hull":
			b.dirt = 0.9
			b.raw(IRON, 0.6, 0.6)
			b.col.a = 1.0
			b.bbox(Vector3(0, 1.75, 0.6), Vector3(2.5, 1.7, 4.6), 0.22)
			b.raw(YELLOW, 0.65, 0.3)
			b.col.a = 1.0
			b.bbox(Vector3(0, 2.75, 1.1), Vector3(2.1, 0.9, 2.9), 0.2)
			b.raw(Color(0.2, 0.16, 0.13), 0.55, 0.7)
			b.cyl(Vector3(0, 1.75, -1.55), Vector3(0, 1.75, -2.3), 1.42, 26, false, 1.62)          # the collar round the drill
			b.raw(Color(0.3, 0.22, 0.16), 0.5, 0.7)
			for i in 26:                                  # rivets
				var a := TAU * i / 26.0
				b.sphere(Vector3(cos(a) * 1.55, 1.75 + sin(a) * 1.55, -2.05), 0.055, 6, 4)
			for s: float in [-1.0, 1.0]:
				for i in 9:
					b.sphere(Vector3(s * 1.27, 2.42, -1.3 + i * 0.5), 0.05, 6, 4)
					b.sphere(Vector3(s * 1.27, 1.1, -1.3 + i * 0.5), 0.05, 6, 4)
				b.raw(Color(0.1, 0.08, 0.07), 0.6, 0.6)       # pipes, bent and burst
				Flesh.strand(b, [Vector3(s * 0.75, 3.1, 2.4), Vector3(s * 0.8, 3.7, 2.35), Vector3(s * 1.0, 4.15, 2.6)], 0.15, 0.13, 10)
				b.raw(Color(0.3, 0.22, 0.16), 0.5, 0.7)
			b.raw(YELLOW * 1.1, 0.6, 0.2)
			for i in 7:                                   # warning stripes
				b.push_at(Vector3(-0.96 + i * 0.32, 2.42, -1.74), Basis(Vector3.BACK, 0.6))
				b.box(Vector3.ZERO, Vector3(0.13, 0.36, 0.03))
				b.pop()
			Look.clock(b, Vector3(0, 3.05, 2.62), -0.42, 5.0, 59.0, Color(0.2, 0.13, 0.08), Color(0.75, 0.7, 0.55), 0.12)
			_roots(b, 5, 20, func(r: RandomNumberGenerator) -> Array:          # roots, over and into everything
				var s := -1.0 if r.randf() < 0.5 else 1.0
				var z := r.randf_range(-1.4, 2.7)
				return [Vector3(s * r.randf_range(0.2, 0.9), 3.3, z), Vector3(s * 1.2, 3.0 + r.randf_range(-0.1, 0.25), z + r.randf_range(-0.4, 0.4)), Vector3(s * 1.36, 2.2, z + r.randf_range(-0.6, 0.6)), Vector3(s * r.randf_range(1.3, 1.5), 1.2, z + r.randf_range(-0.8, 0.8)), Vector3(s * r.randf_range(1.4, 2.0), 0.15, z + r.randf_range(-1.0, 1.0))])
		"track":                                     # one side (0 = its middle)
			b.dirt = 1.2
			b.raw(Color(0.13, 0.11, 0.1), 0.7, 0.5)
			b.col.a = 1.0
			b.bbox(Vector3(0, 0.6, 0), Vector3(0.56, 0.74, 4.5), 0.3)
			b.raw(Color(0.22, 0.17, 0.13), 0.5, 0.7)
			for i in 6:
				b.cyl(Vector3(-0.3, 0.52, -1.75 + i * 0.7), Vector3(0.3, 0.52, -1.75 + i * 0.7), 0.3, 14)
		"plate":                                     # one shoe of the track
			b.raw(Color(0.17, 0.14, 0.12), 0.6, 0.6)
			b.box(Vector3(0, 0, 0), Vector3(0.66, 0.08, 0.26))
			b.box(Vector3(0, 0.06, 0), Vector3(0.66, 0.09, 0.05))
		"drill":                                     # (turns round Z; the point's at -Z)
			b.raw(Color(0.26, 0.24, 0.23), 0.3, 0.9)
			b.cyl(Vector3(0, 0, 0.35), Vector3(0, 0, -1.55), 0.78, 22, false, 0.04)
			for i in 46:                                  # a spiral of cutters
				var k := i / 45.0
				var a := k * TAU * 3.6
				var r := lerpf(0.82, 0.1, k)
				var z := lerpf(0.25, -1.45, k)
				var o := Vector3(cos(a), sin(a), 0)
				b.raw(Color(0.42, 0.4, 0.38) if i % 3 else Color(0.55, 0.4, 0.2), 0.25, 0.9)
				b.cyl(o * r * 0.86 + Vector3(0, 0, z), o * (r + 0.2 - 0.1 * k) + Vector3(0, 0, z - 0.16), 0.095 - 0.05 * k, 5, false, 0.012)
		"ring":                                      # the wheel of teeth round it (turns the other way)
			b.raw(Color(0.2, 0.17, 0.15), 0.4, 0.8)
			for i in 40:
				var a := TAU * i / 40.0
				var c := TAU * (i + 1) / 40.0
				b.cyl(Vector3(cos(a), sin(a), 0) * 1.33, Vector3(cos(c), sin(c), 0) * 1.33, 0.12, 6)
			for i in 20:
				var a := TAU * i / 20.0
				var o := Vector3(cos(a), sin(a), 0)
				b.raw(Color(0.5, 0.47, 0.42), 0.3, 0.7)
				b.cyl(o * 1.36, o * 1.18 + Vector3(0, 0, -0.62), 0.12, 6, false, 0.01)
		"throat":                                    # what's behind the drill, when it opens up
			b.prm = Color(0.3, 0.0, 0.0, 0.0)
			Flesh.sculpt(b, Vector3(0, 0, 0.35), Vector3(1.24, 1.24, 0.85), func(d: Vector3) -> float: return 1.0 - 0.75 * smoothstep(0.0, 0.8, -d.z) + 0.05 * sin(atan2(d.y, d.x) * 9.0), func(d: Vector3, _far: float) -> Color: return _a(Color(0.2, 0.025, 0.02).lerp(Color(0.05, 0.02, 0.015), smoothstep(0.3, 0.9, -d.z)), Flesh.PALE), 30, 18)
			b.raw(TOOTH * 0.8, 0.4)
			for k in 3:
				for i in 16 - k * 3:
					var a := TAU * i / (16 - k * 3) + k
					var o := Vector3(cos(a), sin(a), 0)
					b.cyl(o * (1.02 - k * 0.25) + Vector3(0, 0, -0.1 + k * 0.2), o * (0.68 - k * 0.25) + Vector3(0, 0, -0.34 + k * 0.2), 0.055, 5, false, 0.004)
		"petal":                                     # six of these shut over its throat (hinged at the rim, pointing at the middle: -Y)
			b.raw(IRON * 0.8, 0.5, 0.7)
			b.col.a = 1.0
			b.quad(Vector3(-0.72, 0, 0), Vector3(0.72, 0, 0), Vector3(0.09, -1.2, -0.14), Vector3(-0.09, -1.2, -0.14), Vector3(0, 0, -1))
			b.quad(Vector3(-0.72, 0, 0.06), Vector3(0.72, 0, 0.06), Vector3(0.09, -1.2, -0.08), Vector3(-0.09, -1.2, -0.08), Vector3(0, 0, 1))
			b.raw(TOOTH * 0.8, 0.4)
			for i in 5:
				for s: float in [-1.0, 1.0]:
					var k := (i + 0.5) / 5.0
					var o := Vector3(s * lerpf(0.7, 0.1, k), -1.2 * k, -0.14 * k)
					b.cyl(o, o + Vector3(s * -0.1, -0.05, -0.2), 0.04, 5, false, 0.004)
		"lamp":                                      # an eye (looks to -Z)
			b.raw(Color(0.16, 0.13, 0.11), 0.5, 0.7)
			b.cyl(Vector3(0, 0, 0.3), Vector3(0, 0, -0.1), 0.24, 16, false, 0.32)
			for i in 5:
				b.cyl(Vector3(-0.28 + i * 0.14, -0.28, -0.14), Vector3(-0.28 + i * 0.14, 0.28, -0.14), 0.016, 5)
		"glass":
			b.raw(Color(1, 1, 1), 0.2, 0.0, 1.0)
			b.sphere(Vector3(0, 0, -0.04), 0.27, 14, 8, Vector3(1, 1, 0.3))
		"heart":                                     # what keeps it going: at the back, behind bars
			b.prm = Color(0.25, 0.0, 0.0, 0.55)
			Flesh.sculpt(b, Vector3.ZERO, Vector3(0.62, 0.7, 0.42), func(d: Vector3) -> float: return 1.0 + 0.12 * sin(d.x * 5.0 + d.y * 4.0) + 0.06 * sin(d.y * 13.0), func(d: Vector3, _far: float) -> Color: return _a(Color(1.0, 0.25, 0.05).lerp(Color(0.35, 0.02, 0.01), 0.5 + 0.5 * sin(d.x * 9.0 + d.y * 12.0)), 0.0), 20, 14)
		"bars":
			b.raw(Color(0.17, 0.13, 0.11), 0.5, 0.7)
			for i in 5:
				b.cyl(Vector3(-0.7 + i * 0.35, -0.85, 0.42), Vector3(-0.7 + i * 0.35, 0.85, 0.42), 0.05, 6)
			for y: float in [-0.85, 0.85]:
				b.cyl(Vector3(-0.8, y, 0.4), Vector3(0.8, y, 0.4), 0.07, 6)
		"lever":                                     # OFF. (Hinged at the bottom.)
			b.raw(Color(0.25, 0.2, 0.18), 0.4, 0.8)
			b.cyl(Vector3.ZERO, Vector3(0, 0.62, 0), 0.035, 7)
			b.raw(Color(0.75, 0.05, 0.03), 0.4, 0.0, 0.25)
			b.sphere(Vector3(0, 0.66, 0), 0.1, 12, 8)
		"root":                                      # one joint of a root arm (1 m long, hangs down)
			_roots(b, 11, 4, func(r: RandomNumberGenerator) -> Array:
				var o := Vector3(r.randf_range(-0.12, 0.12), 0.08, r.randf_range(-0.12, 0.12))
				return [o, o.rotated(Vector3.UP, 1.2) + Vector3(0, -0.4, 0), o.rotated(Vector3.UP, 2.4) + Vector3(0, -0.75, 0), o.rotated(Vector3.UP, 3.4) * 0.8 + Vector3(0, -1.1, 0)], 0.1)
		"claw":
			b.raw(ROOT, 0.95)
			for i in 5:
				var a := TAU * i / 5.0
				Flesh.strand(b, [Vector3.ZERO, Vector3(cos(a) * 0.3, -0.22, sin(a) * 0.3), Vector3(cos(a) * 0.34, -0.55, sin(a) * 0.34), Vector3(cos(a) * 0.12, -0.95, sin(a) * 0.12)], 0.1, 0.01, 6)


## A tangle of roots. way: Callable(dice) -> the points of one.
static func _roots(b, sd: int, n: int, way: Callable, r0 := 0.075) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = sd
	for i in n:
		b.raw(ROOT * r.randf_range(0.7, 1.4), 0.95)
		var p: Array = way.call(r)
		var smooth: Array = []
		for k in (p.size() - 1) * 3 + 1:
			var j := mini(k / 3, p.size() - 2)
			smooth.append((p[j] as Vector3).cubic_interpolate(p[j + 1], p[maxi(j - 1, 0)], p[mini(j + 2, p.size() - 1)], (k - j * 3) / 3.0))
		Flesh.strand(b, smooth, r0 * r.randf_range(0.6, 1.3), r0 * 0.35, 6)
