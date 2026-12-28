extends RefCounted
## What the vehicles look like: the buggy and the bike, and the wrecked cars at the side of the track.
## Forward is -z, wheels are "Wheel0".. (front first).

const K := preload("res://scripts/battle/models_mats.gd")
const G := preload("res://scripts/battle/models_ground.gd")
const RUST := Color(0.34, 0.17, 0.08)
const IRON := Color(0.2, 0.19, 0.18)


static func build(kind: String) -> Node3D:
	var root := _buggy() if kind == "buggy" else _bike()
	_dress(root, "goat" if kind == "buggy" else "black")
	return root


## A pickup truck. n: which colour.
static func truck(n: int) -> Node3D:
	var root := Node3D.new()
	var b := K.MB.new()
	var c: Color = [Color(0.36, 0.07, 0.05), Color(0.1, 0.2, 0.24), Color(0.42, 0.36, 0.26), Color(0.13, 0.19, 0.1), Color(0.3, 0.3, 0.31)][n % 5]
	var paint := func(k: float) -> void: b.raw(c * k, 0.5, 0.15)
	paint.call(1.0)
	b.loft([G.sec6(-2.4, 0.46, 0.72, 0.92, 0.88, 0.78), G.sec6(-2.2, 0.42, 0.76, 1.02, 0.93, 0.86), G.sec6(-0.98, 0.42, 0.78, 1.08, 0.93, 0.88)])     # bonnet
	for s: float in [-1.0, 1.0]:
		b.bbox(Vector3(s * 0.88, 0.74, -0.24), Vector3(0.1, 0.64, 1.5), 0.03)             # doors, and the sides of the back
		b.bbox(Vector3(s * 0.9, 0.82, 1.48), Vector3(0.08, 0.5, 1.94), 0.02)
		for z: Array in [[-0.98, -0.6], [0.0, 0.02], [0.5, 0.46]]:
			b.cyl(Vector3(s * 0.86, 1.04, z[0]), Vector3(s * 0.74, 1.66, z[1]), 0.04, 7)
	b.bbox(Vector3(0, 1.7, -0.08), Vector3(1.56, 0.08, 1.16), 0.035)
	b.bbox(Vector3(0, 0.78, 0.5), Vector3(1.76, 0.62, 0.08), 0.02)
	b.bbox(Vector3(0, 0.82, 2.44), Vector3(1.8, 0.5, 0.07), 0.02)
	paint.call(0.75)
	b.bbox(Vector3(0, 0.48, 0), Vector3(1.7, 0.14, 4.7), 0.03)
	b.raw(Color(0.09, 0.12, 0.13), 0.12, 0.3)                                    # glass, cracked
	b.push_at(Vector3(0, 1.36, -0.8), Basis(Vector3.RIGHT, -0.56))
	b.box(Vector3.ZERO, Vector3(1.46, 0.68, 0.015))
	b.pop()
	b.box(Vector3(0, 1.36, 0.5), Vector3(1.42, 0.5, 0.015))
	b.raw(Color(0.5, 0.52, 0.52), 0.3)
	for i in 9:
		var a := TAU * i / 9.0
		var o := Vector3(-0.3, 1.36, -0.82)
		b.cyl(o, o + Vector3(cos(a) * 0.3, sin(a) * 0.24, sin(a) * 0.15), 0.0035, 3)
	b.raw(IRON, 0.5, 0.6)
	b.bbox(Vector3(0, 0.52, -2.46), Vector3(1.86, 0.18, 0.12), 0.03)
	b.bbox(Vector3(0, 0.52, 2.52), Vector3(1.86, 0.16, 0.1), 0.03)
	for i in 5:                                                                  # what's underneath: you see it when it's upside down
		b.box(Vector3(0, 0.4, -1.9 + i * 0.95), Vector3(1.2, 0.06, 0.08))
	b.cyl(Vector3(-0.3, 0.38, -1.4), Vector3(-0.3, 0.36, 2.4), 0.045, 7)
	b.cyl(Vector3(0.1, 0.38, -1.4), Vector3(0.1, 0.38, 1.5), 0.05, 7)
	for z: float in [-1.5, 1.5]:
		b.cyl(Vector3(-0.8, 0.38, z), Vector3(0.8, 0.38, z), 0.05, 7)
	b.sphere(Vector3(0.1, 0.38, 1.5), 0.13, 9, 6)
	b.raw(RUST, 0.9, 0.3)
	b.box(Vector3(0.935, 0.66, 1.2), Vector3(0.012, 0.3, 0.7))
	b.box(Vector3(-0.945, 0.6, -1.5), Vector3(0.012, 0.22, 0.5))
	b.raw(Color(0.03, 0.03, 0.03), 0.8)                                          # claw marks down the door: it didn't crash by itself
	for i in 4:
		b.push_at(Vector3(0.936, 0.8, -0.4 + i * 0.13), Basis(Vector3.RIGHT, 0.35))
		b.box(Vector3.ZERO, Vector3(0.012, 0.46, 0.022))
		b.pop()
	for s: float in [-0.68, 0.68]:
		b.lamp(G.LENS, 0.25 if s > 0.0 else 0.02)
		b.cyl(Vector3(s, 0.76, -2.4), Vector3(s, 0.76, -2.45), 0.11, 12)
		b.lamp(G.RED_LAMP, 0.4)
		b.box(Vector3(s * 1.2, 0.86, 2.49), Vector3(0.12, 0.2, 0.02))
	K.mesh_node(root, "Hull", b.commit("truck%d" % (n % 5)))
	_put_wheels(root, 0.84, 0.4, 0.26, [-1.55, 1.5], 18)
	_dress(root, "goat")
	return root


