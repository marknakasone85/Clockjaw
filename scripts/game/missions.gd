extends Node
## Missions from the man in the mask: a board in the bunker. The host keeps them in st["jobs"]: on (taken), ready (done, but not paid
## yet), done, got (how far each one is). Each one pays scrap for everybody, some give a prize you can't buy (PRIZES), and each one
## tells you a piece of the secret: where Clockjaw came from. What's been found in the forest is st["myst"].

const GD := preload("res://scripts/data/game_data.gd")
const Bunker := preload("res://scripts/game/bunker.gd")
const Mysteries := preload("res://scripts/game/mysteries.gd")
const Caves := preload("res://scripts/game/caves.gd")
const BOARD := Vector3(-3.3, -Bunker.DOWN + 1.62, 2.42)

## photo: it needs the camera. need: how many. after: so many have to be done first. how: what the screen says to do.
const ALL := [
	{"id": "snap", "name": "SOMETHING ALIVE", "photo": true, "need": 1, "after": 0, "pay": 8, "ask": "\"Nobody believes what's out there. Here's my old camera. Bring me a picture of any creature. A living one.\"",
		"how": "Take a picture of any creature. Clockjaw counts too!",
		"piece": "There was a mine under this forest once. A hundred men worked in it, day and night. I was one of them."},
	{"id": "alarm", "name": "THE TALL ONE", "photo": true, "need": 1, "after": 1, "pay": 15, "ask": "\"Now him. Clockjaw. All of him in the picture, and not from a mile away.\"",
		"how": "Take a picture of Clockjaw, from less than 60 metres. The camera's quiet.",
		"piece": "The mine had one big alarm clock, as big as a house. It woke us in the morning, and at six it sent us home. We loved that sound."},
	{"id": "ore", "name": "STONES THAT SHINE", "photo": false, "need": 8, "after": 1, "pay": 14, "ask": "\"There are caves out there. Look for rocks with a dark hole in them, and cold air coming out. Dig me eight pieces of ore.\"",
		"how": "Dig up ore in a cave with the pickaxe",
		"piece": "But the owner always wanted more. More copper, more silver, more gold. Six o'clock came too early for him."},
	{"id": "clocks", "name": "FIVE OLD CLOCKS", "photo": false, "need": 5, "after": 2, "pay": 20, "prize": "watch", "ask": "\"Somebody hung clocks up in the trees. Five of them. Go and look what time they say, and tell me I'm not mad.\"",
		"how": "Find the clocks up on the trees, and press E to look at them",
		"piece": "So one evening he stopped all the clocks, at one minute to six. \"The shift ends when the bell rings\", he said. And the bell never rang."},
	{"id": "stones", "name": "THE PAINTED STONES", "photo": true, "need": 1, "after": 2, "pay": 18, "ask": "\"There's a circle of stones with drawings on. I know them all, except one. The red one. Bring me a picture of it.\"",
		"how": "Find the standing stones, and take a picture of the red drawing",
		"piece": "That red drawing? I know it after all. It's the digging machine. He never let anybody switch it off either."},
	{"id": "hunt", "name": "WHILE HE'S HUNTING", "photo": true, "need": 1, "after": 4, "pay": 30, "prize": "goldgun", "ask": "\"I want to see his face when he's after somebody. From close by. You'll have to make some noise first. I'm sorry.\"",
		"how": "Take a picture of Clockjaw while he's chasing you, from less than 30 metres",
		"piece": "We dug for days. For weeks. We were so tired that the roots grew round our boots, and we didn't even notice."},
	{"id": "ufo", "name": "WHAT FELL DOWN", "photo": false, "need": 1, "after": 4, "pay": 25, "prize": "star", "ask": "\"Years ago something fell out of the sky, and it's still humming. There's a light in it that never goes out. Get it for me.\"",
		"how": "Find what fell out of the sky, and take the light out of it",
		"piece": "And the big clock? The roots grew into it too. All it wanted was to ring. It pulled, and it pulled... and one night it stood up."},
	{"id": "deep", "name": "DOWN IN THE DARK", "photo": true, "need": 2, "after": 5, "pay": 28, "prize": "helmet", "ask": "\"Take that camera down into the caves. Two different things that live there. Shine a light on them first, or it'll be a picture of nothing.\"",
		"how": "Take pictures of two different creatures in the caves",
		"piece": "The men who were still down there never came up. They don't know that it's over. One of them still walks about with his lamp on."},
	{"id": "door", "name": "THE DOOR IN THE TREE", "photo": false, "need": 1, "after": 5, "pay": 20, "prize": "feather", "ask": "\"There's a tree with a door in it, no higher than your knee. It only opens at midnight. Knock, and be polite.\"",
		"how": "Be at the tiny door in the tree at midnight, and press E to knock",
		"piece": "He isn't angry with you. He's looking for us. He wants to wake everybody up, and send us home. But he doesn't know how to do it gently any more."},
	{"id": "mine", "name": "THE END OF THE SHIFT", "photo": false, "need": 1, "after": 7, "pay": 60, "prize": "key", "ask": "\"The last one. At the bottom of the old mine that machine's still digging. Switch it off. Then it's finally six o'clock.\"",
		"how": "Switch off the Iron Digger, at the bottom of the old mine",
		"piece": "I got out, and I left them there. That's why I wear this mask: I can't look anybody in the face. But you've rung the bell. Thank you. Now they can go home."},
]
const PRIZES := {
	"watch": {"name": "The ticking watch", "info": "It always shows how far away Clockjaw is."},
	"goldgun": {"name": "The golden pistol", "info": "Your pistol hits twice as hard."},
	"star": {"name": "The star battery", "info": "Your goggles never run out."},
	"helmet": {"name": "The miner's helmet", "info": "With your flashlight on, it's light all round you too."},
	"feather": {"name": "Feather boots", "info": "Your feet make no noise at all. Not even when you run."},
	"key": {"name": "The winding key", "info": "Once a day, press K: every Clockjaw stands still for 45 seconds."},
}
const STILL := 45.0

