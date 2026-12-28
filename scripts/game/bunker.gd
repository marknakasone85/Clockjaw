extends Node3D
## The elevator in the clearing, and the bunker under it, where the man in the mask sells guns for scrap.
## The lift's place is game.st["lift"]: 0 = up in the forest, 1 = down in the bunker (set_lift).

const GD := preload("res://scripts/data/game_data.gd")
const Guns := preload("res://scripts/game/guns.gd")
const Kit := preload("res://scripts/game/kit.gd")
const Props := preload("res://scripts/game/props.gd")
const People := preload("res://scripts/game/people.gd")
const Soldier := preload("res://scripts/battle/models_soldier.gd")
const DOWN := 14.0                # how deep the bunker is
const TOP := 0.06
const CALL_TOP := Vector3(2.75, 1.17, 2.75)
const CALL_BOTTOM := Vector3(2.35, -DOWN + 1.25, 2.38)
const HIGH := 3.4                 # the room's height
const SHOP := Vector3(0, -DOWN + 1.2, 7.4)

var lift: AnimatableBody3D
var seller: Node3D
var _button: MeshInstance3D
var _gates: Array = []            # [node with bars, its CollisionShape3D, up or down]
var _lamps: Array = []
var _sign: Label3D
var _shut := false
var _t := 0.0
var _press := 0.0


## Down in the bunker (or in the shaft)?
static func inside(p: Vector3) -> bool:
	return p.y < -3.5 and absf(p.x) < 8.0 and p.z > -3.0 and p.z < 11.0          # (there are valleys in the forest deeper than that)


## Down in the bunker, or in a cave: nothing in the forest can see or reach you there.
static func below(p: Vector3) -> bool:
	return p.x < -800.0 or inside(p)


func build() -> void:
	_top()
	_shaft()
	_room()
	_platform()
	_gate(Vector3(0, 0, 1.98), true)
	_gate(Vector3(0, -DOWN, 2.12), false)
	_people()
	set_lift(0.0)


# ---------------------------------------------------------------- up in the forest
func _top() -> void:
	var k := Kit.new(self, "Top")
	k.b.dirt_top = 1.6
	k.mat(Color(0.44, 0.44, 0.42), "concrete", 0.95)
	for s: float in [-1.0, 1.0]:                     # a concrete collar round the hole
		k.solid(Vector3(s * 2.25, -0.2, 0), Vector3(0.9, 0.52, 5.4))
		k.solid(Vector3(0, -0.2, s * 2.25), Vector3(3.6, 0.52, 0.9))
	k.solid(Vector3(0, -0.12, 3.0), Vector3(3.2, 0.3, 0.7), Basis(Vector3.RIGHT, 0.12))
	k.mat(Color(0.5, 0.42, 0.1), "metal", 0.6, 0.5)
	for x: float in [-1.98, 1.98]:
		for z: float in [-1.98, 1.98]:
			k.solid(Vector3(x, 1.55, z), Vector3(0.16, 3.1, 0.16))
	k.mat(Color(0.3, 0.31, 0.31), "metal", 0.7, 0.4)
	k.solid(Vector3(0, 3.16, 0), Vector3(4.7, 0.14, 4.7))
	k.look(Vector3(0, 3.0, 1.98), Vector3(3.9, 0.24, 0.1))
	# wire mesh on three sides
	k.mat(Color(0.33, 0.34, 0.34), "plain", 0.5, 0.7)
	for side in 3:
		var b := Basis(Vector3.UP, [0.0, PI * 0.5, -PI * 0.5][side])
		for i in 14:
			var x := -1.82 + i * 0.28
			k.b.cyl(b * Vector3(x, 0.05, -1.98), b * Vector3(x, 3.0, -1.98), 0.014, 4, false)
		for i in 6:
			k.b.cyl(b * Vector3(-1.9, 0.3 + i * 0.5, -1.98), b * Vector3(1.9, 0.3 + i * 0.5, -1.98), 0.014, 4, false)
		k.collide(b * Vector3(0, 1.5, -1.98), Vector3(3.9, 3.0, 0.08), b)
	var bar := StaticBody3D.new()                    # people can walk in, vehicles can't (layer 32: only they bump into it)
	bar.collision_layer = 32
	bar.collision_mask = 0
	var bs := CollisionShape3D.new()
	var bb := BoxShape3D.new()
	bb.size = Vector3(4.2, 2.6, 0.3)
	bs.shape = bb
	bs.position = Vector3(0, 1.3, 2.1)
	bar.add_child(bs)
	add_child(bar)
	# the post with the button that calls it
	k.mat(Color(0.5, 0.42, 0.1), "metal", 0.6, 0.5)
	k.solid(Vector3(2.75, 0.55, 2.6), Vector3(0.16, 1.1, 0.16))
	k.look(Vector3(2.75, 1.15, 2.6), Vector3(0.3, 0.34, 0.22))
	k.mat(Color(0.75, 0.04, 0.03), "plain", 0.35)
	k.b.cyl(Vector3(2.75, 1.17, 2.71), Vector3(2.75, 1.17, 2.76), 0.075, 14)
	k.done()
	_sign = _label("GUNS FOR SCRAP", Vector3(0, 3.0, 2.05), 0.0, 0.2, Color(0.95, 0.85, 0.5))
	var l := OmniLight3D.new()
	l.position = Vector3(0, 2.8, 0)
	l.light_color = Color(1.0, 0.82, 0.5)
	l.light_energy = 2.6
	l.omni_range = 11.0
	l.light_volumetric_fog_energy = 2.4
	l.shadow_enabled = Settings.shadows >= 1
	add_child(l)
	_lamps.append([l, 2.6])


