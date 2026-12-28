extends Node3D
## What goes on in the caves: who lives there, digging for ore, the old mine's lift and lockers, waking the Iron Digger. The host
## decides (tick, act); every computer shows it from st["deep"] (show_me), and walks its own player in and out (_doors).

const GD := preload("res://scripts/data/game_data.gd")
const Caves := preload("res://scripts/game/caves.gd")
const Look := preload("res://scripts/game/cave_look.gd")
const Deep := preload("res://scripts/game/deep.gd")
const Borer := preload("res://scripts/game/borer.gd")
const Bunker := preload("res://scripts/game/bunker.gd")
const ACTS := ["mine", "cave", "locker", "cage", "switch", "sellore", "bumped"]
## Who lives in each: [kind, how many, how many more later on (from day 5)]
const WHO := [[["bats", 1, 0], ["hanger", 1, 1]], [["miner", 1, 1], ["bats", 1, 0]], [["hanger", 2, 1]], [["miner", 1, 1], ["hanger", 2, 1], ["bats", 1, 0], ["lurker", 1, 0], ["borer", 1, 0]]]

var game: Node
var caves: Caves
var _alive := {}                  # caves with creatures in them now -> how long nobody's been in there
var _dark_t := 20.0
var _thinks := 2
var _think_at := -1
var _cool := 0.0
var _ore_t := 0.0
var _drip := 3.0
var _roots: Array = []            # [node, seconds] of the ones coming up through the floor
var _speak_t := 0.0
var _was_in := -1
var _above := -99.0
var _ripple := -99.0
var _walls: Array = []            # light through the cracks, before it breaks out: [light, seconds]


## ore: which rocks have been hit (how often), -1 = nothing left. found: cave -> the day. slain: who's been beaten -> the day.
## wake: how nearly the machine's awake. boss: 0 asleep, 1 awake, 2 switched off for good. hp: how much of it is left.
static func fresh() -> Dictionary:
	return {"ore": {}, "found": {}, "slain": {}, "wake": 0.0, "boss": 0, "hp": 1.0, "opened": [], "map": false}


func start(g: Node) -> void:
	game = g
	name = "CaveLife"
	process_priority = -5
	caves = g.world.caves


func info() -> Dictionary:
	return game.st["deep"]


func gone(i: int) -> bool:
	return int(info()["ore"].get(i, 0)) == -1


func boss() -> Borer:
	for f: Node3D in game.foes.values():
		if f is Borer:
			return f
	return null


func may_think() -> bool:
	if _think_at != Engine.get_physics_frames():
		_think_at = Engine.get_physics_frames()
		_thinks = 2
	_thinks -= 1
	return _thinks >= 0


## In the cart or the boat?
func riding(p: Node3D) -> bool:
	return p != null and p.ride_kind() != ""


## Out on the water (in a boat or swimming)?
func on_lake(p: Node3D) -> bool:
	return p.global_position.y < Caves.WATER + 0.1 and caves.wet(Caves.local(p.global_position))


func free_spot(at: Vector3) -> Vector3:
	var q := caves.nearest_free(Caves.local(at) + Vector2.from_angle(randf() * TAU) * 1.5)
	if q == Vector2i(9999, 0):
		return caves.world(caves.caves[maxi(0, caves.cave_at(at))]["e"], 0.05)
	return caves.world(Vector2(q), 0.05)


