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
	header("РУБКА","КАПИТАН",258)
	var kmh:float=absf(s.speed)*3.6
	pair(61,"Ход / предел","%.1f / %d км/ч"%[kmh,s.speed_limit],ui.RED if kmh>s.speed_limit else GREEN)
	pair(85,"Через %d м"%roundi(s.limit_distance),"%d км/ч"%s.next_limit,AMBER if s.next_limit<s.speed_limit else ui.CREAM)
	pair(109,"Уклон через %d м"%Crew.Rail.LOOK,"%+.1f ‰"%s.next_grade)
	pair(133,"Тормоза","%d °C"%roundi(s.brake_temp),ui.RED if s.brake_temp>185 else ui.CREAM)
	var purge="Открыта" if s.purge else "Закрыта"
	pair(157,"P    Продувка","%s  ·  %d %%"%[purge,s.condensate],AMBER if s.condensate>=10 or s.purge else GREEN)
	rule(170)
	pair(193,"T   Выбор",Crew.ORDERS[chosen],ui.GOLD)
	pair(217,"Передано",Crew.ORDERS[s.order] if s.ticket else "—",ui.CREAM)
	if s.air<30.:
		tip(243,"Нужен воздух   /   Компрессор 01",AMBER)
	elif s.purge or s.condensate>=10:
		tip(243,"P   Закройте продувку" if s.condensate<10 else ("Идёт продувка цилиндров" if s.purge else "P   Откройте продувку"),AMBER)
	else:
		tip(243,"Y    Отдать приказ бригаде",ui.GOLD)

func boiler(s,selected:int):
	header("КОТЕЛЬНАЯ","КОЧЕГАР",354)
	pair(61,"Приказ",Crew.ORDERS[s.order] if s.ticket else "—",ui.GOLD)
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
		tip(333,"Вода    /    Держите 55–75 %",ui.CREAM)

const UNITS=["generator","compressor","pump"]
const UNIT_NAMES=["Генератор","Компрессор","Насос"]

func fault_hint(s)->String:
	if s.leak:
		if not s.bypass: return "Сначала откройте обходной клапан"
		if s.line_bar>1.: return "Дождитесь сброса до 1 бар"
		return "Ключом затяните стык    /    E  3 с"
	var i=s.tripped.find(true)
	if i<0: return ""
	if s[UNITS[i]]>0.: return UNIT_NAMES[i]+"   /   закройте до 0 %"
	if s.unit_temp[i]>80.: return UNIT_NAMES[i]+"   /   ждите 80 °C"
	return UNIT_NAMES[i]+"   /   ключ + E  4,5 с"

func machinery(s):
	header("МАШИННОЕ","ВАГОН 01",358)
	pair(57,"Котёл","%.1f бар  ·  %.1f кг/мин"%[s.pressure,s.aux_demand],AMBER if s.pressure<8 else ui.CREAM)
	pair(80,"Тяга / машины","%.1f / %.1f бар"%[s.main_bar,s.aux_bar])
	pair(103,"Приоритет тяги","%d %%"%s.divider)
	rule(113)
	for i in 3:
		var value="ОТКЛ" if s.tripped[i] else "%d %%"%s[UNITS[i]]
		pair(133+23*i,UNIT_NAMES[i],"%s   /   %d °C"%[value,roundi(s.unit_temp[i])],ui.RED if s.tripped[i] else (AMBER if s.unit_temp[i]>=95. else ui.CREAM))
	pair(202,"Сеть / воздух","%d %%   /   %d %%"%[s.voltage,s.air],AMBER if minf(s.voltage,s.air)<45 else GREEN)
	rule(215)
	pair(236,"Смазка","%d %%"%s.oil,AMBER if s.oil<24 else ui.CREAM)
	pair(259,"Буксы","%d °C"%roundi(s.bearing_temp),ui.RED if s.bearing_temp>=85 else GREEN)
	pair(282,"Контур","Резервный" if s.bypass else "Основной")
	pair(305,"Паропровод","Утечка  %.1f бар"%s.line_bar if s.leak else "Исправен",ui.RED if s.leak else GREEN)
	if s.leak or s.tripped.has(true):
		tip(340,fault_hint(s),AMBER)
	elif s.unit_temp.max()>=95.:
		tip(340,"Прикройте горячий вентиль",AMBER)
	elif s.cold:
		tip(340,"Дождитесь давления 8 бар",AMBER)
	else:
		if s.ticket>0:
			tip(340,"Сверьте вентили с приказом № %04d"%s.ticket,ui.GOLD)
		elif minf(s.pump,minf(s.compressor,s.generator))<60:
			tip(340,"Откройте вентили на 60–80 %",ui.GOLD)
		else:
			tip(340,"Заполняется воздушный резервуар" if s.air<30 else "В рубку по лестнице у бункера",AMBER if s.air<30 else GREEN)


const CONTROLS = ["divider","generator","compressor","pump","lubricator","bypass","repair"]

