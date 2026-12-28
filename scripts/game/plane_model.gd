extends Node3D
## What the old bush plane looks like: a high wing, two engines, fat tyres, and everything that's wrong with it. show_state()
## says what's been mended. Forward is -z; the wheels stand on y = 0. Sizes are in metres.

const GD := preload("res://scripts/data/game_data.gd")
const K := preload("res://scripts/battle/models_mats.gd")
const G := preload("res://scripts/battle/models_ground.gd")
const Car := preload("res://scripts/game/car_models.gd")
const CREAM := Color(0.6, 0.57, 0.47)
const RED := Color(0.5, 0.11, 0.05)
const IRON := Color(0.16, 0.16, 0.16)
const RUST := Color(0.31, 0.15, 0.07)
const ENGINE := Vector3(2.25, 2.14, -1.3)          # the middle of the right one
const HUB := -2.42
## Where the holes are, and which way they face.
const HOLES := [[Vector3(0.675, 1.15, -3.05), Vector3(1, 0, -0.17)], [Vector3(0.79, 1.12, 0.75), Vector3(1, 0, 0)], [Vector3(-0.6, 1.5, 2.45), Vector3(-1, 0.05, 0.17)], [Vector3(-0.79, 1.12, -1.75), Vector3(-1, 0, 0)], [Vector3(4.1, 2.44, -0.75), Vector3(0, -1, 0)]]
const BATTERY := Vector3(-0.67, 1.13, -3.05)
const DOOR := Vector3(-0.8, 1.3, -0.1)
const SEATS := [Vector3(-0.36, 1.06, -1.42), Vector3(0.36, 1.06, -1.42), Vector3(-0.36, 1.06, -0.3), Vector3(0.36, 1.06, -0.3)]

var spin := [0.0, 0.0]            # how fast each propeller's going round (0 to 1)
var _props: Array = []
var _discs: Array = []
var _bent: Array = []
var _holes: Array = []
var _patches: Array = []
var _open: Array = []             # engines with their covers off
var _shut: Array = []
var _cells: Array = []
var _hatch: Node3D
var _lids: Array = []
var _lamp: SpotLight3D
var _dash: Node3D
var _a := [0.0, 1.3]


func _init() -> void:
	var b := K.MB.new()
	b.dirt = 0.7
	b.dirt_top = 1.9
	_body(b)
	_inside(b)
	_wings(b)
	_tail(b)
	_legs(b)
	K.mesh_node(self, "Hull", b.commit("plane"))
	var g := K.MB.new()
	g.use("canopy")
	_glass(g)
	var gm := K.mesh_node(self, "Glass", g.commit("planeglass"))
	gm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in 3:
		var w := K.MB.new()
		var r: float = [0.42, 0.42, 0.33][i]
		G.tyre(w, r, 0.3 if i < 2 else 0.22, r * 0.42, i == 0, 16)
		var n := K.node(self, "Wheel%d" % i, [Vector3(-1.32, 0.42, 0.42), Vector3(1.32, 0.42, 0.42), Vector3(0, 0.33, -3.05)][i])
		K.mesh_node(n, "Tyre", w.commit("planetyre%d" % i))
	for i in 2:
		_engine(i)
	for i in HOLES.size():
		_hole(i)
	_battery()
	_letters()
	Car._dress(self, "goat")
	for d: MeshInstance3D in _discs:                                  # (after _dress: this one has its own look)
		d.material_override = _blur()
	_lamp = SpotLight3D.new()
	_lamp.position = Vector3(0, 1.2, -4.3)
	_lamp.rotation.x = -0.12
	_lamp.light_color = Color(1.0, 0.94, 0.8)
	_lamp.light_energy = 9.0
	_lamp.spot_range = 60.0
	_lamp.spot_angle = 24.0
	_lamp.light_volumetric_fog_energy = 1.5
	_lamp.visible = false
	add_child(_lamp)


## A rounded box of a ring: half width, bottom, top.
static func _ring(z: float, w: float, y0: float, y1: float, e := 3.4, n := 18) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in n:
		var a := TAU * (i + 0.5) / n
		var c := cos(a)
		var s := sin(a)
		out.append(Vector3(w * signf(c) * pow(absf(c), 2.0 / e), (y0 + y1) * 0.5 + (y1 - y0) * 0.5 * signf(s) * pow(absf(s), 2.0 / e), z))
	return out


