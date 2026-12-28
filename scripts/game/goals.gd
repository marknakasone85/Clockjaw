extends RefCounted
## Things to try: one of each good thing in the game, so nobody has to find out by accident that there are zip lines. What
## you've done is in Profile.data["tried"], on your own computer. When nothing more important is going on, the top left of the
## screen suggests the next one and says how (next()). L shows the whole list (hud.open_list).

const GD := preload("res://scripts/data/game_data.gd")
const Builds := preload("res://scripts/game/builds.gd")

## [name, what the list says, what the screen says]
const ALL := [
	["hut", "Build a hut", "BUILD A HUT"],
	["shop", "Buy something from the man in the mask", "VISIT THE MAN IN THE MASK"],
	["night", "Sleep through a night", ""],
	["drive", "Drive a buggy or a bike", "GO FOR A DRIVE"],
	["tracks", "Follow tire tracks to the end", "FOLLOW TIRE TRACKS"],
	["mission", "Do a mission for the man in the mask", "DO A MISSION"],
	["treehouse", "Build a tree house", "BUILD A TREE HOUSE"],
	["cave", "Find a cave", "FIND A CAVE"],
	["ore", "Dig up some ore", "DIG FOR ORE"],
	["fly", "Fly with the harpoon gun", "FLY WITH THE HARPOON"],
	["help", "Help somebody who's crashed", "SOMEBODY HAS CRASHED"],
	["upgrade", "Upgrade something", "UPGRADE SOMETHING"],
	["box", "Throw a noise box", "THROW A NOISE BOX"],
	["zip", "Ride a zip line", "RIDE A ZIP LINE"],
	["bridge", "Walk over a bridge", "BUILD A BRIDGE"],
	["plane", "Fix the old plane and fly it", "FIX THE OLD PLANE"],
	["city", "Fly to the dead city", ""],
	["rooftop", "Build on a roof in the city", ""],
	["rescue", "Rescue somebody in the city", ""],
	["ring", "Close the ring round the giant", ""],
	["giant", "Burn the giant, and save the city", "SAVE THE CITY"],
	["mystery", "Find something strange in the forest", ""],
	["mine", "Find the old mine", "FIND THE OLD MINE"],
	["cart", "Ride the mine cart to the end", ""],
	["lake", "Row to the island in the lake", ""],
	["shift", "Switch off the Iron Digger", "END THE SHIFT"],
	["secret", "Learn the whole secret of Clockjaw", ""],
	["escape", "Get away from Clockjaw", ""],
	["beat", "Beat a creature", ""],
	["meet", "Meet five different creatures", ""],
	["day5", "Last until day 5", ""],
	["boss", "Beat The Swallower", ""],
]
const PATIENCE := 100.0           # seconds without getting any nearer to it, and it suggests something else

var game: Node
var now := ""                     # the one it's suggesting
var _t := 0.0
var _best := -1.0e9
var _asked := -9999
var _said: Array = []
var _at := 0.0
var _skipped := {}                # name -> when (ms) you didn't feel like it


static func done(k: String) -> bool:
	return (Profile.data["tried"] as Dictionary).has(k)


static func count() -> int:
	return ALL.filter(func(e: Array) -> bool: return done(e[0])).size()


static func words(k: String) -> String:
	for e: Array in ALL:
		if e[0] == k:
			return e[1]
	return ""


## You've done one! Returns what to say about it ("" = you'd done that before).
static func tick(k: String) -> String:
	if done(k) or words(k) == "":
		return ""
	Profile.data["tried"][k] = true
	Profile.save()
	return "%s: done! %d of %d things to try (L)" % [words(k), count(), ALL.size()]


## What to try now: a line for the screen like hud._advice's, or [] if there's nothing.
func next(me: Node3D, v: Dictionary) -> Array:
	var ms := Time.get_ticks_msec()
	if ms - _asked < 350 and not (now != "" and done(now)) and not Settings.has_arg("test"):          # (three times a second is enough)
		return _said
	_said = _next(me, v, clampf(game.now() - _at, 0.0, 1.0))
	_asked = ms
	_at = game.now()
	return _said


