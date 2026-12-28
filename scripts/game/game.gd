extends Node3D
## The game itself. The host runs the forest (time, Clockjaw, fake trees, scrap, buildings) and everybody gets copies:
##   st      the time, the lift, the vehicles (6 times a second)    vit     everybody's health and pack (6 times a second)
##   moves   where people and creatures are (15 times a second)     lists   buildings, chopped trees, taken scrap, bags
## Friends send the host where they are (_c_move) and what they'd like to do (do()); the host decides.

const GD := preload("res://scripts/data/game_data.gd")
const V := preload("res://scripts/data/vehicles.gd")
const World := preload("res://scripts/game/world.gd")
const Bunker := preload("res://scripts/game/bunker.gd")
const Builds := preload("res://scripts/game/builds.gd")
const Prints := preload("res://scripts/game/prints.gd")
const Roofs := preload("res://scripts/game/roofs.gd")
const Zombie := preload("res://scripts/game/zombie.gd")
const Giant := preload("res://scripts/game/giant.gd")
const OldPlane := preload("res://scripts/game/plane.gd")
const Airfield := preload("res://scripts/game/airfield.gd")
const City := preload("res://scripts/game/city.gd")
const CityLife := preload("res://scripts/game/city_life.gd")
const Caves := preload("res://scripts/game/caves.gd")
const CaveLife := preload("res://scripts/game/cave_life.gd")
const Deep := preload("res://scripts/game/deep.gd")
const Borer := preload("res://scripts/game/borer.gd")
const Missions := preload("res://scripts/game/missions.gd")
const Photos := preload("res://scripts/game/photos.gd")
const Goggles := preload("res://scripts/game/goggles.gd")
const Sites := preload("res://scripts/game/sites.gd")
const Player := preload("res://scripts/game/player.gd")
const Foe := preload("res://scripts/game/foe.gd")
const Clockjaw := preload("res://scripts/game/clockjaw.gd")
const Faker := preload("res://scripts/game/faker.gd")
const Beast := preload("res://scripts/game/beast.gd")
const Searchlight := preload("res://scripts/game/searchlight.gd")
const Swallower := preload("res://scripts/game/swallower.gd")
const Pal := preload("res://scripts/game/pal.gd")
const Car := preload("res://scripts/game/car.gd")
const Props := preload("res://scripts/game/props.gd")
const Fx := preload("res://scripts/game/fx.gd")
const Hud := preload("res://scripts/game/hud.gd")
const Death := preload("res://scripts/game/death.gd")
const Book := preload("res://scripts/data/book.gd")

var world: World
var fx: Fx
var hud: Hud
var me: Player
var diff: Dictionary = GD.DIFFICULTY["normal"]
var host := true
var people_nodes := {}          # peer id -> Player
var vit := {}                   # peer id -> vitals (see _new_vitals)
var foes := {}                  # uid -> Foe
var builds := {}                # id -> {id, kind, pos, yaw, tree, store, node}
var bags := {}                  # id -> {id, pos, has, node}
var got := {}                   # heaps of scrap already taken: index -> true
var st := {"day": 1, "hour": GD.START_HOUR, "lift": 0.0, "lift_to": 0, "over": false, "sleep": false, "trees": 0, "fakes": 0, "beaten": 0, "start": 1, "met": {}, "angry": false, "heads": 0, "crash": {}, "loads": [], "helped": 0, "plane": {}, "place": 0, "deep": {}, "dug": 0, "jobs": {}, "myst": {}, "city": {},
	"boss": {"due": GD.SWALLOWER["day"], "hp": 1.0, "won": 0, "aim": Vector3.ZERO, "left": 0.0, "told": 0, "came": 0}, "cars": {}}
var cars := {}                  # id -> Car (what's in them is in st["cars"])
var plane: OldPlane = null         # the old plane at the airstrip (null: there isn't one in this forest)
var jobs: Missions               # the board in the bunker
var photos: Photos
var goggles: Goggles
var deep: CaveLife               # what goes on in the caves
var life: CityLife = null        # what goes on in the dead city (null: there isn't one)
var prints: Prints              # footprints, tire tracks, and where they lead
var things: Array = []          # noise boxes and flares lying about (host): {what, pos, left, who}
var lift := 0.0                 # where the lift is on this computer, 0 (up) to 1 (down)

var _heaps := {}                # index -> the heap of scrap you see
var _chops := {}                # tree -> [hits, when]
var _ready_peers := {}          # friends whose game has loaded
var _next_uid := 1
var _send_t := 0.0
var _move_t := 0.0
var death: Death = null          # the scene of how you died, while it's on
var killers := {}                # who got you last time: kind -> how many
var _hits := {}                  # who's been hurt by what lately (host): person -> {kind: when}
var _scene_end := 0.0            # nobody's game ends in the middle of their scene
var _over_t := 0.0
var _noise_t := 0.0
var _count_t := 0.0
var _bed_t := 0.0
var _shut_t := 0.0
var _visit := -1.0              # the hour tonight's visitor comes (-1 = nobody)
var _lists_dirty := false
var _budget := {}               # peer id -> game time their gun is ready again
var _time := 0.0                # seconds played (stops when paused)
var _probe_t := 0.0
var _loaded := {}               # who -> what they had in the saved game
var _stand := {}                  # peer id -> where they should stand when they're in
var _busy := false
var _acts: Array = []           # a friend: [number, kind, arg] the host hasn't confirmed yet
var _act_seq := 0
var _act_at := {}               # number -> when it was pressed (ms), for the connection log
var _acts_t := 0.0
var _acts_done := {}            # the host: friend -> the last number done
var _told := {}                 # "s/0/hour", "c/3/pos", "v/1/hp" -> what the friends were last told (host)
var _resend := {}               # the same -> how many more times it goes out
var _turn := 0
var _welcomed := {}             # friend -> when they were last sent everything
var _got_state := false         # a friend: the first news from the host is here
var _hello_t := 0.0
var _pids := {}                 # peer id -> who they are (Profile.player_id)
var _gone := {}                 # who -> what they had when they dropped out: they get it back if they rejoin
var _near_t := 0.0
var _fear := 0.0
var _bird_t := 5.0


## Every creature's body, made once while the forest loads (made when it first turned up, the picture would stop for a moment).
static var _made := false

func _make_bodies() -> void:
	if _made:
		return
	_made = true
	var t0 := Time.get_ticks_msec()
	for body: GDScript in [Clockjaw.Model, Searchlight.Body]:
		var m: Node3D = body.new()
		add_child(m)
		m.free()
	for k: String in GD.BEASTS:
		if k != "searchlight":
			var b: Node3D = Beast.Model.new() if not GD.BEASTS[k].get("cave", false) else Deep.Model.new()
			b.setup(k, world.ground)
			b.free()
	print("BUILD creatures: %d ms" % (Time.get_ticks_msec() - t0))


func _ready() -> void:
	name = "Game"
	host = multiplayer.is_server()
	diff = GD.DIFFICULTY[Net.cfg["difficulty"]]
	world = World.new()
	world.name = "World"
	add_child(world)
	fx = Fx.new()
	fx.name = "Fx"
	add_child(fx)
	world.build(int(Net.cfg["seed"]), bool(Net.cfg.get("air", true)), Net.cfg.get("avoid", []))
	_make_bodies()
	prints = Prints.new()
	add_child(prints)
	prints.start(self)
	st["jobs"] = Missions.fresh()
	st["myst"] = Missions.fresh_myst()
	jobs = Missions.new()
	add_child(jobs)
	jobs.start(self)
	photos = Photos.new()
	add_child(photos)
	photos.start(self)
	goggles = Goggles.new()
	add_child(goggles)
	goggles.start(self)
	st["deep"] = CaveLife.fresh()
	deep = CaveLife.new()
	add_child(deep)
	deep.start(self)
	if not world.strip.is_empty():
		st["plane"] = OldPlane.fresh()
		st["city"] = CityLife.fresh()
		life = CityLife.new()
		add_child(life)
		life.start(self)
		plane = OldPlane.new()
		add_child(plane)
		plane.start(self)
	hud = Hud.new()
	hud.name = "Hud"
	hud.game = self
	add_child(hud)
	Net.roster_changed.connect(_people_changed)
	Net.player_left.connect(_friend_left)
	if host:
		for i in world.car_spots.size():
			var k: String = V.FOUND[i]
			var c := {"kind": k, "pos": world.on_ground(world.car_spots[i][0]), "yaw": world.car_spots[i][1], "seats": [], "lights": false}
			c["seats"].resize((V.ALL[k]["seats"] as Array).size())
			c["seats"].fill(0)
			st["cars"][i + 1] = c
		if Net.cfg["load"]:
			_load_save()
		elif int(Net.cfg.get("start", 1)) > 1:          # (a later day to start on: something in your pockets, but it doesn't count as your best)
			st["start"] = int(Net.cfg["start"])
			st["day"] = st["start"]
		if Settings.has_arg("hour"):
			st["hour"] = float(Settings.arg("hour"))
		if Settings.has_arg("day"):
			st["day"] = int(Settings.arg("day"))
	_people_changed()
	_show_lists()
	if host:
		lift = st["lift"]
		if st["crash"].is_empty():
			_crash()
		if not Settings.has_arg("no-foes"):
			_plant_fakes()
			_count_clockjaws()
			_stock(is_night())
		tell("msg", ["DAY %d" % st["day"], "big"])
	else:
		_c_ready.rpc_id(1)
	if world.strip.is_empty() and Net.cfg["load"]:
		get_tree().create_timer(7.0).timeout.connect(func() -> void: hud.message("This forest is older than the airstrip. Start a new game to find the old plane!", "warn"))
	Sfx.music_play("battle")
	Sfx.music_intensity(0.0)
	if Settings.has_arg("restart-after") or Settings.has_arg("busy") or Settings.has_arg("fly-check"):
		_built_check()
	if Settings.has_arg("test"):               # tests/<name>.gd plays the game and checks the rules
		var n: Node = (load("res://tests/%s.gd" % Settings.arg("test").validate_filename()) as GDScript).new()
		n.set("game", self)
		add_child(n)


func _exit_tree() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if host and not st["over"] and not vit.is_empty():          # (leaving keeps the game; only losing ends it)
		_save()


## For tools/check_build.sh, which plays the built app (where a mistake that the editor only logs is a crash).
## --restart-after=S (the host): S seconds after a friend is in, "Try again" from a click's place in the frame.
## --fly-check: mends the old plane, flies it to the city, and beats the giant there.
## --busy (a friend): sends something every frame, so there's always a message on its way when that happens.
func _built_check() -> void:
	if Settings.has_arg("fly-check"):
		await get_tree().create_timer(1.0).timeout
		st["hour"] = 9.0
		await _cave_check()
		var pack: Dictionary = vit[me.id]["pack"]
		pack["scrap"] = 40
		pack["battery"] = 2
		for e: Array in plane.left():
			me.global_position = world.on_ground(plane.spot(e[0], e[1]))
			do(e[0], e[1])
			await get_tree().physics_frame
		me.global_position = plane.beside(0)
		do("board")
		await get_tree().create_timer(0.3).timeout
		do("engines")
		while is_inside_tree() and int(st["plane"]["flights"]) == 0:
			await get_tree().physics_frame
		await get_tree().create_timer(1.0).timeout
		print("CHECK the plane flew and landed: %s" % ("fine" if me.riding == 0 and plane.ready_to_fly() and in_city() else "NO"))
		var z: Foe = spawn_foe("zombie", me.global_position + Vector3(5, 0, 0))          # and everything the city's giant does
		z.call("burn", me.id)
		var g: Foe = life.giant() if life.giant() else spawn_foe("giant", life.city.world(life.city.SQUARE))
		await get_tree().create_timer(1.0).timeout
		st["city"]["ring"] = [1, 1, 1, 1, 1, 1]
		g.call("trap")
		life.blow()
		await get_tree().create_timer(5.0).timeout
		g.take_hit(99999.0, me.global_position, me.id)
		for i in 8:
			await get_tree().create_timer(0.4).timeout
			g.call("burn", me.id, 0.4)
		await get_tree().create_timer(28.0).timeout
		print("CHECK the giant burnt and the city's clean: %s" % ("fine" if life.clean() and not life.scene() and not st["over"] else "NO"))
		return
	if Settings.has_arg("busy"):
		_busy = true
		return
	if Settings.has_arg("restarted"):
		return
	while is_inside_tree() and _ready_peers.is_empty():
		await get_tree().physics_frame
	await get_tree().create_timer(float(Settings.arg("restart-after", "4"))).timeout
	if not is_inside_tree():
		return
	Settings.args["restarted"] = "1"
	await get_tree().physics_frame
	print("CHECK the host starts again")
	Net.restart({"difficulty": "normal", "seed": 11, "load": false})


## Everything down in the caves once: each creature, a picture, both goggles, the cart, the boat, and the Iron Digger.
func _cave_check() -> void:
	var c: Caves = world.caves
	me.global_position = c.world(c.caves[1]["spots"][0], 0.1)
	vit[me.id]["guns"].append_array(["pick", "camera"])
	vit[me.id]["ups"].merge({"night": 1, "thermal": 1}, true)
	for k: String in ["hanger", "miner", "stoneman", "bats"]:
		var f: Foe = deep.bring(k, Vector2(c.nearest_free(c.caves[1]["spots"][0] + Vector2(4, 1))))
		f.set("stir", 1.0)
		goggles.turn()
		await get_tree().create_timer(1.2).timeout
		vit[me.id]["hp"] = GD.HP
	photos.take()
	goggles.put_on(0)
	for what: String in ["cart", "boat"]:
		me.rides.start(what, 0)
		await get_tree().create_timer(1.0).timeout
		me.rides.leave()
	me.global_position = c.hall + Vector3(16, 0.1, 0)
	var b: Borer = deep.bring("borer", Caves.local(c.hall) - Vector2(9, 0))
	st["deep"]["wake"] = 1.0
	await get_tree().create_timer(4.5).timeout
	b._be(Borer.STUCK, 5.0)
	await get_tree().create_timer(0.5).timeout
	b.take_hit(99999.0, me.global_position, me.id, true)
	me.global_position = b.lever()
	do("switch", 0)
	await get_tree().create_timer(2.0).timeout
	for f: Foe in foes.values():
		if f is Deep:
			f.take_hit(99999.0, me.global_position, me.id)
	print("CHECK down in the caves: %s" % ("fine" if int(st["deep"]["boss"]) == 2 and not vit[me.id]["dead"] else "NO"))
	vit[me.id]["hp"] = GD.HP
	st["jobs"] = Missions.fresh()


# ================================================================= people
func _friend_left(id: int) -> void:
	_ready_peers.erase(id)
	_acts_done.erase(id)
	_welcomed.erase(id)


func _new_vitals() -> Dictionary:
	var v := {"hp": GD.HP, "dead": false, "down": 0.0, "bed": 0, "pack": GD.PACK_START.duplicate(), "guns": ["pistol"], "ammo": {"pistol": GD.GUNS["pistol"]["start"]}, "ups": {}, "ore": {}, "mark": Vector3.ZERO, "pal": -1, "pal_uid": 0, "held": 0}
	if int(st["start"]) > 1:
		v["pack"].merge({"wood": 30, "scrap": 12 * int(st["start"]), "medikit": 3, "box": 2, "flare": 5}, true)
	return v


func _people_changed() -> void:
	if not is_inside_tree():
		return
	var ids: Array = Net.players.keys()
	var mine := multiplayer.get_unique_id()
	for id: int in ids:
		if people_nodes.has(id):
			continue
		var n := ids.find(id)
		var p := Player.new()
		people_nodes[id] = p
		p.start(self, id, id == mine, n)
		add_child(p)
		p.global_position = world.on_ground(GD.START + Vector3(-1.8 + 1.2 * (n % 4), 0, 0.5 * (n % 2))) + Vector3(0, 0.1, 0)
		if id == mine:
			me = p
		_pids[id] = Net.player_pid(id)
		if host or not vit.has(id):
			vit[id] = _new_vitals()
		var back := false
		var had: Dictionary = {}
		if host and _gone.has(_pids[id]):                 # their Wi-Fi dropped and they're back
			had = _gone[_pids[id]]
			_gone.erase(_pids[id])
			back = true
			Net.note("%s is back: they get their things again." % Net.player_name(id))
		elif host and _loaded.has(_pids[id]):
			had = _loaded[_pids[id]]
		if not had.is_empty():
			_merge_vitals(vit[id], had["vit"])
			if typeof(had.get("at")) == TYPE_VECTOR3:
				_stand[id] = had["at"]
				p.global_position = had["at"]
		if host and id != mine:
			tell("msg", ["%s is back, with everything they had" % Net.player_name(id) if back else "%s is in the forest" % Net.player_name(id), "good"])
	for id: int in people_nodes.keys():
		if not ids.has(id):
			if host and vit.has(id) and _pids.has(id):
				_gone[_pids[id]] = {"vit": vit[id].duplicate(true), "at": (people_nodes[id] as Node3D).global_position}
			(people_nodes[id] as Node).queue_free()
			people_nodes.erase(id)
			vit.erase(id)
			_pids.erase(id)


## What you can build where you are.
func build_order() -> Array:
	return GD.CITY_ORDER if me and City.here(me.global_position) else GD.BUILD_ORDER


## Is everybody in the dead city now (and the plane with them)?
func in_city() -> bool:
	return int(st["place"]) == 1


## The plane's brought them to the other place (host): what lived here stays behind.
func arrive() -> void:
	for uid: int in foes.keys():
		remove_foe(foes[uid])
	things.clear()
	if in_city():
		if not Settings.has_arg("no-foes"):
			life.stock()
	elif not Settings.has_arg("no-foes"):
		_plant_fakes()
		_count_clockjaws()
		_stock(is_night())
	_save()


## Everybody who's up.
func people() -> Array:
	var out: Array = []
	for id: int in people_nodes:
		if vit.has(id) and not vit[id]["dead"] and not (plane and plane.flying(id)):          # (nothing down here can see or get at somebody up in the plane)
			out.append(people_nodes[id])
	return out


