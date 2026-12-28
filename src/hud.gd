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
	save_button=button(v,"Сохранить мир    F5",func(): game.save_world())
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


func show_menu(value):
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


func _draw():
	if not game:
		return
	if game.inventory and game.inventory.visible:
		return
	var g = game.g
	var s = g.loco.s
	var mid := size * 0.5
	if game.menu:
		draw_rect(Rect2(Vector2.ZERO, size), Color("2a211aa2"))
		popup.position = (size - popup.size) * 0.5
		return
	if game.help:
		guide(mid)
		return
	panel(Rect2(28, 26, 307, 76))
	draw_rect(Rect2(28, 26, 4, 76), GOLD)
	Folio.leaf(self,Vector2(284,94),.41,GOLD)
	var p := Vector2(73, 64)
	draw_arc(p, 24, 0, TAU, 36, GOLD, 2, true)
	for j in 6:
		var v := Vector2.from_angle(PI * j / 6.0)
		draw_line(p - 18 * v, p + 18 * v, GOLD, 1.4, true)
	draw_circle(p, 6, GOLD)
	draw_line(p + Vector2(-30, 20), p + Vector2(29, 20), GOLD, 3, true)
	text_at(Vector2(111, 58), "СЕВЕРНЫЙ ХОД", 22)
	text_at(Vector2(112, 84), "ПАРОВОЗ  04     •     %03d КМ" % int(absf(s.position) / 1000), 14, GOLD)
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
		var field=g.stock.field
		var point=g.Expedition.next_switch(g)
		var way="Главный"
		if g.Expedition.choice(g,point): way="Тупик" if posmod(int(point),1800)==370 else "Ветка"
		var status="J   %s   ·   %d м"%[way,roundi(point-s.position-35.)]
		var start=floori((s.position+35.)/1800.)*1800
		if g.Expedition.choice(g,start+370) and s.position>=start+335 and s.position<=start+555:
			status="Тупик · назад до стрелки" if s.position>=start+554. else "До упора · %d м"%roundi(start+555.-s.position)
		if field.offboard(player.pos):
			status=g.Expedition.prompt(g,player.pos)[0]
			if player.pos.distance_to(Vector3(-3.6,-1.86,s.position+41.65-point))<3.: status="J   Стрелка   ·   "+way
		badge(size.x-315,140,287,status)
		var climate=field.terrain.climate
		var zone=climate.at(g,player.pos)
		text_at(Vector2(size.x-254,111),"%s   ·   %+d °C"%[climate.NAMES[climate.biome(zone)],roundi(6.+zone.x*38.)],16,CREAM)
		var seed_id:int=g.stock.data.world_seed
		var stop:int=field.Regions.nearest(seed_id,s.position)
		var dz:float=s.position-field.Regions.station(seed_id,stop)
		var site_name:String=field.title(g.stock,stop)
		var journey:String
		if g.stock.data.deployed:
			journey="Трап открыт   •   Состав закреплён"
			if field.offboard(player.pos):
				var back:Vector3=Vector3(5.88,-1.86,23.65)-player.pos
				var angle=atan2(back.x,-back.z)+player.yaw
				var arrow=["↑","↗","→","↘","↓","↙","←","↖"][posmod(roundi(angle*4/PI),8)]
				journey="%s    Трап   ·   %d м"%[arrow,roundi(back.length())]
		elif absf(dz)<=30.0 and not s.tunnel:
			journey=site_name+"    /    Вагон 03   •   Трап"
		else:
			var direction:= -1 if s.speed<0 or (s.speed==0 and s.reverser<0) else 1
			var next:int=field.Regions.nearest(seed_id,s.position,direction)
			journey="%s   •   %d м до стоянки"%[field.title(g.stock,next),roundi(absf(field.Regions.station(seed_id,next)-s.position))]
		badge(28,110,307,journey)
		if field.offboard(player.pos) or player.fight.hand!="" or g.stock.Vest.worn(g.stock,game.local_id):
			combat(player,g,mid)
		if g.bucket.owner == game.local_id:
			badge(28, size.y - 112, 280, "Ведро   %.1f кг      G   Поставить" % g.bucket.kg)
		if g.stock.data.carried.has(game.local_id):
			badge(28, size.y - 112, 310, "Ящик   %.1f кг всего    G   Поставить" % g.stock.total_weight(game.local_id))
		if (player.fight.hand!="" and not game.focus.begins_with("emergency")) or player.fight.life<=0:
			pass
		elif game.focus != "":
			hint(player, g, mid)
		elif not field.offboard(player.pos) and not game.exterior and player.pos.z>3.64 and player.pos.z<19.64:
			badge(mid.x-246,size.y-131,492,"01   Мастерская    /    02   Склад    /    03   Снаряжение и трап")
		elif field.offboard(player.pos):
			var depth=field.terrain.depth(g,player.pos)
			var hint_text="Подойдите к добыче   •   E   Взять   /   V   Вид из глаз"
			if player.pos.y< -15: hint_text="K   Удар киркой у жилы   /   K   Выход у таблички"
			elif depth>.035: hint_text="Вброд   ·   Глубина %.1f м   ·   Скорость %d %%"%[depth,roundi(100*field.terrain.pace(g,player.pos))]
			badge(mid.x-234,size.y-131,468,hint_text)
		elif player.pos.z>=19.64 and player.pos.z<27.4:
			badge(mid.x-251,size.y-131,502,"E   Жёлтая рукоять трапа напротив станков")
		elif not game.exterior and g.time < 26 and s.reverser == 0:
			panel(Rect2(mid.x - 281, size.y - 139, 562, 52))
			text_at(
				Vector2(mid.x, size.y - 106),
				"Для старта подойдите к рычагу «Реверс» справа",
				18,
				CREAM,
				true
			)
	badge(28, size.y - 62, 156, "F1    Памятка")
	badge(195, size.y - 62, 132, "F2    Сеть")
	badge(338, size.y - 62, 170, "F3    Персонаж")
	badge(519, size.y - 62, 192, "Tab    Инвентарь")
	badge(size.x - 366, size.y - 62, 147, "V    Камера")
	badge(size.x - 208, size.y - 62, 180, "1  /  2    Оружие")


