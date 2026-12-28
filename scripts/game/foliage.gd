extends RefCounted
## What grows in the forest: pines (four of them, a young one and a dead one), ferns, bushes, grass and mushrooms. The
## pictures on the leaves are painted here, in code, once.
## A tree mesh stands at its own foot, about 17 m tall at size 1; its trunk is TRUNK wide at the ground.

const Kit := preload("res://scripts/game/kit.gd")
const TALL := [17.5, 16.0, 19.0, 15.0, 8.2, 11.0]          # at size 1
const TRUNK := 0.3
const BARK := Color(0.2, 0.15, 0.115)
const KINDS := 6                  # 0 to 3 pines, 4 a young pine, 5 a dead tree
const YOUNG := 4
const DEAD := 5

static var _mats := {}
static var _meshes := {}
static var _bark: ShaderMaterial


# ---------------------------------------------------------------- the pictures
static func _stroke(im: Image, a: Vector2, b: Vector2, w0: float, w1: float, c0: Color, c1: Color) -> void:
	var n := maxi(1, int(a.distance_to(b) * 1.6))
	var sz := im.get_size()
	for i in n + 1:
		var t := float(i) / n
		var p := a.lerp(b, t)
		var w := lerpf(w0, w1, t)
		var c := c0.lerp(c1, t)
		var r := int(ceil(w))
		for y in range(int(p.y) - r, int(p.y) + r + 1):
			for x in range(int(p.x) - r, int(p.x) + r + 1):
				if x >= 0 and y >= 0 and x < sz.x and y < sz.y and Vector2(x + 0.5, y + 0.5).distance_to(p) <= maxf(w, 0.72):
					im.set_pixel(x, y, c)


static func _done(im: Image, fill: Color) -> ImageTexture:
	# (see-through dots keep a leaf colour, so edges don't go dark when the picture shrinks)
	for y in im.get_height():
		for x in im.get_width():
			if im.get_pixel(x, y).a < 0.5:
				im.set_pixel(x, y, Color(fill, 0.0))
	im.generate_mipmaps()
	return ImageTexture.create_from_image(im)


## A pine branch from the left edge (at the trunk) to the right, twigs and needles on it.
static func _branch_tex() -> ImageTexture:
	var im := Image.create(256, 160, false, Image.FORMAT_RGBA8)
	var r := RandomNumberGenerator.new()
	r.seed = 12
	var twig := Color(0.24, 0.17, 0.11)
	var tufts: Array = []
	_stroke(im, Vector2(0, 80), Vector2(244, 84), 2.4, 0.8, twig, twig)
	for i in 17:
		var x := 26.0 + i * 13.2
		for s: float in [-1.0, 1.0]:
			var l := (1.0 - pow(absf(x / 256.0 - 0.36) * 1.35, 2.0)) * r.randf_range(48.0, 74.0)
			if l < 10.0:
				continue
			var q := Vector2(x + r.randf_range(-4, 4), 80.0 + x * 0.016)
			var e := q + Vector2(l * 0.62, s * l * 0.86)
			_stroke(im, q, e, 1.2, 0.7, twig, twig)
			tufts.append([q, e])
	tufts.append([Vector2(120, 82), Vector2(248, 84)])
	for t: Array in tufts:
		var a: Vector2 = t[0]
		var b: Vector2 = t[1]
		var d := (b - a).normalized()
		var n := int(a.distance_to(b) / 2.1)
		for i in n:
			var p := a.lerp(b, float(i) / n)
			for s: float in [-1.0, 1.0]:
				var dir := d.rotated(s * r.randf_range(0.5, 1.05))
				var g := Color(0.22, 0.31, 0.15).lerp(Color(0.4, 0.5, 0.24), r.randf())
				_stroke(im, p, p + dir * r.randf_range(8.0, 15.0), 0.9, 0.55, g.darkened(0.35), g)
	return _done(im, Color(0.27, 0.36, 0.18))


static func _fern_tex() -> ImageTexture:
	var im := Image.create(192, 96, false, Image.FORMAT_RGBA8)
	var r := RandomNumberGenerator.new()
	r.seed = 5
	var stem := Color(0.3, 0.28, 0.12)
	_stroke(im, Vector2(0, 48), Vector2(188, 48), 1.5, 0.6, stem, stem)
	for i in 27:
		var x := 14.0 + i * 6.5
		var l := sin(clampf((x - 4.0) / 186.0, 0.02, 1.0) * PI * 0.92 + 0.18) * 42.0
		for s: float in [-1.0, 1.0]:
			var g := Color(0.3, 0.42, 0.14).lerp(Color(0.46, 0.55, 0.2), r.randf())
			_stroke(im, Vector2(x, 48), Vector2(x + l * 0.42, 48 + s * l), 1.5, 0.5, g.darkened(0.3), g)
	return _done(im, Color(0.36, 0.46, 0.17))


