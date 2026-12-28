extends "res://tests/base.gd"
## How much of the computer's time each kind of creature takes (game code only, no window).

func ms(sec := 1.5) -> float:
	var t0 := Time.get_ticks_usec()
	await wait(sec)
	return (Time.get_ticks_usec() - t0) / 1000.0 / (sec * 60.0)


func run() -> void:
	put(spot(60, 60))
	await wait(1.0)
	var none: float = await ms()
	print("COST nobody about: %.2f ms a frame" % none)
	Settings.small_map = false
	print("COST without the small map: %.2f ms a frame" % await ms())
	Settings.small_map = true
	game.hud.face.visible = false
	print("COST without the rest of the screen: %.2f ms a frame" % await ms())
	game.hud.face.visible = true
	if Settings.has_arg("short"):
		return
	for k: String in ["clockjaw", "faker"] + GD.BEASTS.keys():
		var made: Array = []
		for i in 4:
			var f: Node3D = game.spawn_foe(k, spot(60 + 18 * cos(i * 1.6), 60 + 18 * sin(i * 1.6), 0.1))
			made.append(f)
		await wait(0.4)
		fresh()
		var t: float = await ms(1.0)
		print("COST %-10s %.2f ms each" % [k, (t - none) / 4.0])
		for uid: int in game.foes.keys():
			game.remove_foe(game.foes[uid])
		fresh()
		game.st["over"] = false
		put(spot(60, 60))
