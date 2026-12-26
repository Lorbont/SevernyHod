extends SceneTree


func _initialize():
	var path := OS.get_cmdline_user_args()[0]
	var f := FileAccess.open(path, FileAccess.WRITE)
	if not f:
		quit(1)
		return
	f.store_line("Godot Engine " + Engine.get_version_info().string)
	f.store_line("https://godotengine.org/license/")
	f.store_line(Engine.get_license_text())
	for component in Engine.get_copyright_info():
		f.store_line("\n" + component.name)
		for part in component.parts:
			for line in part.copyright:
				f.store_line("Copyright " + line)
			f.store_line("License: " + part.license)
	var licenses := Engine.get_license_info()
	for title in licenses:
		f.store_line("\n" + title + "\n" + licenses[title])
	f.close()
	quit(0)
