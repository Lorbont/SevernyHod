extends "res://src/goods.gd"
var shell
var sections=[]
var stations := {}
var loose := {}
var marks := {}
var moving := {}
var flames := {}
var lights := {}
var product := {}
var lamps := {}
var edition := -1
var rows := {}
var worker_grips := {}
var stock
var length := 0.0
var ramp
var lever
var gauge_hand
var scenery:={}
var scenery_seed:=-1
var observer_id=1
var signatures := {}


func build(g,count):
	stock = g.stock
	length = 3.65 + count * 8.0
	shell = group(self,Vector3.ZERO,"Body")
	for j in mini(3,count):
		car(j)
	if count>=3:
		make_ramp()
	for key in stock.cfg.stations:
		var s = stock.data.sites[key]
		if s.pos.z > length:
			continue
		var n = wall(key,s)
		stations[key] = n
		match key:
			"smelter","forge": furnace(n,key)
			"lathe": lathe(n)
			"woodshop": carpentry(n)
			"sewing": sewing(n)
			"assembly": assembly(n)
			"steam": steam_station(n)
			"armory": armory(n)
		var bar = group(n,Vector3(0,0.73,0.493))
		plaque(bar,Vector3.ZERO,s.title.to_upper(),1.08)
		lamps[key]=ball(self,bar.global_position + Vector3(-signf(s.pos.x)*0.041,0,signf(s.pos.x)*0.607),Vector3.ONE*0.075,BRASS)
		var tag = lettering(n,Vector3(0,0.58,0.51),"",0.054,GOLD)
		marks[key] = tag
	for key in stock.cfg.storage:
		if not stock.data.sites.has(key):
			continue
		var s = stock.data.sites[key]
		if s.kind=="rack" and s.pos.z <= length:
			var n = wall(key,s)
			stations[key] = n
			rack(n,s.title)
	var slot = group(shell,Vector3(0.46,0.92,2.52))
	box(slot,Vector3.ZERO,Vector3(0.326,0.236,0.165),IRON)
	box(slot,Vector3(0,0.13,-0.05),Vector3(0.34,0.047,0.26),BRASS)
	plaque(slot,Vector3(0,0,-0.102),"УГОЛЬ",0.318,Vector3(0,PI,0))
	var signpost=plaque(shell,Vector3(1.163,2.411,3.519),"МАСТЕРСКАЯ  •  СКЛАД",0.864,Vector3(0,PI,0))
	signpost.scale=Vector3.ONE*1.52
	# Batch static meshes separately so each car can pivot on its bogies.
	var moving_nodes=get_children()
	moving_nodes.erase(shell)
	for i in mini(3,count)+1:
		sections.append(group(self,Vector3.ZERO,"Section"+str(i)))
	for node in shell.get_children():
		node.reparent(section(node.position.z))
	for root in sections: batch(root)
	for node in moving_nodes:
		node.reparent(section(node.position.z))
	refresh(g)

func section(z:float):
	return sections[clampi(1+floori((z-3.65)/8.),0,sections.size()-1)]


func wall(key,s):
	var n = group(shell,Vector3(signf(s.pos.x)*1.579,0,s.pos.z),key)
	n.rotation.y = -signf(s.pos.x)*PI/2
	return n


func car(j):
	var base_z: float = 7.65+8.0*j
	var body = group(shell,Vector3.BACK*base_z)
	box(body,Vector3.DOWN*0.164,Vector3(4.16,0.294,7.99),IRON)
	for i in 19:
		box(body,Vector3((i-9)*0.217,-0.023,0),Vector3(0.211,0.046,7.998),["804c37","905c41","865038","925b3e"][i%4])
	for side in [-1,1]:
		var x: float = 2.026*side
		if j==2 and side==1:
			for end in [-1,1]:
				box(body,Vector3(x,0.457,2.50*end),Vector3(0.104,0.918,2.98),TEAL)
				box(body,Vector3(x,0.925,2.50*end),Vector3(0.164,0.072,2.98),BRASS)
		else:
			box(body,Vector3(x,0.457,0),Vector3(0.104,0.918,7.98),TEAL)
			box(body,Vector3(x,0.925,0),Vector3(0.164,0.072,7.99),BRASS)
		box(body,Vector3(x,2.72,0),Vector3(0.11,0.371,7.984),IRON)
		for y in [2.52]:
			box(body,Vector3(x,y,0),Vector3(0.164,0.072,7.99),BRASS)
		for i in 4:
			var z:= -3.985+i*2.636
			box(body,Vector3(x,1.35,z),Vector3(0.189,2.71,0.164),TEAL)
			box(body,Vector3(x*0.9,2.712,z),Vector3(0.71,0.184,0.154),TEAL,Vector3(0,0,-side*0.72))
			box(body,Vector3(x*0.482,2.944,z),Vector3(2.06,0.162,0.172),TEAL)
			for y in [1.01,2.42]:
				cyl(body,Vector3(1.919*side,y,z),0.026,0.031,BRASS,XAX,6)
		rod(body,Vector3(1.38*side,2.75,-3.98),Vector3(1.38*side,2.75,3.98),0.045,COPPER)
		for i in 5:
			cyl(body,Vector3(1.38*side,2.75,(i-2)*1.878),0.062,0.098,BRASS,ZAX)
		for jx in [-3,-2,2,3]:
			cyl(body,Vector3(side*1.049,-0.87,jx),0.601,0.257,IRON,XAX)
	box(body,Vector3(0,3.053,0),Vector3(4.16,0.175,7.99),"303738")
	for z in [-2.49,0,2.49]:
		cyl(body,Vector3(0,2.849,z),0.048,0.218,BRASS)
		cyl(body,Vector3(0,2.71,z),0.199,0.143,IRON,Vector3.ZERO,16,0.49)
		cyl(body,Vector3(0,2.636,z),0.201,0.023,BRASS)
		ball(body,Vector3(0,2.605,z),Vector3(0.172,0.15,0.172),mat("ffd48d",0,3.4))
		if z==0:
			lamp(body,Vector3(0,2.431,z),"ffcf91",1.45,5.08)
	for z in [-3.88,3.88]:
		for x in [-1,1]:
			box(body,Vector3(x*1.807,1.456,z),Vector3(0.457,2.93,0.106),TEAL)
			box(body,Vector3(x*1.581,1.39,z),Vector3(0.051,2.79,0.135),BRASS)
		box(body,Vector3(0,2.713,z),Vector3(3.43,0.42,0.115),TEAL)
		for face in [-1,1]:
			var plate = plaque(body,Vector3(0,2.691,z+0.071*face),["01   /   МАСТЕРСКАЯ","02   /   СКЛАД","03   /   ЭКСПЕДИЦИИ"][j],1.069,Vector3(0,0 if face==1 else PI,0))
			plate.scale=Vector3.ONE*1.86
	for i in 8:
		for s in [-1,1]:
			box(body,Vector3(s*0.813,0.004,i-3.5),Vector3(0.031,0.009,0.71),"d7aa69")