# ---------------------------------------------------------------- the host's rules
func tick(delta: float) -> void:
	var inside := {}
	for p: Node3D in game.people():
		var c := caves.cave_at(p.global_position)
		if c >= 0:
			inside[c] = true
	for c: int in inside:
		if not _alive.has(c) and not Settings.has_arg("no-foes"):
			fill(c)
		_alive[c] = 0.0
	for c: int in _alive.keys():
		if not inside.has(c):
			_alive[c] += delta
			if float(_alive[c]) > 14.0:
				_alive.erase(c)
				for f: Node3D in game.foes.values():
					if (f is Deep and f.cave == c) or (f is Borer and c == Caves.BIG):
						game.remove_foe(f)
				if c == Caves.BIG and int(info()["boss"]) == 1:
					info()["boss"] = 0
					info()["wake"] = 0.0
					info()["hp"] = 1.0
	var b := boss()
	if b == null or b.mode == Borer.SLEEP:
		info()["wake"] = maxf(0.0, float(info()["wake"]) - delta * 0.004)
	if not inside.is_empty() and game.is_night() and not Settings.has_arg("no-foes"):
		_dark_t -= delta
		if _dark_t <= 0.0:
			_dark_t = GD.DARK_EVERY
			var c: int = inside.keys().pick_random()
			if game.foes.values().filter(func(f: Node3D) -> bool: return f.kind == "hanger" and f.cave == c).size() < 5:
				var who: Array = game.people().filter(func(p: Node3D) -> bool: return caves.cave_at(p.global_position) == c)
				var by := Caves.local((who.pick_random() as Node3D).global_position)
				for tries in 40:
					var q := by + Vector2.from_angle(randf() * TAU) * randf_range(15.0, 30.0)
					if caves.open_at(q) and caves.cave_at(caves.world(q)) == c and who.all(func(p: Node3D) -> bool: return q.distance_to(Caves.local(p.global_position)) > 13.0):
						bring("hanger", q).mode = Deep.HUNT
						for p: Node3D in who:
							game.tell("msg", ["It's night. More of them come out of the cracks. GET OUT OF HERE!", "bad"], p.id)
						break
	elif not game.is_night():
		_dark_t = 12.0


## Everything that lives in this cave, where it belongs, but not right beside anybody.
func fill(c: int) -> void:
	var spots: Array = (caves.caves[c]["spots"] as Array).duplicate()
	var up: Array = game.people().filter(func(p: Node3D) -> bool: return caves.cave_at(p.global_position) == c).map(func(p: Node3D) -> Vector2: return Caves.local(p.global_position))
	var n := 0
	for e: Array in WHO[c]:
		for i in int(e[1]) + (int(e[2]) if int(game.st["day"]) >= 5 else 0):
			var k: String = e[0]
			var key := "%d:%s:%d" % [c, k, i]
			if int(info()["slain"].get(key, 0)) == int(game.st["day"]):
				continue
			if int(info()["boss"]) == 2 and c == Caves.BIG and k in ["borer", "miner"]:          # (it's off, and they've all gone home)
				continue
			var q := Vector2.ZERO
			if k == "borer":
				q = Caves.local(caves.hall) + Vector2(-9.0, 0.0)
			elif k == "lurker":
				q = Caves.local(caves.island) + Vector2(13.0, 9.0)
			elif c == Caves.BIG:
				q = {"miner": [spots[0], spots[3]], "hanger": [Caves.local(caves.rail[95]), Caves.local(caves.rail[255]), Caves.local(caves.rail[330])], "bats": [Vector2(194, 137)]}[k][i]
			else:
				q = spots[1 + (n * 2 + i) % 3] if k != "bats" else spots[2]
			n += 1
			if k != "lurker" and k != "borer":
				q = Vector2(caves.nearest_free(q))
				for tries in 30:
					if up.all(func(p: Vector2) -> bool: return p.distance_to(q) > 13.0):
						break
					q = Vector2(caves.nearest_free((spots.pick_random() as Vector2) + Vector2(randf_range(-4, 4), randf_range(-4, 4))))
			bring(k, q).set_meta("key", key)


func bring(k: String, q: Vector2) -> Node3D:
	var at := caves.world(q)
	if k in ["hanger", "bats"]:
		at.y = caves.ceiling_at(q)
	elif k == "lurker":
		at.y = Caves.WATER - 3.6
	return game.spawn_foe(k, at)


func beaten(f: Node3D, by: int) -> void:
	game.st["beaten"] += 1
	game.tell("book", ["beat", f.kind])
	if f.has_meta("key"):
		info()["slain"][f.get_meta("key")] = int(game.st["day"])
	var pay := int(GD.BEASTS[f.kind]["pay"]) + randi_range(0, 2)
	var at: Vector3 = f.global_position
	if f.kind == "lurker":                           # (what it had in it floats to the landing)
		var l: Dictionary = caves.landings[0]
		for e: Dictionary in caves.landings:
			if e["boat"].distance_to(at) < l["boat"].distance_to(at):
				l = e
		at = l["pos"]
	else:
		at = caves.world(Vector2(caves.nearest_free(Caves.local(at))))
	game.drop_bag(at, {"scrap": pay})
	game.tell("got", ["You beat %s!%s" % [GD.names_of({f.kind: 1}), " Something's washed up at the landing." if f.kind == "lurker" else ""]], by)
	if f.kind == "stoneman" and by != 0:
		_put_in(by, "gold", 3)