func _body(b) -> void:
	b.raw(CREAM, 0.5, 0.1)
	b.loft([_ring(-4.3, 0.16, 1.16, 1.46, 2.2), _ring(-4.18, 0.36, 0.98, 1.6, 2.4), _ring(-3.7, 0.57, 0.84, 1.7, 2.8), _ring(-3.1, 0.68, 0.77, 1.75, 3.2), _ring(-2.6, 0.75, 0.73, 1.79, 4.0)], true, true, true)
	b.loft([_ring(1.5, 0.76, 0.73, 2.38, 4.0), _ring(2.4, 0.62, 0.9, 2.24, 3.2), _ring(3.8, 0.4, 1.2, 2.06, 2.8), _ring(5.6, 0.13, 1.56, 1.92, 2.4)], true, true, true)
	for s: float in [-1.0, 1.0]:                                      # the sides below the windows, and what holds the roof up
		b.bbox(Vector3(s * 0.755, 1.14, -0.55), Vector3(0.05, 0.84, 4.12), 0.015)
		b.bbox(Vector3(s * 0.745, 1.58, -0.55), Vector3(0.07, 0.06, 4.1), 0.02)
		for p: Array in [[-2.56, -1.86], [-0.86, -0.84], [0.42, 0.42]]:
			b.push_at(Vector3(s * 0.735, 1.58, p[0]), Basis.IDENTITY)
			b.cyl(Vector3.ZERO, Vector3(-s * 0.07, 0.78, float(p[1]) - float(p[0])), 0.036, 8)
			b.pop()
		b.bbox(Vector3(s * 0.71, 1.95, 1.38), Vector3(0.06, 0.84, 0.3), 0.02)
		b.bbox(Vector3(s * 0.68, 2.33, -0.2), Vector3(0.07, 0.1, 3.44), 0.03)
	b.bbox(Vector3(0, 2.4, -0.2), Vector3(1.4, 0.07, 3.5), 0.03)
	b.cyl(Vector3(0, 1.77, -2.6), Vector3(0, 2.36, -1.88), 0.026, 7)
	b.bbox(Vector3(0, 2.36, -1.9), Vector3(1.36, 0.06, 0.08), 0.02)
	b.bbox(Vector3(0, 0.74, -0.55), Vector3(1.5, 0.08, 4.12), 0.03)
	b.bbox(Vector3(0, 1.16, -2.6), Vector3(1.54, 0.9, 0.07), 0.03)
	b.raw(RED, 0.5, 0.1)                                              # the stripe, faded
	for s: float in [-1.0, 1.0]:
		b.box(Vector3(s * 0.783, 1.34, -0.55), Vector3(0.008, 0.13, 4.1))
		b.box(Vector3(s * 0.783, 1.23, -0.55), Vector3(0.008, 0.035, 4.1))
	b.loft([_ring(-4.31, 0.13, 1.18, 1.44, 2.2), _ring(-4.2, 0.35, 0.99, 1.59, 2.4), _ring(-4.08, 0.42, 0.94, 1.63, 2.5)], true, false, true)
	b.raw(IRON, 0.7, 0.3)                                             # the doors, their hinges and handles
	for s: float in [-1.0, 1.0]:
		for z: float in ([-0.8, 0.36] if s < 0.0 else [-2.3, -1.0]):
			b.box(Vector3(s * 0.782, 1.12, z), Vector3(0.006, 0.8, 0.014))
		b.box(Vector3(s * 0.782, 0.73, -0.22 if s < 0.0 else -1.65), Vector3(0.006, 0.014, 1.16))
		b.bbox(Vector3(s * 0.795, 1.4, 0.24 if s < 0.0 else -1.12), Vector3(0.03, 0.035, 0.15), 0.01)
	b.cyl(Vector3(-0.95, 0.42, -0.32), Vector3(-0.95, 0.42, 0.12), 0.022, 7)          # a step up to the door
	for z: float in [-0.28, 0.08]:
		b.cyl(Vector3(-0.95, 0.42, z), Vector3(-0.7, 0.75, z), 0.016, 6)
	b.raw(RUST, 0.95, 0.1)
	for e: Array in [[Vector3(0.784, 0.9, -1.4), Vector3(0.006, 0.2, 0.46)], [Vector3(-0.784, 0.86, 0.9), Vector3(0.006, 0.16, 0.6)], [Vector3(0.784, 0.84, 1.0), Vector3(0.006, 0.12, 0.7)]]:
		b.box(e[0], e[1])
	b.raw(Color(0.21, 0.23, 0.1), 1.0)                                # moss: it's been here for years
	for i in 9:
		b.sphere(Vector3(0.5 * sin(i * 2.4), 2.43, -1.2 + i * 0.3), 0.1 + 0.05 * absf(sin(i * 1.7)), 7, 4, Vector3(1.4, 0.18, 1.0))
	b.lamp(G.LENS, 0.15)
	b.cyl(Vector3(0, 1.2, -4.29), Vector3(0, 1.2, -4.33), 0.07, 12)


