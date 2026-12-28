extends Node3D
## The forest: hills, a dirt track, thousands of trees, old camps, wrecks and cabins, heaps of scrap, light and fog.
## Everybody builds exactly the same forest from the same seed (rng only; never change the order on one side).

const GD := preload("res://scripts/data/game_data.gd")
const Kit := preload("res://scripts/game/kit.gd")
const Foliage := preload("res://scripts/game/foliage.gd")
const Bunker := preload("res://scripts/game/bunker.gd")
const Sites := preload("res://scripts/game/sites.gd")
const Prints := preload("res://scripts/game/prints.gd")
const Airfield := preload("res://scripts/game/airfield.gd")
const City := preload("res://scripts/game/city.gd")
const Caves := preload("res://scripts/game/caves.gd")
const Mysteries := preload("res://scripts/game/mysteries.gd")
const STEP := 2.0                 # metres between the points of the ground
const N := 240                    # squares of ground along each side
const CELL := 40.0                # trees are drawn and bumped into in squares this big
const PLANTS := 16.0              # ferns and grass, in smaller squares made as you come near

var bunker: Bunker
var env: Environment
var _sky: ShaderMaterial
var _sky_at := -9.0               # the hour the sky was last painted for
var _sky_murk := 0.0
var _sky_under := 0.0
var _planted := -1
var sun: DirectionalLight3D
var rng := RandomNumberGenerator.new()
var places: Array = []            # {kind, name, pos (Vector2), r}
var roads: Array = []             # [Vector2, Vector2]
var scrap_spots: Array = []       # Vector3
var car_spots: Array = []         # [Vector3, yaw]
var tree_pos := PackedVector3Array()
var tree_size := PackedFloat32Array()
var tree_kind := PackedByteArray()
var tree_yaw := PackedFloat32Array()
var cut := {}                     # chopped trees: id -> true
var strip := {}                   # the old airstrip (airfield.gd): {a, b, u, v, side, h0, h1, plane, shed}, or {} in a forest from before 0.10
var city: City = null             # the dead city, far to the east (null in a forest without an airstrip)
var caves: Caves = null           # the caves, far to the west (their mouths are in the forest)
var myst: Mysteries               # clocks in trees, a tiny door, painted stones, something that fell down
var night_eye := 0.0             # 1 = you've got night vision on: there's more light than there is (goggles.gd)
var dark := 0.0                   # 1 = down in a cave: hardly any light at all
var forest_scrap := 0             # the first so many heaps of scrap are in the forest, the others in the city
var murk := 0.0                   # 1 = in the city: its light is browner, and hazier
var clean := 0.0                  # ... until the fire has been through it (1): then the sun comes out
var hidden := Vector3.ZERO        # the ring of 13 stones: page 14 of the creature book shows where
var _tree_cells := {}             # Vector2i (8 m squares) -> [ids]
var _tree_mm: Array = []          # id -> [near multimesh, far multimesh, number in them]
var _tree_shapes: Array = []      # id -> CollisionShape3D
var _h := PackedFloat32Array()
var _hills := FastNoiseLite.new()
var _bumps := FastNoiseLite.new()
var _glades := FastNoiseLite.new()
var _trimmed := {}               # tree -> [how high its branches start, its node]
var _plants := {}                 # squares of plants made so far: Vector2i -> [nodes]
var trucks: Array = []            # where old tire tracks lead, and where somebody can crash: see prints.plan
var _lanes := {}                  # squares (0.5 m) something has driven over: no plants there
var _bare: Array = []             # [where, how wide]: nothing grows here (there's a hut on it)
var _plant_queue := 0.0
var _under := 0.0                 # 0 = in the forest, 1 = down in the bunker
var aloft := 0.0                  # 1 = high up in the plane: you see much further (plane.gd)
var _far_trees: Array = []


## avoid: where things were built before there were caves (no cave opens there). air: is there an airstrip? (Not in a forest that was saved before there were any: it must keep the ground it had.)
func build(sd: int, air := true, avoid := []) -> void:
	rng.seed = sd
	_hills.seed = sd * 3 + 1
	_hills.frequency = 0.0075
	_hills.fractal_octaves = 2
	_bumps.seed = sd * 5 + 2
	_bumps.frequency = 0.045
	_bumps.fractal_octaves = 2
	_glades.seed = sd * 7 + 3
	_glades.frequency = 0.021
	_glades.fractal_octaves = 1
	_environment()
	_plan()
	if air:
		strip = Airfield.plan(self, sd)
	_heights()
	_ground()
	bunker = Bunker.new()
	bunker.name = "Bunker"
	add_child(bunker)
	bunker.build()
	Sites.build_all(self)
	if not strip.is_empty():
		Airfield.build(self)
	_plant_trees()
	_scrap()
	_hide(sd)
	trucks = Prints.plan(self, sd)
	if not trucks.is_empty() and trucks[-1].has("strip"):
		Airfield.signpost(self, trucks[-1]["trail"])
	_walls()
	forest_scrap = scrap_spots.size()
	if air and not strip.is_empty():
		var t0 := Time.get_ticks_msec()
		city = City.new()
		add_child(city)
		city.build(sd)
		city.visible = false
		scrap_spots.append_array(city.scrap)
		print("BUILD city: %d ms" % (Time.get_ticks_msec() - t0))
	var t1 := Time.get_ticks_msec()
	caves = Caves.new()
	add_child(caves)
	caves.build(sd, self, avoid)
	caves.visible = false
	myst = Mysteries.new()
	add_child(myst)
	myst.build(self, sd, avoid)
	print("BUILD all of the caves: %d ms" % (Time.get_ticks_msec() - t1))


