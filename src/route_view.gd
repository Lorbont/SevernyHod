extends RefCounted
const Route=preload("res://src/route.gd")
const Crew=preload("res://src/crew.gd")
var saved={}
var frames=[]
var seed_id:int
var distance:float
var terrain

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
	if absf(p.x)>2.08 or p.y<-.01: return outdoors(p,p.y)
	var seam=roundi((p.z-Crew.CAR_START)/Crew.CAR_LEN)
	var dz=p.z-Crew.CAR_START-seam*Crew.CAR_LEN
	if seam<0 or seam+1>=frames.size() or absf(dz)>.95: return coach(p.z)
	var t=smoothstep(-.95,.95,dz)
	var a:Transform3D=frames[seam]
	var b:Transform3D=frames[seam+1]
	var basis=a.basis.slerp(b.basis,t)
	return Transform3D(basis,(a*p).lerp(b*p,t)-basis*p)

func outdoors(p:Vector3,feet:float)->Transform3D:
	if p.y< -15 or (p.x>7 and p.x<58):
		var north=distance+23.65-p.z
		var site=Route.Regions.nearest(seed_id,north)
		var at=Route.Regions.station(seed_id,site)
		if absf(north-at)<56: return Route.pose(seed_id,distance,distance+23.65-at,1.)
	return Route.ground(seed_id,distance,p,feet)

func prop(g,p:Vector3)->Transform3D:
	if absf(p.x)<=2.08 and p.y>=-.5: return coach(p.z)
	return outdoors(p,terrain.at(g,p))

func project(game):
	var g=game.g
	var cab=game.cab
	var world=game.world
	terrain=g.stock.field.terrain
	seed_id=g.stock.data.world_seed
	distance=g.loco.s.position
	frames.clear()
	var engine=Route.pose(seed_id,distance,-3.3,5.25)
	frames.append(engine)
	for i in cab.count:
		frames.append(Route.pose(seed_id,distance,Crew.CAR_START+Crew.CAR_LEN*(i+.5),3.))
	set_pose(cab,engine)
	set_pose(cab.deck,engine.affine_inverse())
	set_pose(cab.bucket,engine.affine_inverse()*prop(g,cab.bucket.position))
	for node in cab.deck.get_children():
		if node!=cab.factory: set_pose(node,coach(node.position.z))
	var factory=cab.factory
	for i in factory.sections.size(): set_pose(factory.sections[i],frames[i])
	for node in factory.loose.values():
		set_pose(node,prop(g,node.position))
	for node in factory.scenery.values():
		set_pose(node,Route.pose(seed_id,distance,node.position.z,1.))
	for id in game.people:
		var actor=game.people[id]
		set_pose(actor,passenger(actor.position))
	set_pose(game.cam,passenger(g.players[game.local_id].pos))
	for enemy in world.foes.values(): set_pose(enemy,outdoors(enemy.position,enemy.position.y))
	for bolt in world.bolts.values(): set_pose(bolt,prop(g,bolt.position))
	for spark in world.sparks:
		if spark.visible: set_pose(spark,engine)
	if world.snow.visible: world.snow.global_position=game.cam.global_position+Vector3(-3,6,0)
