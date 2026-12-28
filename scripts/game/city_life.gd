extends Node3D
## What goes on in the dead city: zombies, survivors, things to find, and the giant. The host decides (tick, act); every computer
## shows it from st["city"]. The city itself is city.gd, the zombies zombie.gd, the giant giant.gd.

const GD := preload("res://scripts/data/game_data.gd")
const City := preload("res://scripts/game/city.gd")
const Kit := preload("res://scripts/game/kit.gd")
const Guns := preload("res://scripts/game/guns.gd")
const Model := preload("res://scripts/game/beast_model.gd")
const Giant := preload("res://scripts/game/giant.gd")
const Builds := preload("res://scripts/game/builds.gd")
const ACTS := ["can", "junk", "arm", "trade", "barrel", "fuse", "boom", "rescue", "doctor"]
const NAMES := ["Sam", "Doctor Ada", "Marcus"]
const SCENE := 18.0               # how long the last scene is (s)

var game: Node
var city: City
var _thinks := 2
var _think_at := -1
var _spawn_t := 0.0
var _guard_t := 0.0
var _fuse := -1.0
var _clean_t := 9999.0            # seconds since the fire went through (on this computer)
var _cans: Array = []
var _junk: Array = []
var _arms := {}
var _ring: Array = []
var _folk: Array = []             # models: 3 traders, then the 3 to rescue
var _pos: Array = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]          # where those three are now
var _trail: Array = [[], [], []]
var _yaw: Array = [0.0, 0.0, 0.0]
var _look_t := 0.0
var _wave: MeshInstance3D
var _cam := Transform3D()
var _skip := false
var _shout_t := 4.0
var _fuse_t := -1.0


## ring: barrels standing round the giant (1), blown up (2). cans, broke: what's been taken or broken up. people: 0 = needs help, a peer
## id = following them, -1 = safe (home: where). giant: 0 nothing yet, 1 blown up, 2 burnt. hp: how much of him is left.
## carried: the day somebody last carried you to safety.
static func fresh() -> Dictionary:
	return {"ring": [0, 0, 0, 0, 0, 0], "cans": [], "broke": [], "people": [0, 0, 0], "home": [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO], "clean": false, "giant": 0, "hp": 1.0, "carried": 0}


## Everybody's down in the city: is there somebody they've saved who'll come and get them? (Once a day.) Which one, or -1.
func who_comes() -> int:
	var s := info()
	if not game.in_city() or int(s.get("carried", 0)) == int(game.st["day"]):
		return -1
	return (s["people"] as Array).find(-1)


## Up to where they live, with some life left in you.
func carry(i: int) -> void:
	var s := info()
	s["carried"] = int(game.st["day"])
	var n := 0
	for id: int in game.vit:
		if game.people_nodes.has(id) and City.here(game.people_nodes[id].global_position):
			var t: Dictionary = city.traders[0]
			for e: Dictionary in city.traders:
				if e["pos"].distance_to(game.people_nodes[id].global_position) < t["pos"].distance_to(game.people_nodes[id].global_position):
					t = e
			var h: Dictionary = city.houses[t["house"]]
			var o := City.out_of(h["ladder"])
			game._raise(id, "")
			game.vit[id]["hp"] = 75.0          # (and patched up)
			game.tell("put", [City.world(City.local(t["pos"]) + o * 2.7 + o.orthogonal() * (0.8 * n - 0.4), float(h["loft"]))], id)
			n += 1
	game.tell("msg", ["%s carried you up to safety, just in time!" % NAMES[i], "good"])


func start(g: Node) -> void:
	game = g
	name = "CityLife"
	process_priority = -5
	city = g.world.city
	for i in 3:
		_pos[i] = city.lost[i]["pos"]
		_yaw[i] = city.lost[i]["yaw"]
	_make_things()


func info() -> Dictionary:
	return game.st["city"]


func clean() -> bool:
	return bool(info().get("clean", false))


func since_clean() -> float:
	return _clean_t


## 0 = dirty brown air, 1 = the fire's been through and the sun's out.
func fresh_air() -> float:
	return smoothstep(8.0, 16.0, _clean_t) if clean() else 0.0


func ring_closed() -> bool:
	return (info()["ring"] as Array).all(func(n: int) -> bool: return n == 1)


func giant() -> Node3D:
	for f: Node3D in game.foes.values():
		if f.kind == "giant":
			return f
	return null


## Finding a way through the streets takes a moment: only a few zombies may do it each time.
func may_think() -> bool:
	if _think_at != Engine.get_physics_frames():
		_think_at = Engine.get_physics_frames()
		_thinks = 2
	_thinks -= 1
	return _thinks >= 0


## A fire close enough to scare a zombie (Vector2.INF: none).
func fire_near(p: Vector2) -> Vector2:
	for e: Dictionary in game.things:
		if e["what"] == "flare" and City.here(e["pos"]) and p.distance_to(City.local(e["pos"])) < 6.5:
			return City.local(e["pos"])
	return Vector2.INF


