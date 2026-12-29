extends RefCounted

const Folio=preload("res://src/folio.gd")
const Orders=preload("res://src/orders.gd")
const INK=Color("302724")
const RED=Color("983826")
const TEAL=Color("205954")
const FADE=Color("6a5542")
const RULE=Color("947d63a6")
const GREEN=Color("9ad4b9")
const KEYS=Orders.PRINTERS
const STATIONS=["РУБКА","КОТЕЛЬНАЯ","ВАГОН 01"]
const W=804
const H=668
var c
var p:Vector2

func line(x,y,x2,y2,tint=RULE,w=1.):
	c.draw_line(p+Vector2(x,y),p+Vector2(x2,y2),tint,w,true)

func put(x,y,txt,sz=18,tint=INK,span=0,center=false):
	# A long name or the player's fallback font must not spill into another cell.
	if span>0:
		while sz>12 and c.font.get_string_size(txt,HORIZONTAL_ALIGNMENT_LEFT,-1,sz).x>span:
			sz-=1
	c.text_at(p+Vector2(x,y),txt,sz,tint,center)

func stamp(x,y,id:int,old:bool):
	var col=Color(RED if old else TEAL,.84)
	var at=p+Vector2(x,y)
	for r in [53,49,34]:
		c.draw_arc(at,r,0,TAU,64,col,1.9 if r==53 else 1.,true)
	for i in 36:
		var dir=Vector2.from_angle(i*TAU/36.)
		c.draw_line(at+dir*44,at+dir*47,col,1.4,true)
	c.draw_rect(Rect2(at-Vector2(65,13),Vector2(130,26)),Color("eadbc4"))
	line(x-64,y-13,x+64,y-13,col,1.8)
	line(x-64,y+13,x+64,y+13,col,1.8)
	put(x,y+6,"УСТАРЕЛ" if old else "ПЕРЕДАНО",16,col,121,true)
	put(x,y-17,"04",15,col,38,true)
	put(x,y+29,"%02d"%(id+1),14,col,38,true)

func time_label(seconds:float):
	var total=floori(seconds)
	return "%02d:%02d:%02d"%[floori(total/3600.),floori(total/60.)%60,total%60]

func read_order(canvas,game,player):
	c=canvas
	var g=game.g
	var s=g.loco.s
	var note=player.note
	var id:int=note[0]
	var mode:int=note[1]
	var post:int=note[2]
	var mine=g.post(game.local_id)==post
	var old=id!=s.ticket
	var brief=Orders.brief(mode,post)
	var ink=RED if mode==10 or old else TEAL
	var mid:Vector2=c.size*.5
	p=mid-Vector2(W*.5,391)
	c.draw_rect(Rect2(Vector2.ZERO,c.size),Color("211d1abb"))
	var sheet=Rect2(p,Vector2(W,H))
	c.draw_rect(sheet.grow(5),Color("100c0926"))
	c.draw_rect(Rect2(p+Vector2(7,11),sheet.size),Color("100c0966"))
	Folio.paper(c,sheet)
	c.draw_rect(sheet,Color("d4ae742b"))
	c.draw_rect(sheet.grow(-14),FADE,false,1.4)
	c.draw_rect(sheet.grow(-19),RULE,false,1.)
	for corner in [Vector2(19,19),Vector2(W-19,19),Vector2(W-19,H-19),Vector2(19,H-19)]:
		c.draw_circle(p+corner,3.,FADE)
	Folio.leaf(c,p+Vector2(44,76),.89,FADE)
	put(143,57,"СЕВЕРНЫЙ ХОД   /   ПАРОВОЗ 04",18,INK)
	put(144,80,"СЛУЖБА ДВИЖЕНИЯ     •     МАШИННЫЙ ТЕЛЕГРАФ",14,FADE)
	put(671,57,"№ %04d"%id,25,ink,163,true)
	put(671,81,time_label(note[3]),17,FADE,163,true)
	line(41,98,W-41,98,FADE,2.)
	line(41,103,W-41,103)
	put(43,139,"ПРИКАЗ    /    "+STATIONS[post],18,FADE)
	put(638,139,Orders.POSTS[post].to_upper(),18,ink,234,true)
	put(41,202,Orders.NAMES[mode].to_upper(),48,ink,712)
	c.draw_rect(Rect2(p+Vector2(41,225),Vector2(722,37)),INK)
	put(57,250,"ПАРАМЕТР",17,Folio.PAPER)
	put(421,250,"ЗАДАНИЕ",17,Folio.PAPER)
	for i in 4:
		var row=brief.rows[i]
		var y=262+i*51
		if i%2==0:
			c.draw_rect(Rect2(p+Vector2(41,y),Vector2(722,51)),Color("97693710"))
		put(57,y+33,row[0],22,INK,333)
		put(421,y+33,row[1],23,ink,326)
		line(41,y+51,763,y+51)
	line(403,262,403,466)
	put(44,505,"УКАЗАНИЯ БРИГАДЕ",16,FADE)
	for i in 2:
		put(44,541+i*33,brief.notes[i],20,INK,570)
	stamp(690,545,post,old)
	line(42,607,762,607)
	if old:
		put(43,633,"Действует приказ № %04d. Возьмите новый лист у телеграфа."%s.ticket,18,RED,711)
	elif post==0:
		put(43,633,"Кочегар    /    "+Orders.STATUS[s.responses[1]],17,INK,329)
		put(407,633,"Механик    /    "+Orders.STATUS[s.responses[2]],17,INK,342)
	else:
		put(43,633,"Ответ    /    "+Orders.STATUS[s.responses[post]],18,ink,680)
	p=mid+Vector2(-W*.5,293)
	c.panel(Rect2(p,Vector2(W,88)))
	var pinned=s.pins[post]==note
	var can_pin=mine and (not old or pinned)
	var keys="E  /  N  /  Esc    Убрать"
	if can_pin: keys+=("        X    Снять с поста" if pinned else "        X    Закрепить на посту")
	put(W*.5,30,keys,18,c.CREAM,770,true)
	var control="Время идёт. Следите за поездом."
	if not old and not mine: control="Вернитесь на свой пост    /    "+STATIONS[post]
	elif not old and post>0: control="1   Принять         2   Готово         3   Невозможно"
	put(W*.5,65,control,18,c.GOLD,770,true)
	c=null

