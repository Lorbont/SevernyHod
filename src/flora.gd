extends RefCounted
const Regions=preload("res://src/regions.gd")
const PATH="res://src/nature/"
var shapes=[]
var materials=[]
var terrain
var ground=ShaderMaterial.new()
var water=ShaderMaterial.new()

func _init():
	water.shader=load(PATH+"water.gdshader")
	water.set_shader_parameter("ripples",load(PATH+"grass.jpg"))
	var surface=ground
	surface.shader=load(PATH+"soil.gdshader")
	surface.set_shader_parameter("rock",load(PATH+"rock.jpg"))
	surface.set_shader_parameter("soil",load(PATH+"floor.jpg"))
	surface.set_shader_parameter("meadow",load(PATH+"grass.jpg"))
	for i in 8:
		var mesh:Mesh
		var plant=""
		if i<6:
			mesh=load(PATH+"tree%d.res"%i).duplicate()
		else:
			plant=["grass_medium_01","fern_02"][i-6]
			var scene=load(PATH+plant+".gltf").instantiate()
			mesh=scene.find_children("*","MeshInstance3D")[0].mesh.duplicate()
			scene.free()
		for k in mesh.get_surface_count():
			var m=ShaderMaterial.new()
			m.shader=load(PATH+"wind.gdshader")
			m.set_shader_parameter("height",mesh.get_aabb().size.y)
			m.set_shader_parameter("bend",.035 if i<6 else .38)
			m.set_shader_parameter("foliage",k==1 or i>=6)
			if i>=6:
				m.set_shader_parameter("tint_map",load(PATH+plant+".jpg"))
				m.set_shader_parameter("mask_map",load(PATH+plant+".png"))
				m.set_shader_parameter("separate_mask",true)
			else:
				m.set_shader_parameter("tint_map",mesh.surface_get_material(k).albedo_texture)
			mesh.surface_set_material(k,m)
			materials.append(m)
		shapes.append(mesh)
	make_reeds()

func batch(tile,c,points,i):
	if points.is_empty(): return
	var mm=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.use_custom_data=true
	mm.mesh=shapes[i]
	mm.instance_count=points.size()
	var h=mm.mesh.get_aabb().size.y
	for j in points.size():
		var p:Vector3=points[j]
		var phase=(p.x+c.x*128)*.145+(p.z-c.y*128)*.07
		var size=p.y/h
		p.y=terrain.height(terrain.world_id,c.x*128+p.x,c.y*128-p.z)
		p=terrain.Route.local(terrain.world_id,c,p)
		p.y-=.11 if i<6 else .018
		mm.set_instance_transform(j,Transform3D(Basis(Vector3.UP,p.x*7.).scaled(Vector3.ONE*size),p))
		var cl=terrain.climate
		var m=cl.cover(cl.sample(c.x*128+p.x,c.y*128-p.z,p.y+1.86))
		mm.set_instance_custom_data(j,Color(phase,m.r,m.b,m.a))
	var node=MultiMeshInstance3D.new()
	node.multimesh=mm
	node.extra_cull_margin=1.
	if i<3: node.visibility_range_end=48.
	elif i<6:
		node.visibility_range_begin=47.
		node.visibility_range_end=190.
	else: node.visibility_range_end=108. if i==8 else 33.
	if i>=3: node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tile.add_child(node)

func populate(tile,c,seed_id):
	var soil=MeshInstance3D.new()
	ground.set_shader_parameter("water_level",terrain.WATER)
	var liquid=MeshInstance3D.new()
	soil.mesh=terrain.mesh(seed_id,c,liquid)
	soil.material_override=ground
	soil.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tile.add_child(soil)
	if liquid.mesh:
		water.set_shader_parameter("water_level",terrain.WATER)
		var local_water=water.duplicate()
		local_water.set_shader_parameter("datum",terrain.WATER-terrain.Route.rise(c.y*128.))
		liquid.material_override=local_water
		liquid.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tile.add_child(liquid)
		shoreline(tile,c,seed_id)
	else:
		liquid.free()
	var groups={}
	var rng=RandomNumberGenerator.new()
	rng.seed=Regions.roll(seed_id,c.x,c.y,15)
	for point in Regions.trees(seed_id,c):
		var cl=terrain.climate
		var ground_y=terrain.height(seed_id,c.x*128+point.x,c.y*128-point.z)
		if ground_y<terrain.WATER+.16: continue
		var v=cl.sample(c.x*128+point.x,c.y*128-point.z,ground_y+1.86)
		var m=cl.cover(v)
		var density=(1.-m.b*.94)*(1.-v.z*.68)*(1.-m.g*.35)*(1.-m.r*.32)
		if rng.randf()>lerpf(density,.27,m.a): continue
		var id=rng.randi_range(0,1)
		if rng.randf()<.76*(1.-cl.conifers(v))*(1.-v.z)* (1.-m.a): id=2
		point.y*=1.-m.g*.28-m.a*.33
		var quadrant=floori(point.x/32)+4*floori(-point.z/32)
		var key=id+quadrant*3
		if not groups.has(key): groups[key]=[]
		groups[key].append(point)
	for key in groups:
		batch(tile,c,groups[key],key%3)
		batch(tile,c,groups[key],key%3+3)

