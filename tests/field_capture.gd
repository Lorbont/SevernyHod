extends "res://tests/warehouse.gd"

func run(game):
	game_root=game
	ui=game.inventory
	if not OS.has_feature("editor"):
		output_dir="user://checks/"+str(ProjectSettings.get_setting("application/config/version"))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output_dir))
	var g=game.g
	var w=g.stock
	var p=g.players[1]
	game.first=true
	p.pos=Vector3(0.74,0,19.84)
	game.yaw=PI
	game.pitch=-0.16
	await frames(12)
	await picture(game,"expedition-car")
	await aim(game,"ramp",0.48,22.58)
	button(game,true)
	button(game,false)
	check(w.data.deployed,"ramp unfolded")
	await game.get_tree().create_timer(1.33).timeout
	p.pos=Vector3(1.24,0,23.65)
	game.yaw=-PI/2
	game.pitch=-0.42
	await picture(game,"ramp")
	for i in 156:
		g.walk(1,Vector2.UP,-PI/2,0)
		g.tick_player(1,1.0/60)
	check(p.pos.x>8 and p.pos.y< -1.8,"continuous walk outside")
	game.first=false
	g.join(8)
	g.players[8].pos=Vector3(10.63,-1.86,26.61)
	g.players[8].yaw=-0.79
	game.pitch=-0.34
	game.yaw=-1.98
	await frames(8)
	await picture(game,"outpost")
	game.first=true
	p.pos=Vector3(10.3,-1.86,25.65)
	game.yaw=-PI/2
	game.pitch=-0.75
	await frames(5)
	var key=game.focus
	check(key.begins_with("cache"),"cache focus "+key)
	button(game,true)
	button(game,false)
	await frames(5)
	check(ui.visible,"cache inventory")
	await picture(game,"field-supplies")
	await click(757,193,true)
	check(w.count(w.data.bins.bag1,"iron")==6,"take loot")
	button(game,true,KEY_ESCAPE)
	g.leave(8)
	p.pos=Vector3(0.59,0,23.92)
	game.yaw=1.98
	game.pitch=-0.18
	await picture(game,"steam-bench")
	p.pos=Vector3(0.47,0,22.78)
	game.yaw=1.09
	await picture(game,"armory-bench")
	w.data.bins.bag1=[]
	for k in ["pc80","head","drive","grip","r160","bolt","seal","fastener"]:
		w.fill_bin("bag1",k,1)
	await look("steam",-0.16,25.54)
	await click(1091,168)
	await click(1030,724)
	check(w.data.jobs.steam.phase=="running","start charge")
	await game.get_tree().create_timer(3.2).timeout
	await picture(game,"charging")
	await game.get_tree().create_timer(7.05).timeout
	await click(998,730)
	check(w.data.jobs.steam.phase=="idle","collect cartridge")
	button(game,true,KEY_ESCAPE)
	await look("armory",0,21.64)
	await picture(game,"armory")
	await click(1221,224)
	check(ui.recipe=="grip","next page")
	await click(743,224)
	await click(995,725)
	await click(1050,728)
	check(w.data.jobs.armory.phase=="running","assemble")
	await game.get_tree().create_timer(10.2).timeout
	await click(1000,725)
	check(w.count(w.data.bins.bag1,"hammer")==1,"collect")
	button(game,true,KEY_ESCAPE)
	ui.open("")
	for r in w.data.bins.bag1:
		if r.k=="hammer":
			ui.select_item("bag1",r.id)
			check(w.cartridge(r).charge==80,"installed charge")
	await picture(game,"hammer")
	await click(820,726)
	check(w.data.equipped.get(1,{}).has("hammer"),"mount from inventory")
	ui.close()
	var rifle=w.make("carbine")
	for k in w.recipes.carbine.needs:
		rifle.parts.append(w.make(k))
	w.insert(w.data.bins.bag1,rifle,w.cfg.bag)
	game.order("mount","",rifle.id)
	p.pos=Vector3(8.99,-1.86,23.61)
	game.yaw=-1.85
	game.pitch=-0.24
	game.first=false
	await frames(9)
	await game.get_tree().create_timer(0.9).timeout
	await picture(game,"equipment")
	check(game.people[1].equipment.size()==2,"both mounts")
	print("FIELD VISUAL ",checks," checks, failed = ",failed)
	game.shutdown()
