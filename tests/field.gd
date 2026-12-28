extends "res://tests/stock.gd"

const Crew = preload("res://src/crew.gd")
const Journal = preload("res://src/journal.gd")
var journal=Journal.new("check_"+str(OS.get_process_id()))


func advance(seconds):
	for i in roundi(seconds*60):
		g.step(1.0/60)


func resume_world():
	expect(journal.save(g),"write")
	var game=Crew.new()
	game.join(1)
	expect(journal.restore(game),"read")
	g=game
	w=g.stock


func find_item(k):
	for r in w.data.bins.bag1:
		if r.k==k:
			return r
	return null


func water_checks():
	var sim=Crew.new()
	sim.join(1)
	var stock=sim.stock
	var map=stock.field.terrain
	var seed_id=72913
	stock.data.world_seed=seed_id
	var actor=sim.players[1]
	stock.data.deployed=true
	stock.data.changed=-10.
	sim.loco.s.parked=true
	for i in range(-2,3):
		for x in [-280.,-220.,100.,256.]:
			var north=map.channel(seed_id,x,i)
			expect(map.height(seed_id,x,north)<map.WATER,"continuous channel")
			expect(map.height(seed_id,6.,north)>map.WATER,"dry track")
	var left=map.grid(seed_id,Vector2i(-3,0))
	var right=map.grid(seed_id,Vector2i(-2,0))
	for row in map.STRIDE:
		expect(left[row*map.STRIDE+33]==right[row*map.STRIDE+1],"water seam")
	var shallow=Vector3(-220,0,23.65-map.channel(seed_id,-220.,0))
	var deep=Vector3(-144,0,23.65-map.channel(seed_id,-144.,0))
	expect(map.depth(sim,shallow)>.2 and map.depth(sim,shallow)<.6,"ford depth")
	expect(map.depth(sim,deep)>1. and map.depth(sim,deep)<1.3,"wading depth")
	expect(map.pace(sim,deep)<map.pace(sim,shallow) and map.pace(sim,shallow)<1.,"water drag")
	actor.pos=deep
	actor.pos.y=map.at(sim,deep)
	sim.walk(1,Vector2.RIGHT,0,0)
	sim.tick_player(1,.1)
	expect(actor.pos.x>deep.x and actor.pos.x-deep.x<.18,"movement in water")
	stock.fill_bin("bag1","iron",1)
	var number=stock.data.bins.bag1[0].id
	expect(stock.command(sim,1,1,"drop","",number,"",1),"drop while wading")
	var key="loose"+str(number)
	expect(stock.data.sites.has(key) and stock.data.sites[key].pos.y>=map.WATER,"floating loot")
	expect(stock.command(sim,1,2,"fetch",key,number,"",1),"retrieve floating loot")
	expect(map.height(seed_id,310,-150)<map.WATER,"lake basin")
	actor.pos=shallow+Vector3.BACK*24
	actor.pos.y=map.at(sim,actor.pos)
	var max_depth=0.
	for i in 400:
		sim.walk(1,Vector2.UP,0,0)
		sim.tick_player(1,.05)
		max_depth=maxf(max_depth,map.depth(sim,actor.pos))
	expect(max_depth>.35 and actor.pos.z<shallow.z-20 and map.depth(sim,actor.pos)==0.,"cross river on foot")
	var swamp=map.height(seed_id,160,221838)
	expect(swamp<map.WATER and swamp>map.WATER-1.3,"marsh pool")

func expedition_checks():
	var sim=Crew.new()
	sim.join(1)
	var stock=sim.stock
	var d=stock.data
	d.world_seed=72913
	var s=sim.loco.s
	var player=sim.players[1]
	var e=sim.Expedition
	expect(stock.command(sim,1,1,"switch"),"select spur")
	s.position=556
	e.travel(sim,554)
	expect(s.position==555 and s.speed==0,"buffer stop")
	s.position=0
	expect(stock.command(sim,1,2,"switch"),"reverse and restore main")
	s.position=600
	expect(stock.command(sim,1,3,"switch"),"set independent fork")
	d.deposits={Vector2i(0,0):3}
	s.position=1331
	e.travel(sim,1329)
	var other=d.world_seed
	expect(other!=72913 and d.deposits.is_empty(),"own territory")
	d.deposits[Vector2i(1,1)]=6
	s.position=1329
	e.travel(sim,1331)
	expect(d.world_seed==72913 and d.deposits.get(Vector2i(0,0))==3,"return parent")
	s.position=1331
	e.travel(sim,1329)
	expect(d.world_seed==other and d.deposits.get(Vector2i(1,1))==6,"revisit fork")
	s.position=1329
	e.travel(sim,1331)
	s.position=0
	d.deployed=true
	d.changed=-8.
	s.parked=true
	player.pos=Vector3(24,-1.86,-5.35)
	expect(stock.command(sim,1,4,"dig") and player.pos.y< -15,"mine entry")
	var serial=5
	for point in [Vector3(20,0,-37),Vector3(28,0,-37),Vector3(28,0,-43),Vector3(28,0,-49),Vector3(37,0,-49)]:
		var goal=point+Vector3(0,-31.86,23.65)
		for j in 110: player.pos=sim.constrain(player.pos,player.pos.move_toward(goal,.1))
		expect(player.pos.distance_to(goal)<.1,"connected mine rooms")
		if e.VEINS.has(point):
			sim.time+=1.
			expect(stock.command(sim,1,serial,"dig"),"mine")
			serial+=1
			expect(not stock.command(sim,1,serial,"dig"),"swing cooldown")
			serial+=1
	for ore in ["iron_ore","copper_ore","zinc"]:
		expect(stock.count(d.bins.bag1,ore)==1,ore)
	player.pos=Vector3(24,-31.86,-5.35)
	expect(stock.command(sim,1,serial,"dig") and player.pos.y> -2,"exit")
	stock.fill_bin("bag1","iron_ore",2)
	stock.fill_bin("bag1","coal",1)
	expect(stock.station(sim,1,"load","smelter","steel"),"smelt ore")
	expect(journal.save(sim),"save ore")
	var copy=Crew.new()
	copy.join(1)
	expect(journal.restore(copy) and copy.stock.data.deposits==d.deposits,"persist deposits")
	e.R.turns={}

