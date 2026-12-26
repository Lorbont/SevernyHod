extends "res://src/workshop.gd"
## Centred models, in local units about 0.5 m across, also used to render the atlas.
const STEEL = "acbfc2"
const RUST = "ae5737"
const TAN = "d89b64"
const OAK = "915632"
const PINE = "be7944"
const SLATE = "344454"
const FABRIC = "4788ac"
const DARK = "172329"


func rivet(root, p, color = BRASS):
	cyl(root,p,0.016,0.021,color,ZAX,6)


func wheel(root,at,r,color):
	var node = group(root,at)
	ring(node,Vector3.ZERO,r,r*0.135,color)
	for j in 3:
		box(node,Vector3.ZERO,Vector3(r*1.93,r*0.14,r*0.14),color,Vector3(0,0,j*PI/3))
	cyl(node,Vector3.ZERO,r*0.29,r*0.56,BRASS,ZAX,10)
	return node


func gear(root,at,r):
	var node = group(root,at)
	for j in 6:
		box(node,Vector3.ZERO,Vector3(r*2.15,r*0.26,0.08),BRASS,Vector3(0,0,j*PI/6))
	cyl(node,Vector3.ZERO,r*0.88,0.1,GOLD,ZAX,16)
	cyl(node,Vector3.ZERO,r*0.61,0.114,OAK,ZAX,16)
	cyl(node,Vector3.ZERO,r*0.34,0.132,BRASS,ZAX,8)
	cyl(node,Vector3.ZERO,r*0.18,0.149,IRON,ZAX,8)