func _shaft() -> void:
	var k := Kit.new(self, "Shaft")
	k.b.dirt = 0.4
	k.mat(Color(0.34, 0.34, 0.33), "concrete", 0.95)
	var bottom := -DOWN - 0.5
	for s: float in [-1.0, 1.0]:
		k.solid(Vector3(s * 2.1, (bottom - 0.4) * 0.5, 0), Vector3(0.2, -bottom - 0.4, 4.4))
	k.solid(Vector3(0, (bottom - 0.4) * 0.5, -2.1), Vector3(4.4, -bottom - 0.4, 0.2))
	k.solid(Vector3(0, (-DOWN + 2.7 - 0.4) * 0.5, 2.1), Vector3(4.4, DOWN - 2.7 - 0.4, 0.2))
	k.solid(Vector3(0, bottom, 0), Vector3(4.4, 0.4, 4.4))
	k.mat(Color(0.3, 0.29, 0.26), "metal", 0.6, 0.6)
	for x: float in [-1.92, 1.92]:                    # the rails it runs on
		k.look(Vector3(x, bottom * 0.5, 0), Vector3(0.08, -bottom, 0.14))
	k.done()
	for i in 3:                                       # a red lamp every few metres on the way down
		var y := -3.0 - i * 3.6
		var l := OmniLight3D.new()
		l.position = Vector3(0, y, -1.7)
		l.light_color = Color(1.0, 0.25, 0.12)
		l.light_energy = 1.3
		l.omni_range = 5.0
		add_child(l)


