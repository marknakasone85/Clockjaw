extends Node3D
## Everything that's left on the ground: footprints (whoever walks leaves them, on every computer by itself, and they fade
## after a few minutes), tire tracks, and where the old tracks lead: a truck or a motorbike with scrap in it, or somebody
## who has crashed and needs a medikit. Where those are comes from the seed (plan(), with its own dice); which crashes there
## are now is the host's choice (st["crash"]), and so is which loads have been taken (st["loads"]).

const GD := preload("res://scripts/data/game_data.gd")
const CarModels := preload("res://scripts/game/car_models.gd")
const Model := preload("res://scripts/game/beast_model.gd")
const LIFE := 300.0               # how long a footprint lasts (s)
const FEET := 1400
const TREADS := 1500
const WALK := 1.9                 # how fast the driver walks off
## Which shape, how wide, how long: for each creature (Clockjaw has two different feet).
const SHAPES := {"boot": [0, 0.13, 0.31], "stranger": [0, 0.13, 0.31], "driver": [0, 0.13, 0.31], "copycat": [1, 0.12, 0.27], "watcher": [1, 0.11, 0.36], "bigfoot": [2, 0.27, 0.52],
	"bonehowl": [3, 0.3, 0.42], "stag": [4, 0.21, 0.26], "crawler": [5, 0.17, 0.21], "iron": [6, 1.6, 1.9], "root": [7, 1.8, 2.0], "longlegs": [8, 0.45, 0.45], "grey": [9, 0.11, 0.17], "searchlight": [12, 0.62, 0.72]}
const LOOKS := {0: "Boots. Somebody walked here.", 1: "Bare feet, out here? Whose are they?", 2: "A HUGE bare foot! Whose is that?", 3: "Three long claws. What was that?", 4: "Hooves, but far too big for a deer.",
	5: "Hands. Something walked here on its hands.", 6: "Something ENORMOUS walked here.", 7: "Something ENORMOUS walked here.", 8: "Deep holes in the ground, all in a row.", 9: "Little feet, with three toes.", 12: "Round plates with a spike. What has feet like that?"}

var game: Node
var now := 0.0
var trucks := {}                  # number in world.trucks -> its node (the ones that are there now)
var drivers := {}                 # -> [model, path or [], how far along it]
var seen := {}                    # trails you've come across: number -> {bit: true}, for the map
var near_trail := -1              # the one you're standing by, and what's at the end of it hasn't been found
var near_at := Vector3.ZERO       # a bit further along it
var _mm: Array = []               # [footprints, treads]
var _next := [0, 0]
var _who: Array = []              # footprint -> [whose, where, when]
var _mats: Array = []
var _last := {}                   # who -> [where the last print was, which foot]
var _look_t := 0.0
var _told := {}                   # whose footprints you've been told about -> when
var _moan := 4.0


# ================================================================= where things are (the same on every computer)
## 3 loads (a truck, a motorbike, a truck) and 6 places where somebody can crash, each with its trail from the road.
static func plan(w: Node3D, sd: int) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = sd * 17 + 9
	var out: Array = []
	for n in 9:
		var crash := n >= 3
		for tries in 700:
			var p := Vector2(r.randf_range(-186, 186), r.randf_range(-186, 186))
			if n == 3:                             # the first one isn't far away
				p = Vector2.from_angle(r.randf() * TAU) * r.randf_range(48.0, 100.0)
			var bike := n == 1
			if not _fits(w, out, p, 45.0 if crash else 75.0, 3.4):
				continue
			var road := _road_by(w, p, r.randf_range(-16.0, 16.0))
			var trail := route(w, out, road, p, 0.75 if bike else 1.2)
			if trail.size() < 36 or not _clear(w, trail, 0.4 if bike else 1.0):
				continue
			var end := trail[trail.size() - 1]
			var way := (end - trail[trail.size() - 8]).normalized()
			var e := {"what": "crash" if crash else "load", "kind": "bike" if bike else "truck", "pos": end, "yaw": atan2(-way.x, -way.z), "lie": "up", "trail": trail, "driver": Vector3.INF, "dyaw": 0.0, "steps": PackedVector3Array(), "scrap": 14 if bike else 30}
			if crash:
				e["lie"] = ["side", "roof"][n % 2]
				e["yaw"] = float(e["yaw"]) + r.randf_range(0.5, 1.1) * (1.0 if r.randf() < 0.5 else -1.0)          # (it slid round before it went over)
				if not _seat(w, out, e, n % 3 != 0, r):
					continue
			out.append(e)
			break
	if not w.strip.is_empty():                     # the last one: the truck that's still standing at the old airstrip
		var p: Vector2 = w.strip["truck"]
		for tries in 60:
			var road := _road_by(w, p, r.randf_range(-9.0, 9.0) * (1.0 + tries * 0.12))
			var trail := route(w, out, road, p, 1.2, [[w.strip["shed"], 6.4]])
			if trail.size() < 12 or not _clear(w, trail, 1.0):
				continue
			var way := (trail[trail.size() - 1] - trail[trail.size() - 8]).normalized()
			out.append({"what": "load", "kind": "truck", "pos": trail[trail.size() - 1], "yaw": atan2(-way.x, -way.z), "lie": "up", "trail": trail, "driver": Vector3.INF, "dyaw": 0.0, "steps": PackedVector3Array(), "scrap": 30, "strip": true})
			break
	return out


