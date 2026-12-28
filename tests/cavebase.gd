extends "res://tests/base.gd"
## What the tests of the caves share.

const Caves := preload("res://scripts/game/caves.gd")
const Deep := preload("res://scripts/game/deep.gd")
const Borer := preload("res://scripts/game/borer.gd")

var caves: Caves
var deep: Node


func begin() -> void:
	caves = game.world.caves
	deep = game.deep
	game.st["hour"] = 10.0
	Profile.data["tried"] = {}


func inside(p: Vector2, up := 0.1) -> void:
	put(caves.world(Vector2(caves.nearest_free(p)), up))


func says() -> Array:
	return game.hud._advice(game.my(), game.me)


## Stand near this and look at it, so that E does it.
func at_it(kind: String, arg: Variant, at: Vector3) -> bool:
	for r: float in [1.3, 1.7, 2.2, 2.7]:
		for k in 16:
			var q := Caves.local(at) + Vector2.from_angle(k * TAU / 16.0) * r
			if not caves.open_at(q):
				continue
			put(caves.world(q, 0.1))
			await wait(0.1)
			look_at(at)
			await wait(0.07)
			if game.me.target.get("kind", "") == kind and (arg == null or game.me.target["arg"] == arg):
				return true
	return false


## Hit it with the pickaxe until it's empty. Returns how many swings.
func dig(i: int) -> int:
	if not await at_it("ore", i, caves.ores[i]["pos"] + Vector3(0, 0.35, 0)):
		return -1
	game.me.take("pick")
	await wait(0.4)
	Input.action_press("fire")
	var n := 0
	while not deep.gone(i) and n < 700:
		await get_tree().physics_frame
		n += 1
	Input.action_release("fire")
	await wait(0.7)
	return n if deep.gone(i) else -1


func alone(k: String, q: Vector2) -> Node3D:
	return deep.bring(k, Vector2(caves.nearest_free(q)) if k != "lurker" else q)
