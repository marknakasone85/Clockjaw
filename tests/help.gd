extends Node
## Every page of the menu fits on the screen, with its buttons (at 1600 x 900: other shapes only have more room).

func _ready() -> void:
	get_tree().root.size = Vector2i(1600, 900)          # (with no window it's a square)
	await get_tree().process_frame
	var m: Node = (load("res://scripts/menu/menu.gd") as GDScript).new()
	add_child(m)
	await get_tree().create_timer(1.0).timeout
	var bad := 0
	for page: String in ["show_main", "show_how", "show_settings", "show_licences"]:
		m.call(page)
		await get_tree().create_timer(0.3).timeout
		var box := get_viewport().get_visible_rect()
		for b: Node in m.find_children("*", "Button", true, false):
			var c := b as Control
			var scrolls := false
			var up := c.get_parent()
			while up:
				scrolls = scrolls or up is ScrollContainer
				up = up.get_parent()
			if c.is_visible_in_tree() and not scrolls and not box.encloses(c.get_global_rect()):
				bad += 1
				print("FAILED %s: \"%s\" is off the screen: %s of %s" % [page, (b as Button).text, c.get_global_rect(), box.size])
	if Settings.has_arg("shots"):
		m.show_how()
		await get_tree().create_timer(0.6).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg(Settings.arg("shots") + "/how.jpg", 0.9)
	print("FACT the screen is %s" % get_viewport().get_visible_rect().size)
	print("RESULT help: %d ok, %d FAILED" % [3 if bad == 0 else 0, bad])
	get_tree().quit()