## (Rounding off the corners can bring it too near a tree.)
static func _clear(w: Node3D, line: PackedVector3Array, wide: float) -> bool:
	for i in range(0, line.size(), 2):
		for id: int in w.trees_near(line[i], wide + 0.6):
			if Vector2(w.tree_pos[id].x - line[i].x, w.tree_pos[id].z - line[i].z).length() < wide + float(w.trunk(id)):
				return false
	return true


static func _flat(a: Vector3) -> Vector2:
	return Vector2(a.x, a.z)


static func _fits(w: Node3D, out: Array, p: Vector2, least: float, room: float) -> bool:
	var gap: float = w.road_gap(p)
	if p.length() < least or gap < 20.0 or gap > 80.0 or maxf(absf(p.x), absf(p.y)) > GD.EDGE - 26.0:
		return false
	var at := Vector3(p.x, 0, p.y)
	if w.strip_gap(p) < 8.0:
		return false
	if p.distance_to(_flat(w.hidden)) < 26.0 or w.places.any(func(o: Dictionary) -> bool: return p.distance_to(o["pos"]) < float(o["r"]) + 14.0) or out.any(func(o: Dictionary) -> bool: return p.distance_to(_flat(o["pos"])) < 42.0):
		return false
	if not w.trees_near(at, room).is_empty() or w.scrap_spots.any(func(s: Vector3) -> bool: return _flat(s).distance_to(p) < 3.6):
		return false
	var lo := INF
	var hi := -INF
	for k in 8:
		var h: float = w.ground(p.x + cos(k * 0.785) * 2.6, p.y + sin(k * 0.785) * 2.6)
		lo = minf(lo, h)
		hi = maxf(hi, h)
	return hi - lo < 1.0


## The nearest bit of the road, moved along it a little.
static func _road_by(w: Node3D, p: Vector2, along: float) -> Vector2:
	var best := Vector2.ZERO
	var least := INF
	for s: Array in w.roads:
		var a: Vector2 = s[0]
		var b: Vector2 = s[1]
		var q := Geometry2D.get_closest_point_to_segment(p, a, b)
		if q.distance_to(p) < least:
			least = q.distance_to(p)
			best = Geometry2D.get_closest_point_to_segment(q + (b - a).normalized() * along, a, b)
	return best


## A way through the trees that something this wide (half) could take. more: other things to keep away from ([where, how far]).
static func route(w: Node3D, out: Array, from: Vector2, to: Vector2, wide: float, more: Array = []) -> PackedVector3Array:
	var a := Vector2i(from.round())
	var b := Vector2i(to.round())
	var g := AStarGrid2D.new()
	var box := Rect2i(a, Vector2i.ZERO).expand(b).grow(18)
	box = box.intersection(Rect2i(-212, -212, 425, 425))
	g.region = box
	g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	g.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	g.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	g.update()
	var block := func(c: Vector2, r: float) -> void:
		for x in range(maxi(box.position.x, floori(c.x - r)), mini(box.end.x, ceili(c.x + r) + 1)):
			for y in range(maxi(box.position.y, floori(c.y - r)), mini(box.end.y, ceili(c.y + r) + 1)):
				if Vector2(x, y).distance_to(c) < r:
					g.set_point_solid(Vector2i(x, y))
	var mid := Vector2(box.get_center())
	for id: int in w.trees_near(Vector3(mid.x, 0, mid.y), Vector2(box.size).length() * 0.5 + 2.0):
		block.call(Vector2(w.tree_pos[id].x, w.tree_pos[id].z), wide + float(w.trunk(id)))
	for p: Dictionary in w.places:
		block.call(p["pos"], float(p["r"]) + 1.0)
	for o: Dictionary in out:
		block.call(_flat(o["pos"]), 4.0)
	for e: Array in more:
		block.call(e[0], e[1])
	if to.length() > 9.0 and from.length() > 9.0:
		block.call(Vector2.ZERO, 8.0)
	for c: Vector2i in [a, b]:
		if not box.has_point(c):
			return PackedVector3Array()
	g.set_point_solid(b, false)
	if g.is_point_solid(a):
		return PackedVector3Array()
	var raw := g.get_point_path(a, b)
	if raw.size() < 6:
		return PackedVector3Array()
	var pts := PackedVector2Array([from])         # every fourth square, and a smooth line through those
	for i in range(4, raw.size() - 3, 4):
		pts.append((raw[i - 1] + raw[i] + raw[i + 1]) / 3.0)
	pts.append(to)
	var line := PackedVector3Array()
	for i in pts.size() - 1:
		var p0 := pts[maxi(i - 1, 0)]
		var p3 := pts[mini(i + 2, pts.size() - 1)]
		var n := maxi(2, ceili(pts[i].distance_to(pts[i + 1]) / 0.6))
		for k in n:
			var q := pts[i].cubic_interpolate(pts[i + 1], p0, p3, float(k) / n)
			line.append(Vector3(q.x, w.ground(q.x, q.y), q.y))
	line.append(Vector3(to.x, w.ground(to.x, to.y), to.y))
	return line


