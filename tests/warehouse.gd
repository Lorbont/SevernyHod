extends "res://tests/capture.gd"

var game_root
var ui


func frames(amount:=3):
	for i in amount:
		await game_root.get_tree().process_frame


func click(x,y,right:=false):
	for down in [true,false]:
		var e:=InputEventMouseButton.new()
		e.pressed=down
		e.position=ui.origin_pos+Vector2(x,y)
		e.button_index=MOUSE_BUTTON_RIGHT if right else MOUSE_BUTTON_LEFT
		ui.handle(e)
	await frames(2)


func drag_stack(start,finish):
	var press := InputEventMouseButton.new()
	press.pressed=true
	press.button_index=MOUSE_BUTTON_LEFT
	press.position=ui.origin_pos+start
	ui.handle(press)
	var move:=InputEventMouseMotion.new()
	move.position=ui.origin_pos+finish
	ui.handle(move)
	button(game_root,true,KEY_R)
	press.position=move.position
	press.pressed=false
	ui.handle(press)
	await frames(2)


func look(key,x,z):
	await aim(game_root,key,x,z)
	button(game_root,true)
	button(game_root,false)
	await frames()
	check(ui.visible and ui.key==key,"opened "+key)


func run(game):
	game_root=game
	ui=game.inventory
	if not OS.has_feature("editor"):
		output_dir="user://checks/"+str(ProjectSettings.get_setting("application/config/version"))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output_dir))
	var g=game.g
	var p=g.players[1]
	var w=g.stock
	await frames(6)
	game.first=true
	p.pos=Vector3(0,0,4.32)
	game.yaw=PI
	game.pitch=-0.16
	await picture(game,"workshop")
	var piles=w.data.sites.keys().filter(func(k):return k.begins_with("loose"))
	await aim(game,piles[0],0,4.46)
	button(game,true)
	button(game,false)
	await frames()
	await aim(game,piles[1],0,4.47)
	button(game,true)
	button(game,false)
	await frames()
	check(w.count(w.data.bins.bag1,"iron")==3 and w.count(w.data.bins.bag1,"coal")==2,"pickup")
	await look("rack1",0.17,13.43)
	await picture(game,"rack")
	await click(739,188,true)
	check(w.count(w.data.bins.bag1,"iron")==9,"quick transfer")
	button(game,true,KEY_TAB)
	await frames()
	button(game,true,KEY_TAB)
	await frames()
	await picture(game,"backpack")
	var stack = w.data.bins.bag1[0]
	await drag_stack(Vector2(84,186),Vector2(490,309))
	var moved=w.by_id(w.data.bins.bag1,stack.id)
	check(moved!=null and moved.rot and moved.cell==22,"drag and rotate")
	await click(341,679)
	check(w.data.bins.bag1.size()==4 and w.count(w.data.bins.bag1,"iron")==9,"split")
	await click(1100,119)
	await picture(game,"recipes")
	button(game,true,KEY_ESCAPE)
	await look("smelter",0.23,5.63)
	await picture(game,"recipe")
	await click(970,725)
	check(w.data.jobs.smelter.phase=="loaded","load")
	await click(1040,725)
	check(w.data.jobs.smelter.phase=="running","run")
	await picture(game,"job")
	button(game,true,KEY_ESCAPE)
	await picture(game,"smelting")
	await look("box1",0.09,15.4)
	await picture(game,"box")
	await click(970,726)
	check(w.data.carried.has(1),"lift")
	await frames()
	game.first=false
	game.yaw=0.05
	game.pitch=-0.36
	p.pos=Vector3(0,0,15.72)
	await game.get_tree().create_timer(0.9).timeout
	await picture(game,"carrying")
	button(game,true,KEY_G)
	check(not w.data.carried.has(1),"put down")
	game.first=true
	p.pos=Vector3(0,0,12.05)
	game.yaw=PI
	game.pitch=-0.18
	await picture(game,"storage")
	await look("wreck1",0.1,17.1)
	await picture(game,"scrap")
	await click(950,729)
	await frames()
	check(not w.data.sites.has("wreck1"),"salvage")
	if w.data.jobs.smelter.phase=="running":
		await game.get_tree().create_timer(maxf(0.01,w.data.jobs.smelter.finish-g.time+0.12)).timeout
	await look("smelter",0.09,5.58)
	await picture(game,"finished")
	await click(990,725)
	check(w.count(w.data.bins.bag1,"steel")==1,"collect")
	button(game,true,KEY_ESCAPE)
	await look("assembly",0.1,10.05)
	await click(948,307)
	await click(985,727)
	await click(1040,725)
	await game.get_tree().create_timer(3.21).timeout
	await click(958,725)
	check(w.count(w.data.bins.bag1,"fastener")==4,"made fasteners from steel")
	button(game,true,KEY_ESCAPE)
	await look("lathe",-0.16,7.88)
	await picture(game,"lathe")
	button(game,true,KEY_ESCAPE)
	await look("sewing",-0.16,10.22)
	button(game,true,KEY_ESCAPE)
	await look("forge",0.2,7.76)
	button(game,true,KEY_ESCAPE)
	await look("woodshop",-0.12,5.53)
	button(game,true,KEY_ESCAPE)
	await look("bunker",0.43,1.58)
	await click(1090,725)
	check(g.loco.s.coal==g.loco.c.tenderKg-5,"coal withdrawal")
	button(game,true,KEY_ESCAPE)
	p.pos=Vector3(0.94,0,1.51)
	game.yaw=PI
	for i in 400:
		g.walk(1,Vector2.UP,PI,0)
		g.tick_player(1,1.0/60)
	check(p.pos.z>13.0,"continuous walk cab to storage")
	for i in 420:
		g.walk(1,Vector2.UP,0,0)
		g.tick_player(1,1.0/60)
	check(p.pos.z<2.0,"continuous walk storage to cab")
	print("WORKSHOP ",checks," checks, failed = ",failed)
	game.shutdown()