static func wreck() -> Node3D:
	var root := _car(false)
	for i in 4:                       # two flat tyres, one gone
		var w := root.get_node("Wheel%d" % i) as Node3D
		if i == 1:
			w.queue_free()
		elif i == 2:
			w.position.y -= 0.12
			w.rotation.y = 0.3
	_dress(root, "goat")
	return root


## A tube frame with an engine in the back and big knobbly tyres.
static func _buggy() -> Node3D:
	var root := Node3D.new()
	var b := K.MB.new()
	b.paint(1.0, 0.55, 0.1)
	b.loft([G.sec6(-1.32, 0.42, 0.5, 0.58, 0.24, 0.18), G.sec6(-0.95, 0.36, 0.52, 0.72, 0.42, 0.34), G.sec6(-0.5, 0.34, 0.56, 0.86, 0.56, 0.44)])
	b.bbox(Vector3(0, 0.36, 0.2), Vector3(1.2, 0.08, 1.5), 0.02)
	for s: float in [-1.0, 1.0]:
		b.bbox(Vector3(s * 0.6, 0.5, 0.1), Vector3(0.05, 0.28, 1.1), 0.02)
	b.raw(IRON, 0.5, 0.5)
	for s: float in [-1.0, 1.0]:
		_tube(b, [Vector3(s * 0.5, 0.82, -0.62), Vector3(s * 0.52, 1.5, -0.16), Vector3(s * 0.5, 1.52, 0.5), Vector3(s * 0.55, 0.62, 1.1), Vector3(s * 0.62, 0.4, 0.75)], 0.028)
		_tube(b, [Vector3(s * 0.62, 0.4, -0.6), Vector3(s * 0.62, 0.72, 0.0), Vector3(s * 0.58, 0.78, 0.66)], 0.024)
		b.cyl(Vector3(s * 0.4, 0.44, -0.95), Vector3(s * 0.72, 0.34, -0.95), 0.03, 7)
		b.cyl(Vector3(s * 0.4, 0.44, 0.95), Vector3(s * 0.72, 0.36, 0.95), 0.035, 7)
	b.cyl(Vector3(-0.52, 1.5, -0.16), Vector3(0.52, 1.5, -0.16), 0.028, 7)
	b.cyl(Vector3(-0.5, 1.52, 0.5), Vector3(0.5, 1.52, 0.5), 0.028, 7)
	b.cyl(Vector3(-0.5, 1.52, 0.5), Vector3(0.52, 1.5, -0.16), 0.02, 6)
	_tube(b, [Vector3(-0.4, 0.34, -1.36), Vector3(-0.3, 0.62, -1.46), Vector3(0.3, 0.62, -1.46), Vector3(0.4, 0.34, -1.36)], 0.026)
	b.raw(Color(0.1, 0.1, 0.1), 0.9)
	for x: float in [-0.33, 0.33]:
		b.bbox(Vector3(x, 0.48, 0.18), Vector3(0.44, 0.14, 0.44), 0.05)
		b.push_at(Vector3(x, 0.78, 0.44), Basis(Vector3.RIGHT, 0.18))
		b.bbox(Vector3.ZERO, Vector3(0.42, 0.62, 0.1), 0.04)
		b.pop()
	b.raw(Color(0.34, 0.34, 0.35), 0.4, 0.7)                     # the engine and its pipes
	b.bbox(Vector3(0, 0.62, 0.92), Vector3(0.5, 0.34, 0.42), 0.03)
	for i in 4:
		b.box(Vector3(0, 0.56 + i * 0.07, 0.92), Vector3(0.6, 0.02, 0.36))
	b.raw(RUST, 0.7, 0.4)
	for s: float in [-0.14, 0.14]:
		_tube(b, [Vector3(s, 0.7, 1.1), Vector3(s * 1.4, 0.82, 1.3), Vector3(s * 1.6, 1.06, 1.42)], 0.035)
	b.dark(0.06)
	b.lathe_on(Vector3(-0.33, 0.9, -0.32), Vector3(0, 0.5, 0.86), PackedVector2Array([Vector2(0.14, -0.012), Vector2(0.155, 0.0), Vector2(0.14, 0.012), Vector2(0.13, 0.0)]), 16)
	b.cyl(Vector3(-0.33, 0.9, -0.32), Vector3(-0.33, 0.76, -0.56), 0.016, 6)
	for s: float in [-0.3, 0.3]:
		b.raw(IRON, 0.5, 0.5)
		b.cyl(Vector3(s, 1.6, -0.12), Vector3(s, 1.6, -0.22), 0.085, 12)
		b.lamp(G.LENS, 0.3)
		b.cyl(Vector3(s, 1.6, -0.22), Vector3(s, 1.6, -0.226), 0.072, 12)
	K.mesh_node(root, "Hull", b.commit("buggy"))
	_put_wheels(root, 0.76, 0.34, 0.26, [-0.95, 0.95], 14)
	return root


