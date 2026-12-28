extends Node3D
## The Swallower's body, worked out the same on every computer from a few numbers: a gigantic worm that slides along a
## curve. The curve is an arch over the treetops (leaping), or a neck standing up out of its hole (reared up).
## u is always metres back from its mouth. Somebody clinging to it is at (u, angle round it); angle 0 is its back.

const Kit := preload("res://scripts/game/kit.gd")
const GD := preload("res://scripts/data/game_data.gd")
const B := GD.SWALLOWER
const GAP := 1.3                  # between its rings
const N := 27                     # how many rings: about 35 m of it
const SPOT := 3.4                 # where the glowing spot is (u)

var ground := Callable()
var c := PackedVector3Array()     # the middle of the body, from the mouth back, every GAP metres
var long := 22.0                  # how much of it sticks out when it's reared up
var arch := 70.0                  # how long the arch is
var fwd := Vector3.FORWARD
var _rings: Array = []
var _head: MeshInstance3D
var _jaws: Array = []
var _spot: MeshInstance3D
var _spot_mat: StandardMaterial3D
var _lamp: OmniLight3D
var _mound: MeshInstance3D
var _dirt: CPUParticles3D
var _open := 0.0
var _t := 0.0
var _path := PackedVector3Array()
var _far := PackedFloat32Array()
var _arch_key := []

static var _meshes := {}


func setup(g: Callable) -> void:
	ground = g
	name = "Model"
	top_level = true
	c.resize(N + 1)
	for i in N:
		_rings.append(_part("ring%d" % (i % 2)))
	_head = _part("head")
	for i in 4:
		_jaws.append(_part("jaw"))
	_mound = _part("mound")
	_spot = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.85
	sm.height = 1.5
	sm.radial_segments = 20
	sm.rings = 10
	_spot.mesh = sm
	_spot_mat = StandardMaterial3D.new()
	_spot_mat.albedo_color = Color(1.0, 0.5, 0.1)
	_spot_mat.emission_enabled = true
	_spot_mat.emission = Color(1.0, 0.45, 0.06)
	_spot_mat.roughness = 0.3
	_spot.material_override = _spot_mat
	add_child(_spot)
	_lamp = OmniLight3D.new()
	_lamp.light_color = Color(1.0, 0.55, 0.15)
	_lamp.omni_range = 11.0
	add_child(_lamp)
	_dirt = CPUParticles3D.new()
	_dirt.amount = 90
	_dirt.lifetime = 1.3
	_dirt.direction = Vector3.UP
	_dirt.spread = 45.0
	_dirt.initial_velocity_min = 2.5
	_dirt.initial_velocity_max = 8.5
	_dirt.gravity = Vector3(0, -11.0, 0)
	_dirt.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_dirt.emission_sphere_radius = 2.6
	_dirt.scale_amount_min = 0.5
	_dirt.scale_amount_max = 2.2
	var bm := SphereMesh.new()
	bm.radius = 0.1
	bm.height = 0.15
	bm.radial_segments = 6
	bm.rings = 3
	_dirt.mesh = bm
	var dm := StandardMaterial3D.new()
	dm.albedo_color = Color(0.17, 0.11, 0.065)
	dm.roughness = 1.0
	_dirt.material_override = dm
	_dirt.emitting = false
	add_child(_dirt)


## Its head, stuffed, for over the door of a hut: mouth towards +Z.
static func trophy() -> Node3D:
	var n := Node3D.new()
	n.name = "Head"
	var hb := Basis(Vector3.LEFT, Vector3.BACK, Vector3.UP)
	for i in 5:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh_of("head" if i == 4 else "jaw")
		var a := TAU * (i + 0.5) / 4.0
		mi.transform = Transform3D(hb, Vector3.ZERO) if i == 4 else Transform3D(hb * Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, 0.75), hb * (Vector3(sin(a), 0, cos(a)) * 1.75))
		n.add_child(mi)
	n.scale = Vector3.ONE * 0.36
	return n