func compact(note,s):
	var post:int=note[2]
	var old=note[0]!=s.ticket
	var ink=RED if old or note[1]==10 else TEAL
	var brief=Orders.brief(note[1],post)
	p=Vector2(28,c.size.y-359)
	var sheet=Rect2(p,Vector2(307,225))
	Folio.paper(c,sheet)
	c.draw_rect(sheet.grow(-6),RULE,false,1.)
	c.draw_circle(p+Vector2(287,19),7.,FADE)
	c.draw_circle(p+Vector2(285,17),3.,Folio.SILVER)
	put(17,29,"ПРИКАЗ   № %04d"%note[0],15,FADE,261)
	put(16,56,Orders.NAMES[note[1]].to_upper(),22,ink,273)
	line(16,66,291,66)
	for i in 4:
		var row=brief.rows[i]
		var y=89+26*i
		put(16,y,row[0],15,INK,128)
		put(153,y,row[1],15,ink,139)
	line(16,182,291,182)
	put(16,207,"УСТАРЕЛ    /    Заберите новый лист" if old else "ЗАКРЕПЛЕНО    /    "+STATIONS[post],14,ink,276)

func printer_hint(g,key:String)->String:
	var s=g.loco.s
	var post=KEYS.find(key)
	if not s.ticket: return "T    Выбрать режим    /    Y    Передать из рубки"
	if g.time-s.printed_at[post]<Orders.PRINT_SEC: return "Идёт печать приказа № %04d"%s.ticket
	if s.trays[post]>0: return "E    Взять приказ № %04d"%s.trays[post]
	return "E    Напечатать ещё один экземпляр"

func overview(canvas,game,player):
	if game.exterior: return
	var g=game.g
	var s=g.loco.s
	var post:int=g.post(game.local_id)
	c=canvas
	if post>=0 and not s.pins[post].is_empty(): compact(s.pins[post],s)
	if not player.note.is_empty():
		c.badge(28,189,307,"N   Прочесть приказ № %04d"%player.note[0])
	if post<0:
		c=null
		return
	p=Vector2(c.size.x-313,145)
	var printing=s.ticket>0 and g.time-s.printed_at[post]<Orders.PRINT_SEC
	c.panel(Rect2(p,Vector2(285,146)))
	var caption="БРИГАДА    /    № %04d"%s.ticket if s.ticket else "БРИГАДА    /    ОЖИДАНИЕ"
	put(14,26,caption,16,c.GOLD)
	line(14,37,271,37)
	for i in [1,2]:
		var status=s.responses[i]
		var col=[c.MUTE,c.GOLD,GREEN,c.RED][status]
		var value=Orders.STATUS[status] if s.ticket else "—"
		put(14,36+26*i,Orders.POSTS[i],16,c.CREAM)
		put(210,36+26*i,value,16,col,137,true)
	line(14,100,271,100)
	var desc="Y    Отдать приказ" if post==0 else "Нет приказов"
	if s.ticket:
		if printing:
			desc="Печать    •    %.1f с"%(Orders.PRINT_SEC-g.time+s.printed_at[post])
		elif s.trays[post]>0: desc="Новый лист    /    E у телеграфа"
		elif post>0 and s.responses[post]==0: desc="Y    Подтвердить приём"
		else: desc=Orders.NAMES[s.order]
	put(142,128,desc,16,c.GOLD,258,true)
	c=null