# ---------------------------------------------------------------- the host's rules
func want() -> int:
	if clean():
		return 0
	var n: int = game.people_nodes.size()
	return mini(26, 17 + 3 * n) if game.is_night() else mini(18, 8 + 3 * n)


func tick(delta: float) -> void:
	_spawn_t -= delta
	if _spawn_t <= 0.0 and not Settings.has_arg("no-foes"):
		_spawn_t = 0.8
		stock(false)
	_guard(delta)
	_rescue()
	if _fuse > 0.0:
		_fuse -= delta
		if _fuse <= 0.0:
			blow()
	var g := giant()
	if g and g.mode == Giant.FALLEN:
		for e: Dictionary in game.things:
			if e["what"] == "flare" and (e["pos"] as Vector3).distance_to(g.global_position) < 5.5:
				g.burn(e["who"], delta * 1.2)


## Enough zombies about, but never where somebody can see them come. all: fill the streets at once.
func stock(all := true) -> void:
	if clean():
		return
	if giant() == null:
		var g: Node3D = game.spawn_foe("giant", City.world(City.SQUARE))
		g.mode = Giant.SLEEP
	var here: Array = game.foes.values().filter(func(f: Node3D) -> bool: return f.kind == "zombie")
	var up: Array = game.people().filter(func(p: Node3D) -> bool: return City.here(p.global_position))
	for f: Node3D in here:
		if not up.is_empty() and up.all(func(p: Node3D) -> bool: return f.global_position.distance_to(p.global_position) > 125.0):
			game.remove_foe(f)
			return
	for i in (want() - here.size() if all else mini(1, want() - here.size())):
		var by := City.local((up.pick_random() as Node3D).global_position) if not up.is_empty() else Vector2(0, 40)
		for tries in 30:
			var q := by + Vector2.from_angle(randf() * TAU) * randf_range(30.0, 85.0)
			if not city.open_at(q) or q.distance_to(City.SQUARE) < 17.0 or absf(q.x) > City.HX - 2.0 or absf(q.y) > City.HZ:
				continue
			if up.any(func(p: Node3D) -> bool: return q.distance_to(City.local(p.global_position)) < 26.0 or (q.distance_to(City.local(p.global_position)) < 48.0 and city.clear(q, City.local(p.global_position)))):
				continue
			game.spawn_foe("zombie", City.world(q))
			break


## He calls, and they come (out of the ruins round the square).
func call_more(n: int, from: Vector2) -> void:
	for i in n:
		var q := Vector2(city.nearest_free(from + Vector2.from_angle(TAU * i / n + randf()) * randf_range(20.0, 27.0)))
		var z: Node3D = game.spawn_foe("zombie", City.world(q))
		z.hear(City.world(from), "gun", 0)


func zombie_down(z: Node3D, by: int) -> void:
	game.st["beaten"] += 1
	if by != 0:
		game.tell("book", ["beat", "zombie"], by)
	if randf() < 0.22:
		game.drop_bag(z.global_position + Vector3(0.3, 0, 0.3), {"scrap": randi_range(1, 3)})


func morning() -> void:
	var s := info()
	if not game.in_city():
		return
	for k: String in ["broke", "cans"]:                    # some of it's back: people throw things out
		for i: int in (s[k] as Array).duplicate():
			if k == "broke" and game.builds.values().any(func(b: Dictionary) -> bool: return b["pos"].distance_to(city.junk[i]["pos"]) < 6.5):
				continue                              # (not where somebody's built: it'd be standing in their hut)
			if randf() < 0.4:
				(s[k] as Array).erase(i)
	if s["people"][1] == -1:                              # and the people you've saved have something for you
		game.drop_bag(_off(s["home"][1]), {"medikit": 1})
	if s["people"][2] == -1:
		game.drop_bag(_off(s["home"][2]), {"fuel": 1, "scrap": 6})
	if s["people"].any(func(n: int) -> bool: return n == -1):
		game.tell("msg", ["The people you saved have put something out for you", "good"])


func _off(at: Vector3) -> Vector3:
	return at + Vector3(0.9, 0.02, 0.5)


## Sam's a good shot: from his roof he picks off whatever comes near.
func _guard(delta: float) -> void:
	_guard_t -= delta
	if _guard_t > 0.0 or int(info()["people"][0]) != -1:
		return
	_guard_t = 1.6
	var at: Vector3 = info()["home"][0]
	var best: Node3D = null
	var far := 34.0
	for f: Node3D in game.foes.values():
		if f.kind == "zombie" and not f.mode in [6, 7] and Vector2(f.global_position.x - at.x, f.global_position.z - at.z).length() < far:
			far = Vector2(f.global_position.x - at.x, f.global_position.z - at.z).length()
			best = f
	if best:
		game.tell("guard", [at + Vector3(0, 1.5, 0), best.global_position + Vector3(0, 1.3, 0)])
		best.take_hit(34.0, at, 0)