func _part(key: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh_of(key)
	mi.extra_cull_margin = 3.0
	add_child(mi)
	return mi


static func mesh_of(key: String) -> Mesh:
	if not _meshes.has(key):
		var b := Kit.MM.MB.new()
		b.dirt = 0.0
		_shape(b, key)
		var m := b.commit("swallower_" + key)
		for i in m.get_surface_count():
			m.surface_set_material(i, Kit.creature_material())
		_meshes[key] = m
	return _meshes[key]


# ---------------------------------------------------------------- what it's made of
## Every part points up its own +Y (towards the mouth), with its back to +Z. Rings are 1 m thick through: they're scaled.
static func _shape(b, key: String) -> void:
	var hide := Color(0.2, 0.155, 0.21)
	match key:
		"ring0", "ring1":
			var odd := key == "ring1"
			b.raw(hide * (0.78 if odd else 1.0), 0.7)
			b.col.a = 0.0
			b.lathe_on(Vector3(0, -0.85, 0), Vector3.UP, PackedVector2Array([Vector2(0.84, 0.0), Vector2(1.0, 0.4), Vector2(1.03, 0.85), Vector2(0.97, 1.3), Vector2(0.84, 1.7)]), 22)
			b.raw(Color(0.55, 0.46, 0.38), 0.6)                    # a pale belly, in folds
			b.col.a = 0.7
			for i in 3:
				b.sphere(Vector3(0, -0.45 + i * 0.45, -0.62), 0.5, 12, 6, Vector3(1.35, 0.5, 0.92))
			b.raw(Color(0.1, 0.085, 0.11), 0.45, 0.15)             # plates down its back
			for s: float in [-1.0, 1.0]:
				b.push_at(Vector3(s * 0.56, 0, 0.74), Basis(Vector3.UP, s * 0.65) * Basis(Vector3.RIGHT, 0.22))
				b.sphere(Vector3.ZERO, 0.52, 10, 6, Vector3(0.95, 1.5, 0.34))
				b.pop()
			b.raw(Color(0.62, 0.55, 0.43), 0.5)
			for s: float in [-1.0, 1.0]:                           # hooks that pull it through the ground
				b.cyl(Vector3(s * 0.94, 0.1, 0.1), Vector3(s * 1.3, 0.02, 0.02), 0.13, 7, false, 0.09)
				b.cyl(Vector3(s * 1.3, 0.02, 0.02), Vector3(s * 1.42, -0.5, -0.05), 0.09, 7, false, 0.008)
				if odd:
					b.cyl(Vector3(s * 0.52, 0.0, 0.9), Vector3(s * 0.66, -0.35, 1.36), 0.1, 7, false, 0.008)
		"head":
			b.raw(hide * 0.85, 0.7)
			b.col.a = 0.0
			b.lathe_on(Vector3(0, -3.3, 0), Vector3.UP, PackedVector2Array([Vector2(1.7, 0.0), Vector2(2.05, 0.6), Vector2(2.3, 1.5), Vector2(2.35, 2.3), Vector2(2.1, 3.0), Vector2(1.95, 3.3), Vector2(1.7, 3.35)]), 26)
			b.raw(Color(0.1, 0.085, 0.11), 0.45, 0.15)
			for i in 9:                                            # a crown of plates
				var a := TAU * i / 9.0
				b.push_at(Vector3(sin(a) * 2.18, -1.1, cos(a) * 2.18), Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, -0.12))
				b.sphere(Vector3.ZERO, 0.72, 10, 6, Vector3(0.95, 1.6, 0.4))
				b.pop()
			b.raw(Color(0.62, 0.55, 0.43), 0.5)
			for i in 9:
				var a := TAU * (i + 0.5) / 9.0
				b.cyl(Vector3(sin(a) * 2.2, -0.7, cos(a) * 2.2), Vector3(sin(a) * 2.95, -1.7, cos(a) * 2.95), 0.16, 7, false, 0.01)
			b.raw(Color(0.34, 0.035, 0.04), 0.25)                  # down its throat
			b.lathe_on(Vector3(0, 0.05, 0), Vector3.DOWN, PackedVector2Array([Vector2(1.75, 0.0), Vector2(1.45, 0.5), Vector2(1.52, 0.9), Vector2(1.15, 1.5), Vector2(1.2, 1.9), Vector2(0.8, 2.6)]), 24)
			b.raw(Color(0.03, 0.004, 0.004), 0.9)
			b.cyl(Vector3(0, -2.5, 0), Vector3(0, -2.6, 0), 0.95, 16)
			for r in 3:                                            # rings of teeth, one inside the other
				var many := 15 - r * 3
				for i in many:
					var a := TAU * (i + r * 0.5) / many
					var o := Vector3(sin(a), 0, cos(a))
					var w := 1.62 - r * 0.3
					b.raw(Color(0.72, 0.66, 0.5) * (1.0 - r * 0.15), 0.4)
					b.cyl(o * w + Vector3(0, 0.02 - r * 0.8, 0), o * (w - 0.62) + Vector3(0, 0.34 - r * 0.8, 0), 0.13, 6, false, 0.008)
		"jaw":                                                     # one of four, hinged at the bottom, its inside to -Z
			b.raw(hide * 0.9, 0.65)
			b.col.a = 0.7
			var last := Vector2(1.45, 0.0)
			for i in 6:
				var k := (i + 1) / 6.0
				var y := 2.9 * k
				var wide := 1.45 * (1.0 - pow(k, 2.2)) + 0.06
				var bend := -0.75 * k * k
				b.push_at(Vector3(0, y - 0.25, bend + 0.1), Basis(Vector3.RIGHT, -0.5 * k))
				b.sphere(Vector3.ZERO, 0.42, 12, 6, Vector3(wide / 0.42, 0.95, 0.5))
				b.pop()
				last = Vector2(wide, y)
			b.raw(Color(0.42, 0.06, 0.06), 0.3)
			for i in 5:
				var k := (i + 0.6) / 6.0
				b.sphere(Vector3(0, 2.9 * k, -0.75 * k * k - 0.08), 0.36, 10, 6, Vector3(1.2 * (1.0 - k * k) / 0.36, 1.05, 0.4))
			b.raw(Color(0.74, 0.68, 0.52), 0.4)
			for i in 6:
				var k := (i + 0.5) / 6.0
				var wide := 1.4 * (1.0 - pow(k, 2.2))
				for s: float in [-1.0, 1.0]:
					var o := Vector3(s * wide, 2.9 * k, -0.75 * k * k - 0.05)
					b.cyl(o, o + Vector3(-s * 0.2, 0.12, -0.55 - 0.15 * sin(i * 2.0)), 0.1, 6, false, 0.006)
			b.cyl(Vector3(0, 2.75, -0.65), Vector3(0, 3.5, -1.35), 0.15, 7, false, 0.006)
		"mound":                                                   # the ground pushed up over it
			b.raw(Color(0.15, 0.1, 0.06), 1.0)
			b.col.a = 0.0
			b.sphere(Vector3(0, -0.5, 0), 1.0, 18, 8, Vector3(3.6, 1.7, 3.6))
			for i in 16:
				var a := i * 2.4
				b.push_at(Vector3(cos(a) * (0.8 + 0.17 * i), 0.75 - 0.055 * i, sin(a) * (0.8 + 0.17 * i)), Basis(Vector3(sin(i), 0.4, cos(i)).normalized(), i * 1.3))
				b.box(Vector3.ZERO, Vector3(0.9, 0.35, 0.7) * (0.6 + 0.5 * absf(sin(i * 1.7))))
				b.pop()


