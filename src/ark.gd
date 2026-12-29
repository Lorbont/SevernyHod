extends "res://src/workshop.gd"
# Train-local metres. Exterior steps share their endpoints with the walking surfaces.
const U=3.26
const TOP=6.04
const HULL="39383b"
const EDGE="928675"
const STRIPE="833f35"
const STEP_X=2.76
var headlamp:SpotLight3D
var lens:StandardMaterial3D

static func aboard(p:Vector3)->bool:
	return p.y>=-.01 and (absf(p.x)<=2.08 or (absf(p.x)<=3.4 and p.z>=-7.9 and p.z<=3.65) or (p.y>=3.2 and absf(p.x)<=2.7 and p.z<=27.65))

static func ladder(p:Vector3,count:int)->float:
	if p.y<0 or absf(p.x)<.92 or absf(p.x)>2. or (absf(p.y-U)>.01 and absf(p.y-TOP)>.01): return -1.
	for j in mini(3,count):
		var z=10.56+8.*j
		if absf(z-p.z)<.83: return z
	return -1.

static func climb(g,id):
	var p=g.players[id]
	var z=ladder(p.pos,g.loco.s.cars.size())
	if z<0. or p.has("climb") or p.use!="": return g.fail(id,"Подойдите к лестнице в конце верхней палубы")
	if g.bucket.owner==id: return g.fail(id,"Поставьте ведро")
	p.climb=[p.pos,g.time,z]
	return true

static func climb_step(p,time):
	var origin:Vector3=p.climb[0]
	var t=clampf((time-p.climb[1])/2.3,0.,1.)
	var dest=Vector3(signf(origin.x)*1.51,TOP if origin.y<5. else U,p.climb[2])
	var outer=signf(origin.x)*2.65
	var a=Vector3(outer,origin.y,p.climb[2])
	var b=Vector3(outer,dest.y,p.climb[2])
	p.pos=origin.lerp(a,smoothstep(0.,.21,t)).lerp(b,smoothstep(.21,.79,t)).lerp(dest,smoothstep(.79,1.,t))
	p.walk+=.12
	if t>=1.: p.erase("climb")

static func travel(old:Vector3,p:Vector3,count:int)->Vector3:
	var x=absf(p.x)
	var end=3.65+8.*mini(count,3)-.35
	if old.y<=.001:
		if old.z>2.65 or old.z<-.5: return Vector3.INF
		if absf(old.x)<=1.72 and (x<=1.72 or p.z<1.23 or p.z>2.16): return Vector3.INF
		if p.z>=1.23 and p.z<=2.16 and x<2.52: return Vector3(p.x,0,p.z)
		if absf(old.x)>1.72 and absf(old.x)<2.51:
			return Vector3(p.x,0,clampf(p.z,1.23,2.16))
	var s=signf(old.x)
	if old.y<U-.001:
		p.x=s*clampf(x,2.52,3.01)
		p.z=clampf(p.z,-5.7,2.52)
		p.y=U*clampf((.4-p.z)/4.8,0.,1.)
		return p
	if old.y>U+.001 and old.y<TOP-.001:
		p.x=s*clampf(x,2.52,3.01)
		p.z=clampf(p.z,-.92,3.25)
		p.y=U+(TOP-U)*clampf((p.z+.06)/2.46,0.,1.)
		return p
	if old.y>=TOP-.001:
		if absf(old.x)>2.08 and p.z<2.4 and old.z<3.65:
			p.x=s*clampf(x,2.52,3.01)
			p.y=U+(TOP-U)*clampf((p.z+.06)/2.46,0.,1.)
			return p
		p.z=clampf(p.z,-6.85,end)
		var width=3.03 if p.z>=2.4 and p.z<3.32 else 1.83
		if absf(old.x)>1.83 and old.z<3.65 and p.z>=3.32: p.z=3.31
		p.x=clampf(p.x,-width,width)
		if absf(p.z-.1)<.7 and absf(absf(p.x)-1.12)<.64:
			if absf(old.z-.1)>=.7: p.z=.1+signf(old.z-.1)*.71
			else: p.x=old.x
		return p
	# Upper passage. Forward landing descends to the boiler room, aft landing climbs to roof.
	if absf(old.x)>2.16:
		if old.z<=-4.39:
			if p.z> -4.4:
				p.y=U*clampf((.4-p.z)/4.8,0.,1.)
				p.x=s*clampf(x,2.52,3.01)
			p.z=maxf(-5.84,p.z)
		else:
			if p.z> -.06:
				p.y=U+(TOP-U)*clampf((p.z+.06)/2.46,0.,1.)
				p.x=s*clampf(x,2.52,3.01)
			p.z=maxf(-1.16,p.z)
		p.x=clampf(p.x,-3.04,3.04)
		return p
	p.z=clampf(p.z,-6.12,end)
	var exit_side=(p.z>=-5.84 and p.z<=-4.4) or (p.z>=-1.16 and p.z<=-.06)
	var width=3.04 if exit_side else (1.7 if p.z<3.3 else 1.54)
	# Clear the booths and berths, widening again at the boarding ladders.
	if p.z>=3.3 and fposmod(p.z-3.65,8.)<6.12: width=1.07
	p.x=clampf(p.x,-width,width)
	return p

