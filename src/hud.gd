extends Control
const Folio=preload("res://src/folio.gd")
const Crew = preload("res://src/crew.gd")
const CREAM = Color("f9f0e2")
const GOLD = Color("e0c8a9")
const MUTE = Color("d9cdbf")
const PANEL = Color("332b27ee")
const RED = Color("ff8568")
var game
var line: LineEdit
var popup: PanelContainer
var options_panel:VBoxContainer
var menu_panel:VBoxContainer
const Options=preload("res://src/options.gd")
var server: Button
var save_button: Button
var join: Button
var msg: Label
var status: Label
var note := ""
var expiry := 0.0
var font: Font


func build(root):
	game = root
	font = Folio.font()
	theme=Theme.new()
	theme.default_font=font
	theme.default_font_size=17
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	popup = PanelContainer.new()
	add_child(popup)
	popup.set_anchors_preset(Control.PRESET_CENTER)
	var style = StyleBoxFlat.new()
	style.bg_color = PANEL
	style.border_color = GOLD
	style.border_width_top = 3
	style.set_content_margin_all(30)
	popup.add_theme_stylebox_override("panel", style)
	var v = VBoxContainer.new()
	v.add_theme_constant_override("separation", 15)
	popup.add_child(v)
	menu_panel=v
	var label = Label.new()
	label.text = "СЕВЕРНЫЙ ХОД    /    v" + str(ProjectSettings.get_setting("application/config/version"))
	label.add_theme_font_size_override("font_size", 24)
	label.add_theme_color_override("font_color", GOLD)
	v.add_child(label)
	status = Label.new()
	v.add_child(status)
	server = button(
		v,
		"Открыть поезд для друзей",
		func():
			game.host()
			show_menu(true)
	)
	line = LineEdit.new()
	line.text = game.address
	line.placeholder_text = "IP компьютера машиниста"
	v.add_child(line)
	join = button(v, "Подключиться по IP", connect_host)
	line.text_submitted.connect(func(_value): connect_host())
	msg = Label.new()
	msg.text = "Локальная сеть   /   UDP 24704"
	msg.add_theme_color_override("font_color", MUTE)
	v.add_child(msg)
	save_button=button(v,"Сохранить поездку    F5",func(): game.save_world())
	button(v,"Звук и графика",func(): settings_page(true))
	build_options()
	button(v, "Вернуться в игру    Esc", func(): game.set_menu(false))
	button(v, "В главное меню", func(): game.return_to_title())
	button(v, "Выйти из игры", func(): game.shutdown())
	for type in ["Button","LineEdit"]:
		for state in ["normal","pressed","hover","focus"]:
			var skin=StyleBoxFlat.new()
			skin.bg_color=Color("76604e") if state in ["hover","pressed"] else Color("4a3e34")
			skin.border_color=Folio.SILVER
			skin.border_width_bottom=1
			skin.set_content_margin_all(7)
			theme.set_stylebox(state,type,skin)
		theme.set_color("font_color",type,CREAM)
	popup.hide()


func connect_host():
	game.join_game(line.text)
	game.set_menu(false)


func button(parent, title, callback):
	var btn = Button.new()
	btn.text = title
	btn.custom_minimum_size = Vector2(385, 42)
	btn.pressed.connect(callback)
	parent.add_child(btn)
	return btn


func settings_page(open:bool):
	if options_panel.visible and not open: game.prefs.save("user://preferences.cfg")
	menu_panel.visible=not open
	options_panel.visible=open
	popup.reset_size()
	popup.position=(size-popup.size)*.5

func update_video_buttons():
	var eco=Options.eco(game.prefs)
	options_panel.get_node("Profile").text="Intel UHD 620    ·    "+("Вкл" if eco else "Выкл")
	var scale_button=options_panel.get_node("Scale")
	scale_button.visible=eco
	scale_button.text="Масштаб 3D    ·    %d %%    /    до 720p"%Options.scale_percent(game.prefs)
	popup.reset_size()

