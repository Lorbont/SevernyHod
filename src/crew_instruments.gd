extends "res://src/workshop.gd"

const Crew=preload("res://src/crew.gd")
const DIAL="edddb0"
const ENAMEL="203d3b"
const VALVES=["generator","compressor","pump"]
var handles={}
var rotors={}
var gauges={}
var telltales={}
var pivot_handles={}
var lamps=[]
var glow={}
var last_power=-1.
var shovel
var load_coal
var coal_cells=[]
var coal_glow=[]
var printers={}
var burns=[]

func panel(root,key,angle):
	var node=group(root,Crew.POINTS[key],key)
	node.rotation.y=angle
	return node

func dial(root,at,key,title,full,warning,high=true):
	var housing=group(root,at)
	cyl(housing,Vector3.ZERO,.164,.081,BLACK,ZAX,32)
	cyl(housing,Vector3.BACK*.045,.155,.026,BRASS,ZAX,32)
	cyl(housing,Vector3.BACK*.06,.144,.012,mat(DIAL,0.,.09),ZAX,32)
	var fixed=group(housing)
	for i in 21:
		var ratio=i*.05
		var a=deg_to_rad(126.-252.*ratio)
		var d=Vector3(-sin(a),cos(a),0)
		var alarm=ratio*full>=warning if high else ratio*full<warning
		box(fixed,d*.121+Vector3.BACK*.069,Vector3(.006,.026 if i%5==0 else .014,.005),RED if alarm else BLACK,Vector3(0,0,a))
		if i%5==0: lettering(fixed,d*.087+Vector3.BACK*.071,str(roundi(ratio*full)),.024,BLACK)
	batch(fixed)
	lettering(housing,Vector3(0,-.095,.071),title,.021,BLACK)
	var needle=group(housing,Vector3.BACK*.077)
	box(needle,Vector3.UP*.04,Vector3(.009,.141,.008),RED)
	cyl(needle,Vector3.BACK*.005,.016,.014,BLACK,ZAX)
	gauges[key]=[needle,full]

func status_lamp(root,at,key):
	cyl(root,at,.057,.032,BRASS,ZAX)
	telltales[key]=ball(root,at+Vector3.BACK*.02,Vector3(.086,.086,.041),BLACK)

func printer(root,key,index,angle):
	var device=preload("res://src/teleprinter.gd").new()
	root.add_child(device)
	device.build(index,Crew.POINTS[key],angle)
	printers[key]=device
	handles[key]=device.marker

func station_sign(root,title,role,color):
	var sign=group(root,Vector3(0,.82,-.114))
	box(sign,Vector3.ZERO,Vector3(.986,.256,.052),BRASS)
	box(sign,Vector3.BACK*.029,Vector3(.967,.237,.019),BLACK)
	box(sign,Vector3(0,-.041,.041),Vector3(.799,.006,.003),color)
	lettering(sign,Vector3(0,.039,.043),title,.066 if title.length()>11 else .083,IVORY)
	lettering(sign,Vector3(0,-.079,.043),role,.047,GOLD)
	for side in [-1,1]:
		box(sign,Vector3(side*.45,0,.039),Vector3(.065,.236,.009),color)
		cyl(sign,Vector3(side*.45,.09,.047),.011,.011,BRASS,ZAX,6)
		box(sign,Vector3(side*.45,-.565,-.014),Vector3(.054,.9,.095),color)
		for j in 3:
			for d in [-1,1]:
				box(sign,Vector3(side*.45+d*.026,-.668+j*.12,.047),Vector3(.08,.026,.016),IVORY,Vector3(0,0,d*.72))
	batch(sign)

