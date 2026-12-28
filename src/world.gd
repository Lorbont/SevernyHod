extends "res://src/workshop.gd"

const Regions=preload("res://src/regions.gd")
var tiles:={}
var flora=preload("res://src/flora.gd").new()
var seed_id:=-1
var next_refresh:=-1.0
const Route=preload("res://src/route.gd")
var tunnel
var second_portal
var foes := {}
var bolts := {}
var fog
var snow
var sun
var sparks := []
var tick := 0.0


func build():
	var env = Environment.new()
	var atmosphere = Sky.new()
	var sky = ProceduralSkyMaterial.new()
	sky.sky_top_color = Color("397596")
	sky.sky_horizon_color = Color("ffdeae")
	sky.ground_horizon_color = Color("e9c79d")
	sky.ground_bottom_color = Color("617579")
	atmosphere.sky_material = sky
	env.background_mode = Environment.BG_SKY
	env.sky = atmosphere
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("b8ceda")
	env.ambient_light_energy = 0.39
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.tonemap_exposure = 0.87
	env.fog_enabled = true
	env.fog_density = 0.008
	env.fog_light_color = Color("dbdacf")
	fog = env
	var sky_node = WorldEnvironment.new()
	sky_node.environment = env
	add_child(sky_node)
	make_snow()
	sun = DirectionalLight3D.new()
	add_child(sun)
	sun.rotation_degrees = Vector3(-32, -42, 0)
	sun.light_color = Color("ffdeb0")
	sun.light_energy = 0.68
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 33.0
	sun.directional_shadow_mode=DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.shadow_bias = 0.045
	sun.shadow_normal_bias = 1.4
	tunnel = group(self)
	for side in [-1, 1]:
		box(tunnel, Vector3(side * 4.4, 1.9, 0), Vector3(0.9, 8.52, 220), "383c40")
		for i in range(-8, 9):
			box(tunnel, Vector3(side * 3.94, 1.9, i * 12.7), Vector3(0.278, 8.52, 0.66), IRON)
			box(
				tunnel,
				Vector3(side * 3.78, 2.1, i * 12.7),
				Vector3(0.24, 0.4, 0.335),
				mat("ffaa4a", 0, 1.86)
			)
	box(tunnel, Vector3(0, 6.1, 0), Vector3(9.4, 1, 220), IRON)
	for end in [-1,1]:
		for side in [-1,1]:
			box(tunnel,Vector3(side*5.,1.9,end*110),Vector3(2,8.5,2),"696056")
			box(tunnel,Vector3(side*3.82,1.,end*111),Vector3(.32,5.8,.4),BRASS)
		box(tunnel,Vector3(0,6.53,end*110),Vector3(12,1.9,2),IRON)
		plaque(tunnel,Vector3(0,6.4,end*111.1),"ПЕРЕВАЛ",3.,Vector3(0,0 if end==1 else PI,0))
	for side in [-1,1]:
		for i in 12:
			var radius=15.+sin(i*4.3)*3.
			cyl(tunnel,Vector3(side*19.,-.2,i*17.-94.),14.4,radius*2,"54524b",Vector3(0.,i*.4,0.),7,.72)
			cyl(tunnel,Vector3(side*6.,7.+radius*.45,i*17.-94.),14.,radius*.9,"646058",Vector3(0,i*.7,0),8,.49)
	batch(tunnel)
	second_portal=tunnel.duplicate()
	add_child(second_portal)
	box(second_portal,Vector3(0,1.7,-75),Vector3(8,8,2),BLACK)
	for i in 26:
		sparks.append(box(self, Vector3.ZERO, Vector3(0.019, 0.034, 0.138), mat("ffad47", 0, 2)))