func bench(n,wood := false):
	for x in [-0.697,0.697]:
		for z in [-0.266,0.267]:
			box(n,Vector3(x,0.433,z),Vector3(0.119,0.84,0.139),OAK if wood else TEAL)
			box(n,Vector3(x,0.061,z),Vector3(0.172,0.115,0.198),WOOD if wood else RIM)
	box(n,Vector3(0,0.235,0),Vector3(1.396,0.066,0.546),WOOD if wood else IRON)
	box(n,Vector3(0,0.825,0),Vector3(1.718,0.118,0.826),OAK if wood else PAINT)
	box(n,Vector3(0,0.897,0),Vector3(1.748,0.073,0.862),PINE if wood else RIM)
	box(n,Vector3(0,0.63,0.411),Vector3(1.46,0.289,0.111),WOOD if wood else IRON)
	for x in [-0.669,0.669]:
		rivet(n,Vector3(x,0.617,0.479))


func furnace(n,key):
	var forge: bool = key=="forge"
	for x in [-0.572,0.572]:
		box(n,Vector3(x,0.147,0),Vector3(0.212,0.261,0.71),RIM)
	box(n,Vector3(0,0.478,0),Vector3(1.303,0.727,0.747),TEAL)
	box(n,Vector3(0,0.866,0),Vector3(1.39,0.115,0.919),RIM)
	box(n,Vector3(0,1.274,-0.28),Vector3(1.304,0.782,0.203),IRON)
	for s in [-1,1]:
		box(n,Vector3(s*0.55,1.268,0),Vector3(0.213,0.757,0.747),IRON if forge else PAINT)
		box(n,Vector3(s*0.451,1.277,0.37),Vector3(0.063,0.744,0.064),BRASS)
		for y in [1.014,1.549]:
			rivet(n,Vector3(s*0.571,y,0.374))
	box(n,Vector3(0,1.645,0),Vector3(1.427,0.139,0.84),RIM if forge else TEAL)
	var hood = cyl(n,Vector3(0,1.84,0),0.573,0.283,RIM if forge else PAINT,Vector3(0,PI/4,0),4,0.5)
	hood.scale.x*=1.631
	cyl(n,Vector3(0,2.465,0),0.158,1.02,IRON)
	for y in [2.019,2.48,2.794]:
		cyl(n,Vector3(0,y,0),0.187,0.054,BRASS if not forge else RIM)
	for j in 17:
		cyl(n,Vector3(sin(53*j)*0.33,0.982,sin(9*j)*0.182),0.079,0.107,DARK,Vector3(j,j,0),6)
	var fire = group(self,n.to_global(Vector3(0,0.992,0.045)))
	fire.rotation.y=n.rotation.y
	for i in 9:
		cyl(fire,Vector3(cos(i*9.15)*0.298,0.12,sin(i*3.63)*0.098),0.089,0.269+sin(i)*0.119,mat("ff872d" if i%2 else "ffd56c",0,2),Vector3(0,0,sin(i)*0.264),6,0.047)
	flames[key]=fire
	lights[key]=lamp(self,n.to_global(Vector3(0,1.224,0.406)),"ff6222",1,2.08)
	if forge:
		cyl(n,Vector3(-0.783,0.377,0.20),0.223,0.744,OAK,Vector3.ZERO,12)
		for y in [0.11,0.66]:
			cyl(n,Vector3(-0.783,y,0.2),0.236,0.072,IRON)
		box(n,Vector3(-0.78,0.855,0.2),Vector3(0.28,0.235,0.31),RIM)
		box(n,Vector3(-0.74,0.995,0.2),Vector3(0.555,0.111,0.343),STEEL)
		cyl(n,Vector3(-1.04,0.993,0.2),0.102,0.232,RIM,XAX,9,0.046)
		var hammer = group(self,n.to_global(Vector3(-0.717,1.496,-0.15)))
		hammer.rotation.y=n.rotation.y
		box(hammer,Vector3(0,0,0.22),Vector3(0.061,0.065,0.585),PINE)
		box(hammer,Vector3(0,0,0.451),Vector3(0.173,0.239,0.173),IRON)
		moving[key]=hammer
	else:
		pipe(n,[Vector3(0.584,0.312,0.134),Vector3(0.808,0.312,0.134),Vector3(0.808,1.746,0.134),Vector3(0.372,1.746,0.134)],0.051,COPPER)
		for y in [0.46,1.636]:
			cyl(n,Vector3(0.808,y,0.134),0.069,0.094,BRASS)
		wheel(n,Vector3(0.795,1.13,0.226),0.164,RED)
		var door = group(self,n.to_global(Vector3(-0.438,1.264,0.418)))
		door.rotation.y=n.rotation.y
		box(door,Vector3(0.442,0,0),Vector3(0.868,0.615,0.077),IRON)
		box(door,Vector3(0.442,0,0.042),Vector3(0.789,0.545,0.025),RIM)
		for i in 5:
			box(door,Vector3(0.232+0.102*i,0,0.061),Vector3(0.047,0.219,0.015),mat("ff8c35",0,1.9))
		moving[key]=door