## Where the driver is: leaning on the truck, or they've got as far as a tree not far off (and there are footprints).
static func _seat(w: Node3D, out: Array, e: Dictionary, far: bool, r: RandomNumberGenerator) -> bool:
	var at: Vector3 = e["pos"]
	if far:
		var trees: Array = w.trees_near(at, 27.0).filter(func(id: int) -> bool: return w.holds(id) and Vector2(w.tree_pos[id].x - at.x, w.tree_pos[id].z - at.z).length() > 13.0)
		for i in 30:
			if trees.is_empty():
				return false
			var id: int = trees[r.randi() % trees.size()]
			var t: Vector3 = w.tree_pos[id]
			var d := ((at - t) * Vector3(1, 0, 1)).normalized()
			var s: Vector3 = w.on_ground(t + d * (float(w.trunk(id)) + 0.36))
			if w.trees_near(s + d * 0.6, 1.5).size() > 1 or absf(float(w.ground(s.x + d.x, s.z + d.z)) - s.y) > 0.35 or w.road_gap(_flat(s)) < 4.0:
				continue
			var steps := route(w, out, _flat(at + d.rotated(Vector3.UP, PI) * 2.6), _flat(s + d * 0.7), 0.5)
			if steps.size() > 14:
				e["driver"] = s
				e["dyaw"] = atan2(-d.x, -d.z)
				e["steps"] = steps
				return true
		return false
	for i in 8:
		var side := Vector3(cos(e["yaw"]), 0, -sin(e["yaw"])) * (1.0 if (i + int(r.randf() * 2.0)) % 2 == 0 else -1.0)
		var s: Vector3 = w.on_ground(at + side * 1.7)
		if w.trees_near(s + side * 0.8, 1.3).is_empty():
			e["driver"] = s
			e["dyaw"] = atan2(-side.x, -side.z)
			return true
	return false


static func long(line: PackedVector3Array) -> float:
	var l := 0.0
	for i in line.size() - 1:
		l += _flat(line[i]).distance_to(_flat(line[i + 1]))
	return l


# ================================================================= what it looks like
static var _picture: ImageTexture