## Somewhere nobody goes: far from the track and the camps, flat, with no trees. (Its own dice: `rng` stays in step.)
func _hide(sd: int) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = sd * 11 + 5
	var best := INF
	for i in 900:
		var p := Vector2(r.randf_range(-188, 188), r.randf_range(-188, 188))
		if p.length() < 90.0 or road_gap(p) < 18.0 or strip_gap(p) < 26.0 or places.any(func(o: Dictionary) -> bool: return p.distance_to(o["pos"]) < 32.0):
			continue
		var at := Vector3(p.x, ground(p.x, p.y), p.y)
		var bad := trees_near(at, 5.4).size() * 3.0 + scrap_spots.filter(func(s: Vector3) -> bool: return s.distance_to(at) < 6.0).size() * 5.0
		for k in 8:
			bad += absf(ground(at.x + cos(k * 0.785) * 4.0, at.z + sin(k * 0.785) * 4.0) - at.y) * 0.4
		if bad < best:
			best = bad
			hidden = at
	Sites.hidden(self, hidden)
	_bare.append([Vector2(hidden.x, hidden.z), 5.6])


# ---------------------------------------------------------------- where everything is
func _plan() -> void:
	# the track: across the forest past the elevator, and a branch to the north
	var z := 25.0
	var pts: Array = [Vector2(0, 25.0)]
	for i in 6:
		z = clampf(z + rng.randf_range(-22.0, 22.0), -70.0, 110.0)
		pts.append(Vector2((i + 1) * 40.0, z))
	z = 25.0
	for i in 6:
		z = clampf(z + rng.randf_range(-22.0, 22.0), -70.0, 110.0)
		pts.push_front(Vector2(-(i + 1) * 40.0, z))
	for i in pts.size() - 1:
		roads.append([pts[i], pts[i + 1]])
	var from: Vector2 = pts[4] if rng.randf() < 0.5 else pts[8]
	var x := from.x
	for i in 6:
		x = clampf(x + rng.randf_range(-24.0, 24.0), -150.0, 150.0)
		var to := Vector2(x, from.y - 40.0)
		roads.append([from, to])
		from = to
		if from.y < -GD.HALF:
			break
	var kinds: Array = [["camp", "Old Camp", 9.0], ["camp", "Quiet Camp", 9.0], ["camp", "Torn Tents", 9.0], ["camp", "Last Camp", 9.0], ["cabin", "Broken Cabin", 8.0], ["cabin", "Hunter's Cabin", 8.0], ["mast", "Radio Mast", 8.0]]
	for k: Array in kinds:
		for tries in 400:
			var p := Vector2(rng.randf_range(-190, 190), rng.randf_range(-190, 190))
			var far := p.length() > (48.0 if k[0] == "camp" else 80.0) and road_gap(p) > 13.0
			for o: Dictionary in places:
				far = far and p.distance_to(o["pos"]) > 48.0
			if far:
				places.append({"kind": k[0], "name": k[1], "pos": p, "r": k[2], "yaw": rng.randf() * TAU})
				break
	# wrecks at the side of the track
	for i in 4:
		for tries in 200:
			var s: Array = roads[rng.randi() % roads.size()]
			var d := ((s[1] as Vector2) - (s[0] as Vector2)).normalized()
			var p: Vector2 = (s[0] as Vector2).lerp(s[1], rng.randf()) + d.orthogonal() * (4.6 if rng.randf() < 0.5 else -4.6)
			if p.length() < 34.0 or maxf(absf(p.x), absf(p.y)) > 200.0 or places.any(func(o: Dictionary) -> bool: return p.distance_to(o["pos"]) < 30.0):
				continue
			places.append({"kind": "wreck", "name": "Wrecked Car", "pos": p, "r": 3.6, "yaw": atan2(-d.x, -d.y) + rng.randf_range(-0.5, 0.5)})
			break
	# the vehicles: on the track, the first ones not far away
	var at: Array = [[26.0, 1.0], [30.0, -1.0], [95.0, 1.0], [120.0, -1.0]]
	for e: Array in at:
		var want: float = float(e[0]) * float(e[1])
		for s: Array in roads:
			var a: Vector2 = s[0]
			var b: Vector2 = s[1]
			if absf(b.x - a.x) > 30.0 and want >= minf(a.x, b.x) and want < maxf(a.x, b.x):
				var p := a.lerp(b, (want - a.x) / (b.x - a.x))
				var d := (b - a).normalized()
				car_spots.append([Vector3(p.x, 0, p.y), atan2(-d.x, -d.y) + rng.randf_range(-0.3, 0.3)])
				break


## How far this is from the middle of the nearest bit of track.
func road_gap(p: Vector2) -> float:
	var d := 9999.0
	for s: Array in roads:
		d = minf(d, p.distance_to(Geometry2D.get_closest_point_to_segment(p, s[0], s[1])))
	return d


## How far this is from the airstrip and the bit beside it where the shed is (0 = on it; 999 = there isn't one).
func strip_gap(p: Vector2) -> float:
	return Airfield.gap(strip, p) if not strip.is_empty() else 999.0


