extends "res://tests/base.gd"
## Getting onto The Swallower and up to the glowing spot, with the real buttons.

const Swallower := preload("res://scripts/game/swallower.gd")
var b: Node3D

func hook_on() -> float:
	var me: Node3D = game.me
	me.take("harpoon")
	await wait(0.4)
	for i in 6:
		look_at(b.model.c[8 + i])
		await wait(0.1)
		await press("fire")
		if me.hook.has("foe") or me.clinging():
			break
		await wait(0.9)
	return await until(func() -> bool: return me.clinging(), 4.0)


func climb() -> float:
	Input.action_press("forward")
	var t: float = await until(func() -> bool:
		if b.shake > 0:
			Input.action_press("jump")
		else:
			Input.action_release("jump")
		return game.me.at_spot(), 16.0)
	Input.action_release("forward")
	return t
