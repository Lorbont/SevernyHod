extends RefCounted
const Regions=preload("res://src/regions.gd")
const Route=preload("res://src/route.gd")
const BASE=-1.86
const STEP=4
const N=32
const STRIDE=N+3
var climate=preload("res://src/climate.gd").new()
var noise=FastNoiseLite.new()
var world_id=-1
var cache={}

const WATER=BASE-.62
const PERIOD=1600.
const CROSSING=132.

# Every river has a seeded course across the east-west extent of the map.
func channel(id:int,x:float,index:int)->float:
	var key=Regions.roll(id,index,0,45)
	var phase=(key%628)*.01
	var offset=0. if index==0 else float(key%501)-250.
	var bend=sin(x*.008+phase)*76.+sin(x*.027-phase)*16.+sin(x*.061+phase)*3.
	return CROSSING+index*PERIOD+offset+bend*smoothstep(0.,165.,absf(x))

func river_gap(id:int,x:float,z:float)->float:
	var n=roundi((z-CROSSING)/PERIOD)
	return absf(z-channel(id,x,n))

func carve(id:int,x:float,z:float,land:float,wet:float,clearance:float)->float:
	# A common datum prevents steps at lake outlets and confluences.
	var hollow=land+8.5-wet*8.5
	var lake=maxf(-1.24,hollow*.225+.17*sin(hollow*.61))
	var pool=noise.get_noise_2d(x*4.8+137,z*4.8-49)*1.13+.095
	var bed=lerpf(lake,pool,smoothstep(.35,.91,wet))
	bed=lerpf(bed,land+.62,smoothstep(1.,12.,land)*(1.-wet))
	var gap=river_gap(id,x,z)
	var width=13.+5.*sin(x*.014+id%371)+wet*5.
	var ford=.5+.5*sin(x*.023+z*.003)
	var river=lerpf(-1.22+.83*pow(ford,5.),.48,smoothstep(width*.32,width+6.,gap))
	var bank=lerpf(river,bed,smoothstep(width+6.,width+92.,gap))
	bed=minf(bed,bank)
	return lerpf(BASE,WATER+bed,clearance)

func grid(id:int,c:Vector2i)->PackedFloat32Array:
	climate.setup(id)
	if id!=world_id:
		world_id=id
		cache.clear()
		noise.seed=id
		noise.noise_type=FastNoiseLite.TYPE_PERLIN
		noise.frequency=.004
		noise.fractal_type=FastNoiseLite.FRACTAL_NONE
	if cache.has(c): return cache[c]
	var heights=PackedFloat32Array()
	heights.resize(STRIDE*STRIDE)
	# An extra sample on every edge gives adjacent chunks identical normals.
	for row in STRIDE:
		var north=c.y*128+(row-1)*STEP
		for col in STRIDE:
			var x=c.x*128+(col-1)*STEP
			var flat=12. if x<0 else 8.
			var flank=smoothstep(flat,85.,absf(x))
			var ridge=noise.get_noise_2d(x,north)*41.
			var folds=noise.get_noise_2d(x*2.35+721,north*2.35)*8.
			var detail=noise.get_noise_2d(x*6.,north*6.-315)*1.35
			var zone=climate.sample(x,north)
			var high=zone.z
			var upland=high*(17.+absf(ridge)*.85+folds*.65)
			var wet=climate.cover(zone).g
			var land=flank*((ridge+folds+4.)*(1.-wet*.85)+detail+upland)
			var clearance=smoothstep(flat,flat+12.,absf(x))
			var ground=carve(id,x,north,land,wet,clearance)
			if x<0: ground=lerpf(BASE,ground,smoothstep(8.,24.,Route.clearance(x,north)))
			heights[row*STRIDE+col]=ground
	if cache.size()>=128: cache.erase(cache.keys()[0])
	cache[c]=heights
	return heights

# Interpolate on the same triangle diagonal used by the rendered mesh.
func height(id:int,x:float,north:float)->float:
	if absf(x)<=8.: return BASE
	var c=Vector2i(floori(x/128.),floori(north/128.))
	var h=grid(id,c)
	var u=(x-c.x*128)/STEP
	var v=(north-c.y*128)/STEP
	var i=(floori(v)+1)*STRIDE+floori(u)+1
	u-=floorf(u)
	v-=floorf(v)
	if u+v<=1.:
		return h[i]*(1.-u-v)+h[i+1]*u+h[i+STRIDE]*v
	return h[i+STRIDE+1]*(u+v-1.)+h[i+1]*(1.-v)+h[i+STRIDE]*(1.-u)