func _heights() -> void:
	_h.resize((N + 1) * (N + 1))
	var flat: Array = []
	for p: Dictionary in places:
		if not p["kind"] in ["wreck", "strip"]:
			flat.append([p["pos"], p["r"], _raw(p["pos"].x, p["pos"].y)])
	for j in N + 1:
		for i in N + 1:
			var x := i * STEP - GD.HALF
			var z := j * STEP - GD.HALF
			var h := _raw(x, z)
			for f: Array in flat:
				var d := Vector2(x, z).distance_to(f[0])
				if d < float(f[1]) + 9.0:
					h = lerpf(f[2], h, smoothstep(float(f[1]), float(f[1]) + 9.0, d))
			_h[j * (N + 1) + i] = h if strip.is_empty() else Airfield.level(strip, Vector2(x, z), h)


func _raw(x: float, z: float) -> float:
	var h := _hills.get_noise_2d(x, z) * 9.0 + _bumps.get_noise_2d(x, z) * 1.1
	h *= smoothstep(13.0, 46.0, Vector2(x, z).length())
	var e := maxf(absf(x), absf(z))
	return h + smoothstep(GD.EDGE - 8.0, GD.HALF, e) * 11.0


## How high the ground is here (exactly the ground you see and stand on).
func ground(x: float, z: float) -> float:
	if x > 800.0:                             # (the city's streets are flat)
		return 0.0
	if x < -800.0 and caves:
		return caves.floor_at(Vector2(x - Caves.ORIGIN.x, z - Caves.ORIGIN.z))
	var fx := clampf((x + GD.HALF) / STEP, 0.0, N - 0.001)
	var fz := clampf((z + GD.HALF) / STEP, 0.0, N - 0.001)
	var i := int(fx)
	var j := int(fz)
	fx -= i
	fz -= j
	var k := j * (N + 1) + i
	var a := _h[k]
	var b := _h[k + 1]
	var c := _h[k + N + 1]
	var d := _h[k + N + 2]
	# (each square is two triangles, cut from corner b to corner c)
	if fx + fz <= 1.0:
		return a + (b - a) * fx + (c - a) * fz
	return d + (c - d) * (1.0 - fx) + (b - d) * (1.0 - fz)


func on_ground(p: Vector3) -> Vector3:
	return Vector3(p.x, ground(p.x, p.z), p.z)


func slope(x: float, z: float) -> Vector3:
	return Vector3(ground(x - 1.0, z) - ground(x + 1.0, z), 2.0, ground(x, z - 1.0) - ground(x, z + 1.0)).normalized()


func _ground() -> void:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/ground.gdshader")
	mat.set_shader_parameter("noise_tex", _noise_picture(FastNoiseLite.TYPE_VALUE, 0.125, 1))
	mat.set_shader_parameter("fbm_tex", _noise_picture(FastNoiseLite.TYPE_VALUE, 0.0625, 4))
	var far := PackedFloat32Array()          # how far each corner of the ground is from the track (up to 9 m)
	far.resize((N + 1) * (N + 1))
	far.fill(9.0)
	for s: Array in roads:
		var a: Vector2 = s[0]
		var b: Vector2 = s[1]
		for j in range(maxi(0, int((minf(a.y, b.y) - 9.0 + GD.HALF) / STEP)), mini(N, int((maxf(a.y, b.y) + 9.0 + GD.HALF) / STEP) + 1) + 1):
			for i in range(maxi(0, int((minf(a.x, b.x) - 9.0 + GD.HALF) / STEP)), mini(N, int((maxf(a.x, b.x) + 9.0 + GD.HALF) / STEP) + 1) + 1):
				var q := Vector2(i * STEP - GD.HALF, j * STEP - GD.HALF)
				far[j * (N + 1) + i] = minf(far[j * (N + 1) + i], q.distance_to(Geometry2D.get_closest_point_to_segment(q, a, b)))
	var lane := PackedFloat32Array()         # and from the middle of the airstrip (up to 30 m)
	lane.resize((N + 1) * (N + 1))
	lane.fill(30.0)
	if not strip.is_empty():
		for j in N + 1:
			for i in N + 1:
				var q := Vector2(i * STEP - GD.HALF, j * STEP - GD.HALF)
				lane[j * (N + 1) + i] = minf(30.0, q.distance_to(Geometry2D.get_closest_point_to_segment(q, strip["a"], strip["b"])))
	var body := StaticBody3D.new()
	body.name = "Ground"
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	const T := 20
	for tj in N / T:
		for ti in N / T:
			var v := PackedVector3Array()
			var n := PackedVector3Array()
			var uv := PackedVector2Array()
			var idx := PackedInt32Array()
			for j in T + 1:
				for i in T + 1:
					var gi := ti * T + i
					var gj := tj * T + j
					var x := gi * STEP - GD.HALF
					var z := gj * STEP - GD.HALF
					v.append(Vector3(x, _h[gj * (N + 1) + gi], z))
					n.append(slope(x, z))
					uv.append(Vector2(far[gj * (N + 1) + gi], lane[gj * (N + 1) + gi]))
			for j in T:
				for i in T:
					var x := (ti * T + i) * STEP - GD.HALF
					var z := (tj * T + j) * STEP - GD.HALF
					if x >= -2.0 and x < 2.0 and z >= -2.0 and z < 2.0:
						continue                          # the elevator's shaft
					var k := j * (T + 1) + i
					for q: int in [k, k + 1, k + T + 1, k + 1, k + T + 2, k + T + 1]:
						idx.append(q)
			var a := []
			a.resize(Mesh.ARRAY_MAX)
			a[Mesh.ARRAY_VERTEX] = v
			a[Mesh.ARRAY_NORMAL] = n
			a[Mesh.ARRAY_TEX_UV] = uv
			a[Mesh.ARRAY_INDEX] = idx
			var m := ArrayMesh.new()
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
			var mi := MeshInstance3D.new()
			mi.mesh = m
			mi.material_override = mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
			var faces := PackedVector3Array()
			for q in idx:
				faces.append(v[q])
			var cs := CollisionShape3D.new()
			var sh := ConcavePolygonShape3D.new()
			sh.set_faces(faces)
			sh.backface_collision = true
			cs.shape = sh
			body.add_child(cs)


