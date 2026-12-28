extends "res://tests/base.gd"
## The game used to be called Alarm Head: The Forest. Does everything come along the first time somebody starts this version? With made-up
## folders, and with --old=<a copy of a real one>.

func run() -> void:
	var top := OS.get_user_data_dir().path_join("test_moved")
	_sweep(top)
	var old := top.path_join("old")
	var new_ := top.path_join("new")
	DirAccess.make_dir_recursive_absolute(old.path_join("photos_player"))
	_write(old.path_join("profile.json"), "mine")
	_write(old.path_join("forest.save"), "trees")
	_write(old.path_join("photos_player/1.jpg"), "a picture")
	Settings.bring(old, new_)
	check("the creature book, the forest and the pictures come along", _read(new_.path_join("profile.json")) == "mine" and _read(new_.path_join("forest.save")) == "trees" and _read(new_.path_join("photos_player/1.jpg")) == "a picture")
	check("the old ones stay where they were", _read(old.path_join("profile.json")) == "mine" and _read(old.path_join("photos_player/1.jpg")) == "a picture")
	_write(new_.path_join("profile.json"), "newer")
	_write(new_.path_join("photos_player/2.jpg"), "another")
	_write(old.path_join("photos_player/3.jpg"), "late")
	Settings.bring(old, new_)
	check("only once: what's newer isn't written over", _read(new_.path_join("profile.json")) == "newer" and _read(new_.path_join("photos_player/2.jpg")) == "another" and _read(new_.path_join("photos_player/3.jpg")) == "")
	Settings.bring(top.path_join("nothing"), top.path_join("still_nothing"))
	check("nobody's old game: nothing happens", not DirAccess.dir_exists_absolute(top.path_join("still_nothing")))
	var book := {"siren": {"met": 2, "escape": 3}, "worm": {"met": 4}}
	Profile.renamed(book)
	check("his page moves to his new name", book == {"clockjaw": {"met": 2, "escape": 3}, "worm": {"met": 4}}, book)
	book["siren"] = {"met": 9}
	Profile.renamed(book)
	check("and never over what's there", book["clockjaw"]["met"] == 2 and not book.has("siren"), book)
	if Settings.has_arg("old"):          # a copy of somebody's real folder
		var mine := top.path_join("mine")
		Settings.bring(Settings.arg("old"), mine)
		var was: Dictionary = JSON.parse_string(_read(Settings.arg("old").path_join("profile.json")))
		var now: Dictionary = JSON.parse_string(_read(mine.path_join("profile.json")))
		var pages: Dictionary = Profile.renamed(now["book"])
		check("a real one: as many pages, and his is there", pages.size() == (was["book"] as Dictionary).size() and pages.has("clockjaw") == ((was["book"] as Dictionary).has("siren") or (was["book"] as Dictionary).has("clockjaw")), [pages.size(), pages.keys()])
		check("the same things tried", now["tried"] == was["tried"], (now["tried"] as Dictionary).size())
		var pics := DirAccess.get_files_at(Settings.arg("old").path_join("photos_player")).size()
		check("every picture", DirAccess.get_files_at(mine.path_join("photos_player")).size() == pics, pics)
		check("and the forest, to the last byte", FileAccess.get_md5(mine.path_join("forest.save")) == FileAccess.get_md5(Settings.arg("old").path_join("forest.save")))
	_sweep(top)


func _write(p: String, what: String) -> void:
	FileAccess.open(p, FileAccess.WRITE).store_string(what)


func _read(p: String) -> String:
	return FileAccess.get_file_as_string(p) if FileAccess.file_exists(p) else ""


func _sweep(d: String) -> void:          # (only ever the test's own folder)
	if not d.contains("test_moved") or not DirAccess.dir_exists_absolute(d):
		return
	for n: String in DirAccess.get_directories_at(d):
		_sweep(d.path_join(n))
	for f: String in DirAccess.get_files_at(d):
		DirAccess.remove_absolute(d.path_join(f))
	DirAccess.remove_absolute(d)