func rail(root,a:Vector3,b:Vector3):
	var n=ceili(a.distance_to(b)/1.32)
	for i in n+1:
		var v=a.lerp(b,float(i)/n)
		rod(root,v,v+Vector3.UP*.98,.032,EDGE,8)
		cyl(root,v+Vector3.UP*.11,.056,.21,IRON)
	for h in [.48,.98]:
		rod(root,a+Vector3.UP*h,b+Vector3.UP*h,.034,BRASS if h>.6 else RIM,8)

func stairs(root,s,z0,y0,z1,y1,n):
	var a=Vector3(s*STEP_X,y0,z0)
	var b=Vector3(s*STEP_X,y1,z1)
	for i in n:
		var v=a.lerp(b,(i+.5)/n)
		box(root,v-Vector3.UP*.045,Vector3(1.05,.09,absf(z1-z0)/n+.016),HULL)
		box(root,v+Vector3.FORWARD*.11*signf(z1-z0),Vector3(1.07,.05,.05),EDGE)
	for dx in [-.49,.49]:
		var shift=Vector3.RIGHT*dx
		rod(root,a+shift-Vector3.UP*.14,b+shift-Vector3.UP*.14,.087,IRON)
		rail(root,a+shift,b+shift)

func window(root,p:Vector3,w:float,h:float,angle:float):
	var f=group(root,p)
	f.rotation.y=angle
	for side in [-1,1]:
		box(f,Vector3(side*w*.5,0,0),Vector3(.095,h,.105),EDGE)
		box(f,Vector3(0,side*h*.5,0),Vector3(w+.08,.094,.12),IRON)
	box(f,Vector3(0,h*.27,0),Vector3(w,.044,.08),BRASS)
	var glass=mat("cf995b",.1,.48)
	glass.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color.a=.24
	box(f,Vector3.ZERO,Vector3(w,h,.012),glass)

# All flat armor panels, trim and enamel inlays share one vertex-colored mesh.
# xyz = across one cheek, fraction up the slope, offset out of the skin.
const KEEL=Vector3(0,-1.27,-12.1)
const STEM=Vector3(0,4.52,3.8)
const BEAM=Vector3(2.15,0,1.14)

func armor_quad(st,normal:Vector3,tint:String,a:Vector3,b:Vector3,c:Vector3,d:Vector3):
	st.set_color(Color(tint))
	st.set_normal(normal)
	var order=[a,b,c,a,c,d] if (b-a).cross(c-a).dot(normal)<0. else [a,c,b,a,d,c]
	for p in order: st.add_vertex(p)