## Somebody who's following you is safe once you've brought them up to a survivors' place, or to a roof with your hut on it.
func _rescue() -> void:
	var s := info()
	for i in 3:
		var who := int(s["people"][i])
		if who <= 0:
			continue
		if not game.people_nodes.has(who) or game.vit[who]["dead"]:
			s["people"][i] = 0                             # (they run back and hide)
			game.tell("msg", ["%s has run back to hide" % NAMES[i], "warn"])
			continue
		var p: Node3D = game.people_nodes[who]
		var h := city.on_roof(p.global_position)
		if h.is_empty() or not p.is_on_floor() and p == game.me:
			continue
		var mine: bool = game.builds.values().any(func(b: Dictionary) -> bool: return GD.BUILD[b["kind"]]["safe"] and City.here(b["pos"]) and city.house_at(b["pos"]) == h)
		if (h["loft"] > 0.0 or mine) and (_pos[i] as Vector3).distance_to(p.global_position) < 5.0 and absf(_pos[i].y - p.global_position.y) < 1.0:
			s["people"][i] = -1
			s["home"][i] = _pos[i]
			game.tell("saved", [i, Net.player_name(who)])
			game.tell("tried", ["rescue"], who)


func act(id: int, v: Dictionary, p: Node3D, kind: String, arg: Variant) -> void:
	var s := info()
	var pack: Dictionary = v["pack"]
	var near := func(at: Vector3, r := 4.6) -> bool: return p.global_position.distance_to(at) < r
	match kind:
		"can":
			if typeof(arg) == TYPE_INT and arg >= 0 and arg < city.cans.size() and not arg in s["cans"] and near.call(city.cans[arg]):
				if int(pack.get("fuel", 0)) >= game.pack_max(id, "fuel"):
					game.tell("no", ["You can't carry more than %d fuel cans" % game.pack_max(id, "fuel")], id)
					return
				s["cans"].append(arg)
				pack["fuel"] = int(pack.get("fuel", 0)) + 1
				game.tell("got", ["A full fuel can! That's one barrel for the ring."], id)
		"junk":
			if typeof(arg) == TYPE_INT and arg >= 0 and arg < city.junk.size() and not arg in s["broke"] and near.call(city.junk[arg]["pos"]):
				s["broke"].append(arg)
				var has := {"wood": 7}
				game._give(id, has)
				if has["wood"] > 0:
					game.drop_bag(city.junk[arg]["pos"], has)
				game.tell("broke", [city.junk[arg]["pos"]])
				game.noise("chop", city.junk[arg]["pos"], id)
		"arm":
			if arg in ["flamer", "crossbow"] and not arg in v["guns"] and near.call(city.arms[arg]):
				v["guns"].append(arg)
				v["ammo"][arg] = GD.GUNS[arg]["start"]
				game.tell("newgun", [arg], id)
		"trade": _trade(id, v, p, arg)
		"rescue":
			if typeof(arg) == TYPE_INT and arg >= 0 and arg < 3 and int(s["people"][arg]) == 0 and near.call(city.lost[arg]["pos"]):
				s["people"][arg] = id
				game.tell("follow", [arg, id])
		"doctor":
			if int(s["people"][1]) == -1 and near.call(s["home"][1], 5.0) and v["hp"] < GD.HP:
				v["hp"] = GD.HP
				game.sound("heal", p.global_position + Vector3.UP)
				game.tell("got", ["Doctor Ada has patched you up: good as new"], id)
		"barrel":
			if typeof(arg) != TYPE_INT or arg < 0 or arg >= 6 or int(s["ring"][arg]) != 0 or not near.call(city.ring[arg]):
				return
			var g := giant()
			if g == null or g.mode != Giant.SLEEP:
				game.tell("no", ["Not while he's awake! He sleeps here in the daytime."], id)
				return
			if int(pack.get("fuel", 0)) < 1 or int(pack["scrap"]) < GD.BARREL:
				game.tell("no", ["A barrel needs 1 fuel can and %d scrap" % GD.BARREL], id)
				return
			pack["fuel"] -= 1
			pack["scrap"] -= GD.BARREL
			s["ring"][arg] = 1
			var n: int = (s["ring"] as Array).count(1)
			game.tell("barrel", [arg, n])
			if n == 6:
				g.trap()
				game.tell("tried", ["ring"])
		"fuse":
			if ring_closed() and _fuse <= 0.0 and typeof(arg) == TYPE_INT and arg >= 0 and arg < 6 and near.call(city.ring[arg]):
				_fuse = 8.0
				game.tell("fuse", [])
		"boom":                                       # somebody's shot one of them (or it caught fire)
			if ring_closed():
				blow()