static var _pictures := {}

static func _noise_picture(kind: int, freq: float, octaves: int) -> ImageTexture:
	var key := "%d_%d" % [int(freq * 10000.0), octaves]
	if not _pictures.has(key):
		var f := FastNoiseLite.new()
		f.noise_type = kind as FastNoiseLite.NoiseType
		f.seed = 11
		f.frequency = freq
		f.fractal_type = FastNoiseLite.FRACTAL_FBM if octaves > 1 else FastNoiseLite.FRACTAL_NONE
		f.fractal_octaves = octaves
		var im := f.get_seamless_image(512, 512)
		im.generate_mipmaps()
		_pictures[key] = ImageTexture.create_from_image(im)
	return _pictures[key]


## You can't leave the forest.
func _walls() -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	for s: float in [-1.0, 1.0]:
		for ax in 2:
			var cs := CollisionShape3D.new()
			var sh := BoxShape3D.new()
			sh.size = Vector3(1.0, 60.0, GD.HALF * 2.0) if ax == 0 else Vector3(GD.HALF * 2.0, 60.0, 1.0)
			cs.shape = sh
			cs.position = Vector3(s * (GD.EDGE + 2.0), 15.0, 0) if ax == 0 else Vector3(0, 15.0, s * (GD.EDGE + 2.0))
			body.add_child(cs)


# ---------------------------------------------------------------- trees
## Is there room for something here? (not on the track, in a camp or by the elevator)
func room(p: Vector2, gap: float) -> bool:
	if p.length() < 11.0 + gap or road_gap(p) < 2.6 + gap or (not strip.is_empty() and Airfield.gap(strip, p) < 1.0 + gap):
		return false
	for o: Dictionary in places:
		if p.distance_to(o["pos"]) < float(o["r"]) + gap:
			return false
	for c: Array in car_spots:
		if p.distance_to(Vector2(c[0].x, c[0].z)) < 3.2 + gap:
			return false
	return true


func _plant_trees() -> void:
	var by_cell := {}                       # cell -> [ids per kind]
	var side := int((GD.HALF * 2.0 - 8.0) / GD.TREE_GAP)
	for j in side:
		for i in side:
			var p := Vector2((i + 0.5 + rng.randf_range(-0.36, 0.36)) * GD.TREE_GAP, (j + 0.5 + rng.randf_range(-0.36, 0.36)) * GD.TREE_GAP) - Vector2.ONE * (GD.HALF - 4.0)
			var dice := rng.randf()
			var size := rng.randf_range(0.78, 1.3)
			var turn := rng.randf() * TAU
			if not room(p, 1.0) or _glades.get_noise_2dv(p) < -0.52 or (not strip.is_empty() and Airfield.in_the_way(strip, p)):
				continue
			var kind := int(dice * 100.0) % 4
			if dice > 0.95:
				kind = Foliage.DEAD
			elif dice > 0.85:
				kind = Foliage.YOUNG
			var id := tree_pos.size()
			tree_pos.append(Vector3(p.x, ground(p.x, p.y) - 0.05, p.y))
			tree_size.append(size)
			tree_kind.append(kind)
			tree_yaw.append(turn)
			_tree_mm.append(null)
			_tree_shapes.append(null)
			var small := Vector2i(floori(p.x / 8.0), floori(p.y / 8.0))
			if not _tree_cells.has(small):
				_tree_cells[small] = []
			_tree_cells[small].append(id)
			var c := Vector2i(floori(p.x / CELL), floori(p.y / CELL))
			if not by_cell.has(c):
				by_cell[c] = []
				for k in Foliage.KINDS:
					by_cell[c].append([])
			by_cell[c][kind].append(id)
	var shapes := {}                         # trunks of about the same width share a shape
	for c: Vector2i in by_cell:
		var mid := Vector3(c.x * CELL + CELL * 0.5, 0, c.y * CELL + CELL * 0.5)
		var body := StaticBody3D.new()
		body.name = "Trees_%d_%d" % [c.x, c.y]
		body.collision_layer = 1
		body.collision_mask = 0
		body.position = mid
		add_child(body)
		for kind in Foliage.KINDS:
			var ids: Array = by_cell[c][kind]
			if ids.is_empty():
				continue
			var mms: Array = []
			for far in 2:
				var mm := MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_3D
				mm.mesh = Foliage.tree(kind, far == 1)
				mm.instance_count = ids.size()
				var mi := MultiMeshInstance3D.new()
				mi.multimesh = mm
				mi.position = mid
				if far == 0:
					mi.visibility_range_end = 60.0
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF          # (the simple tree casts it: see below)
				else:
					mi.visibility_range_begin = 60.0
					mi.visibility_range_end = 190.0
					_far_trees.append(mi)
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				add_child(mi)
				mms.append(mm)
				if far == 1:
					var sh := MultiMeshInstance3D.new()
					sh.multimesh = mm
					sh.position = mid
					sh.visibility_range_end = 125.0
					sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
					add_child(sh)
			for i in ids.size():
				var id: int = ids[i]
				var t := tree_xf(id)
				t.origin -= mid
				mms[0].set_instance_transform(i, t)
				mms[1].set_instance_transform(i, t)
				_tree_mm[id] = [mms[0], mms[1], i]
				var r := snappedf(trunk(id), 0.04)
				if not shapes.has(r):
					var sh := CylinderShape3D.new()
					sh.radius = r
					sh.height = 16.0
					shapes[r] = sh
				var cs := CollisionShape3D.new()
				cs.shape = shapes[r]
				cs.position = t.origin + Vector3(0, 7.5, 0)
				body.add_child(cs)
				_tree_shapes[id] = cs


