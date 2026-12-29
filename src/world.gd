extends "res://src/workshop.gd"

const Regions=preload("res://src/regions.gd")
var tiles:={}
var flora=preload("res://src/flora.gd").new()
var seed_id:=-1
var next_refresh:=-1.0
const Route=preload("res://src/route.gd")
var tunnel
var levers={}
var settings={}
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
	tunnel.scale.y=1.6
	batch(tunnel)
	tunnel.visible=false
	for i in 26:
		sparks.append(box(self, Vector3.ZERO, Vector3(0.019, 0.034, 0.138), mat("ffad47", 0, 2)))


func update(g, dt):
	tick += dt
	var s = g.loco.s
	var pos: float = s.position
	settings=g.turns
	for key in levers.keys():
		var pair=levers[key]
		if not is_instance_valid(pair[0]):
			levers.erase(key)
			continue
		pair[0].visible=not settings.get(key,false)
		pair[1].visible=not pair[0].visible
	if tick>=next_refresh or seed_id!=g.world_seed:
		refresh(g)
		weather(g)
		next_refresh=tick+.25
	stream(g)
	update_boards(g)
	for c in tiles:
		tiles[c].position=Route.tile(seed_id,c,pos)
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

var view_radius=2
var pending=[]
var observer=Vector3.ZERO

func refresh(g):
	flora.terrain=g.terrain
	var center=Regions.cell(observer,g.loco.s.position)
	var wanted={}
	var changed=seed_id!=g.world_seed
	pending.clear()
	for radius in range(view_radius+1):
		for i in range(-radius,radius+1):
			for j in range(-radius,radius+1):
				var c=center+Vector2i(i,j)
				if wanted.has(c): continue
				wanted[c]=radius
				if changed or not tiles.has(c): pending.append(c)
	for c in tiles.keys():
		if changed or not wanted.has(c):
			tiles[c].queue_free()
			tiles.erase(c)
		elif wanted[c]>=2 and tiles[c].has_node("Undergrowth"):
			tiles[c].get_node("Undergrowth").queue_free()
	seed_id=g.world_seed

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

func follow(game):
	var g=game.g
	observer=g.players[game.local_id].pos+Vector3.RIGHT*g.Rail.shift(g)

# Static positions in rail chainage, reused while chunks stream underneath them.
# White discs mark a change; amber plates announce reductions on approach.
var boards={}
const Rail=preload("res://src/rail.gd")

func board(edge:int,warning:bool,direction:int):
	var key=Vector3i(edge,int(warning),direction)
	if not boards.has(key):
		var panel=group(self)
		cyl(panel,Vector3(0,-2.62,0),.061,5.5,IRON,Vector3.ZERO,8)
		for y in [-1.4,-2.,-2.6,-3.2]:
			cyl(panel,Vector3(0,y,0),.069,.28,IVORY,Vector3.ZERO,8)
		if warning:
			box(panel,Vector3.ZERO,Vector3(1.81,1.51,.14),BLACK)
			box(panel,Vector3(0,0,.078),Vector3(1.64,1.35,.04),mat("f7ad38",0.,.66))
			box(panel,Vector3(0,-1.03,0),Vector3(1.72,.46,.12),IRON)
			lettering(panel,Vector3(0,-1.03,.076),"%d м"%Rail.WARNING,.32)
		else:
			cyl(panel,Vector3.ZERO,.93,.15,RED,ZAX,28)
			cyl(panel,Vector3(0,0,.079),.78,.05,mat("fff2d6",0.,.73),ZAX,28)
		var number=lettering(panel,Vector3(0,0,.118),"",.93,BLACK)
		boards[key]=[panel,number]
	return boards[key]

func update_boards(g):
	var distance:float=g.loco.s.position
	var base=distance+Regions.RAMP
	var range_m=view_radius*128.
	var pilot=distance+Rail.PILOT
	var dir=Rail.direction(g)
	var first=floori((base-range_m-Rail.WARNING)/1800.)
	var last=floori((base+range_m+Rail.WARNING)/1800.)
	var keep={}
	for cycle in range(first,last+1):
		var buffer=cycle*1800+590
		var siding=Rail.speed_at(g,buffer)==20
		for mark in Rail.CHANGES:
			var edge:int=cycle*1800+mark
			if absf(edge-base)>range_m+Rail.WARNING: continue
			var before=Rail.speed_at(g,edge-.01*dir)
			var after=Rail.speed_at(g,edge+.01*dir)
			if siding and pilot<=buffer:
				if edge>buffer: continue
				if edge==buffer and dir>0: after=0
			if before==after: continue
			for preview in [false,true]:
				if preview and after>=before: continue
				var n:float=edge-(Rail.WARNING*dir if preview else 0.)
				if absf(n-base)>range_m: continue
				if after==0 and not preview: n-=2.
				var z=base-n
				var frame=Route.pose(seed_id,distance,z,.5,g.turns)
				var pair=board(edge,preview,dir)
				keep[Vector3i(edge,int(preview),dir)]=true
				var node=pair[0]
				node.position=frame*Vector3(-4.46 if mark==590 else 4.46,3.54,z)
				node.basis=frame.basis*Basis(Vector3.UP,PI if dir<0 else 0.)
				pair[1].text=str(after)
	for k in boards.keys():
		if not keep.has(k):
			boards[k][0].queue_free()
			boards.erase(k)

