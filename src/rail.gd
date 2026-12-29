extends RefCounted
const R=preload("res://src/route.gd")
# Chainage at the pilot, matching next_switch() and the route chart.
const PILOT=35.
const LOOK=400.
const WARNING=260.
const CHANGES=[0,300,370,590,600,900,1200,1500]

static func next_switch(g):
	var s=g.loco.s
	var north=s.position+PILOT
	var cycle=floori((north-370.)/1800.)
	var spur=cycle*1800.+370.
	return spur if north<=spur+1 else (spur+530. if north<spur+530. else spur+1800.)

static func choice(g,n):
	return g.turns.get(int(n),false)

static func toggle(g,id):
	var n=next_switch(g)
	var p:Vector3=g.players[id].pos
	if p.z>3.65 or p.y>3.27 or absf(p.x)>2.08:
		return g.fail(id,"Переведите стрелку из кабины")
	if active_line(g)>=0: return g.fail(id,"На ветке нет стрелок впереди")
	if n-g.loco.s.position<PILOT: return g.fail(id,"Состав уже на стрелке")
	g.turns[int(n)]=not choice(g,n)
	return true

static func travel(g,previous):
	var s=g.loco.s
	if active_line(g)>=0: return
	var cycle=floori((s.position+470.)/1800.)
	var limit=cycle*1800.+555.
	if choice(g,cycle*1800.+370.) and s.position>=limit and previous<=limit:
		s.position=limit
		s.speed=0.
		s.regulator=0.

static func active_line(g)->int:
	return R.fork(g.turns,g.loco.s.position+PILOT)

static func shift(g)->float:
	return R.track_x(g.turns,g.loco.s.position)


static func direction(g)->int:
	var s=g.loco.s
	return -1 if s.speed<-.01 or (absf(s.speed)<=.01 and s.reverser<0.) else 1

static func speed_at(g,n:float)->int:
	var cycle=floori(n/1800.)
	var u=n-cycle*1800.
	var line=R.fork(g.turns,n)
	if u>=370. and u<600. and line<0 and choice(g,cycle*1800+370): return 20
	if line>=0 and u>=900. and u<1200.: return 35
	if u>=1200. and u<1500.: return 45
	# Match the 600 m bends and tighter 300 m bends in Route.baseline.
	var long_start=R.Regions.roll(g.world_seed,cycle,0,42)%3
	var slot=floori(u/300.)
	return 80 if slot==long_start or slot==long_start+1 else 60

static func limit(g)->int:
	return speed_at(g,g.loco.s.position+PILOT)

static func ahead(g)->Dictionary:
	var dir=direction(g)
	var n:float=g.loco.s.position+PILOT
	var current=speed_at(g,n)
	var grade=dir*R.grade(g.loco.s.position+dir*LOOK)
	var cycle=floori(n/1800.)
	for extra in 2:
		var base=(cycle+extra*dir)*1800
		for i in CHANGES.size():
			var edge:int=base+CHANGES[i if dir>0 else -1-i]
			var metres:float=dir*(edge-n)
			if metres<0.: continue
			if dir>0 and posmod(edge,1800)==590 and current==20:
				return {"distance":metres,"speed":0,"grade":grade}
			var speed=speed_at(g,edge+dir*.01)
			if speed!=current:
				return {"distance":metres,"speed":speed,"grade":grade}
	return {"distance":0.,"speed":current,"grade":grade}