func build_options():
	options_panel=VBoxContainer.new()
	options_panel.custom_minimum_size.x=398
	options_panel.add_theme_constant_override("separation",14)
	popup.add_child(options_panel)
	for key in Options.LABELS:
		add_setting(key)
	button(options_panel,"",func():
		game.prefs.set_value("game","uhd620",not Options.eco(game.prefs))
		game.apply_options()
		update_video_buttons()
	).name="Profile"
	button(options_panel,"",func():
		Options.cycle_scale(game.prefs)
		game.apply_options()
		update_video_buttons()
	).name="Scale"
	update_video_buttons()
	button(options_panel,"Назад",func(): settings_page(false))
	options_panel.hide()

func add_setting(key:String):
	var caption=Label.new()
	caption.add_theme_color_override("font_color",GOLD)
	options_panel.add_child(caption)
	var slider=HSlider.new()
	slider.name=key
	slider.max_value=3 if key=="distance" else 100
	slider.step=1
	slider.value=roundf(Options.get_amount(game.prefs,key)*slider.max_value)
	caption.text=Options.LABELS[key]+"    ·    "+Options.display(key,slider.ratio)
	slider.custom_minimum_size.y=26
	options_panel.add_child(slider)
	slider.value_changed.connect(func(value):
		var amount=value/(3. if key=="distance" else 100.)
		caption.text=Options.LABELS[key]+"    ·    "+Options.display(key,amount)
		game.prefs.set_value("game",key,amount)
		game.apply_options()
	)

func show_menu(value):
	settings_page(false)
	popup.visible = value
	if value:
		status.text = game.network_status + "    /    Игроков  " + str(game.g.players.size())
		if not game.online and game.authority:
			status.text="Пауза    /    Одиночная поездка"
		elif game.online:
			status.text+="    /    Игра продолжается"
		server.visible = game.authority and not game.online
		save_button.visible = game.authority and game.journal!=null and game.journal.enabled
		if game.authority and game.journal and not game.journal.enabled:
			msg.text=game.journal.status
		join.visible = not game.online
		line.visible = not game.online
		if game.authority and game.online:
			var ips := PackedStringArray()
			for ip in IP.get_local_addresses():
				if ip.begins_with("192.168.") or ip.begins_with("10.") or ip.begins_with("172."):
					ips.append(ip)
			msg.text = "Адрес сервера   " + ", ".join(ips) + "    /    UDP 24704"
		popup.reset_size()
		popup.position = (size - popup.size) * 0.5
	queue_redraw()


func notice(txt):
	note = txt
	expiry = Time.get_ticks_msec() * 0.001 + 3.0
	if popup and popup.visible:
		msg.text = txt
	queue_redraw()


func text_at(pt, txt, sz = 17, col = CREAM, center = false):
	var width = font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
	var pos: Vector2 = pt - Vector2(width / 2.0 if center else 0, 0)
	draw_string(font, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col)


func panel(rect: Rect2):
	draw_rect(rect, PANEL)
	draw_rect(rect, Color("d8c8aeaa"), false, 1)


func badge(x, y, w, txt):
	panel(Rect2(x, y, w, 31))
	text_at(Vector2(x + w / 2, y + 22), txt, 15, CREAM, true)


const Chart = preload("res://src/rail_chart.gd")
var chart_view = Chart.new()
var station_ui = preload("res://src/station_ui.gd").new()
const Dispatch = preload("res://src/dispatch_ui.gd")
var dispatch = Dispatch.new()