func _inside(b) -> void:
	b.raw(Color(0.17, 0.14, 0.11), 0.95)
	b.box(Vector3(0, 0.8, -0.55), Vector3(1.44, 0.03, 4.0))
	for s: Vector3 in SEATS:
		b.raw(Color(0.24, 0.13, 0.08), 0.85)
		b.bbox(Vector3(s.x, 0.99, s.z + 0.02), Vector3(0.5, 0.14, 0.5), 0.05)
		b.push_at(Vector3(s.x, 1.35, s.z + 0.31), Basis(Vector3.RIGHT, 0.12))
		b.bbox(Vector3.ZERO, Vector3(0.48, 0.72, 0.11), 0.05)
		b.pop()
		b.raw(IRON, 0.6, 0.5)
		b.bbox(Vector3(s.x, 0.87, s.z), Vector3(0.4, 0.1, 0.4), 0.02)
	b.raw(Color(0.09, 0.09, 0.09), 0.8)                                # the dashboard
	b.push_at(Vector3(0, 1.57, -2.28), Basis(Vector3.RIGHT, -0.12))
	b.bbox(Vector3.ZERO, Vector3(1.4, 0.44, 0.1), 0.03)
	b.pop()
	b.bbox(Vector3(0, 1.8, -2.42), Vector3(1.42, 0.05, 0.4), 0.02)
	b.bbox(Vector3(0, 1.2, -2.36), Vector3(0.24, 0.8, 0.2), 0.03)
	for i in 11:
		var x := -0.58 + (i % 6) * 0.17 + (0.09 if i > 5 else 0.0) + (0.12 if i % 6 > 2 else 0.0)
		var o := Vector3(x, 1.67 - 0.16 * float(i / 6), -2.232 + 0.02 * float(i / 6))
		b.raw(Color(0.3, 0.3, 0.3), 0.4, 0.6)
		b.cyl(o, o + Vector3(0, 0, 0.016), 0.066, 14)
		b.raw(Color(0.5, 0.48, 0.38), 0.7, 0.0, 0.03)
		b.cyl(o + Vector3(0, 0, 0.012), o + Vector3(0, 0, 0.02), 0.055, 14)
		b.raw(Color(0.35, 0.03, 0.02), 0.6)
		b.push_at(o + Vector3(0, 0, 0.023), Basis(Vector3.BACK, i * 1.3))
		b.box(Vector3(0, 0.02, 0), Vector3(0.008, 0.05, 0.004))
		b.pop()
	b.raw(IRON, 0.5, 0.4)
	for x: float in [-0.36, 0.36]:                                     # two wheels to steer with
		b.cyl(Vector3(x, 1.5, -2.24), Vector3(x, 1.48, -1.98), 0.018, 7)
		b.bbox(Vector3(x, 1.48, -1.97), Vector3(0.24, 0.035, 0.03), 0.01)
		for s: float in [-0.12, 0.12]:
			b.bbox(Vector3(x + s, 1.53, -1.97), Vector3(0.032, 0.14, 0.035), 0.012)
	for i in 4:                                                        # the throttles
		var x := -0.075 + i * 0.05
		b.raw(IRON, 0.5, 0.5)
		b.cyl(Vector3(x, 1.4, -2.22), Vector3(x, 1.46, -2.08), 0.009, 5)
		b.raw([RED, RED, Color(0.1, 0.2, 0.35), Color(0.1, 0.2, 0.35)][i], 0.5)
		b.sphere(Vector3(x, 1.47, -2.07), 0.022, 8, 5)
	b.raw(Color(0.3, 0.23, 0.15), 0.95)                                # sacks and a box at the back
	b.bbox(Vector3(0.36, 1.0, 0.95), Vector3(0.55, 0.42, 0.6), 0.03)
	b.raw(Color(0.33, 0.31, 0.25), 1.0)
	b.sphere(Vector3(-0.3, 0.98, 0.95), 0.3, 9, 6, Vector3(1.0, 0.7, 1.2))
	b.raw(Color(0.2, 0.17, 0.13), 0.95)                                # the ceiling, and a strap hanging from it
	b.box(Vector3(0, 2.355, -0.2), Vector3(1.32, 0.012, 3.3))
	b.cyl(Vector3(0.45, 2.35, 0.2), Vector3(0.47, 2.08, 0.22), 0.012, 5)


func _wings(b) -> void:
	var foil := PackedVector2Array([Vector2(-0.82, 0.0), Vector2(-0.74, 0.085), Vector2(-0.5, 0.15), Vector2(-0.1, 0.16), Vector2(0.4, 0.09), Vector2(0.86, 0.01), Vector2(0.86, -0.012), Vector2(0.3, -0.035), Vector2(-0.4, -0.06), Vector2(-0.74, -0.05)])
	for s: float in [-1.0, 1.0]:
		var rings: Array = []
		for e: Array in [[0.0, 1.0, 0.0], [3.0, 1.0, 0.045], [6.2, 0.84, 0.13], [6.62, 0.66, 0.155], [6.75, 0.35, 0.17]]:
			var ring := PackedVector3Array()
			for p in foil:
				ring.append(Vector3(s * float(e[0]), 2.5 + float(e[2]) + p.y * float(e[1]), -0.75 + (p.x - 0.1) * float(e[1]) + 0.1))
			rings.append(ring)
		b.raw(CREAM * 0.97, 0.55, 0.1)
		b.loft(rings.slice(0, 3), true, false)
		b.raw(RED, 0.5, 0.1)
		b.loft(rings.slice(2), false, true)
		b.raw(CREAM * 0.55, 0.8)                                         # the flaps
		for e: Array in [[1.4, 1.35], [4.4, 3.1]]:
			b.box(Vector3(s * float(e[0]), 2.585 + float(e[0]) * 0.012, -0.24), Vector3(float(e[1]), 0.006, 0.018))
			b.box(Vector3(s * (float(e[0]) + float(e[1]) * 0.5), 2.565 + float(e[0]) * 0.012, -0.03), Vector3(0.018, 0.02, 0.4))
		b.raw(CREAM * 0.8, 0.5, 0.2)                                     # the strut
		for z: float in [-1.02, -0.52]:
			b.cyl(Vector3(s * 0.77, 0.86, -0.8), Vector3(s * 3.45, 2.5, z), 0.035, 8)
		b.raw(RUST, 0.95, 0.1)
		b.box(Vector3(s * 1.2, 2.655, -0.9), Vector3(0.7, 0.01, 0.5))
		b.lamp(Color(0.9, 0.1, 0.05) if s < 0.0 else Color(0.1, 0.8, 0.3), 0.5)
		b.sphere(Vector3(s * 6.74, 2.67, -0.9), 0.05, 8, 5)
	b.raw(Color(0.21, 0.23, 0.1), 1.0)
	for i in 9:
		b.sphere(Vector3(-5.0 + i * 1.2, 2.62, -0.7 + 0.3 * sin(i * 2.7)), 0.12 + 0.07 * absf(sin(i * 1.9)), 7, 4, Vector3(1.5, 0.16, 1.0))


