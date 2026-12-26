extends RefCounted

var game
var failures:=0
var checks:=0


func expect(ok,label):
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL ",label)


func until(predicate: Callable,label: String,timeout:=8.0):
	var start:=Time.get_ticks_msec()
	while not predicate.call():
		if Time.get_ticks_msec()-start>timeout*1000:
			printerr("FAIL timeout ",label)
			game.get_tree().quit(1)
			await game.get_tree().create_timer(10.0).timeout
			return
		await game.get_tree().process_frame
	expect(true,label)


func wait(seconds):
	await game.get_tree().create_timer(seconds).timeout


func run(root,_args):
	game=root
	var g=game.g
	var w=g.stock
	if game.authority:
		w.cfg.recipes.steel[1]=2.4
		w.setup(w.cfg)
	await until(func():return g.players.size()==2 and (game.authority or game.packets_received>0 and w.data.bins.has(w.bag(game.local_id))),"both",22.0)
	var ids=g.players.keys()
	ids.sort_custom(func(a,b):return g.players[a].slot<g.players[b].slot)
	var me=game.local_id
	var a=w.bag(ids[0])
	var b=w.bag(ids[1])
	var site="smelter"
	if game.authority:
		for id in ids:
			g.players[id].pos=Vector3(0,0,15.42)
	await until(func():return g.players[ids[0]].pos.z>15.0,"at box")
	if not game.authority:
		if me==ids[0]:
			game.order("fetch","box1",w.data.bins.box1[0].id,"",6)
		else:
			game.order("lift","box2")
	await until(func():return w.count(w.data.bins[a],"iron")==6 and w.data.carried.has(ids[1]),"box and shared inventory")
	expect(w.count(w.data.bins.box1,"iron")==0,"iron not duplicated")
	if me==ids[1]:
		game.order("place")
	await until(func():return not w.data.carried.has(ids[1]),"set down")
	if me==ids[0]:
		game.order("give","",w.data.bins[a][0].id,"",3,-1,false,ids[1])
		game.order("fetch","box1",w.data.bins.box1[0].id,"",3)
	await until(func():return w.count(w.data.bins[b],"iron")==3 and w.count(w.data.bins[a],"coal")==3,"transfer")
	if me==ids[0]:
		game.order("give","",w.data.bins[a][1].id,"",1,-1,false,ids[1])
	await until(func():return w.count(w.data.bins[b],"coal")==1,"shared fuel")
	if game.authority:
		await wait(0.35)
		for id in ids:
			g.players[id].pos=Vector3(0,0,5.51)
	await until(func():return g.players[ids[0]].pos.z<6,"at furnace")
	if not game.authority:
		game.order("load",site,0,"steel")
	await until(func():return w.data.jobs[site].phase=="loaded","one batch")
	expect(w.count(w.data.bins[a],"iron")+w.count(w.data.bins[b],"iron")==3,"one set of ingredients")
	if not game.authority:
		await wait(0.31)
		game.order("run",site)
	await until(func():return w.data.jobs[site].phase=="running","run")
	expect(absf(w.data.jobs[site].finish-w.data.jobs[site].start-2.4)<0.02,"server timing")
	await until(func():return w.data.jobs[site].phase=="ready","finished")
	if not game.authority:
		await wait(0.16)
		game.order("collect",site)
	await until(func():return w.data.jobs[site].phase=="idle","collect")
	await wait(0.5)
	expect(w.count(w.data.bins[a],"steel")+w.count(w.data.bins[b],"steel")==1,"one result")
	expect(w.data.jobs[site].v==4,"version")
	var original_iron=w.count(w.data.bins[a],"iron")+w.count(w.data.bins[b],"iron")
	expect(original_iron==3,"scrap remaining after smelting")
	if game.authority:
		await wait(0.35)
		for id in ids:
			g.players[id].pos=Vector3(0.6,0,22.58)
	await until(func():return g.players[ids[0]].pos.z>22,"at ramp")
	if me==ids[0]:
		game.order("deploy","ramp")
	await until(func():return w.data.deployed and g.loco.s.get("parked",false) and w.field.fraction(g)>=1.0,"ramp synced")
	var cache=""
	for key in w.data.sites:
		if w.data.sites[key].get("cache",-1)==0:
			cache=key
	if game.authority:
		await wait(0.33)
		for id in ids:
			g.players[id].pos=w.data.sites[cache].pos+Vector3(-1,-0.5,0)
	await until(func():return g.players[ids[0]].pos.x>10,"outside")
	var pile=w.data.bins[cache][0].id
	if not game.authority:
		game.order("fetch",cache,pile,"",6)
	await until(func():return w.count(w.data.bins[cache],"iron")==9,"one pickup")
	await wait(0.32)
	expect(w.count(w.data.bins[a],"iron")+w.count(w.data.bins[b],"iron")==original_iron+6,"no duplicate loot")
	if game.authority:
		for id in ids:
			g.players[id].pos=Vector3(0,0,25.54)
		w.fill_bin(a,"pc80",1)
		w.data.revision+=1
	await until(func():return g.players[ids[0]].pos.x<1 and w.count(w.data.bins[a],"pc80")==1,"at steam")
	if me==ids[0]:
		var tank=w.data.bins[a].filter(func(r):return r.k=="pc80")[0]
		game.order("charge","steam",tank.id)
	await until(func():return w.data.jobs.steam.phase=="running" and w.data.jobs.steam.input[0].charge>0,"steam charging")
	await until(func():return w.data.jobs.steam.phase=="ready","steam ready",13.0)
	expect(w.data.jobs.steam.out[0].charge==80,"steam amount")
	if me==ids[1]:
		await wait(0.31)
		game.order("collect","steam")
	await until(func():return w.count(w.data.bins[b],"pc80")==1,"partner collects")
	print("SUPPLY ",checks," checks, ",failures," failures")
	if game.authority:
		await wait(1.16)
	else:
		if me==ids[1]:
			await wait(0.53)
		game.multiplayer.multiplayer_peer.close()
	game.get_tree().quit(int(failures>0))