## A small dirt bike.
static func _bike() -> Node3D:
	var root := Node3D.new()
	var b := K.MB.new()
	b.raw(IRON, 0.45, 0.6)
	_tube(b, [Vector3(0, 0.86, -0.42), Vector3(0, 0.42, -0.16), Vector3(0, 0.36, 0.2), Vector3(0, 0.72, 0.34), Vector3(0, 0.8, -0.32)], 0.025)
	for s: float in [-0.07, 0.07]:
		b.cyl(Vector3(s, 0.98, -0.4), Vector3(s, 0.32, -0.66), 0.022, 8)           # the fork
		b.cyl(Vector3(s, 0.4, 0.14), Vector3(s, 0.32, 0.64), 0.02, 7)
	_tube(b, [Vector3(-0.36, 1.1, -0.26), Vector3(-0.12, 1.03, -0.38), Vector3(0.12, 1.03, -0.38), Vector3(0.36, 1.1, -0.26)], 0.014)
	b.raw(Color(0.05, 0.05, 0.05), 0.9)
	for s: float in [-1.0, 1.0]:
		b.cyl(Vector3(s * 0.24, 1.07, -0.32), Vector3(s * 0.37, 1.1, -0.25), 0.02, 8)
	b.bbox(Vector3(0, 0.84, 0.24), Vector3(0.2, 0.09, 0.72), 0.04)
	b.raw(Color(0.62, 0.16, 0.07), 0.4, 0.1)                     # red tank and mudguards
	b.sphere(Vector3(0, 0.86, -0.18), 0.17, 12, 7, Vector3(0.75, 0.78, 1.35))
	b.push_at(Vector3(0, 0.72, -0.72), Basis(Vector3.RIGHT, 0.22))
	b.bbox(Vector3.ZERO, Vector3(0.13, 0.03, 0.5), 0.012)
	b.pop()
	b.push_at(Vector3(0, 0.82, 0.74), Basis(Vector3.RIGHT, -0.22))
	b.bbox(Vector3.ZERO, Vector3(0.14, 0.03, 0.42), 0.012)
	b.pop()
	b.bbox(Vector3(0, 1.0, -0.5), Vector3(0.2, 0.22, 0.05), 0.02)
	b.raw(Color(0.4, 0.4, 0.41), 0.35, 0.8)
	b.bbox(Vector3(0, 0.46, 0.02), Vector3(0.22, 0.3, 0.32), 0.03)
	for i in 4:
		b.box(Vector3(0, 0.52 + i * 0.045, -0.02), Vector3(0.27, 0.014, 0.24))
	_tube(b, [Vector3(0.1, 0.56, -0.14), Vector3(0.15, 0.36, -0.1), Vector3(0.15, 0.42, 0.3), Vector3(0.15, 0.62, 0.72)], 0.028)
	b.cyl(Vector3(-0.24, 0.36, 0.1), Vector3(0.24, 0.36, 0.1), 0.014, 6)
	b.lamp(G.LENS, 0.3)
	b.cyl(Vector3(0, 1.0, -0.525), Vector3(0, 1.0, -0.54), 0.07, 12)
	K.mesh_node(root, "Hull", b.commit("bike"))
	var i := 0
	for z: float in [-0.66, 0.64]:
		var t := K.MB.new()
		t.rubber()
		var R := 0.32
		t.lathe_on(Vector3.ZERO, Vector3.RIGHT, PackedVector2Array([Vector2(R - 0.07, -0.04), Vector2(R - 0.02, -0.05), Vector2(R, -0.02), Vector2(R, 0.02), Vector2(R - 0.02, 0.05), Vector2(R - 0.07, 0.04), Vector2(R - 0.07, -0.04)]), 20)
		for j in 20:
			var a := TAU * j / 20.0
			t.push_at(Vector3(0, cos(a) * R, sin(a) * R), Basis(Vector3.RIGHT, a))
			t.box(Vector3.ZERO, Vector3(0.08, 0.025, 0.035))
			t.pop()
		t.raw(Color(0.55, 0.55, 0.55), 0.3, 0.8)
		t.cyl(Vector3(-0.05, 0, 0), Vector3(0.05, 0, 0), 0.035, 9)
		for j in 12:
			var a := TAU * j / 12.0
			t.cyl(Vector3(0.03 if j % 2 == 0 else -0.03, 0, 0), Vector3(0, cos(a) * (R - 0.06), sin(a) * (R - 0.06)), 0.005, 3, false)
		var n := K.node(root, "Wheel%d" % i, Vector3(0, R, z))
		K.mesh_node(n, "Tyre", t.commit("biketyre"))
		i += 1
	return root