# ---------------------------------------------------------------- the curve it slides along
static func thick(u: float) -> float:
	return 1.95 if u < 3.0 else lerpf(1.95, 1.65, clampf((u - 3.0) / 16.0, 0.0, 1.0)) * clampf(1.05 - pow(maxf(0.0, u - 19.0) / 17.0, 1.6), 0.12, 1.0)


func _set_path(pts: PackedVector3Array) -> void:
	_path = pts
	_far.resize(pts.size())
	var d := 0.0
	for i in pts.size():
		if i > 0:
			d += pts[i].distance_to(pts[i - 1])
		_far[i] = d


## The point s metres along it. Before the start it comes straight up out of the ground; after the end it goes straight down.
func _point(s: float, after_down: bool) -> Vector3:
	if s <= 0.0:
		return _path[0] + Vector3(0, s, 0)
	var last := _path.size() - 1
	if s >= _far[last]:
		return _path[last] + (Vector3(0, _far[last] - s, 0) if after_down else (_path[last] - _path[last - 1]).normalized() * (s - _far[last]))
	var i := _far.bsearch(s)
	return _path[i - 1].lerp(_path[i], (s - _far[i - 1]) / maxf(_far[i] - _far[i - 1], 0.0001))


static func _bezier(a: Vector3, b: Vector3, d: Vector3, e: Vector3) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in 25:
		out.append(a.bezier_interpolate(b, d, e, i / 24.0))
	return out


## From `a`, over the treetops, down again a leap away.
func set_arch(a: Vector3, yaw: float) -> void:
	if _arch_key == [a, yaw] and not _path.is_empty():
		return
	_arch_key = [a, yaw]
	var e := a + Vector3(-sin(yaw), 0, -cos(yaw)) * float(B["leap"])
	e.y = ground.call(e.x, e.z)
	var pts := PackedVector3Array()
	for i in 41:
		var th := PI * i / 40.0
		pts.append(a.lerp(e, (1.0 - cos(th)) * 0.5) + Vector3(0, float(B["high"]) * sin(th), 0))
	_set_path(pts)
	arch = _far[_far.size() - 1]


