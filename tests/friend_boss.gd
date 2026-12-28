extends "res://tests/climber.gd"
## Two computers and The Swallower, the friend's side.

const Pages := preload("res://scripts/data/book.gd")
const Pal := preload("res://scripts/game/pal.gd")

func run() -> void:
	Profile.data["book"] = {}
	for k: String in Pages.ORDER:
		Profile.data["book"][k] = {"met": 1, "beat": 1, "down": 0, "escape": 0, "gift": 0, "new": false}
	var me: Node3D = game.me
	put(spot(60, 60))
	check("Bigfoot's with you", await until(func() -> bool: return int(game.my()["pal"]) == 0 and game.foes.get(int(game.my()["pal_uid"])) is Pal, 8.0) >= 0.0, game.my()["pal"])
	var p: Node3D = game.foes[int(game.my()["pal_uid"])]
	await until(func() -> bool: return p.global_position.distance_to(me.global_position) < 4.5, 9.0)
	me.climb_pal()
	await wait(0.5)
	var from := me.global_position
	Input.action_press("forward")
	await wait(2.0)
	Input.action_release("forward")
	check("he carries you", me.on_pal and Vector2(me.global_position.x - from.x, me.global_position.z - from.z).length() > 3.0, [me.on_pal, me.global_position.distance_to(from)])
	await press("use")
	await wait(0.6)
	check("and lets you down", not me.on_pal and me.is_on_floor(), me.global_position)
	put(spot(60, 60))
	check("you see The Swallower", await until(func() -> bool: return game.boss() != null, 12.0) >= 0.0)
	b = game.boss()
	check("it's in your book", await until(func() -> bool: return game.hud.book.knows("swallower"), 3.0) >= 0.0)
	check("it comes up out of the ground here too", await until(func() -> bool: return b.mode == Swallower.REAR and b.model.c[0].y - b.global_position.y > 9.0, 8.0) >= 0.0, b.mode)
	check("the harpoon pulls you onto it", await hook_on() >= 0.0, [b.mode, me.hook])
	check("and you can climb it", await climb() >= 0.0, me.grip)
	Input.action_press("fire")
	var held := false
	var t: float = await until(func() -> bool:
		if b.shake > 0:
			Input.action_press("jump")
			held = true
		else:
			Input.action_release("jump")
		return b.stage == 1, 26.0)
	Input.action_release("fire")
	Input.action_release("jump")
	check("chop, hold on, chop: it dives", t >= 0.0, [t, b.hp, b.stage, me.grip])
	check("its health bar's right", absf(b.hp - 66.67) < 1.0, b.hp)
	check("you're thrown clear, above the ground", await until(func() -> bool: return not me.clinging() and me.is_on_floor(), 8.0) >= 0.0, me.global_position)
	check("you've won its head", await until(func() -> bool: return int(game.st["heads"]) == 1, 14.0) >= 0.0)
	check("and learned its secret", await until(func() -> bool: return game.hud.book.secret("swallower"), 2.0) >= 0.0)
	await until(func() -> bool: return game.builds.size() == 1, 5.0)
	var id: int = game.builds.keys()[0]
	put(Builds.world(game.builds[id], Vector3(0.45, 0.4, 3.4)))
	await wait(0.6)
	look_at(Builds.world(game.builds[id], Vector3(0.45, 1.75, 2.05)))
	await wait(0.2)
	await press("use")
	check("you hang it on the hut", await until(func() -> bool: return game.builds[id].get("head", false) and game.builds[id]["node"].has_node("Head"), 5.0) >= 0.0, me.target)
	Profile.data["book"] = {}
	Profile.save()