static func _dress(n: Node, camo: String) -> void:
	if n is MeshInstance3D and (n as MeshInstance3D).mesh:
		var mi := n as MeshInstance3D
		var kinds: PackedStringArray = mi.mesh.get_meta("kinds", PackedStringArray())
		for i in kinds.size():
			mi.set_surface_override_material(i, K.for_kind(kinds[i], camo, -1, "ground"))
	for c in n.get_children():
		_dress(c, camo)


static func _put_wheels(root: Node3D, half_w: float, r: float, w: float, zs: Array, lugs: int) -> void:
	var i := 0
	for z: float in zs:
		for s: float in [-1.0, 1.0]:
			var b := K.MB.new()
			G.tyre(b, r, w, r * 0.55, s < 0.0, lugs)
			var n := K.node(root, "Wheel%d" % i, Vector3(s * half_w, r, z))
			K.mesh_node(n, "Tyre", b.commit("tyre"))
			i += 1


static func _tube(b, pts: Array, r: float) -> void:
	for i in pts.size() - 1:
		b.cyl(pts[i], pts[i + 1], r, 7)
		b.sphere(pts[i + 1], r, 6, 4)


## An old estate car: no glass left, bars welded over the holes.
static func _car(sealed: bool) -> Node3D:
	var root := Node3D.new()
	var b := K.MB.new()
	b.paint(1.0, 0.6, 0.2)
	b.bbox(Vector3(0, 0.36, 0), Vector3(1.66, 0.16, 4.1), 0.04)                                          # floor
	b.loft([G.sec6(-2.12, 0.34, 0.62, 0.78, 0.82, 0.72), G.sec6(-1.95, 0.32, 0.66, 0.9, 0.87, 0.8), G.sec6(-0.82, 0.32, 0.68, 0.98, 0.87, 0.82)])     # bonnet
	for s: float in [-1.0, 1.0]:                                                                           # sides
		b.bbox(Vector3(s * 0.83, 0.68, 0.64), Vector3(0.09, 0.62, 2.94), 0.03)
		for z: Array in [[-0.8, -0.42], [0.42, 0.42], [1.28, 1.28], [2.06, 1.92]]:                            # pillars
			b.cyl(Vector3(s * 0.82, 0.96, z[0]), Vector3(s * 0.7, 1.43, z[1]), 0.032, 7)
	b.bbox(Vector3(0, 0.68, 2.08), Vector3(1.66, 0.62, 0.09), 0.03)
	b.bbox(Vector3(0, 1.46, 0.75), Vector3(1.46, 0.06, 2.42), 0.03)                                         # roof
	b.bbox(Vector3(0, 0.86, -0.72), Vector3(1.58, 0.22, 0.24), 0.04)                                        # dashboard
	b.raw(Color(0.24, 0.18, 0.13), 0.95)
	for z: float in [0.08, 0.92]:
		for x: float in [-0.38, 0.38]:
			b.bbox(Vector3(x, 0.54, z), Vector3(0.56, 0.16, 0.5), 0.05)
			b.bbox(Vector3(x, 0.86, z + 0.28), Vector3(0.54, 0.56, 0.12), 0.05)
	b.dark(0.06)
	b.lathe_on(Vector3(-0.38, 0.98, -0.5), Vector3(0, 0.35, 0.94), PackedVector2Array([Vector2(0.16, -0.012), Vector2(0.176, 0.0), Vector2(0.16, 0.012), Vector2(0.15, 0.0)]), 16)
	b.raw(RUST, 0.9, 0.3)                                                                                  # a different car's door, a patched bonnet
	b.box(Vector3(0.885, 0.7, 0.0), Vector3(0.012, 0.5, 0.82))
	b.box(Vector3(-0.2, 0.975, -1.3), Vector3(0.6, 0.012, 0.6))
	b.raw(IRON, 0.5, 0.6)
	for i in 4:
		b.cyl(Vector3(-0.6 + i * 0.4, 0.97, -0.78), Vector3(-0.52 + i * 0.35, 1.42, -0.46), 0.012, 5)          # bars over the windscreen
	b.bbox(Vector3(0, 0.46, -2.16), Vector3(1.66, 0.16, 0.1), 0.03)
	b.bbox(Vector3(0, 0.46, 2.16), Vector3(1.66, 0.16, 0.1), 0.03)
	_tube(b, [Vector3(-0.66, 1.52, 0.0), Vector3(0.66, 1.52, 0.0), Vector3(0.66, 1.52, 1.7), Vector3(-0.66, 1.52, 1.7), Vector3(-0.66, 1.52, 0.0)], 0.018)      # roof rack
	for s: float in [-0.62, 0.62]:
		b.lamp(G.LENS, 0.08)
		b.cyl(Vector3(s, 0.66, -2.08), Vector3(s, 0.66, -2.14), 0.09, 12)
		b.lamp(G.RED_LAMP, 0.12)
		b.box(Vector3(s, 0.72, 2.13), Vector3(0.18, 0.1, 0.02))
	if sealed:                                                                                             # sheet plastic and tape
		b.raw(Color(0.5, 0.52, 0.46), 0.25, 0.1)
		for s: float in [-1.0, 1.0]:
			b.push_at(Vector3(s * 0.765, 1.19, 0.72), Basis(Vector3.BACK, s * 0.25))
			b.box(Vector3.ZERO, Vector3(0.01, 0.46, 2.3))
			b.pop()
		b.raw(IRON, 0.6, 0.4)
		b.cyl(Vector3(0.5, 1.5, 0.3), Vector3(0.5, 1.72, 0.3), 0.12, 12)
	K.mesh_node(root, "Hull", b.commit("car"))
	_put_wheels(root, 0.76, 0.33, 0.2, [-1.36, 1.36], 16)
	return root