func update(g, dt):
	tick += dt
	var s = g.loco.s
	var pos: float = s.position
	Route.turns=g.stock.data.get("turns",{})
	if tick>=next_refresh or seed_id!=g.stock.data.world_seed or switch_hash!=hash(Route.turns):
		refresh(g)
		weather(g)
		next_refresh=tick+.25
	stream(g)
	for c in tiles:
		tiles[c].position=Route.tile(seed_id,c,pos)
	var tz=fposmod(pos - 1330 + 900, 1800) - 900
	tunnel.transform=Route.pose(seed_id,pos,tz,100.).translated_local(Vector3.BACK*tz)
	second_portal.transform=tunnel.transform
	var junction=floori((pos-430.)/1800.)*1800+900
	second_portal.position.x+=94. if Route.turns.get(junction,false) else -94.
	for i in sparks.size():
		var n = sparks[i]
		n.visible = s.slip
		if s.slip:
			var t := fposmod(tick * 2 + i * 0.116, 1)
			n.position = Vector3(
				(1 if i % 2 == 0 else -1) * (1.2 + t * 0.8),
				-1.42 + sin(t * PI) * 0.84,
				-6 + i % 4 * 1.76 + t * 1.52
			)
	var visible_ids := {}
	trace(g)
	for e in g.enemies:
		if absf(e.pos.z + pos) > 167 and not e.has("guard") or (e.get("life",1)<=0 and g.time-e.hurt>0.67):
			continue
		visible_ids[e.id] = true
		if not foes.has(e.id):
			var n = group(self)
			foes[e.id] = n
			cyl(n,Vector3(0,1.112,-0.063),0.226,0.706,"382824",Vector3(-0.2,0,0),7,1.32)
			ball(n,Vector3(0,1.612,-0.182),Vector3(0.339,0.394,0.351),"736450")
			cyl(n,Vector3(0,1.757,-0.188),0.19,0.178,IRON,Vector3(-0.18,0,0),8,0.65)
			cyl(n,Vector3(0,1.71,-0.188),0.217,0.035,RIM,Vector3(-0.18,0,0),8)
			cyl(n,Vector3(0,0.942,-0.025),0.281,0.093,BLACK,Vector3.ZERO,8)
			cyl(n,Vector3(0,1.32,-0.377),0.063,0.045,mat("f85b23",0,2.25),ZAX,7)
			for side in [-1, 1]:
				var leg=group(n,Vector3(0.143*side,0.869,0),"Leg"+str(side))
				rod(leg,Vector3.ZERO,Vector3(0,-0.422,-0.08),0.108,"3a393a")
				rod(leg,Vector3(0,-0.403,-0.08),Vector3(0,-0.789,0),0.086,BLACK)
				box(leg,Vector3(0,-0.774,-0.065),Vector3(0.188,0.17,0.31),IRON)
				var arm=group(n,Vector3(side*0.268,1.38,-0.125),"Arm"+str(side))
				rod(arm,Vector3.ZERO,Vector3(side*0.086,-0.32,0),0.097,IRON)
				rod(arm,Vector3(side*0.086,-0.32,0),Vector3(side*0.064,-0.432,-0.32),0.072,"745144")
				ball(arm,Vector3(side*0.064,-0.432,-0.32),Vector3.ONE*0.187,BLACK)
				ball(n, Vector3(side * 0.067, 1.69, -0.346), Vector3.ONE * 0.058, mat("ff6420", 0, 2.8))
			var bar=group(n,Vector3.UP*2.03,"Life")
			box(bar,Vector3.ZERO,Vector3(0.94,0.089,0.025),BLACK)
			box(bar,Vector3(0,0,0.025),Vector3(0.89,0.055,0.021),mat("ef7848",0,1.35)).name="Meter"
		var enemy = foes[e.id]
		enemy.position = g.battle.target_pos(g,e)
		enemy.rotation.y = e.get("yaw",signf(e.pos.x)*PI/2-PI)+PI
		enemy.rotation.z = 0.091 * sin(tick * 11) if e.search > 0 else 0.0
		var since:float=g.time-e.get("hurt",-10)
		enemy.rotation.x=1.53*smoothstep(0,0.58,since) if e.get("life",1)<=0 else maxf(0,0.22-since)
		for side in [-1,1]:
			var walk:float=sin(tick*8.6)*side*0.44 if e.search>0 else 0.0
			enemy.get_node("Leg"+str(side)).rotation.x=walk
			enemy.get_node("Arm"+str(side)).rotation.x=-walk*0.78+maxf(0,e.get("next",0.0)-g.time-1.11)*2.87
		var hp=enemy.get_node("Life")
		hp.visible=e.get("life",1)>0 and since<4.2
		if hp.visible and get_viewport().get_camera_3d():
			hp.global_basis=get_viewport().get_camera_3d().global_basis
			var ratio:float=e.life/g.stock.cfg.combat.enemyLife
			hp.get_node("Meter").scale.x=0.89*ratio
			hp.get_node("Meter").position.x=-0.445*(1-ratio)
	for k in foes.keys():
		if not visible_ids.has(k):
			foes[k].queue_free()
			foes.erase(k)


