extends "res://src/workshop.gd"

# Front faces +Z. One station, one focus target: status lamps and keys are part of the machine.
const Crew=preload("res://src/crew.gd")
const NAMES=["РУБКА","КОТЕЛЬНАЯ","МАШИННОЕ"]
const ANSWERS=["ЖДЁМ","ПРИНЯТО","ГОТОВО","ОТКАЗ"]
const COLORS=["dca04f","6cc9ec","78db93","ef5837"]
const ENAMEL="204246"
const PAPER="fff0c8"
const INK="281e16"
const SLOT=-.105
const FEED=.308

var post:int
var carriage:Node3D
var roller:Node3D
var notice:Label3D
var marker:Node3D
var status=[]
var ticket:Dictionary
var pinned:Dictionary
var last_ticket=-1
var last_pin=-1
var progress=-1.
var last_status=[-1,-1]

func build(index:int,at:Vector3,angle:float):
	post=index
	position=at
	rotation.y=angle
	var steel=group(self)
	box(steel,Vector3(0,0,-.116),Vector3(.687,.744,.286),IRON)
	box(steel,Vector3(0,0,.033),Vector3(.655,.698,.039),ENAMEL)
	box(steel,Vector3(0,.044,.055),Vector3(.536,.364,.023),BLACK)
	box(steel,Vector3(0,.296,.057),Vector3(.55,.082,.021),WOOD)
	lettering(steel,Vector3(0,.296,.07),"ПРИКАЗЫ   /   "+NAMES[post],.036)
	notice=lettering(steel,Vector3(0,.054,.072),"ОЖИДАНИЕ ПРИКАЗА",.038,GOLD)
	for s in [-1,1]:
		box(steel,Vector3(.188*s,.38,-.086),Vector3(.038,.174,.039),BRASS)
		box(steel,Vector3(0,s*.364,-.049),Vector3(.692,.023,.24),BRASS)
		box(steel,Vector3(s*.326,0,.046),Vector3(.018,.713,.049),BRASS)
		cyl(steel,Vector3(.266*s,.052,.082),.014,.328,BRASS,Vector3.ZERO,10)
		for y in [-.316,.314]:
			cyl(steel,Vector3(s*.297,y,.058),.014,.019,BRASS,ZAX,6)
		for i in 7:
			box(steel,Vector3(s*.295,.165-i*.033,.057),Vector3(.028,.014,.011),BLACK)
	# Roll of paper, bronze hubs and moving type carriage.
	box(steel,Vector3(0,-.161,.096),Vector3(.635,.133,.067),BLACK)
	box(steel,Vector3(0,-.214,.162),Vector3(.62,.018,.052),BRASS)
	roller=group(self,Vector3(0,-.152,.118))
	cyl(roller,Vector3.ZERO,.05,.548,"493930",XAX,20)
	for s in [-1,1]:
		cyl(roller,Vector3(s*.284,0,0),.067,.046,BRASS,XAX,16)
		cyl(roller,Vector3(s*.328,0,0),.041,.051,WOOD,XAX,12)
		for i in 6:
			var a=i*TAU/6.
			cyl(roller,Vector3(s*.307,.052*sin(a),.052*cos(a)),.009,.013,BLACK,XAX,6)
		for i in 3:
			cyl(roller,Vector3(s*(.19+.022*i),0,0),.052,.008,BRASS,XAX,20)
	batch(roller)
	carriage=group(self,Vector3(-.211,-.157,.183))
	box(carriage,Vector3.ZERO,Vector3(.087,.084,.039),COPPER)
	box(carriage,Vector3.UP*.044,Vector3(.055,.016,.03),GOLD)
	cyl(carriage,Vector3.BACK*.025,.016,.012,BLACK,ZAX,8)
	marker=group(self,Vector3.BACK*.093,"PaperFocus")
	ticket=paper(self)
	for i in 2:
		var x=-.145+.29*i
		var y=-.293
		box(steel,Vector3(x,y,.088),Vector3(.282,.114,.082),BLACK)
		cyl(steel,Vector3(x-.103,y,.136),.03,.024,BRASS,ZAX,12)
		var bulb=ball(self,Vector3(x-.103,y,.151),Vector3(.047,.047,.03),BLACK)
		var caption=["КОЧЕГАР","МЕХАНИК"][i] if post==0 else ["ПЕЧАТЬ","ОТВЕТ"][i]
		lettering(steel,Vector3(x+.028,y+.022,.135),caption,.027)
		var response=lettering(self,Vector3(x+.028,y-.023,.135),"",.031)
		status.append([bulb,response])
	# High-mounted clip rail holds a second, independent copy after the tray clears.
	var board=group(self,Vector3(0,.55,-.051))
	board.rotation.x=.14
	box(board,Vector3(0,.042,.005),Vector3(.581,.404,.05),WOOD)
	box(board,Vector3(0,.042,.033),Vector3(.546,.37,.017),ENAMEL)
	pinned=paper(board)
	lettering(board,Vector3(0,.042,.047),"АРХИВ",.041,GOLD)
	box(board,Vector3(0,.214,.079),Vector3(.186,.054,.037),BRASS)
	cyl(board,Vector3(0,.215,.099),.012,.191,RIM,XAX,10)
	batch(steel)

