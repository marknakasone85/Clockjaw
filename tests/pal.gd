extends "res://tests/base.gd"
## Knowing all 13 secrets: Bigfoot's your friend, there's a page 14, and a treasure in the forest.

const Pages := preload("res://scripts/data/book.gd")
const Pal := preload("res://scripts/game/pal.gd")

func know(n: int) -> void:
	Profile.data["book"] = {}
	for i in n:
		Profile.data["book"][Pages.ORDER[i]] = {"met": 1, "beat": 1, "down": 0, "escape": 0, "gift": 0, "new": false}


func run() -> void:
	var me: Node3D = game.me
	var v: Dictionary = game.my()
	var book: Control = game.hud.book
	var w: Node3D = game.world
	know(12)
	put(spot(60, 60))
	await wait(2.5)
	check("12 secrets: no friend yet", int(v["pal"]) == -1 and book.order().size() == 13)
	# the hidden place, before you may open it
	var h: Vector3 = w.hidden
	check("the hidden place is far from everything", Vector2(h.x, h.z).length() > 85.0 and w.road_gap(Vector2(h.x, h.z)) > 15.0 and w.places.all(func(p: Dictionary) -> bool: return (p["pos"] as Vector2).distance_to(Vector2(h.x, h.z)) > 30.0), h)
	check("with no trees in the ring", w.trees_near(h, 4.6).is_empty(), w.trees_near(h, 4.6).size())
	put(h + Vector3(0, 0.3, 2.0))
	await wait(0.4)
	look_at(h + Vector3(0, 0.75, 0))
	await wait(0.1)
	check("the chest's locked", me.target.get("kind", "") == "treasure" and str(me.target["text"]).contains("Locked"), me.target)
	await press("use")
	check("and stays shut", game.up(me.id, "gold") == 0)
	# the last secret
	put(spot(60, 60))
	var say: String = book.event("beat", "longlegs", 6)
	check("the last secret says so", say.contains("ALL 13"), say)
	check("there's a page 14", "secret" in book.order() and Profile.data["book"]["secret"]["new"], book.order())
	var t: float = await until(func() -> bool: return int(v["pal"]) == 0, 3.0)
	check("and Bigfoot's your friend", t >= 0.0)
	await wait(0.3)
	var p: Node3D = game.foes.get(int(v["pal_uid"]))
	check("he's here", p != null and p is Pal)
	t = await until(func() -> bool: return p.global_position.distance_to(me.global_position) < 4.5, 9.0)
	check("he comes to you", t >= 0.0, p.global_position.distance_to(me.global_position))
	await press("book")
	check("the book opens on page 14", book.visible and book.order()[book.at] == "secret", book.at)
	await wait(0.3)
	await press("book")
	# wood
	v["pack"]["wood"] = 39
	var tree: int = w.trees_near(me.global_position, 9.0)[0]
	p.rock_t = 99.0
	put(w.tree_pos[tree] + Vector3(1.5, 0.2, 0))
	p.global_position = me.global_position + Vector3(2, 0, 1)
	for i in 5:
		game._budget.clear()
		game.do("chop", tree)
	check("what you can't carry, he does", v["pack"]["wood"] == 40 and int(v["pal"]) >= 4, [v["pack"]["wood"], v["pal"]])
	v["pack"]["wood"] = 4
	v["pal"] = 20
	check("you can build with his wood", game.wood_of(me.id) == 24)
	game._spend_wood(me.id, 10)
	check("yours goes first, then his", v["pack"]["wood"] == 0 and int(v["pal"]) == 14, v["pal"])
	p.global_position = me.global_position + Vector3(1.6, 0, 0)
	await wait(0.3)
	look_at(p.global_position + Vector3(0, 1.5, 0))
	await wait(0.1)
	check("E takes it back", me.target.get("kind", "") == "pal", me.target)
	await press("use")
	check("into your pack", v["pack"]["wood"] == 14 and int(v["pal"]) == 0, [v["pack"]["wood"], v["pal"]])
	# fighting
	put(spot(60, 60))
	p.global_position = spot(62, 60)
	var c: Node3D = game.spawn_foe("crawler", spot(68, 60))
	t = await until(func() -> bool: return not game.foes.has(c.uid) or c.mode == 6, 9.0)
	check("he fights for you", t >= 0.0, [c.mode if is_instance_valid(c) else -1, p.mode])
	check("nothing can hurt him", p.hp > 0.0)
	clear_foes()
	await wait(0.6)
	p = game.foes.get(int(v["pal_uid"]))
	check("he always comes back", p != null and p is Pal)
	p.hp = 5.0
	c = game.spawn_foe("copycat", spot(66, 62))
	t = await until(func() -> bool: return p.mode == Pal.REST, 9.0)
	check("fighting makes him tired", t >= 0.0, [p.mode, p.hp])
	clear_foes()
	fresh()
	await wait(0.5)
	p = game.foes.get(int(v["pal_uid"]))
	put(spot(-120, 90))
	t = await until(func() -> bool: return p.global_position.distance_to(me.global_position) < 24.0, 5.0)
	check("he keeps up with you", t >= 0.0, p.global_position.distance_to(me.global_position))
	# his tricks: rocks
	put(spot(60, 60))
	p.global_position = spot(61, 61)
	p.mode = Pal.FOLLOW
	p.hp = p.max_hp
	p.rock_t = 0.0
	await wait(0.2)
	c = game.spawn_foe("copycat", spot(60 + 13.0, 60))
	c.cry_t = 99.0
	t = await until(func() -> bool: return c.hp < c.max_hp, 5.0)
	check("he throws rocks", t >= 0.0 and p.rock_t > 0.0, [t, c.hp, p.rock_t])
	game.remove_foe(c)
	await wait(0.6)
	# fetch
	var heap := -1
	for i in w.scrap_spots.size():
		if not game.got.has(i) and Vector2(w.scrap_spots[i].x, w.scrap_spots[i].z).length() > 60.0:
			heap = i
			break
	put(w.on_ground(w.scrap_spots[heap] + Vector3(17, 0, 4)) + Vector3(0, 0.1, 0))
	p.global_position = me.global_position + Vector3(1.5, 0, 1)
	p.mode = Pal.FOLLOW
	v["pack"]["scrap"] = 0
	await wait(0.2)
	await press("whistle")
	check("V sends him off for scrap", p.mode == Pal.FETCH and p.heap >= 0, [p.mode, game.hud._note])
	heap = p.heap
	t = await until(func() -> bool: return v["pack"]["scrap"] > 0, 45.0)
	check("and he brings it to you", t >= 0.0 and game.got.has(heap) and v["pack"]["scrap"] >= 3, [t, v["pack"]["scrap"], p.mode])
	# a ride
	await wait(1.8)
	put(spot(60, 60))
	p.global_position = me.global_position + Vector3(1.5, 0, 0)
	p.mode = Pal.FOLLOW
	await wait(0.3)
	look_at(p.global_position + Vector3(0, 1.5, 0))
	await wait(0.1)
	await press("use", 0.9)
	check("hold E, and you're up on his shoulders", me.on_pal, me.target)
	await wait(0.4)
	check("high up", me.global_position.y - w.ground(me.global_position.x, me.global_position.z) > 1.0, me.global_position.y)
	var at := me.global_position
	Input.action_press("forward")
	Input.action_press("sprint")
	await wait(2.5)
	check("he goes where you'd walk, fast", Vector2(me.global_position.x - at.x, me.global_position.z - at.z).length() > 7.0, at.distance_to(me.global_position))
	check("and nobody hears you", me.feet() == "")
	Input.action_release("forward")
	Input.action_release("sprint")
	await press("use")
	await wait(0.8)
	check("E gets you down", not me.on_pal and me.is_on_floor())
	Settings.args.erase("no-foes")
	game.st["day"] = 3
	for i in 12:
		game._stock(false)
	Settings.args["no-foes"] = "1"
	check("the wild one isn't about as well", not game.foes.values().any(func(f: Node3D) -> bool: return f.kind == "bigfoot"))
	for uid: int in game.foes.keys():
		if not game.foes[uid] is Pal:
			game.remove_foe(game.foes[uid])
	# the treasure
	put(h + Vector3(0, 0.3, 2.0))
	await wait(0.4)
	look_at(h + Vector3(0, 0.75, 0))
	await wait(0.1)
	v["pack"]["scrap"] = 0
	check("now the chest opens", str(me.target.get("text", "")).begins_with("Open"), me.target)
	await press("use")
	await wait(0.2)
	check("there's a golden axe in it, and scrap", game.up(me.id, "gold") == 1 and v["pack"]["scrap"] == 100, v["pack"])
	check("it's in your hands", me.held == "axe" and str(me._gun_node.get_meta("id")).begins_with("axe1"), me.held)
	await press("use")
	check("only once", v["pack"]["scrap"] == 100)
	tree = w.trees_near(h, 14.0)[0]
	put(w.tree_pos[tree] + Vector3(1.5, 0.2, 0))
	game._budget.clear()
	game.do("chop", tree)
	check("one chop, one tree", w.cut.has(tree))
	game._save()
	var d: Dictionary = Profile.read_save()
	var mine: Dictionary = d["who"].values()[0]["vit"]
	check("it's all saved", int(mine["pal"]) >= 0 and mine["ups"]["gold"] == 1)
	Profile.data["book"] = {}
	Profile.save()
