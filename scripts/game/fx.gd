extends Node3D
## Flashes, tracers, dust and sparks.

const MAX_TRACERS := 40

var _tracers: Array = []        # [node, time left]
var _flashes: Array = []        # [light, time left]
var _tr_mesh: BoxMesh
var _tr_mats := {}


func _ready() -> void:
	_tr_mesh = BoxMesh.new()
	_tr_mesh.size = Vector3(0.018, 0.018, 1.0)


func _process(delta: float) -> void:
	for i in range(_boxes.size() - 1, -1, -1):
		var e: Array = _boxes[i]
		e[1] -= delta
		Sfx.loop3d(e[2], "noise_box", (e[0] as Node3D).global_position + Vector3(0, 0.3, 0))
		(e[0] as Node3D).position.y += 0.012 * sin(e[1] * 60.0)
		if e[1] <= 0.0:
			(e[0] as Node).queue_free()
			_boxes.remove_at(i)
	for i in range(_tracers.size() - 1, -1, -1):
		var e: Array = _tracers[i]
		e[1] -= delta
		if e[1] <= 0.0:
			(e[0] as Node).queue_free()
			_tracers.remove_at(i)
	for i in range(_flashes.size() - 1, -1, -1):
		var e: Array = _flashes[i]
		e[1] -= delta
		(e[0] as OmniLight3D).light_energy *= exp(-delta * 30.0)
		if e[1] <= 0.0:
			(e[0] as Node).queue_free()
			_flashes.remove_at(i)


## A shot from a to b: a flash at the muzzle and a streak of light.
func shot(a: Vector3, b: Vector3, c: Color, light := true) -> void:
	var d := b - a
	if d.length() > 1.5 and _tracers.size() < MAX_TRACERS:
		var l := minf(d.length() * 0.6, 14.0)
		var mi := MeshInstance3D.new()
		mi.mesh = _tr_mesh
		mi.material_override = _tracer_mat(c)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		var mid := a + d.normalized() * (l * 0.5 + randf_range(0.5, maxf(0.6, d.length() - l)))
		mi.look_at_from_position(mid, b + Vector3(0.0001, 0, 0.0001), Vector3.UP if absf(d.normalized().y) < 0.98 else Vector3.RIGHT)
		mi.scale.z = l
		_tracers.append([mi, 0.05])
	if light:
		flash(a, c, 3.5, 7.0)


func flash(at: Vector3, c: Color, energy: float, rng: float) -> void:
	if _flashes.size() > 10:
		return
	var o := OmniLight3D.new()
	o.position = at
	o.light_color = c
	o.light_energy = energy
	o.omni_range = rng
	o.light_volumetric_fog_energy = 3.0
	add_child(o)
	_flashes.append([o, 0.12])


func _tracer_mat(c: Color) -> StandardMaterial3D:
	if not _tr_mats.has(c):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(c.r * 2.0, c.g * 2.0, c.b * 2.0, 0.6)
		_tr_mats[c] = m
	return _tr_mats[c]


## Dust (or sparks, or a puff of black fog from a monster) where a bullet lands.
func impact(at: Vector3, normal: Vector3, kind: String) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = 10
	p.lifetime = 0.55
	p.direction = normal
	p.spread = 40.0
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 3.5
	p.gravity = Vector3(0, -3.0, 0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.3
	var q := SphereMesh.new()
	q.radius = 0.035
	q.height = 0.07
	q.radial_segments = 6
	q.rings = 3
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.35, 0.33, 0.27)
	if kind == "wood":
		m.albedo_color = Color(0.55, 0.4, 0.24)
		p.amount = 14
		p.gravity = Vector3(0, -9.0, 0)
	elif kind == "spark":
		m.albedo_color = Color(3.0, 1.9, 0.8)
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		p.gravity = Vector3(0, -9.0, 0)
		p.initial_velocity_max = 7.0
		p.scale_amount_max = 0.7
	p.mesh = q
	p.material_override = m
	add_child(p)
	p.global_position = at
	p.emitting = true
	p.finished.connect(p.queue_free)


