extends "res://tests/base.gd"
## Two computers and the old plane, the friend's side.

func hands_on(kind: String, i: int, sec: float) -> void:
	var at: Vector3 = game.plane.spot(kind, i)
	var out: Vector3 = (at - game.plane.global_position) * Vector3(1, 0, 1)
	for r: float in [1.3, 1.7, 2.1]:
		for k: float in [0.0, 0.6, -0.6, 1.2, -1.2, 2.2, -2.2]:
			put(game.world.on_ground(at + out.normalized().rotated(Vector3.UP, k) * r) + Vector3(0, 0.08, 0))
			await wait(0.12)
			look_at(at)
			await wait(0.08)
			if game.me.target.get("kind", "") == kind:
				await press("use", sec)
				return


func run() -> void:
	var me: Node3D = game.me
	var pl: Node3D = game.plane
	var s := func() -> Dictionary: return game.st["plane"]
	check("the plane's in the same place here", pl != null and pl.global_position.distance_to(game.world.strip["plane"]) < 0.1)
	check("and just as broken", await until(func() -> bool: return pl.to_do() == "1 hole, 1 engine and 1 battery to go", 10.0) >= 0.0, pl.to_do())
	await until(func() -> bool: return int(game.my()["pack"].get("battery", 0)) == 1, 6.0)
	await hands_on("patch", 2, 2.3)
	check("you patch the hole", await until(func() -> bool: return int(s.call()["holes"][2]) == 1, 3.0) >= 0.0, me.target)
	await hands_on("engine", 1, 3.6)
	check("and fix the engine", await until(func() -> bool: return int(s.call()["eng"][1]) == 1, 3.0) >= 0.0, me.target)
	await hands_on("battery", 0, 0.1)
	check("and put the battery in", await until(func() -> bool: return pl.ready_to_fly(), 3.0) >= 0.0, me.target)
	await hands_on("board", 0, 0.1)
	check("you're in the pilot's seat", await until(func() -> bool: return me.riding == pl.RIDE and me.seat == 0, 3.0) >= 0.0)
	await wait(0.4)
	await press("jump")
	check("the engines run", await until(func() -> bool: return int(s.call()["mode"]) == 1 and pl.model.spin[0] > 0.4, 8.0) >= 0.0, pl.model.spin)
	check("the screen says who you're waiting for", str(game.hud._advice(game.my(), me)[0]).contains("BOSS"), game.hud._advice(game.my(), me))
	check("off it goes", await until(func() -> bool: return int(s.call()["mode"]) == 2 and pl.scene(), 24.0) >= 0.0)
	await wait(5.0)
	check("the same time in the flight as at the host's", absf(pl.t - float(s.call()["t"]) - 0.5) < 1.2, [pl.t, s.call()["t"]])
	await wait(4.0)
	check("you're in the air", pl.global_position.y - game.world.ground(pl.global_position.x, pl.global_position.z) > 6.0, pl.global_position)
	await press("jump")
	check("skipping needs you both", await until(func() -> bool: return int(s.call()["skip"]) == 1, 3.0) >= 0.0 and int(s.call()["mode"]) == 2, s.call()["skip"])
	check("landed", await until(func() -> bool: return int(s.call()["mode"]) == 0 and me.riding == 0, 12.0) >= 0.0)
	await wait(1.0)
	check("by the plane, on the ground", me.global_position.distance_to(pl.global_position) < 7.0 and me.is_on_floor(), me.global_position)
	check("ticked off here too", preload("res://scripts/game/goals.gd").done("plane"))
	await wait(1.5)
	await hands_on("board", 0, 0.1)
	check("in once more", await until(func() -> bool: return me.riding == pl.RIDE, 4.0) >= 0.0)
	await wait(1.0)