static func _grass_tex() -> ImageTexture:
	var im := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	var r := RandomNumberGenerator.new()
	r.seed = 9
	for i in 34:
		var x := r.randf_range(14.0, 114.0)
		var h := r.randf_range(48.0, 118.0)
		var bend := r.randf_range(-26.0, 26.0)
		var g := Color(0.33, 0.37, 0.15).lerp(Color(0.56, 0.52, 0.27), r.randf())
		var m := Vector2(x + bend * 0.3, 127.0 - h * 0.6)
		_stroke(im, Vector2(x, 127), m, 1.8, 1.4, g.darkened(0.25), g)
		_stroke(im, m, Vector2(x + bend, 127.0 - h), 1.4, 0.5, g, g.lightened(0.1))
	return _done(im, Color(0.42, 0.43, 0.2))


static func _bush_tex() -> ImageTexture:
	var im := Image.create(160, 160, false, Image.FORMAT_RGBA8)
	var r := RandomNumberGenerator.new()
	r.seed = 21
	var twig := Color(0.22, 0.17, 0.12)
	for i in 13:
		var a := -PI * 0.5 + r.randf_range(-1.05, 1.05)
		var e := Vector2(80, 158) + Vector2(cos(a), sin(a)) * r.randf_range(80.0, 140.0)
		_stroke(im, Vector2(80 + r.randf_range(-14, 14), 159), e, 1.4, 0.6, twig, twig)
		for k in 20:
			var p := Vector2(80, 158).lerp(e, r.randf_range(0.3, 1.0)) + Vector2(r.randf_range(-13, 13), r.randf_range(-13, 13))
			var g := Color(0.24, 0.31, 0.12).lerp(Color(0.42, 0.44, 0.19), r.randf())
			var d := Vector2.from_angle(r.randf() * TAU) * 6.5
			_stroke(im, p - d * 0.5, p, 0.8, 3.2, g.darkened(0.2), g)
			_stroke(im, p, p + d * 0.6, 3.2, 0.7, g, g)
	return _done(im, Color(0.32, 0.36, 0.15))


static func leaf(kind: String) -> ShaderMaterial:
	if not _mats.has(kind):
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/leaf.gdshader")
		m.set_shader_parameter("tex", {"pine": _branch_tex, "fern": _fern_tex, "grass": _grass_tex, "bush": _bush_tex}[kind].call())
		m.set_shader_parameter("sway", {"pine": 1.0, "fern": 0.6, "grass": 0.9, "bush": 0.6}[kind])
		_mats[kind] = m
	return _mats[kind]


## Rough bark with grooves running up it, and moss near the ground.
static func bark() -> ShaderMaterial:
	if _bark == null:
		_bark = ShaderMaterial.new()
		var sh := Shader.new()
		sh.code = (preload("res://shaders/world.gdshader") as Shader).code.replace("// @melt", """
	if (k == 0) {
		vec2 q = vec2(atan(opos.z, opos.x) * 3.2, opos.y);
		float ridge = vnoise(vec3(q.x * 2.2, q.y * 0.55 + vnoise(vec3(q * 1.7, 2.0)) * 0.8, 1.0));
		float plate = vnoise(vec3(q.x * 5.0, q.y * 2.4, 7.0));
		vec3 bc = lin(COLOR.rgb) * (0.35 + 1.15 * ridge) * (0.7 + 0.6 * plate);
		float moss = smoothstep(0.45, 0.75, fbm(opos * vec3(1.4, 0.7, 1.4) + 3.0)) * (1.0 - smoothstep(0.6, 3.6, opos.y));
		ALBEDO = mix(bc, vec3(0.035, 0.055, 0.014) * (0.6 + 0.8 * plate), moss * 0.85);
		ROUGHNESS = 0.97;
		EMISSION = vec3(0.0);
	}""")
		_bark.shader = sh
	return _bark