var game: Node
var myst: Mysteries
var _t := 0.0


static func fresh() -> Dictionary:
	return {"on": [], "ready": [], "done": [], "got": {}, "prizes": [], "wound": 0}


static func fresh_myst() -> Dictionary:
	return {"clocks": [], "stones": 0, "ufo": 0, "core": false, "door": 0}


static func get_job(id: String) -> Dictionary:
	for e: Dictionary in ALL:
		if e["id"] == id:
			return e
	return {}


func start(g: Node) -> void:
	game = g
	name = "Missions"
	myst = g.world.myst


func info() -> Dictionary:
	return game.st["jobs"]


func has(prize: String) -> bool:
	return prize in info().get("prizes", [])


## The ones on the board now: what you've taken, and the next ones you can take (three at most).
func board() -> Array:
	var s := info()
	var out: Array = ALL.filter(func(e: Dictionary) -> bool: return e["id"] in s["ready"]) + ALL.filter(func(e: Dictionary) -> bool: return e["id"] in s["on"])
	for e: Dictionary in ALL:
		if out.size() < 3 and not e in out and not e["id"] in s["done"] and (s["done"] as Array).size() >= int(e["after"]):
			out.append(e)
	return out


## How far a mission is: [so many, of how many].
func so_far(e: Dictionary) -> Array:
	var got: Variant = info()["got"].get(e["id"], 0)
	return [mini((got as Array).size() if got is Array else int(got), e["need"]), e["need"]]