const Vest=preload("res://src/vest.gd")
const Blade=preload("res://src/katana.gd")
const Rifle=preload("res://src/rifle.gd")
func item(parent,k,at := Vector3.ZERO,factor := 1.0,installed := true,row=null):
	var node = group(parent,at,k)
	node.scale = Vector3.ONE*factor
	if k=="vest" or (k!="r160" and Vest.slot(k) in Vest.SLOTS):
		Vest.draw(self,node,row if row else {"parts":[] if k=="vest" else [{"k":k,"hp":100}]},"" if k=="vest" else k)
		return node
	if k=="katana" or Rifle.slot(k) in Blade.SLOTS:
		var kt=Blade.build(node,k,row)
		if k=="katana" and factor==1.0:
			kt.position.x=-.19
			kt.scale=Vector3.ONE*.55
		return node
	if k=="carbine" or Rifle.slot(k) in Rifle.FIT:
		Rifle.build(node,k,row)
		return node
	match k:
		"pc80","r160":
			tank_model(node,k=="r160")
		"carbine","hammer","barrel","body","feed","adjuster","grip","head","drive":
			tool_model(node,k,installed)
		"bolt":
			cyl(node,Vector3.ZERO,0.026,0.4,STEEL,XAX,8)
			cyl(node,Vector3.RIGHT*0.215,0.039,0.109,RIM,-XAX,6,0.0)
			for i in 3:
				box(node,Vector3(-0.15,0,0),Vector3(0.103,0.104,0.011),BRASS,Vector3(PI*i/3,0,0))
		"iron":
			for i in 3:
				var p = group(node,Vector3(0.018*i,0.072*(i-1),0))
				p.rotation.y = -0.46+i*0.45
				box(p,Vector3.ZERO,Vector3(0.48-i*0.03,0.065,0.16),[RIM,RUST,STEEL][i])
				box(p,Vector3(0,0.047,-0.063),Vector3(0.48-i*0.03,0.054,0.04),[RIM,RUST,STEEL][i])
				for x in [-0.16,0.16]:
					rivet(p,Vector3(x,0,0.084),DARK)
		"copper","tube","cylinder":
			var copper: bool = k=="copper"
			for i in (3 if copper else 1):
				var r := 0.072 if copper else 0.125
				var tube = group(node,Vector3(0,0.085 if i==2 else -0.044,0 if i==2 else 0.086*(i*2-1)) if copper else Vector3.ZERO)
				cyl(tube,Vector3.ZERO,r,0.49,COPPER if copper else STEEL,XAX,16)
				for s in [-1,1]:
					cyl(tube,Vector3(0.245*s,0,0),r*0.74,0.006,BLACK,XAX,16)
					cyl(tube,Vector3(0.207*s,0,0),r*1.13,0.043,"e4824d" if copper else RIM,XAX,16)
				if k == "cylinder":
					cyl(tube,Vector3.ZERO,0.138,0.31,TEAL,XAX)
					for x in [-0.16,0.16]:
						cyl(tube,Vector3(x,0,0),0.15,0.034,BRASS,XAX)
						cyl(tube,Vector3(x,0.154,0),0.042,0.092,BRASS,Vector3.ZERO,6)
		"zinc","coal":
			for j in 10:
				var col = ["74879c","93acc4","63778b"] if k=="zinc" else ["1c2633","292c34","42434a"]
				var p := Vector3(0.146*cos(j*2.4),-0.058 if j<6 else 0.028,0.104*sin(j*2.4))
				if j>=6:
					p.x*=0.57
				cyl(node,p,0.112,0.148,col[j%3],Vector3(0.4*j,j,0.51*j),5,0.47)
		"rubber","seal","strap":
			for i in (3 if k=="rubber" else 1):
				ring(node,Vector3.UP*(i-1)*0.073 if k=="rubber" else Vector3.ZERO,0.176,0.045 if k!="seal" else 0.028,OAK if k=="strap" else "283039",Vector3.ZERO)
			if k == "strap":
				box(node,Vector3(0,0,0.185),Vector3(0.158,0.116,0.065),BRASS)
				box(node,Vector3(0,0,0.211),Vector3(0.094,0.069,0.03),WOOD)
			else:
				box(node,Vector3(-0.02,0,0.174),Vector3(0.095,0.239 if k=="rubber" else 0.076,0.102 if k=="rubber" else 0.065),TAN)
		"fiber","fabric":
			if k=="fiber":
				for i in 3:
					var f = group(node,Vector3((i-1)*0.143,0,0))
					cyl(f,Vector3.ZERO,0.046,0.37,WOOD)
					for j in 8:
						cyl(f,Vector3.UP*(j-3.5)*0.034,0.077,0.032,IVORY)
					cyl(f,Vector3.ZERO,0.079,0.046,PINE)
			else:
				for i in 2:
					cyl(node,Vector3(0,0,0.22*i-0.11),0.118,0.422,FABRIC,XAX)
					cyl(node,Vector3(0,0,0.22*i-0.11),0.056,0.437,TEAL,XAX)
				box(node,Vector3.ZERO,Vector3(0.094,0.246,0.446),TAN)
		"wood","timber":
			for i in 3:
				var p := Vector3(0,(i-1)*0.072,0)
				if k=="timber":
					box(node,p,Vector3(0.51,0.066,0.24),TAN if i%2 else PINE)
				else:
					p=Vector3(0,0.091 if i==2 else -0.065,0 if i==2 else 0.096*(i*2-1))
					cyl(node,p,0.096,0.473,WOOD,XAX,9)
					cyl(node,p,0.08,0.48,TAN,XAX,9)
		"hide":
			for j in 4:
				box(node,Vector3.UP*(j-1.5)*0.045,Vector3(0.39,0.043,0.302),OAK if j%2 else WOOD,Vector3(0,j*0.19,0))
			box(node,Vector3.ZERO,Vector3(0.05,0.206,0.42),TAN)
		"tannin","oil":
			var oil: bool = k=="oil"
			cyl(node,Vector3.DOWN*0.037,0.143,0.285,PAINT if oil else RUST,Vector3.ZERO,12)
			cyl(node,Vector3.UP*0.12,0.143,0.05,BRASS,Vector3.ZERO,12,0.46)
			cyl(node,Vector3.UP*0.174,0.072,0.07,IRON,Vector3.ZERO,10)
			cyl(node,Vector3.DOWN*0.04,0.147,0.121,IVORY,Vector3.ZERO,12)
			box(node,Vector3(0,-0.04,0.145),Vector3(0.06,0.06,0.012),TEAL if oil else RED,Vector3(0,0,PI/4))
			if oil:
				pipe(node,[Vector3(-0.07,0.08,0),Vector3(-0.201,0.093,0),Vector3(-0.241,0.195,0)],0.022,BRASS)
		"steel","brass","elastic":
			var col = {"steel":STEEL,"brass":GOLD,"elastic":"648bad"}[k]
			var slab = cyl(node,Vector3.ZERO,0.184,0.178,col,Vector3(0,PI/4,0),4,0.75)
			slab.scale.x*=1.92
			box(node,Vector3.DOWN*0.082,Vector3(0.506,0.031,0.264),BRASS if k=="brass" else RIM)
			for j in 3:
				box(node,Vector3(0.025*(j-1),0.091,0),Vector3(0.013,0.006,0.09),OAK if k=="brass" else SLATE)
		"plate":
			box(node,Vector3.ZERO,Vector3(0.453,0.075,0.357),STEEL)
			for x in [-0.17,0.17]:
				for z in [-0.117,0.117]:
					cyl(node,Vector3(x,0.038,z),0.025,0.012,DARK)
		"gears":
			gear(node,Vector3(-0.085,0.036,0),0.159)
			gear(node,Vector3(0.14,-0.078,0.012),0.1)
		"spring":
			var prev := Vector3.ZERO
			for i in 61:
				var a := i*TAU/12
				var v := Vector3(0.117*cos(a),-0.217+i*0.0072,0.117*sin(a))
				if i>0:
					rod(node,prev,v,0.027,STEEL,6)
				prev=v
		"valve":
			box(node,Vector3(0,-0.047,0),Vector3(0.264,0.203,0.206),PAINT)
			cyl(node,Vector3.DOWN*0.049,0.082,0.478,BRASS,XAX,8)
			cyl(node,Vector3.UP*0.085,0.06,0.15,BRASS)
			wheel(node,Vector3.UP*0.162,0.124,RED).rotation.x=PI/2
		"piston":
			cyl(node,Vector3.ZERO,0.058,0.41,STEEL,XAX)
			cyl(node,Vector3.LEFT*0.14,0.157,0.147,STEEL,XAX)
			for x in [-0.185,-0.126]:
				cyl(node,Vector3.RIGHT*x,0.158,0.02,IRON,XAX)
			ring(node,Vector3.RIGHT*0.19,0.071,0.036,BRASS)
		"fastener":
			for i in 3:
				var p := Vector3(0,0,(i-1)*0.139)
				cyl(node,p,0.039,0.33,STEEL,XAX,10)
				cyl(node,p+Vector3.LEFT*0.159,0.076,0.065,RIM,XAX,6)
				cyl(node,p+Vector3.RIGHT*0.091,0.071,0.061,BRASS,XAX,6)
	batch(node)
	return node