# ---------------------------------------------------------------- down below
func _room() -> void:
	var y := -DOWN
	var k := Kit.new(self, "Room")
	k.b.dirt = 0.5
	k.b.dirt_top = 0.001
	k.mat(Color(0.36, 0.35, 0.32), "concrete", 0.9)
	k.solid(Vector3(0, y - 0.15, 6.1), Vector3(14.4, 0.42, 8.0))
	k.solid(Vector3(0, y + HIGH + 0.15, 6.1), Vector3(14.4, 0.3, 8.0))
	for s: float in [-1.0, 1.0]:
		k.solid(Vector3(s * 7.1, y + HIGH * 0.5, 6.1), Vector3(0.2, HIGH, 8.0))
		k.solid(Vector3(s * 4.55, y + HIGH * 0.5, 2.2), Vector3(5.1, HIGH, 0.2))
	k.solid(Vector3(0, y + HIGH - 0.35, 2.2), Vector3(4.2, 0.7, 0.2))
	k.solid(Vector3(0, y + HIGH * 0.5, 10.1), Vector3(14.4, HIGH, 0.2))
	k.mat(Color(0.3, 0.24, 0.2), "metal", 0.6, 0.5)
	for z: float in [4.2, 6.8, 9.4]:                 # pipes and beams on the ceiling
		k.look(Vector3(0, y + HIGH - 0.1, z), Vector3(14.0, 0.2, 0.22))
	for x: float in [-6.6, -6.35, 6.5]:
		k.b.cyl(Vector3(x, y + HIGH - 0.35, 2.3), Vector3(x, y + HIGH - 0.35, 10.0), 0.07, 8)
	k.mat(Color(0.5, 0.42, 0.1), "metal", 0.6, 0.5)          # the button that calls the lift
	k.look(CALL_BOTTOM + Vector3(0, 0, -0.04), Vector3(0.3, 0.34, 0.1))
	k.mat(Color(0.75, 0.04, 0.03), "plain", 0.35)
	k.b.cyl(CALL_BOTTOM, CALL_BOTTOM + Vector3(0, 0, 0.05), 0.075, 14)
	# the counter
	k.mat(Color(0.33, 0.22, 0.13), "planks", 0.85)
	k.solid(Vector3(0, y + 0.56, 7.4), Vector3(5.4, 1.0, 0.7))
	k.mat(Color(0.24, 0.16, 0.1), "planks", 0.7)
	k.solid(Vector3(0, y + 1.09, 7.38), Vector3(5.7, 0.08, 0.92))
	for s: float in [-1.0, 1.0]:                      # and no way round it
		k.mat(Color(0.33, 0.22, 0.13), "planks", 0.85)
		k.solid(Vector3(s * 4.9, y + 0.56, 7.4), Vector3(4.2, 1.0, 0.2))
	k.mat(Color(0.2, 0.42, 0.24), "plain", 0.35, 0.5)          # a till, a lamp, boxes of ammo
	k.b.bbox(Vector3(-1.9, y + 1.27, 7.4), Vector3(0.44, 0.28, 0.4), 0.03)
	k.mat(Color(0.3, 0.34, 0.18), "plain", 0.7)
	for i in 5:
		k.b.bbox(Vector3(1.5 + (i % 3) * 0.32, y + 1.2 + (i / 3) * 0.16, 7.45), Vector3(0.28, 0.15, 0.2), 0.015)
	# the gun wall behind him
	k.mat(Color(0.22, 0.17, 0.12), "planks", 0.9)
	k.look(Vector3(0, y + 1.75, 9.96), Vector3(6.4, 1.9, 0.08))
	k.mat(Color(0.3, 0.3, 0.3), "metal", 0.5, 0.6)
	# shelves down one side, sacks and barrels down the other
	k.mat(Color(0.3, 0.29, 0.27), "metal", 0.6, 0.5)
	for z: float in [3.7, 6.1]:
		for h: float in [0.5, 1.15, 1.8]:
			k.look(Vector3(-6.6, y + h, z), Vector3(0.62, 0.04, 2.3))
		for e: float in [-1.12, 1.12]:
			k.look(Vector3(-6.34, y + 1.0, z + e), Vector3(0.05, 2.0, 0.05))
		k.collide(Vector3(-6.6, y + 1.0, z), Vector3(0.7, 2.0, 2.4))
	var r := RandomNumberGenerator.new()
	r.seed = 3
	for z: float in [3.7, 6.1]:
		for h: float in [0.52, 1.17, 1.82]:
			var at := -1.0
			while at < 0.95:
				var w := r.randf_range(0.14, 0.4)
				var c: Color = [Color(0.42, 0.33, 0.2), Color(0.3, 0.35, 0.2), Color(0.5, 0.16, 0.1), Color(0.35, 0.37, 0.4), Color(0.6, 0.55, 0.4)][r.randi() % 5]
				k.mat(c, "plain", 0.7)
				var t := r.randf_range(0.14, 0.42)
				if r.randf() < 0.4:
					k.b.cyl(Vector3(-6.6, y + h, z + at + w * 0.5), Vector3(-6.6, y + h + t * 0.8, z + at + w * 0.5), w * 0.4, 10)
				else:
					k.b.bbox(Vector3(-6.6, y + h + t * 0.5, z + at + w * 0.5), Vector3(r.randf_range(0.3, 0.5), t, w * 0.9), 0.015)
				at += w + 0.03
	k.mat(Color(0.32, 0.14, 0.08), "metal", 0.7, 0.4)
	for p: Vector2 in [Vector2(6.4, 3.0), Vector2(5.7, 3.3), Vector2(6.45, 3.85)]:
		k.b.cyl(Vector3(p.x, y, p.y), Vector3(p.x, y + 0.92, p.y), 0.31, 14)
		k.collide(Vector3(p.x, y + 0.46, p.y), Vector3(0.6, 0.92, 0.6))
	k.mat(Color(0.42, 0.36, 0.24), "plain", 0.98)
	for i in 5:
		k.b.sphere(Vector3(6.3 - (i % 2) * 0.5, y + 0.2 + (i / 3) * 0.3, 4.7 + (i % 3) * 0.55), 0.3, 9, 5, Vector3(1.1, 0.7, 1.2))
	k.collide(Vector3(6.2, y + 0.4, 5.3), Vector3(1.2, 0.8, 1.9))
	# somewhere to sit, and a carpet
	k.mat(Color(0.3, 0.1, 0.08), "plain", 1.0)
	k.look(Vector3(0, y + 0.07, 4.9), Vector3(4.2, 0.02, 2.3))
	k.mat(Color(0.44, 0.34, 0.14), "plain", 1.0)
	for s: float in [-1.0, 1.0]:
		k.look(Vector3(0, y + 0.082, 4.9 + s * 1.0), Vector3(4.0, 0.01, 0.1))
	k.mat(Color(0.33, 0.24, 0.15), "planks", 0.9)
	k.solid(Vector3(4.2, y + 0.5, 4.6), Vector3(1.3, 0.9, 0.8))
	k.done()
	for g: Array in [["rifle", Vector3(-1.9, 2.25, 0)], ["shotgun", Vector3(-1.9, 1.75, 0)], ["smg", Vector3(-0.1, 2.25, 0)], ["pistol", Vector3(0.05, 1.75, 0)], ["harpoon", Vector3(1.9, 2.2, 0)], ["shotgun", Vector3(1.9, 1.65, 0)]]:
		var n := gun_mesh(g[0])
		n.position = Vector3(g[1].x, y + g[1].y, 9.86)
		n.rotation.y = PI * 0.5
		add_child(n)
	_label("SCRAP = GUNS", Vector3(0, y + 2.92, 9.95), PI, 0.24, Color(0.95, 0.82, 0.45))
	_label("KEEP QUIET.\nIT CAN HEAR YOU.", Vector3(-3.3, y + 2.86, 2.32), 0.0, 0.17, Color(0.8, 0.2, 0.14))
	var b := Kit.new(self, "Board", Vector3(-3.3, y + 1.62, 2.31))          # the missions (missions.gd): paper pinned on cork
	b.body.queue_free()
	b.mat(Color(0.3, 0.2, 0.12), "planks", 0.8)
	b.look(Vector3(0, 0, 0.02), Vector3(2.0, 1.36, 0.05))
	b.mat(Color(0.46, 0.33, 0.2), "plain", 1.0)
	b.look(Vector3(0, 0, 0.045), Vector3(1.86, 1.22, 0.03))
	var dice := RandomNumberGenerator.new()
	dice.seed = 8
	for i in 9:
		var at := Vector3(-0.68 + (i % 5) * 0.34 + dice.randf_range(-0.05, 0.05), 0.28 - (i / 5) * 0.62 + dice.randf_range(-0.07, 0.07), 0.066 + 0.001 * i)
		b.mat(Color(0.75, 0.7, 0.55) if i % 3 else Color(0.2, 0.21, 0.2), "plain", 0.9)
		b.look(at, Vector3(0.27, 0.36 if i % 3 else 0.24, 0.004), Basis(Vector3.BACK, dice.randf_range(-0.14, 0.14)))
		b.mat(Color(0.7, 0.08, 0.05), "plain", 0.3)
		b.b.sphere(at + Vector3(0, 0.14, 0.008), 0.014, 7, 5)
	b.done(false)
	_label("MISSIONS", Vector3(-3.3, y + 2.42, 2.34), 0.0, 0.2, Color(0.95, 0.82, 0.45))
	_label("DO NOT RUN\nNEAR THE\nTALL ONE", Vector3(4.0, y + 2.1, 2.32), 0.0, 0.2, Color(0.82, 0.8, 0.7))
	_label("UP", Vector3(2.35, y + 1.6, 2.32), 0.0, 0.2, Color(0.95, 0.85, 0.5))
	for e: Array in [[Vector3(0.9, y + 2.7, 8.3), 4.6, 8.5, true], [Vector3(-4.2, y + 2.8, 5.0), 2.6, 7.5, false], [Vector3(4.2, y + 2.8, 5.0), 2.6, 7.5, false], [Vector3(0, y + 2.9, 3.8), 2.0, 6.0, false]]:
		var l := OmniLight3D.new()
		l.position = e[0]
		l.light_color = Color(1.0, 0.82, 0.6)
		l.light_energy = e[1]
		l.omni_range = e[2]
		l.shadow_enabled = e[3] and Settings.shadows >= 1
		add_child(l)
		_lamps.append([l, e[1]])
		var bulb := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.06
		sm.height = 0.12
		bulb.mesh = sm
		var bm := StandardMaterial3D.new()
		bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		bm.albedo_color = Color(3.0, 2.2, 1.2)
		bulb.material_override = bm
		bulb.position = (e[0] as Vector3) + Vector3(0, 0.22, 0)
		bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(bulb)


