extends RefCounted
## Plan coordinates: x east, y north. Simulation coordinates remain train-relative.
const SIZE=128
const RAMP=23.65

static func cell(p:Vector3,distance:float)->Vector2i:
	return Vector2i(floori(p.x/SIZE),floori((distance+RAMP-p.z)/SIZE))

static func origin(c:Vector2i,distance:float)->Vector3:
	return Vector3(c.x*SIZE,0,RAMP+distance-c.y*SIZE)

static func roll(seed_id:int,x:int,z:int,layer:int)->int:
	return hash([seed_id,x,z,layer]) & 0x7fffffff

static func trees(seed_id:int,c:Vector2i)->PackedVector3Array:
	var rng=RandomNumberGenerator.new()
	rng.seed=roll(seed_id,c.x,c.y,3)
	var forest=FastNoiseLite.new()
	forest.seed=seed_id
	forest.frequency=.0024
	forest.fractal_octaves=3
	var points=PackedVector3Array()
	for i in 145:
		var x=rng.randf()*SIZE
		var north=rng.randf()*SIZE
		var h=rng.randf_range(4,17)
		var wx=c.x*SIZE+x
		var wz=c.y*SIZE+north
		if wx> -12. and wx<7.: continue
		if rng.randf()<clampf(.41+forest.get_noise_2d(wx,wz)*1.3,.03,.96):
			points.append(Vector3(x,h,-north))
	return points