## The nearest open spot on the ground to this one: room to stand (r wide), no tree, not in or under a building, and a way
## to walk off. At least `least` metres away, so it isn't the same hole again. Down in the bunker: by the elevator.
func free_spot(at: Vector3, r: float, least: float, most: float) -> Vector3:
	if City.here(at):
		return life.free_spot(at)
	if Caves.here(at):
		return deep.free_spot(at)
	if Bunker.inside(at):
		return Vector3(2.6, -13.85, 4.6)
	var sh := CylinderShape3D.new()
	sh.radius = r
	sh.height = 1.5
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = sh
	q.collision_mask = 1 | 16
	var space := get_world_3d().direct_space_state
	var far := least
	while far < most:
		var n := int(8 + far * 2.0)
		for i in n:
			var p := world.on_ground(at + Vector3(far, 0, 0).rotated(Vector3.UP, TAU * i / n + far))
			if maxf(absf(p.x), absf(p.z)) > GD.EDGE - 1.0 or Vector2(p.x, p.z).length() < 4.2 or not world.trees_near(p, r + 0.75).is_empty():
				continue
			if absf(world.ground(p.x + 0.5, p.z) - p.y) > 0.45 or absf(world.ground(p.x, p.z + 0.5) - p.y) > 0.45:
				continue
			if not near_builds(p, 5.5).filter(func(id: int) -> bool: return not GD.BUILD[builds[id]["kind"]]["tree"] and Foe.flat(builds[id]["pos"], p) < (GD.BUILD[builds[id]["kind"]]["half"] as Vector2).length() + r + 0.5).is_empty():
				continue
			q.transform = Transform3D(Basis.IDENTITY, p + Vector3(0, 1.25, 0))
			if not space.intersect_shape(q, 1).is_empty() or world.caves.in_rock(p):
				continue
			var ways := 0                        # and it isn't just another corner of the same trap
			for k in 8:
				q.motion = Vector3(4.0, 0.9, 0).rotated(Vector3.UP, k * PI / 4.0)
				if space.cast_motion(q)[0] >= 1.0:
					ways += 1
			q.motion = Vector3.ZERO
			if ways >= 3:
				return p
		far += 0.7
	return world.on_ground(GD.START)          # (nothing near: back to the elevator)


func nearest_person(at: Vector3, within: float) -> Node3D:
	var best: Node3D = null
	for p: Node3D in people():
		var d := Foe.flat(at, p.global_position)
		if d < within and not Bunker.below(p.global_position):
			within = d
			best = p
	return best


## How far somebody has upgraded something (0 = not at all).
func up(id: int, k: String) -> int:
	return int(vit.get(id, {}).get("ups", {}).get(k, 0))


## How much of a thing they can carry, with the backpack they've got.
func pack_max(id: int, k: String) -> int:
	return int((GD.UP_PACK[up(id, "pack")] as Dictionary).get(k, GD.PACK[k]))


func mag_size(id: int, g: String) -> int:
	return ceili(float(GD.GUNS[g]["mag"]) * float(GD.UP_MAG[up(id, "mag")]))


func my() -> Dictionary:
	return vit.get(multiplayer.get_unique_id(), _new_vitals())


## Wood they can build with: their own, and what Bigfoot's carrying if he's near.
func wood_of(id: int) -> int:
	return int(vit[id]["pack"]["wood"]) + (maxi(0, int(vit[id]["pal"])) if _pal_near(id) else 0)


func _pal_near(id: int) -> bool:
	var f: Foe = foes.get(int(vit[id]["pal_uid"]))
	return f != null and people_nodes.has(id) and Foe.flat(f.global_position, (people_nodes[id] as Node3D).global_position) < 30.0


func _spend_wood(id: int, n: int) -> void:
	var pack: Dictionary = vit[id]["pack"]
	var mine := mini(n, int(pack["wood"]))
	pack["wood"] -= mine
	vit[id]["pal"] -= n - mine


func is_night() -> bool:
	return st["hour"] >= GD.DUSK or st["hour"] < GD.DAWN


## The man in the mask shuts when it gets dark (chosen by the designer: nobody can hide down there).
## Seconds played on this computer (it stops when the game's paused).
func now() -> float:
	return _time


func shut() -> bool:
	return st["hour"] >= GD.SHUT_FROM or st["hour"] < GD.DAWN


func bedtime() -> bool:
	return st["hour"] >= GD.BED_FROM or st["hour"] < GD.DAWN - 0.5


# ================================================================= every frame
func _process(delta: float) -> void:
	_time += delta
	if host and not st["over"]:
		_host_tick(delta)
	for uid: int in foes:
		(foes[uid] as Foe).show_me(delta)
	_show_cars(delta)
	_show_world(delta)
	_net_send(delta)
	if Settings.has_arg("probe"):
		_probe(delta)


func _physics_process(delta: float) -> void:
	# the lift runs the same on every computer; the host's place for it wins
	if host:
		st["lift"] = move_toward(float(st["lift"]), float(st["lift_to"]), delta / 7.0)
		lift = st["lift"]
	else:
		lift = move_toward(lift, float(st["lift_to"]), delta / 7.0)
		if absf(lift - float(st["lift"])) > 0.12:
			lift = lerpf(lift, st["lift"], clampf(delta * 3.0, 0.0, 1.0))
	world.bunker.set_lift(lift)
	if lift > 0.002 and lift < 0.998:
		Sfx.loop3d("lift", "lift", world.bunker.lift.global_position)
	if host and not st["over"] and not st["sleep"]:
		for uid: int in foes.keys():
			if foes.has(uid):
				(foes[uid] as Foe).think(delta)


func _show_world(delta: float) -> void:
	if me == null:
		return
	var eye := me.cam.global_position
	var under := Bunker.below(eye)
	deep.show_me(delta)
	world.myst.tick(delta, eye, st["hour"], is_night(), bool(st["myst"].get("core", false)))
	if world.city:
		var there := City.here(eye)
		world.city.visible = there
		world.murk = 1.0 if there else 0.0
		world.clean = life.fresh_air()
	world.show_time(st["hour"], under, delta)
	world.grow(eye, 1 if _time > 3.0 else 12)
	world.bunker.show_state(lift, delta, eye, me if Bunker.inside(eye) else null, shut())
	_near_t -= delta
	if _near_t <= 0.0:                       # heaps of scrap are only there when you're near them
		_near_t = 0.4
		for i in world.scrap_spots.size():
			var want := not got.has(i) and (world.scrap_spots[i] as Vector3).distance_to(eye) < 70.0
			if want and not _heaps.has(i):
				var n := Sites.scrap(i)
				add_child(n)
				n.position = world.scrap_spots[i]
				n.basis = Basis(Quaternion(Vector3.UP, world.slope(n.position.x, n.position.z))) * n.basis
				_heaps[i] = n
			elif not want and _heaps.has(i):
				(_heaps[i] as Node).queue_free()
				_heaps.erase(i)
	_ambience(delta, eye, under)


## The wind, birds by day and crickets by night, your own breath in the mask, and the music when it's close.
func _ambience(delta: float, eye: Vector3, under: bool) -> void:
	var v := my()
	if Caves.here(eye):                       # (cave_life.gd does the drips and the draught)
		pass
	elif under:
		Sfx.loop3d("hum", "hum", Vector3(0, -12, 6))
	else:
		var d := World.daylight(st["hour"])
		Sfx.loop3d("wind", "wind", eye + Vector3(0, 6, 0), -3.0)
		var hush := clampf(_fear * 2.0, 0.0, 1.0)          # (the forest goes quiet when it's near)
		if d > 0.15 and hush < 0.9:
			Sfx.loop3d("birds", "birds", eye + Vector3(3, 5, -4), linear_to_db(maxf(d * (1.0 - hush), 0.02)))
		if d < 0.7 and hush < 0.9:
			Sfx.loop3d("crickets", "crickets", eye + Vector3(-4, 1, 3), linear_to_db(maxf((1.0 - d) * (1.0 - hush), 0.02)))
		_bird_t -= delta
		if _bird_t <= 0.0:
			_bird_t = randf_range(9.0, 30.0)
			var a := randf() * TAU
			Sfx.play3d("owl" if d < 0.4 else ("crow" if randf() < 0.6 else "twig"), eye + Vector3(cos(a), 0.4, sin(a)) * randf_range(9.0, 40.0))
	if not v["dead"]:
		Sfx.loop3d("breath", "breath", eye, 2.0 if me.moving.length() > GD.WALK + 0.8 else -2.0, 1.4 if me.moving.length() > GD.WALK + 0.8 else (1.15 if _fear > 0.5 else 1.0))
	var close := 0.0
	for uid: int in foes:
		var f: Foe = foes[uid]
		var dist := f.global_position.distance_to(eye)
		if f.kind in ["clockjaw", "searchlight"]:
			close = maxf(close, clampf(1.25 - dist / (70.0 if f.mode == Clockjaw.CHASE else 42.0), 0.0, 1.0) * (1.0 if f.mode == Clockjaw.CHASE else 0.55))
		elif f is Beast:
			if f.mode in [Beast.WIND, Beast.HUNT, Beast.SPECIAL]:
				close = maxf(close, clampf(1.1 - dist / 34.0, 0.0, 0.8))
		elif f is Deep and f.after():
			close = maxf(close, clampf(1.1 - dist / 24.0, 0.0, 0.75))
		elif f is Borer and f.after():
			close = 1.0
		elif f is Swallower:
			close = maxf(close, 0.75 if f.mode == Swallower.UNDER else 1.0)
		elif f is Faker and f.mode in [Faker.WAKE, Faker.CHASE]:
			close = maxf(close, clampf(1.0 - dist / 30.0, 0.0, 0.6))
	if Bunker.inside(eye):
		close = 0.0
	_fear = move_toward(_fear, close, delta * (0.8 if close > _fear else 0.2))
	Sfx.music_intensity(_fear)


## Clockjaw's foot (or hand) comes down: called on every computer by its own model.
func giant_step(at: Vector3, heavy: float) -> void:
	Sfx.play3d("giant_step" if heavy > 0.8 else "giant_hand", at, 0.0, randf_range(0.9, 1.1))
	if me and not Bunker.below(me.global_position):
		me.shake(clampf(1.1 - me.global_position.distance_to(at) / 34.0, 0.0, 0.9) * (1.0 if heavy > 0.8 else 0.6))


# ================================================================= the vehicles
func _show_cars(delta: float) -> void:
	for id: int in st["cars"]:
		var i: Dictionary = st["cars"][id]
		if not cars.has(id):
			var c := Car.new()
			c.setup(self, id, i["kind"])
			cars[id] = c
			add_child(c)
			c.global_position = i["pos"] + Vector3(0, 0.1, 0)
			c.yaw = i["yaw"]
			c.rotation.y = c.yaw
		(cars[id] as Car).show_me(delta)
	for pid: int in people_nodes:
		var p: Player = people_nodes[pid]
		var in_car := 0
		var seat := 0
		for id: int in st["cars"]:
			var at: int = (st["cars"][id]["seats"] as Array).find(pid)
			if at >= 0:
				in_car = id
				seat = at
		if plane and plane.aboard(pid) >= 0:
			in_car = OldPlane.RIDE
			seat = plane.aboard(pid)
		p.ride(in_car, seat, delta)
	for id: int in cars:
		(cars[id] as Car).turned = 0.0


func car_of(pid: int) -> int:
	for id: int in st["cars"]:
		if pid in st["cars"][id]["seats"]:
			return id
	return 0


# ================================================================= the host's rules
func _host_tick(delta: float) -> void:
	_clock(delta)
	_noises(delta)
	_run_things(delta)
	for id: int in cars:
		var c: Car = cars[id]
		var i: Dictionary = st["cars"][id]
		for s in (i["seats"] as Array).size():              # somebody who left the game, or went down, isn't in it any more
			var who: int = i["seats"][s]
			if who != 0 and (not people_nodes.has(who) or vit[who]["dead"]):
				i["seats"][s] = 0
		if c.driver() != multiplayer.get_unique_id() and c.driver() != 0:
			i["pos"] = c.global_position
			i["yaw"] = c.yaw
	for id: int in vit:
		if vit[id]["dead"]:
			vit[id]["down"] += delta
	_closing(delta)
	if life and in_city():
		life.tick(delta)
	deep.tick(delta)
	jobs.tick(delta)
	_boss_tick(delta)
	_pals()
	for id: int in vit:                      # who's half way down the Stranger's throat
		var jaws := holder(people_nodes[id]) if people_nodes.has(id) and not vit[id]["dead"] else null
		vit[id]["held"] = jaws.uid if jaws else 0
	_check_over(delta)
	_count_t -= delta
	if _count_t <= 0.0:
		_count_t = 3.0
		if not Settings.has_arg("no-foes"):
			_count_clockjaws()


## At night the lift stays up, and anybody still down there is put out by the door (hurt or not).
func _closing(delta: float) -> void:
	if not shut():
		return
	st["lift_to"] = 0
	_shut_t -= delta
	if _shut_t > 0.0:
		return
	_shut_t = 1.5
	var n := 0
	for id: int in people_nodes:
		var p: Player = people_nodes[id]
		if p.global_position.y < -1.2 and absf(p.global_position.x) < 8.0 and p.global_position.z > -3.0 and p.global_position.z < 11.0:
			tell("thrown", [world.on_ground(GD.START + Vector3(-1.8 + 1.2 * (n % 4), 0, 0.6))], id)
			n += 1


func _clock(delta: float) -> void:
	var up := people()
	var all_in: bool = (bedtime() or st["sleep"]) and not up.is_empty() and up.all(func(p: Player) -> bool: return vit[p.id]["bed"] != 0)
	_bed_t = _bed_t + delta if all_in else 0.0
	if all_in and _bed_t > 1.0 and not st["sleep"]:
		st["sleep"] = true
		_visit = -1.0
		var hut := up.filter(func(p: Player) -> bool: return not scared(p.global_position) and builds.has(vit[p.id]["bed"]) and not above_it(vit[p.id]["bed"]))
		if not hut.is_empty() and randf() < GD.SLEEP_VISIT and not Settings.has_arg("no-foes"):
			_visit = fposmod(randf_range(23.0, 28.0), 24.0)
	elif not all_in and st["sleep"]:
		st["sleep"] = false
	var h: float = st["hour"]
	var rate := 10.0 / GD.NIGHT_LEN if is_night() else 14.0 / GD.DAY_LEN
	if st["sleep"]:
		rate = 11.0 / GD.SLEEP_SECS
	rate *= float(Settings.arg("speed", "1"))
	var now := h + rate * delta
	if st["sleep"] and _visit >= 0.0 and fposmod(_visit - h, 24.0) < rate * delta:
		_visitor()
	if h < GD.SHUT_WARN and now >= GD.SHUT_WARN:
		tell("msg", ["The man in the mask closes in %d seconds" % int((GD.SHUT_FROM - GD.SHUT_WARN) / 14.0 * GD.DAY_LEN), "warn"])
	if h < GD.DUSK and now >= GD.DUSK:
		if not Settings.has_arg("no-foes"):
			_stock(true)
		tell("msg", ["NIGHT %d. It hears better in the dark." % st["day"], "bad"])
	if h < GD.DAWN and now >= GD.DAWN:
		st["hour"] = GD.DAWN
		_morning()
		return
	st["hour"] = fposmod(now, 24.0)


## Something comes while everybody's asleep in a hut (or in a tree house it can reach into).
func _visitor() -> void:
	_visit = -1.0
	if in_city():
		return
	st["sleep"] = false
	var hut := 0
	for id: int in vit:
		if vit[id]["bed"] != 0 and builds.has(vit[id]["bed"]) and not above_it(vit[id]["bed"]):
			hut = vit[id]["bed"]
	_all_up()
	for uid: int in foes:
		var f: Foe = foes[uid]
		if f is Clockjaw and hut != 0:
			var at: Vector3 = builds[hut]["pos"]
			var a := randf() * TAU
			f.global_position = world.on_ground(at + Vector3(cos(a), 0, sin(a)) * 34.0)
			f.heard_at = at
			f.mode = Clockjaw.SEEK
			break
	tell("msg", ["YOU WAKE UP. SOMETHING IS OUTSIDE.", "bad"])


func _all_up() -> void:
	for id: int in vit:
		vit[id]["bed"] = 0


func _morning() -> void:
	var slept: bool = st["sleep"]
	st["sleep"] = false
	st["day"] += 1
	for id: int in vit:
		if vit[id]["bed"] != 0 and not vit[id]["dead"]:
			vit[id]["hp"] = GD.HP                # a good night's sleep
	_all_up()
	for i: int in got.keys():
		if randf() < GD.SCRAP_BACK and nearest_person(world.scrap_spots[i], 25.0) == null:
			got.erase(i)
	_lists_dirty = true
	if not Settings.has_arg("no-foes"):
		_plant_fakes()
		_stock(false)
		_gift()
		var before := _clockjaws()
		_count_clockjaws()
		if _clockjaws() > before:
			tell("msg", ["ANOTHER CLOCKJAW IS IN THE FOREST. That makes %d." % _clockjaws(), "bad"])
	if life:
		life.morning()
	deep.morning()
	tell("morning", [st["day"], slept])
	if not in_city() and not st["crash"].values().any(func(e: Dictionary) -> bool: return int(e["s"]) == 0) and st["crash"].values().all(func(e: Dictionary) -> bool: return int(st["day"]) - int(e["day"]) >= GD.CRASH_EVERY) and _crash():
		tell("msg", ["Somebody crashed in the night. Look for smoke and tire tracks.", "warn"])
	_save()