func trace(g):
	var active:={}
	for shot in g.battle.shots:
		var id=shot.round.id
		active[id]=true
		if not bolts.has(id):
			var bolt=group(self)
			cyl(bolt,Vector3.ZERO,0.026,0.46,RIM,ZAX,8)
			cyl(bolt,Vector3.BACK*0.31,0.016,0.54,mat("ffbe69",0,2.65),ZAX,6)
			bolts[id]=bolt
		var node=bolts[id]
		node.position=shot.pos
		node.look_at(shot.pos+shot.vel)
	for id in bolts.keys():
		if not active.has(id):
			bolts[id].queue_free()
			bolts.erase(id)

var pending=[]
var observer=Vector3.ZERO
var switch_hash=-1
var pick
func dirty(c):
	var start=c.y*128
	for n in Route.turns:
		if start+128>=n-20 and start<n+905: return true
	return false

func refresh(g):
	flora.terrain=g.stock.field.terrain
	var center=Regions.cell(observer,g.loco.s.position)
	var wanted={}
	var changed=seed_id!=g.stock.data.world_seed
	var rebranch=switch_hash!=hash(Route.turns)
	switch_hash=hash(Route.turns)
	pending.clear()
	for radius in 3:
		for i in range(-radius,radius+1):
			for j in range(-radius,radius+1):
				var c=center+Vector2i(i,j)
				if wanted.has(c): continue
				wanted[c]=radius
				if changed or not tiles.has(c) or (rebranch and dirty(c)): pending.append(c)
	for c in tiles.keys():
		if changed or not wanted.has(c) or (rebranch and dirty(c)):
			tiles[c].queue_free()
			tiles.erase(c)
		elif wanted[c]>=2 and tiles[c].has_node("Undergrowth"):
			tiles[c].get_node("Undergrowth").queue_free()
	seed_id=g.stock.data.world_seed

func stream(g):
	var center=Regions.cell(observer,g.loco.s.position)
	if not pending.is_empty():
		var c=pending.pop_front()
		tiles[c]=make_tile(c)
	for c in tiles:
		if abs(c.x-center.x)>1 or abs(c.y-center.y)>1 or tiles[c].has_node("Undergrowth"): continue
		var patch=group(tiles[c])
		patch.name="Undergrowth"
		flora.undergrowth(patch,c,seed_id)
		break

func tool(game):
	observer=game.g.players[game.local_id].pos
	if not pick:
		pick=group(game.cam)
		cyl(pick,Vector3(0,.13,0),.023,.63,WOOD)
		for s in [-1,1]:
			cyl(pick,Vector3(s*.105,.43,0),.047,.24,RIM,Vector3(0,0,s*1.35),7,.08)
		box(pick,Vector3(0,.43,0),Vector3(.1,.088,.09),BRASS)
	pick.visible=observer.y< -15 and game.g.players[game.local_id].fight.hand==""
	var t=game.g.time-game.g.players[game.local_id].get("strike_at",-5.)
	pick.position=Vector3(.32,-.37,-.59)
	pick.rotation=Vector3(-.25-1.22*sin(PI*clampf(t/.53,0.,1.)),.24,.19)

func road(tile,c):
	if c.x!=0: return
	var paving=[]
	var marks=[]
	for i in 64:
		var where=Vector3(54,-1.856,-i*2.-1.)
		var pt=Route.local(seed_id,c,where)
		var b=Route.local(seed_id,c,where+Vector3.FORWARD)
		var a=Route.local(seed_id,c,where+Vector3.BACK)
		var basis=Basis.looking_at(b-a,Vector3.UP)
		paving.append(Transform3D(basis.scaled_local(Vector3(1,1,a.distance_to(b)*.5)),pt))
		if i%3==0: marks.append(Transform3D(basis,pt+Vector3.UP*.044))
	track_batch(tile,paving,Vector3(6,.067,2.08),"454440")
	track_batch(tile,marks,Vector3(.12,.03,1.4),"d5c899")
	var start=c.y*128.
	for cycle in range(floori(start/1800.),floori((start+128)/1800.)+1):
		for branch in Route.branches(seed_id,cycle):
			var n=branch.x-18.
			if n<start or n>=start+128: continue
			var lever=group(tile,Route.local(seed_id,c,Vector3(-3.6,-1.86,start-n)))
			var chosen=Route.turns.get(int(branch.x),false)
			cyl(lever,Vector3.UP*.7,.1,1.4,IRON)
			rod(lever,Vector3.UP,Vector3(-.56 if chosen else .56,1.61,0),.062,RED)
			ball(lever,Vector3.UP*2.,Vector3.ONE*.42,mat("ec9832" if chosen else "54df92",0,3))
			plaque(lever,Vector3(0,1.82,.22),"J",.48)
	for j in 128:
		var n=start+j
		var gap=flora.terrain.river_gap(seed_id,0,n)
		if gap>24.: continue
		var frame=Route.pose(seed_id,start-Regions.RAMP,-j-.5,.5)
		var deck=group(tile)
		deck.transform=frame.translated_local(Vector3(0,-1.86,-j-.5))
		for s in [-1,1]:
			box(deck,Vector3(s*2.37,-.26,0),Vector3(.32,.68,1.03),IRON)
			box(deck,Vector3(s*2.43,1,0),Vector3(.09,.1,1.04),RIM)
			if j%4==0: box(deck,Vector3(s*2.42,.51,0),Vector3(.11,1.1,.11),RIM)
			if j%12==0: cyl(deck,Vector3(s*1.75,-1.7,0),.39,3.4,"675d54")
			if j%4==0: rod(deck,Vector3(s*2.42,0,0),Vector3(s*2.42,1,-4),.065,IRON)
		batch(deck)