# Keep the correction and consequence on screen while the player adjusts a valve.
func mechanism(canvas, game, player, key:String):
	var g=game.g
	var s=g.loco.s
	var caption=String(Crew.LABELS[key])
	var action="Зажмите E и двигайте мышью вверх или вниз. Shift для точности."
	var impact=""
	var role=""
	var reading=""
	var alert=false
	match key:
		"divider":
			reading="Тяга %.1f   /   машины %.1f бар"%[s.main_bar,s.aux_bar]
			role="Распределяет пар между цилиндрами и оборудованием вагона."
			impact="0 % — приоритет машин, 50 % — баланс, 100 % — приоритет тяги."
			action="Зажмите E. Ведите мышь вверх для тяги, вниз для машин."
		"generator":
			reading="Напряжение  %d %%"%s.voltage
			role="Подаёт пар на турбину. Генератор питает свет и прожектор."
			impact="При низком напряжении свет тускнеет. Избыток пара тратится впустую."
			alert=s.voltage<35.
		"compressor":
			reading="Воздух  %d %%"%s.air
			role="Заполняет воздушный резервуар для зарядки тормозной магистрали."
			impact="При нехватке воздуха тормоза отпускаются медленно."
			alert=s.air<30.
		"pump":
			reading="Подача  %.1f л/мин"%s.flow
			role="Обеспечивает подачу воды из тендера через инжектор в котельной."
			impact="При низком уровне воды тяга блокируется. Проверьте и сам инжектор."
			alert=s.pump<10. or s.water<40.
		"lubricator":
			reading="Масло  %d %%    /    Буксы  %d °C"%[s.oil,roundi(s.bearing_temp)]
			role="Пополняет запас смазки для букс колёсных пар."
			impact="Без смазки буксы греются, сопротивление движению растёт."
			action="Удерживайте E 3 с. Перегретые буксы обслужите у правой лестницы."
			alert=s.oil<24. or s.bearing_temp>=85.
		"bypass":
			reading="Резервный контур" if s.bypass else "Основной контур"
			role="Направляет пар в обход повреждённого участка для ремонта."
			impact="На резервном контуре падают тяга и подача пара к механизмам."
			action="E   Вернуть основной контур" if s.bypass else "E   Открыть обходной клапан"
			if s.bypass and s.leak: action="Оставьте клапан открытым до завершения ремонта."
			alert=s.leak and not s.bypass
		"repair":
			reading="Утечка   %.1f бар"%s.line_bar if s.leak else ("Отключение" if s.tripped.has(true) else "Исправно")
			role="Стенд для ремонта агрегатов. Утечку ищите на самой трубе."
			impact="Для агрегата нужен ключ, вентиль на 0 % и температура до 80 °C."
			alert=s.leak or s.tripped.has(true)
			action=fault_hint(s) if alert else ("Верните основной контур у обходного клапана." if s.bypass else "Ремонт не требуется.")
	if key in Crew.ANALOG:
		caption+="    %.1f %%"%s[key]
	if key in UNITS:
		var channel=UNITS.find(key)
		var temp=s.unit_temp[channel]
		reading+="    /    %d °C"%roundi(temp)
		if s.tripped[channel]:
			alert=true
			impact="Защита отключила агрегат. Закройте вентиль до 0 % и ждите 80 °C."
			action="Возьмите ключ и удерживайте E на стенде ремонта 4,5 с."
		elif temp>=95.:
			alert=true
			action="Снизьте подачу пара. При 115 °C защита отключит агрегат."
		elif not s.pins[2].is_empty() and s.pins[2][0]==s.ticket:
			var target=Crew.Orders.brief(s.order,2).rows[channel][1]
			action="Зажмите E и двигайте мышью ↕. По приказу № %04d    /    %s"%[s.ticket,target]
		elif s.cold and not s.ticket:
			action="Дождитесь 8 бар. Зажмите E и откройте вентиль на 60–80 %."
	if not g.reachable(game.local_id,key): action="Подойдите ближе к механизму."
	if g.locks.has(key) and g.locks[key]!=game.local_id: action="Механизм занят другим игроком."
	var r=Rect2(canvas.size.x*.5-338,canvas.size.y-237,676,145)
	var origin=r.position
	canvas.panel(r)
	var accent={"divider":"73c7ba","generator":"d2ac61","compressor":"69aadd","pump":"75be92","lubricator":"f2954b","bypass":"d56450","repair":"dfc7a6"}[key]
	canvas.draw_rect(Rect2(origin,Vector2(6,r.size.y)),Color(accent))
	canvas.text_at(origin+Vector2(20,29),caption,21,canvas.GOLD)
	var w=canvas.font.get_string_size(reading,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x
	canvas.text_at(origin+Vector2(655-w,28),reading,18,canvas.RED if alert else GREEN)
	canvas.draw_line(origin+Vector2(20,43),origin+Vector2(655,43),LINE)
	canvas.text_at(origin+Vector2(20,68),role,17,canvas.CREAM)
	canvas.text_at(origin+Vector2(20,92),impact,16,canvas.MUTE)
	canvas.text_at(origin+Vector2(20,126),action,17,canvas.GOLD)
	if player.progress>0:
		canvas.draw_rect(Rect2(origin+Vector2(0,141),Vector2(r.size.x*player.progress,4)),canvas.GOLD)