func undergrowth(tile,c,seed_id):
	var rng=RandomNumberGenerator.new()
	rng.seed=Regions.roll(seed_id,c.x,c.y,21)
	var stops=Regions.nearby(seed_id,(c.y+.5)*128,110.)
	for section in 16:
		var cl=terrain.climate
		var cx=c.x*128+(section%4)*32+16
		var cz=c.y*128+floori(section/4.)*32+16
		var v=cl.sample(cx,cz,terrain.height(seed_id,cx,cz)+1.86)
		var m=cl.cover(v)
		var grass=[]
		var ferns=[]
		for j in int((35.+m.b*51.+m.g*19.)*(1.-m.r*.92)*(1.-m.a*.97)*(1.-v.z*.64)):
			var x=(section%4+rng.randf())*32
			var z=-(floorf(section/4.)+rng.randf())*32
			var wx=c.x*128+x
			if wx> -9. and wx<4.: continue
			var clear=false
			if wx>0 and wx<40:
				for n in stops:
					if absf(c.y*128-z-Regions.station(seed_id,n))<18: clear=true
			if clear and j%3!=0: continue
			var shore=terrain.height(seed_id,wx,c.y*128-z)-terrain.WATER
			if shore<-.19: continue
			if shore<.27:
				for k in 6:
					grass.append(Vector3(x+rng.randf_range(-.48,.48),rng.randf_range(.54,1.08),z+rng.randf_range(-.48,.48)))
				continue
			if rng.randf()<(.2+.42*m.g)*(1.-m.b): ferns.append(Vector3(x,rng.randf_range(.33,.77),z))
			else:
				for k in 3:
					grass.append(Vector3(x+rng.randf_range(-1.,1.),rng.randf_range(.21,.57)*(1.+m.b*.55),z+rng.randf_range(-1.,1.)))
		batch(tile,c,grass,6)
		batch(tile,c,ferns,7)

func make_reeds():
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng=RandomNumberGenerator.new()
	rng.seed=739
	for i in 24:
		var base=Vector3(rng.randf_range(-.52,.52),-.09,rng.randf_range(-.52,.52))
		var axis=Vector3.RIGHT.rotated(Vector3.UP,rng.randf()*TAU)
		var lean=axis.cross(Vector3.UP)
		var green=Color("65713b").lerp(Color("b2a25b"),rng.randf())
		var stalk=i%4==0
		var h=rng.randf_range(1.,1.4) if stalk else rng.randf_range(.53,1.08)
		var radius=.012 if stalk else .036
		for side in 2:
			var width=axis if side==0 else lean
			for k in 3:
				var a=k/3.
				var b=(k+1)/3.
				var bend=.07 if stalk else .34
				var p=base+Vector3.UP*h*a+lean*bend*a*a
				var q=base+Vector3.UP*h*b+lean*bend*b*b
				var u=width*radius*(1.-a*.87)
				var v=width*radius*(1.-b*.87)
				st.set_color(green.darkened(.42*(1.-a)))
				for pt in [p-u,p+u,q+v,p-u,q+v,q-v]: st.add_vertex(pt)
			if stalk:
				var top=base+Vector3.UP*h+lean*.07
				var low=top-Vector3.UP*.18
				var r=width*.028
				st.set_color(Color("6d3e21"))
				for pt in [low-r,low+r,top+r,low-r,top+r,top-r]: st.add_vertex(pt)
	st.generate_normals()
	var mesh=st.commit()
	var mat=ShaderMaterial.new()
	mat.shader=load(PATH+"wind.gdshader")
	mat.set_shader_parameter("height",mesh.get_aabb().size.y)
	mat.set_shader_parameter("bend",.17)
	mat.set_shader_parameter("reeds",true)
	mesh.surface_set_material(0,mat)
	shapes.append(mesh)
	materials.append(mat)

func shoreline(tile,c,seed_id):
	var h=terrain.grid(seed_id,c)
	var rng=RandomNumberGenerator.new()
	rng.seed=Regions.roll(seed_id,c.x,c.y,82)
	var patches=[]
	for row in terrain.N:
		for col in terrain.N:
			var i=(row+1)*terrain.STRIDE+col+1
			var a=h[i]-terrain.WATER
			if absf(a)>.28 or rng.randf()>.45: continue
			for j in 3:
				var x=col*terrain.STEP+rng.randf_range(-1.,1.)
				var z=row*terrain.STEP+rng.randf_range(-1.,1.)
				if absf(terrain.height(seed_id,c.x*128+x,c.y*128+z)-terrain.WATER)<.3:
					patches.append(Vector3(x,rng.randf_range(.98,1.84),-z))
	batch(tile,c,patches,8)