func _trade(id: int, v: Dictionary, p: Node3D, arg: Variant) -> void:
	if typeof(arg) != TYPE_ARRAY or arg.size() != 2 or typeof(arg[0]) != TYPE_INT or typeof(arg[1]) != TYPE_INT or arg[0] < 0 or arg[0] >= 3:
		return
	var goods: Array = GD.TRADERS[arg[0]]["goods"]
	if arg[1] < 0 or arg[1] >= goods.size() or p.global_position.distance_to(city.traders[arg[0]]["pos"]) > 6.0:
		return
	game.sell(id, v, goods[arg[1]])


## All six at once.
func blow() -> void:
	_fuse = -1.0
	var s := info()
	if not ring_closed():
		return
	s["ring"] = [2, 2, 2, 2, 2, 2]
	s["giant"] = 1
	s["hp"] = 1.0
	game.tell("blast", [])
	for q: Node3D in game.people():
		for at: Vector3 in city.ring:
			var d: float = q.global_position.distance_to(at)
			if d < 7.5:
				game.hurt_person(q, 65.0 * (1.0 - d / 9.0), at, "the explosion")
				break
	for f: Node3D in game.foes.values():
		if f.kind == "zombie" and f.global_position.distance_to(City.world(City.SQUARE)) < 24.0:
			f.burn(0)
	var g := giant()
	if g:
		g.blast()
	game.noise("boom", City.world(City.SQUARE))


## The life's gone out of him, and the fire goes through the whole city.
func cleanse() -> void:
	var s := info()
	s["clean"] = true
	s["giant"] = 2
	game.tell("cleanse", [])
	for id: int in game.vit:
		game.tell("tried", ["giant"], id)
		game.tell("book", ["beat", "giant"], id)
		game.vit[id]["pack"]["scrap"] = mini(game.pack_max(id, "scrap"), int(game.vit[id]["pack"]["scrap"]) + int(GD.BEASTS["giant"]["pay"]))
	for f: Node3D in game.foes.values():
		if f.kind == "zombie":
			get_tree().create_timer(5.0 + f.global_position.distance_to(City.world(City.SQUARE)) / 24.0, false).timeout.connect(func() -> void:
				if is_instance_valid(f):
					f.burn(0))
	game._save()


## The nearest open bit of street.
func free_spot(at: Vector3) -> Vector3:
	var c: Vector2i = city.nearest_free(City.local(at) + Vector2(randf_range(-2.0, 2.0), randf_range(-2.0, 2.0)))
	return City.world(Vector2(c)) if c.x != 9999 else City.world(Vector2(9, 50))


# ---------------------------------------------------------------- what happened (every computer: game._ev)
func event(what: String, a: Array) -> void:
	var sq := City.world(City.SQUARE)
	match what:
		"broke":
			Sfx.play3d("smash", a[0] + Vector3.UP, 2.0)
			game.fx.splinters(a[0] + Vector3(0, 0.8, 0), 22)
		"barrel":
			Sfx.play3d("fix", city.ring[a[0]] + Vector3.UP, 2.0, 0.7)
			if int(a[1]) < 6:
				game.hud.note("Barrel %d of 6. Shhh, don't wake him." % a[1], true)
			else:
				game.hud.message("THE RING'S CLOSED! HE CAN'T GET OUT!", "good")
				game.hud.message("Get back, and shoot a barrel: they all go up at once", "warn")
				game.me.shake(1.0)
		"fuse":
			_fuse_t = 8.0
			game.hud.message("THE FUSE IS LIT! RUN!", "bad")
			Sfx.play3d("fuse", sq, 6.0)
		"blast":
			for i in 6:
				var at: Vector3 = city.ring[i]
				get_tree().create_timer(0.03 + 0.07 * i).timeout.connect(func() -> void:
					game.fx.boom(at + Vector3(0, 0.6, 0))
					Sfx.play3d("explosion_big", at, 4.0, randf_range(0.85, 1.1)))
			game.me.shake(clampf(3.0 - game.me.global_position.distance_to(sq) / 40.0, 0.4, 2.6))
			game.hud.message("BOOM! NOW HE CAN BE HURT!", "good")
			game.hud.message("Shoot him until he falls down. His head's his weak spot.", "warn")
		"slam":
			Sfx.play3d("monster_slam", a[0], 4.0)
			game.fx.earth(a[0], 1.6)
			game.me.shake(clampf(1.8 - game.me.global_position.distance_to(a[0]) / 16.0, 0.0, 1.6))
		"slime":
			game.fx.slime(a[0], a[1], a[2])
			Sfx.play3d("gulp", a[0], 8.0, 0.7)
		"fell_giant":
			game.hud.message("HE'S DOWN! BURN HIM, QUICK!", "good")
			game.hud.message("Flamethrower or flares (N), before he gets up again", "warn")
		"guard":
			game.fx.shot(a[0], a[1], Color(1.0, 0.8, 0.45))
			Sfx.play3d("rifle", a[0], -8.0)
		"follow":
			_trail[a[0]] = []
			Sfx.play2d("levelup", -8.0)
			if a[1] == game.me.id:
				game.hud.message("%s: \"%s\"" % [NAMES[a[0]], ["Thank you! I'm right behind you. Where's safe?", "Bless you. I'll follow you. Get us off this street!", "I thought nobody was coming! Lead the way."][a[0]]], "say")
				game.hud.note("Bring %s up to a survivors' place, or to a roof with your hut on it" % NAMES[a[0]], true)
		"saved":
			Sfx.play2d("victory", -4.0, 1.1)
			game.hud.message("%s SAVED %s!" % [str(a[1]).to_upper(), NAMES[a[0]].to_upper()], "good")
			game.hud.message(["Sam: \"I'm a good shot. I'll keep them off this roof.\"", "Doctor Ada: \"Come to me when you're hurt. I'll patch you up.\"", "Marcus: \"Every morning I'll have a fuel can for you.\""][a[0]], "say")
		"cleanse":
			_clean_t = 0.0
			_skip = false
			game.hud.clear_for_scene()
			Sfx.play3d("whoosh", sq, 10.0, 0.4)