func _tail(b) -> void:
	b.raw(CREAM, 0.5, 0.1)
	b.stack_x(PackedVector2Array([Vector2(3.9, 2.0), Vector2(4.55, 2.35), Vector2(5.0, 3.35), Vector2(5.42, 3.4), Vector2(5.38, 1.8), Vector2(4.6, 1.8)]), [[-0.045, 0.02], [-0.03, 0.0], [0.03, 0.0], [0.045, 0.02]])
	b.raw(RED, 0.5, 0.1)
	b.stack_x(PackedVector2Array([Vector2(5.44, 3.4), Vector2(5.72, 3.38), Vector2(5.86, 1.86), Vector2(5.4, 1.8)]), [[-0.03, 0.01], [0.0, 0.0], [0.03, 0.01]])
	for s: float in [-1.0, 1.0]:
		b.raw(CREAM * 0.97, 0.5, 0.1)
		b.stack_y(PackedVector2Array([Vector2(s * 0.1, 4.6), Vector2(s * 2.1, 4.85), Vector2(s * 2.2, 5.3), Vector2(s * 0.1, 5.34)]), [[1.77, 0.02], [1.8, 0.0], [1.84, 0.02]])
		b.raw(RED, 0.5, 0.1)
		b.stack_y(PackedVector2Array([Vector2(s * 0.16, 5.36), Vector2(s * 2.2, 5.32), Vector2(s * 2.14, 5.66), Vector2(s * 0.2, 5.72)]), [[1.785, 0.01], [1.805, 0.0], [1.825, 0.01]])


func _legs(b) -> void:
	b.raw(CREAM * 0.7, 0.5, 0.3)
	for s: float in [-1.0, 1.0]:
		b.cyl(Vector3(s * 0.6, 0.8, 0.34), Vector3(s * 1.2, 0.44, 0.42), 0.05, 8)
		b.cyl(Vector3(s * 0.6, 0.8, 0.0), Vector3(s * 1.18, 0.44, 0.38), 0.032, 7)
		b.raw(IRON, 0.5, 0.6)
		b.cyl(Vector3(s * 1.12, 0.42, 0.42), Vector3(s * 1.44, 0.42, 0.42), 0.05, 9)
		b.raw(CREAM * 0.7, 0.5, 0.3)
	b.cyl(Vector3(0, 0.95, -3.2), Vector3(0, 0.62, -3.1), 0.06, 9)
	b.raw(IRON, 0.4, 0.7)
	for s: float in [-0.15, 0.15]:
		b.cyl(Vector3(s, 0.68, -3.1), Vector3(s, 0.33, -3.05), 0.026, 7)
	b.bbox(Vector3(0, 0.69, -3.1), Vector3(0.36, 0.07, 0.1), 0.02)
	b.cyl(Vector3(-0.17, 0.33, -3.05), Vector3(0.17, 0.33, -3.05), 0.03, 8)


func _glass(g) -> void:
	g.col = Color(1, 1, 1, 1)
	for s: float in [-1.0, 1.0]:
		g.plate(PackedVector3Array([Vector3(s * 0.74, 1.78, -2.58), Vector3(s * 0.02, 1.78, -2.62), Vector3(s * 0.02, 2.36, -1.9), Vector3(s * 0.66, 2.34, -1.88)]), 0.008)
		for e: Array in [[-2.5, -1.84, -0.9, -0.88], [-0.82, -0.8, 0.38, 0.38], [0.46, 0.46, 1.24, 1.24]]:
			g.plate(PackedVector3Array([Vector3(s * 0.742, 1.6, e[0]), Vector3(s * 0.742, 1.6, e[2]), Vector3(s * 0.672, 2.3, e[3]), Vector3(s * 0.672, 2.3, e[1])]), 0.008)