# ---------------------------------------------------------------- somebody has crashed
## Somebody crashes: at a place where nothing's been built, and where nobody's looking. True if there was one.
func _crash() -> bool:
	var could: Array = range(world.trucks.size()).filter(func(i: int) -> bool: return world.trucks[i]["what"] == "crash")
	var old: Array = st["crash"].keys()
	old.sort_custom(func(a: int, b: int) -> bool: return int(st["crash"][a]["day"]) < int(st["crash"][b]["day"]))
	for i: int in could.filter(func(k: int) -> bool: return not st["crash"].has(k)) + old.filter(func(k: int) -> bool: return int(st["crash"][k]["s"]) == 2):
		var ok := true
		for at: Vector3 in [world.trucks[i]["pos"], world.trucks[i]["driver"]]:
			ok = ok and near_builds(at, 9.0).is_empty() and nearest_person(at, 38.0) == null and st["cars"].values().all(func(c: Dictionary) -> bool: return Foe.flat(c["pos"], at) > 5.0)
			for id: int in builds:               # (a post of a zip line)
				ok = ok and not (builds[id]["kind"] == "zip" and builds[id]["to"][2] == "" and Foe.flat(builds[id]["to"][3], at) < 5.0)
		if ok:
			st["crash"].erase(i)
			st["crash"][i] = {"s": 0, "day": st["day"]}
			return true
	return false


## The driver's reached the elevator.
func driver_home(i: int) -> void:
	if st["crash"].has(i) and int(st["crash"][i]["s"]) == 1:
		st["crash"][i]["s"] = 2
		tell("msg", ["The driver you helped got to the elevator. Safe!", "good"])


## Is there a truck here (or its driver)? For building: nothing goes on top of them.
func truck_at(at: Vector3, r: float) -> bool:
	for i in world.trucks.size():
		var e: Dictionary = world.trucks[i]
		if e["what"] == "crash" and not st["crash"].has(i):
			continue
		if Foe.flat(e["pos"], at) < r + 2.7 or (e["what"] == "crash" and int(st["crash"][i]["s"]) == 0 and Foe.flat(e["driver"], at) < r + 1.2):
			return true
	return false


# ---------------------------------------------------------------- creatures
func _clockjaws() -> int:
	return foes.values().filter(func(f: Foe) -> bool: return f.kind == "clockjaw").size()


func _count_clockjaws() -> void:
	if in_city():
		return
	while _clockjaws() < GD.clockjaws(st["day"]):
		var at := Vector3.ZERO
		for i in 40:
			at = Vector3(randf_range(-GD.EDGE, GD.EDGE), 0, randf_range(-GD.EDGE, GD.EDGE)) * 0.92
			if at.length() > 70.0 and nearest_person(at, 105.0) == null:
				break
		spawn_foe("clockjaw", world.on_ground(at))


## Fake trees stand near things worth walking to.
func _plant_fakes() -> void:
	if in_city():
		return
	var have := foes.values().filter(func(f: Foe) -> bool: return f.kind == "faker" and f.mode != Faker.DOWN).size()
	var tries := 0
	while have < GD.FAKERS and tries < 500:
		tries += 1
		var s: Vector3 = world.scrap_spots[randi() % world.forest_scrap]
		var a := randf() * TAU
		var at := s + Vector3(cos(a), 0, sin(a)) * randf_range(2.0, 6.0)
		if Vector2(at.x, at.z).length() < 38.0 or world.road_gap(Vector2(at.x, at.z)) < 4.0 or world.strip_gap(Vector2(at.x, at.z)) < 3.0 or not world.trees_near(at, 2.2).is_empty() or nearest_person(at, 40.0) != null or world.caves.at_mouth(at, 2.0):
			continue
		if foes.values().any(func(f: Foe) -> bool: return Foe.flat(f.global_position, at) < 40.0) or not near_builds(at, 9.0).is_empty():
			continue
		spawn_foe("faker", world.on_ground(at))
		have += 1


func spawn_foe(kind: String, at: Vector3) -> Foe:          # (tests use this too)
	var uid := _next_uid
	_next_uid += 1
	return _make_foe(uid, kind, at, false)


func _make_foe(uid: int, kind: String, at: Vector3, puppet: bool) -> Foe:
	var f: Foe
	match kind:
		"clockjaw": f = Clockjaw.new()
		"searchlight": f = Searchlight.new()
		"faker": f = Faker.new()
		"swallower": f = Swallower.new()
		"pal": f = Pal.new()
		"zombie": f = Zombie.new()
		"giant": f = Giant.new()
		"borer": f = Borer.new()
		"hanger", "miner", "stoneman", "bats", "lurker": f = Deep.new()
		_: f = Beast.new()
	foes[uid] = f
	if f is Beast:
		(f as Beast).start(self, uid, kind, at, puppet)
	elif f is Deep:
		(f as Deep).start(self, uid, at, puppet, kind)
	else:
		f.start(self, uid, at, puppet)
	add_child(f)
	if "model" in f and f.model != null and f.model.has_signal("stepped") and k_leaves(kind):
		f.model.stepped.connect(prints.foe_step.bind(f))
	return f


## Does this kind leave footprints? (Your friend Bigfoot doesn't: he'd be all over the place.)
func k_leaves(kind: String) -> bool:
	return not kind in ["pal", "zombie", "giant"] and not GD.BEASTS.get(kind, {}).get("cave", false)


func remove_foe(f: Foe) -> void:
	foes.erase(f.uid)
	Sfx.stop_loop("hunt%d" % f.uid)
	f.queue_free()


## Which creatures are about: chosen again every morning and every evening. More kinds as the days go by.
func _stock(night: bool) -> void:
	if in_city():
		return
	var gone: Array = []
	for uid: int in foes:
		var f: Foe = foes[uid]
		if f is Beast and bool(GD.BEASTS[f.kind]["night"]) != night:
			(f as Beast).leaving = true
			if not night and st["met"].has(f.kind) and not f.kind in gone:          # you've lasted the night with it about
				gone.append(f.kind)
				tell("book", ["escape", f.kind])
		elif f.kind == "searchlight" and not night:
			f.set("goal", clockjaw_goal(f, true))
	if not night:
		for uid: int in foes.keys():
			if foes[uid].kind == "searchlight":
				remove_foe(foes[uid])
	if not night and boss_day():             # (they can feel it coming: none of them stay)
		return
	var day: int = st["day"]
	var could: Array = GD.BEASTS.keys().filter(func(k: String) -> bool: return bool(GD.BEASTS[k]["night"]) == night and int(GD.BEASTS[k]["from"]) <= day and not (k == "bigfoot" and vit.values().any(func(v: Dictionary) -> bool: return int(v["pal"]) >= 0)))
	could.shuffle()
	could.sort_custom(func(a: String, b: String) -> bool: return int(not st["met"].has(a)) > int(not st["met"].has(b)))          # ones you haven't met come first
	for k: String in could.slice(0, GD.kinds_out(day, night)):
		var have := foes.values().filter(func(f: Foe) -> bool: return f.kind == k and not (f is Beast and (f as Beast).leaving)).size()
		var n := GD.how_many(k, day) - have
		if n > 0:
			_bring(k, n)


func _bring(k: String, n: int) -> void:
	var up := people().filter(func(p: Player) -> bool: return not Bunker.below(p.global_position))
	var by: Vector3 = (up.pick_random() as Node3D).global_position if not up.is_empty() else Vector3.ZERO
	for tries in 200:
		var a := randf() * TAU
		var at := by + Vector3(cos(a), 0, sin(a)) * randf_range(42.0, 90.0)
		if k == "worm":                          # across the track, a good way off
			var road: Array = world.roads.pick_random()
			var q: Vector2 = (road[0] as Vector2).lerp(road[1], randf())
			at = Vector3(q.x, 0, q.y)
			if at.length() < 55.0 or nearest_person(at, 45.0) != null or maxf(absf(at.x), absf(at.z)) > GD.EDGE - 30.0:
				continue
			var way := ((road[1] as Vector2) - (road[0] as Vector2)).normalized() * (1.0 if randf() < 0.5 else -1.0)
			var w := spawn_foe(k, world.on_ground(at))
			w.yaw = atan2(-way.x, -way.y)
			return
		if maxf(absf(at.x), absf(at.z)) > GD.EDGE - 8.0 or at.length() < 26.0 or nearest_person(at, 36.0) != null or scared(at) or world.caves.at_mouth(at, 3.0):
			continue
		if k in ["grey", "bigfoot", "bonehowl", "copycat", "watcher", "stranger"] and not world.trees_near(at, 1.8).is_empty():
			continue
		for i in n:
			var f := spawn_foe(k, world.on_ground(at + Vector3(1.6 * (i % 2) + 0.2, 0, 1.6 * (i / 2))) + Vector3(0, 0.1, 0))
			if k == "grey" and i == 0:
				(f as Beast).saucer = true
			elif k == "bigfoot":
				(f as Beast).angry = st["angry"]
		return


## The first time anybody meets a kind of creature, everybody hears about it.
func met(kind: String) -> void:
	if not st["met"].has(kind):
		st["met"][kind] = st["day"]
		tell("new", [kind])


## Is anybody looking at this spot? (With their eyes: near enough, in front of them, nothing in the way, and at night in
## the light of their flashlight.)
func watched(at: Vector3) -> bool:
	for p: Player in people():
		var eye := p.global_position + Vector3(0, 1.6, 0)
		var to := at - eye
		if to.length() > 70.0 or to.normalized().dot(p.aim_dir()) < 0.68:
			continue
		if is_night() and to.length() > 14.0 and not (p.torch_on() and to.normalized().dot(p.aim_dir()) > 0.87 and to.length() < float(GD.UP_TORCH[up(p.id, "torch")][0])):
			continue
		var r := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eye, at, 1))
		if r.is_empty() or (r["position"] as Vector3).distance_to(at) < 0.8:
			return true
	return false


## Can Long Legs get at them? On the ground, and up in a tree house (but not a really high one), but not in a hut.
func leg_reach(p: Player) -> bool:
	if Bunker.below(p.global_position):
		return false
	if scared(p.global_position):
		return false
	var s := shelter_at(p.global_position)
	return s == 0 or ((GD.is_treehouse(builds[s]["kind"]) or builds[s]["kind"] == "bridge") and p.global_position.y - world.ground(p.global_position.x, p.global_position.z) < GD.TREE_LEGS)


## The Copycat calls, in the voice of somebody who's playing (but not the one it's after).
func cry(f: Foe, to: Player, what: int) -> void:
	var names := people_nodes.keys().filter(func(id: int) -> bool: return id != to.id)
	var who := Net.player_name(names.pick_random()) if not names.is_empty() else "Somebody"
	tell("cry", [f.global_position + Vector3(0, 1.5, 0), who, what])


## The Stag runs a tree down.
func knock_down(id: int, dir: Vector3) -> void:
	if world.cut.has(id):
		return
	tell("fell", [id, dir])
	if randf() < 0.4:
		drop_bag(world.tree_pos[id] + Vector3(0.9, 0, 0), {"wood": 3})
	_lists_dirty = true


func beast_down(f: Foe, by: int) -> void:
	tell("book", ["beat", f.kind])
	st["beaten"] += 1
	if f.kind == "bigfoot":
		st["angry"] = true
	elif f.kind == "grey" and (f as Beast).saucer:          # the next one along gets the saucer
		for uid: int in foes:
			if foes[uid].kind == "grey" and foes[uid] != f and foes[uid].mode != Beast.DOWN:
				(foes[uid] as Beast).saucer = true
				break
	drop_bag(f.global_position + Vector3(0.7, 0, 0.4), {"scrap": int(GD.BEASTS[f.kind]["pay"]) + randi_range(0, 2)})
	tell("got", ["You beat %s!" % GD.names_of({f.kind: 1}) if f.kind != "bigfoot" else "You beat Bigfoot. He only wanted to be left alone..."], by)


## The Stranger that's busy swallowing them (or null).
func holder(p: Player) -> Node3D:
	for uid: int in foes:
		var f: Foe = foes[uid]
		if f.kind == "stranger" and f.mode == Beast.SPECIAL and (f as Beast).prey == p:
			return f
	return null


## Clockjaw (or the Searchlight) was after somebody and gave up: everybody near it who's still standing got away.
func got_away(f: Foe) -> void:
	for p: Player in people():
		if Foe.flat(p.global_position, f.global_position) < 90.0:
			tell("book", ["escape", f.kind], p.id)


## Somebody left wood by the hut in the night. Big footprints lead away from it.
func _gift() -> void:
	if st["angry"] or int(st["day"]) < 3 or not st["met"].has("bigfoot") or randf() > 0.6:
		return
	var homes := builds.keys().filter(func(id: int) -> bool: return GD.BUILD[builds[id]["kind"]]["safe"])
	if not homes.is_empty():
		var b: Dictionary = builds[homes.pick_random()]
		drop_bag(Builds.world(b, Vector3(1.2, 0, 3.9)), {"wood": GD.GIFT})
		tell("book", ["gift", "bigfoot"])
		tell("msg", ["Somebody left wood by your %s. There are HUGE footprints." % str(GD.BUILD[b["kind"]]["name"]).to_lower(), "good"])


func faker_down(f: Foe, by: int) -> void:
	st["fakes"] += 1
	tell("book", ["beat", "faker"])
	drop_bag(f.global_position + Vector3(0.8, 0, 0.8), {"wood": 6, "scrap": randi_range(3, 6)})
	tell("got", ["You chopped down a fake tree!"], by)


## Where a wandering Clockjaw goes next. The longer it's been away from everybody, the likelier it comes your way
## (GD.CLOCKJAW "bored"): close by, not straight at you, and never two of them at once. away: off, and leave them be.
func clockjaw_goal(f: Foe, away := false) -> Vector3:
	var here := f.global_position
	var a := randf() * TAU
	var out := here + Vector3(cos(a), 0, sin(a)) * randf_range(35.0, 80.0)
	var up := people().filter(func(p: Player) -> bool: return not Bunker.below(p.global_position) and not scared(p.global_position))
	away = away or boss() != null
	if away:
		var p := nearest_person(here, 90.0)
		if p:
			var d := ((here - p.global_position) * Vector3(1, 0, 1)).normalized().rotated(Vector3.UP, randf_range(-0.8, 0.8))
			out = here + d * randf_range(45.0, 70.0)
	elif not up.is_empty() and randf() < (float(f.get("lonely")) if f is Clockjaw else 45.0) / float(GD.CLOCKJAW["bored"]) * (1.4 if is_night() else 1.0):
		var who: Player = up.pick_random()
		var busy := foes.values().any(func(o: Foe) -> bool: return o != f and o.kind == "clockjaw" and Foe.flat(o.global_position, who.global_position) < 55.0)
		if not busy:
			out = who.global_position + Vector3(cos(a), 0, sin(a)) * (randf_range(6.0, 24.0) if is_night() else randf_range(10.0, 34.0))
	out.x = clampf(out.x, -GD.EDGE + 12, GD.EDGE - 12)
	out.z = clampf(out.z, -GD.EDGE + 12, GD.EDGE - 12)
	if Vector2(out.x, out.z).length() < 18.0:
		out += Vector3(26, 0, 0)
	var bad := scare_from(out)
	if bad != Vector3.INF:
		out = bad + ((here - bad) * Vector3(1, 0, 1)).normalized() * (GD.SCARED + 8.0)
	return world.on_ground(out)


# ---------------------------------------------------------------- the boss
func boss() -> Swallower:
	for uid: int in foes:
		if foes[uid] is Swallower:
			return foes[uid]
	return null


## The Swallower's still to be beaten, and its day has come.
func boss_day() -> bool:
	return int(st["day"]) >= int(st["boss"]["due"])


## It comes in the morning of day 10, goes away at dusk, and comes back every day until it's beaten. Then in 10 days' time.
func _boss_tick(_delta: float) -> void:
	if in_city():
		return
	if not boss_day() or is_night() or Settings.has_arg("no-foes"):
		return
	var b: Dictionary = st["boss"]
	if b["told"] != st["day"]:
		b["told"] = st["day"]
		tell("msg", ["THE GROUND IS SHAKING. IT'S COMING.", "bad"])
		tell("sound2", ["quake", 4.0])
	for id: int in vit:                      # nobody has to face it without a harpoon
		if not "harpoon" in vit[id]["guns"]:
			vit[id]["guns"].append("harpoon")
			tell("newgun", ["harpoon"], id)
			tell("msg", ["The man in the mask threw you a harpoon gun: \"You'll need this.\"", "good"], id)
	var f := boss()
	var h: float = st["hour"]
	if f == null and b["came"] != st["day"] and h >= float(GD.SWALLOWER["from"]) and h < float(GD.SWALLOWER["until"]) - 1.0 and not st["sleep"]:
		b["came"] = st["day"]
		bring_boss()
	elif f and h >= float(GD.SWALLOWER["until"]) and f.mode == Swallower.UNDER:
		remove_foe(f)
		tell("msg", ["The Swallower's gone back down. It'll be back tomorrow.", "warn"])


func bring_boss() -> Swallower:
	var up := people().filter(func(p: Player) -> bool: return not Bunker.below(p.global_position))
	var by: Vector3 = (up.pick_random() as Node3D).global_position if not up.is_empty() else GD.START
	var a := randf() * TAU
	var at := by + Vector3(cos(a), 0, sin(a)) * 70.0
	at.x = clampf(at.x, -GD.EDGE + 10, GD.EDGE - 10)
	at.z = clampf(at.z, -GD.EDGE + 10, GD.EDGE - 10)
	var f: Swallower = spawn_foe("swallower", world.on_ground(at))
	f.hp = f.max_hp * float(st["boss"]["hp"])
	f.stage = clampi(int((1.0 - float(st["boss"]["hp"])) * 3.0 + 0.01), 0, 2)
	f.angry = 1.0 + 0.15 * int(st["boss"]["won"])
	for uid: int in foes.keys():             # everything else runs, even Clockjaw
		var o: Foe = foes[uid]
		if o is Beast:
			(o as Beast).leaving = true
		elif o is Clockjaw:
			(o as Clockjaw)._leave()
	tell("boss", [])
	return f


