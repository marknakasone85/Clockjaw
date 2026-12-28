extends RefCounted
## Sculpting for the creatures: smooth, lumpy limbs and heads instead of balls and pipes. Everything goes into one mesh
## when the forest loads, so it costs next to nothing while you play. b is War Front's mesh builder (Kit.MM.MB).

const HIDE := 0.7                 # patterns of shaders/world.gdshader (COLOR.a)
const PLAIN := 0.0
const PALE := 0.9                 # thin, pale skin with veins in it


## One soft triangle, each corner with its own normal and colour.
static func _tri(b, p: Array, n: Array, c: Array) -> void:
	var w: Array = [b.xf * p[0], b.xf * p[1], b.xf * p[2]]
	var face: Vector3 = (w[1] - w[0]).cross(w[2] - w[0])
	if face.length_squared() < 1e-16:
		return
	var m: Array = [(b._nb * n[0]).normalized(), (b._nb * n[1]).normalized(), (b._nb * n[2]).normalized()]
	var order: Array = [0, 1, 2] if face.dot(m[0] + m[1] + m[2]) < 0.0 else [0, 2, 1]
	for i: int in order:
		b.col = c[i]
		b._vert(w[i], m[i], p[i])
	b.tris += 1


## A skin over a grid of points (rows of rings that close). hint: which way is out, for each point.
static func skin(b, p: Array, c: Array, middle: Array) -> void:
	var rows := p.size()
	var segs: int = (p[0] as Array).size()
	var n: Array = []
	for i in rows:
		var row: Array = []
		for j in segs:
			var u: Vector3 = p[i][(j + 1) % segs] - p[i][(j + segs - 1) % segs]
			var v: Vector3 = p[mini(i + 1, rows - 1)][j] - p[maxi(i - 1, 0)][j]
			var m := u.cross(v)
			var out: Vector3 = p[i][j] - middle[i]
			if m.length_squared() < 1e-14:
				m = out if out.length_squared() > 1e-14 else (middle[i] - middle[clampi(i + (1 if i == 0 else -1), 0, rows - 1)])
			row.append(m.normalized() * (1.0 if m.dot(out) >= 0.0 else -1.0))
		n.append(row)
	for i in rows - 1:
		for j in segs:
			var k := (j + 1) % segs
			_tri(b, [p[i][j], p[i][k], p[i + 1][k]], [n[i][j], n[i][k], n[i + 1][k]], [c[i][j], c[i][k], c[i + 1][k]])
			_tri(b, [p[i][j], p[i + 1][k], p[i + 1][j]], [n[i][j], n[i + 1][k], n[i + 1][j]], [c[i][j], c[i + 1][k], c[i + 1][j]])


static func lumps(p: Vector3, sd: float) -> float:
	return (sin(p.x * 31.0 + p.y * 13.0 + sd) * sin(p.y * 23.0 + sd * 1.7) + 0.6 * sin(p.z * 37.0 - p.y * 41.0 + sd * 2.3)) * 0.6


## A limb (or a neck, a body, a tail) through rings: [middle, half its width, half its depth]. It's rounded between them.
## lump: how knobbly. paint: Callable(how far along 0..1, which way from the middle, point) -> Color, or just one colour.
## push: Callable(the same) -> how much further out it is there (1 = as it is): ribs, a spine...
static func limb(b, rings: Array, col: Color, pattern := HIDE, lump := 0.06, sd := 1.0, segs := 11, sub := 3, paint := Callable(), push := Callable()) -> void:
	var p: Array = []
	var c: Array = []
	var mid: Array = []
	var last := rings.size() - 1
	var at := func(i: int, k: int) -> float: return float(rings[clampi(i, 0, last)][k])
	var total := last * sub
	for q in total + 1:
		var i := mini(q / sub, last - 1)
		var t := float(q - i * sub) / sub
		var m: Vector3 = (rings[i][0] as Vector3).cubic_interpolate(rings[i + 1][0], rings[maxi(i - 1, 0)][0], rings[mini(i + 2, last)][0], t)
		var rx := maxf(0.0005, cubic_interpolate(at.call(i, 1), at.call(i + 1, 1), at.call(i - 1, 1), at.call(i + 2, 1), t))
		var rz := maxf(0.0005, cubic_interpolate(at.call(i, 2), at.call(i + 1, 2), at.call(i - 1, 2), at.call(i + 2, 2), t))
		var way: Vector3 = ((rings[i + 1][0] as Vector3) - (rings[i][0] as Vector3)).normalized()
		var x := Vector3.RIGHT if absf(way.x) < 0.8 else Vector3.BACK
		var z := x.cross(way).normalized()
		x = way.cross(z).normalized()
		var row: Array = []
		var cr: Array = []
		var end := 0.0 if q == 0 or q == total else 1.0          # closed at both ends
		for j in segs:
			var a := TAU * j / segs
			var o := x * cos(a) * rx + z * sin(a) * rz
			var out := o.normalized() if o.length() > 0.0001 else x
			var far: float = push.call(float(q) / total, out, m + o) if push.is_valid() else 1.0
			var v := m + o * end * far * (1.0 + lump * lumps(m + o, sd))
			row.append(v)
			var k: Color = paint.call(float(q) / total, out, v) if paint.is_valid() else col
			k.a = pattern
			cr.append(k)
		p.append(row)
		c.append(cr)
		mid.append(m)
	skin(b, p, c, mid)