# ---------------------------------------------------------------- building a mesh of cards
class Cards extends RefCounted:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var t := PackedVector2Array()
	var i := PackedInt32Array()

	## One card: from `at` along `along` (u: 0 to 1), `side` across (v). normal: which way it's lit. move: how much each end moves.
	func card(at: Vector3, along: Vector3, side: Vector3, col: Color, nrm: Callable, m0: float, m1: float, droop := 0.0) -> void:
		var k := v.size()
		for e: Array in [[0.0, -0.5], [1.0, -0.5], [1.0, 0.5], [0.0, 0.5]]:
			var p := at + along * float(e[0]) + side * float(e[1]) - Vector3(0, droop * float(e[0]) * float(e[0]), 0)
			v.append(p)
			n.append(nrm.call(p))
			c.append(Color(col, lerpf(m0, m1, e[0])))
			t.append(Vector2(e[0], float(e[1]) + 0.5))
		for j: int in [0, 1, 2, 0, 2, 3]:
			i.append(k + j)

	## A standing card (grass, bushes): the picture's bottom is on the ground.
	func stand(at: Vector3, side: Vector3, up: Vector3, col: Color, nrm: Vector3, move: float) -> void:
		var k := v.size()
		for e: Array in [[-0.5, 0.0], [0.5, 0.0], [0.5, 1.0], [-0.5, 1.0]]:
			v.append(at + side * float(e[0]) + up * float(e[1]))
			n.append(nrm)
			c.append(Color(col, move * float(e[1])))
			t.append(Vector2(float(e[0]) + 0.5, 1.0 - float(e[1])))
		for j: int in [0, 1, 2, 0, 2, 3]:
			i.append(k + j)

	func into(m: ArrayMesh, mat: Material) -> void:
		if v.is_empty():
			return
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_NORMAL] = n
		a[Mesh.ARRAY_COLOR] = c
		a[Mesh.ARRAY_TEX_UV] = t
		a[Mesh.ARRAY_INDEX] = i
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		m.surface_set_material(m.get_surface_count() - 1, mat)


# ---------------------------------------------------------------- trees
## kind 0..5; far: the simple one, for trees a long way off.
static func tree(kind: int, far := false) -> ArrayMesh:
	var key := "tree%d%s" % [kind, "f" if far else ""]
	if not _meshes.has(key):
		_meshes[key] = _tree(kind, far)
	return _meshes[key]


## The same tree with no branches below `from` metres (at size 1).
static func trimmed(kind: int, from: float, far := false) -> ArrayMesh:
	from = ceilf(from)                        # (whole metres: only a few different ones to make)
	var key := "trim%d_%d_%s" % [kind, int(from), far]
	if not _meshes.has(key):
		_meshes[key] = _tree(kind, far, from)
	return _meshes[key]