# ---------------------------------------------------------------- the engines
func _engine(i: int) -> void:
	var s := -1.0 if i == 0 else 1.0
	var o := Vector3(s * ENGINE.x, ENGINE.y, 0)
	var n := K.node(self, "Engine%d" % i, o)
	var b := K.MB.new()
	b.dirt = 0.5
	b.dirt_top = 9.0
	b.raw(CREAM * 0.94, 0.5, 0.12)
	b.lathe_on(Vector3(0, 0, 0.35), Vector3.FORWARD, PackedVector2Array([Vector2(0, 0), Vector2(0.14, 0.03), Vector2(0.3, 0.55), Vector2(0.4, 1.15), Vector2(0.4, 1.55)]), 18, true)
	b.lathe_on(Vector3(0, 0, -1.95), Vector3.FORWARD, PackedVector2Array([Vector2(0.4, 0), Vector2(0.41, 0.12), Vector2(0.37, 0.3), Vector2(0.3, 0.38), Vector2(0.24, 0.36)]), 18, true)
	b.raw(RED, 0.5, 0.1)
	b.lathe_on(Vector3(0, 0, -1.99), Vector3.FORWARD, PackedVector2Array([Vector2(0.413, 0), Vector2(0.418, 0.05), Vector2(0.413, 0.1)]), 18, true)
	b.raw(IRON * 0.5, 0.9)
	b.cyl(Vector3(0, 0, -2.2), Vector3(0, 0, -2.3), 0.27, 16)
	b.bbox(Vector3(0, 0.36, -0.7), Vector3(0.16, 0.4, 0.9), 0.04)
	b.raw(RUST, 0.8, 0.3)                                             # the exhaust, and soot behind it
	b.cyl(Vector3(s * -0.2, -0.32, -1.5), Vector3(s * -0.27, -0.4, -0.9), 0.05, 8)
	b.raw(Color(0.05, 0.045, 0.04), 1.0)
	b.box(Vector3(s * -0.2, -0.33, -0.55), Vector3(0.1, 0.02, 0.6))
	K.mesh_node(n, "Cover", b.commit("planeengine"))
	b = K.MB.new()                                                       # the pointed bit in front goes round too, but you can't see that
	b.raw(RED, 0.4, 0.1)
	b.lathe_on(Vector3(0, 0, HUB + 0.1), Vector3.FORWARD, PackedVector2Array([Vector2(0.15, 0), Vector2(0.15, 0.08), Vector2(0.11, 0.2), Vector2(0.0, 0.3)]), 14, true)
	K.mesh_node(n, "Point", b.commit("planepoint"))
	# what's under the covers: you see it until it's mended
	var shut := K.node(n, "Shut")
	b = K.MB.new()
	b.dirt = 0.5
	b.dirt_top = 9.0
	b.raw(CREAM * 0.94, 0.5, 0.12)
	b.lathe_on(Vector3(0, 0, -1.2), Vector3.FORWARD, PackedVector2Array([Vector2(0.4, 0), Vector2(0.4, 0.75)]), 18, true)
	b.raw(Color(0.34, 0.35, 0.34), 0.6, 0.5)                             # (one bit is a new sheet of tin)
	b.push_at(Vector3(s * 0.375, 0.06, -1.55), Basis(Vector3.BACK, s * 0.12))
	b.bbox(Vector3.ZERO, Vector3(0.05, 0.42, 0.56), 0.012)
	b.raw(Color(0.12, 0.12, 0.12), 0.5, 0.7)
	for y: float in [-0.17, 0.17]:
		for z: float in [-0.23, 0.0, 0.23]:
			b.sphere(Vector3(s * 0.027, y, z), 0.018, 6, 4)
	b.pop()
	K.mesh_node(shut, "Tin", b.commit("planeshut"))
	var open := K.node(n, "Open")
	b = K.MB.new()
	b.raw(Color(0.05, 0.045, 0.04), 0.95)
	b.cyl(Vector3(0, 0, -1.95), Vector3(0, 0, -1.2), 0.17, 12)
	b.raw(Color(0.3, 0.29, 0.27), 0.5, 0.7)
	for k in 7:                                                          # a star of cylinders with cooling fins
		var a := TAU * k / 7.0
		var d := Vector3(cos(a), sin(a), 0)
		for j in 5:
			b.cyl(d * (0.17 + j * 0.036) + Vector3(0, 0, -1.6), d * (0.185 + j * 0.036) + Vector3(0, 0, -1.6), 0.1, 9)
		b.cyl(d * 0.15 + Vector3(0, 0, -1.6), d * 0.35 + Vector3(0, 0, -1.6), 0.075, 9)
	b.raw(RUST, 0.8, 0.4)
	Car._tube(b, [Vector3(0.1, 0.2, -1.3), Vector3(s * 0.34, 0.1, -1.36), Vector3(s * 0.38, -0.2, -1.5), Vector3(s * 0.2, -0.46, -1.4)], 0.022)
	for k in 3:                                                          # wires hanging out
		b.raw([RED, Color(0.6, 0.5, 0.1), Color(0.05, 0.05, 0.05)][k], 0.7)
		Car._tube(b, [Vector3(s * 0.2, 0.05 - k * 0.06, -1.75 + k * 0.2), Vector3(s * 0.42, -0.16, -1.72 + k * 0.17), Vector3(s * (0.4 + k * 0.03), -0.6 - k * 0.09, -1.66 + k * 0.12)], 0.011)
	b.raw(CREAM * 0.9, 0.6, 0.1)                                         # its cover hangs by one hinge
	b.push_at(Vector3(s * 0.44, -0.4, -1.5), Basis(Vector3.BACK, s * -0.35) * Basis(Vector3.RIGHT, 0.3))
	b.lathe_on(Vector3(s * -0.36, 0.0, 0.32), Vector3.FORWARD, PackedVector2Array([Vector2(0.38, 0), Vector2(0.4, 0.3), Vector2(0.38, 0.62)]), 5, true, 38.0, [], 0.0)
	b.pop()
	b.raw(Color(0.02, 0.018, 0.015), 0.35)                               # oil
	b.box(Vector3(0, -0.41, -0.95), Vector3(0.16, 0.012, 0.7))
	K.mesh_node(open, "Guts", b.commit("planeguts%d" % i))
	_open.append(open)
	_shut.append(shut)
	# the propeller: a good one, a bent one, and a blur for when it's going round
	for bent: bool in [false, true]:
		var p := K.node(n, "Bent" if bent else "Prop", Vector3(0, 0, HUB))
		b = K.MB.new()
		for k in 2:
			var side := 1.0 if k == 0 else -1.0
			b.raw(IRON, 0.45, 0.4)
			var rings: Array = []
			for e: Array in [[0.1, 0.05, 0.03, 0.9], [0.3, 0.085, 0.022, 0.7], [0.62, 0.09, 0.016, 0.42], [0.92, 0.07, 0.012, 0.28], [1.0, 0.03, 0.006, 0.25]]:
				var up: float = e[0]
				var back := 0.0
				if bent and k == 0 and up > 0.5:                                # (it hit something once)
					back = (up - 0.5) * 0.9
					up = 0.5 + (up - 0.5) * 0.45
				var c := Vector3(0, up * side, back)
				var t := Vector3(cos(float(e[3])), 0, sin(float(e[3]))) * float(e[1])
				var f := Vector3(-sin(float(e[3])), 0, cos(float(e[3]))) * float(e[2])
				rings.append(PackedVector3Array([c - t, c + f, c + t, c - f]))
			b.loft(rings.slice(0, 4))
			b.raw(Color(0.62, 0.5, 0.1), 0.5)
			b.loft(rings.slice(3))
		K.mesh_node(p, "Blades", b.commit("planeprop"))
		if bent:
			p.rotation.z = 0.5 + i * 0.9
			_bent.append(p)
		else:
			_props.append(p)
	b = K.MB.new()
	b.lathe_on(Vector3(0, 0, HUB), Vector3.FORWARD, PackedVector2Array([Vector2(0.14, 0), Vector2(1.0, 0.0)]), 28, false)
	var disc := K.mesh_node(n, "Disc", b.commit("planedisc"))
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_discs.append(disc)


