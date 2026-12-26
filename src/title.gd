extends Control
const Folio=preload("res://src/folio.gd")
const Journal=preload("res://src/journal.gd")
const BG=preload("res://src/winter.png")
const GOLD=Color("654832")
const BONE=Color("322a27")
const DUST=Color("57483d")
const INK=Color("fff6e8")
const CONFIG="user://preferences.cfg"
var prefs:=ConfigFile.new()
var heavy:FontVariation
var saves:=[]
var screen:="home"
var selected:=0
var links:=[]
var page:=0
var ip:LineEdit
var label:LineEdit
var busy:=false
var clock:=0.0
var error:=""
var offset:=Vector2.ZERO
var scale_ui:=1.0
var grab_slider:=""
var server_mode:=false
var starter:=false
var checking:=false
var runner

func _ready():
	var args=Array(OS.get_cmdline_user_args())
	checking="--titlecheck" in args
	if DisplayServer.get_name()=="headless" or (not checking and args.any(func(a):return a in ["--capture","--warehouse","--verify","--host","--server","--fieldtest","--nosave","--battlecheck"] or a.begins_with("--world=") or a.begins_with("--join="))):
		launch_game.call_deferred({})
		return
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	get_tree().auto_accept_quit=true
	prefs.load(CONFIG)
	apply_preferences()
	heavy=FontVariation.new()
	var base=SystemFont.new()
	base.font_names=PackedStringArray(["Georgia","Cambria","Times New Roman"])
	base.font_weight=900
	heavy.base_font=base
	heavy.variation_embolden=0.12
	heavy.spacing_glyph=2
	ip=entry("IP сервера",prefs.get_value("game","address","127.0.0.1"))
	label=entry("Название поездки","")
	ip.text_submitted.connect(func(_value):activate("connect"))
	label.text_submitted.connect(func(_value):activate("start"))
	scan()
	show_page("home")
	if checking and not get_tree().root.has_node("TitleProbe"):
		runner=load("res://tests/title_check.gd").new()
		runner.name="TitleProbe"
		add_child(runner)
		runner.run(self)

func entry(hint,value):
	var line=LineEdit.new()
	add_child(line)
	line.add_theme_font_override("font",Folio.font())
	line.add_theme_color_override("font_placeholder_color",DUST)
	line.add_theme_color_override("caret_color",GOLD)
	line.placeholder_text=hint
	line.text=value
	line.max_length=48
	line.add_theme_font_size_override("font_size",22)
	line.add_theme_color_override("font_color",BONE)
	var style=StyleBoxFlat.new()
	style.bg_color=Color("f5eadc")
	style.border_color=GOLD
	style.border_width_bottom=2
	style.content_margin_left=15
	line.add_theme_stylebox_override("normal",style)
	line.add_theme_stylebox_override("focus",style)
	line.hide()
	return line

func scan():
	saves.clear()
	var dir=DirAccess.open("user://worlds")
	if not dir:
		return
	var slots:={}
	for file in dir.get_files():
		var slot=file.trim_suffix(".bak").trim_suffix(".tmp").trim_suffix(".sav")
		if (slot=="host" or slot.begins_with("host_")) and file in [slot+".sav",slot+".sav.bak",slot+".sav.tmp"]:
			slots[slot]=true
	for slot in slots:
		var j=Journal.new(slot)
		for suffix in ["",".tmp",".bak"]:
			var rec=j.read_file(j.path+suffix)
			if not rec.is_empty() and not rec.host.is_empty():
				var title=prefs.get_value("worlds",slot,"Первая поездка" if slot=="host" else slot.trim_prefix("host_"))
				saves.append({"slot":slot,"name":title,"t":FileAccess.get_modified_time(j.path+suffix),"meters":rec.loco.s.position,"minutes":int(rec.time/60)})
				break
	saves.sort_custom(func(a,b):return a.t>b.t)

func apply_preferences():
	var volume:float=prefs.get_value("game","volume",0.86)
	AudioServer.set_bus_volume_db(0,linear_to_db(maxf(0.0001,volume)))
	if not checking and prefs.has_section_key("game","fullscreen"):
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if prefs.get_value("game","fullscreen") else DisplayServer.WINDOW_MODE_WINDOWED)
	get_viewport().msaa_3d=Viewport.MSAA_2X if prefs.get_value("game","msaa",true) else Viewport.MSAA_DISABLED