## A head (or anything round) pushed about by a rule: shape(d) says how far out the skin is in direction d (1 = the plain
## egg), paint(d, how far) its colour. Its front is -Z.
static func sculpt(b, c: Vector3, s: Vector3, shape: Callable, paint: Callable, segs := 30, rows := 20) -> void:
	var p: Array = []
	var cs: Array = []
	var mid: Array = []
	for i in rows + 1:
		var up := PI * i / rows
		var row: Array = []
		var cr: Array = []
		for j in segs:
			var a := TAU * j / segs
			var d := Vector3(sin(up) * sin(a), cos(up), -sin(up) * cos(a))
			var far: float = shape.call(d)
			row.append(c + d * s * far)
			cr.append(paint.call(d, far))
		p.append(row)
		cs.append(cr)
		mid.append(c)
	skin(b, p, cs, mid)


## Part of the skin of an egg: from (up0, a0) to (up1, a1), up from the top (0) to the bottom (PI), a round from the front.
## inside: seen from the inside.
static func patch(b, c: Vector3, s: Vector3, up0: float, up1: float, a0: float, a1: float, shape: Callable, paint: Callable, inside := false, rows := 14, cols := 9) -> void:
	var p: Array = []
	var n: Array = []
	var k: Array = []
	for i in rows + 1:
		var up := lerpf(up0, up1, float(i) / rows)
		var pr: Array = []
		var nr: Array = []
		var kr: Array = []
		for j in cols + 1:
			var a := lerpf(a0, a1, float(j) / cols)
			var d := Vector3(sin(up) * sin(a), cos(up), -sin(up) * cos(a))
			var far: float = shape.call(d)
			pr.append(c + d * s * far)
			nr.append((d / s).normalized() * (-1.0 if inside else 1.0))
			kr.append(paint.call(d, far))
		p.append(pr)
		n.append(nr)
		k.append(kr)
	for i in rows:
		for j in cols:
			_tri(b, [p[i][j], p[i][j + 1], p[i + 1][j + 1]], [n[i][j], n[i][j + 1], n[i + 1][j + 1]], [k[i][j], k[i][j + 1], k[i + 1][j + 1]])
			_tri(b, [p[i][j], p[i + 1][j + 1], p[i + 1][j]], [n[i][j], n[i + 1][j + 1], n[i + 1][j]], [k[i][j], k[i + 1][j + 1], k[i + 1][j]])


## How near a direction is to a spot on the head: 1 there, 0 away from it.
static func near(d: Vector3, x: float, y: float, w: float, h := -1.0) -> float:
	if d.z > 0.0:
		return 0.0
	var u := (d.x - x) / w
	var v := (d.y - y) / (h if h > 0.0 else w)
	return exp(-(u * u + v * v))


## A string of bones or hair: thin, through these points, getting thinner.
static func strand(b, pts: Array, r: float, r2 := 0.002, sides := 4) -> void:
	for i in pts.size() - 1:
		var k0 := float(i) / (pts.size() - 1)
		var k1 := float(i + 1) / (pts.size() - 1)
		b.cyl(pts[i], pts[i + 1], lerpf(r, r2, k0), sides, false, lerpf(r, r2, k1))


## A bony hand hanging down -Y from the wrist, palm towards -X*side... fingers curling to the front. l: how long the
## fingers are; claw: how long the claws are.
static func hand(b, at: Vector3, w: float, l: float, claw: float, col: Color, nail: Color, pattern := HIDE, fingers := 4, sd := 1.0) -> void:
	limb(b, [[at, w * 0.55, w * 0.42], [at + Vector3(0, -w * 0.9, 0), w * 0.95, w * 0.4], [at + Vector3(0, -w * 1.9, -w * 0.1), w * 0.9, w * 0.3], [at + Vector3(0, -w * 2.2, -w * 0.12), w * 0.6, w * 0.2]], col, pattern, 0.12, sd, 9, 2)
	for i in fingers + 1:
		var thumb := i == fingers
		var u := (i - (fingers - 1) * 0.5) / maxf(1.0, (fingers - 1) * 0.5)
		var p := at + (Vector3(u * w * 0.8, -w * 1.95, -w * 0.1) if not thumb else Vector3(w * 0.75, -w * 0.9, -w * 0.25))
		var long := l * (1.0 - 0.16 * absf(u - 0.25)) if not thumb else l * 0.62
		var d := Vector3(u * 0.2, -1.0, -0.12) if not thumb else Vector3(0.75, -0.8, -0.35)
		var last := p
		for j in 3:
			d = (d + Vector3(0, 0.0, -0.24 * (j + 0.4))).normalized()
			var q: Vector3 = last + d * long * float([0.42, 0.33, 0.25][j])
			b.raw(col * (0.9 - 0.12 * j), 0.7)
			b.col.a = pattern
			var r: float = w * float([0.2, 0.17, 0.14][j])
			b.sphere(last, r * 1.25, 6, 4)          # knuckles
			b.cyl(last, q, r, 6, false, r * 0.82)
			last = q
		if claw > 0.0:
			b.raw(nail, 0.35)
			b.cyl(last, last + (d + Vector3(0, -0.1, -0.5)).normalized() * claw, w * 0.13, 5, false, 0.001)
