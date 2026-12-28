extends Node
## Is there an airstrip in every forest, and a way for a truck to it? 200 forests planned, and some of them built.
##   godot --headless --path . res://tests/strips.tscn -- --profile=test_strips --mute [--from=1 --many=200 --built=8]

const World := preload("res://scripts/game/world.gd")
const Airfield := preload("res://scripts/game/airfield.gd")

func _ready() -> void:
	var from := int(Settings.arg("from", "1"))
	var none: Array = []
	var worst := 0.0
	var steep := 0.0
	var far := 0.0
	var t0 := Time.get_ticks_msec()
	var many := int(Settings.arg("many", "200"))
	for sd in range(from, from + many):
		var w := World.new()
		w.rng.seed = sd
		w._hills.seed = sd * 3 + 1
		w._hills.frequency = 0.0075
		w._hills.fractal_octaves = 2
		w._bumps.seed = sd * 5 + 2
		w._bumps.frequency = 0.045
		w._bumps.fractal_octaves = 2
		w._plan()
		var s := Airfield.plan(w, sd)
		if s.is_empty():
			none.append(sd)
		else:
			worst = maxf(worst, Airfield._cost(w, s))
			steep = maxf(steep, absf(float(s["h1"]) - float(s["h0"])))
			far = maxf(far, (s["plane"] as Vector3).length())
		w.free()
	print("%s %d of %d forests have room for an airstrip %s (%d ms each; most earth moved %.1f, steepest %.1f m, farthest %.0f m)" % ["ok    " if none.is_empty() else "FAILED", many - none.size(), many, none, (Time.get_ticks_msec() - t0) / many, worst, steep, far])
	var bad: Array = []
	var trail := ""
	for sd in range(from, from + int(Settings.arg("built", "8"))):
		var w := World.new()
		add_child(w)
		w.build(sd)
		var last: Dictionary = {} if w.trucks.is_empty() else w.trucks[-1]
		if not last.has("strip"):
			bad.append([sd, "no tracks to it"])
		else:
			trail += " %d" % (last["trail"] as PackedVector3Array).size()
		var trees := 0
		for id in w.tree_pos.size():
			var p := Vector2(w.tree_pos[id].x, w.tree_pos[id].z)
			if w.strip_gap(p) < 1.0 or Airfield.in_the_way(w.strip, p):
				trees += 1
		if trees > 0:
			bad.append([sd, "%d trees on it" % trees])
		var bump := 0.0
		for i in 74:
			for y: float in [-6.5, 0.0, 6.5]:
				var p := Airfield.at(w.strip, i * 2.0, y)
				bump = maxf(bump, absf(w.ground(p.x, p.y) - Airfield.height(w.strip, p)))
		if bump > 0.12:
			bad.append([sd, "not flat: %.2f" % bump])
		if w.trucks.size() < 8:
			bad.append([sd, "only %d trucks" % w.trucks.size()])
		w.free()
	print("%s the forests with one are fine: %s (trails:%s)" % ["ok    " if bad.is_empty() else "FAILED", bad, trail])
	Settings.quit_game()