func _platform() -> void:
	lift = AnimatableBody3D.new()
	lift.name = "Lift"
	lift.collision_layer = 1
	lift.collision_mask = 0
	lift.sync_to_physics = false
	add_child(lift)
	var k := Kit.new(lift, "Platform")
	k.b.dirt = 0.3
	k.mat(Color(0.4, 0.4, 0.4), "metal", 0.6, 0.5)
	k.b.box(Vector3(0, -0.09, 0), Vector3(3.7, 0.18, 3.7))
	k.mat(Color(0.75, 0.58, 0.08), "plain", 0.6)
	for s: float in [-1.0, 1.0]:
		k.b.box(Vector3(s * 1.79, 0.002, 0), Vector3(0.1, 0.01, 3.7))
		k.b.box(Vector3(0, 0.002, s * 1.79), Vector3(3.7, 0.01, 0.1))
	k.mat(Color(0.5, 0.42, 0.1), "metal", 0.5, 0.5)          # the desk with the big red button
	k.b.bbox(Vector3(0, 0.45, -1.35), Vector3(0.7, 0.9, 0.4), 0.03)
	k.b.push_at(Vector3(0, 0.97, -1.3), Basis(Vector3.RIGHT, 0.5))
	k.b.bbox(Vector3.ZERO, Vector3(0.8, 0.1, 0.56), 0.02)
	k.mat(Color(0.1, 0.1, 0.1), "plain", 0.6)
	k.b.cyl(Vector3(0, 0.04, 0), Vector3(0, 0.075, 0), 0.24, 24)
	k.b.pop()
	k.done()
	for s: Array in [[Vector3(0, -0.09, 0), Vector3(3.7, 0.18, 3.7)], [Vector3(0, 0.5, -1.35), Vector3(0.8, 1.1, 0.5)]]:
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = s[1]
		cs.shape = sh
		cs.position = s[0]
		lift.add_child(cs)
	_button = MeshInstance3D.new()
	var b := Kit.MM.MB.new()
	b.dirt = 0.0
	b.raw(Color(0.85, 0.03, 0.02), 0.25, 0.0, 0.05)
	b.lathe(PackedVector2Array([Vector2(0, 0), Vector2(0.19, 0), Vector2(0.19, 0.05), Vector2(0.16, 0.085), Vector2(0, 0.1)]), 24)
	_button.mesh = b.commit("button")
	_button.mesh.surface_set_material(0, Kit.material())
	_button.basis = Basis(Vector3.RIGHT, 0.5)
	lift.add_child(_button)