func boss_down(f: Foe) -> void:
	var b: Dictionary = st["boss"]
	b["won"] += 1
	b["hp"] = 1.0
	b["due"] = int(st["day"]) + int(GD.SWALLOWER["day"])
	st["heads"] += 1
	st["beaten"] += 1
	for i in 3:
		var at := f.global_position + Vector3(cos(i * 2.1), 0, sin(i * 2.1)) * 5.5
		drop_bag(at, {"scrap": int(GD.SWALLOWER["scrap"]) / 3} if i > 0 else {"scrap": int(GD.SWALLOWER["scrap"]) / 3, "medikit": 2, "flare": 4})
	tell("book", ["beat", "swallower"])
	tell("boss_won", [])


# ---------------------------------------------------------------- its head on a hut
## Where the nearest of its heads is, if this spot is close enough to one for creatures to be scared of it (else INF).
func scare_from(at: Vector3) -> Vector3:
	for id: int in builds:
		if builds[id].get("head", false) and Foe.flat(builds[id]["pos"], at) < GD.SCARED:
			return builds[id]["pos"]
	return Vector3.INF


func scared(at: Vector3) -> bool:
	return scare_from(at) != Vector3.INF


# ---------------------------------------------------------------- Bigfoot, your friend
## Everybody who's earned him has him by them (he comes back by himself after a break).
func _pals() -> void:
	if in_city():                             # (Bigfoot waits at the airstrip: he won't fly)
		return
	for id: int in vit:
		if int(vit[id]["pal"]) >= 0 and people_nodes.has(id) and not foes.has(int(vit[id]["pal_uid"])) and not Bunker.below((people_nodes[id] as Node3D).global_position):
			var at: Vector3 = (people_nodes[id] as Node3D).global_position
			var best := at + Vector3(6, 0, 0)
			for i in 40:
				var a := randf() * TAU
				var q := at + Vector3(cos(a), 0, sin(a)) * randf_range(12.0, 17.0)
				if world.trees_near(q, 1.8).is_empty() and Vector2(q.x, q.z).length() > 7.0 and not watched(q + Vector3(0, 1.5, 0)) and not world.caves.at_mouth(q, 1.0):
					best = q
					break
			var f: Pal = spawn_foe("pal", world.on_ground(best) + Vector3(0, 0.1, 0))
			f.owner_id = id
			vit[id]["pal_uid"] = f.uid
	for uid: int in foes.keys():
		if foes[uid] is Pal and (not vit.has(foes[uid].owner_id) or int(vit[foes[uid].owner_id]["pal_uid"]) != uid):
			remove_foe(foes[uid])


# ---------------------------------------------------------------- noise
## Somebody (or something) made a noise: every creature near enough hears it.
func noise(what: String, at: Vector3, who := 0) -> void:
	if not host or st["sleep"] or Bunker.inside(at) or scared(at) or (boss() != null and not Caves.here(at)):          # (when The Swallower's about, everything else hides)
		return
	if Caves.here(at) and what in ["mine", "gun", "boom", "box", "horn", "harpoon"]:          # (some of it comes out of the cave's mouth)
		var door: Dictionary = world.caves.caves[maxi(0, world.caves.cave_at(at))]
		for uid: int in foes:
			if foes[uid] is Clockjaw and Foe.flat(foes[uid].global_position, door["door"]) < float(GD.NOISE[what]) * GD.LEAK * float(diff["hear"]):
				(foes[uid] as Foe).hear(door["door"], what, who)
	if what in ["walk", "run", "land"] and jobs.has("feather"):          # (feather boots: the prize from the tiny door)
		return
	if what in ["walk", "land"] and shelter_at(at) != 0:          # (soft feet on a wooden floor)
		return
	var r: float = float(GD.NOISE[what]) * float(diff["hear"]) * (1.15 if is_night() else 1.0)
	if what in ["run", "land"]:
		r *= float(GD.UP_RUN[up(who, "boots")])
	elif what == "walk":
		r *= float(GD.UP_WALK[up(who, "boots")])
	elif what == "gun" and up(who, "silencer") > 0:
		r *= GD.UP_QUIET
	for uid: int in foes.keys():
		if foes.has(uid) and Foe.flat((foes[uid] as Foe).global_position, at) < r:
			(foes[uid] as Foe).hear(at, what, who)


## Feet and engines, a few times a second.
func _noises(delta: float) -> void:
	_noise_t -= delta
	if _noise_t > 0.0:
		return
	_noise_t = 0.3
	for id: int in people_nodes:
		var p: Player = people_nodes[id]
		if vit[id]["dead"] or p.riding != 0:
			continue
		var n := p.feet()
		if n != "":
			noise(n, p.global_position, id)
		if p.zipping():
			noise("zip", p.global_position, id)
		if p.ride_kind() == "cart" and p.moving.length() > 3.0:
			noise("cart", p.global_position, id)
	for id: int in cars:
		var c: Car = cars[id]
		if c.driver() != 0:
			noise("car" if absf(c.speed) > 2.0 else "walk", c.global_position, c.driver())


# ---------------------------------------------------------------- getting hurt
## Can Clockjaw or a fake tree get at them?
func reachable(p: Player) -> bool:
	var at := p.global_position
	return not Bunker.below(at) and shelter_at(at) == 0 and at.y - world.ground(at.x, at.z) < 7.0 and not p.clinging() and not scared(at)


## Up in a tree house (or on a bridge) that's so low that Clockjaw can put his hand in?
func low(id: int) -> bool:
	if not builds.has(id):
		return false
	var b: Dictionary = builds[id]
	if b["kind"] == "bridge":
		return low(house_on(b["tree"])) or low(house_on(b["to"][0]))
	return GD.is_treehouse(b["kind"]) and Builds.high(b) < GD.TREE_SAFE


## A tree house that's too high for him.
func above_it(id: int) -> bool:
	return GD.is_treehouse(builds[id]["kind"]) and not low(id)


## The building this point is safely inside (0 = none).
func shelter_at(at: Vector3) -> int:
	for id: int in builds:
		if (GD.BUILD[builds[id]["kind"]]["safe"] or builds[id]["kind"] == "bridge") and Builds.inside(builds[id], at):
			return id
	return 0


func hurt_person(p: Player, dmg: float, from: Vector3, by: String) -> void:
	var v: Dictionary = vit[p.id]
	if v["dead"] or st["over"]:
		return
	var kind := Book.kind_of(by, GD.BEASTS)
	if kind != "":
		if not _hits.has(p.id):
			_hits[p.id] = {}
		_hits[p.id][kind] = _time
	dmg *= float(GD.UP_VEST[up(p.id, "vest")])
	v["hp"] -= dmg
	v["bed"] = 0
	tell("hurt", [dmg, from], p.id)
	if p.riding != 0 and cars.has(p.riding):
		tell("slow", [p.riding, 0.2], (cars[p.riding] as Car).driver())
	sound("hurt", p.global_position + Vector3(0, 1.5, 0))
	if v["hp"] <= 0.0:
		v["hp"] = 0.0
		v["dead"] = true
		v["down"] = 0.0
		tell("rope", [p.id, null])
		tell("book", ["down", Book.kind_of(by, GD.BEASTS)], p.id)
		var group := _who_did_it(p, kind)
		if kind != "":
			_scene_end = _time + float(Death.LONG.get(kind, 4.0)) + Death.CARD
			tell("killed", [kind, group, p.global_position, from], p.id)
		tell("msg", ["%s was got by %s!" % [Net.player_name(p.id), by if kind == "" else GD.names_of(group)], "bad"])


## Everything that's had a go at them in the last few seconds, the one that finished it first: kind -> how many.
func _who_did_it(p: Player, last: String) -> Dictionary:
	var out := {}
	if last == "":
		return out
	var kinds: Array = [last]
	for k: String in _hits.get(p.id, {}):
		if k != last and _time - float(_hits[p.id][k]) < 9.0:
			kinds.append(k)
	for k: String in kinds:
		var many := foes.values().filter(func(f: Foe) -> bool: return f.kind == k and Foe.flat(f.global_position, p.global_position) < 14.0 and (k in ["crawler", "grey", "faker"] or f is Clockjaw) and not (f is Faker and f.mode in [Faker.ROOTED, Faker.DOWN])).size()
		out[k] = maxi(1, many)
	_hits.erase(p.id)
	return out


## Everybody down, and nobody who can help themselves: that's the end.
func _check_over(delta: float) -> void:
	if vit.is_empty() or not vit.values().all(func(v: Dictionary) -> bool: return v["dead"]):
		_over_t = 0.0
		return
	_over_t += delta
	var alone: bool = vit.size() == 1 and vit.values()[0]["pack"]["medikit"] > 0          # (on your own: a chance to use it)
	if _over_t > (25.0 if alone else 4.0) and _time > _scene_end + (18.0 if alone else 0.0):
		var who: int = life.who_comes() if life else -1
		if who >= 0:
			_over_t = 0.0
			life.carry(who)
			return
		st["over"] = true
		Profile.clear_save()
		tell("over", [st["day"], st["trees"], st["fakes"] + st["beaten"]])


# ---------------------------------------------------------------- buildings
func near_builds(at: Vector3, r: float) -> Array:
	return builds.keys().filter(func(id: int) -> bool: return Foe.flat(builds[id]["pos"], at) < r)


func nearest_hut(at: Vector3) -> int:
	var best := 0
	var r := 14.0
	for id: int in builds:
		if builds[id]["kind"] in ["hut", "house"] and Foe.flat(builds[id]["pos"], at) < r:
			r = Foe.flat(builds[id]["pos"], at)
			best = id
	return best


## What's on this tree already: {"ladder": id, "treehouse": id} (or "bigtree")
func on_tree(tree: int) -> Dictionary:
	var out := {}
	for id: int in builds:
		if builds[id]["tree"] == tree and tree >= 0:
			out[builds[id]["kind"]] = id
	return out


## The tree house on this tree (0 = none).
func house_on(tree: int) -> int:
	var on := on_tree(tree)
	return int(on.get("treehouse", on.get("bigtree", 0)))


## Which way the ladder (and the hole in the floor for it) is on this tree, if there's one or the other already.
func tree_yaw(tree: int, else_: float) -> float:
	var on := on_tree(tree)
	for k: String in ["ladder", "treehouse", "bigtree"]:
		if on.has(k):
			return builds[on[k]]["yaw"]
	return else_


## The sides of these tree houses that have a bridge or a zip line already: {a: [...], c: [...]}, and "joined": the kinds
## of thing that go from one to the other.
func _sides_used(a: int, c: int) -> Dictionary:
	var used := {a: [], c: [], "joined": []}
	for id: int in builds:
		var b: Dictionary = builds[id]
		if b["kind"] in ["bridge", "zip"]:
			var ends := [house_on(b["tree"]), house_on(b["to"][0])]
			if a in ends and c in ends and a != c:
				used["joined"].append(b["kind"])
			for i in 2:
				if ends[i] != 0 and used.has(ends[i]):
					used[ends[i]].append(b["to"][1 + i])
	return used


## A bridge from one tree house to another: {why, sides, line}. why: why not ("" = it can).
func plan_bridge(a: int, c: int) -> Dictionary:
	if not builds.has(a) or not builds.has(c) or a == c:
		return {"why": "Look at another tree house"}
	var used := _sides_used(a, c)
	if "bridge" in used["joined"]:
		return {"why": "There's a bridge there already"}
	var out := Builds.across(builds[a], builds[c], used[a], used[c])
	out["why"] = ""
	if not out.has("line"):
		out["why"] = "There's no side free that faces it"
		return out
	var line: PackedVector3Array = out["line"]
	var p := line[1]
	var q := line[line.size() - 2]
	if p.distance_to(q) > GD.BRIDGE_MAX:
		out["why"] = "That's too far: %d metres. The longest bridge is %d." % [int(p.distance_to(q)), int(GD.BRIDGE_MAX)]
	elif absf(p.y - q.y) > Vector2(p.x - q.x, p.z - q.z).length() * 0.62:
		out["why"] = "Too steep: one's much higher than the other. Try a zip line."
	else:
		var mid := (p + q) * 0.5
		for id: int in world.trees_near(mid, p.distance_to(q) * 0.5 + 1.5):
			if id == int(builds[a]["tree"]) or id == int(builds[c]["tree"]):
				continue
			var t := Vector2(world.tree_pos[id].x, world.tree_pos[id].z)
			if Geometry2D.get_closest_point_to_segment(t, Vector2(p.x, p.z), Vector2(q.x, q.z)).distance_to(t) < world.trunk(id) + 0.75:
				out["why"] = "There's a tree in the way (chop it down)"
				out["tree"] = id
				break
	return out


## A zip line from tree house a to tree house c, or (c = 0) down to this spot on the ground: {why, sides, wire, ends, clear}.
## clear: the trees that come down to make room for it.
func plan_zip(a: int, c: int, end: Vector3) -> Dictionary:
	if not builds.has(a) or (c != 0 and not builds.has(c)) or a == c:
		return {"why": "Look at another tree house, or at the ground"}
	if c == 0:
		end = world.on_ground(end)
	var used := _sides_used(a, c)
	if "zip" in used["joined"]:
		return {"why": "There's a zip line there already"}
	var out := Builds.zip_way(builds[a], builds[c] if c != 0 else {}, end, used[a], used[c] if c != 0 else [])
	out["why"] = ""
	if not out.has("wire"):
		out["why"] = "There's no side free that faces it"
		return out
	var wire: PackedVector3Array = out["wire"]
	var p := wire[0]
	var q := wire[wire.size() - 1]
	var far := Foe.flat(p, q)
	if p.distance_to(q) > GD.ZIP["max"]:
		out["why"] = "That's too far: %d metres. The longest zip line is %d." % [int(p.distance_to(q)), int(GD.ZIP["max"])]
	elif far < GD.ZIP["min"]:
		out["why"] = "That's too close. Aim further away."
	elif absf(p.y - q.y) > far:
		out["why"] = "Too steep. Aim further away."
	elif c == 0:
		out["why"] = _no_post(end)
	if out["why"] != "":
		return out
	var clear := {}
	var long := Builds.wire_long(wire)
	var s := 0.0
	while s <= long:
		var at := Builds.along(wire, s)
		s += 1.1
		if at.y - world.ground(at.x, at.z) < 2.1:
			out["why"] = "The ground's in the way. Start higher up, or aim nearer."
			return out
		if Vector2(at.x, at.z).length() < 6.0:
			out["why"] = "The elevator's in the way"
			return out
		if Airfield.on_runway(world.strip, Vector2(at.x, at.z), -2.0):
			out["why"] = "Not over the runway: the plane needs it"
			return out
		for o: Dictionary in world.places:
			var tall: float = {"mast": 99.0, "cabin": 6.5}.get(o["kind"], 4.0)
			if at.y - world.ground(at.x, at.z) < tall and Vector2(at.x, at.z).distance_to(o["pos"]) < float(o["r"]):
				out["why"] = "The %s is in the way" % str(o["name"]).to_lower()
				return out
		for id: int in builds:
			var b: Dictionary = builds[id]
			if id == a or id == c or not GD.BUILD[b["kind"]]["safe"]:
				continue
			var up: float = at.y - b["pos"].y - Builds.high(b) if GD.is_treehouse(b["kind"]) else at.y - b["pos"].y
			var wide: float = float(GD.BUILD[b["kind"]]["room"]) + 0.6 if GD.is_treehouse(b["kind"]) else (GD.BUILD[b["kind"]]["half"] as Vector2).length() + 0.5
			if Foe.flat(at, b["pos"]) < wide and up > -0.5 and up < 5.6:
				out["why"] = "There's a %s in the way" % str(GD.BUILD[b["kind"]]["name"]).to_lower()
				return out
		for id: int in world.trees_near(at, 1.6):
			var up: float = at.y - 2.0 - world.tree_pos[id].y          # (as low as your feet: it's thickest there)
			var thick: float = world.trunk_at(id, up)
			if thick <= 0.0 or Foe.flat(at, world.tree_pos[id]) > thick + 0.5 or id == int(builds[a]["tree"]) or (c != 0 and id == int(builds[c]["tree"])):
				continue
			if not on_tree(id).is_empty():
				out["why"] = "There's something built on a tree in the way"
				return out
			clear[id] = true
	out["clear"] = clear.keys()
	if clear.size() > int(GD.ZIP["trees"]):
		out["why"] = "%d trees in the way: too many. Aim somewhere else." % clear.size()
	return out


## Why the post of a zip line can't stand here ("" = it can).
func _no_post(at: Vector3) -> String:
	if maxf(absf(at.x), absf(at.z)) > GD.EDGE - 3.0:
		return "That's the edge of the map"
	if Vector2(at.x, at.z).length() < 13.0:
		return "Too close to the elevator"
	if Airfield.on_runway(world.strip, Vector2(at.x, at.z), 0.5):
		return "Not on the runway: the plane needs it"
	if world.caves.at_mouth(at, 0.6):
		return "Not in front of a cave"
	for id: int in near_builds(at, 9.0):
		if not GD.BUILD[builds[id]["kind"]]["tree"] and Foe.flat(builds[id]["pos"], at) < (GD.BUILD[builds[id]["kind"]]["half"] as Vector2).length() + 2.2:
			return "Too close to the %s" % str(GD.BUILD[builds[id]["kind"]]["name"]).to_lower()
	for id: int in builds:
		if builds[id]["kind"] == "zip" and builds[id]["to"][2] == "" and Foe.flat(builds[id]["to"][3], at) < 2.5:
			return "Too close to another zip line"
	if truck_at(at, 0.8):
		return "Something's parked there"
	for id: int in world.trees_near(at, 2.0):
		if not on_tree(id).is_empty() or Foe.flat(world.tree_pos[id], at) < world.trunk(id) + 0.5:
			return "There's a tree there"
	for c: int in st["cars"]:
		if Foe.flat(st["cars"][c]["pos"], at) < 3.0:
			return "Something's parked there"
	for p: Dictionary in world.places:
		if Vector2(at.x, at.z).distance_to(p["pos"]) < float(p["r"]) + 0.8:
			return "Not on top of that"
	return ""