func face(s:float,x:float,y:float,offset:float=0.)->Vector3:
	return KEEL+STEM*y+BEAM*Vector3(s,1.,1.)*x+Vector3.FORWARD*offset

func band(st,s,n,x0,x1,y0,y1,offset,color):
	armor_quad(st,n,color,face(s,x0,y0,offset),face(s,x1,y0,offset),
			face(s,x1,y1,offset),face(s,x0,y1,offset))

func sprig(st,s,n):
	var base=face(s,.43,.237,.019)
	var along=STEM*.302
	var cross=BEAM*Vector3(s,1.,1.)
	armor_quad(st,n,IVORY,base-cross*.006,base+cross*.006,
			base+along+cross*.003,base+along-cross*.003)
	for i in 7:
		var side=1. if i%2==0 else -1.
		var v=base+along*(i*.124)
		var stem=along*.23+cross*side*(.14-.008*i)
		var width=along*.024-cross*side*.021
		armor_quad(st,n,IVORY,v,v+stem*.48+width,v+stem,v+stem*.57-width)
	var tip=base+along*.86
	armor_quad(st,n,IVORY,tip,tip+along*.10+cross*.034,
			tip+along*.27,tip+along*.10-cross*.034)

func flank(st,root,s):
	var normal=Vector3.RIGHT*s
	var a=face(s,1.,0.)
	var b=face(s,1.,1.)
	var rear=Vector3(s*2.15,-.15,-2.04)
	# Stepped lower edge leaves the connecting rods exposed.
	var knee=Vector3(s*2.15,-1.27,-9.02)
	var haunch=Vector3(s*2.15,-.15,-7.72)
	armor_quad(st,normal,IRON,a,knee,haunch,b)
	armor_quad(st,normal,IRON,haunch,rear,Vector3(s*2.15,3.25,-2.04),b)
	armor_quad(st,Vector3.DOWN,BLACK,a,knee,Vector3(0,knee.y,knee.z),KEEL)
	armor_quad(st,Vector3.DOWN,BLACK,knee,haunch,Vector3(0,haunch.y,haunch.z),Vector3(0,knee.y,knee.z))
	rod(root,knee,haunch,.07,EDGE,8)
	rod(root,haunch,rear,.055,EDGE,8)
	var x=s*2.18
	for j in 3:
		var z=-6.66+j*1.76
		box(root,Vector3(x,1.47,z),Vector3(.08,3.03,1.73),HULL)
		for y in [.08,2.88]:
			for k in [-1,1]:
				cyl(root,Vector3(s*2.232,y,z+.74*k),.043,.045,EDGE,XAX,6)
	# Armor belt sweeps up from the leading wedge and turns horizontally at the vent.
	for h in [0.,.14]:
		var color=STRIPE if h==0. else EDGE
		var thick=.105 if h==0. else .03
		var v=face(s,1.,.345+h/STEM.y)
		v.x=s*2.227
		var turn=Vector3(v.x,1.08+h,-7.56)
		var tail=Vector3(v.x,turn.y,-2.08)
		var lift=Vector3.UP*thick
		armor_quad(st,normal,color,v,turn,turn+lift,v+lift)
		armor_quad(st,normal,color,turn,tail,tail+lift,turn+lift)
	box(root,Vector3(x,3.05,-4.75),Vector3(.11,.18,5.48),STRIPE)
	box(root,Vector3(x,3.17,-4.75),Vector3(.135,.045,5.48),EDGE)
	# Recessed cooling louvers and the steam feed along the running board.
	box(root,Vector3(s*2.236,1.95,-6.66),Vector3(.055,.91,1.38),BLACK)
	for i in 6:
		box(root,Vector3(s*2.28,1.62+i*.13,-6.66),Vector3(.125,.051,1.3),RIM,Vector3(0,0,s*-.38))
	var px=s*2.26
	rod(root,Vector3(px,.29,-7.53),Vector3(px,.29,-1.92),.072,EDGE,10)
	for i in 5: cyl(root,Vector3(px,.29,-7.38+i*1.31),.098,.089,BRASS,ZAX,10)
	var valve=Vector3(2.23*s,-.37,-9.27)
	cyl(root,valve,.39,.18,BLACK,XAX,16)
	cyl(root,valve+normal*.092,.335,.04,EDGE,XAX,16)
	cyl(root,valve+normal*.122,.269,.03,HULL,XAX,16)
	for i in 8:
		var t=TAU*i/8.
		cyl(root,valve+normal*.147+Vector3(0,.3*cos(t),.3*sin(t)),.028,.04,BRASS,XAX,6)