## The shapes of the feet, 4 x 4 of them, drawn out of ovals: [across, up and down, half sizes, turned, how deep].
static func picture() -> ImageTexture:
	if _picture:
		return _picture
	var toes := func(y: float, k: float) -> Array: return [[0.24, y + 0.05, 0.075 * k, 0.085 * k, 0.0], [0.4, y, 0.05 * k, 0.065 * k, 0.0], [0.54, y + 0.005, 0.046 * k, 0.06 * k, 0.0], [0.67, y + 0.03, 0.042 * k, 0.055 * k, 0.0], [0.79, y + 0.075, 0.036 * k, 0.048 * k, 0.0]]
	var all: Array = [
		[[0.5, 0.3, 0.25, 0.25, 0.0], [0.52, 0.52, 0.17, 0.2, 0.0], [0.5, 0.82, 0.2, 0.14, 0.0]],
		[[0.5, 0.33, 0.25, 0.15, 0.0], [0.58, 0.54, 0.14, 0.22, 0.0], [0.5, 0.82, 0.17, 0.14, 0.0]] + toes.call(0.11, 1.0),
		[[0.5, 0.36, 0.34, 0.17, 0.0], [0.54, 0.57, 0.26, 0.22, 0.0], [0.5, 0.82, 0.25, 0.15, 0.0]] + toes.call(0.1, 1.45),
		[[0.5, 0.7, 0.11, 0.2, 0.0], [0.5, 0.52, 0.2, 0.1, 0.0], [0.26, 0.3, 0.065, 0.2, -0.42], [0.5, 0.24, 0.065, 0.22, 0.0], [0.74, 0.3, 0.065, 0.2, 0.42], [0.5, 0.92, 0.035, 0.07, 0.0]],
		[[0.34, 0.45, 0.14, 0.36, 0.16], [0.66, 0.45, 0.14, 0.36, -0.16], [0.36, 0.92, 0.06, 0.06, 0.0], [0.64, 0.92, 0.06, 0.06, 0.0]],
		[[0.5, 0.68, 0.23, 0.19, 0.0], [0.24, 0.35, 0.05, 0.2, -0.32], [0.41, 0.26, 0.05, 0.22, -0.1], [0.59, 0.26, 0.05, 0.22, 0.1], [0.76, 0.35, 0.05, 0.2, 0.32], [0.15, 0.62, 0.05, 0.16, -0.9]],
		[[0.5, 0.56, 0.2, 0.18, 0.0], [0.28, 0.2, 0.07, 0.2, -0.3], [0.5, 0.15, 0.07, 0.2, 0.0], [0.72, 0.2, 0.07, 0.2, 0.3], [0.5, 0.92, 0.08, 0.1, 0.0]],
		[[0.5, 0.52, 0.2, 0.2, 0.0]],
		[[0.5, 0.5, 0.3, 0.3, 0.0], [0.5, 0.5, 0.2, 0.2, 0.0]],
		[[0.5, 0.66, 0.2, 0.2, 0.0], [0.27, 0.33, 0.085, 0.2, -0.35], [0.5, 0.25, 0.085, 0.22, 0.0], [0.73, 0.33, 0.085, 0.2, 0.35]],
		[],
		[[0.42, 0.45, 0.2, 0.16, 0.4], [0.62, 0.6, 0.12, 0.15, 0.0], [0.2, 0.7, 0.05, 0.06, 0.0], [0.8, 0.28, 0.06, 0.05, 0.0], [0.7, 0.85, 0.035, 0.035, 0.0]],
		[[0.5, 0.58, 0.09, 0.08, 0.0], [0.3, 0.14, 0.05, 0.13, -0.3], [0.7, 0.14, 0.05, 0.13, 0.3]]]
	for i in 14:                                  # the clock's iron foot is a cog; the other one is roots
		var a := TAU * i / 14.0
		all[6].append([0.5 + cos(a) * 0.3, 0.56 + sin(a) * 0.27, 0.075, 0.05 if i % 2 == 0 else 0.03, a + PI * 0.5])
	for i in 18:                                  # the Searchlight's: a ring, a spike in the middle, and two hooks
		var a := TAU * i / 18.0
		all[12].append([0.5 + cos(a) * 0.29, 0.58 + sin(a) * 0.25, 0.065, 0.05, a + PI * 0.5])
	for i in 8:
		var a := TAU * (i + 0.3) / 8.0
		for k in 5:
			var out := 0.16 + 0.075 * k
			var turn := a + 0.09 * k * (1.0 if i % 2 == 0 else -1.0)
			all[7].append([0.5 + cos(turn) * out, 0.52 + sin(turn) * out, 0.075 - 0.011 * k, 0.055 - 0.008 * k, turn])
	const S := 72
	var im := Image.create(S * 4, S * 4, false, Image.FORMAT_LA8)
	im.fill(Color(1, 1, 1, 0))
	for c in all.size():
		var o := Vector2i(c % 4, c / 4) * S
		for e: Array in all[c]:
			var big := maxf(e[2], e[3]) * 1.15
			var ca := cos(float(e[4]))
			var sa := sin(float(e[4]))
			for y in range(maxi(1, int((e[1] - big) * S)), mini(S - 1, int((e[1] + big) * S) + 1)):
				for x in range(maxi(1, int((e[0] - big) * S)), mini(S - 1, int((e[0] + big) * S) + 1)):
					var u := (x + 0.5) / S - float(e[0])
					var v := (y + 0.5) / S - float(e[1])
					var d := Vector2((u * ca + v * sa) / float(e[2]), (v * ca - u * sa) / float(e[3])).length()
					var h := smoothstep(1.12, 0.62, d)
					if c == 0 and fmod(y / float(S), 0.115) > 0.075:          # the grooves of a boot
						h *= 0.45
					if h > im.get_pixel(o.x + x, o.y + y).a:
						im.set_pixel(o.x + x, o.y + y, Color(1, 1, 1, h))
	_picture = ImageTexture.create_from_image(im)
	return _picture


