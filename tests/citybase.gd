extends "res://tests/base.gd"
## What the tests of the dead city share: getting there without the plane, standing next to things, using them.

const City := preload("res://scripts/game/city.gd")
const Zombie := preload("res://scripts/game/zombie.gd")
const Giant := preload("res://scripts/game/giant.gd")
const Roofs := preload("res://scripts/game/roofs.gd")

var city: City
var life: Node


## Everybody's in the city, just like after the flight.
func go_there(hour := 10.0) -> void:
	city = game.world.city
	life = game.life
	game.st["hour"] = hour
	game.st["plane"].merge({"holes": [1, 1, 1, 1, 1], "eng": [1, 1], "bat": 2}, true)
	Profile.data["tried"] = {"hut": true, "shop": true, "plane": true}
	game.st["place"] = 1
	game.arrive()
	put(game.plane.beside(0) + Vector3(0, 0.1, 0))
	await wait(0.5)


func giant() -> Node3D:
	if life.giant() == null:
		var g: Node3D = game.spawn_foe("giant", City.world(City.SQUARE))
		g.mode = Giant.SLEEP
	return life.giant()


## Stand by it, look at it: does E do this?
func at_it(kind: String, arg: Variant, at: Vector3, floor_y := 0.0) -> bool:
	for r: float in [1.2, 1.6, 2.1]:
		for k in 12:
			var p := at + Vector3(cos(k * TAU / 12.0), 0, sin(k * TAU / 12.0)) * r
			p.y = floor_y + 0.08
			var q := PhysicsShapeQueryParameters3D.new()
			var sh := CapsuleShape3D.new()
			sh.radius = 0.3
			sh.height = 1.75
			q.shape = sh
			q.transform = Transform3D(Basis.IDENTITY, p + Vector3(0, 0.95, 0))
			q.collision_mask = 1 | 16
			if not game.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
				continue
			put(p)
			await wait(0.1)
			for e: Array in life.targets(game.me.cam.global_position):
				if e[0] == kind and (arg == null or typeof(e[1]) != typeof(arg) or e[1] == arg):
					look_at(e[2])
			await wait(0.08)
			if game.me.target.get("kind", "") == kind and (arg == null or game.me.target["arg"] == arg):
				return true
	return false


func says() -> Array:
	return game.hud._advice(game.my(), game.me)


## Up this ladder with the real keys. True if you're standing on top.
func climb(l: Dictionary, sec := 14.0) -> bool:
	var foot := Builds.world(l, Vector3(0, 0, 1.5))
	put(Vector3(foot.x, 0.1, foot.z))
	await wait(0.2)
	game.me.yaw = l["yaw"]
	game.me.pitch = 0.2
	Input.action_press("forward")
	var ok: float = await until(func() -> bool: return game.me.global_position.y > float(l["high"]) - 0.1 and game.me.is_on_floor() and game.me.climbing == 0, sec)
	Input.action_release("forward")
	await wait(0.2)
	return ok >= 0.0
