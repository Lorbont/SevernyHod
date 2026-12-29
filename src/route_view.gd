extends RefCounted
const Route=preload("res://src/route.gd")
const Crew=preload("res://src/crew.gd")
var saved={}
var frames=[]

# Simulation, IK and interaction tests use the unbent floor plan.
# Project only after animation, then restore before the next simulation view.
func restore():
	for node in saved:
		if is_instance_valid(node): node.transform=saved[node]
	saved.clear()

func set_pose(node,pose:Transform3D):
	saved[node]=node.transform
	node.transform=pose*node.transform

func coach(z:float)->Transform3D:
	var i=clampi(1+floori((z-Crew.CAR_START)/Crew.CAR_LEN),0,frames.size()-1)
	return frames[i]

func passenger(p:Vector3)->Transform3D:
	var seam=roundi((p.z-Crew.CAR_START)/Crew.CAR_LEN)
	var dz=p.z-Crew.CAR_START-seam*Crew.CAR_LEN
	if seam<0 or seam+1>=frames.size() or absf(dz)>.95: return coach(p.z)
	var t=smoothstep(-.95,.95,dz)
	var a:Transform3D=frames[seam]
	var b:Transform3D=frames[seam+1]
	var basis=a.basis.slerp(b.basis,t)
	return Transform3D(basis,(a*p).lerp(b*p,t)-basis*p)

func project(game):
	var g=game.g
	var cab=game.cab
	var world=game.world
	var seed_id:int=g.world_seed
	var distance:float=g.loco.s.position
	var turns=g.turns
	frames.clear()
	var engine=Route.pose(seed_id,distance,-3.3,5.25,turns)
	frames.append(engine)
	for i in cab.count:
		frames.append(Route.pose(seed_id,distance,Crew.CAR_START+Crew.CAR_LEN*(i+.5),3.,turns))
	set_pose(cab,engine)
	set_pose(cab.deck,engine.affine_inverse())
	set_pose(cab.bucket,engine.affine_inverse()*passenger(cab.bucket.position))
	for node in cab.deck.get_children():
		if node!=cab.factory: set_pose(node,coach(node.position.z))
	var factory=cab.factory
	for i in factory.sections.size(): set_pose(factory.sections[i],frames[i])
	for id in game.people:
		var actor=game.people[id]
		set_pose(actor,passenger(actor.position))
	var rider=g.players[game.local_id].pos
	set_pose(game.cam,passenger(rider))
	for spark in world.sparks:
		if spark.visible: set_pose(spark,engine)
	if world.snow.visible: world.snow.global_position=game.cam.global_position+Vector3(-3,6,0)