# ---------------------------------------------------------------- the last scene
## The fire takes him, goes through every street, and the sun comes out.
func scene() -> bool:
	return clean() and _clean_t < SCENE and not _skip and game.me != null and City.here(game.me.global_position)


func skip() -> void:
	_skip = true


func camera() -> Transform3D:
	return _cam


func _scene(_delta: float) -> void:
	var sq := City.world(City.SQUARE)
	var t := _clean_t
	var look := func(from: Vector3, to: Vector3) -> void: _cam = Transform3D(Basis.looking_at(to - from), from)
	if t < 5.0:
		var a := 0.5 + t * 0.12
		look.call(sq + Vector3(cos(a) * (12.0 - t * 0.6), 3.0 + t * 0.5, sin(a) * (12.0 - t * 0.6)), sq + Vector3(0, 1.2 + t * 0.25, 0))
	elif t < 11.5:
		look.call(sq + Vector3(48.0, 44.0 + (t - 5.0) * 2.4, 66.0), sq + Vector3(6.0, 0, 4.0))
	else:
		var k := (t - 11.5) / (SCENE - 11.5)
		look.call(City.world(Vector2(4, 70), 13.0 + 6.0 * k), City.world(Vector2(-4, -60), 16.0 + 14.0 * k))
	for e: Array in [[1.2, "The life goes out of him..."], [6.2, "...and the fire goes through every street"], [12.0, "The air's clean. The sun's coming out."], [15.2, "The city's yours."]]:
		if t >= float(e[0]) and t - _delta < float(e[0]):
			game.hud.say(e[1])
	if t >= 5.0 and t - _delta < 5.0:
		Sfx.play2d("explosion_big", -4.0, 0.5)
	if t >= 12.0 and t - _delta < 12.0:
		Sfx.play2d("victory", 0.0)


# ---------------------------------------------------------------- every frame
func _process(delta: float) -> void:
	if game == null or game.me == null or info().is_empty():
		return
	if clean():
		_clean_t += delta
		_fire_wave()
	_fuse_t -= delta
	var eye: Vector3 = game.me.cam.global_position
	visible = City.here(eye)
	_follow(delta)
	if not visible:
		return
	if scene():
		_scene(delta)
	_look_t -= delta
	if _look_t <= 0.0:
		_look_t = 0.2
		_show_things()
	_show_folk(delta, eye)
	_shout_t -= delta
	if _shout_t <= 0.0:                                    # "Help! Up here!"
		_shout_t = randf_range(9.0, 16.0)
		for i in 3:
			if int(info()["people"][i]) == 0 and (_pos[i] as Vector3).distance_to(eye) < 60.0:
				Sfx.play3d("cry", _pos[i] + Vector3(0, 1.5, 0), 2.0, [0.85, 1.2, 0.95][i])
				if (_pos[i] as Vector3).distance_to(eye) < 45.0:
					game.hud.message("%s: \"%s\"" % ["Somebody", ["Help! Over here, by the bus!", "Is somebody there? Please help me!", "Hey! In here! Get me out!"][i]], "say")
				break


