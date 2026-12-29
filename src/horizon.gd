extends MeshInstance3D
# A single shadowless skirt below the outer terrain. Only the vertices
# evaluate the ridge profile. The fragment stage interpolates one colour.
const Route=preload("res://src/route.gd")
const SEGMENTS=128
const RADII=[192.,390.,620.,950.,1370.,1850.]
var material=ShaderMaterial.new()

func _build():
	var shader=Shader.new()
	shader.code="""
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform vec2 phase;
uniform vec3 mist : source_color;
uniform float height_scale;
uniform float haze;
varying vec3 shade;
void vertex() {
	vec2 p = (VERTEX.xz + phase) * 0.00306796158;
	float folds = sin(p.x*3.0+p.y*2.0) + cos(p.y*4.0-p.x*2.0);
	float crags = sin(p.x*9.0+p.y*5.0) + cos(p.y*13.0-p.x*8.0);
	float peak = 0.48 + 0.18*folds + 0.065*crags;
	float r = length(VERTEX.xz);
	float ridge = smoothstep(350.0,1700.0,r);
	VERTEX.y = mix(-38.0, -6.0, smoothstep(190.0,440.0,r))
		+ height_scale * (0.28 + peak) * (22.0 + 185.0*ridge) * smoothstep(370.0,720.0,r);
	vec3 rock = vec3(0.23,0.29,0.30) + vec3(0.05,0.045,0.04)*crags;
	shade = mix(mist,rock,exp(-r*haze*0.42)*smoothstep(340.0,600.0,r));
}
void fragment() { ALBEDO = shade; }
"""
	material.shader=shader
	material_override=material
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var vertices=PackedVector3Array()
	var faces=PackedInt32Array()
	for row in RADII.size():
		for i in SEGMENTS:
			var dir=Vector2.from_angle(i*TAU/SEGMENTS)
			vertices.append(Vector3(dir.x,0,dir.y)*RADII[row])
			if row==0: continue
			var a=(row-1)*SEGMENTS+i
			var b=(row-1)*SEGMENTS+(i+1)%SEGMENTS
			faces.append_array(PackedInt32Array([a,b,a+SEGMENTS,b,b+SEGMENTS,a+SEGMENTS]))
	var arrays=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=vertices
	arrays[Mesh.ARRAY_INDEX]=faces
	mesh=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	custom_aabb=AABB(Vector3(-1851,-45,-1851),Vector3(3702,520,3702))

func follow(g,observer:Vector3):
	if mesh==null: _build()
	var n:float=g.loco.s.position+Route.Regions.RAMP
	var offset:=Route.offset(g.world_seed,n)
	# Same relative origin as Route.tile. Wrap in multiples of the shader's
	# 2 km period, keeping the projected ridges stationary on long runs.
	position=Vector3(observer.x,-offset.y,0)
	var x:float=observer.x+offset.x
	var north:float=n-offset.z
	var phase=Vector2(fposmod(x+g.world_seed%2048,2048.),fposmod(-north,2048.))
	material.set_shader_parameter("phase",phase)
	var climate=g.terrain.climate
	material.set_shader_parameter("height_scale",.60+.80*climate.highlands(x,north))
	var fog:Environment=get_parent().fog
	material.set_shader_parameter("mist",fog.fog_light_color)
	material.set_shader_parameter("haze",fog.fog_density)
