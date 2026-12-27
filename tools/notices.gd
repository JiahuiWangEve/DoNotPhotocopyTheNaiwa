extends SceneTree
func _init():
	var f=FileAccess.open(ProjectSettings.globalize_path("res://../dist/Godot-LICENSES.txt"),FileAccess.WRITE)
	f.store_line("Milkyfrog uses the Godot Engine 4.6.3.\nhttps://godotengine.org/license/\n")
	f.store_line(Engine.get_license_text())
	for c in Engine.get_copyright_info():
		f.store_line("\n"+c.name)
		for p in c.parts:
			f.store_line("\n".join(p.copyright))
			f.store_line(p.license)
	var lic=Engine.get_license_info()
	for key in lic:
		f.store_line("\n"+key+"\n"+lic[key])
	f.close()
	quit()