## They walk exactly where you've walked: up ladders, over bridges... (worked out on every computer).
func _follow(delta: float) -> void:
	for i in 3:
		var who := int(info()["people"][i])
		if who == -1:
			_pos[i] = info()["home"][i]
			continue
		if who == 0 or not game.people_nodes.has(who):
			_pos[i] = city.lost[i]["pos"]
			_trail[i] = []
			continue
		var p: Node3D = game.people_nodes[who]
		var trail: Array = _trail[i]
		var at := p.global_position
		if trail.is_empty() or (trail[-1] as Vector3).distance_to(at) > 0.45:
			trail.append(at)
			if trail.size() > 400:
				trail.pop_front()
		var far := 0.0                                      # how far behind they are, along the way you went
		var last: Vector3 = _pos[i]
		for q: Vector3 in trail:
			far += last.distance_to(q)
			last = q
		var step := clampf((far - 1.9) * 3.0, 0.0, 6.4) * delta
		if far > 60.0:
			step = far - 20.0
		var was: Vector3 = _pos[i]
		while step > 0.0 and not trail.is_empty():
			var d := (_pos[i] as Vector3).distance_to(trail[0])
			if d <= step:
				_pos[i] = trail.pop_front()
				step -= d
			else:
				_pos[i] = (_pos[i] as Vector3).move_toward(trail[0], step)
				step = 0.0
		var moved := (_pos[i] as Vector3) - was
		var dir := moved if Vector2(moved.x, moved.z).length() > 0.004 else at - (_pos[i] as Vector3)
		if Vector2(dir.x, dir.z).length() > 0.004:
			_yaw[i] = lerp_angle(_yaw[i], atan2(-dir.x, -dir.z), clampf(delta * 8.0, 0.0, 1.0))


func _show_folk(delta: float, eye: Vector3) -> void:
	for i in 6:
		var at: Vector3 = city.traders[i]["pos"] if i < 3 else _pos[i - 3]
		var yaw: float = float(city.traders[i]["yaw"]) + PI if i < 3 else _yaw[i - 3]
		var near := eye.distance_to(at) < 75.0 and not (clean() and scene())
		if near and _folk[i] == null:
			var m := Model.new()
			add_child(m)
			m.setup(["driver", "driver2", "driver3", "driver3", "driver2", "driver"][i], func(_x: float, _z: float) -> float: return at.y)
			_folk[i] = m
		if _folk[i] == null:
			continue
		(_folk[i] as Node3D).visible = near
		if near:
			var me: Vector3 = game.me.global_position
			var close := me.distance_to(at) < 7.0
			if close and (i < 3 or int(info()["people"][i - 3]) == -1):          # they look at you
				yaw = atan2(-(me.x - at.x), -(me.z - at.z))
			_folk[i].ground = func(_x: float, _z: float) -> float: return at.y
			_folk[i].show_at(at, yaw, {"sit": false, "special": (i >= 3 and int(info()["people"][i - 3]) == 0 and fmod(_shout_t, 4.0) < 2.5) or (i < 3 and close and fmod(_look_t + eye.x, 9.0) < 1.0)}, delta)


# ---------------------------------------------------------------- things lying about
func _make_things() -> void:
	var can := Kit.new(self, "Can")
	can.mat(Color(0.52, 0.09, 0.05), "metal", 0.5, 0.3)
	can.b.bbox(Vector3(0, 0.24, 0), Vector3(0.36, 0.46, 0.19), 0.03)
	can.b.bbox(Vector3(0, 0.51, 0), Vector3(0.22, 0.04, 0.05), 0.01)
	for s: float in [-0.09, 0.09]:
		can.b.cyl(Vector3(s, 0.45, 0), Vector3(s, 0.52, 0), 0.016, 6)
	can.mat(Color(0.75, 0.65, 0.12), "plain", 0.6)
	can.b.box(Vector3(0, 0.25, 0.098), Vector3(0.2, 0.15, 0.004))
	var mesh := can.done().mesh
	can.root.queue_free()
	for at: Vector3 in city.cans:
		var m := MeshInstance3D.new()
		m.mesh = mesh
		m.position = at
		m.rotation.y = at.x
		m.visibility_range_end = 60.0
		add_child(m)
		_glint(m, 0.75)
		_cans.append(m)
	for e: Dictionary in city.junk:
		_junk.append(_old_furniture(e))
	for k: String in city.arms:
		var n := Guns.build(k)
		n.position = (city.arms[k] as Vector3) + Vector3(0, 0.12 if k == "flamer" else 0.05, 0)
		n.rotation = Vector3(0, 1.0, PI * 0.5 if k == "crossbow" else 0.0)
		n.scale = Vector3.ONE * 1.5
		(n.get_node("Gun") as MeshInstance3D).visibility_range_end = 50.0
		add_child(n)
		_glint(n, 0.4)
		_arms[k] = n
	for i in 6:
		_ring.append(_barrel(city.ring[i]))
	_folk.resize(6)


func _glint(n: Node3D, y: float) -> void:
	var g := MeshInstance3D.new()
	g.mesh = (load("res://scripts/game/sites.gd") as GDScript).call("_glint_mesh")
	g.position.y = y
	g.visibility_range_end = 32.0
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(g)