func trim_stack(root,s):
	var base=Vector3(1.12*s,TOP,.1)
	cyl(root,base+Vector3.UP*.163,.49,.32,IRON,Vector3.ZERO,24,.82)
	cyl(root,base+Vector3.UP*.83,.384,1.08,HULL)
	for y in [.05,.34,1.06,1.28]:
		cyl(root,base+Vector3.UP*y,.41 if y>.1 else .53,.047,EDGE)
	cyl(root,base+Vector3.UP*1.17,.392,.175,STRIPE)
	cyl(root,base+Vector3.UP*1.378,.406,.132,BLACK,Vector3.ZERO,24,1.18)
	ring(root,base+Vector3.UP*1.45,.447,.043,EDGE,Vector3.ZERO)
	cyl(root,base+Vector3.UP*1.45,.414,.022,BLACK)
	for j in 6:
		var t=TAU*j/6.
		cyl(root,base+Vector3(.391*cos(t),.7,.391*sin(t)),.017,.66,RIM,Vector3.ZERO,6)

func prow(root):
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s in [-1,1]:
		var n=STEM.cross(BEAM*Vector3(s,1.,1.)).normalized()*s
		band(st,s,n,0.,1.,0.,1.,0.,HULL)
		band(st,s,n,0.,1.,0.,.14,.015,EDGE)
		band(st,s,n,0.,1.,.148,.168,.014,STRIPE)
		band(st,s,n,.93,.95,.168,.71,.014,STRIPE)
		band(st,s,n,0.,1.,.701,.72,.014,STRIPE)
		band(st,s,n,0.,1.,.93,1.,.015,IRON)
		band(st,s,n,0.,1.,.905,.916,.014,EDGE)
		for i in 6:
			var u=.13+.147*i
			band(st,s,n,u-.017,u+.017,.033,.104,.026,BLACK)
		for j in 9:
			for line in [.19,.874]:
				cyl(root,face(s,.094+.102*j,line,.02),.033,.041,EDGE,ZAX,6)
		for j in range(1,11):
			cyl(root,face(s,.89,.19+j*.044,.021),.029,.04,EDGE,ZAX,6)
		rod(root,face(s,1.,0.),face(s,1.,1.),.071,EDGE,8)
		rod(root,face(s,0.,0.),face(s,1.,0.),.055,RIM,8)
		var lamps=group(root,face(s,.65,.617,.045))
		lamps.rotation.y=-s*.485
		box(lamps,Vector3.ZERO,Vector3(1.19,.53,.42),IRON)
		box(lamps,Vector3(0,.212,-.17),Vector3(1.24,.088,.38),RIM)
		box(lamps,Vector3(0,0,-.209),Vector3(1.,.278,.082),BLACK)
		for j in [-1,1]:
			box(lamps,Vector3(j*.23,0,-.258),Vector3(.411,.157,.052),mat("ffbc61",0.,2.1))
		sprig(st,s,n)
		flank(st,root,s)
		trim_stack(root,s)
		# Rounded corners on the visor and supports under the forward landing.
		rod(root,Vector3(0,5.85,-7.61),Vector3(1.99*s,5.85,-7.61),.077,IRON,8)
		rod(root,Vector3(1.99*s,5.85,-7.61),Vector3(2.26*s,5.85,-7.32),.077,IRON,8)
		for z in [-5.77,-4.6]:
			rod(root,Vector3(s*2.22,2.36,z),Vector3(s*3.13,3.07,z),.075,RIM,8)
		for z in [-6.65,-2.88,2.89]:
			var p=Vector3(s*2.24,3.92,z)
			box(root,p,Vector3(.17,.37,.242),IRON)
			box(root,p+Vector3.RIGHT*s*.093,Vector3(.1,.26,.159),mat("ffb861",0.,1.45))
	var shell_mat=mat("ffffff",.32).duplicate()
	shell_mat.vertex_color_use_as_albedo=true
	shell_mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mesh(root,st.commit(),Vector3.ZERO,Vector3.ONE,shell_mat)
	rod(root,KEEL,KEEL+STEM,.093,EDGE,10)
	cyl(root,Vector3(0,3.61,-7.96),.54,.9,IRON,ZAX,32)
	lens=mat("ffd48a",.1,2.2).duplicate()
	cyl(root,Vector3(0,3.61,-8.4),.445,.05,lens,ZAX,32)
	ring(root,Vector3(0,3.61,-8.45),.47,.05,BRASS)
	for i in [-1,0,1]:
		rod(root,Vector3(i*.21,3.24,-8.48),Vector3(i*.21,3.98,-8.48),.017,IRON)
	rod(root,Vector3(-.41,3.61,-8.479),Vector3(.41,3.61,-8.479),.017,IRON)

