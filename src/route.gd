extends RefCounted
# North is chainage. Return the correction to the straight reference line,
# never a large absolute Vector3, to preserve precision far from the origin.
const Regions=preload("res://src/regions.gd")
const S=.255
const A=S*S*.5
const B=S*S*S*S*.125
const LOSS=A*.5+B*.375
const GRADE_SPAN=1580.

static func grade(distance:float)->float:
	var phase=fposmod(distance,1800.)-220.
	return 0. if phase<=0. else 9.*sin(TAU*phase/GRADE_SPAN)

static func rise(n:float)->float:
	var phase=maxf(0.,fposmod(n-Regions.RAMP,1800.)-220.)
	return .009*GRADE_SPAN/TAU*(1.-cos(TAU*phase/GRADE_SPAN))

# dx/ds = S sin(t). Integrate 1-sqrt(1-(dx/ds)^2) to fourth order
# for the longitudinal correction. Maximum distance error < 0.02 mm/m.
static var turns={}
static func offset(id:int,n:float)->Vector3:
	var d=baseline(id,n)
	var a=floori(n/1800.)*1800
	var u=n-a
	if turns.get(a+370,false):
		d.x-=6.4*smoothstep(370.,436.,u)*(1.-smoothstep(600.,760.,u))
	if turns.get(a+900,false):
		d.x-=94.*smoothstep(900.,1200.,u)*(1.-smoothstep(1500.,1800.,u))
	return d

static func baseline(id:int,n:float)->Vector3:
	var cycle=floori(n/1800.)
	var u=n-1800.*cycle
	if u>=1800.:
		cycle+=1
		u=0.
	var loss=cycle*1500.*LOSS
	if u>=1200. and u<1500.:
		return Vector3(0,rise(n),loss+1200.*LOSS)
	var slot=floori(u/300.)
	var length=300.
	var long_start=Regions.roll(id,cycle,0,42)%3
	if slot==long_start or slot==long_start+1:
		slot=long_start
		length=600.
	var dir=1. if Regions.roll(id,cycle,slot,68)%2==0 else -1.
	var k=TAU/length
	var t=(u-slot*300.)*k
	var dx=dir*S*(1.-cos(t))/k
	loss+=(u-(300. if slot==5 else 0.))*LOSS
	loss+=(-(A+B)*.25*sin(2*t)+B*.03125*sin(4*t))/k
	return Vector3(dx,rise(n),loss)

static func tangent(id:int,n:float)->Basis:
	var delta=offset(id,n+.5)-offset(id,n-.5)+Vector3.FORWARD
	return Basis.looking_at(delta,Vector3.UP)

# Each chunk stores local vertices relative to the projected tile origin.
static func local(id:int,c:Vector2i,p:Vector3)->Vector3:
	var x=c.x*128.+p.x
	var n=c.y*128.-p.z
	var d=offset(id,n)
	var right=tangent(id,n).x-Vector3.RIGHT
	var spread=x*(1.-smoothstep(10.,110.,absf(x)))
	var lift=(1.-smoothstep(60.,136.,absf(x)))*smoothstep(-2.48,-1.86,p.y)
	d.y*=lift
	return p+d+right*spread-offset(id,c.y*128.)

static func tile(id:int,c:Vector2i,distance:float)->Vector3:
	var n=distance+Regions.RAMP
	return Regions.origin(c,distance)+offset(id,c.y*128.)-offset(id,n)

static func pose(id:int,distance:float,z:float,half:float)->Transform3D:
	var base=distance+Regions.RAMP
	var n=base-z
	var front=offset(id,n+half)+Vector3.FORWARD*half
	var back=offset(id,n-half)+Vector3.BACK*half
	var basis=Basis.looking_at(front-back,Vector3.UP)
	var pivot=Vector3.BACK*z
	return Transform3D(basis,pivot+(front+back)*.5-offset(id,base)-basis*pivot)

static func ground(id:int,distance:float,at:Vector3,feet:float)->Transform3D:
	var n=distance+Regions.RAMP-at.z
	var d=offset(id,n)
	var fade=1.-smoothstep(10.,110.,absf(at.x))
	var axis=tangent(id,n)
	var basis=Basis(Vector3.UP,axis.get_euler().y*fade)
	d.y*=(1.-smoothstep(60.,136.,absf(at.x)))*smoothstep(-2.48,-1.86,feet)
	d+=(axis.x-Vector3.RIGHT)*at.x*fade-offset(id,distance+Regions.RAMP)
	return Transform3D(basis,at+d-basis*at)


static func branches(_id:int,cycle:int)->Array:
	var start=cycle*1800.
	return [Vector3(start+370,start+590,1),Vector3(start+900,start+1450,0)]

static func lateral(branch:Vector3,n:float)->float:
	var sign_x=1. if turns.get(int(branch.x),false) else -1.
	if branch.z>0:
		var join=1.-smoothstep(branch.y+10.,branch.y+170.,n) if sign_x>0 else 1.
		return sign_x*6.4*smoothstep(branch.x,branch.x+66.,n)*join
	return sign_x*94.*smoothstep(branch.x,branch.x+300.,n)

static func branch_point(id:int,branch:Vector3,n:float,origin:float)->Vector3:
	return offset(id,n)-offset(id,origin)+Vector3.FORWARD*(n-origin)+Vector3.RIGHT*lateral(branch,n)
