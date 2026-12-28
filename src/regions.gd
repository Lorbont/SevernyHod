extends RefCounted
## Plan coordinates: x east, y north. Simulation coordinates remain train-relative.
const SIZE=128
const STEP=300.0
const RAMP=23.65

static func cell(p:Vector3,distance:float)->Vector2i:
	return Vector2i(floori(p.x/SIZE),floori((distance+RAMP-p.z)/SIZE))

static func origin(c:Vector2i,distance:float)->Vector3:
	return Vector3(c.x*SIZE,0,RAMP+distance-c.y*SIZE)

static func wanted(g,radius:int)->Dictionary:
	var result={}
	var centers={cell(Vector3(0,0,RAMP),g.loco.s.position):true}
	for p in g.players.values():
		centers[cell(p.pos,g.loco.s.position)]=true
	for c in centers:
		for x in range(-radius,radius+1):
			for z in range(-radius,radius+1):
				var tile:Vector2i=c+Vector2i(x,z)
				var rank=maxi(absi(x),absi(z))
				result[tile]=mini(rank,result.get(tile,rank))
	return result

static func roll(seed_id:int,x:int,z:int,layer:int)->int:
	return hash([seed_id,x,z,layer]) & 0x7fffffff

static func settled(seed_id:int,n:int)->bool:
	# Vary the width of wilderness belts within each 9 km stretch.
	var region=floori(n/30.0)
	var first=6+roll(seed_id,region,0,9)%10
	return posmod(n,30)<first or posmod(n,30)>=first+6+roll(seed_id,region,0,11)%9

static func station(seed_id:int,n:int)->float:
	if n==0: return 0.0
	return n*STEP+float(roll(seed_id,n,0,0)%151)-75.0

static func exists_at(seed_id:int,n:int)->bool:
	if n==0: return true
	var km=station(seed_id,n)
	if absf(fposmod(km-1330+900,1800)-900)<140: return false
	return settled(seed_id,n) and roll(seed_id,n,0,1)%100<51

static func nearby(seed_id:int,meters:float,radius:float)->Array:
	var result=[]
	for n in range(floori((meters-radius)/STEP)-1,ceili((meters+radius)/STEP)+2):
		if absf(station(seed_id,n)-meters)<=radius and exists_at(seed_id,n):
			result.append(n)
	return result

static func nearest(seed_id:int,meters:float,direction:int=0)->int:
	var mid=roundi(meters/STEP)
	var best=mid
	var gap=INF
	for i in 128:
		for sign_dir in [-1,1]:
			var n=mid+i*sign_dir
			var delta=station(seed_id,n)-meters
			if delta*direction>=0 and absf(delta)<gap and exists_at(seed_id,n):
				best=n
				gap=absf(delta)
		if gap<(i+.25)*STEP: break
	return best

static func trees(seed_id:int,c:Vector2i)->PackedVector3Array:
	var rng=RandomNumberGenerator.new()
	rng.seed=roll(seed_id,c.x,c.y,3)
	var forest=FastNoiseLite.new()
	forest.seed=seed_id
	forest.frequency=.0024
	forest.fractal_octaves=3
	var points=PackedVector3Array()
	var stops=nearby(seed_id,(c.y+.5)*SIZE,130.0)
	for i in 145:
		var x=rng.randf()*SIZE
		var north=rng.randf()*SIZE
		var h=rng.randf_range(4,17)
		var wx=c.x*SIZE+x
		var wz=c.y*SIZE+north
		if absf(wx-54.)<6 or (wx> -12. and wx<7.): continue
		var exclude=false
		if wx>0 and wx<57:
			for n in stops:
				if absf(wz-station(seed_id,n))<42: exclude=true
		if exclude: continue
		if rng.randf()<clampf(.41+forest.get_noise_2d(wx,wz)*1.3,.03,.96):
			points.append(Vector3(x,h,-north))
	return points