func crate(parent,at,loaded := false):
	var n = group(parent,at,"Crate")
	box(n,Vector3.DOWN*0.195,Vector3(0.67,0.05,0.45),WOOD)
	for s in [-1,1]:
		for i in 3:
			box(n,Vector3(0,i*0.12-0.116,s*0.222),Vector3(0.666,0.114,0.036),[OAK,PINE,OAK][i])
			box(n,Vector3(s*0.318,i*0.12-0.116,0),Vector3(0.034,0.114,0.43),PINE)
		for z in [-0.212,0.212]:
			box(n,Vector3(s*0.304,0,z),Vector3(0.093,0.426,0.071),RIM)
			for h in [-0.146,0.146]:
				rivet(n,Vector3(s*0.302,h,z+signf(z)*0.039))
		box(n,Vector3(s*0.345,0.098,0),Vector3(0.043,0.065,0.18),BRASS)
	if loaded:
		item(n,"steel",Vector3(0,0.15,0),0.84)
	return n


func dial(n,p,r):
	cyl(n,p,r,0.058,BRASS,ZAX)
	cyl(n,p+Vector3.BACK*0.032,r*0.85,0.012,IVORY,ZAX)
	for i in 11:
		var a:=i*0.46-2.3
		box(n,p+Vector3(sin(a)*r*0.706,cos(a)*r*0.706,0.039),Vector3(r*0.04,r*0.16,0.007),RED if i>=9 else IRON,Vector3(0,0,-a))
	cyl(n,p+Vector3.BACK*0.047,r*0.098,0.017,BLACK,ZAX)


