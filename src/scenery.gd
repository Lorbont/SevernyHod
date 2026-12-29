extends RefCounted

# A job never accesses the live scene or the simulation's mutable terrain.
const Regions=preload("res://src/regions.gd")
var terrain=preload("res://src/terrain.gd").new()
var surface=[]
var batches=[]
var heights:Array
var eco:bool
var distant:=false
var cell:Vector2i
var seed_id:int
var tier:int
var task:int
var index:=0
var node:Node3D
var phase:=0
var railsets=[]
var needs_rails:=false
const Route=preload("res://src/route.gd")
const RIM="516066"

func bake():
	terrain.grid(seed_id,cell)
	if tier==2:
		undergrowth(cell,seed_id)
		return
	surface=terrain.surface_data(seed_id,cell)
	distant=eco and tier==0
	if distant: surface[0][Mesh.ARRAY_INDEX]=terrain.coarse_indices()
	if not distant and surface[1]: shoreline(cell,seed_id)
	forest(cell,seed_id)
	if needs_rails:
		if cell.x==0:
			main_track(cell)
			bridge(cell)
		for junction in Route.lines_in(cell):
			build_siding(Vector3(junction,1.e12,0),cell.y*128.)

func batch(c,points,i):
	if points.is_empty(): return
	var buf=PackedFloat32Array()
	var cl=terrain.climate
	var skip=3 if eco and i>=6 and i<9 else 1
	for j in range(0,points.size(),skip):
		var p:Vector3=points[j]
		# Grass jitter can spill over an edge. Don't build eight more grids
		# for a handful of blades belonging to the neighbouring tile.
		if i>=6 and (p.x<0 or p.x>=128 or p.z>0 or p.z<=-128): continue
		var phase0=(p.x+c.x*128)*.145+(p.z-c.y*128)*.07
		var scale0=p.y/heights[i]
		var x=c.x*128+p.x
		var z=c.y*128-p.z
		p.y=terrain.height(seed_id,x,z)
		var m=cl.cover(cl.sample(x,z,p.y+1.86))
		p=terrain.Route.local(seed_id,c,p)
		p.y-=.11 if i<6 or i>=9 else .018
		var cs=cos(p.x*7.)*scale0
		var sn=sin(p.x*7.)*scale0
		buf.append_array(PackedFloat32Array([cs,0,sn,p.x,0,scale0,0,p.y,-sn,0,cs,p.z,phase0,m.r,m.b,m.a]))
	if buf.size()>0: batches.append([i,buf])

func forest(c,seed_id):
	var groups={}
	var rng=RandomNumberGenerator.new()
	rng.seed=Regions.roll(seed_id,c.x,c.y,15)
	for point in Regions.trees(seed_id,c):
		if terrain.Route.clearance(c.x*128.+point.x,c.y*128.-point.z)<8.: continue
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
		var key=id if distant else id+quadrant*3
		if not groups.has(key): groups[key]=[]
		groups[key].append(point)
	for key in groups:
		if distant: batch(c,groups[key],9+int(key==2))
		else:
			batch(c,groups[key],key%3)
			batch(c,groups[key],key%3+3)

func undergrowth(c,seed_id):
	var rng=RandomNumberGenerator.new()
	rng.seed=Regions.roll(seed_id,c.x,c.y,21)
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
			if terrain.Route.clearance(wx,c.y*128.-z)<4.: continue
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
		batch(c,grass,6)
		batch(c,ferns,7)

func shoreline(c,seed_id):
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
				if x>=0 and z>=0 and x<128 and z<128 and absf(terrain.height(seed_id,c.x*128+x,c.y*128+z)-terrain.WATER)<.3:
					patches.append(Vector3(x,rng.randf_range(.98,1.84),-z))
	batch(c,patches,8)


# Plan all track transforms in the worker. Parallel lanes arrive in global
# lateral coordinates and are rebased onto the owning tile here.
func track_batch(poses:Array,size:Vector3,col):
	if poses.is_empty(): return
	if cell.x!=0:
		for i in poses.size(): poses[i]=poses[i].translated(Vector3.LEFT*cell.x*128.)
	railsets.append([poses,size,col])

func bridge(c):
	var start=c.y*128.
	var beams=[]
	var handrails=[]
	var posts=[]
	var piers=[]
	var braces=[]
	for j in 128:
		var n=start+j
		if terrain.river_gap(seed_id,0,n)>24.: continue
		var frame=Route.pose(seed_id,start-Regions.RAMP,-j-.5,.5).translated_local(Vector3(0,-1.86,-j-.5))
		for s in [-1,1]:
			beams.append(frame.translated_local(Vector3(s*2.37,-.26,0)))
			handrails.append(frame.translated_local(Vector3(s*2.43,1,0)))
			if j%4==0:
				posts.append(frame.translated_local(Vector3(s*2.42,.51,0)))
				braces.append(frame.translated_local(Vector3(s*2.42,.5,-2))*Transform3D(Basis(Vector3.RIGHT,atan(.25)),Vector3.ZERO))
			if j%12==0:
				var h=Route.rise(n)+4.
				piers.append(frame.translated_local(Vector3(s*1.75,-h*.5,0)).scaled_local(Vector3(1,h,1)))
	track_batch(beams,Vector3(.32,.68,1.03),"202b30")
	track_batch(handrails,Vector3(.09,.1,1.04),RIM)
	track_batch(posts,Vector3(.11,1.1,.11),RIM)
	track_batch(braces,Vector3(.12,.12,4.12),"202b30")
	track_batch(piers,Vector3(.75,1.,.75),"675d54")

func main_track(c):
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
	track_batch(rails,Vector3(.117,.128,1.012),RIM)
	track_batch(bed,Vector3(4.93,.28,1.018),"635d52")
	track_batch(sleepers,Vector3(3.43,.157,.226),"453934")
	var start=c.y*128.
	for cycle in range(floori(start/1800.),floori((start+128.)/1800.)+1):
		for branch in Route.branches(seed_id,cycle):
			if branch.z>0: build_siding(branch,start)

func build_siding(branch:Vector3,origin:float):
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
	track_batch(rails,Vector3(.117,.128,1.016),steel)
	track_batch(bed,Vector3(4.93,.28,1.022),"645c50")
	track_batch(sleepers,Vector3(3.43,.157,.226),"49392e")