func held_paper(note:Array) -> Node3D:
	post=note[2]
	var page=paper(self)
	print_text(page,note[0],note[1],note[3])
	feed(page,1.)
	page.root.position=-page.sheet.position
	return page.root

func paper(root)->Dictionary:
	# The leading edge moves as the platen feeds; glyphs are revealed line by line.
	var page=group(root)
	var sheet=box(page,Vector3.ZERO,Vector3(.467,FEED,.006),mat(PAPER,0.,.26))
	var line_root=group(page)
	var serial=lettering(line_root,Vector3(0,-.06,.005),"",.035,INK)
	var mode=lettering(line_root,Vector3(0,-.154,.005),"",.047,"812f27")
	var address=lettering(line_root,Vector3(0,-.25,.005),NAMES[post],.028,INK)
	var lines=[serial,mode,address]
	for i in 2:
		lines.append(box(line_root,Vector3(0,-.099-.111*i,.004),Vector3(.405,.003,.001),INK))
	return {"root":page,"sheet":sheet,"edge":line_root,"serial":serial,"mode":mode,"lines":lines}

func print_text(page,number,order,issued):
	var t=floori(issued)
	page.serial.text="№ %04d     %02d.%02d"%[number,floori(t/60.),posmod(t,60)]
	var text=String(Crew.ORDERS[order]).to_upper()
	page.mode.text=text
	page.mode.pixel_size=minf(.051,.61/maxi(text.length(),1))/50.

func feed(page,t):
	page.root.visible=t>.001
	if not page.root.visible: return
	var h=FEED*t
	page.sheet.scale.y=h
	page.sheet.position=Vector3(0,SLOT+h*.5,.087)
	page.edge.position=Vector3(0,SLOT+h,.087)
	for line in page.lines: line.visible=h+line.position.y>.018

func signal_state(i,state:int,caption:String,active:bool):
	var bulb=status[i][0]
	var label=status[i][1]
	if label.text!=caption: label.text=caption
	if last_status[i]==state+int(active)*10: return
	last_status[i]=state+int(active)*10
	label.modulate=Color(COLORS[state])
	bulb.material_override=mat(COLORS[state],0.,1.4) if active else mat("453a30")

func sync(s,time):
	var n:int=s.trays[post]
	if n==0:
		var message="ОЖИДАНИЕ ПРИКАЗА" if s.ticket==0 else "ЛОТОК ПУСТ"
		if notice.text!=message: notice.text=message
	var t=clampf((time-s.printed_at[post])/Crew.PRINT_SEC,0.,1.) if n>0 else 0.
	var printing:bool=n>0 and t<1.
	if n!=last_ticket:
		notice.visible=n==0
		if n>0: print_text(ticket,n,s.order,s.issued)
		last_ticket=n
	# Each return advances the paper by a fraction of a line.
	if t!=progress:
		var advance=(floorf(t*8.)+smoothstep(.65,1.,fposmod(t*8.,1.)))/8.
		feed(ticket,advance)
		progress=t
		roller.rotation.x=advance*TAU
		carriage.position.x=-.211+.422*pingpong(t*8.,1.)
		carriage.position.y=-.157+.009*sin(t*TAU*48.)
	var pin=s.pins[post]
	var number=0 if pin.is_empty() else int(pin[0])
	if number!=last_pin:
		last_pin=number
		if number: print_text(pinned,pin[0],pin[1],pin[3])
		feed(pinned,1. if number else 0.)
	var lit=s.voltage>5.
	for i in 2:
		if post>0 and i==0:
			signal_state(i,0 if printing else 2 if n>0 else 1,"ПЕЧАТЬ" if printing else "ЗАБРАТЬ" if n>0 else "ПУСТО",lit and (not printing or fposmod(time,.24)<.16))
		else:
			var state=int(s.responses[i+1 if post==0 else post])
			signal_state(i,state,ANSWERS[state] if s.ticket>0 else "СВЯЗЬ",lit and s.ticket>0)