func _draw():
	if not game:
		return
	var g = game.g
	var s = g.loco.s
	var mid := size * 0.5
	if game.menu:
		draw_rect(Rect2(Vector2.ZERO, size), Color("2a211aa2"))
		popup.position = (size - popup.size) * 0.5
		return
	var local=g.players.get(game.local_id)
	if local and local.reading and not local.note.is_empty():
		dispatch.read_order(self,game,local)
		if expiry>Time.get_ticks_msec()*.001:
			badge(mid.x-260,mid.y-435,520,note)
		return
	if game.chart:
		chart_view.render(self,g,mid)
		if expiry > Time.get_ticks_msec() * 0.001:
			badge(mid.x-260,mid.y+301,520,note)
		return
	if game.help:
		guide(mid)
		return
	panel(Rect2(28, 26, 307, 76))
	draw_rect(Rect2(28, 26, 4, 76), GOLD)
	Folio.leaf(self,Vector2(300,93),.28,GOLD)
	var p := Vector2(73, 64)
	draw_arc(p, 24, 0, TAU, 36, GOLD, 2, true)
	for j in 6:
		var v := Vector2.from_angle(PI * j / 6.0)
		draw_line(p - 18 * v, p + 18 * v, GOLD, 1.4, true)
	draw_circle(p, 6, GOLD)
	draw_line(p + Vector2(-30, 20), p + Vector2(29, 20), GOLD, 3, true)
	text_at(Vector2(111, 58), "СЕВЕРНЫЙ ХОД", 22)
	text_at(Vector2(112, 84), "ПАРОВОЗ 04   •   %.2f КМ" % (s.position / 1000.), 14, GOLD)
	var rail = {"dry": "Сухо", "wet": "Мокро", "snow": "Снег", "dirty": "Грязь"}[s.rail]
	panel(Rect2(size.x - 276, 26, 248, 104))
	draw_circle(Vector2(size.x - 251, 50), 4, Color("8dd9a3") if game.connected else RED)
	text_at(Vector2(size.x - 236, 56), game.network_status + "   ·   " + str(g.players.size()), 16)
	text_at(
		Vector2(size.x - 254, 83),
		"%s    /    %+.1f ‰    /    %d т" % [rail, s.grade, s.mass / 1000],
		15,
		MUTE
	)
	if not game.exterior:
		draw_circle(mid, 4, Color("101a20b3"))
		draw_circle(mid, 2.4, CREAM)
		if game.focus != "":
			draw_arc(mid, 10, 0, TAU, 28, GOLD, 1.7, true)
	var y := 42.0
	for k in s.alerts.slice(0, 5):
		panel(Rect2(mid.x - 206, y - 19, 412, 32))
		text_at(Vector2(mid.x, y + 3), k, 16, RED, true)
		y += 35
	if expiry > Time.get_ticks_msec() * 0.001:
		panel(Rect2(mid.x - 259, y - 18, 518, 35))
		text_at(Vector2(mid.x, y + 6), note, 17, GOLD, true)
	if g.players.has(game.local_id):
		var player = g.players[game.local_id]
		station_ui.render(self,game,player)
		dispatch.overview(self,game,player)
		var climate=g.terrain.climate
		var zone=climate.at(g,player.pos)
		text_at(Vector2(size.x-254,111),"%s   ·   %+d °C"%[climate.NAMES[climate.biome(zone)],roundi(6.+zone.x*38.)],16,CREAM)
		if game.exterior or g.at_post(game.local_id,"telegraph"):
			badge(28,110,307,track_status(g))
		if player.stamina<100.:
			badge(28,149,307,"Выносливость   %d %%"%player.stamina)
		if g.bucket.owner == game.local_id:
			badge(28,size.y-112,288,"Ведро   %.1f кг      G   Поставить"%g.bucket.kg)
		if not game.exterior:
			quick_slots(player,mid)
		if game.focus == "rail_plan":
			badge(mid.x-195,size.y-130,390,"E    Развернуть путевую схему")
		elif game.focus != "":
			hint(player,g,mid)
		elif not game.exterior:
			var label=deck_hint(g,player.pos)
			if player.loose>=0: label="Ключ   ·   1–3   Назначить в слот    /    Q   Бросить"
			elif player.equipped>=0: label="Ключ   ·   %d   Убрать    /    Q   Бросить"%(player.equipped+1)
			badge(mid.x-255,size.y-130,510,label)
		else:
			badge(mid.x-155,size.y-67,310,"%.1f км/ч   ·   %+.1f ‰"%[absf(s.speed)*3.6,s.grade])
	badge(28,size.y-67,140,"F1    Памятка")
	badge(177,size.y-67,139,"F2    Меню")
	badge(size.x-365,size.y-67,141,"M    Схема")
	badge(size.x-215,size.y-67,187,"V  /  C    Камеры")