static var _blur_mat: ShaderMaterial

## A propeller that's going too fast to see.
static func _blur() -> ShaderMaterial:
	if _blur_mat == null:
		_blur_mat = ShaderMaterial.new()
		var sh := Shader.new()
		sh.code = """shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled, specular_disabled;
instance uniform float fast = 0.0;
varying vec3 at;
void vertex() { at = VERTEX; }
void fragment() {
	float r = length(at.xy);
	float a = atan(at.y, at.x);
	float s = 0.5 + 0.5 * sin(a * 2.0 - TIME * 9.0);
	ALBEDO = mix(vec3(0.12), vec3(0.75, 0.6, 0.12), smoothstep(0.9, 0.93, r));
	ALPHA = fast * (0.1 + 0.22 * s * s) * smoothstep(1.0, 0.97, r);
}"""
		_blur_mat.shader = sh
	return _blur_mat


# ---------------------------------------------------------------- holes and patches
static func _facing(n: Vector3) -> Basis:
	n = n.normalized()
	var up := Vector3.UP if absf(n.y) < 0.9 else Vector3.FORWARD
	var x := up.cross(n).normalized()
	return Basis(x, n.cross(x), n)


func _hole(i: int) -> void:
	var at := K.node(self, "Spot%d" % i, HOLES[i][0], _facing(HOLES[i][1]))
	var r := RandomNumberGenerator.new()
	r.seed = 50 + i
	var rim := PackedVector3Array()
	var n := 11
	var big := 0.21 + 0.03 * (i % 2)
	for k in n:
		rim.append(Vector3(cos(TAU * k / n) * big * r.randf_range(0.65, 1.15), sin(TAU * k / n) * big * r.randf_range(0.6, 1.05), 0.012))
	var hole := K.node(at, "Hole")
	var b := K.MB.new()
	b.dirt = 0.0
	b.raw(Color(0.008, 0.007, 0.006), 1.0)
	for k in n:
		b.tri(Vector3(0, 0, 0.012), rim[k], rim[(k + 1) % n], Vector3(0, 0, 1))
	for k in n:                                                          # the metal round it is torn, and bent outwards
		b.raw(CREAM * r.randf_range(0.5, 0.8) if k % 3 != 0 else RUST, 0.6, 0.4)
		var a := rim[k]
		var c := rim[(k + 1) % n]
		var tip := (a + c) * 0.5 * r.randf_range(0.8, 1.25) + Vector3(0, 0, r.randf_range(0.05, 0.14))
		b.tri(a, c, tip, (a + c) * 0.5 + Vector3(0, 0, 0.2))
		b.tri(a, c, tip, -(a + c) * 0.5 + Vector3(0, 0, -0.2))
	b.raw(Color(0.04, 0.035, 0.03), 1.0)
	for k in 4:                                                          # cracks
		var a := r.randf() * TAU
		b.push_at(Vector3(cos(a) * big * 1.25, sin(a) * big * 1.2, 0.012), Basis(Vector3.BACK, a))
		b.box(Vector3.ZERO, Vector3(big * 0.9, 0.012, 0.003))
		b.pop()
	K.mesh_node(hole, "Mesh", b.commit("planehole%d" % i))
	_holes.append(hole)
	# and what gets bolted over it: whatever there was
	var patch := K.node(at, "Patch", Vector3.ZERO, Basis(Vector3.BACK, [0.12, -0.05, 0.2, -0.16, 0.08][i]))
	b = K.MB.new()
	b.dirt = 0.35
	b.dirt_top = 9.0
	var w := 0.56
	var h := 0.52
	match i:
		0:                                                                  # a piece of a STOP sign
			b.raw(Color(0.55, 0.05, 0.04), 0.5, 0.1)
			b.stack_z(K.MB.circle2(0.33, 8, 0, 0, PI / 8.0), [[0.0, 0.0], [0.03, 0.0], [0.036, 0.01]])
			b.raw(Color(0.8, 0.78, 0.72), 0.5)
			b.lathe_on(Vector3(0, 0, 0.034), Vector3.BACK, PackedVector2Array([Vector2(0.27, 0.0), Vector2(0.27, 0.005), Vector2(0.295, 0.005), Vector2(0.295, 0.0)]), 8, false)
			w = 0.5
		1:                                                                  # wavy tin off the shed
			b.raw(Color(0.4, 0.41, 0.4), 0.5, 0.6)
			b.bbox(Vector3(0, 0, 0.012), Vector3(0.6, 0.54, 0.024), 0.004)
			for k in 7:
				b.cyl(Vector3(-0.26 + k * 0.087, -0.265, 0.02), Vector3(-0.26 + k * 0.087, 0.265, 0.02), 0.024, 6)
		2:                                                                  # the lid of a drum
			b.raw(Color(0.1, 0.22, 0.36), 0.5, 0.3)
			b.cyl(Vector3.ZERO, Vector3(0, 0, 0.03), 0.31, 20)
			b.lathe_on(Vector3(0, 0, 0.02), Vector3.BACK, PackedVector2Array([Vector2(0.27, 0.0), Vector2(0.28, 0.025), Vector2(0.31, 0.025), Vector2(0.315, 0.0)]), 20, false)
			w = 0.46
			h = 0.46
		3:                                                                  # a yellow road sign
			b.raw(Color(0.62, 0.45, 0.06), 0.5, 0.1)
			b.push_at(Vector3(0, 0, 0.014), Basis(Vector3.BACK, PI * 0.25))
			b.bbox(Vector3.ZERO, Vector3(0.52, 0.52, 0.028), 0.006)
			b.raw(Color(0.04, 0.04, 0.04), 0.7)
			b.box(Vector3(0, 0, 0.016), Vector3(0.44, 0.02, 0.004))
			b.pop()
			w = 0.36
			h = 0.36
		_:                                                                  # two planks
			b.raw(Color(0.4, 0.29, 0.17), 0.9)
			for y: float in [-0.14, 0.14]:
				b.bbox(Vector3(0, y, 0.016), Vector3(0.72, 0.25, 0.032), 0.006)
			w = 0.64
	b.raw(Color(0.13, 0.13, 0.13), 0.45, 0.7)                                # bolts
	for e: Array in [[-1, -1], [1, -1], [-1, 1], [1, 1], [0, 1], [0, -1]]:
		b.sphere(Vector3(e[0] * w * 0.43, e[1] * h * 0.43, 0.036), 0.021, 7, 4)
	K.mesh_node(patch, "Mesh", b.commit("planepatch%d" % i))
	_patches.append(patch)


