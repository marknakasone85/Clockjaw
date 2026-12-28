extends Node3D
## What you can only see from up in the plane: the forest going on past the edge of the map, and a dead city on the horizon.
## Only for looks, and only there during a flight.

const GD := preload("res://scripts/data/game_data.gd")
const Foliage := preload("res://scripts/game/foliage.gd")
const REACH := 170.0              # how much further the forest goes on

var _city: MeshInstance3D
var _mat: ShaderMaterial


func make(w: Node3D) -> void:
	name = "SkyView"
	visible = false
	var r := RandomNumberGenerator.new()
	r.seed = 99
	var at: Array = [[], [], []]
	var side := int((GD.HALF + REACH) * 2.0 / 8.6)
	for i in side:
		for j in side:
			var p := Vector2((i + r.randf_range(0.1, 0.9)) * 8.6, (j + r.randf_range(0.1, 0.9)) * 8.6) - Vector2.ONE * (GD.HALF + REACH)
			if maxf(absf(p.x), absf(p.y)) < GD.HALF - 1.0 or p.length() > GD.HALF + REACH:
				continue
			var s := r.randf_range(0.85, 1.35)
			at[r.randi() % 3].append(Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3(s * 1.15, s, s * 1.15)), Vector3(p.x, 9.0 + 3.0 * sin(p.x * 0.021) * cos(p.y * 0.017), p.y)))
	for k in 3:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = Foliage.tree(k, true)
		mm.instance_count = at[k].size()
		for i in at[k].size():
			mm.set_instance_transform(i, at[k][i])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	var b := Foliage.Kit.MM.MB.new()                                  # the ground under them: four dark strips round the map
	b.dirt = 0.0
	b.raw(Color(0.028, 0.034, 0.016), 1.0)
	var h := GD.HALF
	var o := GD.HALF + 420.0
	for e: Array in [[Vector3(0, -1.4, -(h + o) * 0.5), Vector3(o * 2, 20, o - h)], [Vector3(0, -1.4, (h + o) * 0.5), Vector3(o * 2, 20, o - h)], [Vector3(-(h + o) * 0.5, -1.4, 0), Vector3(o - h, 20, h * 2)], [Vector3((h + o) * 0.5, -1.4, 0), Vector3(o - h, 20, h * 2)]]:
		b.box(e[0], e[1])
	var n := 120                                                      # and a dark bank along the edge, or you'd look in under the hills
	for i in n:
		for s: float in [-1.0, 1.0]:
			for ax in 2:
				var a := -h + i * h * 2.0 / n
				var c := -h + (i + 1) * h * 2.0 / n
				var p := Vector3(a, 0, s * h) if ax == 0 else Vector3(s * h, 0, a)
				var q := Vector3(c, 0, s * h) if ax == 0 else Vector3(s * h, 0, c)
				var up := Vector3(0, w.ground(p.x, p.z), 0)
				var up2 := Vector3(0, w.ground(q.x, q.z), 0)
				var out := Vector3(0, 0, s) if ax == 0 else Vector3(s, 0, 0)
				b.quad(p + up, q + up2, q + up2 * 0.0 + out * 6.0, p + up * 0.0 + out * 6.0, out + Vector3(0, 0.5, 0))
	var floor_ := MeshInstance3D.new()
	floor_.mesh = b.commit("beyond")
	floor_.mesh.surface_set_material(0, Foliage.Kit.material())
	floor_.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(floor_)
	_make_city(w)


## Broken towers, nearly the colour of the haze, straight on from the end of the runway.
func _make_city(w: Node3D) -> void:
	var u: Vector2 = w.strip["u"]
	var v: Vector2 = w.strip["v"]
	var o: Vector2 = Vector2(w.strip["b"]) + u * 740.0 + v * (175.0 if (Vector2.ZERO - Vector2(w.strip["a"])).dot(v) >= 0.0 else -175.0)          # (to the side it'll turn to)
	var r := RandomNumberGenerator.new()
	r.seed = 12
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	var piece := func(x: float, wide: float, low: float, tall: float, tall2: float, back: float, dark: float) -> void:
		var p := o + v * x + u * back
		var a := Vector3(p.x - v.x * wide * 0.5, 0, p.y - v.y * wide * 0.5)
		var c := Vector3(p.x + v.x * wide * 0.5, 0, p.y + v.y * wide * 0.5)
		var q := [a + Vector3(0, low, 0), c + Vector3(0, low, 0), c + Vector3(0, tall2, 0), a + Vector3(0, tall, 0)]
		for i: int in [0, 1, 2, 0, 2, 3]:
			verts.append(q[i])
			cols.append(Color(dark, clampf((q[i] as Vector3).y / 60.0, 0.0, 1.0), 0, 1))
	for i in 46:
		var x := (i - 22.5) * 13.5 + r.randf_range(-6, 6)
		var mid := exp(-pow(x / 150.0, 2.0))
		var tall := (30.0 + 120.0 * mid * r.randf_range(0.45, 1.1)) * (1.0 if r.randf() > 0.3 else 0.6)
		var wide := r.randf_range(11.0, 24.0)
		var back := r.randf_range(0.0, 160.0)
		var dark := r.randf_range(0.55, 1.0) * (1.0 - back / 400.0)
		piece.call(x, wide, -20.0, tall, tall * r.randf_range(0.72, 1.0), back, dark)
		if r.randf() < 0.45:                                             # one corner still standing, and bare girders
			piece.call(x - wide * 0.38, wide * 0.24, tall * 0.7, tall * r.randf_range(1.05, 1.22), tall * 1.02, back, dark)
			piece.call(x + wide * 0.3, wide * 0.05, tall * 0.6, tall * 1.16, tall * 1.16, back, dark)
	piece.call(-66.0, 14.0, -20.0, 205.0, 158.0, 20.0, 1.0)            # the tallest one, snapped off
	piece.call(41.0, 22.0, -20.0, 158.0, 166.0, 60.0, 0.9)
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = verts
	a[Mesh.ARRAY_COLOR] = cols
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	_city = MeshInstance3D.new()
	_city.mesh = m
	_city.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mat = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;
uniform vec3 haze : source_color = vec3(0.5, 0.55, 0.55);
uniform float much = 1.0;
void fragment() {
	vec3 dark = haze * vec3(0.42, 0.47, 0.55);
	ALBEDO = mix(haze, dark, COLOR.r * smoothstep(0.0, 0.8, COLOR.g) * 0.95 * much);
	ALPHA = much;
}"""
	_mat.shader = sh
	_city.material_override = _mat
	add_child(_city)


## The city's the colour of the haze, whatever time it is; you only see it from high enough up.
func show_it(w: Node3D, eye: Vector3) -> void:
	_mat.set_shader_parameter("haze", (w.env as Environment).fog_light_color)
	_mat.set_shader_parameter("much", smoothstep(9.0, 26.0, eye.y - w.ground(eye.x, eye.z)))
