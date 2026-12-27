extends "res://tests/stock.gd"
var fight_seq:=0
var combat=g.battle
var p
var b

func press(op):
	fight_seq+=1
	return combat.command(g,1,op,fight_seq)

func advance(seconds):
	for i in roundi(seconds*60.0):
		g.step(1.0/60)

func terrain_checks():
	var sim=preload("res://src/crew.gd").new()
	sim.join(1)
	var stock=sim.stock
	stock.data.world_seed=72913
	var map=stock.field.terrain
	var left=map.mesh(72913,Vector2i(-2,1)).surface_get_arrays(0)
	var right=map.mesh(72913,Vector2i(-1,1)).surface_get_arrays(0)
	for row in 33:
		var i=row*33
		expect(is_equal_approx(left[Mesh.ARRAY_VERTEX][i+32].y,right[Mesh.ARRAY_VERTEX][i].y),"terrain seam")
		expect(left[Mesh.ARRAY_NORMAL][i+32].is_equal_approx(right[Mesh.ARRAY_NORMAL][i]),"normal seam")
		# Borders use the same material weights, even west of the railway.
		expect(left[Mesh.ARRAY_COLOR][i+32].is_equal_approx(right[Mesh.ARRAY_COLOR][i]),"climate seam")
	var climate=map.climate
	var found={}
	var rails={}
	for n in range(0,200000,100):
		var v=climate.sample(0,n)
		found[climate.biome(v)]=true
		rails[climate.rail(v)]=true
	expect(found.size()==climate.NAMES.size(),"all biomes along route")
	expect(rails.size()==4,"all track conditions")
	var original=climate.sample(-1234,2567)
	climate.setup(912)
	expect(not original.is_equal_approx(climate.sample(-1234,2567)),"different climates")
	climate.setup(72913)
	expect(original.is_equal_approx(climate.sample(-1234,2567)),"repeatable climate")
	expect(is_equal_approx(map.height(72913,52,40),-1.86),"flat platform")
	expect(is_equal_approx(map.height(72913,-7,1234),-1.86),"track clearance")
	var actor=sim.players[1]
	var fight=sim.battle
	fight.kit(stock,1)
	expect(fight.command(sim,1,"carbine",1),"draw aboard")
	for i in 33: sim.step(1./60)
	expect(fight.command(sim,1,"reload",2),"load aboard")
	for i in 160: sim.step(1./60)
	actor.yaw=-PI/2
	var hill=Vector3(-145,0,-205)
	for x in range(-400,-100,5):
		hill.x=x
		hill.y=map.at(sim,hill)
		if hill.y>4: break
	expect(hill.y>4 and stock.field.offboard(hill),"high western ground")
	var serial=3
	for pos in [actor.pos,Vector3(4,-.94,23.65),hill]:
		actor.pos=pos
		if serial==4:
			stock.data.deployed=true
			sim.loco.s.parked=true
			stock.data.changed=sim.time-2.
		expect(fight.command(sim,1,"attack",serial),"attack at "+str(pos))
		serial+=1
		for i in 65: sim.step(1./60)
		expect(fight.shots.is_empty(),"projectile completed")
	var drop=stock.drop_position(sim,1,.18)
	expect(absf(drop.y-map.at(sim,drop)-.18)<.001,"drop on slope")
	var step=sim.constrain(hill,hill+Vector3.RIGHT)
	expect(is_equal_approx(step.y,map.at(sim,step)),"walk across slope")