## Would a building this big (room: half its width), from this height to that, have a zip line going through it?
func _wire_through(at: Vector3, room: float, from: float, to: float) -> bool:
	for id: int in builds:
		var w: PackedVector3Array = builds[id].get("wire", PackedVector3Array())
		for i in w.size() - 1:
			var q := Geometry2D.get_closest_point_to_segment(Vector2(at.x, at.z), Vector2(w[i].x, w[i].z), Vector2(w[i + 1].x, w[i + 1].z))
			if q.distance_to(Vector2(at.x, at.z)) < room and maxf(w[i].y, w[i + 1].y) > from and minf(w[i].y, w[i + 1].y) - 2.0 < to:
				return true
	return false


## Why this can't go here ("" = it can). The same check runs for the green ghost and on the host. high: of a tree house.
func cant_build(kind: String, at: Vector3, yaw: float, tree: int, high := GD.TREE_FLOOR) -> String:
	var b: Dictionary = GD.BUILD[kind]
	if Caves.here(at):
		return "You can't build down in a cave"
	if not b["tree"] and world.caves.at_mouth(at, (b["half"] as Vector2).length() + 1.0):
		return "Not in front of a cave"
	if b["tree"]:
		if tree < 0 or tree >= world.tree_pos.size() or world.cut.has(tree):
			return "Look at a tree"
		if not world.holds(tree):
			return "That tree's too weak. Pick a bigger one."
		var has := on_tree(tree)
		if has.has(kind) or (GD.is_treehouse(kind) and house_on(tree) != 0):
			return "There's one on this tree already"
		if not GD.is_treehouse(kind):
			return ""
		var foot := world.tree_pos[tree]
		if high > world.highest(tree) + 0.01:
			return "This tree only goes up to %.1f m" % world.highest(tree)
		var room: float = b["room"]
		for id: int in builds:
			var e: Dictionary = builds[id]
			if GD.is_treehouse(e["kind"]) and Foe.flat(e["pos"], foot) < room + float(GD.BUILD[e["kind"]]["room"]) + 0.4 and absf(e["pos"].y + Builds.high(e) - foot.y - high) < 4.0:
				return "Too close to the other tree house"
		if kind == "bigtree":
			for id: int in world.trees_near(foot, room * 1.5 + 0.5):
				var l := (world.tree_pos[id] - foot).rotated(Vector3.UP, -yaw)
				if id != tree and maxf(absf(l.x), absf(l.z)) < room + 0.45 and world.trunk_at(id, high + foot.y - world.tree_pos[id].y) > 0.0:
					return "There's a tree in the way (chop it down)"
		if _wire_through(foot, room + 0.5, foot.y + high, foot.y + high + 3.4):
			return "There's a zip line in the way"
		return ""
	if City.here(at):
		return Roofs.cant(self, kind, at, yaw)
	if Vector2(at.x, at.z).length() < 13.0:
		return "Too close to the elevator"
	var h: Vector2 = b["half"]
	if Airfield.on_runway(world.strip, Vector2(at.x, at.z), h.length()):
		return "Not on the runway: the plane needs it"
	for id: int in people_nodes:             # (it would go up round them, or on top of them)
		var l := ((people_nodes[id] as Node3D).global_position - at).rotated(Vector3.UP, -yaw)
		if absf(l.x) < h.x + 0.6 and absf(l.z) < h.y + 0.6 and absf(l.y) < 6.0:
			return "%s in the way" % ("You're" if id == multiplayer.get_unique_id() else Net.player_name(id) + " is")
	var lo := INF
	var hi := -INF
	for x: float in [-1.0, 0.0, 1.0]:
		for z: float in [-1.0, 0.0, 1.0]:
			var q := at + Vector3(x * h.x, 0, z * h.y).rotated(Vector3.UP, yaw)
			var g := world.ground(q.x, q.z)
			lo = minf(lo, g)
			hi = maxf(hi, g)
	if hi - lo > float(b["flat"]):
		return "The ground's too steep"
	for id: int in world.trees_near(at, h.length() + 1.2):
		var l := (world.tree_pos[id] - at).rotated(Vector3.UP, -yaw)
		if absf(l.x) < h.x + 0.45 and l.z > -h.y - 0.45 and l.z < h.y + 1.6:
			return "There's a tree in the way (chop it down)"
	for id: int in near_builds(at, 9.0):
		if not GD.BUILD[builds[id]["kind"]]["tree"] and Foe.flat(builds[id]["pos"], at) < h.length() + (GD.BUILD[builds[id]["kind"]]["half"] as Vector2).length() + 0.4:
			return "Too close to another one"
	for c: int in st["cars"]:
		if Foe.flat(st["cars"][c]["pos"], at) < h.length() + 1.2:
			return "Something's parked there"
	if truck_at(at, h.length()):
		return "Not on top of that"
	if _wire_through(at, h.length() + 0.6, at.y - 9.0, hi + 4.2):
		return "There's a zip line in the way"
	for p: Dictionary in world.places:
		if p["kind"] != "camp" and Vector2(at.x, at.z).distance_to(p["pos"]) < h.length() + float(p["r"]) * 0.6:
			return "Not on top of that"
	return ""


## The height a hut stands at: the highest ground under it.
func hut_height(kind: String, at: Vector3, yaw: float) -> float:
	if City.here(at):
		return Roofs.top(self, at)
	var h: Vector2 = GD.BUILD[kind]["half"]
	var hi := -INF
	for x: float in [-1.0, 0.0, 1.0]:
		for z: float in [-1.0, 0.0, 1.0]:
			var q := at + Vector3(x * h.x, 0, z * h.y).rotated(Vector3.UP, yaw)
			hi = maxf(hi, world.ground(q.x, q.z))
	return hi


func add_build(kind: String, at: Vector3, yaw: float, tree: int, store := {}, to: Array = [], high := GD.TREE_FLOOR) -> int:
	var id := _next_uid
	_next_uid += 1
	builds[id] = {"id": id, "kind": kind, "pos": at, "yaw": yaw, "tree": tree, "store": {"wood": 0, "scrap": 0, "medikit": 0, "box": 0, "flare": 0, "battery": 0, "fuel": 0}, "node": null, "to": to, "high": high}
	builds[id]["store"].merge(store, true)
	_lists_dirty = true
	_show_lists()
	return id


## Clockjaw's foot is over this hut: everybody hears it coming.
func warn_hut(id: int) -> void:
	if builds.has(id):
		tell("msg", ["IT'S GOING TO STEP ON THE HUT!", "bad"])


## Down comes the foot. It takes half the health of anybody inside.
func crush(id: int) -> void:
	if not builds.has(id):
		return
	var b: Dictionary = builds[id]
	for p: Player in people():
		if Builds.inside(b, p.global_position):
			hurt_person(p, GD.HP * float(GD.CLOCKJAW["crush"]) / float(GD.UP_VEST[up(p.id, "vest")]), b["pos"], "Clockjaw")          # (half is half, vest or not)
	var left := {}
	for k: String in b["store"]:
		if b["store"][k] > 0:
			left[k] = b["store"][k]
	if not left.is_empty():
		drop_bag(b["pos"] + Vector3(0, 0.1, 0), left)
	tell("crushed", [b["pos"], b["kind"]])
	if b["node"]:
		b["node"].queue_free()
	builds.erase(id)
	for v: Dictionary in vit.values():
		if v["bed"] == id:
			v["bed"] = 0
	_lists_dirty = true


func drop_bag(at: Vector3, has: Dictionary) -> void:
	var id := _next_uid
	_next_uid += 1
	bags[id] = {"id": id, "pos": world.on_ground(at), "has": has, "node": null}
	_lists_dirty = true


static func list_items(d: Dictionary) -> String:
	var out: PackedStringArray = []
	for k: String in d:
		if int(d[k]) > 0:
			out.append("%d %s%s" % [d[k], GD.ITEM_NAMES.get(k, k), ("es" if k == "box" else "s") if k in ["medikit", "flare", "box", "fuel"] and int(d[k]) > 1 else ""])
	return "nothing" if out.is_empty() else ", ".join(out)


## Put as much of this in their pack as fits; what's left stays in `has`.
func _give(id: int, has: Dictionary) -> void:
	var pack: Dictionary = vit[id]["pack"]
	var took := {}
	for k: String in has.keys():
		var n := mini(int(has[k]), pack_max(id, k) - int(pack[k]))
		if n > 0:
			pack[k] += n
			has[k] -= n
			took[k] = n
	if took.is_empty():
		tell("no", ["Your pack's full"], id)
	else:
		tell("got", ["+" + list_items(took)], id)


# ================================================================= people doing things
## Ask to do something. kind: what; arg: which. The host decides.
func do(kind: String, arg: Variant = null) -> void:
	if host:
		_act(multiplayer.get_unique_id(), kind, arg)
	else:
		_act_seq += 1
		_acts.append([_act_seq, kind, arg])
		_act_at[_act_seq] = Time.get_ticks_msec()
		if _acts.size() > 40:
			_acts.pop_front()
		_send_acts()


## A friend's button presses go to the host numbered, again and again (10 times a second) until the host says it has
## them. Nothing waits for a lost message to be noticed and sent again: on bad Wi-Fi that could take seconds.
func _send_acts() -> void:
	if not _acts.is_empty():
		_c_acts.rpc_id(1, int(Net.cfg.get("run", 0)), _acts.slice(0, 10))


@rpc("any_peer", "call_remote", "unreliable", 6)
func _c_acts(run: int, list: Array) -> void:
	if not is_inside_tree() or not host or run != int(Net.cfg.get("run", 0)) or list.size() > 10:
		return
	var id := multiplayer.get_remote_sender_id()
	if not vit.has(id):
		return
	var done: int = _acts_done.get(id, 0)
	for e: Variant in list:
		if typeof(e) != TYPE_ARRAY or e.size() != 3 or typeof(e[0]) != TYPE_INT or typeof(e[1]) != TYPE_STRING:
			return
		if e[0] > done and e[0] <= done + 64 and (e[1] as String).length() < 24:        # each one once, in order
			done = e[0]
			_acts_done[id] = done
			_act(id, e[1], e[2])
			_send_t = minf(_send_t, 0.0)         # tell everybody what it did now, not at the next round
	_s_acts.rpc_id(id, done)


@rpc("authority", "call_remote", "unreliable", 6)
func _s_acts(done: int) -> void:
	if is_inside_tree():
		while not _acts.is_empty() and _acts[0][0] <= done:
			var took := (Time.get_ticks_msec() - int(_act_at.get(_acts[0][0], Time.get_ticks_msec()))) / 1000.0
			if took > 1.0 and _acts[0][1] != "busy":
				Net.note("A button press (%s) took %.1f s to reach the host." % [_acts[0][1], took])
			_act_at.erase(_acts[0][0])
			_acts.pop_front()


func _near(p: Player, at: Vector3, r := 4.6) -> bool:
	return p.global_position.distance_to(at) < r