func build(root):
	prow(root)
	box(root,Vector3(0,3.17,-2.17),Vector3(4.44,.18,11.64),IRON)
	box(root,Vector3(0,TOP-.11,-1.91),Vector3(4.52,.22,11.1),HULL)
	box(root,Vector3(0,3.76,-7.34),Vector3(4.28,1.,.2),HULL)
	for i in 5: window(root,Vector3((i-2)*.84,4.99,-7.35),.84,1.53,0.)
	box(root,Vector3(0,5.84,-7.34),Vector3(4.54,.21,.3),EDGE)
	for s in [-1,1]:
		var x=s*2.13
		for row in [[-6.64,1.37],[-2.75,3.1],[1.8,3.5]]:
			box(root,Vector3(x,3.74,row[0]),Vector3(.16,.96,row[1]),HULL)
			var n=ceili(row[1]/1.3)
			for i in n:
				window(root,Vector3(x,4.99,row[0]+((i+.5)/n-.5)*row[1]),row[1]/n,1.53,PI/2)
		box(root,Vector3(x,5.81,-1.9),Vector3(.19,.21,11.),EDGE)
		box(root,Vector3(s*STEP_X,-.1,1.5),Vector3(1.24,.2,2.26),HULL)
		rail(root,Vector3(3.3*s,0,.4),Vector3(3.3*s,0,2.6))
		rail(root,Vector3(3.3*s,0,2.6),Vector3(2.16*s,0,2.6))
		stairs(root,s,.4,0.,-4.4,U,18)
		for z in [-5.2,-.68]:
			box(root,Vector3(s*STEP_X,U-.1,z),Vector3(1.24,.2,1.62 if z< -4. else 1.26),HULL)
			rail(root,Vector3(3.3*s,U,z-.8),Vector3(3.3*s,U,z+.8))
			var end=z-(.8 if z< -4. else .62)
			rail(root,Vector3(2.16*s,U,end),Vector3(3.3*s,U,end))
		stairs(root,s,-.06,U,2.4,TOP,15)
		box(root,Vector3(s*STEP_X,TOP-.09,2.87),Vector3(1.24,.18,1.37),HULL)
		rail(root,Vector3(s*3.3,TOP,2.2),Vector3(s*3.3,TOP,3.5))
		rail(root,Vector3(s*2.12,TOP,-7.18),Vector3(s*2.12,TOP,2.1))
		# Reinforce the roofline and the joint between the two decks.
		box(root,Vector3(s*2.15,5.92,-1.92),Vector3(.34,.21,11.27),IRON)
		box(root,Vector3(s*2.18,5.8,-1.92),Vector3(.3,.048,11.28),BRASS)
		for z in [-6.5,-3.6,.6,3.2]:
			box(root,Vector3(x,5.68,z),Vector3(.33,.16,.18),mat("ffc97a",0.,2.))
	rail(root,Vector3(-2.12,TOP,-7.18),Vector3(2.12,TOP,-7.18))
	lamp(root,Vector3(0,5.55,-5.1),"ffd596",1.3,5.)
	box(root,Vector3(0,3.68,-6.83),Vector3(3.78,.84,.73),WOOD)
	box(root,Vector3(0,4.12,-6.83),Vector3(3.89,.09,.8),EDGE)
	# The headlamp follows the locomotive on curves and grades.
	headlamp=SpotLight3D.new()
	add_child(headlamp)
	headlamp.position=Vector3(0,3.61,-8.56)
	headlamp.rotation.x=-.14
	headlamp.spot_range=86.
	headlamp.spot_angle=20.
	headlamp.spot_attenuation=1.4
	headlamp.light_color=Color("ffe0aa")
	headlamp.light_energy=8.5