## The stone man's sat down again: he's a rock with gold in it, as if nothing had happened.
func sat_down(f: Node3D) -> void:
	if f.ore >= 0:
		info()["ore"].erase(f.ore)


func morning() -> void:
	var s := info()
	for i: int in s["ore"].keys():
		var c: int = caves.ores[i]["cave"]
		if not _alive.has(c) and randf() < GD.ORE_BACK:
			s["ore"].erase(i)


static func pieces(v: Dictionary) -> int:
	var n := 0
	for k: String in v.get("ore", {}):
		n += int(v["ore"][k])
	return n


static func worth(v: Dictionary) -> int:
	var n := 0
	for k: String in v.get("ore", {}):
		n += int(v["ore"][k]) * int(GD.ORES[k]["pay"])
	return n


func ore_max(id: int) -> int:
	return GD.ORE_MAX[game.up(id, "pack")]


func _put_in(id: int, what: String, n: int) -> int:
	var v: Dictionary = game.vit[id]
	n = mini(n, ore_max(id) - pieces(v))
	if n > 0:
		v["ore"][what] = int(v["ore"].get(what, 0)) + n
		game.st["dug"] = int(game.st.get("dug", 0)) + n
		game.tell("got", ["+%d %s (he'll give you %d scrap for %s)" % [n, GD.ORES[what]["name"], n * int(GD.ORES[what]["pay"]), "it" if n == 1 else "them"]], id)
	return n