## Bars that come down when the lift isn't there, so nobody falls in.
func _gate(at: Vector3, up: bool) -> void:
	var n := Node3D.new()
	n.position = at
	add_child(n)
	var bars := Node3D.new()
	n.add_child(bars)
	var b := Kit.MM.MB.new()
	b.raw(Color(0.55, 0.45, 0.1), 0.5, 0.6)
	for i in 12:
		b.cyl(Vector3(-1.76 + i * 0.32, 0.05, 0), Vector3(-1.76 + i * 0.32, 1.5, 0), 0.02, 6, false)
	for y: float in [0.12, 0.8, 1.48]:
		b.box(Vector3(0, y, 0), Vector3(3.7, 0.05, 0.04))
	var mi := MeshInstance3D.new()
	mi.mesh = b.commit("gate")
	mi.mesh.surface_set_material(0, Kit.material())
	bars.add_child(mi)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(3.8, 2.8, 0.12)
	cs.shape = sh
	cs.position.y = 1.4
	body.add_child(cs)
	n.add_child(body)
	_gates.append([bars, cs, up])


func _people() -> void:
	seller = People.build("scout", 1, "black")
	add_child(seller)
	seller.position = Vector3(0.2, -DOWN + TOP + 0.12, 8.35)
	People.set_mask(seller, true)


