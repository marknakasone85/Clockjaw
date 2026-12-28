extends Node
## Night vision and thermal vision (Z). The picture's colours are done by shaders/screen.gdshader (mode 1 and 2). With thermal on,
## everything warm gets a bright skin that you see through anything, trees too: creatures, friends, and rocks that aren't rocks.
## They run on a battery that fills up again while they're off.

const GD := preload("res://scripts/data/game_data.gd")
const NAMES := ["", "Night vision", "Thermal"]

var game: Node
var mode := 0
var charge := 1.0
var _hot: ShaderMaterial
var _warm: Array = []             # everything that has the bright skin now
var _t := 0.0


func start(g: Node) -> void:
	game = g
	name = "Goggles"
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode unshaded, fog_disabled, depth_test_disabled, shadows_disabled, blend_mix, cull_back;
void fragment() {
	float f = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	ALBEDO = vec3(0.75 + 1.1 * f);
	ALPHA = 0.94;
}"""
	_hot = ShaderMaterial.new()
	_hot.shader = sh


## The ones you've got: 1 night vision, 2 thermal.
func owned() -> Array:
	var out: Array = []
	if game.up(game.me.id, "night") > 0:
		out.append(1)
	if game.up(game.me.id, "thermal") > 0:
		out.append(2)
	return out


## Z: off, night vision, thermal, off.
func turn() -> void:
	var have := owned()
	if have.is_empty():
		game.hud.note("You haven't got any goggles. The man in the mask sells them.", false)
		return
	var next := 0
	for m: int in have:
		if m > mode:
			next = m
			break
	if next != 0 and charge < 0.08 and not game.jobs.has("star"):
		game.hud.note("Their battery's empty. Leave them off for a bit.", false)
		next = 0
	put_on(next)


func put_on(m: int) -> void:
	if m == mode:
		return
	mode = m
	Sfx.play2d("ui_click", -2.0, 0.8 if m == 0 else 1.3)
	if m != 0:
		game.hud.note(NAMES[m], true)
	_cool()
	_t = 0.0


func _process(delta: float) -> void:
	if game == null or game.me == null:
		return
	var star: bool = game.jobs.has("star")
	if mode != 0:
		if not star:
			charge = maxf(0.0, charge - delta / float(GD.GOGGLES["lasts"]))
		if charge <= 0.0:
			game.hud.note("The battery's empty", false)
			put_on(0)
		elif game.my()["dead"] or not mode in owned():
			put_on(0)
	else:
		charge = minf(1.0, charge + delta / float(GD.GOGGLES["fills"]))
	game.world.night_eye = move_toward(game.world.night_eye, 1.0 if mode == 1 else (0.45 if mode == 2 else 0.0), delta * 5.0)
	if mode == 2:
		_t -= delta
		if _t <= 0.0:
			_t = 0.25
			_heat()


func _heat() -> void:
	var now: Array = []
	for f: Node3D in game.foes.values():
		if f.is_inside_tree() and f.visible and "model" in f and f.model:
			_find(f.model, now)
	for p: Node3D in game.people_nodes.values():
		if p != game.me and p.model:
			_find(p.model, now)
	if game.me.deep():                               # (a rock with a heart that beats)
		for i in game.world.caves.ores.size():
			var n: Node3D = game.world.caves.look.ore_nodes[i]
			if n and game.world.caves.ores[i]["stone"] and n.global_position.distance_to(game.me.global_position) < 40.0:
				_find(n, now)
	for g: GeometryInstance3D in now:
		if g.material_overlay != _hot:
			g.material_overlay = _hot
	for g: Variant in _warm:
		if is_instance_valid(g) and not g in now:
			g.material_overlay = null
	_warm = now


func _find(n: Node, out: Array) -> void:
	for c in n.get_children():
		if c is GeometryInstance3D and not c is Label3D and not c is CPUParticles3D:
			out.append(c)
		_find(c, out)


func _cool() -> void:
	for g: Variant in _warm:
		if is_instance_valid(g):
			g.material_overlay = null
	_warm = []