func tree_xf(id: int) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, tree_yaw[id]).scaled(Vector3.ONE * tree_size[id]), tree_pos[id])


## How thick the trunk is (half its width) about as high as your chest.
func trunk(id: int) -> float:
	return (Foliage.TRUNK if tree_kind[id] != Foliage.YOUNG else 0.2) * tree_size[id] * 0.96


## The trees standing within r of here.
func trees_near(at: Vector3, r: float) -> Array:
	var out: Array = []
	for cx in range(floori((at.x - r) / 8.0), floori((at.x + r) / 8.0) + 1):
		for cz in range(floori((at.z - r) / 8.0), floori((at.z + r) / 8.0) + 1):
			for id: int in _tree_cells.get(Vector2i(cx, cz), []):
				if not cut.has(id) and Vector2(tree_pos[id].x - at.x, tree_pos[id].z - at.z).length() < r:
					out.append(id)
	return out


func nearest_tree(at: Vector3, r: float) -> int:
	var best := -1
	for id: int in trees_near(at, r):
		var d := Vector2(tree_pos[id].x - at.x, tree_pos[id].z - at.z).length()
		if d < r:
			r = d
			best = id
	return best


## The same spot, moved off a tree if there's one standing there (Clockjaw's feet).
func off_tree(at: Vector3) -> Vector3:
	var id := nearest_tree(at, 0.95)
	if id >= 0:
		var d := Vector3(at.x - tree_pos[id].x, 0, at.z - tree_pos[id].z)
		at = Vector3(tree_pos[id].x, at.y, tree_pos[id].z) + (d.normalized() if d.length() > 0.01 else Vector3.RIGHT) * 0.95
	if maxf(absf(at.x), absf(at.z)) < 3.1:          # nor on the elevator
		var d := Vector3(at.x, 0, at.z)
		at = (d.normalized() if d.length() > 0.01 else Vector3.BACK) * 4.0 + Vector3(0, at.y, 0)
	return at


## Strong enough for a tree house?
func holds(id: int) -> bool:
	return tree_kind[id] < Foliage.YOUNG and tree_size[id] >= 0.78


## A tree comes down (away from where it was chopped), or is just gone (dir zero: it was cut before you got here).
func fell(id: int, dir: Vector3) -> void:
	if cut.has(id) or id < 0 or id >= tree_pos.size():
		return
	cut[id] = true
	var gone := Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3(0, -50, 0))
	var e: Array = _tree_mm[id]
	(e[0] as MultiMesh).set_instance_transform(e[2], gone)
	(e[1] as MultiMesh).set_instance_transform(e[2], gone)
	(_tree_shapes[id] as Node).queue_free()
	_tree_shapes[id] = null
	if _trimmed.has(id):
		(_trimmed[id][1] as Node).queue_free()
		_trimmed.erase(id)
	var st := MeshInstance3D.new()
	st.mesh = Foliage.stump()
	st.transform = tree_xf(id)
	st.visibility_range_end = 90.0
	add_child(st)
	if dir == Vector3.ZERO:
		return
	var n := MeshInstance3D.new()
	n.mesh = Foliage.tree(tree_kind[id])
	n.transform = tree_xf(id)
	n.position.y += 0.45
	add_child(n)
	dir.y = 0.0
	var ax := Vector3.UP.cross(dir.normalized()).normalized()
	var was := n.basis
	var tw := n.create_tween()
	tw.tween_method(_tip.bind(n, was, ax), 0.0, 1.0, 2.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_interval(6.0)
	tw.tween_property(n, "position:y", n.position.y - 3.0, 4.0)
	tw.tween_callback(n.queue_free)


## How high up this tree a tree house can go (its floor): the top of the tree has to stay above the roof.
func highest(id: int) -> float:
	return clampf(floorf((float(Foliage.TALL[tree_kind[id]]) * tree_size[id] * 0.8 - 2.9) * 2.0) * 0.5, GD.TREE_FLOOR, GD.TREE_HIGH)


## How thick the trunk is (half its width) this far up (0 = the tree doesn't go up that far).
func trunk_at(id: int, up: float) -> float:
	var k := up / (float(Foliage.TALL[tree_kind[id]]) * tree_size[id])
	return trunk(id) * pow(1.0 - maxf(k, 0.0), 0.75) + 0.02 if k < 1.0 else 0.0


## Something goes up in this tree, or past it: the branches lower than `top` (metres above its foot) come off.
func trim(id: int, top: float) -> void:
	if cut.has(id) or (_trimmed.has(id) and float(_trimmed[id][0]) >= top):
		return
	if _trimmed.has(id):
		(_trimmed[id][1] as Node).queue_free()
	var gone := Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3(0, -50, 0))
	var e: Array = _tree_mm[id]
	(e[0] as MultiMesh).set_instance_transform(e[2], gone)
	(e[1] as MultiMesh).set_instance_transform(e[2], gone)
	var n := Node3D.new()
	n.transform = tree_xf(id)
	for i in 3:                               # from close by, from far away, and its shadow: like the other trees
		var m := MeshInstance3D.new()
		m.mesh = Foliage.trimmed(tree_kind[id], top / tree_size[id], i > 0)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if i < 2 else GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		m.visibility_range_begin = 60.0 if i == 1 else 0.0
		m.visibility_range_end = [60.0, 190.0, 125.0][i]
		n.add_child(m)
	add_child(n)
	_trimmed[id] = [top, n]