func track_status(g) -> String:
	var train:float=g.loco.s.position+35.
	var line:int=g.Rail.active_line(g)
	if line>=0:
		return "Боковая линия   ·   назад %d м"%roundi(train-line)
	var spur=floori(train/1800.)*1800+370
	if g.Rail.choice(g,spur) and train>=spur and train<=spur+220:
		return "Тупик   ·   Дайте задний ход" if train>=spur+219 else "До упора   ·   %d м"%roundi(spur+220.-train)
	var point=g.Rail.next_switch(g)
	var way="Главный путь"
	if g.Rail.choice(g,point):
		way="Тупик" if posmod(int(point),1800)==370 else "Боковая линия"
	return "J    %s    ·    %d м"%[way,maxi(0,roundi(point-train))]


func deck_hint(g,pos:Vector3) -> String:
	if g.Ark.ladder(pos,g.loco.s.cars.size())>0:
		return "L   Подняться на крышу" if pos.y<5. else "L   Спуститься в вагон"
	if pos.y>5.99:
		return "Крыша    ·    Спуск у торца вагона или по лестнице рубки"
	if absf(pos.x)>2.1:
		return "Наружная лестница    ·    В рубку через боковую дверь"
	if pos.z>=Crew.CAR_START:
		var i=clampi(floori((pos.z-Crew.CAR_START)/Crew.CAR_LEN),0,2)
		if pos.y>3.2:
			if Chart.at_table(pos):
				return "Штурманская    ·    E   Карта на столе"
			return ["01   Штурманская","02   Спальные места","03   Столовая"][i]+"    ·    L у лестницы"
		return ["01   Машинное отделение","02   Пассажирский салон","03   Смотровой вагон"][i]+"    ·    Нижняя палуба"
	if pos.y>3.2:
		if g.at_post(game.local_id,"telegraph"):
			return "Рубка    ·    B   Прожектор    /    J   Стрелка"
		return "Верхняя палуба    ·    По боковым лестницам на крышу"
	if g.at_post(game.local_id,"ignite") and not g.loco.s.lit:
		return "Зажмите E на рычаге поддува и ведите мышь вверх до 80 %"
	return "Котельная    ·    Выход в рубку по лестницам у бункера"


func quick_slots(player,mid):
	for i in 3:
		var active=player.equipped==i
		var loaded=player.slots[i]>=0
		var col=Color("f7d99a") if active else GOLD
		var pt=Vector2(mid.x-110+i*76,size.y-79)
		var r=Rect2(pt,Vector2(68,58))
		panel(r)
		if active or (player.loose>=0 and not loaded):
			draw_rect(r,col if active else Color("ad946c"),false,2.)
		if active: draw_rect(Rect2(pt+Vector2(0,55),Vector2(68,3)),col)
		text_at(pt+Vector2(6,19),str(i+1),15,col)
		if loaded:
			var a=pt+Vector2(24,43)
			var b=pt+Vector2(48,18)
			draw_line(a,b,CREAM,6,true)
			draw_line(a.lerp(b,.12),a.lerp(b,.56),Color("93593e"),4,true)
			draw_arc(b,7.5,-.05,4.52,20,CREAM,4.5,true)
			draw_arc(a,4.,0,TAU,16,CREAM,2.,true)
			draw_circle(a,2.5,Color("3b3028"))
		else:
			draw_line(pt+Vector2(28,31),pt+Vector2(40,31),MUTE,1.)