func _flame_mat(fire: bool) -> StandardMaterial3D:
	var key := "flame%s" % fire
	if not _tr_mats.has(key):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if fire else BaseMaterial3D.BLEND_MODE_MIX
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.vertex_color_use_as_albedo = true
		var g := GradientTexture2D.new()
		g.fill = GradientTexture2D.FILL_RADIAL
		g.fill_from = Vector2(0.5, 0.5)
		g.fill_to = Vector2(0.5, 0.0)
		var c := Gradient.new()
		c.set_color(0, Color(1, 1, 1, 1))
		c.set_color(1, Color(1, 1, 1, 0))
		g.gradient = c
		m.albedo_texture = g
		_tr_mats[key] = m
	return _tr_mats[key]


## Flames that go on burning, for something that's alight.
func flames(size: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 18
	p.lifetime = 0.7
	p.direction = Vector3.UP
	p.spread = 14.0
	p.gravity = Vector3(0, 3.0, 0)
	p.initial_velocity_min = 0.8 * size
	p.initial_velocity_max = 2.0 * size
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.35 * size
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.1
	var c := Curve.new()
	c.add_point(Vector2(0, 0.6))
	c.add_point(Vector2(0.3, 1.0))
	c.add_point(Vector2(1, 0.1))
	p.scale_amount_curve = c
	var g := Gradient.new()
	g.set_color(0, Color(1.0, 0.75, 0.3, 0.9))
	g.set_color(1, Color(0.7, 0.08, 0.01, 0.0))
	g.add_point(0.45, Color(1.0, 0.32, 0.06, 0.7))
	p.color_ramp = g
	var q := QuadMesh.new()
	q.size = Vector2.ONE * 0.62 * size
	p.mesh = q
	p.material_override = _flame_mat(true)
	p.set("visibility_aabb", AABB(Vector3.ONE * -3.0 * size, Vector3.ONE * 6.0 * size))
	return p


## One breath of a flamethrower: from here to there.
func spray(from: Vector3, to: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.5
	p.amount = 16
	p.lifetime = 0.5
	p.direction = (to - from).normalized()
	p.spread = 5.0
	p.gravity = Vector3(0, 1.6, 0)
	var v := from.distance_to(to) / 0.42
	p.initial_velocity_min = v * 0.8
	p.initial_velocity_max = v * 1.1
	p.damping_min = v * 0.5
	p.damping_max = v * 0.7
	var c := Curve.new()
	c.add_point(Vector2(0, 0.06))
	c.add_point(Vector2(0.3, 0.42))
	c.add_point(Vector2(1, 1.0))
	p.scale_amount_curve = c
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.0
	var g := Gradient.new()                       # (they add up: ten times a second, nine each time)
	g.set_color(0, Color(0.25, 0.35, 1.0, 0.3))
	g.set_color(1, Color(0.4, 0.05, 0.01, 0.0))
	g.add_point(0.07, Color(1.0, 0.55, 0.16, 0.6))
	g.add_point(0.45, Color(1.0, 0.28, 0.04, 0.5))
	g.add_point(0.8, Color(0.75, 0.11, 0.012, 0.28))
	p.color_ramp = g
	var q := QuadMesh.new()
	q.size = Vector2.ONE * 1.5
	p.mesh = q
	if not _tr_mats.has("jet"):                   # (without this every little flame is as big as the biggest, right in your face)
		var m: StandardMaterial3D = _flame_mat(true).duplicate()
		m.billboard_keep_scale = true
		_tr_mats["jet"] = m
	p.material_override = _tr_mats["jet"]
	add_child(p)
	p.global_position = from
	p.emitting = true
	p.finished.connect(p.queue_free)


## A mouthful of slime on its way, and what's left of it on the ground.
func slime(from: Vector3, to: Vector3, time: float) -> void:
	var n := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.55
	s.height = 1.0
	s.radial_segments = 12
	s.rings = 7
	n.mesh = s
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.36, 0.42, 0.05)
	m.roughness = 0.1
	m.emission_enabled = true
	m.emission = Color(0.12, 0.15, 0.01)
	n.material_override = m
	add_child(n)
	n.global_position = from
	var v := (to - from) / time + Vector3(0, 5.0 * time, 0)
	var tw := n.create_tween()
	tw.tween_method(func(t: float) -> void: n.global_position = from + v * t - Vector3(0, 5.0 * t * t, 0), 0.0, time, time)
	tw.tween_callback(func() -> void:
		n.scale = Vector3(3.6, 0.12, 3.6)
		Sfx.play3d("squelch", to, 8.0, 0.6))
	tw.tween_interval(5.0)
	tw.tween_property(n, "scale", Vector3(3.6, 0.001, 3.6), 1.5)
	tw.tween_callback(n.queue_free)


## A big bang.
func boom(at: Vector3) -> void:
	for k in 3:
		var p := CPUParticles3D.new()
		p.one_shot = true
		p.explosiveness = 0.97
		p.amount = [30, 26, 40][k]
		p.lifetime = [0.6, 2.6, 1.3][k]
		p.direction = Vector3.UP
		p.spread = 100.0
		p.initial_velocity_min = [3.0, 1.0, 5.0][k]
		p.initial_velocity_max = [10.0, 4.5, 15.0][k]
		p.gravity = Vector3(0, [1.0, 0.9, -12.0][k], 0)
		p.damping_min = [5.0, 1.5, 0.0][k]
		p.damping_max = [8.0, 2.5, 0.0][k]
		if k < 2:
			var q := QuadMesh.new()
			q.size = Vector2.ONE * (2.2 if k == 0 else 3.4)
			p.mesh = q
			p.material_override = _flame_mat(k == 0)
			p.color = Color(1.0, 0.6, 0.2) if k == 0 else Color(0.07, 0.065, 0.06, 0.6)
		else:
			var s := BoxMesh.new()
			s.size = Vector3(0.12, 0.09, 0.15)
			p.mesh = s
			var m := StandardMaterial3D.new()
			m.albedo_color = Color(0.14, 0.12, 0.1)
			p.material_override = m
		add_child(p)
		p.global_position = at
		p.emitting = true
		p.finished.connect(p.queue_free)
	var o := OmniLight3D.new()
	o.light_color = Color(1.0, 0.6, 0.25)
	o.light_energy = 22.0
	o.omni_range = 26.0
	o.light_volumetric_fog_energy = 5.0
	add_child(o)
	o.global_position = at + Vector3(0, 0.8, 0)
	var tw := o.create_tween()
	tw.tween_property(o, "light_energy", 0.0, 0.7).set_ease(Tween.EASE_OUT)
	tw.tween_callback(o.queue_free)


## Planks and splinters flying off a hut that's been stepped on, and a cloud of dust.
func splinters(at: Vector3, n: int) -> void:
	for k in 2:
		var p := CPUParticles3D.new()
		p.one_shot = true
		p.explosiveness = 0.96
		p.amount = n if k == 0 else 24
		p.lifetime = 2.4 if k == 0 else 3.4
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		p.emission_box_extents = Vector3(1.6, 0.8, 1.6)
		p.direction = Vector3.UP
		p.spread = 75.0
		p.initial_velocity_min = 2.0 if k == 0 else 0.8
		p.initial_velocity_max = 8.5 if k == 0 else 3.0
		p.gravity = Vector3(0, -11.0 if k == 0 else 0.3, 0)
		p.angular_velocity_max = 500.0
		p.angle_max = 360.0
		if k == 0:
			var b := BoxMesh.new()
			b.size = Vector3(0.75, 0.05, 0.13)
			p.mesh = b
			var m := StandardMaterial3D.new()
			m.albedo_color = Color(0.3, 0.21, 0.13)
			p.material_override = m
			p.scale_amount_min = 0.4
			p.scale_amount_max = 1.5
			p.particle_flag_rotate_y = true
		else:
			var q := QuadMesh.new()
			q.size = Vector2(2.6, 2.6)
			p.mesh = q
			p.material_override = _flame_mat(false)
			p.color = Color(0.3, 0.26, 0.2, 0.4)
		add_child(p)
		p.global_position = at
		p.emitting = true
		p.finished.connect(p.queue_free)


## The Swallower comes out of the ground, or goes back in: earth everywhere, and a crater that stays a while.
func earth(at: Vector3, size := 1.0) -> void:
	for k in 2:
		var p := CPUParticles3D.new()
		p.one_shot = true
		p.explosiveness = 0.94
		p.amount = 190 if k == 0 else 20
		p.lifetime = 2.6 if k == 0 else 3.6
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		p.emission_sphere_radius = 2.4 * size
		p.direction = Vector3.UP
		p.spread = 52.0
		p.initial_velocity_min = 5.0 if k == 0 else 1.0
		p.initial_velocity_max = (17.0 if k == 0 else 4.0) * lerpf(0.6, 1.0, minf(size, 1.0))
		p.gravity = Vector3(0, -13.0 if k == 0 else 0.2, 0)
		p.angular_velocity_max = 400.0
		p.angle_max = 360.0
		if k == 0:
			var b := SphereMesh.new()           # clods, not boxes
			b.radius = 0.13
			b.height = 0.19
			b.radial_segments = 6
			b.rings = 3
			p.mesh = b
			var m := StandardMaterial3D.new()
			m.albedo_color = Color(0.15, 0.1, 0.06)
			m.roughness = 1.0
			p.material_override = m
			p.scale_amount_min = 0.18
			p.scale_amount_max = 1.7 * lerpf(0.5, 1.0, minf(size, 1.0))
		else:
			var q := QuadMesh.new()
			q.size = Vector2(6.5, 6.5) * size
			p.mesh = q
			p.material_override = _flame_mat(false)
			p.color = Color(0.26, 0.2, 0.14, 0.45)
		add_child(p)
		p.global_position = at
		p.emitting = true
		p.finished.connect(p.queue_free)
	var hole := MeshInstance3D.new()
	var mb := Props.Kit.MM.MB.new()
	mb.raw(Color(0.05, 0.034, 0.022), 1.0)
	mb.cyl(Vector3(0, 0.03, 0), Vector3(0, 0.06, 0), 2.6, 20)
	mb.raw(Color(0.16, 0.105, 0.062), 1.0)
	for i in 22:
		var a := TAU * i / 22.0
		var r := 2.7 + 0.5 * sin(i * 2.7)
		mb.sphere(Vector3(cos(a) * r, 0.05, sin(a) * r), 0.6, 7, 4, Vector3(1.2, 0.6 + 0.3 * sin(i * 1.9), 1.2))
	hole.mesh = mb.commit("hole")
	for i in hole.mesh.get_surface_count():
		hole.mesh.surface_set_material(i, Props.Kit.material())
	add_child(hole)
	hole.global_position = at
	hole.scale = Vector3.ONE * size
	var tw := hole.create_tween()
	tw.tween_interval(40.0)
	tw.tween_property(hole, "position:y", at.y - 1.0, 6.0)
	tw.tween_callback(hole.queue_free)


const Props := preload("res://scripts/game/props.gd")
var _boxes: Array = []            # [node, time left, key]: noise boxes playing

## A noise box or a flare on its way (the same curve as game._throw).
func thrown(what: String, from: Vector3, dir: Vector3, time: float) -> void:
	var n := Props.noise_box() if what == "box" else Props.flare()
	add_child(n)
	n.global_position = from
	var v := dir.normalized() * 14.0 + Vector3(0, 3.0, 0)
	var tw := n.create_tween()
	tw.tween_method(_fly.bind(n, from, v), 0.0, time, maxf(time, 0.02))
	tw.tween_callback(n.queue_free)


## Bigfoot throws a rock: over in a curve, and it bursts where it lands.
func rock(from: Vector3, to: Vector3, time: float) -> void:
	var n := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.24
	s.height = 0.4
	s.radial_segments = 7
	s.rings = 4
	n.mesh = s
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.36, 0.35, 0.33)
	m.roughness = 1.0
	n.material_override = m
	add_child(n)
	n.global_position = from
	var tw := n.create_tween()
	tw.tween_method(func(k: float) -> void:
		n.global_position = from.lerp(to, k) + Vector3(0, 4.0 * time * k * (1.0 - k) * 1.6, 0)
		n.rotation = Vector3(k * 9.0, k * 4.0, 0), 0.0, 1.0, time)
	tw.tween_callback(func() -> void:
		impact(to, Vector3.UP, "dust")
		Sfx.play3d("thud", to, 0.0, 1.2)
		n.queue_free())