# Pure CPU buffers. Each streaming job owns its terrain and climate caches.
func surface_data(id:int,c:Vector2i,liquid:=true)->Array:
	var h=grid(id,c)
	var verts=PackedVector3Array()
	var wet_verts=PackedVector3Array()
	var normals=PackedVector3Array()
	var uv=PackedVector2Array()
	var zones=PackedColorArray()
	var extra=PackedVector2Array()
	var indices=PackedInt32Array()
	var wet_indices=PackedInt32Array()
	var current=PackedVector2Array()
	var origin=Route.offset(id,c.y*128.)
	for z in N+1:
		# Route height and tangent are shared by all vertices in a row.
		var north=c.y*128+z*STEP
		var row=Route.offset(id,north)
		var right=Route.tangent(id,north).x-Vector3.RIGHT
		for x in N+1:
			var i=(z+1)*STRIDE+x+1
			var wx=c.x*128+x*STEP
			var wz=c.y*128+z*STEP
			var bed=h[i]
			if absf(wx)<21 and river_gap(id,wx,wz)<18: bed=WATER-1.1
			var shift=row
			var lift=smoothstep(-2.48,-1.86,bed)
			shift.y*=lift if wx<0 else lift*(1.-smoothstep(60.,136.,absf(wx)))
			var warped=Vector3(x*STEP,bed,-z*STEP)+shift+right*maxf(0.,wx)*(1.-smoothstep(10.,110.,absf(wx)))-origin
			verts.append(warped)
			if liquid:
				warped.y=bed
				wet_verts.append(warped)
			normals.append(Vector3(h[i-1]-h[i+1],2*STEP,h[i+STRIDE]-h[i-STRIDE]).normalized())
			uv.append(Vector2(x,z)/N)
			var v=climate.sample(c.x*128+x*STEP,c.y*128+z*STEP,h[i]-BASE)
			zones.append(climate.cover(v))
			extra.append(Vector2(v.z,climate.conifers(v)))
			if liquid:
				var flow=1.-smoothstep(15.,32.,river_gap(id,c.x*128+x*STEP,c.y*128+z*STEP))
				current.append(Vector2(flow,0.))
			if x<N and z<N:
				var a=z*(N+1)+x
				var face=PackedInt32Array([a,a+N+1,a+1,a+1,a+N+1,a+N+2])
				indices.append_array(face)
				if liquid and (absf(wx)<28 or minf(minf(h[i],h[i+1]),minf(h[i+STRIDE],h[i+STRIDE+1]))<WATER):
					wet_indices.append_array(face)
	var arrays=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=verts
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_TEX_UV]=uv
	arrays[Mesh.ARRAY_COLOR]=zones
	arrays[Mesh.ARRAY_TEX_UV2]=extra
	arrays[Mesh.ARRAY_INDEX]=indices
	var water_arrays=[]
	if not wet_indices.is_empty():
		water_arrays=arrays.duplicate()
		water_arrays[Mesh.ARRAY_VERTEX]=wet_verts
		water_arrays[Mesh.ARRAY_INDEX]=wet_indices
		water_arrays[Mesh.ARRAY_TEX_UV2]=current
	return [arrays,water_arrays]

# Preserve every boundary vertex so adjacent levels can never open a crack.
static func coarse_indices()->PackedInt32Array:
	var out=PackedInt32Array()
	const D=4
	const W=N+1
	for z in range(0,N,D):
		for x in range(0,N,D):
			var a=z*W+x
			var mid=a+2*W+2
			for edge in [[a,W,x==0],[a+D*W,1,z==N-D],[a+D*W+D,-W,x==N-D],[a+D,-1,z==0]]:
				var steps=D if edge[2] else 1
				var stride=edge[1]*(D/steps)
				for k in steps:
					var v=edge[0]+k*stride
					out.append(mid)
					out.append(v)
					out.append(v+stride)
	return out

static func upload(arrays:Array)->ArrayMesh:
	var result=ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return result

func mesh(id:int,c:Vector2i,liquid:MeshInstance3D=null)->ArrayMesh:
	var data=surface_data(id,c,liquid!=null)
	if liquid and data[1]: liquid.mesh=upload(data[1])
	return upload(data[0])