func show_page(which):
	screen=which
	error=""
	selected=0
	links.clear()
	ip.visible=which=="multiplayer"
	label.visible=which=="new"
	if which=="home":
		server_mode=false
		page=0
	if which=="new":
		starter=false
		label.text="Рейс %02d"%(saves.size()+1)
		label.select_all()
		label.grab_focus()
	queue_redraw()

func play(slot):
	var j=Journal.new(slot)
	if not j.claim():
		error=j.status
		return
	j.release()
	launch_game({"slot":slot,"host":server_mode,"starter":starter and screen=="new"})

func launch_game(options):
	if busy:
		return
	busy=true
	get_tree().root.set_meta("departure",options)
	get_tree().change_scene_to_file("res://main.tscn")

func activate(action):
	if busy:
		return
	match action:
		"continue":
			if saves: play(saves[0].slot)
		"new","home","settings","multiplayer","worlds","controls": show_page(action)
		"host":
			server_mode=true
			show_page("worlds" if saves else "new")
		"start":
			var slot:="host_"+str(int(Time.get_unix_time_from_system()*1000))
			var title:=label.text.strip_edges()
			if title=="": title="Рейс %02d"%(saves.size()+1)
			prefs.set_value("worlds",slot,title)
			if not checking: prefs.save(CONFIG)
			play(slot)
		"kit":
			starter=not starter
			label.release_focus()
		"connect":
			var target:=ip.text.strip_edges()
			if not target.is_valid_ip_address() and target!="localhost":
				error="Введите IP-адрес сервера"
				return
			prefs.set_value("game","address",target)
			prefs.save(CONFIG)
			launch_game({"join":target})
		"previous","next":
			page=posmod(page+(1 if action=="next" else -1),ceili(saves.size()/4.0))
		"fullscreen","msaa":
			prefs.set_value("game",action,not prefs.get_value("game",action,action=="msaa"))
			prefs.save(CONFIG)
			apply_preferences()
		"quit": get_tree().quit()
		_:
			if action.begins_with("save:"):
				play(action.trim_prefix("save:"))

func _process(dt):
	if heavy:
		clock+=dt
		queue_redraw()

func _input(e):
	if not heavy or busy or links.is_empty():
		return
	if e is InputEventKey and e.pressed:
		if e.keycode==KEY_ESCAPE:
			show_page("home")
			get_viewport().set_input_as_handled()
			return
		if label.has_focus() or ip.has_focus():
			return
		match e.keycode:
			KEY_DOWN,KEY_UP,KEY_TAB:
				selected=posmod(selected+(-1 if e.keycode==KEY_UP else 1),links.size())
			KEY_ENTER,KEY_SPACE:
				if selected<links.size(): activate(links[selected][1])
			KEY_LEFT,KEY_RIGHT:
				if selected<links.size() and links[selected][1] in ["volume","sens"]:
					var k=links[selected][1]
					adjust(k,prefs.get_value("game",k,0.86 if k=="volume" else 0.5)+(0.05 if e.keycode==KEY_RIGHT else -0.05))
					prefs.save(CONFIG)
		return
	if not e is InputEventMouse:
		return
	var point:Vector2=(e.position-offset)/scale_ui
	if e is InputEventMouseButton and not e.pressed:
		if grab_slider!="":
			prefs.save(CONFIG)
			grab_slider=""
		return
	if grab_slider!="":
		adjust(grab_slider,(point.x-96)/402)
		return
	for i in links.size():
		if links[i][0].has_point(point):
			selected=i
			if e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT:
				get_viewport().set_input_as_handled()
				var k=links[i][1]
				if k in ["volume","sens"]:
					grab_slider=k
					adjust(k,(point.x-96)/402)
				else:
					activate(k)
			return

func adjust(k,value):
	var amount:=clampf(value,0,1)
	prefs.set_value("game",k,amount)
	if k=="volume": AudioServer.set_bus_volume_db(0,linear_to_db(maxf(0.0001,amount)))

func text(x,y,txt,px,color=BONE,bold=false,width=-1,align=HORIZONTAL_ALIGNMENT_LEFT):
	draw_string(heavy if bold else Folio.font(),Vector2(x,y),txt,align,width,px,color)

func line(a,b,tint,width=2):
	draw_line(a,b,tint,width,true)