## Reared up out of its hole. slam: 0 to 1, bringing its head down on `aim`. fallen: 0 to 1, dying.
func _neck(hole: Vector3, slam: float, aim: Vector3, shaking: int, fallen: float) -> void:
	_arch_key = []
	var r := fwd.cross(Vector3.UP)
	var up := Vector3.UP
	var p1 := hole + up * 9.0 - fwd * 1.2
	var p2 := hole + up * 20.0 - fwd * 0.6
	var p3 := hole + up * 14.0 + fwd * 7.6
	p2 += r * 0.8 * sin(_t * 0.7 + 0.5)
	p3 += r * 1.6 * sin(_t * 0.7) + up * 0.6 * sin(_t * 1.1)
	if shaking > 0:
		var w := 0.12 if shaking == 1 else 0.8
		p2 += r * w * 0.7 * sin(_t * 21.0 + 1.2)
		p3 += r * w * sin(_t * 21.0) + up * w * 0.5 * sin(_t * 17.0)
	if slam > 0.0:
		var far := Vector2(aim.x - hole.x, aim.z - hole.z).length()
		var back := smoothstep(0.0, 0.4, slam) * (1.0 - smoothstep(0.44, 0.54, slam))
		var hit := pow(clampf((slam - 0.44) / 0.1, 0.0, 1.0), 2.0) * (1.0 - smoothstep(0.74, 1.0, slam))
		p3 = p3.lerp(hole + up * 19.0 - fwd * 1.5, back).lerp(aim + up * 1.9, hit)
		p2 = p2.lerp(hole + up * 13.0 + fwd * far * 0.75, hit)
	if fallen > 0.0:
		var thrash := (1.0 - smoothstep(0.3, 0.45, fallen)) * 2.6
		p2 += r * thrash * 0.7 * sin(_t * 9.0)
		p3 += r * thrash * sin(_t * 9.0 + 0.8) + up * thrash * 1.4 * absf(sin(_t * 6.0))
		var k := pow(smoothstep(0.38, 0.72, fallen), 1.7)
		var e := hole + fwd * 19.0 + r * 3.0
		e.y = float(ground.call(e.x, e.z)) + 1.3
		var m := hole + fwd * 11.0 + r * 1.0
		m.y = float(ground.call(m.x, m.z)) + 1.3
		p1 = p1.lerp(hole + up * 5.0 + fwd * 2.5, k)
		p2 = p2.lerp(m, k)
		p3 = p3.lerp(e, k)
	_set_path(_bezier(hole, p1, p2, p3))
	long = _far[_far.size() - 1]


