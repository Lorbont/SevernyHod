extends SceneTree

const Rail=preload("res://src/rail.gd")
const Route=preload("res://src/route.gd")
var failures=0
var checks=0

func expect(ok:bool,what:String):
	checks+=1
	if not ok:
		if failures<10: printerr("FAIL ",what)
		failures+=1

func _initialize():
	var s={"position":0.,"speed":12.,"reverser":50.}
	var g={"loco":{"s":s},"world_seed":72913,"turns":{}}
	expect(Route.grade(260.)==0. and absf(Route.grade(750.)-16.)<.001,"starter gradient")
	for d in range(-14400,14401,7):
		var n=d+Route.Regions.RAMP
		var m=Route.grade(d)
		expect(absf(m)<=20.,"gradient envelope")
		expect(absf((Route.rise(n+.5)-Route.rise(n-.5))*1000.-m)<.01,"continuous elevation")
		var chord=Route.offset(g.world_seed,n+.5)-Route.offset(g.world_seed,n-.5)+Vector3.FORWARD
		expect(absf(chord.length()-1.)<.00023,"track length")
	for i in range(-8,9):
		var n=i*1800.+1330.
		var slope=(Route.rise(n+110.)-Route.rise(n-110.))/220.
		for dx in range(-110,111,10):
			expect(absf(Route.rise(n+dx)-Route.rise(n)-slope*dx)<.001,"straight tunnel")
		for c in [i*1800.,i*1800.+300.,i*1800.+1500.]:
			expect(absf(Route.grade(c+.001)-Route.grade(c-.001))<.001,"continuous slope")
	for forward in [true,false]:
		s.speed=14. if forward else -14.
		for n in range(-2400,5000,11):
			s.position=n-Rail.PILOT
			var dir=Rail.direction(g)
			var advance=Rail.ahead(g)
			var initial=Rail.limit(g)
			var edge=n+dir*advance.distance
			expect(advance.distance>=0. and advance.distance<=1500.,"sign in range")
			expect(absf(advance.grade-dir*Route.grade(s.position+dir*400.))<.0001,"signed grade")
			expect(Rail.speed_at(g,edge-dir*.01)==initial,"approach")
			expect(Rail.speed_at(g,edge+dir*.01)==advance.speed and advance.speed!=initial,"next sign")
			expect(s.speed==(14. if forward else -14.),"no auto braking")
	s.speed=0.
	s.position=1090.
	expect(Rail.ahead(g).speed==45 and Rail.ahead(g).distance==75.,"tunnel approach")
	g.turns[900]=true
	expect(Rail.limit(g)==35,"diverging line")
	s.position=1300.
	s.reverser=-50.
	expect(Rail.ahead(g).speed==35 and Rail.ahead(g).distance==135.,"reverse tunnel exit")
	s.position=400.
	g.turns[370]=true
	expect(Rail.limit(g)==20 and Rail.ahead(g).distance==65.,"reverse siding")
	s.speed=2.
	expect(Rail.ahead(g).speed==0 and Rail.ahead(g).distance==155.,"buffer")
	var world=preload("res://src/world.gd").new()
	world.seed_id=g.world_seed
	world.view_radius=4
	world.update_boards(g)
	expect(world.boards.has(Vector3i(370,0,1)) and world.boards.has(Vector3i(370,1,1)),"two turnout boards")
	expect(world.boards.has(Vector3i(590,0,1)) and not world.boards.has(Vector3i(600,0,1)),"buffer boards")
	g.turns.clear()
	s.position=1090.
	world.update_boards(g)
	expect(world.boards.has(Vector3i(1200,1,1)) and world.boards[Vector3i(1200,1,1)][1].text=="45","tunnel warning")
	s.speed=-5.
	world.update_boards(g)
	expect(world.boards.has(Vector3i(1500,0,-1)) and not world.boards.has(Vector3i(1200,1,1)),"reversed boards")
	world.eco=true
	s.position=890.
	s.speed=14.
	world.refresh(g)
	var nearby=world.wanted.duplicate()
	expect(nearby.size()<81 and nearby.has(Vector2i(-1,7)) and nearby.has(Vector2i(0,7)),"both paths loaded")
	g.turns[900]=true
	world.refresh(g)
	expect(world.wanted==nearby,"no terrain churn on switch")
	expect(nearby.has(Vector2i(0,10)) and not nearby.has(Vector2i(0,4)),"forward priority")
	s.speed=-14.
	world.refresh(g)
	expect(world.wanted.has(Vector2i(0,4)) and not world.wanted.has(Vector2i(0,10)),"reverse priority")
	var edges={}
	var tri=preload("res://src/terrain.gd").coarse_indices()
	for idx in tri:
		if idx%33 in [0,32] or idx/33 in [0,32]: edges[idx]=true
	expect(edges.size()==128 and tri.size()<1536,"low terrain, complete borders")
	world.free()
	print("ROUTE ",checks," checks, ",failures," failures")
	quit(int(failures>0))