func lathe(n):
	bench(n)
	for x in [-0.637,0.625]:
		box(n,Vector3(x,1.173,0),Vector3(0.278,0.486,0.437),PAINT)
		cyl(n,Vector3(x,1.412,0),0.178,0.366,TEAL,XAX)
		cyl(n,Vector3(x*0.701,1.412,0),0.169,0.091,BRASS,XAX)
	var spindle = group(self,n.to_global(Vector3(0,1.412,0)))
	spindle.rotation.y=n.rotation.y
	cyl(spindle,Vector3.ZERO,0.101,0.85,STEEL,XAX)
	cyl(spindle,Vector3(-0.338,0,0),0.171,0.112,IRON,XAX,8)
	for i in 3:
		box(spindle,Vector3(-0.296,0,0),Vector3(0.076,0.053,0.355),RIM,Vector3(i*PI/3,0,0))
	moving.lathe=spindle
	for z in [-0.15,0.232]:
		cyl(n,Vector3(0,1.022,z),0.05,1.535,BRASS,XAX)
	box(n,Vector3(0.086,1.139,0.281),Vector3(0.439,0.205,0.268),RIM)
	box(n,Vector3(0.077,1.315,0.219),Vector3(0.214,0.154,0.186),IRON)
	rod(n,Vector3(0.07,1.38,0.22),Vector3(0.263,1.548,0.244),0.023,STEEL)
	ball(n,Vector3(0.263,1.548,0.244),Vector3.ONE*0.096,BLACK)
	wheel(n,Vector3(0.06,1.133,0.458),0.141,BRASS)


func carpentry(n):
	bench(n,true)
	for j in 5:
		box(n,Vector3(-0.59+0.218*j,1.2,-0.293),Vector3(0.201,0.65+sin(j)*0.30,0.089),PINE if j%2 else TAN,Vector3(0,0,0.081*j))
	box(n,Vector3(0.47,1.025,0),Vector3(0.507,0.166,0.291),WOOD)
	rod(n,Vector3(0.437,1.012,0),Vector3(0.621,1.29,0),0.061,IRON)
	ball(n,Vector3(0.301,1.171,0),Vector3.ONE*0.14,GOLD)
	box(n,Vector3(-0.566,0.924,0.44),Vector3(0.335,0.189,0.14),RIM)
	cyl(n,Vector3(-0.56,0.922,0.528),0.077,0.124,BRASS,ZAX)
	cyl(n,Vector3(-0.56,0.91,0.569),0.022,0.377,BRASS)
	var saw = group(self,n.to_global(Vector3(0,1.112,0.153)))
	saw.rotation.y=n.rotation.y
	box(saw,Vector3.ZERO,Vector3(0.407,0.106,0.027),STEEL)
	box(saw,Vector3(-0.248,0,0),Vector3(0.122,0.145,0.055),WOOD)
	moving.woodshop=saw


func sewing(n):
	bench(n,true)
	box(n,Vector3(0,0.974,0),Vector3(1.04,0.081,0.465),IRON)
	box(n,Vector3(0.312,1.212,0),Vector3(0.246,0.43,0.25),IRON)
	box(n,Vector3(0,1.426,0),Vector3(0.893,0.235,0.246),BLACK)
	box(n,Vector3(-0.374,1.337,0),Vector3(0.151,0.277,0.203),IRON)
	rod(n,Vector3(-0.387,1.241,0),Vector3(-0.387,1.004,0),0.013,STEEL)
	box(n,Vector3(-0.352,1.023,0.224),Vector3(0.408,0.026,0.441),FABRIC)
	box(n,Vector3(-0.352,0.974,0.448),Vector3(0.408,0.112,0.034),FABRIC)
	var spool = wheel(self,n.to_global(Vector3(0.479,1.409,0.023)),0.181,BRASS)
	spool.rotation.y=n.rotation.y+PI/2
	moving.sewing=spool
	cyl(n,Vector3(0.148,1.63,0),0.049,0.17,FABRIC)
	cyl(n,Vector3(0.148,1.729,0),0.065,0.025,BRASS)
	item(n,"hide",Vector3(0.588,1.038,0.151),0.82)


func assembly(n):
	bench(n,true)
	box(n,Vector3(0,1.343,-0.345),Vector3(1.647,0.846,0.096),WOOD)
	for j in 6:
		var x := (j-2.5)*0.245
		var y := 1.284 + sin(j)*0.073
		ring(n,Vector3(x,1.553,-0.261),0.067,0.018,STEEL)
		box(n,Vector3(x,(y+1.553)*0.5,-0.26),Vector3(0.036,1.553-y-0.058,0.04),STEEL)
		cyl(n,Vector3(x,y,-0.263),0.06,0.045,BRASS,ZAX,6)
	box(n,Vector3(-0.465,1.032,0.156),Vector3(0.399,0.202,0.287),PAINT)
	for x in [-0.56,-0.333]:
		box(n,Vector3(x,1.165,0.156),Vector3(0.109,0.092,0.28),RIM)
	wheel(n,Vector3(-0.465,1.081,0.338),0.106,BRASS)
	item(n,"fastener",Vector3(0.57,0.985,0.06),0.66)


