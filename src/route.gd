extends RefCounted
# North is chainage. Return the correction to the straight reference line,
# never a large absolute Vector3, to preserve precision far from the origin.
const Regions=preload("res://src/regions.gd")
const S=.255
const A=S*S*.5
const B=S*S*S*S*.125
const LOSS=A*.5+B*.375
# Each slope has an entry transition, a uniform section, and an exit
# transition. Heights are exact integrals of the raised-cosine gradients.
# The long grades remain uniform through the entire 220 m tunnel.
# Columns: toe, full gradient, ease-out, summit (or foot), signed rise.
const RAMPS=[
	[300.,650.,810.,990.,6.8], [990.,1180.,1470.,1800.,-6.8],
	[0.,300.,1500.,1800.,16.8], [0.,300.,1500.,1800.,-16.8],
	[0.,260.,770.,970.,10.7], [970.,1170.,1480.,1800.,-10.7],
	[80.,400.,810.,1000.,11.25], [1000.,1180.,1540.,1800.,-11.25],
	[0.,400.,1520.,1800.,26.28], [0.,280.,1460.,1800.,-26.28],
	[110.,420.,720.,950.,5.3], [950.,1150.,1480.,1800.,-5.3]
]
const HILLS=[0,2,3,4,6,8,9,10]

static func profile(distance:float,gradient:bool)->float:
	var x=fposmod(distance,1800.)
	var index:int=HILLS[posmod(floori(distance/1800.),HILLS.size())]
	if x>RAMPS[index][3]: index+=1
	var a:Array=RAMPS[index]
	var dh:float=a[4]
	var start_height=maxf(-dh,0.)
	var rate=2.*dh/(a[3]+a[2]-a[1]-a[0])
	if x<=a[0]: return 0. if gradient else start_height
	if x<a[1]:
		var t:float=(x-a[0])/(a[1]-a[0])
		if gradient: return rate*500.*(1.-cos(PI*t))
		return start_height+rate*.5*(a[1]-a[0])*(t-sin(PI*t)/PI)
	if x<=a[2]:
		if gradient: return rate*1000.
		return start_height+rate*(x-.5*(a[0]+a[1]))
	var t:float=(a[3]-x)/(a[3]-a[2])
	if gradient: return rate*500.*(1.-cos(PI*t))
	return start_height+dh-rate*.5*(a[3]-a[2])*(t-sin(PI*t)/PI)

static func grade(distance:float)->float:
	return profile(distance,true)

static func rise(n:float)->float:
	return profile(n-Regions.RAMP,false)

# dx/ds = S sin(t). Integrate 1-sqrt(1-(dx/ds)^2) to fourth order
# for the longitudinal correction. Maximum distance error < 0.02 mm/m.
# Only rolling stock consults the switch settings. Track and terrain are immutable.
const WIDTH=64.
static func offset(id:int,n:float)->Vector3:
	return baseline(id,n)

static func fork(turns:Dictionary,n:float)->int:
	var chosen=-1
	for key in turns:
		if turns[key] and key>=900 and key%1800==900 and key<=n and (chosen<0 or key<chosen):
			chosen=key
	return chosen

static func track_x(turns:Dictionary,n:float)->float:
	var start=fork(turns,n)
	if start>=0: return line_x(start,n)
	var a=floori(n/1800.)*1800+370
	if turns.get(a,false) and n>=a and n<=a+220:
		return -6.4*smoothstep(a,a+66.,n)
	return 0.

# Each new line pushes west in parallel with all older lines, never rejoining.
static func line_x(start:int,n:float)->float:
	var age=maxf(0.,n-start)
	return -WIDTH*(floorf(age/1800.)+smoothstep(0.,300.,fposmod(age,1800.)))

# Assign each segment to exactly one tile even when its fork falls inside the strip.
static func lines_in(c:Vector2i)->Array:
	var result=[]
	var start=c.y*128.
	var cycle=floori((start-900.)/1800.)
	for age in range(maxi(-1,-2*c.x-3),-2*c.x+1):
		var junction=(cycle-age)*1800+900
		if junction<900 or junction>=start+128: continue
		var mid=maxf(junction,start+64.)
		if floori(line_x(junction,mid)/128.)==c.x: result.append(junction)
	return result

static func clearance(x:float,n:float)->float:
	if n<900 or x>=0: return INF
	var first=line_x(900,n)
	var index=clampi(roundi((x-first)/WIDTH),0,floori((n-900.)/1800.))
	return absf(x-first-index*WIDTH)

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
	var spread=maxf(0.,x)*(1.-smoothstep(10.,110.,absf(x)))
	var lift=(1.-smoothstep(60.,136.,absf(x)))*smoothstep(-2.48,-1.86,p.y)
	d.y*=smoothstep(-2.48,-1.86,p.y) if x<0 else lift
	return p+d+right*spread-offset(id,c.y*128.)

static func tile(id:int,c:Vector2i,distance:float)->Vector3:
	var n=distance+Regions.RAMP
	return Regions.origin(c,distance)+offset(id,c.y*128.)-offset(id,n)

static func pose(id:int,distance:float,z:float,half:float,turns:Dictionary={})->Transform3D:
	var base=distance+Regions.RAMP
	var n=base-z
	var front=offset(id,n+half)+Vector3.FORWARD*half
	var back=offset(id,n-half)+Vector3.BACK*half
	front.x+=track_x(turns,n+half)
	back.x+=track_x(turns,n-half)
	var basis=Basis.looking_at(front-back,Vector3.UP)
	var pivot=Vector3.BACK*z
	return Transform3D(basis,pivot+(front+back)*.5-offset(id,base)-basis*pivot)

static func branches(_id:int,cycle:int)->Array:
	var start=cycle*1800.
	return [Vector3(start+370,start+590,1),Vector3(start+900,1.e12,0)]

static func lateral(branch:Vector3,n:float)->float:
	if branch.z>0: return -6.4*smoothstep(branch.x,branch.x+66.,n)
	return line_x(int(branch.x),n)

static func branch_point(id:int,branch:Vector3,n:float,origin:float)->Vector3:
	return offset(id,n)-offset(id,origin)+Vector3.FORWARD*(n-origin)+Vector3.RIGHT*lateral(branch,n)