func wing(at,rad,tint):
	for side in [-1,1]:
		for i in 3:
			line(at+Vector2(side*rad*(1.3-0.09*i),rad*(i-1)*0.46),at+Vector2(side*rad*(3.25-i*0.56),rad*(i-1)*0.46),tint,3)
	draw_arc(at,rad,0,TAU,48,tint,3,true)
	draw_circle(at,rad*0.25,tint)
	for i in 8:
		line(at,at+Vector2.from_angle(PI*i/4)*rad,tint,1.8)

func symbol(k,p,c):
	match k:
		"continue":
			draw_colored_polygon([p+Vector2(-6,-9),p+Vector2(9,0),p+Vector2(-6,9)],c)
		"new":
			line(p-Vector2(9,0),p+Vector2(9,0),c,3)
			line(p-Vector2(0,9),p+Vector2(0,9),c,3)
		"worlds","controls":
			draw_rect(Rect2(p-Vector2(9,9),Vector2(18,18)),c,false,2)
			for i in 3: line(p+Vector2(-5,-4+i*4),p+Vector2(5,-4+i*4),c,1.4)
		"multiplayer":
			for i in [-1,1]:
				draw_arc(p+Vector2(i*6,-5),4,0,TAU,24,c,2,true)
				draw_arc(p+Vector2(i*6,8),5,PI,TAU,24,c,2,true)
		"settings":
			for i in 3:
				line(p+Vector2(-10,i*7-7),p+Vector2(10,i*7-7),c)
				draw_circle(p+Vector2(4 if i==1 else -4,i*7-7),3,c)
		"quit":
			draw_arc(p,9,-PI*0.29,PI*1.29,36,c,2,true)
			line(p+Vector2(0,-11),p+Vector2(0,0),c,2)
		_:
			var dir= -1 if k in ["home","previous"] else 1
			for i in [-1,1]:
				line(p+Vector2(-dir*4,i*7),p+Vector2(dir*4,0),c)

func option(k,title,y,subtitle:="",width:=407,x:=90):
	var h:=69 if subtitle!="" else 53
	var r:=Rect2(x,y,width,h)
	var hot:=selected==links.size()
	links.append([r,k])
	var fg:=INK if hot else BONE
	if hot:
		var end=x+width
		draw_colored_polygon([Vector2(x,y),Vector2(end,y),Vector2(end,y+h-11),Vector2(end-11,y+h),Vector2(x,y+h)],GOLD)
		draw_rect(Rect2(x+5,y+5,2,h-10),Color("ae6c32"))
	else:
		draw_rect(r,Color("f7eedfc9"))
		line(Vector2(x,y+h),Vector2(x+width,y+h),Color("856e5488"),1)
	symbol(k,Vector2(x+32,y+h/2),INK if hot else GOLD)
	text(x+61,y+(29 if subtitle!="" else 34),title,21,fg,false,width-78)
	if subtitle!="":
		text(x+62,y+53,subtitle,15,Color("fff3dc") if hot else DUST,false,width-80)

func slider(k,title,y):
	var v:float=prefs.get_value("game",k,0.86 if k=="volume" else 0.5)
	var c:=GOLD if selected==links.size() else BONE
	links.append([Rect2(90,y,419,74),k])
	text(92,y+24,title,20,c)
	text(400,y+24,"%d %%"%roundi(100*v if k=="volume" else 25+150*v),19,c,false,98,HORIZONTAL_ALIGNMENT_RIGHT)
	line(Vector2(96,y+53),Vector2(498,y+53),Color("a9937c"),5)
	line(Vector2(96,y+53),Vector2(96+402*v,y+53),GOLD,5)
	draw_circle(Vector2(96+402*v,y+53),8,GOLD)