func _initialize():
	expedition_checks()
	water_checks()
	g.join(1)
	g.join(3)
	approach(1,"ramp")
	g.loco.s.speed=1
	expect(not act(1,"deploy","ramp"),"no moving exit")
	g.loco.s.speed=0
	g.loco.s.position=1330
	expect(not act(1,"deploy","ramp"),"tunnel")
	g.loco.s.position=139
	expect(act(1,"deploy","ramp"),"open between stops")
	advance(1.3)
	expect(act(1,"stow","ramp"),"stow between stops")
	advance(1.3)
	g.loco.s.position=0
	expect(act(1,"deploy","ramp"),"deploy")
	expect(not act(1,"deploy","ramp"),"double open")
	advance(1.5)
	g.players[3].pos=Vector3(1,0,0)
	expect(not g.start(3,"regulator",0,1),"traction interlocked")
	var p=g.players[1]
	p.pos=Vector3(0,0,23.65)
	for i in 200:
		g.walk(1,Vector2.RIGHT,0,0)
		g.tick_player(1,1.0/60)
	expect(p.pos.x>9 and p.pos.y< -1.85,"walk down")
	approach(3,"ramp")
	expect(not act(3,"stow","ramp"),"nobody stranded")
	var cache=""
	for k in w.data.sites:
		if w.data.sites[k].get("cache",-1)==0:
			cache=k
	p.pos=w.data.sites[cache].pos+Vector3(-1,-0.5,0)
	var number=w.data.bins[cache][0].id
	expect(not act(3,"fetch",cache,number),"no remote pickup")
	expect(act(1,"fetch",cache,number,"",6),"take 6")
	expect(act(1,"drop","",number,"",2),"drop on ground")
	w.fill_bin("bag3","rubber",4)
	var world_id=w.data.world_seed
	var far_pos=Vector3(-615,-1.86,450)
	var tile=w.field.Regions.cell(far_pos,0)
	expect(tile==Vector2i(-5,-4),"negative coordinates")
	var trees=w.field.Regions.trees(world_id,tile)
	g.players[3].pos=far_pos
	expect(w.field.Regions.wanted(g,1).has(tile),"remote player coverage")
	var item=w.make("iron",2)
	var remote_key="loose"+str(item.id)
	w.spawn(item,far_pos)
	w.field.stream(g,true)
	expect(w.data.sites.has(remote_key),"active remote cargo")
	approach(3,"ramp")
	w.field.stream(g,true)
	expect(not w.data.sites.has(remote_key) and w.field.archive.has(tile),"unload distant cargo")
	var original_pos=p.pos
	resume_world()
	expect(g.players.size()==1 and g.players[1].pos==original_pos,"host position")
	expect(not w.data.bins.has("bag3") and w.data.sites.keys().any(func(k):return k.begins_with("pack")),"guests drop")
	expect(w.count(w.data.bins.bag1,"iron")==4,"restore bag")
	expect(g.loco.s.parked and w.data.deployed,"park restored")
	expect(world_id==w.data.world_seed and trees==w.field.Regions.trees(w.data.world_seed,tile),"seed restored")
	g.players[1].pos=far_pos
	w.field.stream(g,true)
	expect(w.data.sites.has(remote_key) and w.data.sites[remote_key].pos.is_equal_approx(far_pos),"load distant cargo")
	expect(w.nearby(g,1,remote_key),"access west of track")
	expect(g.constrain(far_pos,far_pos+Vector3.LEFT).x<far_pos.x,"free movement west")
	g.players[1].pos=Vector3(7,-1.86,23.65)
	for i in 123:
		g.walk(1,Vector2.LEFT,0,0)
		g.tick_player(1,1.0/60)
	expect(g.players[1].pos.x<2 and is_zero_approx(g.players[1].pos.y),"walk back")
	g.walk(1,Vector2.ZERO,0,0)
	approach(1,"ramp")
	expect(act(1,"stow","ramp"),"stow")
	advance(1.6)
	expect(not g.loco.s.parked and not w.data.sites.has(cache),"cargo remains on ground")
	g.loco.s.position=300
	expect(act(1,"deploy","ramp"),"visit second")
	advance(1.5)
	expect(not w.data.sites.has(cache),"separate loot")
	expect(act(1,"stow","ramp"),"stow again")
	advance(1.5)
	resume_world()
	g.loco.s.position=8
	g.loco.s.speed=0
	expect(act(1,"deploy","ramp"),"revisit")
	expect(w.count(w.data.bins[cache],"iron")==9,"no loot reset")
	expect(absf(w.data.sites[cache].pos.z-33.65)<0.001,"anchored to ground")
	advance(1.3)
	approach(1,"steam")
	w.data.bins.bag1=[]
	w.fill_bin("bag1","pc80",1)
	var tank=find_item("pc80")
	tank.hp=30
	expect(not act(1,"charge","steam",tank.id),"leak")
	expect(not act(1,"repair","steam",tank.id),"no free repair")
	w.fill_bin("bag1","seal",1)
	expect(act(1,"repair","steam",tank.id),"start repair")
	advance(5.1)
	expect(act(1,"collect","steam") and find_item("pc80").hp==100,"repair done")
	g.loco.s.pressure=5.9
	expect(not act(1,"charge","steam",tank.id),"low pressure")
	g.loco.s.pressure=10
	expect(act(1,"charge","steam",tank.id),"charge")
	advance(4)
	expect(absf(w.data.jobs.steam.input[0].charge-20)<0.1,"partial charge")
	var pressure=g.loco.s.pressure
	resume_world()
	expect(absf(g.loco.s.pressure-pressure)<0.001 and w.data.jobs.steam.phase=="running","resume steam")
	var spent:=0.0
	for i in 380:
		g.step(1.0/60)
		spent+=(g.loco.s.demand-g.loco.c.idleSteamMin)/3600.0
	expect(absf(spent-15)<0.02,"actual steam consumed")
	expect(act(1,"collect","steam") and find_item("pc80").charge==80 and find_item("pc80").id==tank.id,"full")
	expect(not act(1,"charge","steam",tank.id),"no overcharge")
	approach(1,"armory")
	for k in ["grip","head","drive"]:
		w.fill_bin("bag1",k,1)
	expect(act(1,"load","armory",0,"hammer") and act(1,"run","armory"),"assemble")
	advance(10.2)
	expect(act(1,"collect","armory"),"ready")
	var tool=find_item("hammer")
	expect(w.cartridge(tool).charge==80,"charged in assembly")
	expect(act(1,"mount","",tool.id) and w.data.equipped[1].hammer==tool.id,"mount")
	resume_world()
	expect(w.data.equipped[1].hammer==tool.id,"restore mount")
	expect(act(1,"test","armory",tool.id),"test bench")
	expect(not w.data.equipped[1].has("hammer"),"removed when transferred")
	advance(2.2)
	expect(act(1,"collect","armory"),"tested")
	tool=find_item("hammer")
	expect(w.cartridge(tool).charge==68 and tool.hp<100,"wear")
	w.fill_bin("bag1","r160",1)
	expect(not act(1,"swap","armory",tool.id,"",find_item("r160").id),"reject incompatible")
	expect(act(1,"remove","armory",tool.id),"remove cartridge")
	expect(find_item("pc80").charge==68 and find_item("pc80").id==tank.id,"preserve energy")
	expect(act(1,"swap","armory",tool.id,"",tank.id),"install")
	w.fill_bin("bag1","head",1)
	var spare=find_item("head").id
	expect(act(1,"swap","armory",tool.id,"",spare) and find_item("head").id!=spare,"exchange")
	expect(act(1,"unpack","armory",tool.id) and find_item("pc80").charge==68,"disassemble")
	approach(1,"steam")
	expect(act(1,"charge","steam",find_item("r160").id),"large reservoir")
	advance(3)
	g.loco.s.pressure=5
	advance(0.1)
	expect(act(1,"collect","steam") and absf(find_item("r160").charge-10)<0.01,"partial on pressure loss")
	w.fill_bin("bag1","bolt",4)
	expect(act(1,"drop","",find_item("bolt").id,"",4),"drop bolts")
	expect(w.data.sites.keys().filter(func(k):return k.begins_with("loose") and w.data.bins[k][0].k=="bolt").size()==4,"loose bolts")
	expect(journal.save(g) and journal.save(g),"rotate")
	var f=FileAccess.open(journal.path,FileAccess.WRITE)
	f.store_string("incomplete")
	f.close()
	var another=Crew.new()
	another.join(1)
	expect(journal.restore(another) and another.stock.next_uid==w.next_uid,"backup")
	for ext in ["",".bak",".tmp"]:
		if FileAccess.file_exists(journal.path+ext):
			DirAccess.remove_absolute(journal.path+ext)
	print("EXPEDITION ",checks," checks, ",failures," failures")
	quit(int(failures>0))