func lever(root,key,title,angle,color):
	var n=panel(root,key,angle)
	box(n,Vector3(0,-.123,-.127),Vector3(.285,.433,.135),ENAMEL)
	box(n,Vector3(0,-.12,-.052),Vector3(.065,.299,.022),BLACK)
	plaque(n,Vector3(0,-.371,-.036),title,.38)
	for i in [-1,1]:
		for j in [-1,1]:
			cyl(n,Vector3(.11*i,-.126+j*.18,-.045),.014,.028,BRASS,ZAX,8)
	batch(n)
	var grip=group(n,Vector3(0,-.15,-.015))
	cyl(grip,Vector3.UP*.077,.021,.167,BRASS)
	cyl(grip,Vector3.UP*.15,.041,.203,color,XAX)
	for i in [-1,1]:
		cyl(grip,Vector3(i*.104,.15,0),.044,.018,BRASS,XAX)
	pivot_handles[key]=grip
	handles[key]=group(grip,Vector3.UP*.15)

func handwheel(root,key,color):
	var n=panel(root,key,PI/2)
	plaque(n,Vector3(0,-.327,-.143),"−  МАШИНЫ    /    ТЯГА  +" if key=="divider" else "−  ЗАКРЫТЬ    /    ОТКРЫТЬ  +",.802)
	cyl(n,Vector3.FORWARD*.097,.049,.204,BRASS,ZAX)
	var wheel=group(n)
	for i in 4:
		box(wheel,Vector3.ZERO,Vector3(.021,.412,.027),color,Vector3(0,0,i*PI/4))
	ring(wheel,Vector3.ZERO,.204,.024,color)
	cyl(wheel,Vector3.ZERO,.068,.084,BRASS,ZAX,8)
	cyl(wheel,Vector3(0,.204,.047),.024,.125,WOOD,ZAX)
	handles[key]=group(wheel,Vector3(0,.204,.086))
	rotors[key]=wheel
	batch(wheel)

func engine_room(section):
	for k in rotors: handles.erase(k)
	rotors.clear()
	for k in ["lubricator","bypass","repair"]:
		handles.erase(k)
		pivot_handles.erase(k)
	printers.erase("mechanic_note")
	handles.erase("mechanic_note")
	if not section: return
	var root=group(section)
	printer(root,"mechanic_note",2,-PI/2)
	box(root,Vector3(1.69,1.39,7.14),Vector3(.24,1.81,.59),IRON)
	for dz in [-.225,.225]:
		cyl(root,Vector3(1.57,.745,7.14+dz),.047,1.21,COPPER)
	var split=panel(root,"divider",PI/2)
	box(split,Vector3(0,.225,-.275),Vector3(1.02,1.53,.237),IRON)
	box(split,Vector3(0,.225,-.167),Vector3(1.,1.475,.042),ENAMEL)
	station_sign(split,"РАСПРЕДЕЛИТЕЛЬ","МАШИНЫ    /    ТЯГА","73c7ba")
	dial(split,Vector3(-.198,.505,-.137),"aux_bar","МАШ. БАР",16.,5.,false)
	dial(split,Vector3(.198,.505,-.137),"main_bar","ТЯГА БАР",16.,6.,false)
	handwheel(root,"divider","73c7ba")
	for i in 3:
		var key=VALVES[i]
		var at=Crew.POINTS[key]
		var back=group(root,at, key+" face")
		back.rotation.y=PI/2
		box(back,Vector3(0,.225,-.275),Vector3(1.15,1.53,.237),IRON)
		box(back,Vector3(0,.225,-.167),Vector3(1.097,1.475,.042),ENAMEL)
		for s in [-1,1]:
			cyl(back,Vector3(.516*s,.211,-.125),.017,1.417,BRASS)
		dial(back,Vector3(-.214,.51,-.137),["voltage","air","pump"][i],["НАПР. %","ВОЗДУХ %","НАСОС %"][i],100.,[35.,28.,10.][i],false)
		dial(back,Vector3(.14,.51,-.137),i,"ТЕМП. °C",140.,95.)
		status_lamp(back,Vector3(.361,.508,-.134),key)
		var paint=[BRASS,"328ada","43ac6b"][i]
		station_sign(back,["ГЕНЕРАТОР","КОМПРЕССОР","НАСОС"][i],["СВЕТ   /   ПРОЖЕКТОР","ВОЗДУХ   /   ТОРМОЗА","ВОДА   /   ИНЖЕКТОР"][i],paint)
		handwheel(root,key,paint)
		var key2=["lubricator","bypass","repair"][i]
		var panel2=panel(root,key2,-PI/2)
		box(panel2,Vector3(0,.164,-.272),Vector3(1.067,1.403,.179),IRON)
		dial(panel2,Vector3(0,.439,-.164),["oil","bearing_temp","brake_temp"][i],["МАСЛО %","БУКСА °C","ТОРМ. °C"][i],[100.,160.,400.][i],[28.,85.,265.][i],i!=0)
		status_lamp(panel2,Vector3(-.356,.434,-.162),key2)
		paint=["e7842b",RED,"c9c4aa"][i]
		station_sign(panel2,["СМАЗКА","ОБХОД","РЕМОНТ"][i],["МАСЛО   /   БУКСЫ","РЕЗЕРВНЫЙ КОНТУР","АГРЕГАТЫ"][i],paint)
		lever(root,key2,["E   3 с","E   ВКЛ / ВЫКЛ","E   4,5 с"][i],-PI/2,paint)