func _draw():
	if not heavy: return
	var span:Vector2=BG.get_size()
	span*=maxf(size.x/span.x,size.y/span.y)
	draw_texture_rect(BG,Rect2((size-span)*0.5,span),false)
	var shade=Color(.97,.925,.86,.50 if screen=="home" else .95)
	var clear=Color(shade,0.0)
	draw_polygon([Vector2.ZERO,Vector2(size.x*0.62,0),Vector2(size.x*0.62,size.y),Vector2(0,size.y)],[shade,clear,clear,shade])
	for i in 35:
		var t:=fposmod(clock*0.082+i*0.221,1)
		var fire:=Vector2(0.51+sin(i*14.64)*0.4+t*0.13,1.04-0.84*t)
		draw_circle(fire*size,1.2+sin(i)*0.7,Color(1,.98,.92,0.74*sin(PI*t)))
	scale_ui=minf(size.y/900.0,size.x/1200.0)
	offset=Vector2(maxf(0,(size.x-1600*scale_ui)*0.23),(size.y-scale_ui*900)*0.5)
	draw_set_transform(offset,0,Vector2.ONE*scale_ui)
	links.clear()
	var top:=screen=="home"
	Folio.leaf(self,Vector2(89,115),1.0,GOLD)
	line(Vector2(212,105),Vector2(496,105),Color("70513b99"),1)
	if top:
		text(85,201,"СЕВЕРНЫЙ",64,BONE,true)
		text(82,302,"ХОД",110,GOLD,true)
		var y:=363
		if saves:
			option("continue","Продолжить",y,"%s    /    %.2f км"%[str(saves[0].name).left(21),saves[0].meters/1000])
			y+=78
		option("new","Новая поездка",y)
		y+=61
		if saves:
			option("worlds","Мои поездки",y)
			y+=61
		for row in [["multiplayer","Совместная игра"],["controls","Управление"],["settings","Настройки"],["quit","Выйти из игры"]]:
			option(row[0],row[1],y)
			y+=61
	else:
		var names={"multiplayer":"СОВМЕСТНАЯ ИГРА","worlds":"МОИ ПОЕЗДКИ","new":"НОВАЯ ПОЕЗДКА","controls":"УПРАВЛЕНИЕ","settings":"НАСТРОЙКИ"}
		text(89,201,names[screen],34,BONE,true)
		match screen:
			"new":
				text(91,269,"Название мира",20,DUST)
				text(91,391,"Новая поездка получит своё сохранение.",18,BONE)
				option("start","Открыть сервер" if server_mode else "Отправиться в путь",441)
				option("kit","Стартовый комплект    ·    "+("Вкл" if starter else "Выкл"),517,"Хозяину поездки   /   оружие, ЭЖ-01 и Р-160")
				text(91,621,"Без комплекта снаряжение нужно изготовить.",17,DUST)
			"multiplayer":
				option("host","Создать сервер",253,"Открыть свой поезд для друзей")
				text(91,391,"Адрес сервера    /    UDP 24704",18,DUST)
				option("connect","Подключиться",493)
			"worlds":
				text(92,242,"Открыть для друзей" if server_mode else "Выберите сохранённый мир",18,DUST)
				for i in mini(4,saves.size()-page*4):
					var row=saves[i+page*4]
					var date:=Time.get_date_string_from_unix_time(row.t)
					option("save:"+row.slot,str(row.name).left(25),274+i*79,"%s    /    %.2f км    /    %d мин"%[date,row.meters/1000,row.minutes])
				if saves.size()>4:
					option("previous","Раньше",601,"",194)
					option("next","Дальше",601,"",202,295)
				option("new","Новая поездка",667)
			"settings":
				slider("volume","Громкость",265)
				slider("sens","Чувствительность мыши",356)
				option("fullscreen","Во весь экран     ·     "+("Вкл" if prefs.get_value("game","fullscreen",false) else "Выкл"),475)
				option("msaa","Сглаживание     ·     "+("2×" if prefs.get_value("game","msaa",true) else "Выкл"),541)
			"controls":
				var rows=[["WASD","Ходить"],["E","Взять предмет, занять механизм"],["Tab","Рюкзак, осмотр, крепления"],["1   /   2   /   3","Молот  /  Карабин  /  Катана"],["Q","Убрать оружие"],["ЛКМ","Удар или выстрел"],["ПКМ","Зарядить удар или прицелиться"],["R   /   X","Болты   /   Сменить картридж"],["H","Общий пар ЭЖ-01"],["F","Осмотр механизма"],["V   /   C","Камера   /   Вид на состав"],["F1  ·  F2  ·  F5","Памятка, сеть, сохранение"]]
				for i in rows.size():
					text(91,264+i*38,rows[i][0],18,GOLD)
					text(231,264+i*38,rows[i][1],18,BONE)
		option("home","В главное меню",741)
	if error!="": text(91,828,error,17,GOLD)
	for field in [label,ip]:
		if field.visible:
			field.position=offset+Vector2(90,289 if field==label else 411)*scale_ui
			field.size=Vector2(407,58)
			field.scale=Vector2.ONE*scale_ui
	text(90,862,"СЕВЕРНЫЙ ХОД     /     v"+str(ProjectSettings.get_setting("application/config/version")),15,DUST)
	if busy: text(338,862,"Загрузка…",16,GOLD)