func act(id: int, v: Dictionary, p: Node3D, kind: String, arg: Variant) -> void:
	var s := info()
	match kind:
		"mine":
			if typeof(arg) != TYPE_INT or arg < 0 or arg >= caves.ores.size() or gone(arg) or not "pick" in v["guns"] or p.global_position.distance_to(caves.ores[arg]["pos"]) > 4.6 or not game._ready_to(id, GD.PICK["every"]):
				return
			var o: Dictionary = caves.ores[arg]
			game.noise("mine", o["pos"], id)
			if o["stone"]:
				s["ore"][arg] = -1
				var f: Node3D = game.spawn_foe("stoneman", o["pos"])
				f.ore = arg
				f.prey = p
				f.home = Caves.local(o["pos"])
				game.met("stoneman")
				game.tell("chip", [arg, 9])
				return
			var hall: bool = o["what"] == "crystal" and o["cave"] == Caves.BIG and Caves.local(o["pos"]).distance_to(Caves.local(caves.hall)) < 32.0 and int(s["boss"]) == 0
			if hall:                                      # (also when your bag's full: it's the noise that does it)
				s["wake"] = minf(1.0, float(s["wake"]) + float(GD.BORER["wake"]) / float(GD.ORES["crystal"]["hits"]) * 1.5)
			if pieces(v) >= ore_max(id):
				game.tell("no", ["You can't carry any more ore. Sell it to the man in the mask."], id)
				return
			var n := int(s["ore"].get(arg, 0)) + 1
			var need: int = GD.ORES[o["what"]]["hits"]
			game.tell("chip", [arg, need - n])
			if n < need:
				s["ore"][arg] = n
				return
			s["ore"][arg] = -1
			_put_in(id, o["what"], int(GD.ORES[o["what"]]["gives"]))
			game.tell("tried", ["ore"], id)
		"cave":                                        # somebody's walked in
			if typeof(arg) == TYPE_INT and arg >= 0 and arg < 4:
				if not s["found"].has(arg):
					s["found"][arg] = int(game.st["day"])
					game.tell("msg", ["%s found %s!" % [Net.player_name(id), Caves.NAMES[arg]], "good"])
				game.tell("tried", ["cave" if arg != Caves.BIG else "mine"], id)
		"locker":
			if typeof(arg) == TYPE_INT and arg >= 0 and arg < caves.lockers.size() and not arg in s["opened"] and p.global_position.distance_to(caves.lockers[arg]["pos"]) < 4.6:
				s["opened"].append(arg)
				for g: String in v["guns"]:
					if GD.GUNS.has(g):
						v["ammo"][g] = int(v["ammo"].get(g, 0)) + int(GD.GUNS[g]["box"])
				var has := {"medikit": 2, "flare": 2, "scrap": 8}
				game._give(id, has)
				if has.values().any(func(n: int) -> bool: return n > 0):
					game.drop_bag(p.global_position, has)
				game.tell("got", ["And ammo for all your guns"], id)
				game.sound("rummage", caves.lockers[arg]["pos"])
		"cage":
			if typeof(arg) != TYPE_INT or p.global_position.distance_to(caves.cage if arg == 1 else caves.cage_top) > 5.0:
				return
			if int(s["boss"]) != 2:
				game.tell("no", ["There's no power. The machine in the crystal hall uses it all."], id)
				return
			var to := Caves.local(caves.cage_top if arg == 1 else caves.cage)
			game.tell("lifted", [caves.world(Vector2(caves.nearest_free(to + (Vector2(0, 2.4) if arg == 1 else Vector2(2.6, 0.8)))), 0.1)], id)
		"switch":
			var b := boss()
			if b and b.mode == Borer.STOPPED and p.global_position.distance_to(b.lever()) < 5.0:
				b.switch_off()
				s["boss"] = 2
				s["hp"] = 0.0
				game.st["beaten"] += 1
				game.drop_bag(caves.world(Vector2(caves.nearest_free(Caves.local(p.global_position)))), {"scrap": int(GD.BEASTS["borer"]["pay"])})
				game.tell("digger_off", [Net.player_name(id)])
				game.tell("book", ["beat", "borer"])
				game.tell("tried", ["shift"])
				for f: Node3D in game.foes.values():      # and the ones who were still at work go home
					if f.kind == "miner" and f.cave == Caves.BIG:
						game.remove_foe(f)
		"sellore":
			if game.shut() or p.global_position.distance_to(Bunker.SHOP) > 6.0 or pieces(v) == 0:
				return
			var n := pieces(v)
			var pay := worth(v)
			v["pack"]["scrap"] = int(v["pack"]["scrap"]) + pay
			for k: String in v["ore"]:
				v["ore"][k] = 0
			game.tell("got", ["Sold %d %s for %d scrap" % [n, "piece" if n == 1 else "pieces", pay]], id)
			game.tell("sound2", ["ui_buy", 0.0], id)
			game.tell("tried", ["sell"], id)
		"bumped":
			if riding(p):
				game.hurt_person(p, float(GD.CART["hurt"]), p.global_position, "the mine cart")


# ---------------------------------------------------------------- what E does down here
func targets(from: Vector3) -> Array:
	var out: Array = []
	var c := caves.cave_at(from)
	if c < 0:
		return out
	for i: int in caves.caves[c]["ores"]:
		if not gone(i) and from.distance_to(caves.ores[i]["pos"]) < 4.0:
			out.append(["ore", i, caves.ores[i]["pos"] + Vector3(0, 0.45, 0)])
	if c != Caves.BIG:
		return out
	for i in caves.lockers.size():
		if not i in info()["opened"]:
			out.append(["locker", i, in_front(i) + Vector3(0, 1.2, 0)])
	out.append(["cage", 0, caves.cage_top + Vector3(0, 1.25, 0)])
	out.append(["cage", 1, caves.cage + Vector3(0, 1.25, 0)])
	for e in 2:
		out.append(["cart", e, caves.look.carts[e].global_position + Vector3(0, 0.9, 0)])
	for i in caves.landings.size():
		out.append(["boat", i, caves.landings[i]["boat"] + Vector3(0, 0.35, 0)])
	var b := boss()
	if b and b.mode == Borer.STOPPED:
		out.append(["switch", 0, b.lever()])
	return out


## Right in front of these lockers (so that it works from the side as well).
func in_front(i: int) -> Vector3:
	return caves.lockers[i]["pos"] + Vector3(0, 0, -0.45).rotated(Vector3.UP, caves.lockers[i]["yaw"])


