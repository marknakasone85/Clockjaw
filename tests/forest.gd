extends "res://tests/base.gd"
## What the forest is like, in one line: two versions that print the same line made the same forest. (See oldsave.gd.)

static func say(w: Node3D) -> void:
	var h := PackedFloat32Array()
	for i in 90:
		for j in 90:
			h.append(snappedf(w.ground(i * 4.8 - 216.0, j * 4.8 - 216.0), 0.001))
	var t := PackedVector3Array()
	for p: Vector3 in w.tree_pos:
		t.append(p.snapped(Vector3.ONE * 0.001))
	var s: Array = w.scrap_spots.map(func(p: Vector3) -> Vector3: return p.snapped(Vector3.ONE * 0.001))
	print("FOREST ground %d trees %d %d scrap %d trucks %d stones %s" % [hash(h), t.size(), hash(t), hash(s), hash(w.trucks.map(func(e: Dictionary) -> String: return str((e["pos"] as Vector3).snapped(Vector3.ONE * 0.01)))), (w.hidden as Vector3).snapped(Vector3.ONE * 0.01)])


func run() -> void:
	say(game.world)