func _fly(t: float, n: Node3D, from: Vector3, v: Vector3) -> void:
	n.global_position = from + v * t + Vector3(0, -6.0 * t * t, 0)
	n.rotation = Vector3(t * 9.0, 0, t * 4.0)


## It's landed: a box plays its racket, a flare burns, until the time's up.
func lies(what: String, at: Vector3, time: float) -> void:
	var n := Props.noise_box() if what == "box" else Props.flare()
	add_child(n)
	n.global_position = at
	n.rotation.y = randf() * TAU
	if what == "box":
		_boxes.append([n, time, "box%d" % n.get_instance_id()])
	else:
		var l := n.get_node("Light") as OmniLight3D
		var tw := n.create_tween()
		for i in int(time * 4.0):
			tw.tween_property(l, "light_energy", randf_range(3.8, 6.0) * minf(1.0, (time - i * 0.25) / 6.0), 0.25)
		tw.tween_callback(n.queue_free)


# ---------------------------------------------------------------- down in the caves
func _bits(at: Vector3, n: int, mesh: Mesh, mat: Material, speed: float, spread: float, life: float, g := -11.0, up := Vector3.UP, wide := 0.12) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = n
	p.lifetime = life
	p.direction = up
	p.spread = spread
	p.initial_velocity_min = speed * 0.35
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, g, 0)
	p.angle_max = 360.0
	p.angular_velocity_max = 500.0
	p.scale_amount_min = 0.4
	p.scale_amount_max = 1.2
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = wide
	p.mesh = mesh
	p.material_override = mat
	add_child(p)
	p.global_position = at
	p.emitting = true
	p.finished.connect(p.queue_free)
	return p


