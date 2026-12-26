extends "res://tests/supply_net.gd"

func run(root,_args):
	game=root
	var g=game.g
	var w=g.stock
	var me=game.local_id
	await until(func():return g.players.size()==2 and (game.authority or game.packets_received>0),"two players",25.0)
	var ids=g.players.keys()
	ids.sort_custom(func(a,b):return g.players[a].slot<g.players[b].slot)
	var a=ids[0]
	var b=ids[1]
	if game.authority:
		await wait(0.65)
		g.players[a].pos=Vector3(0,0,22.58)
		w.command(g,a,0,"deploy","ramp")
		for id in ids:
			g.battle.kit(w,id)
			w.Vest.kit(w,id)
		await wait(1.46)
		g.players[a].pos=Vector3(11,-1.86,20.95)
		g.players[b].pos=Vector3(12,-1.86,26.95)
	await until(func():return g.players[a].pos.x>10 and w.data.equipped.has(b),"kits")
	game.yaw=-PI/2
	game.pitch=0
	if not game.authority:
		game.fight("carbine" if me==a else "hammer")
	await until(func():return g.players[a].fight.hand=="carbine" and g.players[b].fight.hand=="hammer","draw both")
	await wait(0.56)
	if me==a:
		game.fight("reload")
	if me==b:
		game.fight("wind")
	await until(func():return g.players[a].fight.action=="reload" and g.players[b].fight.action=="wind","concurrent animation")
	if not game.authority:
		await wait(0.16)
		expect(game.people[a].vest_node!=null and game.people[b].vest_node!=null,"vest models")
		expect(game.people[a].arms_rig!=null and game.people[b].arms_rig!=null,"remote models")
	if me==b:
		await wait(0.83)
		game.fight("release")
	await until(func():return g.players[b].fight.action=="smash","release synced")
	await until(func():return g.battle.equipped(g,a,"carbine").rounds.size()==6,"six loaded")
	expect(w.cartridge(g.battle.equipped(g,b,"hammer")).charge==80 and w.Vest.part(w.Vest.worn(w,b),"r160").charge<=148,"spent 12")
	if me==a:
		await wait(0.24)
		game.fight("attack")
	await until(func():return g.players[a].fight.damage==28,"damage reaches peers")
	await wait(0.27)
	var rifle=g.battle.equipped(g,a,"carbine")
	expect(rifle.rounds.size()==5 and w.cartridge(rifle).charge==80 and w.Vest.part(w.Vest.worn(w,a),"r160").charge<=150,"spent 1 and 10")
	var tank_id=w.cartridge(rifle).id
	if me==a:
		await wait(0.74)
		game.fight("exchange")
	await until(func():return g.players[a].fight.action=="exchange","exchange animation")
	await until(func():return w.cartridge(g.battle.equipped(g,a,"carbine")).id!=tank_id,"spare installed")
	expect(w.data.bins[w.bag(a)].any(func(row):return row.k=="pc80" and row.id==tank_id),"old tank retained")
	print("FIGHT NET ",checks," checks, ",failures," failures")
	await wait(1.65 if game.authority else (0.86 if me==a else 0.26))
	if not game.authority: game.multiplayer.multiplayer_peer.close()
	game.get_tree().quit(int(failures>0))