## A hatch in the nose with room for two batteries.
func _battery() -> void:
	var at := K.node(self, "Hatch", BATTERY, _facing(Vector3(-1, 0, -0.17)))
	var b := K.MB.new()
	b.raw(Color(0.015, 0.015, 0.015), 1.0)
	b.box(Vector3(0, 0, 0.012), Vector3(0.56, 0.3, 0.006))
	b.raw(IRON, 0.6, 0.5)
	for e: Array in [[Vector3(0, 0.16, 0.02), Vector3(0.62, 0.025, 0.02)], [Vector3(0, -0.16, 0.02), Vector3(0.62, 0.025, 0.02)], [Vector3(0.3, 0, 0.02), Vector3(0.025, 0.34, 0.02)], [Vector3(-0.3, 0, 0.02), Vector3(0.025, 0.34, 0.02)]]:
		b.box(e[0], e[1])
	b.raw(CREAM * 0.9, 0.5, 0.1)
	b.push_at(Vector3(0, 0.17, 0.03), Basis(Vector3.RIGHT, -1.15))          # its lid, up
	b.bbox(Vector3(0, 0.17, 0), Vector3(0.6, 0.32, 0.015), 0.004)
	b.pop()
	_hatch = K.mesh_node(at, "Frame", b.commit("planehatch"))
	for i in 2:
		var x := -0.14 + i * 0.28
		var c := K.node(at, "Cell%d" % i, Vector3(x, 0, 0))
		b = K.MB.new()
		b.dirt = 0.0
		b.raw(Color(0.05, 0.07, 0.11), 0.5)
		b.bbox(Vector3(0, -0.01, 0.03), Vector3(0.23, 0.24, 0.07), 0.01)
		b.raw(Color(0.8, 0.52, 0.03), 0.5)
		b.box(Vector3(0, -0.03, 0.067), Vector3(0.19, 0.11, 0.004))
		b.raw(RED, 0.4)
		b.cyl(Vector3(-0.06, 0.1, 0.06), Vector3(-0.06, 0.1, 0.09), 0.018, 8)
		b.raw(Color(0.4, 0.4, 0.4), 0.3, 0.8)
		b.cyl(Vector3(0.06, 0.1, 0.06), Vector3(0.06, 0.1, 0.09), 0.018, 8)
		b.lamp(Color(0.2, 1.0, 0.3), 1.2)
		b.sphere(Vector3(0.0, 0.1, 0.067), 0.013, 7, 4)
		K.mesh_node(c, "Mesh", b.commit("planecell"))
		_cells.append(c)