func hint(player, g, mid):
	var k: String = game.focus
	var key: String = "emergency" if k.begins_with("emergency") else k
	var s = g.loco.s
	var title: String = Crew.LABELS.get(key, key)
	var sub := ""
	var value := ""
	if g.stock.data.sites.has(k):
		var site = g.stock.data.sites[k]
		title=site.title
		sub="E    Открыть"
		match site.kind:
			"ramp":
				sub="E    Поднять трап" if g.stock.data.deployed else "E    Опустить трап после остановки"
			"station":
				value=g.stock.phase(k,g.time)
				var job = g.stock.data.jobs[k]
				sub="E    Производство"
				if job.k!="":
					sub+="   ·   "+g.stock.items[job.k].title
			"ground":
				value="× %d"%g.stock.data.bins[k][0].n
				sub="E    Подобрать"
			"box","rack","pack":
				value="%.1f кг"%g.stock.mass(g.stock.data.bins[k])
				if site.has("cache"):
					sub="E    Обыскать" if g.stock.data.bins[k] else "Пусто"
				if site.kind=="box":
					sub="E    Осмотреть или поднять ящик"
			"salvage":
				sub="E    Осмотреть и разобрать на сырьё"
	elif k in Crew.ANALOG:
		value = "%.1f %%" % s[k]
		if k == "reverser":
			value += "    /    отсечка %.1f %%" % s.cutoff
		if k == "injector":
			value += "    /    %.1f л/мин" % s.flow
		sub = "Удерживайте E или ЛКМ   ·   Мышь ↕   ·   Shift для точности"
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
				"door": "E    Закрыть" if s.opening else "E    Открыть",
				"fire": "Удерживайте E    Засыпать уголь  ·  2,5 с",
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
	if not g.reachable(game.local_id, k) and k not in Crew.READ_ONLY:
		sub = "Подойдите ближе"
	if g.locks.has(k) and g.locks[k] != game.local_id:
		sub = "Механизм занят другим игроком"
	var rect := Rect2(mid.x - 303, size.y - 181, 606, 88)
	panel(rect)
	text_at(Vector2(mid.x, rect.position.y + 34), title + "    " + value, 22, GOLD, true)
	text_at(Vector2(mid.x, rect.position.y + 65), sub, 16, CREAM, true)
	if player.progress > 0:
		draw_rect(Rect2(rect.position.x, rect.end.y - 4, rect.size.x * player.progress, 4), GOLD)