func _mat(ribbon: bool) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/print.gdshader")
	m.set_shader_parameter("tex", picture())
	m.set_shader_parameter("life", LIFE)
	m.set_shader_parameter("ribbon", ribbon)
	m.set_shader_parameter("pull", 0.12 if ribbon else 0.09)
	m.render_priority = -1
	_mats.append(m)
	return m


func start(g: Node) -> void:
	game = g
	name = "Prints"
	var quad := PlaneMesh.new()
	quad.size = Vector2.ONE
	quad.material = _mat(false)
	for n: int in [FEET, TREADS]:
		var mm := _many(quad, n)
		for i in n:
			mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3(0, -60, 0)))
		_mm.append(mm)
	_who.resize(FEET)
	for i in game.world.trucks.size():
		if game.world.trucks[i]["what"] == "load":
			_show_truck(i)


func _many(quad: Mesh, n: int, parent: Node3D = self) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = quad
	mm.instance_count = n
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-GD.HALF, -40, -GD.HALF), Vector3(GD.HALF * 2, 90, GD.HALF * 2))
	parent.add_child(mi)
	return mm


func _lay(at: Vector3, yaw: float, wide: float, far: float) -> Transform3D:
	var up: Vector3 = game.world.slope(at.x, at.z)
	return Transform3D(Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(wide, 1.0, far)), Vector3(at.x, float(game.world.ground(at.x, at.z)) + 0.015, at.z))


## One footprint. shape: a name from SHAPES; left: the other way round. who: whose it is.
func foot(shape: String, at: Vector3, yaw: float, left: bool, who: String) -> void:
	if Vector2(at.x, at.z).length() < 2.6:        # (the elevator's floor is steel)
		return
	var s: Array = SHAPES[shape]
	var i: int = _next[0]
	_next[0] = (i + 1) % FEET
	_mm[0].set_instance_transform(i, _lay(at, yaw, s[1], s[2]))
	_mm[0].set_instance_custom_data(i, Color(s[0], now, 1.0, (1.0 if left else 0.0) + (2.0 if float(s[1]) > 1.0 else 0.0)))
	_who[i] = [who, at, now, s[0]]


func _tread(at: Vector3, yaw: float, wide: float) -> void:
	var i: int = _next[1]
	_next[1] = (i + 1) % TREADS
	_mm[1].set_instance_transform(i, _lay(at, yaw, wide, 0.56))
	_mm[1].set_instance_custom_data(i, Color(10.0, now, 0.75, 0.0))


## A creature has put a foot down (clockjaw_model, beast_model: `stepped`).
func foe_step(i: int, at: Vector3, f: Node3D) -> void:
	var shape: String = f.kind
	if f.kind == "clockjaw":
		shape = "iron" if i % 2 == 1 else "root"
	if SHAPES.has(shape):
		foot(shape, at, f.yaw, i % 2 == 0, f.kind)


# ---------------------------------------------------------------- trucks, their trails and their drivers
func _show_truck(i: int) -> void:
	var e: Dictionary = game.world.trucks[i]
	var root := Node3D.new()
	root.name = "Truck%d" % i
	add_child(root)
	trucks[i] = root
	var at: Vector3 = e["pos"]
	var m := CarModels.truck(i) if e["kind"] == "truck" else CarModels.build("bike")
	root.add_child(m)
	var lie: Basis = {"up": Basis.IDENTITY if e["kind"] == "truck" else Basis(Vector3.BACK, 1.25), "side": Basis(Vector3.BACK, PI * 0.5 + 0.06), "roof": Basis(Vector3.BACK, PI + 0.1) * Basis(Vector3.RIGHT, 0.09)}[e["lie"]]
	var high: float = {"up": 0.0 if e["kind"] == "truck" else 0.12, "side": 0.9, "roof": 1.66}[e["lie"]]
	var up: Vector3 = game.world.slope(at.x, at.z)
	var flat_ := Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, e["yaw"])
	var over := 1.05 if e["lie"] == "side" else 0.0          # (on its side it's as wide as it was tall: its middle goes where the middle was)
	m.transform = Transform3D(flat_ * lie, at + up * high + flat_ * Vector3(over, 0, 0))
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	m.add_child(body)
	for b: Array in ([[Vector3(0, 0.72, 0), Vector3(1.86, 0.8, 4.9)], [Vector3(0, 1.4, -0.25), Vector3(1.66, 0.72, 1.7)]] if e["kind"] == "truck" else [[Vector3(0, 0.55, 0), Vector3(0.4, 1.0, 1.8)]]):
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = b[1]
		cs.shape = sh
		cs.position = b[0]
		body.add_child(cs)
	_ribbons(root, e)
	game.world.clear_lane(e["trail"], 1.15 if e["kind"] == "truck" else 0.5)
	game.world.clear_plants(at, 2.5 if e["kind"] == "truck" else 1.2)
	if e["what"] == "crash":
		_smoke(root, at)
		if not (e["steps"] as PackedVector3Array).is_empty():
			_walked(root, e["steps"])


