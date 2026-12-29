extends SceneTree
const Crew=preload("res://src/crew.gd")
const Journal=preload("res://src/journal.gd")
var checks:=0
var failures:=0

func expect(ok,label):
	checks+=1
	if not ok:
		printerr("FAIL ",label)
		failures+=1

func running_checks():
	var sim=Crew.new()
	sim.join(1)
	var p=sim.players[1]
	var start=Crew.DRIVER
	p.pos=start
	sim.walk(1,Vector2.RIGHT,0.,0.)
	sim.tick_player(1,.03)
	var stride=p.pos.x-start.x
	p.pos=start
	sim.walk(1,Vector2.RIGHT,0.,0.,true)
	sim.tick_player(1,.03)
	expect(stride>0 and p.pos.x-start.x>stride*1.6,"sprint speed")
	expect(p.stamina<100.,"sprint drain")
	p.stamina=.1
	sim.tick_player(1,.03)
	expect(p.exhausted,"exhaustion")
	sim.tick_player(1,.03)
	expect(p.stamina>0. and p.exhausted,"recover while walking")
	sim.walk(1,Vector2.ZERO,0.,0.)
	for i in 180: sim.tick_player(1,.02)
	expect(not p.exhausted,"recover after rest")

func stride(sim,direction,metres):
	var player=sim.players[1]
	for i in roundi(metres*40):
		player.pos=sim.constrain(player.pos,player.pos+direction*.025)

func bridge_checks():
	var sim=Crew.new()
	sim.join(1)
	var p=sim.players[1]
	var keys=["regulator","reverser","brake","independent","sander","whistle","headlight","pressure","speed","pipe","sand"]
	for key in keys:
		expect(sim.reachable(1,key),"reach from driving position "+key)
	var seq_no=1
	expect(sim.start(1,"headlight",0,seq_no) and not sim.loco.s.headlight,"lights off")
	p.pos=Vector3(1.04,0,0)
	for key in keys:
		seq_no+=1
		expect(not sim.reachable(1,key) and not sim.start(1,key,0,seq_no),"no duplicate in boiler room "+key)
	expect(not sim.loco.s.headlight,"remote switch rejected")
	p.pos=Crew.DRIVER
	expect(sim.start(1,"headlight",0,seq_no+1) and sim.loco.s.headlight,"lights on")
	p.pos=Vector3(-.84,0,0)
	for key in ["damper","injector","door","temperature","water","emergency"]:
		expect(sim.reachable(1,key),"retained boiler function "+key)

func deck_checks():
	for side in [-1,1]:
		var sim=Crew.new()
		sim.join(1)
		sim.loco.s.speed=7.
		var p=sim.players[1]
		p.pos=Vector3(0,0,1.68)
		var out=Vector3.RIGHT*side
		stride(sim,out,2.77)
		stride(sim,Vector3.FORWARD,6.8)
		expect(absf(p.pos.y-3.26)<.01,"walk up hull")
		stride(sim,-out,2.77)
		stride(sim,Vector3.FORWARD,.72)
		expect(sim.start(1,"regulator",0,1),"upper regulator")
		sim.release(1)
		stride(sim,Vector3.BACK,5.18)
		stride(sim,out,2.77)
		stride(sim,Vector3.BACK,3.38)
		expect(absf(p.pos.y-6.04)<.01,"roof stairs")
		stride(sim,-out,1.3)
		stride(sim,Vector3.BACK,7.85)
		expect(sim.Ark.climb(sim,1),"board ladder")
		for i in 145: sim.step(1./60)
		expect(absf(p.pos.y-3.26)<.01 and sim.loco.s.position>1,"descend moving wagon")
		expect(sim.Ark.climb(sim,1),"climb back")
		for i in 145: sim.step(1./60)
		expect(absf(p.pos.y-6.04)<.01,"back to roof")
		stride(sim,Vector3.FORWARD,7.82)
		stride(sim,out,1.25)
		stride(sim,Vector3.FORWARD,3.4)
		stride(sim,-out,2.77)
		stride(sim,Vector3.FORWARD,4.49)
		stride(sim,out,2.77)
		stride(sim,Vector3.BACK,6.8)
		stride(sim,-out,2.77)
		expect(absf(p.pos.x)<.12 and p.pos.y==0 and absf(p.pos.z-1.68)<.15,"return to boiler room")

func _initialize():
	running_checks()
	bridge_checks()
	deck_checks()
	var g=Crew.new()
	g.join(1)
	g.join(2)
	g.world_seed=72913
	var s=g.loco.s
	expect(g.Rail.toggle(g,1) and g.turns[370],"first switch")
	s.position=554.99
	s.speed=2.
	g.step(1./60)
	expect(s.position==555. and s.speed==0.,"buffer stop")
	s.position=0.
	expect(g.Rail.toggle(g,1) and not g.turns[370],"leave siding")
	s.position=645.
	expect(g.Rail.toggle(g,1) and g.turns[900],"second switch")
	s.position=1449.
	expect(g.Rail.active_line(g)==900 and g.Rail.shift(g)<-60.,"independent branch")
	g.players[2].pos=Vector3(-.6,0,1.58)
	expect(g.start(2,"bucket",0,1),"guest carries bucket")
	var journal=Journal.new("probe_%d_%d"%[OS.get_process_id(),Time.get_ticks_usec()])
	expect(journal.save(g),"save")
	expect(g.bucket.owner==2,"no live mutation")
	var other=Crew.new()
	other.join(1)
	expect(journal.restore(other),"restore")
	expect(other.world_seed==72913 and other.turns==g.turns,"rails restored")
	expect(other.players.size()==1 and other.bucket.owner==0,"guest releases bucket")
	expect(other.loco.s.position==1449. and other.Rail.active_line(other)==900,"location restored")
	DirAccess.remove_absolute(journal.path)
	print("JOURNEY ",checks," checks, ",failures," failures")
	quit(int(failures>0))