func tank_model(n,big):
	var r:=0.154 if big else 0.103
	cyl(n,Vector3.ZERO,r,0.34,SLATE if big else TEAL)
	for s in [-1,1]:
		ball(n,Vector3.UP*0.166*s,Vector3(r*1.98,0.13,r*1.98),SLATE if big else PAINT)
		cyl(n,Vector3.UP*0.14*s,r+0.009,0.041,BRASS)
		for j in 8:
			cyl(n,Vector3(sin(j*PI/4)*r*1.07,0.14*s,cos(j*PI/4)*r*1.07),0.008,0.02,GOLD,Vector3(PI/2,j*PI/4,0),6)
	cyl(n,Vector3.UP*0.229,r*0.428,0.051,BRASS,Vector3.ZERO,8)
	cyl(n,Vector3.UP*0.26,0.026,0.033,COPPER)
	dial(n,Vector3.BACK*r,0.071)
	rod(n,Vector3(0,0,r+0.047),Vector3(0.031,0.031,r+0.047),0.005,BLACK)
	if big:
		for x in [-0.119,0.119]:
			rod(n,Vector3(x,-0.133,0.104),Vector3(x,0.134,0.104),0.014,COPPER)


func tool_model(n,k,installed,moving_parts=false):
	var hammer:bool=k=="hammer"
	var complete:bool=hammer or k=="carbine"
	if k in ["hammer","grip","head","drive"]:
		var joint = group(n,Vector3.UP*0.158 if complete else Vector3.ZERO)
		if k!="hammer":
			joint.scale=Vector3.ONE*(1.55 if k=="head" else 1.0)
		if k in ["hammer","grip"]:
			var handle=group(n,Vector3.DOWN*0.039 if hammer else Vector3.ZERO)
			cyl(handle,Vector3.ZERO,0.024,0.459,RIM)
			for i in 10:
				cyl(handle,Vector3.UP*(i*0.019-0.18),0.033,0.018,OAK if i%2 else WOOD)
			for y in [-0.203,0.023,0.142]:
				cyl(handle,Vector3.UP*y,0.038,0.026,BRASS,Vector3.ZERO,8)
		if k in ["hammer","head"]:
			box(joint,Vector3.LEFT*0.024,Vector3(0.225,0.116,0.12),TEAL)
			for x in [-0.121,0.053]:
				box(joint,Vector3.RIGHT*x,Vector3(0.031,0.127,0.138),BRASS)
			if not moving_parts:
				cyl(joint,Vector3.LEFT*0.166,0.095,0.082,STEEL,XAX,8)
				cyl(joint,Vector3.LEFT*0.213,0.088,0.022,RIM,XAX,8)
			for x in [-0.066,0]:
				rivet(joint,Vector3(x,0,0.061))
		if k in ["hammer","drive"]:
			var actuator=group(joint,Vector3.RIGHT*0.145 if hammer else Vector3.ZERO)
			actuator.scale=Vector3.ONE*(1.0 if hammer else 2.1)
			cyl(actuator,Vector3.ZERO,0.047,0.181,COPPER,XAX)
			for x in [-0.068,0.067]:
				cyl(actuator,Vector3.RIGHT*x,0.065,0.024,RIM,XAX,8)
			pipe(actuator,[Vector3(0.04,0,0.042),Vector3(0.04,-0.08,0.042),Vector3(-0.109,-0.08,0.042)],0.01,BRASS)
			wheel(actuator,Vector3(0,-0.018,0.067),0.037,RED)
		if hammer and installed:
			item(n,"pc80",Vector3(0.096,0.038,0),0.285)
		return