## The lines the wheels left, from the road to where it stopped.
func _ribbons(root: Node3D, e: Dictionary) -> void:
	var line: PackedVector3Array = e["trail"]
	var truck: bool = e["kind"] == "truck"
	for s: float in ([-0.78, 0.78] if truck else [0.0]):
		var half := 0.14 if truck else 0.06
		var v := PackedVector3Array()
		var n := PackedVector3Array()
		var t := PackedFloat32Array()
		var uv := PackedVector2Array()
		var idx := PackedInt32Array()
		var far := 0.0
		for i in line.size():
			var way := ((line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]) * Vector3(1, 0, 1)).normalized()
			var side := Vector3(-way.z, 0, way.x)
			var skid := 0.35 * sin(i * 0.5) * smoothstep(line.size() - 16, line.size() - 3, i) if e["what"] == "crash" else 0.0
			far += _flat(line[i]).distance_to(_flat(line[maxi(i - 1, 0)]))
			var up: Vector3 = game.world.slope(line[i].x, line[i].z)
			for k: float in [-half, half]:
				var p := line[i] + side * (s + k + skid)
				p.y = float(game.world.ground(p.x, p.z)) + 0.02
				v.append(p)
				n.append(up)
				t.append_array(PackedFloat32Array([side.x, side.y, side.z, 1.0]))
				uv.append(Vector2(0.0 if k < 0.0 else 1.0, far))
			if i > 0:
				var q := i * 2
				idx.append_array(PackedInt32Array([q - 2, q - 1, q, q - 1, q + 1, q]))
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_NORMAL] = n
		a[Mesh.ARRAY_TANGENT] = t
		a[Mesh.ARRAY_TEX_UV] = uv
		a[Mesh.ARRAY_INDEX] = idx
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		var mi := MeshInstance3D.new()
		mi.mesh = m
		if _mats.size() < 2:
			_mat(true)
		mi.material_override = _mats[1]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)


## The driver's own footprints, away from the truck, with drops of blood. (These don't fade.)
func _walked(root: Node3D, line: PackedVector3Array) -> void:
	var n := int(long(line) / 0.62)
	var mm := _many((_mm[0] as MultiMesh).mesh, n + n / 3 + 1, root)
	var r := RandomNumberGenerator.new()
	r.seed = n
	var k := 0
	for i in n:
		var at := along(line, i * 0.62)
		var way := (along(line, i * 0.62 + 0.4) - along(line, i * 0.62 - 0.4)).normalized()
		var side := Vector3(-way.z, 0, way.x)
		var yaw := atan2(-way.x, -way.z)
		mm.set_instance_transform(k, _lay(at + side * (0.13 if i % 2 == 0 else -0.13), yaw + r.randf_range(-0.2, 0.2), 0.14, 0.32))
		mm.set_instance_custom_data(k, Color(0.0, -1.0, 1.0, float(i % 2)))
		k += 1
		if i % 3 == 0:
			mm.set_instance_transform(k, _lay(at + side * r.randf_range(-0.3, 0.3), r.randf() * TAU, 0.16 + 0.2 * r.randf(), 0.16 + 0.2 * r.randf()))
			mm.set_instance_custom_data(k, Color(11.0, -1.0, 1.0, 0.0))
			k += 1
	mm.visible_instance_count = k


static func along(line: PackedVector3Array, s: float) -> Vector3:
	s = maxf(s, 0.0)
	for i in line.size() - 1:
		var l := _flat(line[i]).distance_to(_flat(line[i + 1]))
		if s <= l and l > 0.0:
			return line[i].lerp(line[i + 1], s / l)
		s -= l
	return line[line.size() - 1]