func _next(me: Node3D, v: Dictionary, delta: float) -> Array:
	var could: Array = []
	for e: Array in ALL:
		if e[2] != "" and not done(e[0]):
			var how := _how(e[0], me, v)
			if not how.is_empty():
				could.append([e[0], e[2], how])
	if could.is_empty():
		now = ""
		return []
	var pick: Array = []
	for c: Array in could:
		if c[0] == now:
			pick = c
	if pick.is_empty():
		could.sort_custom(func(a: Array, b: Array) -> bool: return int(_skipped.get(a[0], 0)) < int(_skipped.get(b[0], 0)))          # (the ones you've left alone longest)
		var first := int(_skipped.get(could[0][0], 0))
		for e: Array in ALL:                      # in the order of the list
			for c: Array in could:
				if pick.is_empty() and c[0] == e[0] and int(_skipped.get(c[0], 0)) == first:
					pick = c
		now = pick[0]
		_t = 0.0
		_best = -1.0e9
	var how: Array = pick[2]
	var far: float = me.global_position.distance_to(how[1]) if how.size() > 1 else 0.0
	var got := float(v["pack"]["wood"]) + float(v["pack"]["scrap"]) - far / 6.0 + (3.0 if me.building != "" or me.riding != 0 else 0.0)
	_t += delta
	if got > _best + 0.5:                         # you're getting on with it
		_best = got
		_t = 0.0
	if _t > PATIENCE and could.size() > 1:
		_skipped[now] = int(game.now() * 1000.0) + 1
		now = ""
	return ["TRY THIS: " + pick[1], how[0], Color(0.62, 0.86, 1.0)] + ([how[1]] if how.size() > 1 else [])


## Which cave to send somebody to for this (-1 = none now).
func cave_for(k: String, here: Vector3) -> int:
	var found: Dictionary = game.st["deep"]["found"]
	if k in ["mine", "shift"]:
		if k == "mine" and not (done("ore") or game.st["deep"]["map"]) or k == "shift" and (not done("mine") or int(game.st["deep"]["boss"]) == 2):
			return -1
		return 3
	var best := -1
	for i in 3:
		if (k == "ore") == found.has(i) and (best < 0 or here.distance_to(game.world.caves.caves[i]["door"]) < here.distance_to(game.world.caves.caves[best]["door"])):
			best = i
	return best


func _wood(v: Dictionary, n: int, for_what: String) -> Array:
	return ["Chop wood for %s: %d of %d (press 1 for the axe)" % [for_what, v["pack"]["wood"], n]]


