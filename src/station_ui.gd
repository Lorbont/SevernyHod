extends RefCounted

# A single watch card, visible only while standing at the respective post.
const Crew = preload("res://src/crew.gd")
const GREEN = Color("acddc7")
const AMBER = Color("f6c67b")
const LINE = Color("99897391")
const W = 285
var ui
var base:Vector2

func render(canvas,game,player):
	var pos:Vector3=player.pos
	if game.exterior or absf(pos.x)>2.1: return
	ui=canvas
	var s=game.g.loco.s
	if game.g.at_post(game.local_id,"telegraph"):
		bridge(s,game.order_index)
	elif game.g.at_post(game.local_id,"answer"):
		boiler(s,game.fire_zone)
	elif pos.y<.02 and pos.z>=Crew.CAR_START and pos.z<Crew.CAR_START+Crew.CAR_LEN:
		machinery(s)
	ui=null

func header(title:String,tag:String,height:float):
	base=Vector2(ui.size.x-W-28,ui.size.y-height-88)
	ui.panel(Rect2(base,Vector2(W,height)))
	ui.draw_rect(Rect2(base,Vector2(4,36)),ui.GOLD)
	ui.text_at(base+Vector2(15,24),title,17,ui.GOLD)
	right(24,tag,ui.MUTE,14)
	rule(36)

func rule(y:int):
	ui.draw_line(base+Vector2(13,y),base+Vector2(W-13,y),LINE)

func right(y:int,value:String,color:Color,sz:=16):
	var width=ui.font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,sz).x
	ui.text_at(base+Vector2(W-width-14,y),value,sz,color)

func pair(y:int,key:String,value:String,tint=Color.WHITE):
	ui.text_at(base+Vector2(14,y),key,15,ui.MUTE)
	right(y,value,ui.CREAM if tint==Color.WHITE else tint)

func tip(y:int,value:String,tint:Color):
	var sz:=15
	while sz>13 and ui.font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,sz).x>W-18:
		sz-=1
	ui.text_at(base+Vector2(W*.5,y),value,sz,tint,true)

func bridge(s,chosen:int):
	header("РУБКА","МАШИНИСТ",258)
	var kmh:float=absf(s.speed)*3.6
	pair(61,"Ход / предел","%.1f / %d км/ч"%[kmh,s.speed_limit],ui.RED if kmh>s.speed_limit else GREEN)
	pair(85,"Через %d м"%roundi(s.limit_distance),"%d км/ч"%s.next_limit,AMBER if s.next_limit<s.speed_limit else ui.CREAM)
	pair(109,"Уклон через %d м"%Crew.Rail.LOOK,"%+.1f ‰"%s.next_grade)
	pair(133,"Тормоза","%d °C"%roundi(s.brake_temp),ui.RED if s.brake_temp>185 else ui.CREAM)
	var purge="Открыта" if s.purge else "Закрыта"
	pair(157,"P    Продувка","%s  ·  %d %%"%[purge,s.condensate],AMBER if s.condensate>=10 or s.purge else GREEN)
	rule(170)
	pair(193,"T  Выбор   /   Y  Дать",Crew.ORDERS[chosen],ui.GOLD)
	pair(217,"Передано",Crew.ORDERS[s.order],GREEN if s.ack else AMBER)
	if s.air<30.:
		tip(243,"Нужен воздух   /   Компрессор 01",AMBER)
	elif s.purge or s.condensate>=10:
		tip(243,"P   Закройте продувку" if s.condensate<10 else ("Идёт продувка цилиндров" if s.purge else "P   Откройте продувку"),AMBER)
	else:
		tip(243,"Кочегар подтвердил" if s.ack else "Ожидаем ответа кочегара",GREEN if s.ack else AMBER)

