extends RefCounted

# A signalling diagram: horizontal distances follow chainage, vertical track
# spacing is exaggerated. Read directly from the simulation, never load terrain.
const R=preload("res://src/route.gd")
const F=preload("res://src/folio.gd")
const INK=Color("3c322e")
const FAINT=Color("a9967d")
const TEAL=Color("226760")
const RED=Color("9e402f")
const MAIN=298.
const LEFT=57.
const RIGHT=1063.
const SPAN=2100.
var start:float
var hud
var paper:Vector2

static func at_table(p:Vector3)->bool:
	return absf(p.y-3.26)<.02 and absf(p.z-5.71)<1.17 and absf(p.x)<=1.16

func px(n:float)->float:
	return LEFT+(n-start)*(RIGHT-LEFT)/SPAN

func label(x,y,t,sz=16,col=INK,center=false):
	hud.text_at(paper+Vector2(x,y),t,sz,col,center)

func stroke(x,y,x2,y2,c,w=1.):
	hud.draw_line(paper+Vector2(x,y),paper+Vector2(x2,y2),c,w,true)

func dot(x,y,r,c):
	hud.draw_circle(paper+Vector2(x,y),r,c,true,-1.,true)

func line_y(junction,n):
	return MAIN+maxf(-153.,R.line_x(junction,n)*.93)

func spur_y(junction,n):
	return MAIN+44.*smoothstep(junction,junction+66.,n)

func segment(junction:int,spur:bool,selected:bool):
	var a=maxf(start,junction)
	var b=minf(start+SPAN,junction+220.) if spur else start+SPAN
	if a>=b: return
	var path=PackedVector2Array()
	var steps=ceili((b-a)/10.)
	for i in steps+1:
		var n=lerpf(a,b,float(i)/steps)
		path.append(paper+Vector2(px(n),spur_y(junction,n) if spur else line_y(junction,n)))
	var color=TEAL if selected else INK
	hud.draw_polyline(path,color,4. if selected else 2.5,true)
	if spur and b<start+SPAN:
		stroke(px(b),332,px(b),352,color,4)
		label(px(b)-35,364,"Упор",14,color)
	if junction>=start:
		dot(px(junction),MAIN,8.,INK)
		dot(px(junction),MAIN,5.,TEAL if selected else F.PAPER)
		if px(junction)>LEFT+34 and px(junction)<RIGHT-34:
			label(px(junction),MAIN-16,"◆" if selected else "◇",14,color,true)

func speed_band(a:float,b:float,speed:int):
	var left=px(a)
	var width=px(b)-left
	var tint=RED if speed<=45 else (INK if speed<=60 else TEAL)
	hud.draw_rect(Rect2(paper+Vector2(left,118),Vector2(maxf(.5,width-1.),22)),tint)
	if width>=25.: label(left+width*.5,135,str(speed),15,F.PAPER,true)

