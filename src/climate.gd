extends RefCounted
# Map coordinates in metres (east, north), independent of train movement.
const NAMES=["Осенний лес","Тайга","Степь","Болота","Горы","Снежный север","Мёртвые земли"]
var world_id=-1
var heat=FastNoiseLite.new()
var water=FastNoiseLite.new()
var relief=FastNoiseLite.new()

func setup(id:int):
	if id==world_id: return
	world_id=id
	heat.seed=id ^ 12347
	water.seed=id ^ 85931
	relief.seed=id ^ 61201
	for layer in [heat,water,relief]:
		layer.noise_type=FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		layer.frequency=.000048
		layer.fractal_octaves=2
		layer.fractal_gain=.2
	relief.frequency=.000056

func highlands(x:float,z:float)->float:
	return smoothstep(.19,.42,relief.get_noise_2d(x+1301,z-8912))

func sample(x:float,z:float,alt:float=0.)->Vector3:
	var h=highlands(x,z)
	var t=heat.get_noise_2d(x-1200,z+4861)-alt*.002
	var wet=water.get_noise_2d(x+9031,z+2194)-alt*.003
	# Local pockets in sheltered valleys.
	wet+=.088*water.get_noise_2d(x*14.,z*14.)
	return Vector3(t,wet,h)

# snow, marsh, dry grass, ash
func cover(v:Vector3)->Color:
	var snow=smoothstep(.29,.45,-v.x)
	var marsh=smoothstep(.19,.39,v.y)*(1.-v.z)*(1.-snow)
	var dry=smoothstep(.1,.32,v.x-v.y*.75)*(1.-snow)*(1.-marsh)
	var ash=smoothstep(.51,.73,v.x-.64*v.y)*smoothstep(.16,.36,-v.y)
	return Color(snow,marsh,dry,ash)

func conifers(v:Vector3)->float:
	return smoothstep(.015,.19,-v.x)

func biome(v:Vector3)->int:
	var m=cover(v)
	if m.a>.5: return 6
	if m.r>.5: return 5
	if v.z>.5: return 4
	if m.g>.5: return 3
	if m.b>.5: return 2
	return 1 if conifers(v)>.5 else 0

func rail(v:Vector3)->String:
	var m=cover(v)
	if m.r>.5: return "snow"
	if m.g>.5 or m.a>.5: return "dirty"
	return "wet" if v.y>.14 else "dry"

func at(g,pos:Vector3)->Vector3:
	setup(g.stock.data.world_seed)
	return sample(pos.x,g.loco.s.position+23.65-pos.z,pos.y+1.86)