# ---------------------------------------------------------------- the host
func tick(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.5
	var s := info()
	var m: Dictionary = game.st["myst"]
	if (s["on"] + s["ready"] + s["done"]).any(func(id: String) -> bool: return get_job(id)["photo"]):
		for id: int in game.vit:                       # everybody gets a camera (also whoever comes along later)
			if not "camera" in game.vit[id]["guns"]:
				game.vit[id]["guns"].append("camera")
				game.tell("newgun", ["camera"], id)
	for p: Node3D in game.people():
		var at := p.global_position
		if Caves.here(at) or at.x > 800.0:
			continue
		if int(m["stones"]) == 0 and at.distance_to(myst.stones) < 9.0:
			m["stones"] = int(game.st["day"])
			game.tell("msg", ["%s found the painted stones!" % Net.player_name(p.id), "good"])
			game.tell("tried", ["mystery"])
		if int(m["ufo"]) == 0 and at.distance_to(myst.ufo) < 10.0:
			m["ufo"] = int(game.st["day"])
			game.tell("msg", ["%s found something that fell out of the sky!" % Net.player_name(p.id), "good"])
			game.tell("tried", ["mystery"])
	for id: String in (s["on"] as Array).duplicate():
		var e := get_job(id)
		match id:
			"ore": s["got"]["ore"] = int(game.st["dug"]) - int(s["got"].get("ore0", 0))
			"clocks": s["got"]["clocks"] = (m["clocks"] as Array).size()
			"ufo": s["got"]["ufo"] = int(m["core"])
			"door": s["got"]["door"] = int(int(m["door"]) > 0)
			"mine": s["got"]["mine"] = int(int(game.st["deep"]["boss"]) == 2)
		var n := so_far(e)
		if n[0] >= n[1]:
			s["on"].erase(id)
			s["ready"].append(id)
			game.tell("job_ready", [id])


func act(id: int, p: Node3D, kind: String, arg: Variant) -> void:
	var s := info()
	var m: Dictionary = game.st["myst"]
	match kind:
		"job":
			if typeof(arg) != TYPE_STRING or game.shut() or p.global_position.distance_to(BOARD) > 7.5 or not board().any(func(e: Dictionary) -> bool: return e["id"] == arg):
				return
			var e := get_job(arg)
			if arg in s["ready"]:
				s["ready"].erase(arg)
				s["done"].append(arg)
				for who: int in game.vit:
					game.vit[who]["pack"]["scrap"] = int(game.vit[who]["pack"]["scrap"]) + int(e["pay"])
				if e.has("prize"):
					s["prizes"].append(e["prize"])
				game.tell("job_paid", [arg, Net.player_name(id)])
				game.tell("tried", ["mission"])
				if s["done"].size() == ALL.size():
					game.tell("tried", ["secret"])
			elif not arg in s["on"]:
				s["on"].append(arg)
				if arg == "ore":
					s["got"]["ore0"] = int(game.st["dug"])
				game.tell("job_on", [arg])
		"clock":
			if typeof(arg) == TYPE_INT and arg >= 0 and arg < myst.clocks.size() and p.global_position.distance_to(myst.clocks[arg]["at"]) < 5.0:
				var live: bool = myst.clocks[arg]["live"]
				if not arg in m["clocks"]:
					m["clocks"].append(arg)
					game.tell("tried", ["mystery"])
				game.tell("say", ["This one's still ticking. Backwards." if live else ["It stopped at one minute to six.", "One minute to six. Again.", "Stopped. At one minute to six."][arg % 3]], id)
				game.tell("got", ["Clocks found: %d of %d" % [m["clocks"].size(), myst.clocks.size()]], id)
		"core":
			if not m["core"] and p.global_position.distance_to(myst.core()) < 4.8:
				m["core"] = true
				game.tell("msg", ["%s took the light out of it. It's warm, and it's humming." % Net.player_name(id), "good"])
				game.sound("tiny_bell", myst.core(), 2.0, 0.6)
				if randf() < 0.7 and not Settings.has_arg("no-foes"):          # (somebody would like it back)
					game._bring("grey", 2)
		"knock":
			if not myst.door.is_empty() and p.global_position.distance_to(myst.door["at"]) < 4.0:
				if not Mysteries.open_now(game.st["hour"]):
					game.tell("say", ["A tiny voice: \"We're closed! Come back at midnight!\""], id)
				elif int(m["door"]) == 0:
					m["door"] = int(game.st["day"])
					game.tell("say", ["A tiny voice: \"You're so POLITE! And so loud. Here, somebody ought to do something about your feet.\""], id)
					game.sound("tiny_bell", myst.door["at"], 3.0)
					game.tell("tried", ["mystery"])
				else:
					game.tell("say", ["A tiny voice: \"Good night! Mind the tall fellow!\""], id)
		"photo": _photo(id, arg)
		"wind":
			if not has("key"):
				return
			if int(s["wound"]) == int(game.st["day"]):
				game.tell("no", ["The key only turns once a day"], id)
				return
			s["wound"] = int(game.st["day"])
			for f: Node3D in game.foes.values():
				if f.kind == "clockjaw":
					f.still = STILL
			game.tell("wound", [Net.player_name(id)])


## arg: what's in the picture: [[what, how far, what it's doing], ...]. (Their own computer works that out: see photos.gd.)
func _photo(id: int, arg: Variant) -> void:
	if typeof(arg) != TYPE_ARRAY or arg.size() > 12:
		return
	var s := info()
	var got := false
	for e: Variant in arg:
		if typeof(e) != TYPE_ARRAY or e.size() != 3 or typeof(e[0]) != TYPE_STRING:
			continue
		var k: String = e[0]
		var far := float(e[1])
		if "snap" in s["on"] and (GD.BEASTS.has(k) or k in ["clockjaw", "faker"]):
			s["got"]["snap"] = 1
			got = true
		if "alarm" in s["on"] and k == "clockjaw" and far < 60.0:
			s["got"]["alarm"] = 1
			got = true
		if "hunt" in s["on"] and k == "clockjaw" and far < 30.0 and int(e[2]) == 3:
			s["got"]["hunt"] = 1
			got = true
		if "stones" in s["on"] and k == "strange" and far < 12.0:
			s["got"]["stones"] = 1
			got = true
		if "deep" in s["on"] and GD.BEASTS.get(k, {}).get("cave", false):
			var have: Array = s["got"].get("deep", [])
			if not k in have:
				have.append(k)
				got = true
			s["got"]["deep"] = have
	_t = 0.0
	if not got:
		var on: Array = (s["on"] as Array).filter(func(q: String) -> bool: return get_job(q)["photo"])
		if not on.is_empty():
			game.tell("got", ["Nice picture. But it isn't the one he wants."], id)


# ---------------------------------------------------------------- what E does
func targets(from: Vector3) -> Array:
	var out: Array = []
	if from.x < -800.0 or from.x > 800.0:
		return out
	if from.y < -6.0 and Bunker.inside(from):
		out.append(["jobs", null, BOARD])
		return out
	for i in myst.clocks.size():
		if from.distance_to(myst.clocks[i]["at"]) < 6.0:
			out.append(["clock", i, myst.clocks[i]["at"]])
	if from.distance_to(myst.ufo) < 9.0 and not game.st["myst"]["core"]:
		out.append(["core", null, myst.core()])
	if not myst.door.is_empty() and from.distance_to(myst.door["at"]) < 6.0:
		out.append(["knock", null, myst.door["at"] + Vector3(0, 0.25, 0)])
	return out


func describe(t: Dictionary) -> Array:
	match t["kind"]:
		"jobs":
			var n: int = info()["ready"].size()
			return ["Missions" + (": %d to get paid for!" % n if n > 0 else ""), ""]
		"clock": return ["Look at the clock", ""]
		"core": return ["", "take the light out of it"]
		"knock": return ["Knock on the tiny door", ""]
	return ["", ""]


## What to do about the missions you've taken: [title, how, colour, where] for the screen, or [].
func advice(here: Vector3) -> Array:
	var s := info()
	if not s["ready"].is_empty():
		return ["GET PAID FOR YOUR MISSION", "\"%s\" is done. The board's in the bunker." % str(get_job(s["ready"][0])["name"]).capitalize(), preload("res://scripts/game/ui.gd").ACID, BOARD if Bunker.inside(here) else game.hud.lift_at(here)] if not game.shut() else []
	return []


# ---------------------------------------------------------------- what everybody sees
func event(what: String, a: Array) -> void:
	match what:
		"job_on":
			var e := get_job(a[0])
			game.hud.message("MISSION: %s" % e["name"], "good")
			game.hud.note(str(e["how"]), true)
			Sfx.play2d("ui_buy")
		"job_ready":
			game.hud.message("MISSION DONE: %s" % get_job(a[0])["name"], "good")
			game.hud.note("Go back to the man in the mask for your pay", true)
			Sfx.play2d("levelup")
		"job_paid":
			var e := get_job(a[0])
			game.hud.job_done(e)
			Sfx.play2d("victory", -5.0)
		"wound":
			game.hud.message("%s TURNED THE KEY. HE'S STOPPED." % str(a[0]).to_upper(), "good")
			Sfx.play2d("spring", 2.0)


## How to do this one, from where you are now: [what to do, and where to go if there's somewhere].
func hint(id: String, me: Node3D) -> Array:
	var e: Dictionary = get_job(id)
	if not e["photo"]:
		return [str(e["how"])]
	var key: int = me.owned().find("camera") + 1
	if key < 1:
		return [str(e["how"])]
	var cam_ := "Right click looks closer, click takes the picture" if me.held == "camera" else "Press %d for the camera" % key
	if not id in ["snap", "alarm"]:
		return ["%s. %s" % [e["how"], cam_]]
	var here: Vector3 = me.global_position
	var it: Node3D = null                        # the nearest one it could be. (Not a fake tree: that would give it away)
	for f: Node3D in game.foes.values():
		if f.kind == "clockjaw" or (id == "snap" and GD.BEASTS.has(f.kind) and f.visible):
			if it == null or here.distance_to(f.global_position) < here.distance_to(it.global_position):
				it = f
	if it == null:
		return ["%s. %s" % [e["how"], cam_]]
	var near := 50.0 if it.kind == "clockjaw" else 32.0
	var who: String = GD.creature_name(it.kind) if it.kind == "clockjaw" else "Something alive"
	if here.distance_to(it.global_position) < near + 6.0:
		return ["%s is right there. %s" % [who, cam_], it.global_position]
	return ["%s is over there. Sneak closer (C). %s" % [who, cam_], game.world.on_ground(it.global_position + (here - it.global_position).normalized() * near)]
