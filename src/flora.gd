extends RefCounted
const Regions=preload("res://src/regions.gd")
const PATH="res://src/nature/"
var shapes=[]
var materials=[]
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
	for broad in [false,true]: shapes.append(silhouette(broad))
	for shape in shapes: heights.append(shape.get_aabb().size.y)

var heights=[]
const Terrain=preload("res://src/terrain.gd")

# Two double-sided, solid-cutout tree profiles share one draw per species
# in distant cells. No blended leaf textures or per-leaf animation there.
func silhouette(broad:bool):
	var vertices=PackedVector3Array()
	var indices=PackedInt32Array()
	var crown=Color("657349") if broad else Color("384f3b")
	var profile=[Vector2(0,1),Vector2(.16,.88),Vector2(.24,.62),Vector2(.21,.41),Vector2(.06,.32)] if broad else [Vector2(0,1),Vector2(.108,.71),Vector2(.068,.72),Vector2(.164,.46),Vector2(.10,.51),Vector2(.212,.21)]
	profile.append_array([Vector2(.017,.19),Vector2(.017,0)])
	for d in [Vector3.RIGHT,Vector3.BACK]:
		for i in profile.size():
			var n=vertices.size()
			for sign0 in [-1,1]:
				vertices.append(d*profile[i].x*sign0+Vector3.UP*profile[i].y)
			if i: indices.append_array(PackedInt32Array([n-2,n,n-1,n-1,n,n+1]))
	var arrays=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=vertices
	arrays[Mesh.ARRAY_INDEX]=indices
	var result=Terrain.upload(arrays)
	var mat=ShaderMaterial.new()
	var shader=Shader.new()
	shader.code="""
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec3 crown : source_color;
varying vec3 tint;
void vertex() {
	vec3 base = mix(crown, vec3(0.55,0.60,0.64), INSTANCE_CUSTOM.y * 0.79);
	base = mix(base,vec3(0.33,0.25,0.1),INSTANCE_CUSTOM.z);
	tint = mix(vec3(0.08,0.06,0.04),base,smoothstep(0.15,0.6,VERTEX.y));
	tint *= 1.0 - 0.7 * INSTANCE_CUSTOM.w;
}
void fragment(){ ALBEDO=tint; }
"""
	mat.shader=shader
	mat.set_shader_parameter("crown",crown)
	result.surface_set_material(0,mat)
	return result

func add_batch(tile,data,eco):
	var i:int=data[0]
	var mm=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.use_custom_data=true
	mm.mesh=shapes[i]
	mm.instance_count=data[1].size()/16
	mm.buffer=data[1]
	var node=MultiMeshInstance3D.new()
	node.multimesh=mm
	node.extra_cull_margin=1.
	if i<3: node.visibility_range_end=42. if eco else 48.
	elif i<6:
		node.visibility_range_begin=41. if eco else 47.
		node.visibility_range_end=540.
	elif i<9: node.visibility_range_end=86. if i==8 else (30. if eco else 33.)
	if i>=3 or eco: node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tile.add_child(node)

func surface(tile,c,data):
	var soil=MeshInstance3D.new()
	ground.set_shader_parameter("water_level",Terrain.WATER)
	soil.mesh=Terrain.upload(data[0])
	soil.material_override=ground
	soil.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tile.add_child(soil)
	if data[1]:
		var liquid=MeshInstance3D.new()
		liquid.mesh=Terrain.upload(data[1])
		water.set_shader_parameter("water_level",Terrain.WATER)
		var local_water=water.duplicate()
		local_water.set_shader_parameter("datum",Terrain.WATER-Terrain.Route.rise(c.y*128.))
		liquid.material_override=local_water
		liquid.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tile.add_child(liquid)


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
