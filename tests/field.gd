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


func _initialize():
	g.join(1)
	g.join(3)
	approach(1,"ramp")
	g.loco.s.speed=1
	expect(not act(1,"deploy","ramp"),"no moving exit")
	g.loco.s.speed=0
	g.loco.s.position=139
	expect(not act(1,"deploy","ramp"),"out of range")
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
	var original_pos=p.pos
	resume_world()
	expect(g.players.size()==1 and g.players[1].pos==original_pos,"host position")
	expect(not w.data.bins.has("bag3") and w.data.sites.keys().any(func(k):return k.begins_with("pack")),"guests drop")
	expect(w.count(w.data.bins.bag1,"iron")==4,"restore bag")
	expect(g.loco.s.parked and w.data.deployed,"park restored")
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
