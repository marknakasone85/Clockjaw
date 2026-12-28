extends RefCounted
## Who made what, and the licences that go with it: the page in the menu, and the text files next to the downloads (tools/write_licences.gd).
## Godot's licence asks every game made with it to carry its text, and so do the free parts Godot is built from. The engine itself hands
## us all of them, so this never goes out of date.

const OURS := "res://LICENSE"          # (packed into the game by include_filter in export_presets.cfg)


static func ours() -> String:
	return "CLOCKJAW: WAKE UP\n\nThought up by kids, and built at home with the help of an AI (Claude). Every model, picture and sound in it is made by its own code.\n\n%s\n" % FileAccess.get_file_as_string(OURS).strip_edges()


## Godot Engine and everything inside it.
static func godot() -> String:
	var out := PackedStringArray(["This game is made with Godot Engine (https://godotengine.org), under this licence:\n", Engine.get_license_text().strip_edges(), "",
		"Godot is built from these free parts, with thanks to everybody who made them:\n"])
	for c: Dictionary in Engine.get_copyright_info():
		out.append(str(c["name"]))
		for p: Dictionary in c["parts"]:
			for who: String in p["copyright"]:
				out.append("    (c) " + who)
			out.append("    Licence: " + str(p["license"]))
		out.append("")
	out.append("The licences named above, in full:\n")
	var all: Dictionary = Engine.get_license_info()
	for k: String in all:
		out.append("---------------- %s\n" % k)
		out.append(str(all[k]).strip_edges() + "\n")
	return "\n".join(out)