## Bits of rock (and what's in it) flying off.
func chips(at: Vector3, col: Color, n: int) -> void:
	for k in 2:
		var b := BoxMesh.new()
		b.size = Vector3(0.05, 0.035, 0.04) * (1.0 if n < 40 else 2.2)
		var key := "chip" + (col.to_html() if k == 0 else "rock")
		if not _tr_mats.has(key):
			var m := StandardMaterial3D.new()
			m.albedo_color = col if k == 0 else Color(0.2, 0.18, 0.165)
			m.metallic = 0.7 if k == 0 else 0.0
			m.roughness = 0.35 if k == 0 else 0.95
			if k == 0:
				m.emission_enabled = true
				m.emission = col * 0.35
			_tr_mats[key] = m
		_bits(at, maxi(3, n / 2), b, _tr_mats[key], 4.6 if n < 40 else 9.0, 70.0, 1.0)
	dust(at, 0.4 if n < 40 else 1.6)
	if n < 40:
		impact(at, Vector3.UP, "spark")


## Dust that comes loose and hangs in the air.
func dust(at: Vector3, size := 1.0) -> void:
	var q := QuadMesh.new()
	q.size = Vector2.ONE * 0.9 * size
	var p := _bits(at, 9, q, preload("res://scripts/game/cave_look.gd").mist(), 0.9 * size, 180.0, 2.2, -0.5, Vector3.DOWN, 0.4 * size)
	var g := Gradient.new()
	g.set_color(0, Color(0.34, 0.3, 0.26, 0.4))
	g.set_color(1, Color(0.3, 0.27, 0.24, 0.0))
	p.color_ramp = g


## Water thrown up.
func splash(at: Vector3, size := 1.0) -> void:
	var b := SphereMesh.new()
	b.radius = 0.06
	b.height = 0.16
	b.radial_segments = 6
	b.rings = 3
	if not _tr_mats.has("water"):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.45, 0.75, 0.85, 0.7)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness = 0.1
		m.emission_enabled = true
		m.emission = Color(0.03, 0.14, 0.18)
		_tr_mats["water"] = m
	_bits(at, int(70 * size), b, _tr_mats["water"], 8.5 * size, 32.0, 1.5, -12.0, Vector3.UP, 1.1 * size)
	var q := QuadMesh.new()
	q.size = Vector2.ONE * 1.4 * size
	var p := _bits(at, 8, q, preload("res://scripts/game/cave_look.gd").mist(), 2.6 * size, 50.0, 1.4, -1.0, Vector3.UP, 0.8 * size)
	var g := Gradient.new()
	g.set_color(0, Color(0.6, 0.8, 0.88, 0.3))
	g.set_color(1, Color(0.6, 0.8, 0.88, 0.0))
	p.color_ramp = g
