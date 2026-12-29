extends "res://src/workshop.gd"

var sections=[]
var bulbs=[]

func build(count):
	# The engine and the passenger cars each pivot about their own bogies.
	for i in count+1:
		sections.append(group(self,Vector3.ZERO,"Section"+str(i)))
	var builder=preload("res://src/ark.gd").new()
	for j in mini(3,count):
		var body=car(j)
		builder.coach_body(body,j,j==mini(3,count)-1)
		batch(sections[j+1])
	for bulb in builder.materials.values():
		if bulb.emission_enabled and bulb.albedo_color.to_html(false)=="ffdc91": bulbs.append(bulb)
	builder.free()
	var slot=group(sections[0],Vector3(.46,.92,2.52))
	box(slot,Vector3.ZERO,Vector3(.326,.236,.165),IRON)
	box(slot,Vector3(0,.13,-.05),Vector3(.34,.047,.26),BRASS)
	plaque(slot,Vector3(0,0,-.102),"УГОЛЬ",.318,Vector3(0,PI,0))
	var signpost=plaque(sections[0],Vector3(1.163,2.411,3.519),"К ВАГОНАМ",.864,Vector3(0,PI,0))
	signpost.scale=Vector3.ONE*1.52

func car(j):
	var base_z: float = 7.65+8.0*j
	var body = group(sections[j+1],Vector3.BACK*base_z)
	box(body,Vector3.DOWN*0.164,Vector3(4.16,0.294,7.99),IRON)
	for i in 19:
		box(body,Vector3((i-9)*0.217,-0.023,0),Vector3(0.211,0.046,7.998),["804c37","905c41","865038","925b3e"][i%4])
	for side in [-1,1]:
		var x: float = 2.026*side
		box(body,Vector3(x,0.457,0),Vector3(0.104,0.918,7.98),WOOD)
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
			var plate = plaque(body,Vector3(0,2.691,z+0.071*face),["01   /   МАШИННОЕ ОТДЕЛЕНИЕ","02   /   ПАССАЖИРСКИЙ САЛОН","03   /   СМОТРОВОЙ ВАГОН"][j],1.069,Vector3(0,0 if face==1 else PI,0))
			plate.scale=Vector3.ONE*1.86
	for i in 8:
		for s in [-1,1]:
			box(body,Vector3(s*0.813,0.004,i-3.5),Vector3(0.031,0.009,0.71),"d7aa69")
	match j:
		0: engine_room(body)
		1: passenger_salon(body)
		2: observation(body)
	return body

func engine_room(body):
	for side in [-1,1]:
		var x=1.745*side
		for z in [-1.6,.6,2.8]:
			box(body,Vector3(x,.16,z),Vector3(.65,.32,1.24),IRON)
			cyl(body,Vector3(x,.92,z),.25,1.2,TEAL)
			for y in [.38,.86,1.48]:
				cyl(body,Vector3(x,y,z),.27,.065,BRASS)
			ball(body,Vector3(x,1.53,z),Vector3(.51,.27,.51),RIM)
			cyl(body,Vector3(x,2.17,z),.066,1.16,COPPER)
			for y in [1.71,2.61]:
				cyl(body,Vector3(x,y,z),.092,.086,BRASS)
			rod(body,Vector3(x,2.75,z),Vector3(1.38*side,2.75,z),.064,COPPER)
		rod(body,Vector3(x,.52,-1.6),Vector3(x,.52,2.8),.082,COPPER)
		rod(body,Vector3(x,1.83,-1.6),Vector3(x,1.83,2.8),.044,BRASS)

func passenger_salon(body):
	for side in [-1,1]:
		var x=1.61*side
		for z in [-1.88,.18,2.24]:
			box(body,Vector3(x,.238,z),Vector3(.68,.455,1.91),WOOD)
			box(body,Vector3(x,.505,z),Vector3(.714,.136,1.87),"734039")
			box(body,Vector3(side*1.904,.826,z),Vector3(.112,.664,1.86),"734039")
			box(body,Vector3(side*1.904,1.169,z),Vector3(.133,.065,1.87),WOOD)
			for end in [-1,1]:
				box(body,Vector3(x,.648,z+end*.922),Vector3(.69,.26,.061),WOOD)
				box(body,Vector3(x,.793,z+end*.922),Vector3(.71,.055,.086),BRASS)
		for z in [-2.57,-1.27,0.,1.27,2.57]:
			for i in 3:
				box(body,Vector3(side*(1.9-.034*(i%2)),1.905,z+.08*i),Vector3(.078,1.24,.099),"734039")
			box(body,Vector3(side*1.814,1.697,z+.08),Vector3(.067,.041,.26),BRASS)
	box(body,Vector3(0,.008,0),Vector3(1.51,.014,7.76),"335053")

func observation(body):
	for side in [-1,1]:
		var x=1.66*side
		box(body,Vector3(x,.979,0),Vector3(.626,.092,6.18),WOOD)
		box(body,Vector3(side*1.35,.96,0),Vector3(.048,.108,6.21),BRASS)
		for z in [-2.76,-.88,.88,2.76]:
			box(body,Vector3(x,.477,z),Vector3(.099,.943,.1),WOOD)
			cyl(body,Vector3(x,1.074,z),.096,.1,BRASS)
			ball(body,Vector3(x,1.214,z),Vector3(.143,.208,.143),mat("ffcf81",0.,1.8))
			cyl(body,Vector3(x,1.326,z),.12,.071,BRASS,Vector3.ZERO,12,.54)
	# Glazed bulkhead gives an uninterrupted view over the last wagon.
	box(body,Vector3(0,.489,3.906),Vector3(3.13,.97,.087),WOOD)
	box(body,Vector3(0,1.014,3.867),Vector3(3.2,.072,.191),BRASS)
	for i in [-1,0,1]:
		var x=i*1.025
		var m=mat("c7d8d1",.1)
		m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color.a=.12
		box(body,Vector3(x,1.779,3.907),Vector3(1.02,1.48,.016),m)
		box(body,Vector3(x+.513,1.779,3.907),Vector3(.056,1.48,.085),BRASS)
	box(body,Vector3(0,2.25,3.907),Vector3(3.1,.043,.085),BRASS)