func _act(id: int, kind: String, arg: Variant) -> void:
	if not vit.has(id) or not people_nodes.has(id) or st["over"]:
		return
	var v: Dictionary = vit[id]
	var p: Player = people_nodes[id]
	var pack: Dictionary = v["pack"]
	if kind == "selfrevive":
		if v["dead"] and vit.size() == 1 and pack["medikit"] > 0:
			pack["medikit"] -= 1
			_raise(id)
		return
	if v["dead"]:
		return
	if kind != "getup" and v["bed"] != 0 and kind != "ping":
		return
	match kind:
		"shot": _shot(id, p, arg)
		"axe":
			if typeof(arg) == TYPE_INT and foes.get(arg) is Swallower:
				if _ready_to(id, GD.AXE["every"]):
					(foes[arg] as Swallower).chop(p, id)
			elif typeof(arg) == TYPE_INT and foes.has(arg) and _near(p, foes[arg].global_position, 5.5) and _ready_to(id, GD.AXE["every"]):
				(foes[arg] as Foe).take_hit(float(GD.AXE["dmg"]) * float(GD.UP_AXE_DMG[up(id, "axe")]) * (2.0 if up(id, "gold") > 0 else 1.0), p.global_position, id)
				noise("chop", p.global_position, id)
		"chop": _chop(id, p, arg)
		"pick":                                    # the pickaxe, on something that's alive
			if typeof(arg) == TYPE_INT and foes.has(arg) and "pick" in v["guns"] and _near(p, foes[arg].global_position, 6.5) and _ready_to(id, GD.PICK["every"]):
				if foes[arg].has_method("struck"):
					foes[arg].call("struck", GD.PICK["dmg"], p.global_position + Vector3(0, 1.4, 0), id)
				else:
					(foes[arg] as Foe).take_hit(GD.PICK["dmg"], p.global_position, id)
				noise("chop", p.global_position, id)
		"mine", "cave", "locker", "cage", "switch", "sellore", "bumped": deep.act(id, v, p, kind, arg)
		"job", "clock", "core", "knock", "photo", "wind": jobs.act(id, p, kind, arg)
		"reload":
			if typeof(arg) == TYPE_ARRAY and arg.size() == 2 and typeof(arg[0]) == TYPE_STRING and v["ammo"].has(arg[0]) and typeof(arg[1]) == TYPE_INT:
				v["ammo"][arg[0]] = maxi(0, v["ammo"][arg[0]] - clampi(arg[1], 0, 100))
		"land": noise("land", p.global_position, id)
		"scrap":
			if typeof(arg) == TYPE_INT and arg >= 0 and arg < world.scrap_spots.size() and not got.has(arg) and _near(p, world.scrap_spots[arg]):
				if pack["scrap"] >= pack_max(id, "scrap"):
					tell("no", ["Your pack's full"], id)
					return
				got[arg] = true
				_lists_dirty = true
				var has := {"scrap": randi_range(2, 4)}
				if randf() < 0.09 and pack["medikit"] < pack_max(id, "medikit"):
					has["medikit"] = 1
				_give(id, has)
				sound("rummage", world.scrap_spots[arg], -4.0)
		"bag":
			if typeof(arg) == TYPE_INT and bags.has(arg) and _near(p, bags[arg]["pos"]):
				_give(id, bags[arg]["has"])
				if int(bags[arg]["has"].values().reduce(func(a: int, c: int) -> int: return a + c, 0)) <= 0:
					if bags[arg]["node"]:
						bags[arg]["node"].queue_free()
					bags.erase(arg)
				_lists_dirty = true
		"lift":
			# the big red button on it sends it to the other end; the ones at the top and the bottom call it
			if typeof(arg) != TYPE_INT and float(st["lift"]) > 0.03 and float(st["lift"]) < 0.97:          # (pressing it again on the way doesn't turn it round)
				return
			var to := 1 - int(st["lift_to"]) if typeof(arg) != TYPE_INT else clampi(arg, 0, 1)
			if to == 1 and shut():
				tell("no", ["He's closed. He opens at %02d:00." % int(GD.DAWN)], id)
				return
			if to != int(st["lift_to"]) or absf(float(st["lift"]) - to) > 0.01:
				st["lift_to"] = to
				tell("lift", [])
				noise("lift", Vector3.ZERO, id)
		"buy": _buy(id, v, p, arg)
		"build": _build(id, v, p, arg)
		"bridge":                                  # arg = [the tree of the house you're in, the other one's]
			if typeof(arg) != TYPE_ARRAY or arg.size() != 2 or typeof(arg[0]) != TYPE_INT or typeof(arg[1]) != TYPE_INT:
				return
			var a := house_on(arg[0])
			var c := house_on(arg[1])
			var cost: int = GD.BUILD["bridge"]["cost"]
			if a == 0 or not _near(p, Builds.place(builds[a], Vector3.ZERO), 5.5):
				return
			if wood_of(id) < cost:
				tell("no", ["You need %d wood. Chop some trees with the axe." % cost], id)
				return
			var plan := plan_bridge(a, c)
			if plan["why"] != "":
				tell("no", [plan["why"]], id)
				return
			var line: PackedVector3Array = plan["line"]
			_spend_wood(id, cost)
			add_build("bridge", (line[0] + line[line.size() - 1]) * 0.5, 0.0, arg[0], {}, [arg[1], plan["sides"][0], plan["sides"][1]])
			tell("built", [line[0], "bridge"])
			noise("hammer", line[0], id)
		"zip": _build_zip(id, p, arg)
		"rbridge", "rzip":                         # from roof to roof, in the city. arg = [from, to]
			if typeof(arg) != TYPE_ARRAY or arg.size() != 2 or typeof(arg[0]) != TYPE_VECTOR3 or typeof(arg[1]) != TYPE_VECTOR3 or not life or not City.here(arg[0]) or not City.here(arg[1]) or p.global_position.distance_to(arg[0]) > 40.0:
				return
			if wood_of(id) < GD.build_cost(kind):
				tell("no", ["You need %d wood. Break up old furniture (E)." % GD.build_cost(kind)], id)
				return
			var plan_ := Roofs.check_bridge(self, arg[0], arg[1]) if kind == "rbridge" else Roofs.check_zip(self, arg[0], arg[1])
			if plan_["why"] != "":
				tell("no", [plan_["why"]], id)
				return
			_spend_wood(id, GD.build_cost(kind))
			add_build(kind, (arg[0] + arg[1]) * 0.5, 0.0, -1, {}, [arg[0], arg[1]])
			tell("built", [arg[0], kind])
			noise("hammer", arg[0], id)
		"upgrade": _upgrade(id, v, p, arg)
		"mark":
			if typeof(arg) == TYPE_VECTOR3 and (arg as Vector3).is_finite():
				v["mark"] = arg
		"throw": _throw(id, v, p, arg)
		"chest":
			if typeof(arg) != TYPE_ARRAY or arg.size() != 3 or not builds.has(arg[0]) or not GD.PACK.has(arg[1]) or typeof(arg[2]) != TYPE_INT or shelter_at(p.global_position) != arg[0]:
				return
			var store: Dictionary = builds[arg[0]]["store"]
			var n: int = arg[2]
			if n > 0:
				n = mini(n, mini(pack[arg[1]], GD.chest_max(builds[arg[0]]["kind"]) - int(store[arg[1]])))
			else:
				n = -mini(-n, mini(int(store[arg[1]]), pack_max(id, arg[1]) - int(pack[arg[1]])))
			pack[arg[1]] -= n
			store[arg[1]] += n
			_lists_dirty = true
		"bed":
			if typeof(arg) != TYPE_INT or not builds.has(arg) or shelter_at(p.global_position) != arg:
				return
			if not bedtime():
				tell("no", ["You can sleep when it gets dark (from %02d:00)" % int(GD.BED_FROM)], id)
			else:
				v["bed"] = arg
				var others := people().filter(func(q: Player) -> bool: return vit[q.id]["bed"] == 0).size()
				tell("got", ["Good night..." if others == 0 else "In bed. Waiting for %d more to lie down." % others], id)
		"getup": v["bed"] = 0
		"trophy":
			if typeof(arg) == TYPE_INT and int(st["heads"]) > 0 and builds.has(arg) and builds[arg]["kind"] in ["hut", "house"] and not builds[arg].get("head", false) and _near(p, builds[arg]["pos"], 9.0):
				st["heads"] -= 1
				builds[arg]["head"] = true
				_lists_dirty = true
				tell("hung", [builds[arg]["pos"]])
		"load":                                    # what's in an old truck, or on a motorbike
			if typeof(arg) == TYPE_INT and arg >= 0 and arg < world.trucks.size() and world.trucks[arg]["what"] == "load" and not arg in st["loads"] and _near(p, world.trucks[arg]["pos"], 5.5):
				st["loads"].append(arg)
				var has := {"scrap": int(world.trucks[arg]["scrap"])}
				_give(id, has)
				if has["scrap"] > 0:
					drop_bag(p.global_position, has)
				sound("rummage", world.trucks[arg]["pos"], 0.0)
		"driver":                                  # a medikit for somebody who's crashed
			if typeof(arg) == TYPE_INT and st["crash"].has(arg) and int(st["crash"][arg]["s"]) == 0 and _near(p, world.trucks[arg]["driver"], 4.6):
				if pack["medikit"] <= 0:
					tell("no", ["You need a medikit to help them"], id)
					return
				pack["medikit"] -= 1
				st["crash"][arg]["s"] = 1
				st["helped"] += 1
				tell("tried", ["help"], id)
				var has := {"scrap": GD.THANKS} if randf() < 0.5 else {"medikit": 1}
				tell("helped", [arg, Net.player_name(id), "15 scrap" if has.has("scrap") else "a medikit"])
				_give(id, has)
				if has.values().any(func(n: int) -> bool: return n > 0):
					drop_bag(p.global_position, has)
		"friend":                                  # (they know all 13 secrets: Bigfoot's theirs for good)
			if int(v["pal"]) < 0:
				v["pal"] = 0
				tell("msg", ["Somebody big has come out of the trees. BIGFOOT IS %s'S FRIEND NOW!" % Net.player_name(id).to_upper(), "good"])
		"pal":
			if foes.get(v["pal_uid"]) is Pal and _near(p, foes[v["pal_uid"]].global_position, 6.0):
				var room := pack_max(id, "wood") - int(pack["wood"])
				if int(v["pal"]) > 0 and room > 0:
					var n := mini(room, v["pal"])
					v["pal"] -= n
					pack["wood"] += n
					tell("got", ["+%d wood from Bigfoot" % n], id)
				elif int(pack["wood"]) > 0 and int(v["pal"]) < int(GD.PAL["wood"]):
					var n := mini(pack["wood"], int(GD.PAL["wood"]) - int(v["pal"]))
					v["pal"] += n
					pack["wood"] -= n
					tell("got", ["Bigfoot's carrying %d wood" % v["pal"]], id)
				(foes[v["pal_uid"]] as Pal).pat()
		"fetch":
			if foes.get(v["pal_uid"]) is Pal:
				var why := (foes[v["pal_uid"]] as Pal).fetch(p)
				tell("got" if why == "" else "no", ["Off he goes! He's smelt some scrap." if why == "" else why], id)
		"treasure":
			if up(id, "gold") == 0 and _near(p, world.hidden, 6.0):
				v["ups"]["gold"] = 1
				var has: Dictionary = GD.TREASURE.duplicate()
				_give(id, has)
				if has.values().any(func(n: int) -> bool: return n > 0):
					drop_bag(world.hidden + Vector3(0, 0, 1.9), has)
				tell("treasure", [Net.player_name(id)])
				tell("goldaxe", [], id)
		"patch", "engine", "battery", "board", "out", "engines", "skip":          # the old plane (plane.gd)
			if plane:
				plane.act(id, v, p, kind, arg)
		"can", "junk", "arm", "trade", "barrel", "fuse", "boom", "rescue", "doctor":          # in the dead city (city_life.gd)
			if life and City.here(p.global_position):
				life.act(id, v, p, kind, arg)
		"heal":
			if pack["medikit"] <= 0:
				tell("no", ["You haven't got a medikit"], id)
			elif v["hp"] >= GD.HP - 1.0:
				tell("no", ["You're fine"], id)
			else:
				pack["medikit"] -= 1
				v["hp"] = minf(GD.HP, v["hp"] + GD.MEDIKIT_HEAL)
				sound("heal", p.global_position + Vector3.UP)
				tell("got", ["Patched up"], id)
		"revive":
			if typeof(arg) == TYPE_INT and vit.has(arg) and vit[arg]["dead"] and _near(p, people_nodes[arg].global_position):
				if pack["medikit"] > 0:
					pack["medikit"] -= 1
					_raise(arg)
				else:
					tell("no", ["You need a medikit to revive them"], id)
		"ride":
			if typeof(arg) == TYPE_INT and st["cars"].has(arg) and p.riding == 0 and p.global_position.distance_to(st["cars"][arg]["pos"]) < 6.0:
				var at: int = (st["cars"][arg]["seats"] as Array).find(0)
				if at < 0:
					tell("no", ["No seats left"], id)
				else:
					st["cars"][arg]["seats"][at] = id
					if at == 0 and is_night():
						st["cars"][arg]["lights"] = true
		"seat":
			var c := car_of(id)
			if c != 0 and typeof(arg) == TYPE_INT and arg >= 0 and arg < (st["cars"][c]["seats"] as Array).size() and st["cars"][c]["seats"][arg] == 0:
				var seats: Array = st["cars"][c]["seats"]
				seats[seats.find(id)] = 0
				seats[arg] = id
		"leave":
			var c := car_of(id)
			if c != 0:
				if absf((cars[c] as Car).speed) > 9.0:
					tell("no", ["Slow down first!"], id)
				else:
					var seats: Array = st["cars"][c]["seats"]
					seats[seats.find(id)] = 0
		"carlights":
			var c := car_of(id)
			if c != 0:
				st["cars"][c]["lights"] = not st["cars"][c]["lights"]
		"horn":
			if car_of(id) != 0:
				sound("horn", p.global_position + Vector3.UP, 0.0, 1.35)
				noise("horn", p.global_position, id)
		"bump":
			if typeof(arg) == TYPE_ARRAY and arg.size() == 2 and st["cars"].has(arg[0]):
				sound("crash", st["cars"][arg[0]]["pos"], -4.0)
				noise("chop", st["cars"][arg[0]]["pos"], id)
				if float(arg[1]) > 13.0:
					hurt_person(p, (float(arg[1]) - 12.0) * 2.2, st["cars"][arg[0]]["pos"], "a tree")
		"rope":
			if "harpoon" in v["guns"] and (arg == null or (typeof(arg) == TYPE_VECTOR3 and (arg as Vector3).is_finite() and p.global_position.distance_to(arg) < float(GD.UP_ROPE[up(id, "rope")][0]) + 8.0)):
				for peer: int in _ready_peers:
					if peer != id:
						_ev.rpc_id(peer, "rope", [id, arg])
				if id != multiplayer.get_unique_id():
					_ev("rope", [id, arg])
				if arg != null:
					noise("harpoon", p.global_position, id)
		"ping":
			if typeof(arg) == TYPE_VECTOR3 and (arg as Vector3).is_finite():
				tell("ping", [id, arg])


## Nobody swings (or fires) faster than they can.
func _ready_to(id: int, every: float) -> bool:
	var ok: float = _budget.get(id, 0.0)
	if _time < ok - 0.35:
		return false
	_budget[id] = maxf(ok, _time) + every
	return true


func _raise(id: int, say := "%s is back up!") -> void:
	vit[id]["dead"] = false
	vit[id]["hp"] = GD.REVIVE_HP
	vit[id]["down"] = 0.0
	sound("heal", people_nodes[id].global_position + Vector3.UP)
	if say != "":
		tell("msg", [say % Net.player_name(id), "good"])


func _chop(id: int, p: Player, arg: Variant) -> void:
	if typeof(arg) != TYPE_INT or arg < 0 or arg >= world.tree_pos.size() or world.cut.has(arg) or Foe.flat(p.global_position, world.tree_pos[arg]) > 4.5 or not _ready_to(id, GD.AXE["every"]):
		return
	if world.myst.holds(arg) != "":
		tell("no", [world.myst.holds(arg)], id)
		return
	if not on_tree(arg).is_empty():
		tell("no", ["Something's built on that tree"], id)
		return
	var c: Array = _chops.get(arg, [0, 0.0])
	if _time - float(c[1]) > 40.0:
		c = [0, 0.0]
	c = [int(c[0]) + 1, _time]
	_chops[arg] = c
	noise("chop", world.tree_pos[arg], id)
	for peer: int in people_nodes:                  # (the one chopping has heard it already)
		if peer != id:
			tell("snd", ["chop", world.tree_pos[arg] + Vector3.UP, 0.0, 1.0], peer)
	if c[0] < (1 if up(id, "gold") > 0 else int(GD.UP_AXE_HITS[up(id, "axe")])):
		return
	_chops.erase(arg)
	var dir := (world.tree_pos[arg] - p.global_position) * Vector3(1, 0, 1)
	tell("fell", [arg, dir.normalized() if dir.length() > 0.1 else Vector3.RIGHT])
	st["trees"] += 1
	noise("fall", world.tree_pos[arg], id)
	var has := {"wood": GD.WOOD_PER_TREE + (1 if world.tree_size[arg] > 1.1 else 0)}
	_give(id, has)
	if has["wood"] > 0 and int(vit[id]["pal"]) >= 0 and _pal_near(id):          # Bigfoot takes what doesn't fit
		var n := mini(has["wood"], int(GD.PAL["wood"]) - int(vit[id]["pal"]))
		vit[id]["pal"] += n
		has["wood"] -= n
	if has["wood"] > 0:
		drop_bag(world.tree_pos[arg] + Vector3(0.9, 0, 0), has)
	_lists_dirty = true


func _buy(id: int, v: Dictionary, p: Player, arg: Variant) -> void:
	if typeof(arg) != TYPE_INT or arg < 0 or arg >= GD.SHOP.size() or not _near(p, Bunker.SHOP, 6.0):
		return
	if shut():
		return
	sell(id, v, GD.SHOP[arg])


## Sell them this (from GD.SHOP, or a survivor in the city), if they can pay for it and carry it.
func sell(id: int, v: Dictionary, e: Array) -> void:
	var pack: Dictionary = v["pack"]
	if pack["scrap"] < int(e[2]):
		tell("no", ["You need %d scrap. You've got %d." % [e[2], pack["scrap"]]], id)
		return
	if e[0] == "ammo":
		for g: String in v["guns"]:
			if GD.GUNS.has(g):
				v["ammo"][g] = int(v["ammo"].get(g, 0)) + int(GD.GUNS[g]["box"])
	elif GD.PACK.has(e[0]):
		if pack[e[0]] >= pack_max(id, e[0]):
			tell("no", ["You can't carry any more"], id)
			return
		pack[e[0]] = mini(pack_max(id, e[0]), pack[e[0]] + int(e[1]))
	elif e[0] in ["night", "thermal"]:
		if up(id, e[0]) > 0:
			tell("no", ["You've already got them"], id)
			return
		v["ups"][e[0]] = 1
		tell("goggles", [e[0]], id)
	elif e[0] == "minemap":
		if st["deep"]["map"]:
			tell("no", ["You've already got it. Press M."], id)
			return
		st["deep"]["map"] = true
		tell("msg", ["The old mine is on the map now (M). It's a long way.", "good"])
	else:
		if e[0] in v["guns"]:
			tell("no", ["You've already got one"], id)
			return
		v["guns"].append(e[0])
		if GD.GUNS.has(e[0]):
			v["ammo"][e[0]] = GD.GUNS[e[0]]["start"]
		tell("newgun", [e[0]], id)
	pack["scrap"] -= int(e[2])
	tell("sound2", ["ui_buy", 0.0], id)
	tell("tried", ["shop"], id)


func _upgrade(id: int, v: Dictionary, p: Player, arg: Variant) -> void:
	if typeof(arg) != TYPE_STRING or not GD.UPGRADES.has(arg) or shut() or not _near(p, Bunker.SHOP, 6.0):
		return
	var d: Dictionary = GD.UPGRADES[arg]
	var lv := up(id, arg)
	if lv >= (d["prices"] as Array).size() or (d.has("needs") and not d["needs"] in v["guns"]):
		return
	var cost: int = d["prices"][lv]
	if v["pack"]["scrap"] < cost:
		tell("no", ["You need %d scrap. You've got %d." % [cost, v["pack"]["scrap"]]], id)
		return
	v["pack"]["scrap"] -= cost
	v["ups"][arg] = lv + 1
	tell("got", ["%s: level %d" % [d["name"], lv + 1]], id)
	tell("sound2", ["levelup", 0.0], id)
	tell("tried", ["upgrade"], id)


## Somebody throws a noise box or a flare. arg = [what, from, direction]. It flies in a curve; the host works out where to.
func _throw(id: int, v: Dictionary, p: Player, arg: Variant) -> void:
	if typeof(arg) != TYPE_ARRAY or arg.size() != 3 or not arg[0] in ["box", "flare"] or typeof(arg[1]) != TYPE_VECTOR3 or typeof(arg[2]) != TYPE_VECTOR3:
		return
	var from: Vector3 = arg[1]
	var dir: Vector3 = arg[2]
	if not from.is_finite() or not dir.is_finite() or from.distance_to(p.global_position) > 5.0 or not _ready_to(id, 0.5):
		return
	if v["pack"][arg[0]] <= 0:
		tell("no", ["You haven't got a %s" % GD.ITEM_NAMES[arg[0]]], id)
		return
	v["pack"][arg[0]] -= 1
	if arg[0] == "box":
		tell("tried", ["box"], id)
	var vel := dir.normalized() * 14.0 + Vector3(0, 3.0, 0)
	var at := from
	var t := 0.0
	while t < 5.0:
		t += 0.05
		var next := from + vel * t + Vector3(0, -6.0 * t * t, 0)
		var r := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at, next, 1))
		if not r.is_empty():
			at = r["position"]
			break
		at = next
	var down := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at - dir.normalized() * 0.35 + Vector3(0, 0.3, 0), at - dir.normalized() * 0.35 + Vector3(0, -30.0, 0), 1))
	if not down.is_empty():                  # (it hit a tree: it drops)
		at = down["position"]
	tell("thrown_it", [arg[0], from, dir, t])
	get_tree().create_timer(t, false).timeout.connect(_landed.bind(arg[0], at, id))


func _landed(what: String, at: Vector3, id: int) -> void:
	if not is_inside_tree() or st["over"]:
		return
	things.append({"what": what, "pos": at, "left": GD.BOX_TIME if what == "box" else GD.FLARE_TIME, "who": id, "beat": 0.0})
	tell("lies", [what, at])


## Noise boxes making a noise, flares burning down.
func _run_things(delta: float) -> void:
	for i in range(things.size() - 1, -1, -1):
		var e: Dictionary = things[i]
		e["left"] -= delta
		e["beat"] -= delta
		if e["what"] == "box" and e["beat"] <= 0.0:
			e["beat"] = 0.8
			noise("box", e["pos"], e["who"])
		if e["left"] <= 0.0:
			things.remove_at(i)


## Is this spot in the light of a flare (or a lantern in a hut)?
func flare_lit(at: Vector3) -> bool:
	for e: Dictionary in things:
		if e["what"] == "flare" and (e["pos"] as Vector3).distance_to(at) < GD.FLARE_LIGHT:
			return true
	return false


func _build(id: int, v: Dictionary, p: Player, arg: Variant) -> void:
	if typeof(arg) != TYPE_ARRAY or arg.size() != 5 or not GD.BUILD.has(arg[0]) or typeof(arg[1]) != TYPE_VECTOR3 or typeof(arg[2]) != TYPE_FLOAT or typeof(arg[3]) != TYPE_INT or typeof(arg[4]) != TYPE_FLOAT:
		return
	if arg[0] in ["bridge", "zip", "rbridge", "rzip"]:          # (those have their own)
		return
	var kind: String = arg[0]
	var at: Vector3 = arg[1]
	var yaw: float = arg[2]
	var tree: int = arg[3]
	if not at.is_finite() or not is_finite(yaw) or not is_finite(arg[4]):
		return
	var high := clampf(snappedf(arg[4], 0.1), GD.TREE_LOW, GD.TREE_HIGH)
	var cost := GD.build_cost(kind, high)
	if wood_of(id) < cost:
		tell("no", ["You need %d wood. Chop some trees with the axe." % cost], id)
		return
	if GD.BUILD[kind]["tree"]:
		yaw = tree_yaw(tree, yaw)          # the hole in the floor is where the ladder is
	var why := cant_build(kind, at, yaw, tree, high)
	if why == "" and GD.is_treehouse(kind) and not on_tree(tree).has("ladder") and p.hooked_tree() != tree:
		why = "Put a ladder on that tree first (or hang from it with the harpoon)"
	if why != "":
		tell("no", [why], id)
		return
	if GD.BUILD[kind]["tree"]:
		if Foe.flat(p.global_position, world.tree_pos[tree]) > 8.0:
			return
		at = world.tree_pos[tree]
	else:
		if Foe.flat(p.global_position, at) > 11.0:
			return
		at.y = hut_height(kind, at, yaw)
	_spend_wood(id, cost)
	add_build(kind, at, yaw, tree, {}, [], high)
	tell("built", [at, kind])
	noise("hammer", at, id)