func build_signals_and_bridges(tile,c):
	var start=c.y*128.
	for cycle in range(floori(start/1800.),floori((start+128)/1800.)+1):
		for branch in Route.branches(seed_id,cycle):
			var n=branch.x-18.
			if n<start or n>=start+128: continue
			var lever=group(tile,Route.local(seed_id,c,Vector3(-3.6,-1.86,start-n)))
			cyl(lever,Vector3.UP*.7,.1,1.4,IRON)
			var pair=[]
			for chosen in [false,true]:
				var arm=group(lever)
				arm.visible=chosen==settings.get(int(branch.x),false)
				rod(arm,Vector3.UP,Vector3(-.56 if chosen else .56,1.61,0),.062,RED)
				ball(arm,Vector3.UP*2.,Vector3.ONE*.42,mat("ec9832" if chosen else "54df92",0,3))
				pair.append(arm)
			levers[int(branch.x)]=pair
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
			if j%12==0:
				var pier=Route.rise(n)+4.
				cyl(deck,Vector3(s*1.75,-pier*.5,0),.39,pier,"675d54")
			if j%4==0: rod(deck,Vector3(s*2.42,0,0),Vector3(s*2.42,1,-4),.065,IRON)
		batch(deck)

func make_tile(c:Vector2i):
	var tile=group(self)
	flora.populate(tile,c,seed_id)
	if c.x==0:
		build_track(tile,c)
		build_signals_and_bridges(tile,c)
	if c.x<=0: build_lines(tile,c)
	return tile

# Each 128 m strip owns at most two parallel lines plus a diverging segment.
func build_lines(tile,c):
	var start=c.y*128.
	var root=group(tile,Vector3.LEFT*c.x*128.)
	for junction in Route.lines_in(c):
		build_siding(root,Vector3(junction,1.e12,0),start)
	var center=floori((start+128.-1330.)/1800.)*1800.+1330.
	if center<start or center>=start+128.: return
	for lane in range(maxi(0,-2*c.x-1),-2*c.x+1):
		if lane>0 and lane>floori(center/1800.)+1: continue
		var portal=tunnel.duplicate()
		root.add_child(portal)
		portal.visible=true
		var z=start-center
		portal.transform=Route.pose(seed_id,start-Regions.RAMP,z,100.).translated_local(Vector3(-lane*Route.WIDTH,0,z)).scaled_local(Vector3(1.,1.6,1.))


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
	var cl=g.terrain.climate
	var v=cl.at(g,eye)
	var m=cl.cover(v)
	var tint=Color("e3d6c3").lerp(Color("acbec1"),cl.conifers(v))
	tint=tint.lerp(Color("9ca690"),m.g).lerp(Color("f4d6aa"),m.b)
	tint=tint.lerp(Color("92a5bf"),v.z).lerp(Color("99857b"),m.a).lerp(Color("dbe7f8"),m.r)
	fog.fog_light_color=tint
	fog.fog_density=(.008+m.g*.014+m.a*.009+m.r*.006)*2./view_radius
	fog.sky.sky_material.sky_horizon_color=tint
	sun.light_color=Color("ffdeb0").lerp(Color("d5e5ff"),maxf(m.r,v.z))
	sun.light_energy=.68-.28*m.g-.36*m.a-.16*m.r
	var inside=absf(eye.x)<2.35 and eye.z> -12.1 and eye.z<4.2+g.loco.s.cars.size()*8 and eye.y<6.04
	var blowing=m.r>.18 and not inside and not g.loco.s.tunnel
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

func build_track(tile,c):
	var origin=Route.offset(seed_id,c.y*128.)
	var rails=[]
	var sleepers=[]
	var bed=[]
	for i in 128:
		var frame=Route.pose(seed_id,c.y*128.-Regions.RAMP,-i-.5,.5)
		for side in [-1,1]:
			rails.append(frame.translated_local(Vector3(side*1.14,-1.505,-i-.5)))
		bed.append(frame.translated_local(Vector3(0,-1.78,-i-.5)))
	for i in 160:
		var z=-.8*i
		var frame=Route.pose(seed_id,c.y*128.-Regions.RAMP,z,.4)
		sleepers.append(frame.translated_local(Vector3(0,-1.623,z)))
	track_batch(tile,rails,Vector3(.117,.128,1.012),RIM)
	track_batch(tile,bed,Vector3(4.93,.28,1.018),"635d52")
	track_batch(tile,sleepers,Vector3(3.43,.157,.226),"453934")
	var start=c.y*128.
	for cycle in range(floori(start/1800.),floori((start+128.)/1800.)+1):
		for branch in Route.branches(seed_id,cycle):
			if branch.z>0: build_siding(tile,branch,start)
	var poles=group(tile)
	for i in 4:
		var z=-32.*i
		var n=c.y*128.-z
		# Keep the telegraph lines clear of the diverging route.
		var phase=fposmod(n,1800.)
		if phase>=865. and phase<1050.: continue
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
	var upper=minf(branch.y,origin+128.)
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
	var steel=RIM if branch.z==0. else "794e38"
	track_batch(tile,rails,Vector3(.117,.128,1.016),steel)
	track_batch(tile,bed,Vector3(4.93,.28,1.022),"645c50")
	track_batch(tile,sleepers,Vector3(3.43,.157,.226),"49392e")
	if branch.z>0 and branch.y>origin and branch.y<=origin+128.:
		var stop=group(tile)
		stop.position=Route.branch_point(seed_id,branch,branch.y,origin)
		stop.basis=Route.tangent(seed_id,branch.y)
		for side in [-1,1]:
			rod(stop,Vector3(side*1.14,-1.45,2.),Vector3(side*1.14,-.38,0),.135,IRON)
			box(stop,Vector3(side*1.14,-.99,0),Vector3(.22,1.15,.22),IRON)
		box(stop,Vector3(0,-.36,0),Vector3(3.3,.39,.27),RED)
		for i in range(-2,3):
			box(stop,Vector3(.62*i,-.36,.143),Vector3(.29,.385,.026),IVORY)
