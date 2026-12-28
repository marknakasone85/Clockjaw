extends "res://tests/base.gd"
## The Stranger: it waves, it has no face, it swallows you, and one hit makes it let go.

const Beast := preload("res://scripts/game/beast.gd")
const Pages := preload("res://scripts/game/book.gd")

func run() -> void:
	seed(11)
	Profile.data["book"] = {}
	var me: Node3D = game.me
	var v: Dictionary = game.my()
	var at := Vector3.ZERO
	for i in 900:                              # somewhere with nothing in between
		var a := i * 0.7
		var q := Vector3(cos(a), 0, sin(a)) * (30.0 + i * 0.1)
		if (game.world.trees_near(q + Vector3(0, 0, -8), 9.0) as Array).is_empty() and game.world.slope(q.x, q.z).y > 0.97:
			at = game.world.on_ground(q)
			break
	check("a clearing", at != Vector3.ZERO, at)
	put(at + Vector3(0, 0.1, 0))
	me.yaw = 0.0
	var s: Node3D = game.spawn_foe("stranger", spot(at.x, at.z - 15, 0.1))
	s.cry_t = 0.5
	await wait(0.8)
	check("somebody's there, waving", s.mode == Beast.CALM and s.flags & 2 != 0, [s.mode, s.flags])
	await wait(0.2)
	var small := str(game.hud._asides(v, me))
	check("a small line says so, and doesn't say what it is", (small.contains("Somebody") or small.contains("person")) and not small.contains("Stranger"), small)
	game.hud.atlas._look()
	check("nor does the map", not game.hud.atlas.seen.has(s.uid) and not Pages.knows("stranger"))
	await wait(6.0)
	check("from there it only waves", s.mode == Beast.CALM, s.mode)
	put(spot(at.x, at.z - 7.5))
	var t: float = await until(func() -> bool: return s.mode == Beast.WIND, 2.0)
	check("go closer and its face opens", t >= 0.0, s.mode)
	await wait(0.9)
	check("wide open", s.model._open > 0.8, s.model._open)
	check("now you know what it is", game.st["met"].has("stranger") and Pages.knows("stranger") and Pages.order().has("stranger") and Pages.Book.ORDER.size() == 13)
	t = await until(func() -> bool: return int(v["held"]) == s.uid, 8.0)
	check("it's got you", t >= 0.0 and me.held_by() == s, [v["held"], s.mode])
	await wait(0.6)
	var f := Vector3(-sin(me.yaw), 0, -cos(me.yaw))
	check("you're looking right at it", f.dot(((s.global_position - me.global_position) * Vector3(1, 0, 1)).normalized()) > 0.93)
	check("and the screen says what to do", str(game.hud._advice(v, me)[0]).contains("SWALLOWING"), game.hud._advice(v, me))
	var was: Vector3 = me.global_position
	Input.action_press("back")
	Input.action_press("sprint")
	await wait(0.6)
	Input.action_release("back")
	Input.action_release("sprint")
	check("you can't just walk away", me.global_position.distance_to(was) < 1.0 and v["hp"] < 100.0, [me.global_position.distance_to(was), v["hp"]])
	me.take("axe")
	await wait(0.3)
	look_at(s.global_position + Vector3(0, 1.2, 0))
	var hp: float = s.hp
	await press("fire", 0.5)
	await wait(0.3)
	check("one swing of the axe and it lets go", int(v["held"]) == 0 and s.hp < hp and s.mode != Beast.SPECIAL, [v["held"], s.hp, s.mode])
	var blows := 1
	while s.hp > 0.0 and blows < 8:
		look_at(s.global_position + Vector3(0, 1.2, 0))
		await press("fire", 0.6)
		blows += 1
	check("it's easy to kill", s.mode == Beast.DOWN and blows <= 5, [blows, s.hp])
	check("that's its secret learned", Pages.secret("stranger"))
	check("and it had some scrap", game.bags.size() >= 1)
	await wait(4.0)
	# do nothing and it lets you go by itself in the end, unless you've nothing left
	fresh()
	clear_foes()
	put(at + Vector3(0, 0.1, 0))
	s = game.spawn_foe("stranger", spot(at.x, at.z - 5, 0.1))
	t = await until(func() -> bool: return int(v["held"]) != 0, 9.0)
	t = await until(func() -> bool: return int(v["held"]) == 0, 9.0)
	check("on its own it lets go after a while", t > 3.0 and v["hp"] > 30.0 and not v["dead"], [t, v["hp"]])
	fresh()
	v["hp"] = 8.0
	s._be(Beast.HUNT, 5.0)
	s.hit_t = 0.0
	put(s.global_position + Vector3(0, 0.1, 2.0))
	t = await until(func() -> bool: return v["dead"], 9.0)
	check("or it swallows you", t >= 0.0 and int(v["held"]) == 0 and game.killers.has("stranger"), [v["held"], game.killers])
	await wait(0.3)
	check("and you see it happen", game.death != null and game.death.kind == "stranger")
	fresh()
	if game.death:
		game.death.stop()
	clear_foes()
	# up in a tree house it can't
	var tree := -1
	for id: int in game.world.trees_near(at, 60.0):
		if game.world.holds(id):
			tree = id
			break
	var h: int = game.add_build("treehouse", game.world.tree_pos[tree], 0.4, tree, {}, [], 3.0)
	put(Builds.place(game.builds[h], Vector3(1.0, 0.1, 0.0)))
	s = game.spawn_foe("stranger", game.world.on_ground(game.world.tree_pos[tree] + Vector3(4, 0, 0)))
	await wait(5.0)
	check("up in a tree house, even a low one, it can't get you", v["hp"] == 100.0 and int(v["held"]) == 0, [v["hp"], s.mode])
	check("it comes out in the daytime from the first day", int(GD.BEASTS["stranger"]["from"]) == 1 and not GD.BEASTS["stranger"]["night"])