func rack(n,title):
	for x in [-0.685,0.685]:
		for z in [-0.286,0.286]:
			box(n,Vector3(x,0.98,z),Vector3(0.092,1.965,0.094),TEAL)
	for i in 4:
		var y:=0.183+i*0.542
		box(n,Vector3(0,y,0),Vector3(1.461,0.074,0.672),OAK)
		box(n,Vector3(0,y,0.331),Vector3(1.467,0.043,0.043),BRASS)
	plaque(n,Vector3(0,1.935,0.333),title.to_upper(),1.226)


func refresh(g):
	var d = stock.data
	edition = d.revision
	for key in loose.keys():
		if not d.sites.has(key):
			loose[key].free()
			loose.erase(key)
			signatures.erase(key)
	for key in d.sites:
		var s = d.sites[key]
		if s.pos.y>=-0.5 and s.pos.z > length and absf(s.pos.x)<=2.08:
			continue
		if s.kind=="rack":
			if not stations.has(key):
				continue
			if signatures.get(key)==hash(d.bins[key]):
				continue
			signatures[key]=hash(d.bins[key])
			if rows.has(key):
				rows[key].free()
			var n = group(stations[key],Vector3.ZERO)
			rows[key]=n
			var kinds := []
			for r in d.bins[key]:
				if r.k not in kinds:
					kinds.append(r.k)
			for i in mini(9,kinds.size()):
				item(n,kinds[i],Vector3((i%3-1)*0.433,0.379+floorf(i/3.0)*0.542,0),0.79)
			continue
		if s.kind in ["station","bunker","ramp"]:
			continue
		if (s.kind=="box" or s.has("cache")) and loose.has(key) and signatures.get(key)!=hash(d.bins[key]):
			loose[key].free()
			loose.erase(key)
		if loose.has(key):
			continue
		var n = group(self,s.pos,key)
		loose[key] = n
		match s.kind:
			"ground":
				var dropped=d.bins[key][0]
				item(n,dropped.k,Vector3.ZERO,0.94,stock.cartridge(dropped)!=null)
				ring(n,Vector3.DOWN*0.154,0.263,0.009,mat("faba57",0,0.55),Vector3.ZERO)
			"box":
				signatures[key]=hash(d.bins[key])
				crate(n,Vector3.ZERO)
				if not d.bins[key].is_empty():
					item(n,d.bins[key][0].k,Vector3.UP*0.116,0.815)
			"pack":
				if s.has("cache"):
					signatures[key]=hash(d.bins[key])
					cache_visual(n,d.bins[key],s.title)
					continue
				box(n,Vector3.ZERO,Vector3(0.52,0.394,0.374),OAK)
				for x in [-0.167,0.167]:
					box(n,Vector3.RIGHT*x,Vector3(0.065,0.418,0.395),WOOD)
					box(n,Vector3(x,0.018,0.208),Vector3(0.084,0.056,0.025),GOLD)
			"salvage":
				n.rotation.y = -signf(s.pos.x)*PI/2
				box(n,Vector3(0,-0.41,0),Vector3(0.873,0.55,0.666),WOOD)
				if key=="wreck2":
					crate(n,Vector3(0,0.095,0),true).rotation.z=0.11
				else:
					box(n,Vector3.ZERO,Vector3(0.738,0.426,0.529),RUST)
					if key=="wreck1":
						item(n,"gears",Vector3(0.12,0,0.286))
						item(n,"cylinder",Vector3(-0.15,0.268,0))
					else:
						for j in 3:
							box(n,Vector3((j-1)*0.207,0,0.277),Vector3(0.117,0.303,0.056),IRON)
							cyl(n,Vector3((j-1)*0.207,0.064,0.33),0.048,0.076,BRASS,ZAX)
				plaque(n,Vector3(0,-0.313,0.338),"РАЗБОР",0.609)
	for key in marks:
		if signatures.get(key)==d.jobs[key].v:
			continue
		signatures[key]=d.jobs[key].v
		if product.has(key):
			product[key].free()
			product.erase(key)
		var job = d.jobs[key]
		if job.phase!="idle":
			var k = job.k if job.phase=="ready" else job.input[0].k
			var p = Vector3(0.188,1.076,0.243)
			if key in ["smelter","forge"]:
				p = Vector3(0,1.104,0.216)
			elif key=="lathe":
				p = Vector3(-0.358,1.173,0.157)
			elif key=="sewing":
				p = Vector3(-0.56,1.173,0.155)
			if key=="steam":
				p=Vector3(0.244,0.799,0.15)
			if key=="armory":
				p=Vector3(0.11,1.115,0.149)
			var row=job.out[0] if job.phase=="ready" else job.input[0]
			product[key]=item(stations[key],k,p,1.06 if key=="steam" else 0.81,stock.cartridge(row)!=null)