# ---------------------------------------------------------------- every frame
## st: what ("under", "warn", "leap", "neck", "gone"), hole, yaw, s (leaping: metres its mouth has gone), out (0 to 1: how
## far up it is), slam, aim, shake, fallen, stage, speed
func show_at(st: Dictionary, delta: float) -> void:
	_t += delta
	var hole: Vector3 = st["hole"]
	var yaw: float = st["yaw"]
	fwd = Vector3(-sin(yaw), 0, -cos(yaw))
	var what: String = st["what"]
	var seen := what in ["leap", "neck"]
	var s := -60.0
	if what == "leap":
		set_arch(hole, yaw)
		s = st["s"]
	elif what == "neck":
		_neck(hole, st["slam"], st["aim"], st["shake"], st["fallen"])
		var o: float = st["out"]
		s = lerpf(-4.0, long, o * o * (3.0 - 2.0 * o))
	elif _path.is_empty():
		_neck(hole, 0.0, hole, 0, 0.0)
	for i in N + 1:
		c[i] = _point(s - i * GAP, what == "leap") - Vector3(0, st.get("sink", 0.0), 0)
	var side := fwd.cross(Vector3.UP)
	for i in N:
		var mi: MeshInstance3D = _rings[i]
		var m := (c[i] + c[i + 1]) * 0.5
		var g: float = ground.call(m.x, m.z)
		mi.visible = seen and m.y > g - 2.4 and i > 1
		if mi.visible:
			var u := (i + 0.5) * GAP
			var r := thick(u) * (1.0 + 0.03 * sin(_t * 3.0 - u * 0.9))
			var f := _frame(i, side)
			mi.global_transform = Transform3D(Basis(f[1] * r, f[0], f[2] * r), m)
	var top := _frame(0, side)
	_head.visible = seen and c[0].y > float(ground.call(c[0].x, c[0].z)) - 4.0
	var hb := Basis(top[1], top[0], top[2])
	_head.global_transform = Transform3D(hb, c[0])
	var want := 0.15 + 0.1 * sin(_t * 1.6)
	if what == "leap" or st["shake"] == 2 or st["fallen"] > 0.0:
		want = 1.0
	elif st["slam"] > 0.0:
		want = 1.0 if st["slam"] < 0.52 else 0.1
	_open = move_toward(_open, want, delta * 4.5)
	for i in 4:
		var j: MeshInstance3D = _jaws[i]
		j.visible = _head.visible
		var a := TAU * (i + 0.5) / 4.0
		var o := Vector3(sin(a), 0, cos(a))
		j.global_transform = Transform3D(hb * Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, lerpf(-0.42, 1.0, _open)), c[0] + hb * (o * 1.75 + Vector3(0, 0.05, 0)))
	# the glowing spot on the back of its head
	var h := hold(SPOT, 0.0)
	var beat := 0.5 + 0.5 * sin(_t * (4.0 + 2.5 * int(st["stage"])))
	_spot.visible = seen and st["fallen"] < 0.5
	_lamp.visible = _spot.visible
	_spot.global_transform = Transform3D(Basis(h[2].cross(h[1]), h[1], h[2]).scaled_local(Vector3.ONE * (0.94 + 0.12 * beat)), (h[0] as Vector3) + (h[1] as Vector3) * 0.05)
	_lamp.global_position = (h[0] as Vector3) + (h[1] as Vector3) * 1.4
	_lamp.light_energy = 1.4 + 1.6 * beat
	_spot_mat.emission_energy_multiplier = 1.6 + 2.6 * beat
	_spot_mat.emission = Color(1.0, 0.45, 0.06).lerp(Color(1.0, 0.12, 0.04), int(st["stage"]) / 3.0)
	# under the ground: only a hump, and flying earth
	_mound.visible = what == "warn" or (what == "under" and st["speed"] > 0.5) or (seen and c[mini(N, 12)].y < hole.y)
	var size := 1.0
	if what == "under":
		size = 0.42 + 0.05 * sin(_t * 13.0)
	elif what == "warn":
		size = lerpf(0.35, 1.0, st["out"]) + 0.03 * sin(_t * 31.0)
	_mound.global_transform = Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(size, size * (0.75 if seen else 1.0), size)), hole)
	_dirt.emitting = what == "warn" or (what == "under" and st["speed"] > 0.5) or (what == "neck" and (st["shake"] == 2 or st["out"] < 0.95))
	_dirt.global_position = hole
	_dirt.speed_scale = 1.0


## [towards its mouth, its side, its back] at ring i.
func _frame(i: int, side: Vector3) -> Array:
	var t := c[i] - c[i + 1]
	t = t.normalized() if t.length() > 0.01 else Vector3.UP
	var back := side.cross(t).normalized()
	return [t, t.cross(back), back]


## Where you are if you're clinging to it, u metres back from the mouth: [on its skin, straight out from it, towards its mouth]
func hold(u: float, ang: float) -> Array:
	var x := clampf(u / GAP, 0.0, N - 1.001)
	var i := int(x)
	var side := fwd.cross(Vector3.UP)
	var f := _frame(i, side)
	var g := _frame(mini(i + 1, N - 1), side)
	var k := x - i
	var t: Vector3 = (f[0] as Vector3).lerp(g[0], k).normalized()
	var back: Vector3 = side.cross(t).normalized()
	var out := back * cos(ang) + t.cross(back) * sin(ang)
	return [c[i].lerp(c[i + 1], k) + out * thick(u) * (1.12 if u < 3.6 else 1.0), out, t]


## The nearest place on it to this point: [u, angle].
func nearest(p: Vector3) -> Array:
	var best := INF
	var u := 0.0
	for i in N:
		var d := Geometry3D.get_closest_point_to_segment(p, c[i], c[i + 1]).distance_to(p)
		if d < best:
			best = d
			u = (i + 0.5) * GAP
	var h := hold(u, 0.0)
	var side: Vector3 = (h[2] as Vector3).cross(h[1])
	var o := p - (c[int(u / GAP)] as Vector3)
	return [u, atan2(o.dot(side), o.dot(h[1]))]