## How to do it from where you are now: [words, (where)], or [] if you can't just now.
func _how(k: String, me: Node3D, v: Dictionary) -> Array:
	var pack: Dictionary = v["pack"]
	var here := me.global_position
	var open_: bool = not game.shut() and float(game.st["hour"]) < GD.SHUT_WARN - 0.7
	var lift: Vector3 = game.hud.lift_at(here)
	var up: Array = game.builds.values().filter(func(b: Dictionary) -> bool: return GD.is_treehouse(b["kind"]))
	up.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return here.distance_squared_to(a["pos"]) < here.distance_squared_to(b["pos"]))
	var inside_: int = game.shelter_at(here)
	var in_tree: bool = inside_ != 0 and GD.is_treehouse(game.builds[inside_]["kind"])
	match k:
		"shop":
			if not open_:
				return []
			if int(pack["scrap"]) >= 14:
				return ["You've got enough scrap. Press the big red button and go down", lift]
			var at: Vector3 = game.hud.nearest_scrap(here)
			return ["Pick up scrap, it glints: %d of 14 for the harpoon gun" % pack["scrap"], at] if at != Vector3.INF else []
		"drive":
			var best := Vector3.INF
			for c: int in game.cars:
				if game.cars[c].driver() == 0 and here.distance_to(game.cars[c].global_position) < minf(150.0, here.distance_to(best)):
					best = game.cars[c].global_position
			return ["Press E next to it. It's fast, but it's loud!", best] if best != Vector3.INF else []
		"tracks", "help":
			if k == "help" and int(pack["medikit"]) == 0:
				return ["Get a medikit first: 7 scrap, from the man in the mask", lift] if int(pack["scrap"]) >= 7 and open_ else []
			var best := Vector3.INF
			for i: int in game.prints.trucks:
				var line: PackedVector3Array = game.world.trucks[i]["trail"]
				if not game.prints.waiting(i) or (k == "help" and game.world.trucks[i]["what"] != "crash"):
					continue
				var from: Vector3 = line[2]
				if game.prints.seen.has(i):          # (you've been on this one: back to where it's nearest, not to where it starts)
					for q in range(2, line.size(), 4):
						if here.distance_squared_to(line[q]) < here.distance_squared_to(from):
							from = line[q]
				if here.distance_to(from) < here.distance_to(best):
					best = from
			return ["They leave the road here and go in between the trees" if k == "tracks" else "Look for smoke. The tire tracks leave the road here", best] if best != Vector3.INF else []
		"treehouse":
			for b: Dictionary in game.builds.values():          # there's a ladder up already
				if b["kind"] == "ladder" and game.house_on(b["tree"]) == 0:
					var n := GD.build_cost("treehouse")
					return ["Stand by the ladder. B, then 2. W and S choose how high, then click", b["pos"]] if int(pack["wood"]) >= n else _wood(v, n, "a tree house")
			var all := GD.build_cost("ladder") + GD.build_cost("treehouse")
			if int(pack["wood"]) < all:
				return _wood(v, all, "a tree house")
			return ["Go right up to a big tree. B, then 1 for a ladder, and click"]
		"fly":
			if "harpoon" in v["guns"]:
				return ["Press %d for the harpoon, aim high up a tree and click" % (me.owned().find("harpoon") + 1)]
			return ["Buy the harpoon gun: 14 scrap, from the man in the mask", lift] if int(pack["scrap"]) >= 14 and open_ else []
		"mission":
			var s: Dictionary = game.st["jobs"]
			if not open_ or not done("shop"):
				return []
			if not (s["on"] as Array).is_empty():
				return game.jobs.hint(s["on"][0], me)
			return ["There's a board with missions in the bunker. Have a look", lift]
		"cave", "ore", "mine", "shift":
			var c := cave_for(k, here)
			if c < 0 or not done("shop") or float(game.st["hour"]) > 16.5:
				return []
			var door: Vector3 = game.world.caves.caves[c]["door"]
			if k == "cave":                       # (they're hard to find: that was the idea. So only roughly where)
				var a := door.x * 1.7 + door.z
				return ["There's one somewhere round here: rocks with a dark hole, and cold mist coming out", game.world.on_ground(door + Vector3(cos(a), 0, sin(a)) * 27.0)]
			if k == "mine" and not game.st["deep"]["map"]:
				return ["The man in the mask sells a map of it: 6 scrap, under Caves", lift] if int(pack["scrap"]) >= 6 and open_ else []
			if not "pick" in v["guns"]:
				return ["Buy a pickaxe: 12 scrap, from the man in the mask", lift] if int(pack["scrap"]) >= 12 and open_ else []
			return [{"ore": "Take your pickaxe down into the cave", "mine": "It's a long way. Take a medikit and flares along", "shift": "At the bottom of the old mine: take ammo and medikits"}[k], door]
		"upgrade":
			return ["The man in the mask makes your things better: look under Upgrade", lift] if int(pack["scrap"]) >= 8 and open_ else []
		"box":
			return ["Press G. Clockjaw goes to the noise instead of to you"] if int(pack["box"]) > 0 else []
		"giant":
			if game.plane == null or not done("plane") or not game.plane.ready_to_fly() or float(game.st["hour"]) > float(GD.PLANE["until"]) - 1.5:
				return []
			return ["Get in the plane and fly to the dead city. Take ammo and medikits along!", game.plane.global_position]
		"plane":
			var pl: Node3D = game.plane
			if pl == null or not done("shop"):
				return []
			var at: Vector3 = pl.global_position
			if pl.ready_to_fly():
				return ["It's ready! Go to the airstrip and get in", at] if float(game.st["hour"]) < float(GD.PLANE["until"]) - 1.0 else []
			var known := false                    # have you been there?
			for i in game.world.places.size():
				known = known or (game.world.places[i]["kind"] == "strip" and game.hud.atlas.found.has(i))
			if not known:
				var last: Dictionary = game.world.trucks[-1]
				var line: PackedVector3Array = last["trail"]
				return ["There's an airstrip in the forest: tire tracks go there from the road", line[2] if last.has("strip") else at]
			var todo: Array = pl.left()
			var need := 99
			var cells := -int(pack.get("battery", 0))          # batteries still to buy
			for e: Array in todo:
				if e[0] == "battery":
					cells += 1
				else:
					need = mini(need, int(GD.PLANE[e[0]]))
			if need < 99:
				if int(pack["scrap"]) >= need:
					return ["Take your scrap to the airstrip: " + pl.to_do(), at]
				var n: int = game.world.trucks.size() - 1
				if n >= 0 and game.world.trucks[n].has("strip") and not n in game.st["loads"]:
					return ["You need %d scrap: there's some in the old truck at the airstrip" % need, game.hud.back_of(game.world.trucks[n])]
				var heap: Vector3 = game.hud.nearest_scrap(here)
				return ["Pick up scrap for the plane: %d of %d" % [pack["scrap"], need], heap] if heap != Vector3.INF else []
			if cells <= 0:
				return ["Take the %s to the plane" % ("battery" if int(pack["battery"]) == 1 else "batteries"), at]
			var cost: int = cells * int(pl._price())          # (both at once: it's a long way)
			if int(pack["scrap"]) >= cost:
				return ["Buy %s from the man in the mask: %d scrap" % ["a battery" if cells == 1 else "two batteries", cost], lift] if open_ else []
			var pile: Vector3 = game.hud.nearest_scrap(here)
			return ["Pick up scrap for %s: %d of %d" % ["a battery" if cells == 1 else "two batteries", pack["scrap"], cost], pile] if pile != Vector3.INF else []
		"zip":
			if up.is_empty():
				return []
			for b: Dictionary in game.builds.values():
				if b.has("wire"):
					return ["Climb up, and press E at the end of the wire", b["ends"][0][0]]
			var n := GD.build_cost("zip")
			if int(pack["wood"]) < n:
				return _wood(v, n, "a zip line")
			return ["B, then 7. Look at the ground a good way off, and click"] if in_tree else ["Climb up into your tree house", up[0]["pos"]]
		"bridge":
			for b: Dictionary in game.builds.values():
				if b.has("line"):
					return ["There's one over there: walk over it", b["line"][0]]
			if up.is_empty() or not done("treehouse"):
				return []
			var near: Array = up.filter(func(b: Dictionary) -> bool: return b != up[0] and Vector2(b["pos"].x - up[0]["pos"].x, b["pos"].z - up[0]["pos"].z).length() < GD.BRIDGE_MAX)
			var n := GD.build_cost("bridge") if not near.is_empty() else GD.build_cost("ladder") + GD.build_cost("treehouse")
			if int(pack["wood"]) < n:
				return _wood(v, n, "a bridge" if not near.is_empty() else "another tree house")
			if near.is_empty():
				return ["Build another tree house, 10 to 20 metres from the first", up[0]["pos"]]
			return ["B, then 5. Look at the other tree house, and click"] if in_tree else ["Climb up into a tree house", up[0]["pos"]]
	return []