func update(g,dt):
	var t: float = g.time
	var d = stock.data
	if d.revision!=edition:
		refresh(g)
	if ramp:
		update_field(g)
	worker_grips.clear()
	for key in loose:
		var s = d.sites[key]
		if s.kind!="box":
			continue
		var n = loose[key]
		n.position = s.pos
		n.rotation.y = 0
		var owner = d.carried.find_key(key)
		for id in d.motions:
			var m = d.motions[id]
			if m.get("key","")!=key or not g.players.has(id):
				continue
			if owner != id and (owner != null or m.kind!="SetDown" or t-m.at>=0.83):
				continue
			var p = g.players[id]
			var up: float = smoothstep(0.32,0.79,t-m.at) if owner==id else 1.0-smoothstep(0.03,0.49,t-m.at)
			n.rotation.y = p.yaw if owner==id else m.yaw*up
			var dest: Vector3 = (p.pos if owner==id else m.origin)+Vector3(0,0.931,-0.434).rotated(Vector3.UP,n.rotation.y)
			n.position = (m.origin if owner==id else s.pos).lerp(dest,up)
			worker_grips[id]=n
	for key in marks:
		var job = d.jobs[key]
		var running: bool = job.phase=="running"
		var ready: bool = job.phase=="ready"
		var status: String = stock.phase(key,t)
		if running:
			status+="  %d с"%ceili(job.finish-t)
		marks[key].text=status
		marks[key].modulate=Color("89ffc9" if ready else "ffd490")
		lamps[key].material_override=mat("52ef90" if ready else ("ff8023" if running else "7d6040"),0,2.0 if ready or running else 0.1)
		if flames.has(key):
			flames[key].scale.y=(1.34 if running else 0.31)*(1+0.12*sin(17*t))
			lights[key].light_energy=flames[key].scale.y*1.65
		if not moving.has(key):
			continue
		var motor = moving[key]
		match key:
			"steam": motor.rotation.z=t*4.0 if running else 0.0
			"smelter":
				var a := -PI/2 - (0.18 if running else 2.71)
				motor.rotation.y=lerp_angle(motor.rotation.y,a,1-exp(-8*dt))
			"forge": motor.rotation.x=0.426+0.36*sin(t*8) if running else 0.36
			"lathe": motor.rotation.x=t*10.0 if running else 0.0
			"sewing": motor.rotation.z=t*9.0 if running else 0.0
			"woodshop": motor.position.z=stations[key].position.z+(sin(12*t)*0.17 if running else 0.0)



func armory(n):
	bench(n,true)
	box(n,Vector3(0,0.527,0),Vector3(1.48,0.621,0.61),TEAL)
	for i in 3:
		box(n,Vector3(0.31,0.294+i*0.151,0.344),Vector3(0.685,0.133,0.12),PAINT)
		cyl(n,Vector3(0.31,0.294+i*0.151,0.445),0.033,0.081,BRASS,ZAX)
	for i in 6:
		box(n,Vector3(0,1.04+0.151*i,-0.338),Vector3(1.61,0.145,0.088),OAK if i%2 else WOOD)
	for x in [-0.74,0.74]:
		box(n,Vector3(x,1.424,-0.266),Vector3(0.105,0.993,0.089),PINE)
		for y in [1.046,1.8]:
			rivet(n,Vector3(x,y,-0.218))
	item(n,"carbine",Vector3(0,1.546,-0.15),2.13)
	for j in 3:
		var x := 0.21+0.18*j
		ring(n,Vector3(x,1.259,-0.22),0.047,0.017,STEEL)
		box(n,Vector3(x,1.125,-0.22),Vector3(0.035,0.202,0.036),STEEL)
		cyl(n,Vector3(x,1.031,-0.215),0.031,0.042,BRASS,ZAX)
	box(n,Vector3(-0.49,1.075,0.112),Vector3(0.37,0.25,0.327),PAINT)
	for x in [-0.62,-0.36]:
		box(n,Vector3(x,1.216,0.112),Vector3(0.107,0.098,0.334),RIM)
	cyl(n,Vector3(-0.49,1.067,0.298),0.077,0.147,BRASS,ZAX)
	rod(n,Vector3(-0.49,1.105,0.359),Vector3(-0.49,0.784,0.359),0.024,BRASS)
	item(n,"head",Vector3(0.547,1.066,0.159),0.8)


func steam_station(n):
	for x in [-0.48,0.48]:
		box(n,Vector3(x,0.134,0),Vector3(0.252,0.26,0.771),RIM)
	box(n,Vector3(0,0.237,0),Vector3(1.28,0.149,0.782),IRON)
	box(n,Vector3(0,0.895,-0.24),Vector3(1.166,1.252,0.294),TEAL)
	for x in [-0.514,0,0.514]:
		box(n,Vector3(x,0.83,0.028),Vector3(0.106,1.08,0.59),PAINT)
	box(n,Vector3(0,1.493,0),Vector3(1.18,0.602,0.662),TEAL)
	cyl(n,Vector3(0,1.748,0),0.445,0.642,TEAL,ZAX)
	for x in [-0.244,0.244]:
		for y in [0.41,1.17]:
			cyl(n,Vector3(x,y,0.13),0.19,0.078,BRASS)
			cyl(n,Vector3(x,y+0.021,0.13),0.151,0.068,IRON)
	item(n,"pc80",Vector3(-0.259,0.781,0.127),1.31)
	pipe(n,[Vector3(0,2.095,0),Vector3(0,2.37,0),Vector3(0.658,2.37,0),Vector3(0.658,0.198,0)],0.052,COPPER)
	for y in [0.25,0.831,1.647,2.109]:
		cyl(n,Vector3(0.658,y,0),0.079,0.088,BRASS)
	dial(n,Vector3(0,2.013,0.387),0.227)
	moving.steam=wheel(self,n.to_global(Vector3(0.658,1.372,0.257)),0.178,RED)
	moving.steam.rotation.y=n.rotation.y
	var mount=group(self,n.to_global(Vector3(0,2.013,0.437)))
	mount.rotation.y=n.rotation.y
	gauge_hand=group(mount)
	box(gauge_hand,Vector3(0,0.067,0),Vector3(0.019,0.198,0.015),RED)