func _tip(k: float, n: Node3D, was: Basis, ax: Vector3) -> void:
	n.basis = Basis(ax, k * 1.5) * was


# ---------------------------------------------------------------- scrap
func _scrap() -> void:
	for p: Dictionary in places:
		for i in (4 if p["kind"] != "wreck" else 3):
			var a := rng.randf() * TAU
			var q: Vector2 = p["pos"] + Vector2(cos(a), sin(a)) * rng.randf_range(float(p["r"]) * 0.45, float(p["r"]) + 1.0)
			scrap_spots.append(Vector3(q.x, ground(q.x, q.y), q.y))
	var tries := 0
	while scrap_spots.size() < GD.SCRAP_SPOTS and tries < 4000:
		tries += 1
		var p := Vector2(rng.randf_range(-GD.EDGE + 6, GD.EDGE - 6), rng.randf_range(-GD.EDGE + 6, GD.EDGE - 6))
		if tries < 14:                       # a few near the start, so the first minutes aren't empty
			p = Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(14.0, 34.0)
		if p.length() < 12.0 or road_gap(p) < 2.6 or nearest_tree(Vector3(p.x, 0, p.y), 1.1) >= 0 or strip_gap(p) < 2.0:
			continue
		scrap_spots.append(Vector3(p.x, ground(p.x, p.y), p.y))


# ---------------------------------------------------------------- ferns, grass, bushes, rocks and logs (only for looks)
## Make the squares of plants round here, nearest first, a few at a time.
func grow(eye: Vector3, most := 1) -> void:
	if eye.x < -800.0 or eye.y < ground(eye.x, eye.z) - 4.0:          # (nothing grows down in a cave)
		return
	var here := Vector2i(floori(eye.x / PLANTS), floori(eye.z / PLANTS))
	for ring in [3, 5, 6][Settings.plants]:
		for cx in range(here.x - ring, here.x + ring + 1):
			for cz in range(here.y - ring, here.y + ring + 1):
				if maxi(absi(cx - here.x), absi(cz - here.y)) != ring or _plants.has(Vector2i(cx, cz)):
					continue
				_plants[Vector2i(cx, cz)] = []
				_plant_square(cx, cz)
				most -= 1
				if most <= 0:
					return


func _plant_square(cx: int, cz: int) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = cx * 7919 + cz * 104729 + int(Net.cfg["seed"])
	var much: float = [0.35, 0.8, 1.35][Settings.plants]
	for e: Array in [["grass", 105, 44.0, 0.1], ["fern", 24, 62.0, 0.2], ["bush", 5, 80.0, 0.9], ["rock", 3, 90.0, 0.6], ["log", 1, 90.0, 2.4], ["mushrooms", 3, 18.0, 0.0]]:
		var at: Array = []
		if e[0] in ["log", "mushrooms"] and cx * PLANTS > 800.0:          # (not in the streets of the city)
			continue
		for i in int(e[1] * (much if e[0] in ["grass", "fern"] else 1.0)):
			var p := Vector2((cx + r.randf()) * PLANTS, (cz + r.randf()) * PLANTS)
			var s := r.randf_range(0.65, 1.35)
			var turn := r.randf() * TAU
			var g := _glades.get_noise_2d(p.x * 2.6, p.y * 2.6)
			if (e[0] == "grass" and g > 0.18) or (e[0] == "fern" and g < -0.1) or (e[0] == "log" and r.randf() > 0.4):
				continue
			if p.length() < 4.2 or (p.length() < 11.0 and e[0] != "grass") or road_gap(p) < (1.7 if e[0] == "grass" else 2.6 + float(e[3])):
				continue
			if not strip.is_empty() and e[0] == "grass" and Airfield.worn(strip, p):
				continue
			if e[0] != "grass" and not room(p, e[3]):
				continue
			if _lanes.has(Vector2i((p * 2.0).floor())):
				continue
			if _bare.any(func(q: Array) -> bool: return p.distance_to(q[0]) < float(q[1])):
				continue
			var b := Basis(Vector3.UP, turn)
			if e[0] == "rock":
				b = b.scaled(Vector3(r.randf_range(0.25, 0.75), r.randf_range(0.18, 0.5), r.randf_range(0.25, 0.75)) * (0.45 if p.x > 800.0 else 1.0))
			else:
				b = b.scaled(Vector3.ONE * s)
			var up := slope(p.x, p.y)
			b = Basis(Quaternion(Vector3.UP, up)) * b
			at.append(Transform3D(b, Vector3(p.x - cx * PLANTS, ground(p.x, p.y), p.y - cz * PLANTS)))
		if at.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = {"rock": Foliage.rock, "log": Foliage.log_, "mushrooms": Foliage.mushrooms}[e[0]].call() if e[0] in ["rock", "log", "mushrooms"] else Foliage.small(e[0])
		mm.instance_count = at.size()
		for i in at.size():
			mm.set_instance_transform(i, at[i])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.position = Vector3(cx * PLANTS, 0, cz * PLANTS)
		mi.visibility_range_end = float(e[2]) * [0.7, 1.0, 1.25][Settings.plants]
		mi.visibility_range_end_margin = 6.0
		_plants[Vector2i(cx, cz)].append(mi)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if e[0] in ["bush", "log"] and Settings.shadows >= 1 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)