func render(c,g,mid):
	hud=c
	var s=g.loco.s
	var turns=g.turns
	var train:float=s.position+g.Rail.PILOT
	var backwards:bool=g.Rail.direction(g)<0
	start=train-(1490. if backwards else 610.)
	paper=mid-Vector2(560,296)
	c.draw_rect(Rect2(Vector2.ZERO,c.size),Color("211d1abb"))
	F.paper(c,Rect2(paper,Vector2(1120,592)))
	c.draw_rect(Rect2(paper+Vector2(12,12),Vector2(1096,568)),FAINT,false,1.)
	F.leaf(c,paper+Vector2(45,64),.8,INK)
	label(130,58,"ПУТЕВАЯ СХЕМА",29)
	var advance=g.Rail.ahead(g)
	label(418,45,"Лимит %d км/ч   →   %d через %d м"%[g.Rail.limit(g),advance.speed,roundi(advance.distance)],17,RED)
	label(418,67,"Уклон через %d м    %+.1f ‰"%[g.Rail.LOOK,advance.grade],15,TEAL)
	label(785,57,"%.2f км     •     %.1f км/ч"%[s.position/1000.,absf(s.speed)*3.6],20)
	stroke(42,80,1078,80,FAINT)
	for k in range(ceili(start/250.),floori((start+SPAN)/250.)+1):
		var x=px(k*250.)
		stroke(x,119,x,371,Color(FAINT,.28))
		label(x,108,"%.2f"%(k*.25),14,INK,true)
	for j in range(floori(start/1800.)-1,floori((start+SPAN)/1800.)+1):
		var a=px(1220.+j*1800)
		var b=px(1440.+j*1800)
		if b<=LEFT or a>=RIGHT: continue
		var x1=maxf(a,LEFT)
		var x2=minf(b,RIGHT)
		c.draw_rect(Rect2(paper+Vector2(x1,127),Vector2(x2-x1,224)),Color(FAINT,.18))
		for k in range(ceili(x1),floori(x2),7):
			stroke(k,127,minf(k+5,x2),135,FAINT)
		if x2-x1>75: label((x1+x2)/2,172,"Тоннель",14,INK,true)
	var line=g.Rail.active_line(g)
	var spur=floori(train/1800.)*1800+370
	var siding:bool=line<0 and train>=spur and train<=spur+220 and turns.get(spur,false)
	stroke(LEFT,MAIN,RIGHT,MAIN,INK,3.)
	# Only the three nearest lines and the actual train's line fit on the page.
	var first=maxi(0,floori((start-900.)/1800.)-1)
	var last=floori((start+SPAN)/1800.)
	for cycle in range(first,last+1):
		var junction=cycle*1800+900
		segment(junction,false,line==junction)
	if line>=0 and line<first*1800+900: segment(line,false,true)
	for cycle in range(floori(start/1800.),last+1):
		var junction=cycle*1800+370
		segment(junction,true,siding and junction==spur)
	var next_switch=g.Rail.next_switch(g)
	var chosen=g.Rail.choice(g,next_switch)
	var way="Главный путь"
	if line>=0:
		way="Боковая линия    •    назад до стрелки %d м"%roundi(train-line)
	elif siding:
		way="Тупик    •    до упора %d м"%roundi(spur+220.-train)
	else:
		var target="главный путь"
		if chosen: target="тупик" if posmod(int(next_switch),1800)==370 else "боковая линия"
		way="Стрелка через %d м    /    %s"%[maxi(0,roundi(next_switch-train)),target]
		var finish=minf(start+SPAN,next_switch)
		stroke(px(train),MAIN,px(finish),MAIN,TEAL,5.)
		if chosen:
			segment(int(next_switch),posmod(int(next_switch),1800)==370,true)
		else: stroke(px(finish),MAIN,px(minf(start+SPAN,next_switch+190.)),MAIN,TEAL,4.)
	# Segment speed strip and longitudinal profile use exactly the same ruler.
	var previous=start
	var cap=g.Rail.speed_at(g,start)
	var terminal=false
	for cycle in range(floori(start/1800.),floori((start+SPAN)/1800.)+1):
		for mark in g.Rail.CHANGES:
			var edge=cycle*1800.+mark
			if edge<=start or edge>=start+SPAN: continue
			var speed=g.Rail.speed_at(g,edge+.01)
			if mark==590 and speed==20 and edge>=train:
				speed_band(previous,edge,cap)
				terminal=true
				break
			if speed==cap: continue
			speed_band(previous,edge,cap)
			previous=edge
			cap=speed
		if terminal: break
	if not terminal: speed_band(previous,start+SPAN,cap)
	stroke(LEFT,429,RIGHT,429,FAINT)
	var profile=PackedVector2Array()
	var bottom=INF
	var top=-INF
	for i in 211:
		var n=start+10.*i
		var height=R.rise(n)
		bottom=minf(bottom,height)
		top=maxf(top,height)
		profile.append(Vector2(px(n),height))
	var scale_y=48./maxf(5.,top-bottom)
	for i in profile.size():
		profile[i]=paper+Vector2(profile[i].x,426.-(profile[i].y-bottom)*scale_y)
	c.draw_polyline(profile,TEAL,2.,true)
	stroke(px(train),376,px(train),429,RED,1.5)
	dot(px(train),426.-(R.rise(train)-bottom)*scale_y,4.,RED)
	var tx=px(train)
	var ty=line_y(line,train) if line>=0 else (spur_y(spur,train) if siding else MAIN)
	var marker=paper+Vector2(tx,ty)
	var direction=-1. if backwards else 1.
	dot(tx,ty,16.,F.PAPER)
	dot(tx,ty,13.,RED)
	c.draw_colored_polygon(PackedVector2Array([marker+Vector2(8*direction,0),marker+Vector2(-5*direction,-7),marker+Vector2(-5*direction,7)]),F.PAPER)
	F.band(c,Rect2(paper+Vector2(40,451),Vector2(1040,62)))
	label(63,489,way,19,F.PAPER)
	if line>=0 or siding:
		label(775,488,"К развилке задним ходом",16,F.SILVER)
	else:
		label(800,488,"J    Перевод из рубки",16,F.SILVER)
	dot(62,548,7,RED)
	label(81,554,"Состав")
	stroke(200,548,237,548,TEAL,4.)
	label(251,554,"Выбранный путь")
	dot(454,548,6,INK)
	dot(454,548,3,F.PAPER)
	label(470,554,"Стрелка")
	label(590,554,"Уклон   %+.1f ‰"%(g.Rail.direction(g)*s.grade),16,TEAL)
	label(815,554,"M   /   Esc     Закрыть схему",16,RED)
	hud=null