static func _tree(kind: int, far: bool, from := 0.0) -> ArrayMesh:
	var r := RandomNumberGenerator.new()
	r.seed = 900 + kind
	var tall: float = TALL[kind]
	var first: float = [0.42, 0.34, 0.5, 0.3, 0.16, 0.25][kind]       # where the branches start
	first = maxf(first, minf(from / tall, 0.8))
	var wide: float = [3.0, 3.4, 2.7, 3.2, 2.1, 2.4][kind]
	var foot := TRUNK if kind != YOUNG else 0.2
	var b := Kit.MM.MB.new()
	b.dirt = 0.0
	b.raw(BARK if kind != DEAD else Color(0.27, 0.25, 0.23), 0.97)
	# the trunk: not quite straight, with roots at the foot
	var lean := Vector3(r.randf_range(-0.35, 0.35), 0, r.randf_range(-0.35, 0.35))
	var spine := func(k: float) -> Vector3: return Vector3(0, tall * k, 0) + lean * sin(k * 3.0) * k
	var segs := 6 if not far else 3
	for i in segs:
		var k0 := float(i) / segs
		var k1 := float(i + 1) / segs
		b.cyl(spine.call(k0), spine.call(k1), foot * pow(1.0 - k0, 0.75) + 0.02, 9 if not far else 5, false, foot * pow(1.0 - k1, 0.75) + 0.02)
	if not far:
		b.cyl(Vector3(0, -0.4, 0), Vector3(0, 0.55, 0), foot * 1.75, 9, false, foot * 0.98)
		for i in 5:
			var a := TAU * (i + r.randf() * 0.5) / 5.0
			var o := Vector3(cos(a), 0, sin(a))
			b.cyl(o * foot * 0.5 + Vector3(0, 0.3, 0), o * foot * r.randf_range(3.0, 4.4) + Vector3(0, -0.22, 0), foot * 0.42, 5, false, 0.03)
	# dead stubs lower down (all the way up on a dead tree)
	var stubs: int = (13 if kind < 4 else (4 if kind == YOUNG else 30)) if not far else (10 if kind == DEAD else 0)
	for i in stubs:
		var k := r.randf_range(0.12, first + 0.05) if kind != DEAD else r.randf_range(0.2, 0.96)
		var a := r.randf() * TAU
		var l := r.randf_range(0.4, 1.5) if kind != DEAD else wide * (1.1 - k) * r.randf_range(0.5, 1.1)
		var p: Vector3 = spine.call(k)
		var e := p + Vector3(cos(a) * l, r.randf_range(-0.25, 0.35) * l, sin(a) * l)
		if from > 0.0 and p.y > 2.4 and p.y < from:
			continue
		b.cyl(p, e, 0.045 if kind != DEAD else 0.075 * (1.2 - k), 4, false, 0.008)
		if kind == DEAD and not far:
			for j in 2:
				var q := p.lerp(e, r.randf_range(0.4, 0.8))
				b.cyl(q, q + Vector3(r.randf_range(-0.7, 0.7), r.randf_range(-0.1, 0.6), r.randf_range(-0.7, 0.7)), 0.025, 3, false, 0.005)
	var m := b.commit("tree")
	m.surface_set_material(0, bark())
	if kind == DEAD:
		return m
	# the branches: rings of drooping cards, wide low down and short at the top
	var cards := Cards.new()
	var rings := (17 if kind < 4 else 12) if not far else (9 if kind < 4 else 7)
	var each := 6 if not far else 4
	for i in rings:
		var k := lerpf(first, 0.985, pow(float(i) / (rings - 1), 0.92))
		var up := (k - first) / (1.0 - first)
		var l := wide * (pow(1.0 - up, 0.8) * 0.92 + 0.14) * r.randf_range(0.82, 1.12)
		if up < 0.12:
			l *= 0.72
		var p: Vector3 = spine.call(k)
		var turn := r.randf() * TAU
		for j in each:
			if not far and r.randf() < 0.1:
				continue
			var a := turn + TAU * (j + r.randf_range(-0.22, 0.22)) / each
			var ll := l * r.randf_range(0.72, 1.12)
			var out := Vector3(cos(a), lerpf(-0.22, 0.45, up), sin(a)).normalized()
			var side := out.cross(Vector3.UP).normalized()
			var tint := Color(0.56, 0.6, 0.48).lerp(Color(0.72, 0.74, 0.5), up * 0.6 + r.randf() * 0.4) * (0.72 + 0.28 * up)
			var light := func(q: Vector3) -> Vector3: return (Vector3(q.x - p.x, 0.0, q.z - p.z) * 0.55 + Vector3(0, 0.75, 0) + out * 0.35).normalized()
			var w := ll * (0.72 if not far else 1.0)
			cards.card(p, out * ll, (side * cos(0.35) + Vector3.UP * sin(0.35)) * w, tint, light, 0.05, 1.0, ll * 0.2)
			if not far:
				cards.card(p - Vector3(0, 0.1, 0), out * ll * 0.92, (side * cos(-0.75) + Vector3.UP * sin(-0.75)) * w * 0.85, tint * 0.86, light, 0.05, 1.0, ll * 0.24)
	# the tip
	for j in 2:
		cards.card(spine.call(0.93), Vector3(0, tall * 0.09, 0), Vector3(cos(j * 1.57), 0, sin(j * 1.57)) * 0.9, Color(0.6, 0.66, 0.44), func(_q: Vector3) -> Vector3: return Vector3.UP, 0.4, 1.2)
	cards.into(m, leaf("pine"))
	return m


## What's left when a tree has been chopped down.
static func stump() -> ArrayMesh:
	if not _meshes.has("stump"):
		var b := Kit.MM.MB.new()
		b.dirt = 0.0
		b.raw(BARK, 0.97)
		b.cyl(Vector3(0, -0.4, 0), Vector3(0, 0.5, 0), TRUNK * 1.7, 9, false, TRUNK * 1.02)
		var m := b.commit("stump")
		m.surface_set_material(0, bark())
		var t := Kit.MM.MB.new()
		t.dirt = 0.0
		t.raw(Color(0.62, 0.46, 0.28), 0.9)
		t.cyl(Vector3(0, 0.44, 0), Vector3(0, 0.505, 0), TRUNK * 1.0, 9, true)
		for i in 6:
			t.cyl(Vector3(cos(i * 1.9) * 0.16, 0.46, sin(i * 1.9) * 0.16), Vector3(cos(i * 1.9) * 0.18, 0.56 + 0.05 * sin(i * 3.0), sin(i * 1.9) * 0.18), 0.05, 4, false, 0.004)
		var tm := t.commit("cut")
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, tm.surface_get_arrays(0), [], {}, Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		m.surface_set_material(1, Kit.material())
		_meshes["stump"] = m
	return _meshes["stump"]