func coach_body(body,index,last):
	box(body,Vector3(0,U-.065,0),Vector3(4.31,.13,7.99),WOOD)
	box(body,Vector3(0,TOP-.1,0),Vector3(4.38,.2,7.99),HULL)
	for s in [-1,1]:
		var x=s*2.08
		for h in [3.7,5.72]:
			box(body,Vector3(x,h,-.73),Vector3(.16,.88 if h<4 else .46,6.45),HULL)
		for i in 6:
			var z=(i-2.5)*1.3
			if i!=5: window(body,Vector3(x,4.81,z),1.3,1.37,PI/2)
			window(body,Vector3(x,1.72,z),1.3,1.52,PI/2)
			box(body,Vector3(x,.4,z),Vector3(.17,.85,1.29),HULL)
			for y in [3.41,5.81]:
				cyl(body,Vector3(2.19*s,y,z),.046,.07,EDGE,XAX,8)
		for y in [3.14,5.94]:
			box(body,Vector3(x,y,0),Vector3(.28,.11,7.91),STRIPE if y<4 else EDGE)
		rail(body,Vector3(x,TOP,-3.86),Vector3(x,TOP,2.42))
		box(body,Vector3(s*2.35,U-.06,2.91),Vector3(.62,.12,1.12),IRON)
		for dz in [-.27,.27]:
			rod(body,Vector3(2.31*s,.2,2.91+dz),Vector3(2.31*s,6.65,2.91+dz),.04,EDGE)
		for i in 19: rod(body,Vector3(2.31*s,.38+i*.33,2.64),Vector3(2.31*s,.38+i*.33,3.18),.03,BRASS)
		for z in [-3.88,3.88]:
			box(body,Vector3(s*1.72,4.57,z),Vector3(.75,2.6,.12),HULL)
	fit_salon(body,index)
	if last:
		box(body,Vector3(0,4.55,3.92),Vector3(3.9,2.61,.12),HULL)
		rail(body,Vector3(-2,TOP,3.86),Vector3(2,TOP,3.86))

