extends "res://tests/base.gd"
## Can you get stuck in the map, the book or a menu? Presses keys at random while things happen to you (hit, down, revived,
## spat out, thrown out of the bunker, asleep, morning, in the buggy), and now and then checks you can get back to the
## game with Esc and walk. tests/menus.sh

const KEYS := ["map", "book", "list", "menu", "use", "build", "help", "heal", "box", "flare", "slot1", "slot2", "slot3", "slot6", "slot7", "forward", "back", "reload", "right", "left", "next", "prev", "jump", "crouch", "fire", "aim", "light", "ping", "seat", "whistle", "goggles", "wind", "slot9"]
var last: Array = []

func happen() -> String:
	var me: Node3D = game.me
	var v: Dictionary = game.my()
	if int(v["pal"]) >= 0 and randf() < 0.15:
		me.climb_pal()
		return "on his shoulders"
	match randi() % 13:
		0:
			game.hurt_person(me, 30.0, me.global_position + Vector3(3, 0, 0), "a test")
			return "hit"
		1:
			v["pack"]["medikit"] = 2
			game.hurt_person(me, 999.0, me.global_position + Vector3(3, 0, 0), "a test")
			return "down"
		2:
			if v["dead"]:
				game._raise(me.id)
			return "revived"
		3:
			game.tell("spat", [spot(randf_range(-90, 90), randf_range(-90, 90)), Vector3(3, 5, 0)], me.id)
			return "spat out"
		4:
			game.tell("thrown", [game.world.on_ground(GD.START)], me.id)
			return "thrown out"
		5:
			put(Vector3(0, -13.8, 5.4))
			return "in the bunker"
		6:
			game.do("ride", 1 if randf() < 0.5 else 2)
			return "ride"
		7:
			put(game.cars[1].global_position + Vector3(1.5, 0.3, 0))
			return "by the buggy"
		8:
			var id: int = game.builds.keys()[0]
			put(Builds.world(game.builds[id], Vector3(0.3, 0.3, 0.2)))
			look_at(Builds.world(game.builds[id], Vector3(-1.1, 0.6, -0.4)))
			game.st["hour"] = [12.0, 21.0].pick_random()
			return "in the hut"
		9:
			game.do("bed", game.builds.keys()[0])
			return "bed"
		10:
			game.tell("morning", [2, false])
			return "morning"
		11:
			(game.hud.open_shop if randf() < 0.5 else game.hud.open_jobs).call()
			return "shop"
		_:
			game.hud.open_chest(game.builds.keys()[0])
			return "chest"


func run() -> void:
	seed(int(Settings.arg("seed")))
	var me: Node3D = game.me
	var v: Dictionary = game.my()
	var hud: CanvasLayer = game.hud
	var q := Vector3.ZERO
	for i in 3000:
		q = Vector3(cos(i * 0.7), 0, sin(i * 0.7)) * (18.0 + i * 0.03)
		if game.cant_build("hut", q, 0.0, -1) == "":
			break
	q.y = game.hut_height("hut", q, 0.0)
	game.add_build("hut", q, 0.0, -1)
	v["guns"] = ["pistol", "harpoon"]
	if int(Settings.arg("seed")) % 2 == 0:
		v["pal"] = 5
	var stuck := 0
	var opened := {}
	for round_ in 130:
		last.clear()
		for n in randi_range(3, 11):
			if randf() < 0.24:
				last.append(happen())
			else:
				var k: String = KEYS.pick_random() if randf() < 0.55 else ["map", "book", "menu", "use"].pick_random()
				last.append(k)
				await press(k, [0.03, 0.08, 0.3].pick_random())
			if hud.atlas.big:
				opened["map"] = int(opened.get("map", 0)) + 1
			if hud.book.visible:
				opened["book"] = int(opened.get("book", 0)) + 1
			if hud.panel:
				opened[hud.panel_kind] = int(opened.get(hud.panel_kind, 0)) + 1
			if hud.atlas.big and hud.book.visible:
				last.append("BOTH OPEN")
			await wait([0.02, 0.1, 0.4].pick_random())
		if game.st["over"]:
			break
		# back to the game: Esc closes whatever's open. Three times must always be enough.
		var tries := 0
		while (hud.atlas.big or hud.book.visible or hud.panel != null or get_tree().paused) and tries < 4:
			await press("menu")
			await wait(0.1)
			tries += 1
		var why := ""
		if tries > 2 or hud.atlas.big or hud.book.visible or hud.panel != null:
			why = "couldn't close it (%d times Esc, map %s, book %s, panel %s)" % [tries, hud.atlas.big, hud.book.visible, hud.panel_kind]
		elif get_tree().paused:
			why = "the game's still paused"
		elif me.busy:
			why = "nothing's open but you can't move"
		if v["dead"]:
			game._raise(me.id)
		v["bed"] = 0
		if me.riding != 0:
			game.do("leave")
			await wait(0.3)
		if me.building != "":
			await press("build")
			if me.building != "":
				why = "can't stop building"
		if me.riding != 0:
			why = "can't get out of the buggy"
		me.on_pal = false
		put(spot(40, 60))
		me.drop_rope()
		await wait(0.4)
		var at := me.global_position
		me.yaw = randf() * TAU
		await press("forward", 1.0)
		if at.distance_to(me.global_position) < 0.8:
			me.yaw += 2.0
			await press("forward", 1.0)
		if at.distance_to(me.global_position) < 0.8 and why == "":
			why = "you can't walk (busy %s, paused %s, crouched %s, hook %s)" % [me.busy, get_tree().paused, me.crouched, me.hook]
		if why != "":
			stuck += 1
			if stuck <= 6:
				print("MENU %s, after %s" % [why, ", ".join(last)])
			hud.close_panel()
			if hud.atlas.big:
				hud.atlas.close()
			hud.book.close()
			me.busy = false
			get_tree().paused = false
		fresh()
	print("FACT seed %s: %d times stuck in a menu; what was open: %s" % [Settings.arg("seed"), stuck, opened])