## A zip line. arg = [the tree of the house you're in, the other one's (-1: down to the ground), where on the ground]
func _build_zip(id: int, p: Player, arg: Variant) -> void:
	if typeof(arg) != TYPE_ARRAY or arg.size() != 3 or typeof(arg[0]) != TYPE_INT or typeof(arg[1]) != TYPE_INT or typeof(arg[2]) != TYPE_VECTOR3 or not (arg[2] as Vector3).is_finite():
		return
	var a := house_on(arg[0])
	var c := house_on(arg[1]) if arg[1] >= 0 else 0
	var cost := GD.build_cost("zip")
	if a == 0 or (arg[1] >= 0 and c == 0) or not _near(p, Builds.place(builds[a], Vector3.ZERO), 5.5):
		return
	if wood_of(id) < cost:
		tell("no", ["You need %d wood. Chop some trees with the axe." % cost], id)
		return
	var plan := plan_zip(a, c, arg[2])
	if plan["why"] != "":
		tell("no", [plan["why"]], id)
		return
	var wire: PackedVector3Array = plan["wire"]
	var way := ((wire[wire.size() - 1] - wire[0]) * Vector3(1, 0, 1)).normalized()
	for t: int in plan["clear"]:             # down come the trees in the way, off to the side
		var off := (world.tree_pos[t] - wire[0]).dot(way.cross(Vector3.UP))
		tell("fell", [t, way.cross(Vector3.UP) * (1.0 if off >= 0.0 else -1.0)])
		noise("fall", world.tree_pos[t], id)
	_spend_wood(id, cost)
	add_build("zip", (wire[0] + wire[wire.size() - 1]) * 0.5, 0.0, arg[0], {}, [arg[1], plan["sides"][0], plan["sides"][1], world.on_ground(arg[2]) if c == 0 else Vector3.ZERO])
	tell("built", [wire[0], "zip"])
	noise("hammer", wire[0], id)


## Somebody fired. arg = [gun, from, direction, [[uid, head], ...]] (one entry per bullet or pellet that hit)
func _shot(id: int, p: Player, arg: Variant) -> void:
	if typeof(arg) != TYPE_ARRAY or arg.size() != 4 or typeof(arg[0]) != TYPE_STRING or not GD.GUNS.has(arg[0]) or not arg[0] in vit[id]["guns"] or typeof(arg[1]) != TYPE_VECTOR3 \
			or typeof(arg[2]) != TYPE_VECTOR3 or typeof(arg[3]) != TYPE_ARRAY:
		return
	var g: Dictionary = GD.GUNS[arg[0]]
	var from: Vector3 = arg[1]
	var dir: Vector3 = arg[2]
	if not from.is_finite() or not dir.is_finite() or from.distance_to(p.global_position) > 5.0 or (arg[3] as Array).size() > int(g["pellets"]):
		return
	if not _ready_to(id, 60.0 / float(g["rpm"])):
		return
	for h: Variant in arg[3]:
		if typeof(h) != TYPE_ARRAY or h.size() != 2 or not foes.has(h[0]):
			continue
		var f: Foe = foes[h[0]]
		var dist := from.distance_to(f.global_position)
		if dist > float(g["range"]) + 14.0:
			continue
		if arg[0] == "flamer" and f.has_method("burn"):          # (zombies can't stand it)
			f.call("burn", id)
			continue
		f.take_hit(float(g["dmg"]) * (2.0 if arg[0] == "pistol" and jobs.has("goldgun") else 1.0) * clampf(1.25 - dist / float(g["range"]) * 0.75, 0.4, 1.0), from, id, h[1] == true)
	noise(g.get("noise", "gun"), from, id)
	for peer: int in _ready_peers:
		if peer != id:
			_fx.rpc_id(peer, "shot", [id, from + dir.normalized() * 30.0, arg[0]])
	if id != multiplayer.get_unique_id():
		_ev("shot", [id, from + dir.normalized() * 30.0, arg[0]])


# ================================================================= telling everybody
## An event for everybody (or just one person): shown the same way on the host and on every friend's screen.
const SOFT := ["snd", "shot"]

func tell(what: String, args: Array = [], who := 0) -> void:
	if who == 0 or who == multiplayer.get_unique_id():
		_ev(what, args)
	for id: int in _ready_peers:
		if who == 0 or who == id:
			if what in SOFT:
				_fx.rpc_id(id, what, args)
			else:
				_ev.rpc_id(id, what, args)


func sound(n: String, at: Vector3, db := 0.0, pitch := 1.0) -> void:
	tell("snd", [n, at, db, pitch])


@rpc("authority", "call_remote", "reliable")
func _ev(what: String, a: Array) -> void:
	if not is_inside_tree():          # (a message for a game that's just been left: see Net.go_to)
		return
	match what:
		"snd":
			Sfx.play3d(a[0], a[1], a[2], a[3])
			if a[0] == "clock_wake" and hud and me:          # (you can read it too)
				hud.shout("WAKE UP", clampf(1.3 - me.global_position.distance_to(a[1]) / 80.0, 0.0, 1.0))
		"sound2": Sfx.play2d(a[0], a[1])
		"msg": hud.message(a[0], a[1])
		"got":
			hud.note(a[0], true)
			Sfx.play2d("pickup")
		"no":
			hud.note(a[0], false)
			Sfx.play2d("dry")
		"hurt": me.on_hurt(a[0], a[1])
		"shot":
			if people_nodes.has(a[0]):
				(people_nodes[a[0]] as Player).show_shot(a[1], a[2])
		"rope":
			if people_nodes.has(a[0]):
				(people_nodes[a[0]] as Player).show_rope(a[1])
		"fell":
			var at: Vector3 = world.tree_pos[a[0]]
			world.fell(a[0], a[1])
			Sfx.play3d("tree_fall", at + Vector3(0, 3, 0), 2.0)
			Sfx.play3d("creak", at + Vector3(0, 2, 0), 2.0, 0.8)
			get_tree().create_timer(2.0).timeout.connect(_thump.bind(at + (a[1] as Vector3) * 7.0))
		"built":
			for i in 3:
				get_tree().create_timer(0.01 + i * 0.22).timeout.connect(_knock.bind(a[0]))
			hud.note("%s built!" % GD.BUILD[a[1]]["name"], true)
			if a[1] in ["hut", "house"]:
				hud.tried("hut")
				if City.here(a[0]):
					hud.tried("rooftop")
			elif GD.is_treehouse(a[1]):
				hud.tried("treehouse")
		"reach":                                   # its face is at the wall of your tree house
			if shelter_at(me.global_position) == a[0]:
				hud.message("IT'S REACHING IN! GET TO THE FAR SIDE OF THE TREE!", "bad")
				me.shake(0.7)
		"missed":
			if low(shelter_at(me.global_position)):
				hud.message("It missed you!", "good")
		"crushed":
			Sfx.play3d("door_break", a[0] + Vector3.UP, 5.0, 0.8)
			Sfx.play3d("giant_step", a[0], 6.0, 0.8)
			fx.splinters(a[0] + Vector3.UP, 46 if a[1] == "hut" else 80)
			me.shake(clampf(2.2 - me.global_position.distance_to(a[0]) / 18.0, 0.0, 2.0))
			hud.message("A %s HAS BEEN CRUSHED" % str(GD.BUILD[a[1]]["name"]).to_upper(), "bad")
		"lift":
			if me:
				me.step_in()
			world.bunker.press()
			Sfx.play3d("button", world.bunker.button_pos())
			Sfx.play3d("shutter", world.bunker.lift.global_position)
		"newgun":
			me.take(a[0])
			hud.note("%s! Press %d to hold it." % [GD.HAND_NAMES[a[0]], me.owned().find(a[0]) + 1], true)
		"slow":
			if cars.has(a[0]):
				(cars[a[0]] as Car).slow(a[1])
				me.shake(1.0)
		"put":
			me.global_position = (a[0] as Vector3) + Vector3(0, 0.1, 0)
		"thrown_it":
			fx.thrown(a[0], a[1], a[2], a[3])
			Sfx.play3d("swipe", a[1], -4.0)
		"lies": fx.lies(a[0], a[1], GD.BOX_TIME if a[0] == "box" else GD.FLARE_TIME)
		"thrown":                               # closing time
			me.drop_rope()
			me.global_position = (a[0] as Vector3) + Vector3(0, 0.1, 0)
			me.velocity = Vector3.ZERO
			me.yaw = PI
			hud.close_shop()
			hud.black.color.a = 1.0
			hud.message("\"WE'RE CLOSED. OUT!\"", "bad")
			Sfx.play3d("shutter", world.bunker.lift.global_position, 4.0, 0.7)
		"boss":
			hud.book_event("met", "swallower")
			hud.message("THE SWALLOWER", "bad")
			Sfx.play2d("boss_roar", 2.0, 0.8)
			me.shake(1.6)
		"boss_won":
			hud.message("YOU BEAT THE SWALLOWER!", "good")
			hud.message("Its head is yours. Hang it on a hut, and creatures keep away from there.", "good")
			Sfx.play2d("victory", 0.0)
		"hung":
			Sfx.play3d("fix", a[0] + Vector3(0, 2.5, 0), 3.0, 0.8)
			hud.message("NOTHING DARES TO COME NEAR THIS HUT NOW", "good")
		"treasure":
			hud.message("%s found the treasure!" % a[0], "good")
			Sfx.play2d("victory", -2.0, 1.15)
		"goldaxe":
			me.take("axe")
			hud.message("THE GOLDEN AXE! One chop, one tree.", "good")
		"killed":
			killers = a[1]
			if death:
				death.stop()
			if Settings.deaths:
				death = Death.new()
				add_child(death)
				death.play(self, a[0], a[1], a[2], a[3])
		"book": hud.book_event(a[0], a[1])
		"new":
			hud.book_event("met", a[0])
			hud.message("NEW: " + str(GD.BEASTS[a[0]]["new"]), "warn")
			Sfx.play2d("alarm", -9.0, 0.7)
		"tried": hud.tried(a[0])
		"mended":                                  # [what, which, who, what's left to do] on the old plane
			var at := plane.spot(a[0], a[1])
			for i in 3:
				get_tree().create_timer(0.01 + i * 0.24).timeout.connect(_knock.bind(at - Vector3.UP))
			fx.flash(at, Color(1.0, 0.8, 0.4), 2.0, 3.0)
			if a[3] == "":
				hud.message("THE %s CAN FLY AGAIN!" % GD.PLANE_NAME.to_upper(), "good")
				Sfx.play2d("levelup")
			elif me.global_position.distance_to(at) < 40.0:
				hud.note("%s %s" % [{"patch": "Patched!", "engine": "That engine's good again!", "battery": "One battery's in!"}[a[0]], a[3]], true)
		"broke", "barrel", "fuse", "blast", "slam", "slime", "fell_giant", "guard", "follow", "saved", "cleanse": life.event(what, a)
		"chip", "above", "ripple", "splash", "overboard", "speaker", "digger_up", "stuck", "thud", "crack", "burst", "root", "stopped", "digger_off", "lifted": deep.event(what, a)
		"job_on", "job_ready", "job_paid", "wound": jobs.event(what, a)
		"say": hud.message(a[0], "say")
		"goggles": hud.note("%s goggles! Press Z to put them on." % ("Night vision" if a[0] == "night" else "Thermal"), true)
		"landed":
			if multiplayer.get_unique_id() in a[0]:
				hud.black.color.a = 1.0
				hud.tried("plane")
				hud.seen_from_above()
		"helped":
			sound_here("heal", (world.trucks[a[0]]["driver"] as Vector3) + Vector3.UP)
			hud.message("The driver: \"Thank you, %s! Here, take %s. I'm off to the elevator.\"" % [a[1], a[2]], "say")
		"cry":
			Sfx.play3d("cry", a[0], 3.0, randf_range(0.95, 1.05))
			if me.global_position.distance_to(a[0]) < 60.0:
				hud.message("%s: \"%s\"" % [a[1], Beast.CRIES[a[2]]], "say")
		"rock":
			fx.rock(a[0], a[1], a[2])
			Sfx.play3d("swipe", a[0], 2.0, 0.6)
		"zap":
			fx.shot(a[0], a[1], Color(0.35, 1.0, 0.45))
			fx.flash(a[1], Color(0.35, 1.0, 0.45), 4.0, 5.0)
			Sfx.play3d("plasma", a[0], -4.0, 1.3)
		"shove":
			if me.riding == 0:
				me.drop_rope()
				me.grip = {}
				me.zip = {}
				me.velocity += a[0]
				me.shake(1.2)
		"spat":
			if me.riding != 0:
				do("out" if me.riding == OldPlane.RIDE else "leave")
			hud.black.color.a = 1.0
			me.drop_rope()
			me.global_position = (a[0] as Vector3) + Vector3(0, 0.6, 0)
			me.velocity = a[1]
			hud.note("It spat you out. Yuck.", false)
		"ping": hud.ping(a[0], a[1])
		"morning":
			hud.message("DAY %d. You're still here." % a[0], "good")
			if a[1]:
				hud.tried("night")
			if int(a[0]) >= 5 and int(st["start"]) < 5:
				hud.tried("day5")
			Sfx.play2d("victory", -8.0)
			if int(st["start"]) == 1 and Profile.reached(a[0]) and int(a[0]) > 2:
				hud.note("That's your best ever!", true)
		"over":
			st["over"] = true
			if death:
				death.stop()
			var best: bool = int(st["start"]) == 1 and Profile.reached(a[0])
			Sfx.play2d("defeat")
			hud.game_over(a, best)


func sound_here(n: String, at: Vector3) -> void:
	Sfx.play3d(n, at)


func _thump(at: Vector3) -> void:
	Sfx.play3d("giant_step", world.on_ground(at), -3.0, 1.4)


func _knock(at: Vector3) -> void:
	Sfx.play3d("fix", at + Vector3.UP, 2.0, randf_range(0.85, 1.1))


# ================================================================= the network
func _net_send(delta: float) -> void:
	if not Net.is_online():
		if _lists_dirty:
			_lists_dirty = false
			_show_lists()
		return
	_move_t -= delta
	_send_t -= delta
	if not host:
		_hello_t -= delta
		if not _got_state and _hello_t <= 0.0:
			_hello_t = 0.5
			_c_hello.rpc_id(1)
		if _busy and me:
			_c_move.rpc_id(1, me.to_net())
			do("busy")
		_acts_t -= delta
		if _acts_t <= 0.0:
			_acts_t = 0.1
			_send_acts()
		if _move_t <= 0.0 and me:
			_move_t = maxf(_move_t + 0.05, 0.0)          # (set to 0.05 it went every 4th frame: 15 a second, not 20)
			_c_move.rpc_id(1, me.to_net())
			if cars.has(me.riding) and me.seat == 0:
				var c := PackedFloat32Array()
				(cars[me.riding] as Car).to_net(c)
				_c_drive.rpc_id(1, c)
		return
	if _move_t <= 0.0:
		_move_t = maxf(_move_t + 0.0667, 0.0)
		var a := PackedFloat32Array()
		for id: int in people_nodes:
			a.append(float(id))
			a.append_array((people_nodes[id] as Player).to_net())
		var f := PackedFloat32Array()
		for uid: int in foes:
			(foes[uid] as Foe).to_net(f)
		var c := PackedFloat32Array()
		for id: int in cars:
			(cars[id] as Car).to_net(c)
		for id: int in _ready_peers:
			_s_moves.rpc_id(id, a, f, c)
	if _send_t <= 0.0:
		_send_t = 0.16
		if not _ready_peers.is_empty():
			var d := _changes()
			for id: int in _ready_peers:
				_s_delta.rpc_id(id, d)
	if _lists_dirty:
		_lists_dirty = false
		_show_lists()
		for id: int in _ready_peers:
			_s_lists.rpc_id(id, _lists())


@rpc("any_peer", "call_remote", "reliable")
func _c_ready() -> void:
	if not is_inside_tree():          # (a message for a game that's just been left: see Net.go_to)
		return
	if not host:
		return
	if not _ready_peers.has(multiplayer.get_remote_sender_id()):
		_welcome(multiplayer.get_remote_sender_id())


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _c_move(a: PackedFloat32Array) -> void:
	if not is_inside_tree():          # (a message for a game that's just been left: see Net.go_to)
		return
	var id := multiplayer.get_remote_sender_id()
	if host and people_nodes.has(id) and a.size() == Player.NET_SIZE:
		for v in a:
			if not is_finite(v):
				return
		Net.heard(id)
		(people_nodes[id] as Player).apply_net(a, 0)


@rpc("any_peer", "call_remote", "unreliable_ordered", 2)
func _c_drive(a: PackedFloat32Array) -> void:
	if not is_inside_tree():          # (a message for a game that's just been left: see Net.go_to)
		return
	if not host or a.size() != 7:
		return
	for v in a:
		if not is_finite(v):
			return
	var id := int(a[0])
	if cars.has(id) and (cars[id] as Car).driver() == multiplayer.get_remote_sender_id():
		(cars[id] as Car).apply_net(Vector3(a[1], a[2], a[3]), a[4], a[5], a[6])