func hint(player, g, mid):
	var k: String = game.focus
	if k in station_ui.CONTROLS:
		station_ui.mechanism(self,game,player,k)
		return
	if k=="pressure" and player.pos.y>3.:
		return
	var key: String = "emergency" if k.begins_with("emergency") else k
	var s = g.loco.s
	var title: String = Crew.LABELS.get(key, key)
	var sub := ""
	var value := ""
	if k.begins_with("wrench"):
		title="Разводной ключ"
		sub="Q    Поднять в руку     /     1–3    Назначить в слот" if Crew.Kit.held(player)<0 else "Q    Бросить ключ из руки"
	elif k=="joint":
		value="%.1f бар"%s.line_bar
		sub=Crew.Pipes.blocked(s,Crew.Pipes.PIPE)
		if sub=="": sub="Зажмите E или ЛКМ на 3 с, чтобы затянуть гайку" if Crew.Kit.held(player)>=0 else "Возьмите разводной ключ в руку"
	elif k in Dispatch.KEYS:
		sub=dispatch.printer_hint(g,k)
		if not g.reachable(game.local_id,k):
			sub="Подойдите к телеграфу"
	elif k in Crew.ANALOG:
		value = "%.1f %%" % s[k]
		if k == "reverser":
			value += "    /    отсечка %.1f %%" % s.cutoff
		if k == "injector":
			value += "    /    %.1f л/мин" % s.flow
		sub = "Удерживайте E или ЛКМ   ·   Мышь ↕   ·   Shift для точности"
		if s.ticket and k in ["damper","reverser","regulator","brake"]:
			sub="Зажмите E и двигайте мышью ↕. Учитывайте приказ № %04d."%s.ticket
		elif k=="damper" and not s.lit:
			sub = "Зажмите E, поднимите до 80 %    ·    R   Розжиг при закрытой дверце"
		elif k=="reverser" and s.reverser==0 and s.speed==0:
			sub = "Зажмите E, ведите мышь вверх до +70 %    ·    Откройте тягу слева"
	elif k in Crew.READ_ONLY:
		var v: float = absf(s.speed) * 3.6 if k == "speed" else (s.fire if k == "fuel" else s[k])
		value = (
			"%.2f " % v
			+ (
				{
					"water": "%",
					"pressure": "бар",
					"pipe": "бар",
					"speed": "км/ч",
					"temperature": "°C",
					"tank": "л"
				}
				. get(k, "кг")
			)
		)
		sub = (
			{
				"water": "Рабочий уровень    55 – 75 %",
				"pressure": "Номинал    12 бар     /     Клапан    16 бар",
				"speed": "Тяга  %.1f кН    /    Тормоза  %.1f кН" % [s.traction / 1000, s.brake_n / 1000],
				"fuel": "Горение  %.1f кг/мин    /    Пар  %.1f кг/мин" % [s.burn, s.production],
				"pipe": "Готовность    5 бар"
			}
			. get(k, "Показание прибора")
		)
	else:
		sub = (
			{
				"headlight": "E или B    Выключить свет" if s.get("headlight",true) else "E или B    Включить свет",
				"door": "E    Закрыть" if s.opening else "E    Открыть",
				"fire": "1–6   Зона   /   0   Вся топка   ·   F   Лопата 0,8 с   /   E   Ведро 2,5 с",
				"ignite": "Огонь уже горит" if s.lit else "E или R    Розжиг    ·    Закройте дверцу, поддув от 25 %",
				"ashpan": "Закройте дверцу и удерживайте E 3 с для очистки от золы",
				"purge": "E или P   Закрыть продувку" if s.purge else "E или P   Открыть продувку перед стартом",
				"bearing": "Удерживайте E 4 с для охлаждения букс",
				"bucket": "E    Взять ведро",
				"hopper": "Удерживайте E    Наполнить ведро  ·  2 с",
				"sander": "Удерживайте E    Подать песок",
				"whistle": "1    Короткий     /     2    Длинный     /     3    Два коротких",
				"emergency":
				(
					"Удерживайте E    Сброс после остановки"
					if s.emergency
					else "Удерживайте E    Экстренная остановка  ·  0,4 с"
				)
			}
			. get(key, "")
		)
	if not g.reachable(game.local_id, k) and not g.at_post(game.local_id,k) and k not in Crew.READ_ONLY:
		sub = "Подойдите ближе"
	if g.locks.has(k) and g.locks[k] != game.local_id:
		sub = "Механизм занят другим игроком"
	var rect := Rect2(mid.x - 303, size.y - 172, 606, 80)
	panel(rect)
	text_at(Vector2(mid.x, rect.position.y + 30), title + "    " + value, 22, GOLD, true)
	text_at(Vector2(mid.x, rect.position.y + 60), sub, 16, CREAM, true)
	if player.progress > 0:
		draw_rect(Rect2(rect.position.x, rect.end.y - 4, rect.size.x * player.progress, 4), GOLD)