func guide(mid: Vector2):
	draw_rect(Rect2(Vector2.ZERO, size), Color("221e1aad"))
	var p := mid - Vector2(446, 331)
	panel(Rect2(p, Vector2(892, 662)))
	draw_rect(Rect2(p, Vector2(892, 4)), GOLD)
	Folio.leaf(self,p+Vector2(535,64),.8,GOLD)
	text_at(p + Vector2(38, 59), "ПАМЯТКА БРИГАДЫ    /    04", 26, GOLD)
	var rows = [
		["W A S D   ·   Мышь", "Ходить и смотреть. Наведите точку на механизм."],
		["E или ЛКМ", "Зажмите и ведите мышь вверх или вниз. Можно нажимать ↑ и ↓."],
		["Shift   ·   Колесо", "Точная настройка. Один щелчок с Shift даёт один процент."],
		["V   ·   ПКМ   ·   C", "Вид из глаз, осмотр вблизи и внешний вид состава."],
		["Отправление", "Справа выставьте реверс на +70 %, затем плавно откройте тягу."],
		["Остановка", "Закройте тягу. Синий рычаг у окна управляет тормозами поезда."],
		["Задний ход", "Остановитесь и при закрытой тяге проведите реверс через ноль."],
		["Топка   ·   G", "Сзади возьмите ведро и наполните у бункера. G ставит ведро."],
		["Загрузка", "Откройте дверцу, удерживайте E на углях, закройте дверцу."],
		["Вода и пар", "Синий маховик подаёт воду. Поддув слева от топки усиливает огонь."],
		["1   ·   2   ·   3", "У кольца свистка выберите сигнал. Звук привлекает Кабанэ."],
		["Авария", "Красные ручки слева и в вагонах. После остановки верните ручку."],
		["Вагон 03", "Остановитесь вне тоннеля, закройте тягу и опустите трап."],
		["F2   ·   F5", "Сеть и выход   /   Сохранить мир. Автосохранение каждые 30 с."]
	]
	for i in rows.size():
		var y := 108 + i * 36
		text_at(p + Vector2(40, y), rows[i][0], 17, GOLD)
		text_at(p + Vector2(228, y), rows[i][1], 16, CREAM)
	text_at(p + Vector2(40, 627), "Tab   Рюкзак      /      За тендером — мастерская, затем склад      /      F1   Назад", 17, MUTE)