## [what it says, what holding E does]
func describe(t: Dictionary, v: Dictionary) -> Array:
	match t["kind"]:
		"ore":
			var what: String = GD.ORES[caves.ores[t["arg"]]["what"]]["name"]
			return ["There's %s in this rock. %s" % [what, "Hit it with the pickaxe." if "pick" in v["guns"] else "You need a pickaxe: the man in the mask sells one."], ""]
		"locker": return ["Open the miners' lockers", ""]
		"cage": return [("Take the lift %s" % ("up" if int(t["arg"]) == 1 else "down")) if int(info()["boss"]) == 2 else "The old lift. There's no power.", ""]
		"cart": return ["Get in the mine cart. S brakes!", ""]
		"boat": return ["Get in the boat", ""]
		"switch": return ["", "SWITCH IT OFF"]
	return ["", ""]


# ---------------------------------------------------------------- every computer: in and out, and what you see
func show_me(delta: float) -> void:
	var me: Node3D = game.me
	if me == null:
		return
	_cool -= delta
	_speak_t -= delta
	_doors(me)
	var eye: Vector3 = me.cam.global_position
	var under := Caves.here(eye)
	caves.visible = under
	game.world.dark = 1.0 if under else 0.0
	_ore_t -= delta
	if _ore_t <= 0.0:
		_ore_t = 0.3
		caves.look.show_ores(gone)
	var s := info()
	caves.look.power = move_toward(caves.look.power, 1.0 if int(s["boss"]) == 2 else 0.0, delta * 0.4)
	caves.look.alarm = move_toward(caves.look.alarm, 1.0 if int(s["boss"]) == 1 else 0.0, delta * 0.6)
	if under:
		caves.look.tick(delta, eye, game.World.daylight(game.st["hour"]), game.st["hour"])
		Sfx.loop3d("cave_air", "cave_air", eye + Vector3(0, 2, 0), -6.0)
		_drip -= delta
		if _drip <= 0.0:
			_drip = randf_range(0.6, 3.6) if caves.cave_at(eye) != 1 else randf_range(3.0, 9.0)
			var a := randf() * TAU
			Sfx.play3d("drip", eye + Vector3(cos(a), 0.0, sin(a)) * randf_range(4.0, 14.0), randf_range(-14.0, -5.0), randf_range(0.8, 1.3))
		_wakes()
	else:
		for c: Dictionary in caves.caves:              # cold air whistles in their mouths: you can hear one before you see it
			if eye.distance_to(c["door"]) < 30.0:
				Sfx.loop3d("mouth", "cave_air", c["door"] + Vector3(0, 1.2, 0), 2.0)
	for i in range(_roots.size() - 1, -1, -1):
		_roots[i][1] += delta
		var n: Node3D = _roots[i][0]
		var k: float = _roots[i][1]
		n.position.y = _roots[i][2] - 3.1 * (1.0 - smoothstep(1.05, 1.2, k)) - 3.1 * smoothstep(1.9, 2.6, k)
		if k > 2.7:
			n.queue_free()
			_roots.remove_at(i)
	for i in range(_walls.size() - 1, -1, -1):
		_walls[i][1] += delta
		(_walls[i][0] as Light3D).light_energy = 9.0 * randf_range(0.5, 1.0) * smoothstep(0.0, 1.2, _walls[i][1])
		if _walls[i][1] > 1.6:
			(_walls[i][0] as Node).queue_free()
			_walls.remove_at(i)