## A wardrobe, a table with chairs, or a heap of crates: wood, if you break it up.
func _old_furniture(e: Dictionary) -> Node3D:
	var k := Kit.new(self, "Junk", e["pos"], e["yaw"])
	var c := Color(0.34, 0.22, 0.13)
	k.mat(c, "planks", 0.9)
	match int(e["look"]):
		0:
			k.solid(Vector3(0, 0.95, 0), Vector3(1.25, 1.9, 0.6))
			k.mat(c * 0.7, "planks", 0.9)
			k.look(Vector3(0, 0.98, 0.31), Vector3(0.02, 1.7, 0.02))
			for s: float in [-0.08, 0.08]:
				k.b.sphere(Vector3(s, 0.95, 0.33), 0.03, 7, 4)
		1:
			k.look(Vector3(0, 0.74, 0), Vector3(1.5, 0.07, 0.85))
			for s: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
				k.look(Vector3(s.x * 0.66, 0.36, s.y * 0.34), Vector3(0.08, 0.72, 0.08))
			k.look(Vector3(0.3, 0.3, 0.9), Vector3(0.45, 0.06, 0.45), Basis(Vector3.RIGHT, 0.9))
			k.look(Vector3(0.3, 0.42, 1.1), Vector3(0.45, 0.5, 0.05), Basis(Vector3.RIGHT, 0.7))
			k.collide(Vector3(0, 0.4, 0), Vector3(1.5, 0.8, 0.85))
		_:
			for q: Array in [[Vector3(-0.35, 0.33, 0), 0.2], [Vector3(0.4, 0.33, 0.1), -0.3], [Vector3(0.0, 0.96, 0.02), 0.5]]:
				k.look(q[0], Vector3(0.66, 0.62, 0.58), Basis(Vector3.UP, q[1]))
			k.collide(Vector3(0, 0.62, 0), Vector3(1.4, 1.24, 0.75))
	k.done().visibility_range_end = 90.0
	k.body.set_meta("junk", city.junk.find(e))
	return k.root


## One place in the ring: a chalk mark, and the barrel once it's there.
func _barrel(at: Vector3) -> Dictionary:
	var k := Kit.new(self, "Chalk", at)
	k.glow(Color(0.85, 0.8, 0.6), 0.25)
	k.b.lathe(PackedVector2Array([Vector2(0.5, 0.012), Vector2(0.62, 0.012), Vector2(0.62, 0.02), Vector2(0.5, 0.02), Vector2(0.5, 0.012)]), 24, false)
	for r: float in [0.785, -0.785]:
		k.b.push_at(Vector3(0, 0.014, 0), Basis(Vector3.UP, r))
		k.b.box(Vector3.ZERO, Vector3(0.7, 0.008, 0.09))
		k.b.pop()
	k.done(false).visibility_range_end = 60.0
	k.body.queue_free()
	var b := Kit.new(self, "Barrel", at)
	b.mat(Color(0.5, 0.09, 0.05), "metal", 0.55, 0.35)
	b.b.cyl(Vector3.ZERO, Vector3(0, 0.95, 0), 0.32, 18)
	for y: float in [0.03, 0.32, 0.63, 0.92]:
		b.b.cyl(Vector3(0, y - 0.014, 0), Vector3(0, y + 0.014, 0), 0.335, 18)
	b.mat(Color(0.7, 0.55, 0.08), "plain", 0.6)
	b.b.cyl(Vector3(0, 0.42, 0), Vector3(0, 0.54, 0), 0.324, 18)
	b.mat(Color(0.05, 0.05, 0.05), "plain", 0.7)          # wired to the next one
	b.b.cyl(Vector3(0.1, 0.95, 0), Vector3(0.1, 1.05, 0), 0.05, 8)
	b.collide(Vector3(0, 0.48, 0), Vector3(0.58, 0.96, 0.58))
	b.body.set_meta("barrel", true)
	b.done().visibility_range_end = 140.0
	return {"chalk": k.root, "barrel": b.root}


static func _solid(n: Node3D, on: bool) -> void:
	n.visible = on
	for c in n.get_node("Body").get_children() if n.has_node("Body") else []:
		(c as CollisionShape3D).set_deferred("disabled", not on)


func _show_things() -> void:
	var s := info()
	for i in _cans.size():
		_cans[i].visible = not i in s["cans"]
	for i in _junk.size():
		if _junk[i].visible == (i in s["broke"]):
			_solid(_junk[i], not i in s["broke"])
	for k: String in _arms:
		_arms[k].visible = not k in game.my()["guns"]
	for i in 6:
		_ring[i]["chalk"].visible = int(s["ring"][i]) == 0
		if _ring[i]["barrel"].visible != (int(s["ring"][i]) == 1) or _ring[i].get("new", true):
			_ring[i]["new"] = false
			_solid(_ring[i]["barrel"], int(s["ring"][i]) == 1)