func make_tile(c:Vector2i):
	var tile=group(self)
	flora.populate(tile,c,seed_id)
	if c.x==0:
		build_track(tile,c)
		road(tile,c)
	return tile

func make_snow():
	snow=GPUParticles3D.new()
	snow.amount=1300
	snow.lifetime=4.
	snow.preprocess=3.
	snow.local_coords=true
	snow.visibility_aabb=AABB(Vector3(-25,-20,-25),Vector3(50,40,50))
	var particles=ParticleProcessMaterial.new()
	particles.emission_shape=ParticleProcessMaterial.EMISSION_SHAPE_BOX
	particles.emission_box_extents=Vector3(14,1,14)
	particles.gravity=Vector3(.32,-.4,.15)
	particles.direction=Vector3(.5,-1,.17)
	particles.spread=17.
	particles.initial_velocity_min=2.2
	particles.initial_velocity_max=3.8
	particles.scale_min=.45
	particles.scale_max=1.2
	snow.process_material=particles
	var flake=QuadMesh.new()
	flake.size=Vector2(.031,.047)
	var white=StandardMaterial3D.new()
	white.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	white.billboard_mode=BaseMaterial3D.BILLBOARD_ENABLED
	white.albedo_color=Color("e2e8ee")
	flake.material=white
	snow.draw_pass_1=flake
	snow.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	snow.emitting=false
	add_child(snow)

func weather(g):
	var camera=get_viewport().get_camera_3d()
	if not camera: return
	var eye=camera.global_position
	var cl=g.stock.field.terrain.climate
	var v=cl.at(g,eye)
	var m=cl.cover(v)
	var tint=Color("e3d6c3").lerp(Color("acbec1"),cl.conifers(v))
	tint=tint.lerp(Color("9ca690"),m.g).lerp(Color("f4d6aa"),m.b)
	tint=tint.lerp(Color("92a5bf"),v.z).lerp(Color("99857b"),m.a).lerp(Color("dbe7f8"),m.r)
	fog.fog_light_color=tint
	fog.fog_density=.008+m.g*.014+m.a*.009+m.r*.006
	fog.sky.sky_material.sky_horizon_color=tint
	sun.light_color=Color("ffdeb0").lerp(Color("d5e5ff"),maxf(m.r,v.z))
	sun.light_energy=.68-.28*m.g-.36*m.a-.16*m.r
	var blowing=m.r>.18 and not g.stock.field.beside_train(g,eye) and not g.loco.s.tunnel
	snow.visible=blowing
	snow.emitting=blowing
	if blowing:
		snow.amount_ratio=m.r
		snow.global_position=eye+Vector3(-3,6,0)
	for mat in flora.materials:
		mat.set_shader_parameter("wind",1.+m.r*.9+m.b*.48+v.z*.38)

func track_batch(tile,poses:Array,size:Vector3,col):
	if poses.is_empty(): return
	var shape=BoxMesh.new()
	shape.size=size
	shape.material=mat(col)
	var mm=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.mesh=shape
	mm.instance_count=poses.size()
	for i in poses.size(): mm.set_instance_transform(i,poses[i])
	var field=MultiMeshInstance3D.new()
	field.multimesh=mm
	tile.add_child(field)

func past_buffer(n:float)->bool:
	var start=floori(n/1800.)*1800
	return Route.turns.get(start+370,false) and n>=start+590 and n<start+760