func fit_salon(body,index):
	# All furnishings share the coach frame and batch with its static meshes.
	var room=group(body,Vector3.UP*U,"Salon")
	var fabric=["284749","455550","733733"][index]
	var title=["01   /   ШТУРМАНСКАЯ","02   /   СПАЛЬНЫЕ МЕСТА","03   /   СТОЛОВАЯ"][index]
	box(room,Vector3(0,.009,0),Vector3(1.48,.018,7.58),fabric)
	for s in [-1,1]:
		for x in [.65,.70]:
			box(room,Vector3(s*x,.02,0),Vector3(.014,.007,7.53),EDGE)
		# Access to the external ladder beyond the last window stays clear.
		box(room,Vector3(s*1.954,.855,-.69),Vector3(.165,.075,6.42),WOOD)
		box(room,Vector3(s*1.96,2.27,-.69),Vector3(.16,.095,6.42),WOOD)
		for i in 5:
			var z=-3.9+1.3*i
			box(room,Vector3(s*1.963,1.3,z),Vector3(.12,2.53,.1),WOOD)
			for j in 3:
				box(room,Vector3(s*(1.9-.037*(j%2)),1.57,z+.06+j*.068),Vector3(.079,1.32,.08),fabric)
			box(room,Vector3(s*1.835,1.34,z+.13),Vector3(.073,.055,.23),BRASS)
		for z in [-2.55,0.,2.55]:
			box(room,Vector3(s*1.67,2.4,z),Vector3(.68,.11,.14),WOOD,Vector3(0,0,-s*.55))
	for z in [-2.55,0.,2.55]:
		box(room,Vector3(0,2.608,z),Vector3(4.05,.11,.145),WOOD)
		cyl(room,Vector3(0,2.455,z),.043,.24,BRASS)
		cyl(room,Vector3(0,2.34,z),.245,.108,BRASS,Vector3.ZERO,16,.47)
		ball(room,Vector3(0,2.267,z),Vector3(.34,.215,.34),mat("ffdc91",0.,3.))
	for sign_z in [-1,1]:
		box(room,Vector3(0,2.42,sign_z*3.86),Vector3(3.38,.36,.15),WOOD)
		var signboard=plaque(room,Vector3(0,2.414,sign_z*3.763),title,1.04,Vector3(0,PI if sign_z>0 else 0,0))
		signboard.scale=Vector3.ONE*1.84
	lamp(room,Vector3(0,2.1,0),"ffce93",1.45,5.25)
	match index:
		0: chart_room(room,fabric)
		1: sleeping_berths(room,fabric)
		2: dining_tables(room,fabric)

func chart_room(room,fabric):
	for s in [-1,1]:
		var x=s*1.613
		box(room,Vector3(x,.39,-1.85),Vector3(.65,.78,3.18),WOOD)
		box(room,Vector3(x,.81,-1.85),Vector3(.728,.068,3.3),EDGE)
		for i in 4:
			for h in [.25,.58]:
				var front=Vector3(s*1.28,h,-3.04+i*.79)
				box(room,front,Vector3(.045,.296,.743),fabric)
				box(room,front-Vector3.RIGHT*s*.041,Vector3(.06,.046,.16),BRASS)
		box(room,Vector3(x,1.013,.94),Vector3(.58,2.02,1.66),WOOD)
		for j in 4:
			var h=.098+j*.47
			box(room,Vector3(x-s*.285,h+.206,.94),Vector3(.036,.418,1.57),BLACK)
			for i in 9:
				var height=.27+.026*((i+3*j)%5)
				var spine=Vector3(x-s*.328,h+.5*height,.266+i*.166)
				box(room,spine,Vector3(.08,height,.148),[STRIPE,fabric,EDGE,WOOD][(i+j)%4])
				box(room,spine+Vector3(-s*.044,.068,0),Vector3(.015,.021,.129),BRASS)
		# Printed route with station markers, two rolls and a reading lamp.
		box(room,Vector3(x,.852,-1.94),Vector3(.632,.014,1.92),IVORY)
		for z in [-2.91,-.97]:
			cyl(room,Vector3(x,.886,z),.046,.65,IVORY,XAX,12)
		var prev=Vector3(x,.864,-2.78)
		for i in 6:
			var at=Vector3(x+sin(i*1.93)*.203,.864,-2.53+i*.293)
			rod(room,prev,at,.01,STRIPE,6)
			cyl(room,at,.028,.012,BLACK,Vector3.ZERO,8)
			prev=at
		cyl(room,Vector3(x,.886,-.515),.107,.071,BRASS)
		cyl(room,Vector3(x,1.1,-.515),.021,.39,BRASS)
		cyl(room,Vector3(x,1.306,-.515),.163,.149,fabric,Vector3.ZERO,16,.52)
		ball(room,Vector3(x,1.21,-.515),Vector3.ONE*.121,mat("ffdc91",0.,3.))

