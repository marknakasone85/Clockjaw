extends "res://tests/base.gd"
## Things to try: what the screen suggests and when, ticking them off, the list (L), and the small lines underneath.

const Goals := preload("res://scripts/game/goals.gd")

func says() -> Array:
	return game.hud._advice(game.my(), game.me)


func run() -> void:
	Profile.data["tried"] = {}
	Profile.data["book"] = {}
	Settings.goals = true
	var me: Node3D = game.me
	var v: Dictionary = game.my()
	v["pack"] = {"wood": 0, "scrap": 0, "medikit": 1, "box": 1, "flare": 2}
	put(spot(0, 40))
	await wait(0.6)
	check("first of all: wood for a hut", str(says()[0]).contains("CHOP"), says())
	game.tell("built", [spot(20, 20), "hut"])
	var hut: int = game.add_build("hut", spot(26, 32, 0.0), 0.0, -1)
	check("a hut: ticked off, and it says so", Goals.done("hut") and str(game.hud._book_note[0]).contains("1 of %d" % Goals.ALL.size()), game.hud._book_note)
	var a := says()
	check("then scrap for something to buy, and where it is", str(a[0]).begins_with("TRY THIS") and game.hud.goals.now == "shop" and a.size() == 4, a)
	v["pack"]["scrap"] = 14
	a = says()
	check("enough: to the elevator's door", (a[3] as Vector3).distance_to(Vector3(0, 0, 3.6)) < 0.1, a)
	put(Vector3(0, 0.1, 3.0))
	check("and then onto it", (says()[3] as Vector3).z < 1.5, says())
	game.hud.tried("shop")
	put(spot(0, 40))
	v["pack"]["scrap"] = 0
	check("then something else", game.hud.goals.now != "shop" or str(says()[0]) != "" and game.hud.goals.now != "shop", [says(), game.hud.goals.now])
	# every suggestion can be reached, one after the other, and each says how
	var seen := {}
	var bare: Array = []
	v["guns"] = ["pistol", "harpoon"]
	v["pack"] = {"wood": 40, "scrap": 20, "medikit": 1, "box": 1, "flare": 1}
	var tree := -1
	for id: int in game.world.trees_near(Vector3(0, 0, 60), 50.0):
		if game.world.holds(id):
			tree = id
			break
	game.add_build("ladder", game.world.tree_pos[tree], 0.0, tree)
	game.add_build("treehouse", game.world.tree_pos[tree], 0.0, tree)
	for i in 14:
		put(spot(-70, 90))
		await wait(0.1)
		a = says()
		if not str(a[0]).begins_with("TRY THIS"):
			break
		seen[game.hud.goals.now] = a[1]
		if str(a[1]).length() < 12 or str(a[1]).length() > 82:
			bare.append(a[1])
		game.hud.tried(game.hud.goals.now)
	check("nine more, each with how to do it", seen.size() >= 9 and bare.is_empty(), [seen.keys(), bare])
	check("and when there's nothing left to suggest, there's still something to do", str(says()[0]) != "" and not str(says()[0]).begins_with("TRY"), says())
	# leave one alone for long enough and it suggests another
	Profile.data["tried"] = {"hut": true}
	put(spot(-70, 90))
	v["pack"]["scrap"] = 0
	says()
	var first: String = game.hud.goals.now
	var other := ""
	for i in 130:
		await wait(1.0)
		says()
		if game.hud.goals.now != first and game.hud.goals.now != "":
			other = game.hud.goals.now
			break
	check("don't feel like it? it suggests something else", other != "", [first, other])
	# the list
	await press("list")
	await wait(0.2)
	check("L opens the list", game.hud.panel_kind == "list", game.hud.panel_kind)
	await press("list")
	await wait(0.2)
	check("and closes it", game.hud.panel_kind == "" and not me.busy, game.hud.panel_kind)
	Settings.goals = false
	check("they can be switched off", not str(says()[0]).begins_with("TRY"), says())
	Settings.goals = true
	# danger comes first, and the line doesn't flicker
	var s: Node3D = game.spawn_foe("clockjaw", spot(me.global_position.x + 50, me.global_position.z))
	s.wait = 999.0
	s.next_call = 999.0
	await wait(0.2)
	a = says()
	check("Clockjaw a good way off: a small line, and you carry on", str(a[0]).begins_with("TRY") and str(game.hud._asides(v, me)).contains("Clockjaw"), [a[0], game.hud._asides(v, me)])
	var turns := 0
	var last := ""
	for i in 60:                                 # it stands at the edge of "close", swaying
		s.global_position = me.global_position + Vector3(25.0 + 2.5 * sin(i * 0.9), 0, 0)
		var t: String = says()[0]
		if t != last:
			turns += 1
		last = t
		await wait(0.05)
	check("near: it says so once, and doesn't flicker", last.contains("CLOSE") and turns <= 2, [last, turns])
	game.remove_foe(s)
	# it'll be dark soon
	game.st["hour"] = 18.2
	check("it tells you when it's nearly dark", str(game.hud._asides(v, me)).contains("dark soon"), game.hud._asides(v, me))
	game.st["hour"] = 12.0
	v["pack"]["wood"] = game.pack_max(me.id, "wood")
	check("and when your pack's full", str(game.hud._asides(v, me)).contains("full"), game.hud._asides(v, me))
	check("(only two at a time)", game.hud._asides(v, me).size() <= 2)
	# kept on this computer, not in the forest
	Profile.data["tried"] = {}
	game.hud.tried("zip")
	var f := FileAccess.open(Profile.path, FileAccess.READ)
	check("what you've done is kept", str(f.get_as_text()).contains("\"zip\": true"))
	check("the hut's still there", game.builds.has(hut))