## A hut's gone up here: the plants under it are gone.
func clear_plants(at: Vector3, r: float) -> void:
	var c := Vector2(at.x, at.z)
	_bare.append([c, r])
	for cell: Vector2i in _plants:
		var o := Vector2(cell) * PLANTS
		if absf(o.x + PLANTS * 0.5 - c.x) > PLANTS * 0.5 + r or absf(o.y + PLANTS * 0.5 - c.y) > PLANTS * 0.5 + r:
			continue
		for mi: MultiMeshInstance3D in _plants[cell]:
			var mm := mi.multimesh
			for i in mm.instance_count:
				var t := mm.get_instance_transform(i)
				if (o + Vector2(t.origin.x, t.origin.z)).distance_to(c) < r:
					mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3(0, -50, 0)))


## Something drove along here: the grass is flat in its tracks. half: how wide to each side.
func clear_lane(line: PackedVector3Array, half: float) -> void:
	var fresh := {}
	for at: Vector3 in line:
		for x in range(floori((at.x - half) * 2.0), floori((at.x + half) * 2.0) + 1):
			for z in range(floori((at.z - half) * 2.0), floori((at.z + half) * 2.0) + 1):
				var c := Vector2i(x, z)
				if not _lanes.has(c):
					_lanes[c] = true
					fresh[Vector2i(floori(x * 0.5 / PLANTS), floori(z * 0.5 / PLANTS))] = true
	for cell: Vector2i in fresh:
		var o := Vector2(cell) * PLANTS
		for mi: MultiMeshInstance3D in _plants.get(cell, []):
			var mm := mi.multimesh
			for i in mm.instance_count:
				var t := mm.get_instance_transform(i)
				if _lanes.has(Vector2i(((o + Vector2(t.origin.x, t.origin.z)) * 2.0).floor())):
					mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3(0, -50, 0)))


# ---------------------------------------------------------------- light and fog
func _environment() -> void:
	env = Environment.new()
	_sky = ShaderMaterial.new()
	_sky.shader = preload("res://shaders/sky.gdshader")
	var sky := Sky.new()
	sky.sky_material = _sky
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.1
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_sky_affect = 0.0                  # (the sky's own edge is the colour of the fog)
	env.fog_sun_scatter = 0.12
	env.ssao_radius = 1.4
	env.ssao_intensity = 2.2
	env.ssao_power = 1.6
	env.ssao_detail = 0.6
	env.ssil_radius = 6.0                     # light bouncing off things onto each other
	env.ssil_intensity = 0.8
	env.ssil_sharpness = 0.98
	env.ssr_max_steps = 28                    # puddles reflect the trees
	env.ssr_fade_in = 0.12
	env.ssr_fade_out = 2.5
	env.ssr_depth_tolerance = 0.4
	env.volumetric_fog_length = 56.0          # (this one makes the flashlight's beam and the shafts of light)
	env.volumetric_fog_detail_spread = 1.8
	env.volumetric_fog_anisotropy = 0.45
	env.volumetric_fog_ambient_inject = 0.25
	env.volumetric_fog_sky_affect = 0.0
	env.volumetric_fog_gi_inject = 0.0
	env.volumetric_fog_temporal_reprojection_enabled = true
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.08
	env.adjustment_contrast = 1.04
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.shadow_blur = 1.4
	sun.shadow_bias = 0.03
	sun.shadow_normal_bias = 1.2
	sun.light_angular_distance = 1.0
	sun.directional_shadow_fade_start = 0.85
	add_child(sun)
	Settings.picture_changed.connect(apply_picture)
	apply_picture()


## The forest's part of the picture settings: works at once, also in the middle of a game.
func apply_picture() -> void:
	var l := Settings.light
	env.ssao_enabled = l >= 1
	env.ssil_enabled = l >= 3                 # ("Max": it costs more than everything else here, and fog hides most of it)
	env.ssr_enabled = l >= 2
	env.volumetric_fog_enabled = l >= 1
	env.tonemap_exposure = 1.2 * Settings.bright
	var s := Settings.shadows
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if s >= 2 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = [30.0, 56.0, 80.0][s]
	sun.directional_shadow_split_1 = [0.25, 0.2, 0.08][s]
	sun.directional_shadow_split_2 = 0.22
	sun.directional_shadow_split_3 = 0.5
	sun.directional_shadow_blend_splits = s >= 2
	if _planted != Settings.plants:          # more (or less) grass: it all grows again
		_planted = Settings.plants
		for cell: Vector2i in _plants:
			for mi: Node in _plants[cell]:
				mi.queue_free()
		_plants.clear()


## From up in the plane you see the trees all the way to the edge.
func see_far(on: bool) -> void:
	for mi: MultiMeshInstance3D in _far_trees:
		mi.visibility_range_end = 0.0 if on else 190.0


## How bright the day is: 0 = night, 1 = full day.
static func daylight(hour: float) -> float:
	return smoothstep(5.0, 7.2, hour) * (1.0 - smoothstep(18.4, 20.4, hour))