# ---------------------------------------------------------------- the small things
static func small(kind: String) -> ArrayMesh:
	if not _meshes.has(kind):
		var m := ArrayMesh.new()
		var cards := Cards.new()
		var r := RandomNumberGenerator.new()
		r.seed = hash(kind)
		match kind:
			"fern":
				for i in 12:
					var a := TAU * (i + r.randf_range(-0.4, 0.4)) / 12.0
					var l := r.randf_range(0.6, 0.95)
					var out := Vector3(cos(a), r.randf_range(0.5, 1.5), sin(a)).normalized()
					var side := out.cross(Vector3.UP).normalized() * l * 0.34
					# two pieces, so the frond bends over
					var tint := Color(0.44, 0.47, 0.34) * r.randf_range(0.6, 0.95)
					var up := func(_p: Vector3) -> Vector3: return (Vector3.UP + Vector3(cos(a), 0, sin(a)) * 0.4).normalized()
					cards.card(Vector3.ZERO, out * l, side, tint, up, 0.0, 0.8, l * 0.42)
			"grass":
				for i in 3:
					var a := PI * i / 3.0 + 0.3
					cards.stand(Vector3(0, -0.03, 0), Vector3(cos(a), 0, sin(a)) * 0.62, Vector3(r.randf_range(-0.06, 0.06), 0.42, r.randf_range(-0.06, 0.06)), Color(0.5, 0.48, 0.38), Vector3.UP, 0.6)
			"bush":
				for i in 4:
					var a := PI * i / 4.0
					cards.stand(Vector3(0, -0.05, 0), Vector3(cos(a), 0, sin(a)) * 1.5, Vector3(0, 1.25, 0), Color(0.5, 0.53, 0.38) * 0.75, (Vector3.UP + Vector3(-sin(a), 0, cos(a)) * 0.3).normalized(), 0.5)
		cards.into(m, leaf(kind))
		_meshes[kind] = m
	return _meshes[kind]


static func rock() -> ArrayMesh:
	return _solid("rock", func(b) -> void:
		b.raw(Color(0.3, 0.3, 0.28), 0.95)
		b.col.a = 0.8
		b.sphere(Vector3.ZERO, 1.0, 9, 6, Vector3(1.0, 0.75, 0.85)))


static func log_() -> ArrayMesh:
	return _solid("log", func(b) -> void:
		b.raw(Color(0.17, 0.13, 0.1), 0.97)
		b.col.a = 0.4
		b.cyl(Vector3(-2.2, 0.18, 0), Vector3(2.2, 0.24, 0.1), 0.24, 8, true, 0.17)
		b.cyl(Vector3(0.6, 0.3, 0), Vector3(0.9, 0.95, 0.35), 0.05, 5, false, 0.015)
		b.cyl(Vector3(-0.9, 0.3, 0), Vector3(-1.2, 0.8, -0.4), 0.05, 5, false, 0.015)
		b.raw(Color(0.12, 0.17, 0.05), 1.0)
		b.sphere(Vector3(-0.6, 0.36, 0), 0.2, 8, 4, Vector3(3.2, 0.35, 0.8)))


static func mushrooms() -> ArrayMesh:
	return _solid("mushrooms", func(b) -> void:
		for i in 5:
			var p := Vector3(cos(i * 2.4) * 0.05 * i, 0, sin(i * 2.4) * 0.05 * i)
			var h := 0.08 + 0.02 * (i % 3)
			b.raw(Color(0.72, 0.66, 0.54), 0.8)
			b.cyl(p, p + Vector3(0, h, 0), 0.012, 5, false)
			b.raw(Color(0.5, 0.13, 0.07) if i % 2 == 0 else Color(0.5, 0.33, 0.17), 0.6)
			b.sphere(p + Vector3(0, h, 0), 0.04, 8, 4, Vector3(1, 0.6, 1)))


static func _solid(key: String, make: Callable) -> ArrayMesh:
	if not _meshes.has(key):
		var b := Kit.MM.MB.new()
		b.dirt = 0.0
		make.call(b)
		var m := b.commit(key)
		for i in m.get_surface_count():
			m.surface_set_material(i, Kit.material())
		_meshes[key] = m
	return _meshes[key]
