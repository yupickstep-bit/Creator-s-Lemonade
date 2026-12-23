extends SceneTree
## Writes tools/release/Licences.txt: the licences of the engine and of the fonts, which ask to go along with the game.
## Run: godot --headless --path . --script tools/release/licences.gd
func _init() -> void:
	var line := "\n" + "=".repeat(78) + "\n"
	var t := "Creator's Lemonade is made with the free Godot Engine and with open fonts. Their licences are passed on here.\n" + line
	t += "GODOT ENGINE (https://godotengine.org)\n\n" + Engine.get_license_text().strip_edges() + "\n" + line
	t += "WHAT THE GODOT ENGINE ITSELF USES\n"
	for c in Engine.get_copyright_info():
		t += "\n" + str(c.name) + "\n"
		for p in c.parts:
			for r in p.copyright: t += "  (c) " + str(r) + "\n"
			t += "  Licence: " + str(p.license) + "\n"
	var L := Engine.get_license_info()
	t += line + "THE LICENCES NAMED ABOVE\n"
	for k in L: t += "\n--- " + str(k) + " ---\n\n" + str(L[k]).strip_edges() + "\n"
	for f in [["CINZEL (headings)", "Cinzel-OFL"], ["ALEGREYA SANS (all other text)", "AlegreyaSans-OFL"], ["SIGNS (crowns, ticks, stars)", "Signs-OFL"]]:
		t += line + f[0] + "\n\n" + FileAccess.get_file_as_string("res://assets/fonts/" + f[1] + ".txt").strip_edges() + "\n"
	var o := FileAccess.open("res://tools/release/Licences.txt", FileAccess.WRITE); o.store_string(t.replace("\r", "").replace("\n", "\r\n")); o.close(); print("LICENCES ", t.length()); quit()