## The ring of fire that goes out from him through the whole city.
func _fire_wave() -> void:
	var on := _clean_t > 4.6 and _clean_t < 13.0
	if not on:
		if _wave:
			_wave.queue_free()
			_wave = null
		return
	if _wave == null:
		_wave = MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = 1.0
		c.bottom_radius = 1.0
		c.height = 1.0
		c.cap_top = false
		c.cap_bottom = false
		c.radial_segments = 96
		_wave.mesh = c
		var m := ShaderMaterial.new()
		var sh := Shader.new()
		sh.code = """shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform sampler2D noise_tex : repeat_enable;
uniform float r = 1.0;
uniform float fade = 1.0;
void fragment() {
	vec2 p = vec2(UV.x * r * 0.35, UV.y * 0.7 + TIME * 0.9);
	float n = texture(noise_tex, p * 0.21).r * 0.65 + texture(noise_tex, p * 0.63 + 0.3).r * 0.35;
	float a = smoothstep(0.25, 0.75, n + UV.y * 0.75 - 0.4);
	ALBEDO = mix(vec3(1.0, 0.16, 0.02), vec3(1.0, 0.72, 0.25), smoothstep(0.45, 1.0, a * UV.y + 0.2)) * 2.2;
	ALPHA = a * fade;
}"""
		m.shader = sh
		m.set_shader_parameter("noise_tex", city.get_node("Look").facade.get_shader_parameter("noise_tex"))
		_wave.material_override = m
		_wave.extra_cull_margin = 400.0
		_wave.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_wave)
	var r := 3.0 + (_clean_t - 4.6) * 24.0
	_wave.global_position = City.world(City.SQUARE, 5.0)
	_wave.scale = Vector3(r, 11.0, r)
	(_wave.material_override as ShaderMaterial).set_shader_parameter("r", r)
	(_wave.material_override as ShaderMaterial).set_shader_parameter("fade", 1.0 - smoothstep(11.0, 13.0, _clean_t))


# ---------------------------------------------------------------- what E does here (player._find_target)
func targets(from: Vector3) -> Array:
	var s := info()
	var out: Array = []
	for i in city.cans.size():
		if not i in s["cans"] and from.distance_to(city.cans[i]) < 6.0:
			out.append(["can", i, city.cans[i] + Vector3(0, 0.25, 0)])
	for i in city.junk.size():
		if not i in s["broke"] and from.distance_to(city.junk[i]["pos"]) < 6.0:
			var at: Vector3 = city.junk[i]["pos"] + Vector3(0, 0.8, 0)
			out.append(["junk", i, at + (from - at).normalized() * 0.5])
	for k: String in city.arms:
		if not k in game.my()["guns"] and from.distance_to(city.arms[k]) < 6.0:
			out.append(["arm", k, city.arms[k] + Vector3(0, 0.15, 0)])
	for i in 3:
		if from.distance_to(city.traders[i]["pos"]) < 7.0:
			out.append(["trader", i, city.traders[i]["pos"] + Vector3(0, 1.35, 0)])
		if from.distance_to(_pos[i]) < 7.0:
			if int(s["people"][i]) == 0:
				out.append(["rescue", i, _pos[i] + Vector3(0, 1.3, 0)])
			elif int(s["people"][i]) == -1 and i == 1:
				out.append(["doctor", null, _pos[i] + Vector3(0, 1.3, 0)])
	for i in 6:
		if from.distance_to(city.ring[i]) < 6.0 and not clean():
			if int(s["ring"][i]) == 0:
				out.append(["barrel", i, city.ring[i] + Vector3(0, 0.1, 0)])
			elif ring_closed():
				out.append(["fuse", i, city.ring[i] + Vector3(0, 0.75, 0)])
	return out


## What the screen says about it: [E, hold E]
func describe(t: Dictionary, v: Dictionary) -> Array:
	match t["kind"]:
		"can": return ["Take the fuel can", ""]
		"junk": return ["", "break it up for wood (noisy)"]
		"arm": return ["Take the %s" % ("FLAMETHROWER" if t["arg"] == "flamer" else "crossbow (it's silent)"), ""]
		"trader": return ["Trade with %s" % GD.TRADERS[t["arg"]]["name"], ""]
		"rescue": return ["", "help %s" % NAMES[t["arg"]]]
		"doctor": return ["Doctor Ada: get patched up" if v["hp"] < GD.HP else "Doctor Ada: \"You look fine to me.\"", ""]
		"barrel":
			var g := giant()
			if g != null and g.mode != Giant.SLEEP:
				return ["He's awake! Put barrels here in the daytime, while he sleeps", ""]
			if int(v["pack"].get("fuel", 0)) < 1 or int(v["pack"]["scrap"]) < GD.BARREL:
				return ["A barrel goes here: 1 fuel can and %d scrap" % GD.BARREL, ""]
			return ["", "put a barrel here (1 fuel can, %d scrap)" % GD.BARREL]
		"fuse": return ["", "light the fuse, and RUN"]
	return ["", ""]