## Walk into the dark at the back of a cave's mouth, and you're inside; walk into the daylight, and you're out again.
func _doors(me: Node3D) -> void:
	if _cool > 0.0 or me.riding != 0 or game.my()["dead"] or game.my()["held"] != 0:
		return
	var at: Vector3 = me.global_position
	if not Caves.here(at):
		for c: Dictionary in caves.caves:
			if absf(at.x - c["door"].x) > 9.0 or absf(at.z - c["door"].z) > 9.0:
				continue
			var l: Vector3 = (at - c["door"]).rotated(Vector3.UP, -c["yaw"])
			var k := 1.3 if c["i"] == Caves.BIG else 1.0
			if l.z > 1.15 * k and l.z < 4.0 * k and absf(l.x) < 1.6 * k and absf(l.y) < 2.6:
				if me.on_pal:
					me._get_down()
				go_in(c["i"])
				me.yaw = wrapf(-PI * 0.5 + angle_difference(float(c["yaw"]) + PI, me.yaw), -PI, PI)
				return
	else:
		var i := caves.cave_at(at)
		var c: Dictionary = caves.caves[i]
		var q := Caves.local(at)
		if q.x < c["e"].x - (2.4 if i != Caves.BIG else 3.0) and absf(q.y - c["e"].y) < 5.0:
			var out := Vector3(-sin(c["yaw"]), 0, -cos(c["yaw"]))
			_step(me, game.world.on_ground(c["door"] + out * 1.9) + Vector3(0, 0.12, 0))
			me.yaw = wrapf(float(c["yaw"]) + angle_difference(PI * 0.5, me.yaw), -PI, PI)


func go_in(i: int) -> void:
	var c: Dictionary = caves.caves[i]
	_step(game.me, caves.world(c["e"] + c["way"] * 0.4, 0.12))
	game.do("cave", i)
	if _was_in != i:
		game.hud.say(Caves.NAMES[i])
	_was_in = i


func _step(me: Node3D, to: Vector3) -> void:
	_cool = 1.0
	me.drop_rope()
	me.stop_building()
	me.global_position = to
	me.velocity = Vector3.ZERO
	me._fall = 0.0
	game.hud.black.color.a = 1.0
	Sfx.play3d("cave_air", to, 2.0, 1.4)


## Rings on the water: round every boat, and where the thing is.
func _wakes() -> void:
	var n := 0
	for f: Node3D in game.foes.values():
		if f.kind == "lurker":
			caves.look.wake(0, f.global_position, clampf(1.6 + (f.global_position.y - Caves.WATER) * 0.5, 0.0, 1.2) * clampf(f.speed_now / 4.0, 0.2, 1.0))
	for p: Node3D in game.people_nodes.values():
		n += 1
		if n < 4:
			caves.look.wake(n, p.global_position, 0.35 * clampf(p.moving.length() / 3.0, 0.0, 1.0) if on_lake(p) else 0.0)


func lights_on() -> void:
	if _speak_t < 0.0:
		_speak_t = 1.0