func setup(firebox):
	printer(self,"telegraph",0,PI/2)
	printer(self,"answer",1,0.)
	lever(self,"purge","ПРОДУВКА",0.,BLUE)
	lever(self,"ashpan","ЗОЛЬНИК",0.,BLACK)
	lever(self,"ignite","РОЗЖИГ",0.,RED)
	lever(self,"bearing","БУКСА",PI/2,BRASS)
	box(self,Vector3(-2.,4.061,-6.027),Vector3(.2,1.51,.45),IRON)
	box(self,Vector3(1.43,1.21,-1.06),Vector3(.72,1.46,.145),IRON)
	box(self,Vector3(2.15,.394,.85),Vector3(.227,.812,.35),IRON)
	dial(self,Vector3(.762,.407,-1.121),"ash","ЗОЛА %",100.,70.)
	dial(self,Vector3(-1.73,5.097,-7.12),"condensate","КОНД. %",100.,10.)
	for i in 6:
		var at=firebox+Vector3((i%3-1)*.306,.137 if i<3 else -.137,.018)
		var tile=group(self,at)
		var ember=mat("34231f",0.,.01).duplicate()
		coal_glow.append(ember)
		box(tile,Vector3.ZERO,Vector3(.295,.263,.015),ember)
		var pile=group(tile,Vector3.DOWN*.118)
		coal_cells.append(pile)
		for j in 9:
			cyl(pile,Vector3(-.117+(j%5)*.056,.032+floorf(j/5.)*.053,.017),.04,.031,BLACK if j%2 else IRON,Vector3(1.43,0,j*.63),5)
		batch(pile)
		lettering(tile,Vector3(.111,.088,.059),str(i+1),.044,IVORY)
		for j in 3:
			var flame=ball(tile,Vector3((j-1)*.062,0,.048),Vector3(.072,.151,.02),mat(["ff4c11","ff9b0c","ffcf52"][j],0,1.8))
			burns.append(flame)
			flame.rotation.z=(j-1)*.143
	shovel=group(self)
	cyl(shovel,Vector3.BACK*.43,.02,1.036,WOOD,ZAX)
	cyl(shovel,Vector3.BACK*.87,.031,.148,BRASS,ZAX)
	cyl(shovel,Vector3.BACK*.958,.029,.21,WOOD,XAX)
	box(shovel,Vector3(0,0,-.132),Vector3(.277,.029,.354),RIM)
	for s in [-1,1]: box(shovel,Vector3(.132*s,.042,-.13),Vector3(.019,.084,.331),IRON)
	load_coal=group(shovel)
	for j in 7: cyl(load_coal,Vector3((j%3-1)*.07,.064,-.072-floorf(j/3.)*.07),.054,.086,BLACK,Vector3(1.,j,.4),5)

func collect_lights(cab):
	lamps.clear()
	glow.clear()
	last_power=-1.
	for node in cab.find_children("*","OmniLight3D",true,false):
		if node!=cab.alarm and node!=cab.fire_light:
			lamps.append([node,node.light_energy])
	for root in [cab,cab.ark,cab.factory]:
		collect_glow(root)
	for item in cab.factory.bulbs: glow[item]=item.emission_energy_multiplier