@rpc("authority", "call_remote", "unreliable_ordered")
func _s_moves(a: PackedFloat32Array, f: PackedFloat32Array, c: PackedFloat32Array) -> void:
	if not is_inside_tree():          # (a message for a game that's just been left: see Net.go_to)
		return
	Net.heard(1)
	for i in range(0, c.size() - 6, 7):
		var id := int(c[i])
		if cars.has(id) and not (cars[id] as Car).mine():
			(cars[id] as Car).apply_net(Vector3(c[i + 1], c[i + 2], c[i + 3]), c[i + 4], c[i + 5], c[i + 6])
	var n := Player.NET_SIZE + 1
	for i in range(0, a.size() - n + 1, n):
		var id := int(a[i])
		if people_nodes.has(id) and id != multiplayer.get_unique_id():
			(people_nodes[id] as Player).apply_net(a, i + 1)
	var seen := {}
	for i in range(0, f.size() - 8, 9):
		var uid := int(f[i])
		seen[uid] = true
		var p := Vector3(f[i + 2], f[i + 3], f[i + 4])
		if not foes.has(uid):
			_make_foe(uid, Foe.KINDS[clampi(int(f[i + 1]), 0, Foe.KINDS.size() - 1)], p, true)
		(foes[uid] as Foe).apply_net(p, f[i + 5], int(f[i + 6]), int(f[i + 7]), f[i + 8])
	for uid: int in foes.keys():
		if not seen.has(uid):
			remove_foe(foes[uid])


## Everything, once: when a friend arrives (and again if they say they never got it).
@rpc("authority", "call_remote", "reliable", 3)
func _s_state(s: Dictionary, v: Dictionary) -> void:
	if not is_inside_tree():          # (a message for a game that's just been left: see Net.go_to)
		return
	st = s
	for id: int in v:
		vit[id] = v[id]
	if not _got_state:
		Net.note("In the game: the host's forest has arrived (day %d)." % int(st.get("day", 0)))
	_got_state = true


## After that, what changed, 6 times a second. Sent the quick way (nothing waits for a lost message to be sent again:
## on bad Wi-Fi that froze the clock for up to 3 seconds), so every change goes out three times, and everything else
## takes its turn a bit at a time: a friend who missed something is right again within a couple of seconds.
## {"s": {key: value}, "c": {car: {key: value}}, "v": {player: {key: value}}}
@rpc("authority", "call_remote", "unreliable_ordered", 3)
func _s_delta(d: Dictionary) -> void:
	if not is_inside_tree() or not _got_state:
		return
	var s: Dictionary = d.get("s", {})
	for k: String in s:
		st[k] = s[k]
	var c: Dictionary = d.get("c", {})
	for id: int in c:
		if not st["cars"].has(id):
			st["cars"][id] = {}
		(st["cars"][id] as Dictionary).merge(c[id], true)
	var v: Dictionary = d.get("v", {})
	for id: int in v:
		if people_nodes.has(id):
			if not vit.has(id):
				vit[id] = _new_vitals()
			(vit[id] as Dictionary).merge(v[id], true)


static func _same(x: Variant, y: Variant) -> bool:
	return typeof(x) == typeof(y) and x == y


static func _copy(x: Variant) -> Variant:
	return x.duplicate(true) if x is Dictionary or x is Array else x


const DELTA_BYTES := 1000          # a message stays in one packet (bigger ones get lost more often)
const DELTA_TURN := 320            # of which this much is for things taking their turn

## This round's message for the friends.
func _changes() -> Dictionary:
	var all: Array = []               # [part, id, key, value] for everything there is (people first: that's what you feel)
	for id: int in vit:
		for k: String in vit[id]:
			all.append(["v", id, k, vit[id][k]])
	for k: String in st:
		if k != "cars":
			all.append(["s", 0, k, st[k]])
	for id: int in st["cars"]:
		for k: String in st["cars"][id]:
			all.append(["c", id, k, st["cars"][id][k]])
	var first := _told.is_empty()     # (the first friend has just been sent everything: nothing to catch up on)
	var d := {}
	var room := DELTA_BYTES
	var sent := {}
	for e: Array in all:
		var path := "%s/%d/%s" % [e[0], e[1], e[2]]
		if not (_told.has(path) and _same(_told[path], e[3])):
			_told[path] = _copy(e[3])
			_resend[path] = 0 if first else 3
		if int(_resend.get(path, 0)) > 0 and (room > 0 or d.is_empty()):
			_resend[path] -= 1
			room -= _put(d, e)
			sent[path] = true
	var turn := mini(room, DELTA_TURN)
	for i in all.size():
		if turn <= 0:
			break
		_turn = (_turn + 1) % all.size()
		var e: Array = all[_turn]
		if not sent.has("%s/%d/%s" % [e[0], e[1], e[2]]):
			turn -= _put(d, e)
	return d


## Adds one value to the message; returns about how many bytes that was.
static func _put(d: Dictionary, e: Array) -> int:
	if e[0] == "s":
		if not d.has("s"):
			d["s"] = {}
		d["s"][e[2]] = e[3]
	else:
		if not d.has(e[0]):
			d[e[0]] = {}
		if not d[e[0]].has(e[1]):
			d[e[0]][e[1]] = {}
		d[e[0]][e[1]][e[2]] = e[3]
	return 16 + (e[2] as String).length() + (var_to_bytes(e[3]).size() if e[3] is Dictionary or e[3] is Array or e[3] is String else 12)


## Things that only make a noise or a flash: sent the quick way, and it doesn't matter if one goes missing.
@rpc("authority", "call_remote", "unreliable", 4)
func _fx(what: String, a: Array) -> void:
	if is_inside_tree():
		_ev(what, a)


## "I'm here and I've heard nothing yet", every half second until the first news arrives (a single "ready" that got
## lost on the way used to leave a friend looking at a frozen world for seconds).
@rpc("any_peer", "call_remote", "unreliable", 5)
func _c_hello() -> void:
	if not is_inside_tree() or not host:
		return
	var id := multiplayer.get_remote_sender_id()
	if not _ready_peers.has(id) or _time - float(_welcomed.get(id, 0.0)) > 2.5:
		_welcome(id)


func _welcome(id: int) -> void:
	if not people_nodes.has(id):
		return
	var first := not _ready_peers.has(id)
	if first:
		Net.note("%s is in the game: the world has been sent to them." % Net.player_name(id))
	_ready_peers[id] = true
	_welcomed[id] = _time
	_s_lists.rpc_id(id, _lists())
	_s_state.rpc_id(id, st, vit)
	if not first:
		return
	if _stand.has(id):
		tell("put", [_stand[id]], id)
		_stand.erase(id)
	elif in_city():
		tell("put", [plane.beside(1)], id)
	tell("msg", [("NIGHT %d" if is_night() else "DAY %d") % st["day"], "big"], id)
	if st["over"]:                       # they've arrived after the end
		tell("over", [st["day"], st["trees"], st["fakes"] + st["beaten"]], id)


func _lists() -> Dictionary:
	var b: Array = []
	for id: int in builds:
		var e: Dictionary = builds[id]
		b.append([id, e["kind"], e["pos"], e["yaw"], e["tree"], e["store"], e.get("head", false), e["to"], Builds.high(e)])
	var g: Array = []
	for id: int in bags:
		g.append([id, bags[id]["pos"], bags[id]["has"]])
	return {"builds": b, "bags": g, "got": got.keys(), "cut": world.cut.keys()}


@rpc("authority", "call_remote", "reliable")
func _s_lists(d: Dictionary) -> void:
	if not is_inside_tree():          # (a message for a game that's just been left: see Net.go_to)
		return
	var have := {}
	for e: Array in d["builds"]:
		have[e[0]] = true
		if not builds.has(e[0]):
			builds[e[0]] = {"id": e[0], "kind": e[1], "pos": e[2], "yaw": e[3], "tree": e[4], "node": null, "to": e[7], "high": e[8]}
		builds[e[0]]["store"] = e[5]
		builds[e[0]]["head"] = e[6]
	for id: int in builds.keys():
		if not have.has(id):
			if builds[id]["node"]:
				builds[id]["node"].queue_free()
			builds.erase(id)
	have.clear()
	for e: Array in d["bags"]:
		have[e[0]] = true
		if not bags.has(e[0]):
			bags[e[0]] = {"id": e[0], "pos": e[1], "node": null}
		bags[e[0]]["has"] = e[2]
	for id: int in bags.keys():
		if not have.has(id):
			if bags[id]["node"]:
				bags[id]["node"].queue_free()
			bags.erase(id)
	got.clear()
	for i: int in d["got"]:
		got[i] = true
	for i: int in d["cut"]:
		if not world.cut.has(i):
			world.fell(i, Vector3.ZERO)
	_show_lists()


## Make models for buildings and bags that haven't got one yet.
func _show_lists() -> void:
	var gaps := {}                           # tree house -> its sides that have a bridge or a zip line
	for id: int in builds:
		var b: Dictionary = builds[id]
		if b["kind"] == "ladder":            # as tall as the house on its tree
			var up := house_on(b["tree"])
			var tall: float = Builds.high(builds[up]) if up != 0 else GD.TREE_FLOOR
			if b["high"] != tall and b["node"] != null:
				(b["node"] as Node).queue_free()
				b["node"] = null
			b["high"] = tall
			continue
		if b["kind"] in ["rbridge", "rzip"]:
			if b["node"] == null:
				Roofs.show(self, b)
			continue
		if not b["kind"] in ["bridge", "zip"]:
			continue
		var ends := [house_on(b["tree"]), house_on(b["to"][0])]
		if ends[0] == 0 or (ends[1] == 0 and b["to"][2] != ""):
			continue
		for i in 2:
			if ends[i] == 0:
				continue
			if not gaps.has(ends[i]):
				gaps[ends[i]] = []
			gaps[ends[i]].append(b["to"][1 + i])
		if b["kind"] == "zip":
			if b["node"] == null:
				_show_zip(b, ends)
			continue
		if b["node"] == null:                # (the sides are the host's choice: leave only those two free)
			var not_a := Builds.SIDES.keys().filter(func(s: String) -> bool: return s != b["to"][1])
			var not_b := Builds.SIDES.keys().filter(func(s: String) -> bool: return s != b["to"][2])
			var way := Builds.across(builds[ends[0]], builds[ends[1]], not_a, not_b)
			if way.has("line"):
				b["line"] = way["line"]
				b["node"] = Builds.bridge(way["line"], b["pos"])
				(b["node"] as Node3D).position = b["pos"]
				add_child(b["node"])
				for t: int in world.trees_near(b["pos"], (way["line"] as PackedVector3Array)[0].distance_to(b["pos"]) + 2.0):          # branches out of the way
					var q := Vector2(world.tree_pos[t].x, world.tree_pos[t].z)
					var l: PackedVector3Array = way["line"]
					if Geometry2D.get_closest_point_to_segment(q, Vector2(l[0].x, l[0].z), Vector2(l[l.size() - 1].x, l[l.size() - 1].z)).distance_to(q) < 2.6 and world.holds(t):
						world.trim(t, maxf(l[0].y, l[l.size() - 1].y) + 5.4 - world.tree_pos[t].y)
	for id: int in builds:
		var b: Dictionary = builds[id]
		if b["kind"] in ["bridge", "zip", "rbridge", "rzip"]:
			continue
		if GD.is_treehouse(b["kind"]) and b["node"] != null:          # a new bridge: take out a bit of the wall
			var want: Array = gaps.get(id, [])
			if (b["node"] as Node).get_meta("open", []) != want:
				(b["node"] as Node).queue_free()
				b["node"] = null
		if b["node"] == null:
			var n := Builds.make(b["kind"], true, gaps.get(id, []), Builds.high(b))
			n.set_meta("open", gaps.get(id, []))
			n.position = b["pos"]
			n.rotation.y = b["yaw"]
			add_child(n)
			b["node"] = n
			if b["kind"] in ["hut", "house"] and not City.here(b["pos"]):
				Builds.more_planks(n, b["kind"], world.ground)
			if GD.is_treehouse(b["kind"]):
				world.trim(b["tree"], Builds.high(b) + 5.4)
				if b["kind"] == "bigtree":          # the branches of the trees round it, too
					for t: int in world.trees_near(b["pos"], 6.4):
						world.trim(t, b["pos"].y + Builds.high(b) + 5.4 - world.tree_pos[t].y) if world.holds(t) else null
			elif b["kind"] != "ladder":
				world.clear_plants(b["pos"], (GD.BUILD[b["kind"]]["half"] as Vector2).length() + 0.7)
		if b.get("head", false) and not (b["node"] as Node).has_node("Head"):
			Builds.hang_head(b["node"], b["kind"])
	for id: int in bags:
		if bags[id]["node"] == null:
			var n := Props.bag()
			n.position = bags[id]["pos"]
			add_child(n)
			bags[id]["node"] = n


## A zip line's wire, platforms and post, and the branches along it out of the way.
func _show_zip(b: Dictionary, ends: Array) -> void:
	var not_a := Builds.SIDES.keys().filter(func(s: String) -> bool: return s != b["to"][1])
	var not_b := Builds.SIDES.keys().filter(func(s: String) -> bool: return s != b["to"][2])
	var way := Builds.zip_way(builds[ends[0]], builds[ends[1]] if ends[1] != 0 else {}, b["to"][3], not_a, not_b if ends[1] != 0 else [])
	if not way.has("wire"):
		return
	b["wire"] = way["wire"]
	b["ends"] = way["ends"]
	b["node"] = Builds.zip(way, b["pos"])
	(b["node"] as Node3D).position = b["pos"]
	add_child(b["node"])
	var wire: PackedVector3Array = way["wire"]
	for i in wire.size():
		for t: int in world.trees_near(wire[i], 2.7):
			if world.holds(t):
				world.trim(t, minf(wire[i].y + 1.2 - world.tree_pos[t].y, float(world.highest(t)) + 2.9))


# ================================================================= saving (the host: every morning, and on leaving)
func _save() -> void:
	var who := {}
	for id: int in vit:
		if people_nodes.has(id):
			var at: Vector3 = (people_nodes[id] as Node3D).position          # (not global: on the way out they've left the tree)
			if plane and plane.aboard(id) >= 0:          # (in the plane, or up in the air)
				at = plane.beside(plane.aboard(id))
			who[_pids.get(id, str(id))] = {"vit": vit[id].duplicate(true), "at": GD.START if Bunker.inside(at) else at}
	for w: String in _gone:                # somebody who dropped out still has their things next time
		if not who.has(w):
			who[w] = _gone[w].duplicate(true)
	var b: Array = []
	for id: int in builds:
		b.append([builds[id]["kind"], builds[id]["pos"], builds[id]["yaw"], builds[id]["tree"], builds[id]["store"].duplicate(), builds[id].get("head", false), builds[id]["to"], Builds.high(builds[id])])
	var g: Array = []
	for id: int in bags:
		g.append([bags[id]["pos"], bags[id]["has"].duplicate()])
	Profile.write_save({"v": 1, "st": st.duplicate(true), "who": who, "builds": b, "bags": g, "got": got.keys(), "cut": world.cut.keys(), "seed": Net.cfg["seed"], "difficulty": Net.cfg["difficulty"], "air": not world.strip.is_empty(), "avoid": Net.cfg.get("avoid", [])})


func _load_save() -> void:
	var d := Profile.read_save()
	if d.get("v", 0) != 1:
		return
	for k: String in st:
		if d["st"].has(k) and typeof(d["st"][k]) == typeof(st[k]):
			st[k] = d["st"][k]
	Profile.renamed(st["met"])
	st["over"] = false
	st["sleep"] = false
	st["jobs"].merge(Missions.fresh())
	st["myst"].merge(Missions.fresh_myst())
	st["deep"].merge(CaveLife.fresh())           # (what a save from before didn't have yet)
	if int(st["deep"]["boss"]) == 1:
		st["deep"].merge({"boss": 0, "wake": 0.0, "hp": 1.0}, true)
	st["lift"] = 0.0
	st["lift_to"] = 0
	for c: int in st["cars"]:
		(st["cars"][c]["seats"] as Array).fill(0)
	st["boss"]["came"] = 0
	if not st["plane"].is_empty():
		st["plane"].merge({"mode": 0, "t": 0, "in": [0, 0, 0, 0], "skip": 0}, true)
	for i: int in st["crash"].keys():        # (whoever was on the way to the elevator has got there)
		if i >= world.trucks.size():
			st["crash"].erase(i)
		elif int(st["crash"][i]["s"]) == 1:
			st["crash"][i]["s"] = 2
	_loaded = d["who"]
	for i: int in d["got"]:
		got[i] = true
	for i: int in d["cut"]:
		world.fell(i, Vector3.ZERO)
	for e: Array in d["builds"]:
		var id := add_build(e[0], e[1], e[2], e[3], e[4], e[6] if e.size() > 6 else [], e[7] if e.size() > 7 else GD.TREE_FLOOR)
		if e.size() > 5:
			builds[id]["head"] = e[5]
	for e: Array in d["bags"]:
		drop_bag(e[0], e[1])


func _merge_vitals(v: Dictionary, from: Dictionary) -> void:
	v["hp"] = maxf(float(from.get("hp", GD.HP)), 40.0)
	for k: String in v["pack"]:
		v["pack"][k] = int(from.get("pack", {}).get(k, 0))
	v["guns"] = (from.get("guns", ["pistol"]) as Array).duplicate()
	v["ammo"] = (from.get("ammo", {}) as Dictionary).duplicate()
	v["ups"] = (from.get("ups", {}) as Dictionary).duplicate()
	v["ore"] = (from.get("ore", {}) as Dictionary).duplicate()
	v["mark"] = from.get("mark", Vector3.ZERO)
	v["pal"] = int(from.get("pal", -1))


# ================================================================= tests
func _probe(delta: float) -> void:
	_probe_t -= delta
	if _probe_t > 0.0:
		return
	_probe_t = 4.0
	var kinds := {}
	for uid: int in foes:
		var k := "%s:%d" % [foes[uid].kind, foes[uid].mode]
		kinds[k] = int(kinds.get(k, 0)) + 1
	print("GAME peer=%d day=%d hour=%.1f people=%d foes=%s builds=%d hp=%d fps=%d" % [multiplayer.get_unique_id(), st["day"], st["hour"], people_nodes.size(), str(kinds), builds.size(), my()["hp"], Engine.get_frames_per_second()])
