extends SceneTree
const Crew=preload("res://src/crew.gd")
const Journal=preload("res://src/journal.gd")
var checks:=0
var failures:=0

func expect(ok,label):
	checks+=1
	if not ok:
		printerr("FAIL dispatch ",label)
		failures+=1

func _initialize():
	for mode in Crew.ORDERS.size():
		for station in 3:
			var card=Crew.Orders.brief(mode,station)
			expect(card.rows.size()==4 and card.notes.size()==2 and card.rows.all(
				func(row):return not row[0].is_empty() and not row[1].is_empty()),"card %d/%d"%[mode,station])
	var g=Crew.new()
	for i in [1,2,3]: g.join(i)
	g.players[1].pos=Vector3(-.69,3.26,-5.45)
	g.players[2].pos=Vector3(.62,0.,.56)
	g.players[3].pos=Vector3(-.32,0.,7.14)
	var s=g.loco.s
	g.time=8.5
	expect(not g.start(3,"telegraph",6,1),"only on bridge")
	expect(g.start(1,"telegraph",6,1) and s.ticket==1 and s.trays==[1,1,1],"dispatch")
	expect(not g.paper(2,"take",1,1) and not g.paper(3,"quick",1,2),"printing")
	g.time+=2.
	expect(not g.paper(2,"take",1,2),"wrong station")
	for station in 3:
		var id=station+1
		expect(g.paper(id,"take",1,station) and g.players[id].note==[1,6,station,8.5],"take")
		expect(g.paper(id,"pin",1,station) and not g.players[id].reading,"pin")
		expect(not g.paper(id,"take",1,station),"empty tray")
		expect(g.paper(id,"pocket",1,station),"reopen")
	expect(not g.paper(1,"reply",1,0,1),"no captain reply")
	expect(g.paper(2,"reply",1,1,1) and g.paper(3,"reply",1,2,3) and s.responses==[0,1,3],"responses")
	expect(g.paper(2,"reply",1,1,2) and s.responses==[0,2,3],"ready")
	var remote=Crew.new()
	var packet=g.encode_frame()
	remote.apply(remote.decode_frame(packet))
	expect(packet.size()<1350 and remote.loco.s.pins==s.pins and remote.players[3].reading,"network")
	var j=Journal.new("dispatch_%d_%d"%[OS.get_process_id(),Time.get_ticks_usec()])
	var restored=Crew.new()
	restored.join(1)
	expect(j.save(g) and j.restore(restored),"save and restore")
	expect(restored.loco.s.responses==[0,2,3] and restored.loco.s.pins==s.pins,"saved posts")
	expect(restored.players[1].note==g.players[1].note and not restored.players[1].reading,"saved pocket")
	DirAccess.remove_absolute(j.path)
	expect(g.paper(1,"fold",1,0) and g.paper(1,"reprint",1,0),"print copy")
	expect(s.ticket==1 and s.trays==[1,0,0] and s.responses==[0,2,3],"unchanged order")
	g.time+=2.
	expect(g.paper(1,"take",1,0) and g.players[1].note==[1,6,0,8.5],"original time")
	expect(g.paper(1,"fold",1,0) and g.start(1,"telegraph",6,2),"repeat mode")
	expect(s.ticket==2 and s.trays==[2,2,2] and s.responses==[0,0,0],"reset")
	g.time+=2.
	expect(not g.paper(2,"reply",1,1,2) and not g.paper(2,"reply",2,1,2),"old slip")
	expect(g.paper(2,"pin",1,1) and s.pins[1].is_empty(),"unpin obsolete")
	expect(g.paper(2,"quick",2,1) and s.responses==[0,1,0],"quick acceptance")
	var old={"cold":false,"order":4,"ack":true,"reply":1}
	Crew.Orders.restore(old,42.)
	expect(old.ticket==1 and old.order==6 and old.responses==[0,1,0],"legacy order")
	print("DISPATCH ",checks," checks, ",failures," failures, ",packet.size()," B")
	quit(int(failures>0))
