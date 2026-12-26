extends "res://tests/warehouse.gd"

func mouse_action(game,which,down):
	if Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	var e=InputEventMouseButton.new()
	e.pressed=down
	e.button_index=which
	game.capture_mode=false
	game._input(e)
	game.capture_mode=true

func run(game):
	game_root=game
	if not OS.has_feature("editor"):
		output_dir="user://checks/"+str(ProjectSettings.get_setting("application/config/version"))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output_dir))
	var g=game.g
	var p=g.players[1]
	var w=g.stock
	var b=p.fight
	g.battle.kit(w,1)
	p.pos=Vector3(0.55,0,22.58)
	game.first=true
	game.yaw=-PI/2
	game.pitch=-0.42
	await frames(9)
	check(game.focus=="ramp","kit target")
	button(game,true)
	button(game,false)
	check(w.data.deployed,"on foot")
	await game.get_tree().create_timer(1.31).timeout
	if not w.data.deployed:
		game.shutdown()
		return
	p.pos=Vector3(13.4,-1.86,20.95)
	game.pitch=-0.035
	game.first=false
	button(game,true,KEY_2)
	await game.get_tree().create_timer(0.62).timeout
	check(b.hand=="carbine","draw")
	button(game,true,KEY_R)
	check(b.action=="reload","reload")
	await game.get_tree().create_timer(1.11).timeout
	await picture(game,"reload")
	await game.get_tree().create_timer(1.56).timeout
	var r=g.battle.equipped(g,1,"carbine")
	check(r.rounds.size()==6,"six")
	await picture(game,"carbine")
	mouse_action(game,2,true)
	await game.get_tree().create_timer(0.36).timeout
	await picture(game,"sight")
	mouse_action(game,1,true)
	mouse_action(game,1,false)
	check(r.rounds.size()==5 and w.cartridge(r).charge==70,"spent")
	await game.get_tree().create_timer(0.36).timeout
	await picture(game,"hit")
	check(b.damage==28,"ranged damage")
	mouse_action(game,2,false)
	await game.get_tree().create_timer(0.53).timeout
	button(game,true,KEY_X)
	await game.get_tree().create_timer(1.87).timeout
	check(w.cartridge(r).charge==80,"exchange")
	button(game,true,KEY_1)
	await game.get_tree().create_timer(0.62).timeout
	game.pitch=-0.19
	await picture(game,"melee")
	mouse_action(game,2,true)
	await game.get_tree().create_timer(0.95).timeout
	await picture(game,"power")
	var enemy=g.enemies.filter(func(e):return e.has("guard"))[0]
	enemy.pos=Vector3(14.84,0,20.95)
	mouse_action(game,2,false)
	await game.get_tree().create_timer(0.33).timeout
	check(enemy.life==0,"finisher")
	await picture(game,"strike")
	await game.get_tree().create_timer(1.0).timeout
	button(game,true,KEY_Q)
	await game.get_tree().create_timer(0.55).timeout
	check(b.hand=="","holster")
	print("BATTLE INPUT ",checks," checks, failed = ",failed)
	game.shutdown()