func make_ramp():
	var n=group(shell,Vector3(1.88,0,22.47))
	n.rotation.y=-PI/2
	box(n,Vector3(0,0.596,0),Vector3(0.331,1.19,0.318),TEAL)
	box(n,Vector3(0,1.103,0.171),Vector3(0.302,0.355,0.079),BRASS)
	lever=group(self,n.to_global(Vector3(0,1.046,0.218)))
	cyl(lever,Vector3.ZERO,0.071,0.096,IRON,XAX)
	rod(lever,Vector3.ZERO,Vector3(-0.109,0.221,0),0.021,STEEL)
	cyl(lever,Vector3(-0.109,0.221,0),0.058,0.226,GOLD,ZAX)
	plaque(n,Vector3(0,0.801,0.181),"ТРАП",0.30)
	var signboard=plaque(shell,Vector3(1.928,2.338,23.65),"ВЫХОД    /    ЭКСПЕДИЦИЯ",1.074,Vector3(0,-PI/2,0))
	signboard.scale*=1.71
	ramp=group(self,Vector3(2.08,0,23.65))
	for s in [-1,1]:
		box(ramp,Vector3(2.115,-0.066,s*0.886),Vector3(4.23,0.201,0.102),IRON)
		box(ramp,Vector3(2.115,0.039,s*0.886),Vector3(4.23,0.044,0.111),BRASS)
	for j in 18:
		box(ramp,Vector3(0.1175+j*0.235,-0.055,0),Vector3(0.226,0.11,1.719),PINE if j%2 else OAK)
		box(ramp,Vector3(0.045+j*0.235,0.005,0),Vector3(0.036,0.015,1.706),RIM)
	batch(ramp)


func cache_visual(n,rows_in,title):
	n.rotation.y=-PI/2
	crate(n,Vector3(0,-0.086,0)).scale=Vector3.ONE*1.86
	box(n,Vector3(0,0.403,-0.414),Vector3(1.226,0.619,0.073),WOOD,Vector3(-0.178,0,0))
	for x in [-0.505,0.505]:
		box(n,Vector3(x,0.403,-0.414),Vector3(0.097,0.626,0.096),RIM,Vector3(-0.178,0,0))
	for i in mini(3,rows_in.size()):
		item(n,rows_in[i].k,Vector3((i-1)*0.327,0.258,sin(i*3.6)*0.216),0.89).rotation.y=(i-1)*0.56
	plaque(n,Vector3(0,0.491,-0.278),title.to_upper() if rows_in else "ПУСТО",0.972)
	box(n,Vector3(0,0.764,-0.446),Vector3(0.262,0.057,0.066),mat("fabb60",0,1.47) if rows_in else RIM)
	batch(n)


func update_field(g):
	var f=stock.field
	var a:float=f.fraction(g)
	ramp.rotation.z=lerpf(PI/2,-atan2(1.86,3.8),a)
	ramp.scale.x=lerpf(0.26,1.0,a)
	lever.rotation.z=1.35*a
	gauge_hand.rotation.z=2.3-4.6*g.loco.s.pressure/20.0
	var seed_id:int=stock.data.world_seed
	var desired={}
	var distance:float=g.loco.s.position
	if g.players.has(observer_id):
		var pos:Vector3=g.players[observer_id].pos
		if absf(pos.x-25.)<300.:
			for n in f.Regions.nearby(seed_id,distance+23.65-pos.z,290.): desired[n]=true
	for n in scenery.keys():
		if not desired.has(n) or scenery_seed!=seed_id:
			scenery[n].queue_free()
			scenery.erase(n)
	scenery_seed=seed_id
	for n in desired:
		if not scenery.has(n):
			scenery[n]=group(self,Vector3(0,-1.86,23.65))
			build_stop(scenery[n],n)
		scenery[n].position.z=23.65+distance-f.Regions.station(seed_id,n)

func build_stop(root,stop):
	var side:=1 if stop%2==0 else -1
	landmark(root,stock.field.type_id(stock,stop),side)
	settlement(root,stop)
	var signpost=group(root,Vector3(9,0,-2.61*side))
	signpost.rotation.y=-PI/2
	for x in [-1,1]:
		box(signpost,Vector3(x,1.337,0),Vector3(0.121,2.674,0.12),WOOD)
		cyl(signpost,Vector3(x,2.707,0),0.109,0.093,BRASS)
	var nameplate=plaque(signpost,Vector3(0,2.193,0.082),stock.field.title(stock,stop).to_upper(),1.08)
	nameplate.scale*=2.38
	var marker=plaque(signpost,Vector3(0,1.85,0.097),"ПИКЕТ   %03d"%stop,0.824)
	marker.scale*=1.63
	for i in 4:
		var anchor=stock.field.cache_position(i,stop)-Vector3(0,-1.86,23.65)
		var pad=group(root,anchor)
		cyl(pad,Vector3.DOWN*0.139,2.52,0.305,"907449",Vector3(0,0.13*i,0),8,0.91).scale.x*=0.86
		if i<1:
			continue
		for z in [-1.827,1.827]:
			box(pad,Vector3(1.176,1.566,z),Vector3(0.146,3.132,0.167),WOOD)
			rod(pad,Vector3(1.156,1.923,z),Vector3(-0.46,2.754,z),0.077,PINE,6)
		box(pad,Vector3(0,2.949,0),Vector3(3.43,0.144,4.37),TEAL,Vector3(0,0,0.19))
		for j in 9:
			box(pad,Vector3(0,3.017,(j-4)*0.51),Vector3(3.49,0.081,0.053),RIM,Vector3(0,0,0.19))
		if i==3:
			for j in 4:
				if stock.field.type_id(stock,stop)==0:
					cyl(pad,Vector3(1.46,0.19+0.364*j,0),0.184,2.93,WOOD,ZAX,9)
				else:
					cyl(pad,Vector3(1.36,0.556,j*0.74-1.11),0.346,1.1,RUST if stock.field.type_id(stock,stop)==1 else SLATE)
					for y in [0.16,0.95]:
						cyl(pad,Vector3(1.36,y,j*0.74-1.11),0.356,0.055,IRON)
	var rng:=RandomNumberGenerator.new()
	rng.seed=stock.field.Regions.roll(stock.data.world_seed,stop,0,6)
	for i in 43:
		var p := Vector3(rng.randf_range(6,39),0,rng.randf_range(-32,32))
		cyl(root,p,0.312,0.376,RIM,Vector3(0.2,p.z,0.29),5,0.44)
	batch(root)