static var _guns := {}

## A gun to hold or hang on a wall; meta "muzzle" is where the bullets come out.
static func gun_mesh(id: String) -> Node3D:          # (what they're made of: guns.gd)
	return Guns.build(id)


func _label(text: String, at: Vector3, yaw: float, size: float, col: Color) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = 64
	l.pixel_size = size / 64.0
	l.modulate = col
	l.outline_size = 0
	l.shaded = false
	l.line_spacing = -8.0
	l.position = at
	l.rotation.y = yaw
	l.visibility_range_end = 40.0
	add_child(l)
	return l


# ---------------------------------------------------------------- every frame
## Called every physics frame: v is where the lift is, 0 (up) to 1 (down).
func set_lift(v: float) -> void:
	var e := v * v * (3.0 - 2.0 * v)
	lift.position.y = TOP - e * DOWN
	for g: Array in _gates:
		(g[1] as CollisionShape3D).set_deferred("disabled", v < 0.02 if g[2] else v > 0.98)


func button_pos() -> Vector3:
	return lift.global_position + Vector3(0, 1.05, -1.28)


func press() -> void:
	_press = 1.0


func show_state(v: float, delta: float, eye: Vector3, near: Node3D, shut := false) -> void:
	if shut != _shut:
		_shut = shut
		_sign.text = "CLOSED UNTIL MORNING" if shut else "GUNS FOR SCRAP"
		_sign.modulate = Color(1.0, 0.2, 0.12) if shut else Color(0.95, 0.85, 0.5)
	_t += delta
	_press = move_toward(_press, 0.0, delta * 3.0)
	_button.position = Vector3(0, 1.035, -1.262) - _button.basis.y * 0.05 * sin(_press * PI)
	for g: Array in _gates:
		var open: bool = v < 0.02 if g[2] else v > 0.98
		(g[0] as Node3D).position.y = move_toward((g[0] as Node3D).position.y, 1.45 if open else 0.0, delta * 3.0)
	for i in _lamps.size():
		var flick := 1.0 - 0.12 * maxf(0.0, sin(_t * 29.0 + i * 2.0) * sin(_t * 3.1 + i))
		(_lamps[i][0] as OmniLight3D).light_energy = float(_lamps[i][1]) * flick * (0.0 if _shut and i == 0 else 1.0)          # (the first one is up in the forest)
	seller.visible = eye.y < -2.0
	if seller.visible:
		var pitch := 0.0
		if near:
			var to := near.global_position - seller.global_position
			seller.rotation.y = lerp_angle(seller.rotation.y, clampf(atan2(-to.x, -to.z), -0.7, 0.7), clampf(delta * 3.0, 0.0, 1.0))
		People.animate(seller, {"speed": 0.0, "aim_pitch": pitch - 0.35, "weapon": "smg"}, delta)