## Its number, on both sides of the tail, and its name on both sides of the nose, with a goose.
func _letters() -> void:
	for s: float in [-1.0, 1.0]:
		var side := Basis(Vector3.UP, s * (PI * 0.5 + 0.17)) * Basis(Vector3.RIGHT, -0.44)          # (the nose gets narrower to the front, and leans in at the top)
		var n := Label3D.new()
		n.text = GD.PLANE_NAME.to_upper()
		n.font_size = 96
		n.pixel_size = 0.00128
		n.modulate = Color(0.36, 0.06, 0.03)
		n.outline_size = 0
		n.shaded = true
		n.double_sided = false
		n.transform = Transform3D(side, Vector3(s * 0.634, 1.545, -3.2))
		n.visibility_range_end = 45.0
		add_child(n)
		var g := K.node(self, "Goose%d" % int(s), Vector3(s * 0.59, 1.24, -3.64), Basis(Vector3.UP, s * (PI * 0.5 + 0.2)))
		var b := K.MB.new()
		b.dirt = 0.0
		var ahead := s                               # (which way is forward, seen from this side)
		b.raw(Color(0.75, 0.74, 0.68), 0.7)
		b.sphere(Vector3(-0.02 * ahead, 0, 0.004), 0.1, 14, 6, Vector3(1.25, 0.74, 0.09))             # body, tail, neck and head
		b.sphere(Vector3(-0.13 * ahead, 0.035, 0.004), 0.045, 10, 5, Vector3(1.2, 0.6, 0.15))
		b.cyl(Vector3(0.07 * ahead, 0.03, 0.004), Vector3(0.105 * ahead, 0.15, 0.004), 0.022, 8, true, 0.017)
		b.sphere(Vector3(0.112 * ahead, 0.155, 0.006), 0.032, 10, 6, Vector3(1.15, 0.9, 0.4))
		b.raw(Color(0.8, 0.36, 0.04), 0.6)
		b.sphere(Vector3(0.155 * ahead, 0.15, 0.006), 0.022, 8, 5, Vector3(1.5, 0.55, 0.4))
		for x: float in [-0.03, 0.03]:
			b.cyl(Vector3(x, -0.06, 0.004), Vector3(x, -0.12, 0.006), 0.007, 6)
			b.sphere(Vector3(x + 0.013 * ahead, -0.122, 0.006), 0.018, 8, 4, Vector3(1.3, 0.4, 0.4))
		b.raw(Color(0.02, 0.02, 0.02), 0.5)
		b.sphere(Vector3(0.118 * ahead, 0.162, 0.018), 0.006, 6, 4)
		b.raw(Color(0.48, 0.47, 0.42), 0.8)
		b.sphere(Vector3(-0.035 * ahead, 0.012, 0.011), 0.06, 12, 5, Vector3(1.25, 0.55, 0.09))       # its wing
		b.raw(Color(0.16, 0.09, 0.04), 0.95)                                                          # and the mud it's landed in
		for e: Array in [[0.0, -0.05, 0.05, 1.5], [-0.09, -0.04, 0.028, 1.2], [0.075, -0.035, 0.024, 1.1], [0.0, -0.137, 0.05, 2.6], [-0.13, -0.1, 0.012, 1.0], [0.14, -0.085, 0.014, 1.0], [-0.06, 0.05, 0.012, 1.0]]:
			b.sphere(Vector3(float(e[0]) * ahead, e[1], 0.011), e[2], 9, 5, Vector3(e[3], 0.5, 0.12))
		K.mesh_node(g, "Paint", b.commit("goose%d" % int(s)))
	for s: float in [-1.0, 1.0]:
		var t := Label3D.new()
		t.text = "AH-26"
		t.font_size = 96
		t.pixel_size = 0.0038
		t.modulate = Color(0.13, 0.12, 0.11)
		t.outline_size = 0
		t.shaded = true
		t.double_sided = false
		t.position = Vector3(s * 0.71, 1.8, 1.96)
		t.rotation.y = s * PI * 0.5 + s * 0.155 - s * 0.31
		t.visibility_range_end = 60.0
		add_child(t)


# ---------------------------------------------------------------- how it is now
## s: st["plane"]. going: how fast the engines turn (0 to 1), for each of them.
func show_state(s: Dictionary, going: Array, lamp: bool, delta: float) -> void:
	for i in HOLES.size():
		_holes[i].visible = int(s["holes"][i]) == 0
		_patches[i].visible = int(s["holes"][i]) == 1
	var ready_ := true
	for i in 2:
		var ok := int(s["eng"][i]) == 1
		ready_ = ready_ and ok
		_open[i].visible = not ok
		_shut[i].visible = ok
		_bent[i].visible = not ok
		spin[i] = move_toward(spin[i], going[i], delta * (0.35 if float(going[i]) > spin[i] else 0.22))
		var k: float = spin[i]
		_a[i] = fmod(float(_a[i]) + delta * k * (26.0 if k < 0.5 else 31.0), TAU)
		_props[i].visible = ok and k < 0.86
		_props[i].rotation.z = _a[i]
		_discs[i].visible = k > 0.3
		(_discs[i] as MeshInstance3D).set_instance_shader_parameter("fast", smoothstep(0.3, 0.85, k))
	for i in 2:
		_cells[i].visible = int(s["bat"]) > i
	_lamp.visible = lamp


func turn_wheels(a: float) -> void:
	for i in 3:
		(get_node("Wheel%d" % i) as Node3D).rotation.x = a