func show_time(hour: float, underground: bool, delta: float) -> void:
	_under = move_toward(_under, 1.0 if underground else 0.0, delta * 1.6)
	var d := daylight(hour)
	var low := d * (1.0 - smoothstep(0.0, 1.0, clampf(minf(absf(hour - 6.6), absf(hour - 19.0)) / 1.7, 0.0, 1.0)))
	var fogc := Color(0.026, 0.04, 0.062).lerp(Color(0.5, 0.55, 0.55), d).lerp(Color(0.62, 0.4, 0.27), low * 0.75)
	var ambc := Color(0.3, 0.44, 0.62).lerp(Color(0.66, 0.74, 0.74), d).lerp(Color(0.75, 0.6, 0.52), low * 0.5)
	sun.rotation = Vector3(deg_to_rad(-lerpf(52.0, 20.0, low)), deg_to_rad(lerpf(-60.0, 60.0, clampf((hour - 6.0) / 14.0, 0.0, 1.0))), 0)
	sun.light_color = Color(0.5, 0.66, 0.95).lerp(Color(1.0, 0.94, 0.82), d).lerp(Color(1.0, 0.56, 0.28), low)
	sun.light_energy = lerpf(0.5, 1.2, d) * (1.0 - _under)
	sun.light_volumetric_fog_energy = lerpf(0.7, 1.1, d)
	sun.visible = _under < 0.98
	env.ambient_light_color = ambc.lerp(Color(0.8, 0.66, 0.5), _under)
	env.ambient_light_energy = lerpf(lerpf(0.34, 0.6, d), 0.12, _under)
	env.fog_light_color = fogc.lerp(Color(0.03, 0.028, 0.025), _under)
	env.fog_density = lerpf(lerpf(lerpf(0.026, 0.0165, d), 0.002, _under), lerpf(0.0085, 0.0041, d), aloft)
	if dark > 0.0:                            # a cave: what light there is comes from you, and it's cold
		env.ambient_light_color = env.ambient_light_color.lerp(Color(0.42, 0.52, 0.7), dark)
		env.ambient_light_energy = lerpf(env.ambient_light_energy, 0.16, dark)
		env.fog_light_color = env.fog_light_color.lerp(Color(0.006, 0.008, 0.011), dark)
		env.fog_density = lerpf(env.fog_density, 0.016, dark)
	if murk > 0.0:                            # the city: brown haze and a dim sun; and once it's clean, blue sky
		var brown := Color(0.03, 0.026, 0.024).lerp(Color(0.42, 0.35, 0.26), d).lerp(Color(0.55, 0.28, 0.14), low * 0.6)
		var fresh := Color(0.03, 0.045, 0.07).lerp(Color(0.56, 0.7, 0.84), d).lerp(Color(0.86, 0.58, 0.4), low * 0.7)
		fogc = fogc.lerp(brown.lerp(fresh, clean), murk)
		env.fog_light_color = fogc
		env.fog_density = lerpf(env.fog_density, lerpf(lerpf(0.021, 0.0125, d), lerpf(0.006, 0.0024, d), clean) * lerpf(1.0, 0.42, aloft), murk)
		env.ambient_light_color = ambc.lerp(Color(0.62, 0.55, 0.46).lerp(Color(0.66, 0.76, 0.9), clean), murk * d)
		env.ambient_light_energy = lerpf(env.ambient_light_energy, lerpf(0.85, lerpf(0.85, 0.9, clean), d), murk)
		sun.light_energy *= lerpf(1.0, lerpf(1.15, 1.6, clean), murk)
	env.tonemap_exposure = 1.2 * Settings.bright * (1.0 + 0.9 * night_eye)
	if night_eye > 0.0:
		env.ambient_light_energy += night_eye * (0.3 if dark > 0.5 else 0.45)
		env.fog_density *= 1.0 - 0.45 * night_eye
	if absf(hour - _sky_at) > 0.05 or absf(_under - _sky_under) > 0.001 or absf(murk + clean * 3.0 - _sky_murk) > 0.01:          # (painting it again costs a bit: only when it's changed)
		_sky_at = hour
		_sky_under = _under
		_sky_murk = murk + clean * 3.0
		var dim := 1.0 - _under
		_sky.set_shader_parameter("edge", fogc * dim)
		_sky.set_shader_parameter("top", (Color(0.008, 0.016, 0.034).lerp(Color(0.24, 0.32, 0.37), d).lerp(Color(0.2, 0.2, 0.28), low * 0.7).lerp(Color(0.012, 0.01, 0.012).lerp(Color(0.2, 0.17, 0.135), d).lerp(Color(0.012, 0.024, 0.05).lerp(Color(0.13, 0.32, 0.62), d), clean), murk)) * dim)
		_sky.set_shader_parameter("glow", Color(1.0, 0.92, 0.78).lerp(Color(1.0, 0.45, 0.18), low))
		_sky.set_shader_parameter("glow_much", (0.16 * d + 0.6 * low) * dim)
		_sky.set_shader_parameter("night", (1.0 - d) * dim)
		_sky.set_shader_parameter("drift", hour * 0.22)
		_sky.set_shader_parameter("sun_at", sun.basis.z)
	if env.volumetric_fog_enabled:
		env.volumetric_fog_density = lerpf(lerpf(0.02, 0.012, d), 0.012, _under) * (1.0 - 0.75 * aloft)
		env.volumetric_fog_sky_affect = lerpf(0.85, 0.0, d)          # (at night the mist is lighter than the sky: without this the gaps in the trees were black holes)
		env.volumetric_fog_albedo = Color(0.6, 0.68, 0.75).lerp(Color(0.85, 0.88, 0.86), d)
		env.volumetric_fog_emission = Color.BLACK
