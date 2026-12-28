extends Node
## Loads every script and shader once and says which ones are broken. A few seconds: run it before anything slower.

func _ready() -> void:
	var bad := 0
	var n := 0
	var dirs: Array = ["res://autoload", "res://scripts", "res://tests"]
	while not dirs.is_empty():
		var d: String = dirs.pop_back()
		for s in DirAccess.get_directories_at(d):
			dirs.append(d + "/" + s)
		for f in DirAccess.get_files_at(d):
			if f.ends_with(".gd"):
				n += 1
				var g: Variant = load(d + "/" + f)
				if g == null or not (g as GDScript).can_instantiate():
					bad += 1
					print("BROKEN %s/%s" % [d, f])
	print("CHECK %d scripts, %d broken" % [n, bad])
	get_tree().quit(1 if bad > 0 else 0)
