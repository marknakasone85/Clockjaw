extends Node
## Plays the real game by script and checks the rules. Run one with tests/run.sh <name>.

const GD := preload("res://scripts/data/game_data.gd")
const Clockjaw := preload("res://scripts/game/clockjaw.gd")
const Faker := preload("res://scripts/game/faker.gd")
const Builds := preload("res://scripts/game/builds.gd")
const Bunker := preload("res://scripts/game/bunker.gd")

var game: Node
var good := 0
var bad := 0


func _ready() -> void:
	while game.me == null:
		await get_tree().physics_frame
	while not game.host and not game._got_state:          # a friend: wait for the first news from the host
		await get_tree().physics_frame
	await wait(0.5)
	await run()
	print("RESULT %s: %d ok, %d FAILED" % [Settings.arg("test"), good, bad])
	Settings.quit_game()


func run() -> void:
	pass


func check(what: String, ok: bool, more: Variant = "") -> void:
	if ok:
		good += 1
	else:
		bad += 1
	print("%s %s %s" % ["ok    " if ok else "FAILED", what, str(more)])


func wait(sec: float) -> void:
	for i in int(sec * 60.0):
		await get_tree().physics_frame


## Wait until f() is true, at most `sec` seconds. Returns how long it took (-1 = never).
func until(f: Callable, sec: float) -> float:
	for i in int(sec * 60.0):
		if f.call():
			return i / 60.0
		await get_tree().physics_frame
	return -1.0


## This run's part of the connection log (Net.note).
func net_log() -> String:
	var t := FileAccess.get_file_as_string(Net.log_path())
	return t.substr(maxi(0, t.rfind("---- Clockjaw")))


## Every one of these lines is in the connection log, and no address is.
func log_has(lines: Array) -> String:
	var t := net_log()
	var missing: Array = []
	for l: String in lines:
		if not t.contains(l):
			missing.append(l)
	if RegEx.create_from_string("\\d+\\.\\d+\\.\\d+\\.\\d+").search(t):
		missing.append("(an address is in it)")
	return "" if missing.is_empty() else "missing: " + ", ".join(missing)


func clear_foes() -> void:
	for uid: int in game.foes.keys():
		game.remove_foe(game.foes[uid])


func put(at: Vector3) -> void:
	game.me.global_position = at
	game.me.velocity = Vector3.ZERO


func look_at(at: Vector3) -> void:
	var d: Vector3 = at - (game.me.global_position + Vector3(0, 1.62, 0))
	game.me.yaw = atan2(-d.x, -d.z)
	game.me.pitch = atan2(d.y, Vector2(d.x, d.z).length())


## The same on every computer, if they agree: the things that only change when somebody does something.
func summary() -> String:
	var out := {"cars": {}, "vit": {}, "builds": {}, "cut": game.world.cut.keys(), "got": game.got.keys(), "day": game.st["day"], "lift": game.st["lift_to"], "crash": game.st["crash"], "loads": game.st["loads"], "helped": game.st["helped"], "plane": [game.st["plane"].get("holes"), game.st["plane"].get("eng"), game.st["plane"].get("bat"), game.st["plane"].get("flights")], "place": game.st["place"], "city": game.st["city"], "deep": [game.st["deep"]["ore"], game.st["deep"]["found"], game.st["deep"]["boss"], game.st["deep"]["opened"], game.st["deep"]["map"]], "jobs": game.st["jobs"], "myst": game.st["myst"], "doors": game.world.caves.caves.map(func(e: Dictionary) -> String: return str((e["door"] as Vector3).snapped(Vector3.ONE * 0.1))), "trucks": game.world.trucks.map(func(e: Dictionary) -> String: return str((e["pos"] as Vector3).snapped(Vector3.ONE * 0.1)))}
	(out["cut"] as Array).sort()
	(out["got"] as Array).sort()
	for id: int in game.st["cars"]:
		out["cars"][id] = [game.st["cars"][id]["kind"], game.st["cars"][id]["seats"], game.st["cars"][id]["lights"]]
	for id: int in game.vit:
		var v: Dictionary = game.vit[id]
		out["vit"][id] = [v["dead"], v["bed"], v["pack"], v["guns"], v["ammo"], int(v["hp"]), v["ore"]]
	for id: int in game.builds:
		out["builds"][id] = [game.builds[id]["kind"], game.builds[id]["tree"], game.builds[id]["store"], roundi(Builds.high(game.builds[id]) * 10.0), str(game.builds[id]["to"]), roundi(Builds.wire_long(game.builds[id].get("wire", PackedVector3Array())) * 10.0)]
	return canon(out)


func canon(x: Variant) -> String:
	if x is Dictionary:
		var keys: Array = (x as Dictionary).keys()
		keys.sort_custom(func(a: Variant, b: Variant) -> bool: return str(a) < str(b))
		var parts: PackedStringArray = []
		for k: Variant in keys:
			parts.append("%s:%s" % [str(k), canon(x[k])])
		return "{" + ",".join(parts) + "}"
	if x is Array:
		var parts: PackedStringArray = []
		for e: Variant in x:
			parts.append(canon(e))
		return "[" + ",".join(parts) + "]"
	return str(int(x)) if x is float else str(x)


func press(action: String, sec := 0.08) -> void:
	Input.action_press(action)
	await wait(maxf(sec, 0.05))
	Input.action_release(action)
	await wait(0.05)


func fresh() -> void:
	var v: Dictionary = game.my()
	v["hp"] = 100.0
	v["dead"] = false
	v["bed"] = 0
	game.st["over"] = false


## A quiet flat-ish place on the ground, this way from the elevator.
func spot(x: float, z: float, up := 0.1) -> Vector3:
	return Vector3(x, game.world.ground(x, z) + up, z)