func combat(p,g,mid):
	var b=p.fight
	var x:=size.x-389.0
	var y:=size.y-220.0
	var hp:float=b.life
	panel(Rect2(28,149,307,47))
	text_at(Vector2(43,171),"Здоровье    %d / 100"%hp,15,CREAM)
	draw_rect(Rect2(43,179,275,6),Color("5c5050"))
	draw_rect(Rect2(43,179,275*hp/100.0,6),Color("dcc9a9") if hp>30 else RED)
	var v=g.stock.Vest.worn(g.stock,game.local_id)
	if v:
		var tank=g.stock.Vest.part(v,"r160")
		panel(Rect2(28,242,307,89))
		var link:String="Общий" if b.get("link",true) else "Автономно"
		Folio.gauge(self,Vector2(305,285),19,tank.charge/160.0 if tank else 0.0)
		text_at(Vector2(43,266),"H   %s    ·    Р-160   %s"%[link,("%d / 160"%tank.charge if tank else "—")],15,GOLD)
		text_at(Vector2(43,291),"Выносливость   %d %%"%b.get("stamina",100),15,CREAM)
		var status:String="ЭЖ-01    ·    %.1f кг"%g.stock.unit_mass(v)
		if b.has("zone"):
			var plate=g.stock.Vest.part(v,b.zone)
			status="%s   −%d ОЗ   ·   %s"%[g.stock.Vest.SLOTS[b.zone],b.received,("Броня %d %%"%plate.hp if plate else "Без брони")]
		if b.get("pierced",false): status="Пробитие   ·   "+g.stock.Vest.SLOTS[b.zone]+"   −%d ОЗ"%b.received
		text_at(Vector2(43,316),status,14,CREAM)
	if g.time-b.hurt<0.44:
		draw_rect(Rect2(Vector2.ZERO,size),Color(0.74,0.12,0.06,0.27*(1-(g.time-b.hurt)/0.44)))
	if hp<=0:
		badge(mid.x-222,mid.y+52,444,"Возвращение в вагон через %d с"%ceili(b.down-g.time))
		return
	if b.hand=="":
		if p.pos.x>5.85:
			badge(28,204,307,"1 Молот    2 Карабин    3 Катана")
		return
	var r=g.battle.equipped(g,game.local_id,b.hand)
	if not r: return
	var t=g.stock.cartridge(r)
	var steam:float=t.charge if t else 0
	var hammer:bool=b.hand!="carbine"
	panel(Rect2(x,y,361,140))
	text_at(Vector2(x+17,y+27),"КТ-01   /   КАТАНА" if b.hand=="katana" else ("ПМ-01   /   МОЛОТ" if hammer else "ПК-01   /   КАРАБИН"),18,GOLD)
	text_at(Vector2(x+232,y+27),"Ресурс  %d %%"%r.hp,15,CREAM)
	text_at(Vector2(x+17,y+55),"ПК-80   %d / 80"%steam if t else "Нет ПК-80",16,CREAM)
	draw_rect(Rect2(x+17,y+65,143,5),Color("756354"))
	draw_rect(Rect2(x+17,y+65,143*steam/80,5),GOLD)
	if not hammer:
		var n:int=r.get("rounds",[]).size()
		var spare:int=g.stock.count(g.stock.data.bins[g.stock.bag(game.local_id)],"bolt")
		text_at(Vector2(x+187,y+54),"Болты   %d / %d     +%d"%[n,g.stock.Rifle.capacity(r),spare],16,CREAM)
		var step:float=150.0/g.stock.Rifle.capacity(r)
		for j in g.stock.Rifle.capacity(r):
			draw_rect(Rect2(x+187+j*step,y+65,step-4,5),GOLD if j<n else Color("756354"))
	else:
		var cool:float=r.get("cool",0.0)-g.time
		text_at(Vector2(x+187,y+54),"Остывает  %.1f с"%cool if cool>0 else "Усиление   %d ед."%(g.battle.Blade.stats(r).cost if b.hand=="katana" else 12),16,RED if cool>0 else CREAM)
	text_at(Vector2(x+17,y+96),"ЛКМ  Удар     ПКМ  Подготовка" if hammer else "ЛКМ  Огонь   ПКМ  Прицел   R  Болты",15,CREAM)
	text_at(Vector2(x+17,y+121),"X  Картридж      F  Осмотр      Q  Убрать",15,MUTE)
	var states={"wind":"Набор давления","reload":"Перезарядка","exchange":"Замена ПК-80","check":"Проверка","smash":"Возврат поршня"}
	if states.has(b.action):
		var length:float=g.stock.cfg.combat.prepare if b.action=="wind" else b.until-b.since
		var amount:=clampf((g.time-b.since)/length,0,1)
		draw_arc(mid,23,-PI/2,-PI/2+TAU*amount,48,GOLD,3,true)
		var status:String=states[b.action]
		if b.action=="wind" and amount>=1: status="Отпустите ПКМ"
		if b.action=="check": status="ПК-80    %.1f бар    /    Прочность %d %%"%[steam/80*g.loco.c.nominalBar,r.hp] if t else "Картридж снят"
		badge(mid.x-165,mid.y+48,330,status)
	if g.time-b.hit<0.55:
		for i in 4:
			var dir:=Vector2.from_angle(PI*0.25+i*PI/2)
			draw_line(mid+dir*6,mid+dir*15,GOLD,2.4,true)
		text_at(mid+Vector2(25,-22),str(b.damage),19,GOLD)