func boiler(s,selected:int):
	header("КОТЕЛЬНАЯ","КОЧЕГАР",354)
	pair(61,"Приказ",Crew.ORDERS[s.order]+"  ·  "+("принят" if s.ack else "Y"),GREEN if s.ack else AMBER)
	pair(84,"Давление / вода","%.1f бар  ·  %d %%"%[s.pressure,s.water],AMBER if s.pressure<8 or s.water<55 or s.water>75 else ui.CREAM)
	pair(107,"Пар + / −","%.1f / %.1f кг/мин"%[s.production,s.demand],GREEN if s.steam_balance>=0 else AMBER)
	pair(130,"Топка / зола","%.0f кг  ·  %d %%"%[s.fire,s.ash],AMBER if s.ash>=55 else ui.CREAM)
	rule(143)
	pair(166,"1–6    Секции","0    Равномерно" if selected<0 else "Выбрана  %d"%(selected+1),ui.GOLD)
	for i in 6:
		var corner=base+Vector2(14+87*(i%3),177+54*floori(i/3.))
		var rect=Rect2(corner,Vector2(82,49))
		var heat=clampf(float(s.heat[i])/900.,0.,1.)
		ui.draw_rect(rect,Color("3b3734").lerp(Color("ac4025"),heat))
		ui.draw_rect(rect,AMBER if i==selected else LINE,false,2. if i==selected else 1.)
		ui.text_at(corner+Vector2(7,19),str(i+1),14,ui.GOLD)
		ui.text_at(corner+Vector2(48,20),"%d°"%roundi(s.heat[i]),16,ui.CREAM,true)
		ui.text_at(corner+Vector2(41,40),"%.1f кг"%s.bed[i],14,ui.CREAM,true)
		ui.draw_rect(Rect2(corner+Vector2(2,45),Vector2(78.*clampf(s.bed[i]/50.,0.,1.),3)),AMBER)
	if not s.lit and s.fire>=1.:
		tip(307,"Поддув 80 %    /    Закройте дверцу",AMBER)
		tip(333,"R    Разжечь топку",ui.GOLD)
	elif s.fire<1.:
		tip(307,"Наберите уголь в ведро у бункера",AMBER)
		tip(333,"Откройте дверцу и зажмите E",ui.GOLD)
	elif s.cold:
		tip(307,"Прогрев до 8 бар",AMBER)
		tip(333,"Затем 3 вентиля внизу вагона 01",ui.GOLD)
	elif s.door>.9:
		tip(307,"F    Лопата   /   E    Ведро",ui.CREAM)
		tip(333,"0    Распределить по всей топке",ui.GOLD)
	else:
		if minf(s.pump,minf(s.compressor,s.generator))<.5:
			tip(307,"Вагон 01    ·    Откройте вентили",AMBER)
		else:
			tip(307,"Уменьшите поддув" if s.relief else "E    Очистка у зольника",ui.GOLD)
		tip(333,"Y    Подтвердить приказ" if not s.ack else "Вода    /    Держите 55–75 %",AMBER if not s.ack else ui.CREAM)

func machinery(s):
	header("МАШИННОЕ","ВАГОН 01",340)
	pair(61,"Пар","%.1f бар  ·  %.1f кг/мин"%[s.pressure,s.aux_demand],AMBER if s.pressure<8 else ui.CREAM)
	rule(75)
	pair(99,"Генератор","%d %%"%s.generator)
	pair(122,"Напряжение","%d %%"%s.voltage,AMBER if s.voltage<45 else GREEN)
	pair(145,"Компрессор","%d %%"%s.compressor)
	pair(168,"Запас воздуха","%d %%"%s.air,AMBER if s.air<45 else GREEN)
	pair(191,"Насосы","%d %%"%s.pump)
	rule(206)
	pair(229,"Смазка","%d %%"%s.oil,AMBER if s.oil<24 else ui.CREAM)
	pair(252,"Буксы","%d °C"%roundi(s.bearing_temp),ui.RED if s.bearing_temp>=85 else GREEN)
	pair(275,"Контур","Резервный" if s.bypass else "Основной")
	pair(298,"Паропровод","Утечка" if s.leak else "Исправен",ui.RED if s.leak else GREEN)
	if s.leak:
		tip(325,"E   Удерживайте у места утечки" if s.bypass else "Откройте резервный контур",AMBER)
	elif s.cold:
		tip(325,"Дождитесь давления 8 бар",AMBER)
	else:
		if minf(s.pump,minf(s.compressor,s.generator))<60:
			tip(325,"Откройте вентили на 60–80 %",ui.GOLD)
		else:
			tip(325,"Заполняется воздушный резервуар" if s.air<30 else "В рубку по лестнице у бункера",AMBER if s.air<30 else GREEN)

