extends Node

func run(menu):
	await get_tree().process_frame
	var tree=get_tree()
	reparent(tree.root)
	var dir="res://.check" if OS.has_feature("editor") else "user://checks/"+str(ProjectSettings.get_setting("application/config/version"))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	for k in ["home","multiplayer","new","settings","controls","worlds"]:
		menu.show_page(k)
		for _i in 5: await menu.get_tree().process_frame
		await RenderingServer.frame_post_draw
		var ok=menu.get_viewport().get_texture().get_image().save_png(dir.path_join("menu-"+k+".png"))
		if ok!=OK or menu.links.is_empty():
			menu.get_tree().quit(1)
			return
	menu.show_page("home")
	await tree.process_frame
	await tree.process_frame
	click(menu,"new")
	await tree.process_frame
	await tree.process_frame
	click(menu,"kit")
	click(menu,"start")
	await tree.scene_changed
	var game=tree.current_scene
	await tree.create_timer(0.35).timeout
	if not game.journal or game.g.players[1].fight.hand!="" or game.g.stock.data.equipped.get(1,{}).size()!=4 or game.focus!="ramp":
		printerr("FAIL start with equipment")
		tree.quit(1)
		return
	var slot=game.journal.path.get_file().trim_suffix(".sav")
	var path=game.journal.path
	game.set_menu(true)
	var time=game.g.time
	await tree.create_timer(0.25).timeout
	if time!=game.g.time:
		printerr("FAIL solo pause")
		tree.quit(1)
		return
	game.return_to_title()
	await tree.scene_changed
	menu=tree.current_scene
	await tree.process_frame
	await tree.process_frame
	if menu.saves.is_empty() or not menu.saves.any(func(row):return row.slot==slot):
		printerr("FAIL save list")
		tree.quit(1)
		return
	menu.activate("save:"+slot)
	await tree.scene_changed
	game=tree.current_scene
	if game.journal.path!=path or game.g.time<time or game.journal.status=="":
		printerr("FAIL continue")
		tree.quit(1)
		return
	game.return_to_title()
	await tree.scene_changed
	for ext in ["",".bak"]:
		if FileAccess.file_exists(path+ext): DirAccess.remove_absolute(path+ext)
	print("TITLE 6 screens, new journey, kit, pause, return, resume OK")
	tree.quit()

func click(menu,action):
	for option in menu.links:
		if option[1]==action:
			var e=InputEventMouseButton.new()
			e.position=menu.offset+option[0].get_center()*menu.scale_ui
			e.pressed=true
			e.button_index=MOUSE_BUTTON_LEFT
			menu._input(e)
			return
	printerr("FAIL button ",action)
	get_tree().quit(1)