func guide(mid: Vector2):
	draw_rect(Rect2(Vector2.ZERO, size), Color("221e1aad"))
	var p := mid - Vector2(570,404)
	panel(Rect2(p, Vector2(1140,808)))
	draw_rect(Rect2(p,Vector2(1140,4)),GOLD)
	Folio.leaf(self,p+Vector2(493,61),.81,GOLD)
	text_at(p+Vector2(36,58),"ПАМЯТКА БРИГАДЫ    /    04",26,GOLD)
	text_at(p+Vector2(712,55),"F1    Закрыть    /    F2    Меню    /    F5    Сохранить",16,MUTE)
	draw_line(p+Vector2(568,88),p+Vector2(568,770),Color("897868"),1)
	guide_column(p+Vector2(36,108),[
		["","ХОЛОДНЫЙ ПУСК"],
		["E или ЛКМ","Зажмите на рычаге и ведите мышь вверх или вниз."],
		["Котельная","Закройте дверцу. Поддув 80 %. R для розжига."],
		["Пар","При 8 бар идите в вагон 01 по нижней палубе."],
		["Машинное","Откройте все три вентиля на 60–80 %. Наберите воздух."],
		["Рубка","Поднимитесь по боковой лестнице у бункера."],
		["P","Продуйте цилиндры около 6 с. Когда останется"],
		["","меньше 10 % конденсата, снова нажмите P."],
		["Старт","Реверс +70 %. Отпустите тормоз. Плавно дайте тягу."],
		["","ТОПКА   /   ВОДА"],
		["Ведро","У бункера зажмите E с ведром. G ставит ведро."],
		["1–6   /   0","С ведром выберите зону или всю топку."],
		["F   /   E","Зажмите F на 0,8 с для лопаты, E на 2,5 с для ведра."],
		["Зольник","Закройте дверцу и удерживайте E на зольнике 3 с."],
		["Инжектор","Синим маховиком держите уровень воды 55–75 %."],
		["","МАШИННЫЙ ТЕЛЕГРАФ"],
		["T  /  Shift+T","Капитан выбирает режим. Y отправляет приказ."],
		["E","У телеграфа возьмите лист или напечатайте копию."],
		["N   /   Esc","N достаёт копию из кармана. Esc убирает лист."],
		["X","Закрепите приказ на своём посту или снимите его."],
		["Y","Кочегар и механик подтверждают приём на посту."],
		["1   /   2   /   3","С листом в руках выберите ответ на своём посту."],
	])
	guide_column(p+Vector2(598,108),[
		["","УПРАВЛЕНИЕ ПОЕЗДОМ"],
		["M   /   J","Посмотрите схему и выберите путь до стрелки."],
		["Тормоза","Закройте тягу. Синий рычаг тормозит весь состав."],
		["Задний ход","На стоянке без тяги переведите реверс через ноль."],
		["Песок","При буксовании снизьте тягу и подайте песок."],
		["Авария","Красные ручки. Сброс после полной остановки."],
		["1   /   2   /   3","У кольца свистка подайте выбранный сигнал."],
		["B","Включите или погасите прожектор из рубки."],
		["","ОБСЛУЖИВАНИЕ   /   ОБХОД"],
		["Q","Поднять ключ с пола или бросить из руки."],
		["1–3","Назначить ключ в слот, убрать или достать."],
		["Ключи","Котельная, вагон 01 у входа и вагон 03."],
		["Утечка","Обход, до 1 бар. Ключ в руку, E у стыка на 3 с."],
		["Смазка","Подайте масло, удерживая E у маслёнки."],
		["Буксы","У правой лестницы снаружи удерживайте E."],
		["","ПЕРЕМЕЩЕНИЕ   /   ОБЗОР"],
		["WASD","Ходьба. Зажмите Shift для бега."],
		["L","На верхней палубе у лестницы выйдите на крышу."],
		["Shift","При захвате даёт точную регулировку рычага."],
		["V   /   C","Смена камеры и внешний вид поезда."],
		["ПКМ","Удерживайте, чтобы рассмотреть приборы."],
	])


func guide_column(origin:Vector2,rows:Array):
	for i in rows.size():
		var at:=origin+Vector2(0,i*31.5)
		var key:String=rows[i][0]
		var desc:String=rows[i][1]
		if key=="" and desc==desc.to_upper():
			text_at(at,desc,18,GOLD)
			draw_line(at+Vector2(0,9),at+Vector2(500,9),Color("897868"),1)
		else:
			text_at(at,key,16,GOLD)
			var fs=15 if font.get_string_size(desc,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x<=396 else 14
			text_at(at+Vector2(111,0),desc,fs,CREAM)