func landmark(root,kind,side):
	var shed=group(root,Vector3(42.8,0,side*0.8))
	shed.rotation.y=-PI/2
	var siding=[OAK,"984d36","536366"][kind]
	box(shed,Vector3(0,2.4,0),Vector3(14,4.8,7.1),siding)
	for i in 12:
		box(shed,Vector3(0,0.21+i*0.4,3.55),Vector3(14,0.045,0.063),WOOD if kind==0 else IRON)
	for i in 7:
		var x:float=(i-3)*2.21
		box(shed,Vector3(x,2.375,3.624),Vector3(0.145,4.75,0.21),WOOD)
		if absf(x)<2.5:
			continue
		box(shed,Vector3(x,2.39,3.714),Vector3(1.55,1.73,0.184),IRON)
		for j in 4:
			box(shed,Vector3(x+0.364*(2*(j%2)-1),2.39+0.401*(2*floori(j/2)-1),3.828),Vector3(0.632,0.665,0.1),"547377")
	for s in [-1,1]:
		box(shed,Vector3(0,5.17,s*1.976),Vector3(15.1,0.221,4.448),TEAL,Vector3(0.329*s,0,0))
		box(shed,Vector3(0,4.51,s*4.016),Vector3(15.11,0.287,0.21),IRON)
		box(shed,Vector3(s*1.01,1.816,3.763),Vector3(1.957,3.632,0.155),WOOD)
		box(shed,Vector3(s*1.01,1.83,3.888),Vector3(0.151,3.932,0.11),PINE,Vector3(0,0,-0.471*s))
	var plate=plaque(shed,Vector3(0,4.062,3.999),stock.cfg.outposts[kind][0].to_upper(),1.039)
	plate.scale=Vector3.ONE*5.34
	if kind==0:
		for j in 2:
			var pile=group(shed,Vector3(-10.52,0,1.41-j*3.23))
			for i in 4-j:
				for x in 7-i:
					var v:=Vector3((x-3+i*0.5)*0.768,0.39+0.646*i,0)
					cyl(pile,v,0.38,3.04,WOOD,ZAX,9)
					cyl(pile,v+Vector3.BACK*1.529,0.315,0.044,PINE,ZAX,9)
					cyl(pile,v+Vector3.BACK*1.559,0.131,0.027,TAN,ZAX,8)
	elif kind==1:
		for x in [3.51,5.31]:
			cyl(shed,Vector3(x,5.58,-1.23),0.627,11.06,RUST,Vector3.ZERO,10,0.673)
			for y in [6.8,8.35,10.94]:
				cyl(shed,Vector3(x,y,-1.23),0.527,0.245,IRON)
	else:
		var tower=group(shed,Vector3(9.442,0,0))
		for s in [-1,1]:
			for z in [-1.37,1.37]:
				rod(tower,Vector3(2.122*s,0,z),Vector3(s*0.584,10.23,z),0.236,IRON,6)
				for i in 3:
					rod(tower,Vector3(1.57*s,i*2.83,z),Vector3(-1.38*s,(i+1)*2.83,z),0.097,RIM,6)
		wheel(tower,Vector3(0,9.23,1.579),1.622,RUST)
		box(tower,Vector3(0,11.06,0),Vector3(5.2,0.27,4.13),IRON)
	for i in range(2,8):
		for s in [-1,1]:
			box(root,Vector3(37.99,0.718,s*(i*2.92+2.922)),Vector3(0.136,1.473,0.136),WOOD)
			for y in [0.43,1.25]:
				box(root,Vector3(37.99,y,s*(i*2.92+4.38)),Vector3(0.086,0.151,2.96),PINE)