func collect_glow(root):
	for m in root.materials.values():
		if m.emission_enabled and m.albedo_color.to_html(false) in ["ffdc93","efab4b","ffb861","ffc97a","ffd48d","ffbc61","ffcf81"]:
			glow[m]=m.emission_energy_multiplier

func power(level):
	if absf(level-last_power)<.002: return
	last_power=level
	for entry in lamps: entry[0].light_energy=entry[1]*level
	for bulb in glow: bulb.emission_energy_multiplier=glow[bulb]*level

func update(cab,g,clock):
	var s=g.loco.s
	var voltage=clampf(s.voltage*.01,0.,1.)
	power(voltage)
	for device in printers.values(): device.sync(s,g.time)
	for key in gauges:
		var gauge=gauges[key]
		if not is_instance_valid(gauge[0]): continue
		var reading:float=s.unit_temp[key] if key is int else s[key]
		gauge[0].rotation.z=deg_to_rad(126.-252.*clampf(reading/gauge[1],0.,1.))
	for key in rotors:
		rotors[key].rotation.z=-TAU*s[key]/50.
	var status={"lubricator":s.oil>=28.,"bypass":s.bypass,"repair":not s.tripped.has(true),"pump":s.pump>=10.,"generator":s.voltage>=35.,"compressor":s.air>=28.}
	for i in 3:
		if s.tripped[i] or s.unit_temp[i]>=95.: status[VALVES[i]]=false
	var active={"purge":float(s.purge),"ignite":float(s.lit),"bypass":float(s.bypass)}
	shovel.position=Vector3(-1.49,.327,2.22)
	shovel.rotation=Vector3(-1.36,0.,0.)
	load_coal.visible=false
	for p in g.players.values():
		if p.use in ["lubricator","repair","bearing","ashpan"]:
			active[p.use]=absf(sin(p.progress*PI*3.))
		if p.use=="fire" and p.scoop:
			var zone=clampi(p.zone if p.zone>=0 else 1,0,5)
			var reach=sin(PI*p.progress)
			var start=p.pos+Vector3(-.2,.73,-.96).rotated(Vector3.UP,p.yaw)
			var end=Vector3((zone%3-1)*.307,1.027 if zone<3 else .752,-.82)
			shovel.position=start.lerp(end,reach)
			shovel.rotation=Vector3(-.2,p.yaw*(1.-reach),smoothstep(.3,.57,p.progress)*2.67)
			load_coal.visible=p.progress<.5
			cab.bucket.position=p.pos+Vector3(-.32,.37,-.31).rotated(Vector3.UP,p.yaw)
			cab.bucket.rotation=Vector3.ZERO
	for key in pivot_handles:
		pivot_handles[key].rotation.x=lerpf(.18,1.24,active.get(key,0.))
	for key in telltales:
		if not is_instance_valid(telltales[key]): continue
		var hot=not status[key] and (key!="bypass" or s.leak)
		telltales[key].material_override=mat("34291e") if voltage<.05 else (mat("ff7943",0.,1.8) if hot else (mat("5cd78d",0.,1.2) if status[key] else mat("34291e")))
	for i in 6:
		var energy=clampf((s.heat[i]-170.)/810.,0.,1.)
		var charge=clampf(s.bed[i]*6./g.loco.c.fireboxKg,0.,1.)
		coal_cells[i].visible=charge>.002
		coal_cells[i].scale.y=.21+charge*1.56
		coal_glow[i].emission=Color("421612").lerp(Color("ff9126"),energy)
		coal_glow[i].emission_energy_multiplier=energy*1.85
		for j in 3:
			var f=burns[i*3+j]
			f.visible=s.lit and charge>.002
			f.scale.y=(.04+.172*energy)*(.86+.14*sin(clock*14.+i*7.+j*3.))
			f.position.y=-.095+f.scale.y*.44

