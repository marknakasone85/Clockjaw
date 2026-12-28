extends SceneTree
## tools/build_mac.sh and build_all.sh: godot --headless --path . -s res://tools/write_licences.gd -- <folder> --profile=test_tool
## writes LICENSE.txt (ours) and GODOT_COPYRIGHT.txt (what Godot's licence asks us to give people together with the game) there.

func _init() -> void:
	var dir := OS.get_cmdline_user_args()[0]
	var l: GDScript = load("res://scripts/menu/licences.gd")
	for e: Array in [["LICENSE.txt", FileAccess.get_file_as_string(l.OURS)], ["GODOT_COPYRIGHT.txt", l.godot()]]:
		var f := FileAccess.open(dir + "/" + str(e[0]), FileAccess.WRITE)
		f.store_string(e[1])
		f.close()
	quit()