# ---------------------------------------------------------------- what everybody sees happen
func event(what: String, a: Array) -> void:
	var me: Node3D = game.me
	match what:
		"chip":
			var o: Dictionary = caves.ores[a[0]]
			var at: Vector3 = o["pos"] + Vector3(0, 0.5, 0)
			if int(a[1]) == 9:                         # (that wasn't a rock)
				Sfx.play3d("rockfall", at, 6.0, 0.9)
				game.fx.chips(at, Look.METAL["gold"], 26)
				me.shake(clampf(1.4 - me.global_position.distance_to(at) / 14.0, 0.0, 1.2))
				_ore_t = 0.0
			else:
				Sfx.play3d("mine_hit" if int(a[1]) > 0 else "ore_break", at, 2.0, randf_range(0.92, 1.08))
				game.fx.chips(at, Look.METAL[o["what"]], 9 if int(a[1]) > 0 else 24)
				if int(a[1]) <= 0:
					_ore_t = 0.0
		"above":
			_above = game.now()
			Sfx.play2d("alarm", -10.0, 0.6)
		"ripple":
			_ripple = game.now()
			hud_once("SOMETHING'S MOVING IN THE WATER", "bad")
		"splash":
			game.fx.splash(a[0], a[1])
			Sfx.play3d("splash", a[0], 6.0, 0.7)
			me.shake(clampf(1.4 - me.global_position.distance_to(a[0]) / 16.0, 0.0, 1.4))
		"overboard":
			me.rides.overboard()
			game.hud.message("IT TIPPED YOUR BOAT! SWIM TO THE SHORE!", "bad")
		"speaker":
			if Caves.here(me.global_position) and caves.cave_at(me.global_position) == Caves.BIG:
				Sfx.play3d("machine_say%d" % int(a[0]), me.cam.global_position + Vector3(0, 5, 0), 4.0)
				game.hud.message("THE LOUDSPEAKER: \"%s\"" % Borer.SAYS[a[0]], "bad")
		"digger_up":
			game.hud.message("THE IRON DIGGER IS AWAKE", "bad")
			me.shake(1.6)
		"stuck":
			Sfx.play3d("cart_hit", a[0], 9.0, 0.5)
			game.fx.chips(a[0], Look.METAL["crystal"], 40)
			game.fx.flash(a[0], Color(0.7, 0.5, 1.0), 6.0, 14.0)
			me.shake(clampf(1.8 - me.global_position.distance_to(a[0]) / 18.0, 0.0, 1.6))
			game.hud.message("IT'S STUCK! SHOOT THE GLOWING HEART AT ITS BACK!", "good")
		"thud":
			Sfx.play3d("rockfall", a[0], 6.0, 0.7)
			game.fx.dust(a[0] + Vector3(0, 2.4, 0), 2.0)
			me.shake(clampf(1.4 - me.global_position.distance_to(a[0]) / 18.0, 0.0, 1.2))
		"crack":
			var l := OmniLight3D.new()
			l.light_color = Color(1.0, 0.5, 0.15)
			l.omni_range = 11.0
			add_child(l)
			l.global_position = a[0]
			_walls.append([l, 0.0])
			Sfx.play3d("drill", a[0], 9.0, 1.1)
			game.fx.dust(a[0] + Vector3(0, 2.0, 0), 2.0)
			game.hud.message("IT'S COMING THROUGH THE WALL!", "bad")
		"burst":
			Sfx.play3d("rockfall", a[0], 10.0, 0.8)
			game.fx.chips(a[0], Color(0.25, 0.22, 0.2), 60)
			me.shake(clampf(1.9 - me.global_position.distance_to(a[0]) / 20.0, 0.0, 1.8))
		"root":
			var n := MeshInstance3D.new()
			n.mesh = _spike()
			add_child(n)
			n.global_position = a[0] - Vector3(0, 3.1, 0)
			n.rotation.y = randf() * TAU
			_roots.append([n, 0.0, a[0].y])
			game.fx.dust(a[0] + Vector3(0, 0.5, 0), 0.8)
			Sfx.play3d("creak", a[0], 4.0, 0.7)
		"stopped":
			game.hud.message("IT'S STOPPED. PULL THE LEVER AT ITS BACK, QUICK!", "good")
			Sfx.play2d("levelup")
		"digger_off":
			game.hud.message("%s SWITCHED IT OFF. THE SHIFT IS OVER." % str(a[0]).to_upper(), "good")
			game.hud.message("The lights are on, the lift works, and everybody can go home.", "good")
			Sfx.play3d("shift_bell", me.cam.global_position + Vector3(0, 4, 0), 3.0)
			Sfx.play2d("victory", -3.0)
		"lifted":
			_step(me, a[0])
			Sfx.play2d("shutter", 0.0, 0.7)


var _said := {}

func hud_once(text: String, kind: String) -> void:
	if game.now() - float(_said.get(text, -99.0)) > 12.0:
		_said[text] = game.now()
		game.hud.message(text, kind)


static var _spike_mesh: ArrayMesh

static func _spike() -> ArrayMesh:
	if _spike_mesh == null:
		var b = Look._fresh("Root")
		preload("res://scripts/game/deep_shapes.gd")._roots(b, 3, 9, func(r: RandomNumberGenerator) -> Array:
			var a := r.randf() * TAU
			var w := r.randf_range(0.2, 0.75)
			return [Vector3(cos(a) * w, -0.3, sin(a) * w), Vector3(cos(a + 0.6) * w * 0.8, 0.9, sin(a + 0.6) * w * 0.8), Vector3(cos(a + 1.2) * w * 0.6, 1.8, sin(a + 1.2) * w * 0.6), Vector3(cos(a + 1.6) * w * 0.9, r.randf_range(2.3, 3.2), sin(a + 1.6) * w * 0.9)], 0.13)
		_spike_mesh = Look._done(b, "Root")
	return _spike_mesh


## Is one right over your head, about to drop? Something under your boat? (For the screen.)
func overhead() -> bool:
	return game.now() - _above < 1.6


func rippling() -> bool:
	return game.now() - _ripple < 3.0