func _initialize():
	terrain_checks()
	g.join(1)
	p=g.players[1]
	b=p.fight
	expect(not press("hammer"),"no unowned weapon")
	combat.kit(w,1)
	var rifle=combat.equipped(g,1,"carbine")
	var hammer=combat.equipped(g,1,"hammer")
	expect(press("carbine"),"draw")
	advance(0.5)
	expect(not press("attack"),"empty magazine aboard")
	expect(press("holster"),"stow")
	advance(0.5)
	approach(1,"ramp")
	expect(act(1,"deploy","ramp"),"outpost")
	advance(1.2)
	p.pos=Vector3(10,-1.86,20.95)
	p.yaw=-PI/2
	p.pitch=0
	var victim=g.enemies.filter(func(e):return e.has("guard"))[0]
	expect(press("carbine"),"draw again")
	advance(0.45)
	expect(not press("attack") and w.cartridge(rifle).charge==80,"ammo independent")
	var kg=w.mass(w.data.bins.bag1)
	expect(press("reload"),"reload")
	advance(2.42)
	expect(rifle.rounds.is_empty(),"no instant reload")
	expect(not act(1,"drop","",rifle.id),"occupied")
	advance(0.11)
	expect(rifle.rounds.size()==6 and w.count(w.data.bins.bag1,"bolt")==6,"exact ammo")
	expect(is_equal_approx(w.mass(w.data.bins.bag1),kg),"no lost mass")
	expect(press("attack"),"shot")
	expect(not combat.command(g,1,"attack",fight_seq),"replay")
	expect(not press("attack"),"cycle")
	expect(rifle.rounds.size()==5 and w.cartridge(rifle).charge==70,"pay both")
	expect(g.battle.shots.size()==1 and victim.life==80,"finite flight")
	advance(0.32)
	expect(victim.life==52,"28 damage")
	advance(0.44)
	var old=w.cartridge(rifle)
	old.charge=0
	expect(not press("attack") and rifle.rounds.size()==5,"empty tank")
	expect(press("exchange"),"change")
	advance(1.71)
	expect(w.cartridge(rifle).charge==80 and w.by_id(w.data.bins.bag1,old.id).charge==0,"keep both")
	var regulator=combat.part(rifle,"adjuster")
	regulator.hp=0
	expect(not press("attack"),"regulator required")
	regulator.hp=100
	expect(press("hammer"),"switch")
	advance(0.5)
	expect(press("wind"),"start")
	advance(0.6)
	expect(not press("release") and w.cartridge(hammer).charge==80,"early cancel")
	victim.pos=Vector3(11.44,0,20.95)
	expect(press("attack"),"ordinary")
	advance(0.31)
	expect(victim.life==22 and w.cartridge(hammer).charge==80,"30 free hit")
	advance(0.4)
	for i in 3:
		expect(press("wind"),"prepare "+str(i))
		advance(0.82)
		expect(press("release"),"release "+str(i))
		advance(0.3)
		expect(not press("wind"),"piston returning")
		if i==0: expect(victim.life==0 and b.damage==55,"55 heavy hit")
		advance(0.95)
	expect(w.cartridge(hammer).charge==44,"three charges")
	expect(not press("wind"),"overheat")
	expect(press("attack"),"ordinary during cooldown")
	advance(1.9)
	expect(press("wind"),"cooldown over")
	expect(press("cancel") and b.action=="","cancel")
	w.cartridge(hammer).charge=0
	expect(not press("wind") and press("attack"),"zero pressure")
	advance(0.8)
	expect(press("holster"),"put away")
	advance(0.43)
	expect(act(1,"drop","",rifle.id),"drop loaded tool")
	var key="loose"+str(rifle.id)
	expect(act(1,"fetch",key,rifle.id),"pick loaded tool")
	approach(1,"armory")
	expect(act(1,"unpack","armory",rifle.id),"unpack")
	expect(w.count(w.data.bins.bag1,"bolt")==11,"remaining rounds returned")
	approach(1,"ramp")
	expect(act(1,"stow","ramp"),"depart")
	advance(1.2)
	expect(act(1,"deploy","ramp"),"come back")
	expect(g.enemies.any(func(e):return e.has("guard") and e.life==0),"defeat persisted")
	g.join(2)
	combat.kit(w,2)
	approach(2,"armory")
	var custom=combat.equipped(g,2,"carbine")
	var total=w.mass(w.data.bins.bag2)
	for mod_key in w.Rifle.OPTIONS:
		if not w.Rifle.slot(mod_key) in w.Rifle.FIT: continue
		var spare_part=w.data.bins.bag2.filter(func(t):return t.k==mod_key)[0]
		var base=combat.part(custom,w.Rifle.slot(mod_key))
		expect(act(2,"swap","armory",custom.id,"",spare_part.id),"install "+mod_key)
		custom=combat.equipped(g,2,"carbine")
		expect(combat.part(custom,w.Rifle.slot(mod_key)).id==spare_part.id,"installed uid")
		expect(w.by_id(w.data.bins.bag2,base.id)!=null,"returned uid")
	expect(is_equal_approx(total,w.mass(w.data.bins.bag2)),"mass after upgrades")
	expect(combat.command(g,2,"carbine",1),"custom draw")
	advance(0.31)
	expect(combat.command(g,2,"reload",2),"fast draw")
	advance(2.7)
	expect(custom.rounds.size()==9,"large magazine")
	var small=w.data.bins.bag2.filter(func(t):return t.k=="feed")[0]
	expect(not act(2,"swap","armory",custom.id,"",small.id),"prevent overflow")
	expect(custom.rounds.size()==9,"no lost ammo")
	expect(combat.shoot(g,2,g.players[2],custom),"custom shot")
	expect(w.cartridge(custom).charge==72,"eco charge")
	expect(is_equal_approx(combat.shots.back().vel.length(),65.0),"long barrel")
	w.Vest.kit(w,2)
	var vest=w.Vest.worn(w,2)
	var tank=w.Vest.part(vest,"r160")
	var person=g.players[2]
	person.yaw=0
	person.fight.life=100
	w.Vest.hit(g,2,Vector3.FORWARD,15)
	expect(person.fight.life==96 and tank.charge==156,"steam shield")
	expect(w.Vest.part(vest,"front").hp==88,"local wear")
	w.Vest.hit(g,2,Vector3.BACK,15)
	expect(person.fight.zone=="rear" and person.fight.received==5,"rear")
	w.Vest.hit(g,2,Vector3.RIGHT,15)
	expect(person.fight.zone=="pads","shoulders")
	w.Vest.hit(g,2,Vector3.RIGHT,15,true)
	expect(person.fight.zone=="collar","neck")
	w.Vest.hit(g,2,Vector3.FORWARD,15,false,9)
	expect(person.fight.pierced and person.fight.received==12,"penetration")
	var front=w.Vest.part(vest,"front")
	front.hp=1
	w.Vest.hit(g,2,Vector3.FORWARD,15)
	expect(front.hp==0,"destroyed plate")
	var before=tank.charge
	w.Vest.hit(g,2,Vector3.FORWARD,15)
	expect(person.fight.received==15 and tank.charge==before,"no phantom shield")
	expect(w.Vest.source(g,2,custom,8)==tank,"shared supply")
	expect(combat.command(g,2,"link",3),"disconnect")
	expect(w.Vest.source(g,2,custom,8)==w.cartridge(custom),"isolated")
	tank.charge=3
	expect(combat.command(g,2,"link",4),"reconnect")
	expect(w.Vest.source(g,2,custom,8)==w.cartridge(custom),"automatic fallback")
	print("BATTLE ",checks," checks, ",failures," failures")
	quit(int(failures>0))