func build_track(tile,c):
	var origin=Route.offset(seed_id,c.y*128.)
	var rails=[]
	var sleepers=[]
	var bed=[]
	for i in 128:
		if past_buffer(c.y*128.+i): continue
		var frame=Route.pose(seed_id,c.y*128.-Regions.RAMP,-i-.5,.5)
		for side in [-1,1]:
			rails.append(frame.translated_local(Vector3(side*1.14,-1.505,-i-.5)))
		bed.append(frame.translated_local(Vector3(0,-1.78,-i-.5)))
	for i in 160:
		if past_buffer(c.y*128.+i*.8): continue
		var z=-.8*i
		var frame=Route.pose(seed_id,c.y*128.-Regions.RAMP,z,.4)
		sleepers.append(frame.translated_local(Vector3(0,-1.623,z)))
	track_batch(tile,rails,Vector3(.117,.128,1.012),RIM)
	track_batch(tile,bed,Vector3(4.93,.28,1.018),"635d52")
	track_batch(tile,sleepers,Vector3(3.43,.157,.226),"453934")
	var start=c.y*128.
	for cycle in range(floori(start/1800.),floori((start+128.)/1800.)+1):
		for branch in Route.branches(seed_id,cycle):
			build_siding(tile,branch,start)
	var poles=group(tile)
	for i in 4:
		var z=-32.*i
		var n=c.y*128.-z
		var pole=group(poles)
		pole.position=Vector3.BACK*z+Route.offset(seed_id,n)-origin
		pole.rotation.y=Route.tangent(seed_id,n).get_euler().y
		cyl(pole,Vector3(-10.6,1.34,0),.136,6.8,WOOD,Vector3.ZERO,8)
		box(pole,Vector3(-10.6,4.35,0),Vector3(2.15,.13,.138),WOOD)
		for x in [-11.47,-9.77]:
			var end=Vector3.BACK*(z-32.)+Route.offset(seed_id,n+32.)-origin
			rod(poles,pole.transform*Vector3(x,4.44,0),end+Route.tangent(seed_id,n+32.).x*x+Vector3.UP*4.44,.022,BLACK,5)
	batch(poles)

func build_siding(tile,branch:Vector3,origin:float):
	var rails=[]
	var sleepers=[]
	var bed=[]
	var lower=maxf(branch.x,origin)
	var bypass=branch.z>0 and Route.turns.get(int(branch.x),false)
	var upper=minf(branch.y+(170. if bypass else 0.),origin+128.)
	if lower>=upper: return
	var a=Route.branch_point(seed_id,branch,lower,origin)
	for i in range(int(lower),int(upper)):
		var b=Route.branch_point(seed_id,branch,i+1.,origin)
		var chord=b-a
		var basis=Basis.looking_at(chord,Vector3.UP)
		var mid=(a+b)*.5
		var stretch=basis.scaled_local(Vector3(1,1,chord.length()))
		var x=absf(Route.lateral(branch,i+.5))
		if x>.07 or i>=branch.y:
			for side in [-1,1]:
				rails.append(Transform3D(stretch,mid+basis*Vector3(side*1.14,-1.501,0)))
			bed.append(Transform3D(stretch,mid+basis*Vector3(0,-1.79,0)))
		a=b
	for i in 160:
		var n=origin+i*.8
		if n<lower or n>=upper or (n<branch.y and absf(Route.lateral(branch,n))<1.): continue
		var pt=Route.branch_point(seed_id,branch,n,origin)
		var direction=Route.branch_point(seed_id,branch,n+.4,origin)-pt
		sleepers.append(Transform3D(Basis.looking_at(direction,Vector3.UP),pt+Vector3.DOWN*1.635))
	var steel=RIM if branch.z==0. or bypass else "794e38"
	track_batch(tile,rails,Vector3(.117,.128,1.016),steel)
	track_batch(tile,bed,Vector3(4.93,.28,1.022),"645c50")
	track_batch(tile,sleepers,Vector3(3.43,.157,.226),"49392e")
	if branch.z>0 and branch.y>origin and branch.y<=origin+128.:
		var stop=group(tile)
		stop.position=Route.branch_point(seed_id,branch,branch.y,origin)
		if Route.turns.get(int(branch.x),false): stop.position.x-=6.4
		stop.basis=Route.tangent(seed_id,branch.y)
		for side in [-1,1]:
			rod(stop,Vector3(side*1.14,-1.45,2.),Vector3(side*1.14,-.38,0),.135,IRON)
			box(stop,Vector3(side*1.14,-.99,0),Vector3(.22,1.15,.22),IRON)
		box(stop,Vector3(0,-.36,0),Vector3(3.3,.39,.27),RED)
		for i in range(-2,3):
			box(stop,Vector3(.62*i,-.36,.143),Vector3(.29,.385,.026),IVORY)
