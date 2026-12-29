extends SceneTree
const Crew=preload("res://src/crew.gd")
const Journal=preload("res://src/journal.gd")
var checks:=0
var failures:=0
var g=Crew.new()
var seq:=0

func expect(ok,label):
	checks+=1
	if not ok:
		printerr("FAIL watch ",label)
		failures+=1

func act(id,key,mode:=0):
	seq+=1
	return g.start(id,key,mode,seq)

func hold(id,key,duration:float,delta:=0.,mode:=0):
	if not act(id,key,mode): return false
	if delta!=0.: g.adjust(id,seq,delta)
	for j in ceili(duration*60.):
		g.walk(id,Vector2.ZERO,0.,0.)
		g.step(1./60)
	g.release(id)
	return true

func advance(seconds):
	for i in roundi(12.*seconds): g.step(1./12)

func _initialize():
	g.world_seed=72913
	g.join(1)
	g.cold_start()
	g.join(2)
	g.join(3)
	var s=g.loco.s
	var drive=g.players[1]
	var stoker=g.players[2]
	var tech=g.players[3]
	expect(s.cold and not s.lit and s.air==0 and s.pressure==0 and s.voltage==0,"cold")
	advance(2.)
	expect(s.position==0 and s.fire==150. and s.pressure==0,"cold stand")
	expect(hold(1,"damper",.75,42.) and s.damper==80.,"damper")
	expect(act(1,"ignite") and s.lit,"ignition")
	drive.pos=Crew.DRIVER
	stoker.pos=Vector3(-.84,0,.1)
	expect(not act(3,"telegraph") and not act(1,"answer"),"post permissions")
	expect(act(1,"telegraph",4) and s.order==4 and not s.ack,"call")
	expect(act(2,"answer") and s.reply==4 and s.ack,"reply")
	expect(not act(1,"telegraph",8),"invalid order")
	expect(hold(3,"generator",1.1,70.),"generator")
	tech.pos.z=8.25
	expect(hold(3,"compressor",1.1,70.),"compressor")
	tech.pos.z=10.45
	expect(hold(3,"pump",1.1,70.),"pump")
	advance(10.)
	expect(s.pressure<2. and s.voltage<25.,"inertia")
	advance(104.)
	expect(s.pressure>8 and s.pressure<13 and not s.cold,"ready to depart")
	expect(s.voltage>95. and s.air>80. and s.pipe==2.,"power & air")
	expect(act(1,"purge"),"open drain")
	advance(6.)
	expect(s.condensate<1. and act(1,"purge") and not s.purge,"close drain")
	expect(hold(1,"brake",1.6,-100.) and s.brake==0,"release")
	advance(13.)
	expect(s.pipe>4.99,"charged line")
	expect(hold(1,"reverser",.8,70.) and hold(1,"regulator",.75,45.),"depart")
	advance(15.)
	expect(s.position>4. and s.speed>1.,"moving")
	var start=s.tank
	expect(hold(2,"injector",1.55,100.) and s.flow>200.,"water supply")
	expect(hold(3,"pump",1.15,-100.) and s.flow==0.,"isolate feed")
	expect(hold(3,"pump",1.15,70.) and s.flow>200.,"restore feed")
	expect(s.tank<start,"tank drawn down")
	var water=s.water
	var litres=s.tank
	g.step(1./60)
	expect(absf((s.water-water)*g.loco.c.boilerL*.01-(litres-s.tank)+s.production/3600.)<.00001,"feed mass")
	stoker.pos=Vector3(-.74,0,1.58)
	expect(act(2,"bucket") and hold(2,"hopper",2.1),"fetch")
	stoker.pos=Vector3(.1,0.,.2)
	expect(act(2,"door"),"door")
	advance(.8)
	var before=s.bed[4]
	expect(hold(2,"fire",.9,0.,12),"shovel")
	expect(s.bed[4]>before+4.8 and s.bed[3]<before and absf(g.bucket.kg-20.)<.001,"targeted five kg")
	expect(s.heat[4]<s.heat[3],"fresh coal cools")
	expect(not act(2,"ashpan"),"open door interlock")
	expect(act(2,"door"),"close door")
	advance(.76)
	expect(hold(2,"ashpan",3.1) and s.ash<.1,"de-ash")
	tech.pos=Vector3(0,0,6.05)
	s.oil=3.
	expect(hold(3,"lubricator",3.1) and s.oil>99.,"oil")
	s.bearing_temp=157.
	s.pipe_stress=98.
	advance(.5)
	expect(s.leak and s.aux_demand>40.,"overheat leak")
	tech.pos.z=10.45
	expect(not act(3,"repair"),"isolate first")
	tech.pos.z=8.25
	expect(act(3,"bypass") and s.bypass,"bypass")
	tech.pos.z=10.45
	expect(hold(3,"repair",4.6) and not s.leak,"repair")
	tech.pos.z=8.25
	expect(act(3,"bypass") and not s.bypass,"restore main")
	tech.pos=Vector3(1.48,0,1.36)
	expect(not act(3,"bearing"),"external only")
	tech.pos=Vector3(2.77,0,1.36)
	expect(hold(3,"bearing",4.1) and s.bearing_temp<40.,"bearing")
	var copy=Crew.new()
	copy.apply(bytes_to_var(var_to_bytes(g.snapshot())))
	expect(copy.loco.s.bed==s.bed and copy.loco.s.reply==s.reply and copy.loco.s.pump==s.pump,"net snapshot")
	var j=Journal.new("watch_%d_%d"%[OS.get_process_id(),Time.get_ticks_usec()])
	expect(j.save(g),"save")
	copy=Crew.new()
	copy.join(1)
	expect(j.restore(copy) and copy.loco.s.heat==s.heat and copy.loco.s.bypass==s.bypass and copy.loco.s.order==s.order,"restore")
	DirAccess.remove_absolute(j.path)
	var bench=Crew.EngineModel.new()
	var b=bench.s
	b.brake=100.
	b.speed=20.
	b.brake_temp=320.
	bench.step(.05)
	expect(b.brake_n>0. and bench.brake_fraction(2.)<.3,"hot brakes")
	b.air=0.
	b.compressor=0.
	b.pipe=2.
	b.brake=0.
	bench.step(.1)
	expect(b.pipe==2.,"no reservoir")
	bench.emergency()
	bench.step(.1)
	expect(b.pipe==0. and bench.brake_fraction(0.)==bench.c.emergencyDecel,"emergency override")
	print("WATCH ",checks," checks, ",failures," failures")
	quit(int(failures>0))