## A thin column of smoke: you can see it over the trees.
func _smoke(root: Node3D, at: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.amount = 22
	p.lifetime = 9.0
	p.preprocess = 9.0
	p.direction = Vector3(0.12, 1, 0.05)
	p.spread = 5.0
	p.gravity = Vector3(0.12, 0.0, 0.06)
	p.initial_velocity_min = 1.5
	p.initial_velocity_max = 2.2
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.3
	var c := Curve.new()
	c.add_point(Vector2(0, 0.25))
	c.add_point(Vector2(1, 1.0))
	p.scale_amount_curve = c
	var g := Gradient.new()
	g.set_color(0, Color(0.05, 0.05, 0.05, 0.0))
	g.set_color(1, Color(0.2, 0.2, 0.2, 0.0))
	g.add_point(0.12, Color(0.035, 0.035, 0.035, 0.75))
	g.add_point(0.65, Color(0.08, 0.08, 0.08, 0.4))
	p.color_ramp = g
	var q := QuadMesh.new()
	q.size = Vector2(2.4, 2.4)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	var f := GradientTexture2D.new()
	f.fill = GradientTexture2D.FILL_RADIAL
	f.fill_from = Vector2(0.5, 0.5)
	f.fill_to = Vector2(0.5, 0.02)
	f.width = 32
	f.height = 32
	var fg := Gradient.new()
	fg.set_color(0, Color(1, 1, 1, 1))
	fg.set_color(1, Color(1, 1, 1, 0))
	f.gradient = fg
	m.albedo_texture = f
	q.material = m
	p.mesh = q
	p.set("visibility_aabb", AABB(Vector3(-9, -3, -9), Vector3(18, 26, 18)))
	root.add_child(p)
	p.position = at + Vector3(0, 1.2, 0)


# ================================================================= every frame
func _process(delta: float) -> void:
	now += delta
	if _mats.is_empty() or game.me == null:
		return
	(_mats[0] as ShaderMaterial).set_shader_parameter("now", now)
	for id: int in game.people_nodes:
		var p: Node3D = game.people_nodes[id]
		var at := p.global_position
		if p.riding == 0 and not p.clinging() and not p.zipping() and absf(at.y - float(game.world.ground(at.x, at.z))) < 0.22:
			_walks("p%d" % id, at, 0.74, "you" if p == game.me else "friend")
	for id: int in game.cars:
		_drives(id, game.cars[id])
	var st: Dictionary = game.st["crash"]
	for i: int in st:
		if not trucks.has(i) and i < game.world.trucks.size():
			_show_truck(i)
		_driver(i, int(st[i]["s"]), delta)
	for i: int in trucks.keys():                  # (this one's place is needed for a new crash)
		if game.world.trucks[i]["what"] == "crash" and not st.has(i):
			(trucks[i] as Node).queue_free()
			trucks.erase(i)
			seen.erase(i)
	_look_t -= delta
	if _look_t <= 0.0:
		_look_t = 0.4
		_look()


## Boots: one print every step.
func _walks(who: String, at: Vector3, step: float, whose: String) -> void:
	if not _last.has(who) or at.distance_to(_last[who][0]) > 4.0:
		_last[who] = [at, false]
		return
	var d := (at - (_last[who][0] as Vector3)) * Vector3(1, 0, 1)
	if d.length() < step:
		return
	var left: bool = not _last[who][1]
	_last[who] = [at, left]
	var way := d.normalized()
	foot("boot", at + Vector3(way.z, 0, -way.x) * (0.12 if left else -0.12), atan2(-way.x, -way.z), left, whose)


func _drives(id: int, c: Node3D) -> void:
	var at := c.global_position
	var who := "c%d" % id
	if absf(at.y - float(game.world.ground(at.x, at.z))) > 0.6:
		_last.erase(who)
		return
	if not _last.has(who) or at.distance_to(_last[who][0]) > 6.0:
		_last[who] = [at, false]
		return
	var d := (at - (_last[who][0] as Vector3)) * Vector3(1, 0, 1)
	if d.length() < 0.5:
		return
	var way := d.normalized()
	var side := Vector3(-way.z, 0, way.x)
	for k in mini(8, int(d.length() / 0.5)):
		for s: float in ([0.0] if c.kind == "bike" else [-0.76, 0.76]):
			_tread((_last[who][0] as Vector3) + way * 0.5 * (k + 1) + side * s, atan2(-way.x, -way.z), 0.11 if c.kind == "bike" else 0.26)
	_last[who] = [at, false]


## s: 0 hurt, 1 walking to the elevator, 2 gone.
func _driver(i: int, s: int, delta: float) -> void:
	var e: Dictionary = game.world.trucks[i]
	if s == 2:
		if drivers.has(i):
			(drivers[i][0] as Node).queue_free()
			drivers.erase(i)
		return
	if not drivers.has(i):
		var m := Model.new()
		add_child(m)
		m.setup("driver", game.world.ground)
		drivers[i] = [m, PackedVector3Array(), 0.0, 0.0]
	var d: Array = drivers[i]
	var at: Vector3 = e["driver"]
	var yaw: float = e["dyaw"]
	var eye: Vector3 = game.me.cam.global_position
	if s == 1:
		if (d[1] as PackedVector3Array).is_empty():
			d[1] = way_home(i)
			_last.erase("d%d" % i)
		d[3] = float(d[3]) + delta
		if float(d[3]) > 1.6:                     # (getting up takes a moment)
			d[2] = float(d[2]) + WALK * delta
		var line: PackedVector3Array = d[1]
		at = along(line, d[2])
		var way := along(line, float(d[2]) + 0.6) - along(line, float(d[2]) - 0.3)
		if float(d[2]) > 0.05 and way.length() > 0.05:
			yaw = atan2(-way.x, -way.z)
		if Vector2(at.x, at.z).length() < 2.4:
			at.y = 0.12
		_walks("d%d" % i, at, 0.7, "driver")
		if game.host and float(d[2]) >= long(line) - 0.1:
			game.driver_home(i)
	var near := eye.distance_to(at) < 75.0
	(d[0] as Node3D).visible = near
	if near:
		var here: bool = game.me.global_position.distance_to(at) < 26.0
		d[0].show_at(at, yaw, {"sit": s == 0, "special": s == 0 and here and fmod(now, 5.0) < 2.4}, delta)


## The way from where they sat to the elevator.
func way_home(i: int) -> PackedVector3Array:
	var e: Dictionary = game.world.trucks[i]
	var from := _flat((e["driver"] as Vector3) + Vector3(-sin(e["dyaw"]), 0, -cos(e["dyaw"])) * 0.9)
	var huts: Array = []
	for id: int in game.builds:
		if game.builds[id]["kind"] in ["hut", "house"]:
			huts.append([_flat(game.builds[id]["pos"]), (GD.BUILD[game.builds[id]["kind"]]["half"] as Vector2).length() + 0.7])
	for t: Dictionary in game.world.trucks:
		if t != e:
			huts.append([_flat(t["pos"]), 3.4])
	var line := route(game.world, [], from, Vector2(0, 7.0), 0.45, huts)
	if line.is_empty():
		line = PackedVector3Array([game.world.on_ground(Vector3(from.x, 0, from.y)), game.world.on_ground(Vector3(0, 0, 7.0))])
	line.insert(0, e["driver"])
	line.append(Vector3(0, 0.12, 1.2))
	return line


# ---------------------------------------------------------------- what you notice
func _look() -> void:
	var was := near_trail
	near_trail = -1
	for i: int in trucks:
		if (seen.get(i, {}) as Dictionary).size() > 3 and game.me.global_position.distance_to(game.world.trucks[i]["pos"]) < 9.0:
			game.hud.tried("tracks")
	if game.my()["dead"] or game.me.inside():
		return
	var here: Vector3 = game.me.global_position
	for i: int in trucks:
		var line: PackedVector3Array = game.world.trucks[i]["trail"]
		var best := (15.0 if i == was else 9.0) if near_trail < 0 else 0.0          # (once you're on it, you can stray a bit)
		for k in range(0, line.size(), 5):
			var d := _flat(line[k]).distance_to(_flat(here))
			if d < 9.0:
				if not seen.has(i):
					seen[i] = {}
				seen[i][k / 5] = true
			if d < best and waiting(i) and here.distance_to(line[line.size() - 1]) > 12.0:
				best = d
				near_trail = i
				near_at = line[mini(k + 28, line.size() - 1)]
	if near_trail >= 0 and not _told.has("t%d" % near_trail):
		_told["t%d" % near_trail] = now
		game.hud.note("Tire tracks! %s. Where do they go?" % ("Two lines: a truck" if game.world.trucks[near_trail]["kind"] == "truck" else "One line: a motorbike"), true)
		return
	for i in FEET:                               # somebody else's footprints, right in front of you
		var f: Variant = _who[i]
		if f == null or f[0] in ["you", "friend", "driver"] or now - float(f[2]) > LIFE * 0.8 or now - float(f[2]) < 6.0 or (f[1] as Vector3).distance_to(here) > (2.4 if int(f[3]) not in [6, 7] else 4.0):
			continue
		if now - float(_told.get(f[0], -999.0)) < 150.0:
			continue
		_told[f[0]] = now
		var known: bool = Profile.data["book"].has(f[0]) and f[0] != "stranger"
		game.hud.note("Footprints: %s went this way." % GD.names_of({f[0]: 1}) if known else str(LOOKS[int(f[3])]), true)
		return


## Is there still something at the end of this trail?
func waiting(i: int) -> bool:
	if game.world.trucks[i]["what"] == "load":
		return not i in game.st["loads"]
	return game.st["crash"].has(i) and int(game.st["crash"][i]["s"]) == 0