func sleeping_berths(room,fabric):
	for s in [-1,1]:
		for z in [-2.42,.524]:
			var x=s*1.62
			for dz in [-1.064,1.064]:
				box(room,Vector3(s*1.3,1.234,z+dz),Vector3(.083,2.46,.096),WOOD)
			for h in [.29,1.428]:
				box(room,Vector3(x,h,z),Vector3(.747,.116,2.21),WOOD)
				box(room,Vector3(x,h+.125,z),Vector3(.702,.148,2.059),IVORY)
				ball(room,Vector3(x,h+.235,z-.779),Vector3(.621,.178,.389),IVORY)
				box(room,Vector3(x,h+.21,z+.28),Vector3(.717,.105,1.44),fabric)
				for k in [0,1]:
					box(room,Vector3(x,h+.267,z-.32+k*.07),Vector3(.702,.014,.026),EDGE)
				rod(room,Vector3(s*1.3,h+.46,z+.06),Vector3(s*1.3,h+.46,z+1.064),.021,BRASS)
				cyl(room,Vector3(s*1.3,h+.24,z+.06),.021,.441,BRASS)
		for h in 6:
			rod(room,Vector3(s*1.3,.235+h*.263,-1.36),Vector3(s*1.3,.235+h*.263,-.54),.027,EDGE)

func dining_tables(room,fabric):
	for s in [-1,1]:
		for z in [-2.42,.524]:
			var x=s*1.623
			for d in [-1,1]:
				box(room,Vector3(x,.223,z+d*.864),Vector3(.704,.437,.46),WOOD)
				box(room,Vector3(x,.477,z+d*.864),Vector3(.721,.118,.472),fabric)
				box(room,Vector3(x,.716,z+d*1.088),Vector3(.714,.684,.123),fabric)
				box(room,Vector3(x,1.066,z+d*1.088),Vector3(.727,.052,.124),WOOD)
			cyl(room,Vector3(x,.39,z),.072,.784,IRON)
			cyl(room,Vector3(x,.054,z),.221,.089,BRASS)
			box(room,Vector3(x,.812,z),Vector3(.775,.084,1.071),WOOD)
			box(room,Vector3(x,.86,z),Vector3(.767,.012,.285),fabric)
			for d in [-1,1]:
				cyl(room,Vector3(x,.871,z+.351*d),.145,.024,IVORY)
				cyl(room,Vector3(x-.246,.91,z+.231*d),.058,.114,IVORY)
				cyl(room,Vector3(x-.246,.97,z+.231*d),.045,.009,WOOD)
			ball(room,Vector3(x,1.012,z),Vector3(.26,.26,.26),BRASS)
			cyl(room,Vector3(x,1.147,z),.097,.04,BRASS)
			cyl(room,Vector3(x,.891,z),.099,.054,EDGE)
			rod(room,Vector3(x+.09,1,z),Vector3(x+.205,1.125,z),.029,BRASS)
			ring(room,Vector3(x-.134,1.039,z),.068,.012,WOOD)

func update(s):
	var power=clampf(s.voltage/100.,0.,1.)
	var lit:bool=s.get("headlight",true) and power>.03
	headlamp.light_energy=8.5*power
	lens.emission_energy_multiplier=2.2*power
	if lit!=headlamp.visible:
		headlamp.visible=lit
		lens.emission_enabled=lit
		lens.albedo_color=Color("ffd48a" if lit else "39352e")
