extends RefCounted

const SPAWNS=[Vector3(.68,.045,1.35),Vector3(-.62,.045,4.95),Vector3(.56,.045,21.5)]
const REST=.045

static func prepare(s,reset:=false):
	if not reset and s.has("wrenches"): return
	s.wrenches=[]
	for spot in SPAWNS:
		if spot.z>3.35+8.*s.cars.size(): continue
		s.wrenches.append({"owner":0,"pos":spot,"vel":Vector3.ZERO,"yaw":.67,"floor":0.})

static func held(p)->int:
	return p.slots[p.equipped] if p.equipped>=0 else p.loose

static func sync(g):
	var tools=g.loco.s.wrenches
	for i in tools.size():
		var key="wrench"+str(i)
		if tools[i].owner==0: g.points[key]=tools[i].pos
		else: g.points.erase(key)

static func can_reach(p,w)->bool:
	return absf(p.pos.y-w.floor)<.55 and (p.pos+Vector3.UP).distance_to(w.pos)<1.92

static func action(g,id:int,op:String,index:int)->bool:
	if not g.players.has(id): return false
	var p=g.players[id]
	var tools=g.loco.s.wrenches
	if p.reading or p.has("climb") or p.use!="": return false
	if g.bucket.owner==id: return g.fail(id,"Поставьте ведро клавишей G")
	if op=="take_tool":
		if held(p)>=0 or index<0 or index>=tools.size(): return false
		var w=tools[index]
		if w.owner!=0 or not can_reach(p,w): return g.fail(id,"Подойдите к ключу")
		w.owner=id
		w.vel=Vector3.ZERO
		p.loose=index
	elif op=="slot":
		if index<0 or index>=3: return false
		if p.loose>=0:
			if p.slots[index]>=0: return g.fail(id,"Слот занят. Выберите свободный")
			p.slots[index]=p.loose
			p.loose=-1
		elif p.slots[index]<0: return false
		p.equipped=-1 if p.equipped==index else index
	elif op=="throw_tool":
		var i=held(p)
		if i<0: return false
		release_tool(p,tools[i],true)
		if p.equipped>=0: p.slots[p.equipped]=-1
		p.equipped=-1
		p.loose=-1
	else: return false
	sync(g)
	g.loco.sound.emit("click","hand_"+str(id))
	return true

static func release_tool(p,w,toss:bool):
	w.owner=0
	w.floor=p.pos.y
	w.pos=p.pos+Vector3.UP*1.17
	w.yaw=p.yaw+.45
	var forward=Vector3.FORWARD.rotated(Vector3.UP,p.yaw)
	w.vel=forward*(2.45*cos(p.pitch))+Vector3.UP*(.95+2.35*sin(p.pitch)) if toss else Vector3.DOWN

static func step(g,dt:float):
	# The reference frame is attached to the train. Deck bounds keep a
	# thrown spanner recoverable, even on the outside steps.
	for w in g.loco.s.wrenches:
		if w.owner!=0 or w.vel==Vector3.ZERO: continue
		var before:Vector3=w.pos
		w.vel.y-=9.81*dt
		var to:Vector3=before+w.vel*dt
		var floor_pos:=Vector3(before.x,w.floor,before.z)
		var deck:Vector3=g.constrain(floor_pos,Vector3(to.x,w.floor,to.z))
		if deck.z>27.65 and deck.x<.61 and deck.z<3.65+8.*g.loco.s.cars.size():
			deck.x=.61
		if absf(deck.x-to.x)>.0001: w.vel.x*=-.23
		if absf(deck.z-to.z)>.0001: w.vel.z*=-.23
		w.floor=deck.y
		w.yaw+=dt*3.8
		if to.y<=deck.y+REST:
			to.y=deck.y+REST
			w.vel.y=absf(w.vel.y)*.21
			w.vel*=.59
			if w.vel.length()<.32: w.vel=Vector3.ZERO
		w.pos=Vector3(deck.x,to.y,deck.z)
	sync(g)
