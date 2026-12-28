extends "res://tests/base.gd"
## The creature book: how it fills in, that it's kept, and that every page can be read.

const Pages := preload("res://scripts/data/book.gd")

func page(k: String) -> Dictionary:
	return Profile.data["book"].get(k, {})


func run() -> void:
	Profile.data["book"] = {}
	var me: Node3D = game.me
	var v: Dictionary = game.my()
	var book: Control = game.hud.book
	check("every creature has a page", Pages.PAGES.has("swallower") and Pages.ORDER.size() == 13 and GD.BEASTS.keys().all(func(k: String) -> bool: return (k in Pages.ORDER or k in ["stranger", "zombie", "giant"] or GD.BEASTS[k].get("cave", false)) and Pages.PAGES.has(k)))
	check("day or night, and from which day, is right on every page", GD.BEASTS.keys().all(func(k: String) -> bool:
		var w: String = Pages.PAGES[k]["when"]
		if GD.BEASTS[k].get("city", false):
			return w.contains("dead city")
		if GD.BEASTS[k].get("cave", false):
			return w.contains("mine") or w.contains("cave")
		return w.contains("day %d" % GD.BEASTS[k]["from"]) and w.begins_with("At night" if GD.BEASTS[k]["night"] else "In the daytime")))
	check("it knows who hit you", Pages.kind_of("Clockjaw", GD.BEASTS) == "clockjaw" and Pages.kind_of("a fake tree", GD.BEASTS) == "faker" and GD.BEASTS.keys().all(func(k: String) -> bool: return Pages.kind_of(GD.BEASTS[k]["by"], GD.BEASTS) == k) and Pages.kind_of("a test", GD.BEASTS) == "")
	# seeing one is meeting it
	var at := spot(70, 60)
	put(at)
	game.st["hour"] = 12.0
	var b: Node3D = game.spawn_foe("bigfoot", spot(at.x, at.z - 11, 0.1))
	b.left = 99.0
	me.yaw = PI
	await wait(1.0)
	check("behind your back doesn't count", not page("bigfoot").has("met"), page("bigfoot"))
	look_at(b.global_position + Vector3(0, 1.6, 0))
	check("seeing Bigfoot fills in his page", await until(func() -> bool: return page("bigfoot").has("met"), 2.0) >= 0.0, page("bigfoot"))
	check("the screen says so", str(game.hud._book_note[0]).contains("Bigfoot"), game.hud._book_note)
	check("his secret isn't known yet", not book.secret("bigfoot") and book.unread() == 1)
	# reading
	await press("book")
	check("J opens it on the new page", book.visible and Pages.ORDER[book.at] == "bigfoot", book.at)
	check("on your own, the forest waits", get_tree().paused and me.busy)
	check("and now it's been read", book.unread() == 0)
	await press("right")
	check("you can turn the page", Pages.ORDER[book.at] == Pages.ORDER[Pages.ORDER.find("bigfoot") + 1], book.at)
	await press("map")
	check("the map stays folded", not game.hud.atlas.big)
	await press("menu")
	check("Esc shuts it", not book.visible and not get_tree().paused and not me.busy and game.hud.panel == null)
	# every page, met and not met
	book.open("clockjaw")
	for i in Pages.ORDER.size():
		await wait(0.12)
		book.flip(1)
	check("every black page opens", book.at == 0 and not book.knows("clockjaw"), book.at)
	book.close()
	# being nice
	game.st["met"]["bigfoot"] = 2
	game.st["day"] = 3
	game.add_build("hut", spot(40, 40, 0.3), 0.0, -1)
	for i in 40:
		game._gift()
	check("a present teaches you Bigfoot's secret", book.secret("bigfoot") and int(page("bigfoot")["gift"]) > 0, page("bigfoot"))
	b.take_hit(5.0, me.global_position, 1)
	var before := int(page("bigfoot")["gift"])
	for i in 40:
		game._gift()
	check("hurt him once and there are no more presents", int(page("bigfoot")["gift"]) == before)
	clear_foes()
	fresh()
	# beating one, being beaten, getting away
	var c: Node3D = game.spawn_foe("crawler", spot(at.x + 14, at.z, 0.1))
	c.take_hit(999.0, me.global_position, 1)
	await wait(0.2)
	check("beating one teaches you its secret", int(page("crawler").get("beat", 0)) == 1 and book.secret("crawler"), page("crawler"))
	clear_foes()
	var w: Node3D = game.spawn_foe("bonehowl", spot(at.x + 30, at.z, 0.1))
	game.met("bonehowl")
	await wait(0.1)
	check("hearing of one fills in its page", book.knows("bonehowl") and not book.secret("bonehowl"))
	game._stock(false)
	await wait(0.1)
	check("lasting until morning teaches you its secret", w.leaving and book.secret("bonehowl"), page("bonehowl"))
	clear_foes()
	put(at)
	var s: Node3D = game.spawn_foe("clockjaw", spot(at.x + 40, at.z, 0.0))
	s.heard_at = me.global_position
	s._chase()
	s._leave()
	check("getting away from Clockjaw counts", int(page("clockjaw").get("escape", 0)) == 1, page("clockjaw"))
	s._leave()
	check("but only once a chase", int(page("clockjaw")["escape"]) == 1)
	clear_foes()
	game.hurt_person(me, 999.0, Vector3.ZERO, "the Stag")
	await wait(0.2)
	check("it writes down what got you", int(page("stag").get("down", 0)) == 1 and not book.secret("stag"), page("stag"))
	await press("book")
	check("you can't read while you're down", not book.visible)
	# kept
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(Profile.path))
	check("it's saved with you, not with the forest", d is Dictionary and d["book"].size() == Profile.data["book"].size() and d["book"].size() == 5, d["book"].keys())
	Profile.data["book"] = {}
	Profile._ready()
	check("and it's still there next time", book.secret("crawler") and book.met_count() == 5)
	# every page filled in
	for k: String in Pages.ORDER:
		Profile.data["book"][k] = {"met": 12, "beat": 3, "down": 2, "escape": 11, "gift": 2, "new": false}
	fresh()
	game.hud.close_panel()
	book.open("clockjaw")
	var long := ""
	for k: String in Pages.ORDER:
		await wait(0.12)
		if book.model_kind() != k:
			long += k + " "
		book.flip(1)
	check("every page opens with its own creature", long == "", long)
	book.close()
	Profile.data["book"] = {}
	Profile.save()