const Trip=preload("res://src/expedition.gd")
func settlement(root,stop):
	var kind=Trip.kind(stock.data.world_seed,stop)
	var road="464240" if kind else "94704b"
	box(root,Vector3(29,.005,14),Vector3(51,.035,4),road)
	box(root,Vector3(32,.008,-14),Vector3(45,.035,4),road)
	box(root,Vector3(34,.011,0),Vector3(3.9,.04,31),road)
	box(root,Vector3(19,.012,-22),Vector3(2.8,.04,18),"926949")
	box(root,Vector3(22,.011,-29),Vector3(7,.04,2.4),"926949")
	for pos in Trip.homes(stock.data.world_seed,stop):
		var h=group(root,pos)
		if pos.z>0: h.rotation.y=PI
		var col=[OAK,"844639","536469"][kind]
		for board in 16:
			box(h,Vector3(0,.01,board*.5-3.75),Vector3(8,.095,.493),["674c3a","795b43"][board%2] if kind!=2 else IRON)
		lamp(h,Vector3(0,2.77,0),"ffcb8b",1.48,5.6)
		cyl(h,Vector3(0,2.97,0),.32,.16,mat("ffd48a",.1,2.))
		for s in [-1,1]:
			box(h,Vector3(s*3.86,1.67,-3.81),Vector3(.32,3.4,.32),WOOD)
		for j in 3:
			box(h,Vector3(-2.7+j*.39,1.06,-2),Vector3(.28,.34,.29),[BRASS,TEAL,RUST][j])
		box(h,Vector3(-1.9,1.96,-3.86),Vector3(2.4,1.3,.09),WOOD)
		box(h,Vector3(-1.9,1.96,-3.79),Vector3(2.17,1.06,.04),"b6a57d")
		var floors=[1,3,1][kind]
		for level in floors:
			var floor_node=group(h,Vector3.UP*3.4*level)
			box(floor_node,Vector3(0,3.4,0),Vector3(8.7,.26,8.7),IRON)
			box(floor_node,Vector3(0,1.7,-4),Vector3(8,3.4,.2),col)
			for s in [-1,1]:
				box(floor_node,Vector3(4*s,1.7,0),Vector3(.2,3.4,8),col)
				box(floor_node,Vector3(2.55*s,1.7,4),Vector3(3,3.4,.2),col)
				box(floor_node,Vector3(2.55*s,1.8,4.14),Vector3(1.46,1.45,.08),mat("f9bb62",.1,.66))
				for j in [-1,0,1]:
					box(floor_node,Vector3(2.55*s+.74*j,1.8,4.2),Vector3(.08,1.6,.1),IRON)
			box(floor_node,Vector3(0,2.95,4),Vector3(2,.9,.2),col)
			if level: box(floor_node,Vector3(0,1.25,4),Vector3(2,2.5,.2),col)
		if kind==0:
			for s in [-1,1]:
				box(h,Vector3(2.2*s,4.19,0),Vector3(4.8,.22,9),TEAL,Vector3(0,0,-s*.34))
		if kind==2: cyl(h,Vector3(2,5,-2),.62,10,RUST)
		box(h,Vector3(-2,.82,-2),Vector3(2.7,.16,1.25),WOOD)
		for j in [-1,1]: box(h,Vector3(-2+j,.4,-2),Vector3(.17,.8,1),IRON)
		box(h,Vector3(3,1,-2),Vector3(1,2,2),TEAL)
		for j in 3: box(h,Vector3(2.45,.4+j*.61,-2),Vector3(.12,.07,2),BRASS)
		if kind==2: cyl(h,Vector3(2,.7,1),.6,1.4,RUST)
		else: box(h,Vector3(2,.34,1),Vector3(1.35,.67,2.3),"98745e")
		plaque(h,Vector3(0,2.89,4.15),["ДОМ","КВАРТАЛ","ЦЕХ"][kind],1.6)
	var gate=group(root,Trip.GATE)
	for s in [-1,1]:
		box(gate,Vector3(1.6*s,1.6,0),Vector3(.42,3.2,1.3),WOOD)
		box(gate,Vector3(1.6*s,2.13,.73),Vector3(.21,.42,.18),mat("ffad47",0,3))
	box(gate,Vector3(0,3.18,0),Vector3(4,.48,1.5),WOOD)
	box(gate,Vector3(0,1.55,-.64),Vector3(3,3,.1),BLACK)
	plaque(gate,Vector3(0,3.18,.79),"ШАХТА   /   K",1.1).scale=Vector3.ONE*3.
	var cave=group(root,Vector3.DOWN*30)
	var rng=RandomNumberGenerator.new()
	rng.seed=Trip.Regions.roll(stock.data.world_seed,stop,0,49)
	box(cave,Vector3(30,-.18,-41),Vector3(28,.36,31),"55483c")
	box(cave,Vector3(30,4.27,-41),Vector3(28,.6,31),"302f32")
	for x in range(17,42):
		for z in range(-55,-26):
			var cell=Vector3(x+.5,0,z+.5)
			if Trip.free_room(cell): continue
			for axis in [Vector3.LEFT,Vector3.RIGHT,Vector3.FORWARD,Vector3.BACK]:
				if not Trip.free_room(cell+axis): continue
				box(cave,cell+Vector3.UP*2,Vector3(1.04,4.3,1.04),"3e4043")
				for k in 3:
					box(cave,cell+axis*.24+Vector3.UP*(.54+k*1.41),Vector3(1.1,1.42,1.12),["555050","4b4945","363538"][rng.randi()%3],Vector3(.14,rng.randf(),-.08))
				break
	for loc in [Vector3(24,0,-29),Vector3(23,0,-38),Vector3(28,0,-44),Vector3(35,0,-50)]:
		lamp(cave,loc+Vector3.UP*3,"ffbf78",3.2,8)
		ball(cave,loc+Vector3.UP*3.5,Vector3.ONE*.32,mat("ffbb57",0,4))
		box(cave,loc+Vector3.UP*3.8,Vector3(4.6,.29,.29),WOOD)
		for s in [-1,1]: box(cave,loc+Vector3(2*s,1.9,0),Vector3(.24,3.8,.24),WOOD)
	plaque(cave,Trip.GATE+Vector3(0,1.6,1.25),"K   /   ВЫХОД",1.,Vector3(0,PI,0)).scale=Vector3.ONE*2.7
	for i in 3:
		var rock=Trip.VEINS[i]
		ball(cave,rock+Vector3.UP*.49,Vector3(2.3,1.8,2.1),"363437")
		for j in 10:
			var a=j*2.4
			box(cave,rock+Vector3(cos(a)*.75,.9+rng.randf()*.34,sin(a)*.75),Vector3(.44,.67,.39),mat(["a4bfcd","ef8248","c3ae64"][i],.44,.5),Vector3(a,a,.5))
