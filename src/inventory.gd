extends Control
const Folio=preload("res://src/folio.gd")
const Goods = preload("res://src/goods.gd")
const BG = Color("f1e8db")
const TILE = Color("eadecd")
const LINE = Color("a58e75")
const FG = Color("312923")
const PATINA = Color("604f42")
const HONEY = Color("6a4129")
const MINT = Color("4d5a40")
const BAD = Color("933d28")
const PITCH = 68
const AREA = Vector2(1296,798)
const GRID_Y = 165
const SIDE = 48
const SIDE_R = 720
var game
var w
var bag := ""
var key := ""
var chosen := 0
var origin := ""
var recipe := ""
var qty := 1
var rotate := false
var mouse := Vector2.ZERO
var press := Vector2.ZERO
var dragged := false
var zones := []
var peer := 0
var atlas: SubViewport
var lookup := {}
var preview: SubViewport
var goods
var display
var shown := ""
var spin := 0.48
var turning := false
var origin_pos := Vector2.ZERO
var active_order := ""
var recipe_mode := false
var book_index := 0
var maintenance := false
var page := 0
var part_index := 0


func build(root):
	game=root
	w=game.g.stock
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	hide()


func scene(width,height,span) -> SubViewport:
	var vp:=SubViewport.new()
	vp.own_world_3d=true
	vp.size=Vector2i(width,height)
	vp.transparent_bg=true
	vp.msaa_3d=Viewport.MSAA_4X
	add_child(vp)
	var camera:=Camera3D.new()
	vp.add_child(camera)
	camera.position.z=6.0
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=span
	var env:=Environment.new()
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("f9fcff")
	env.ambient_light_energy=0.87
	camera.environment=env
	camera.current=true
	for i in 2:
		var light:=DirectionalLight3D.new()
		vp.add_child(light)
		light.light_color=Color("fff1dc" if i==0 else "ffbc7c")
		light.light_energy=1.53 if i==0 else 1.65
		light.look_at(Vector3(0.39,-0.75,-1.0) if i==0 else Vector3(-0.74,-0.4,0.8))
	return vp


func make_icons():
	var columns:=ceili(sqrt(float(w.items.size())))
	var mid:float=(columns-1)*0.5
	var ink=ShaderMaterial.new()
	ink.shader=preload("res://src/engraving.gdshader")
	ink.set_shader_parameter("atlas_size",160.0*columns)
	material=ink
	atlas=scene(160*columns,160*columns,0.71*columns)
	var art=Goods.new()
	atlas.add_child(art)
	var i:=0
	for k in w.items:
		var cell:=Vector2(i%columns,floori(i/float(columns)))
		lookup[k]=Rect2(cell*160,Vector2(160,160))
		var n=art.item(art,k,Vector3((cell.x-mid)*0.71,(mid-cell.y)*0.71,0))
		n.rotation=Vector3(0.42,-0.58,-0.12)
		i+=1
	atlas.render_target_update_mode=SubViewport.UPDATE_ONCE
	preview=scene(380,310,0.73)
	goods=Goods.new()
	preview.add_child(goods)


func select_item(from: String,id: int):
	part_index=0
	origin=from
	chosen=id
	var r=selected()
	qty=r.n if r else 1
	rotate=r.rot if r else false


func selected():
	return w.by_id(w.data.bins.get(origin,[]),chosen)


func choose_first():
	if not w.data.bins.get(key,[]).is_empty():
		select_item(key,w.data.bins[key][0].id)
	elif not w.data.bins.get(bag,[]).is_empty():
		select_item(bag,w.data.bins[bag][0].id)
	else:
		select_item("",0)


func open(target):
	if w.data.carried.has(game.local_id):
		game.message("G   Поставьте ящик, чтобы освободить руки")
		return
	if not atlas:
		make_icons()
	game.stop_grab()
	bag=w.bag(game.local_id)
	key=target
	overview=key==""
	health_page=false
	pose_drag=false
	maintenance=false
	page=0
	recipe_mode=false
	recipe=""
	peer=0
	if w.data.jobs.has(key):
		for k in w.recipes:
			if w.recipes[k].site==key:
				recipe=k
				break
	choose_first()
	game.hud.expiry=0
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	origin_pos=(size-AREA)*0.5
	mouse=get_local_mouse_position()-origin_pos
	dragged=false
	turning=false
	active_order=""
	show()
	queue_redraw()


func close():
	if portrait: portrait.render_target_update_mode=SubViewport.UPDATE_DISABLED
	leave_mods()
	hide()
	dragged=false
	turning=false
	if preview:
		preview.render_target_update_mode=SubViewport.UPDATE_DISABLED
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE if game.capture_mode or game.menu else Input.MOUSE_MODE_CAPTURED


func _process(dt):
	if not visible:
		return
	if not w.data.bins.has(bag) or w.data.carried.has(game.local_id) or (key!="" and not w.nearby(game.g,game.local_id,key)):
		close()
		return
	if chosen and not selected():
		choose_first()
	var r=selected()
	if r:
		qty=clampi(qty,1,r.n)
	origin_pos=(size-AREA)*0.5
	if w.data.jobs.has(key) and w.data.jobs[key].phase!="idle":
		recipe=w.data.jobs[key].k
		maintenance=w.data.jobs[key].has("service")
	if modifying: refresh_mods()
	var want: String = r.k if r else ""
	if key=="" and recipe_mode:
		want=w.recipes.keys()[book_index]
	if overview: portrait_update()
	elif portrait: portrait.render_target_update_mode=SubViewport.UPDATE_DISABLED
	if want!="" and key=="" and not overview:
		var installed:bool=recipe_mode or (r!=null and w.cartridge(r)!=null)
		var appearance:String=want+str(installed)+w.Rifle.signature(r)
		if want=="vest" and not recipe_mode: appearance+=w.Vest.signature(r)
		if shown!=appearance:
			if display:
				display.free()
			display=goods.item(goods,want,Vector3.ZERO,1.0,installed,null if recipe_mode else r)
			shown=appearance
			spin=-0.59
		if not turning:
			spin+=dt*0.48
		display.rotation=Vector3(0.38,spin,0.05)
		preview.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	else:
		preview.render_target_update_mode=SubViewport.UPDATE_DISABLED
	queue_redraw()


func word(x,y,value,px:=18,colour:=FG,width:=-1,align:=HORIZONTAL_ALIGNMENT_LEFT):
	draw_string(Folio.font(),Vector2(x,y),str(value),align,width,px,colour)


func tile(rect: Rect2,fill: Color,border:=Color.TRANSPARENT):
	draw_rect(rect,fill)
	if border.a>0:
		draw_rect(rect,border,false,1)


func icon(k,center: Vector2,span: float):
	if lookup.has(k):
		draw_texture_rect_region(atlas.get_texture(),Rect2(center-Vector2.ONE*span*0.5,Vector2.ONE*span),lookup[k])


func button(action,x,y,width,label,style:=0,height:=43,enabled:=true):
	var rect:=Rect2(x,y,width,height)
	var hot:=rect.has_point(mouse) and enabled
	var base:=HONEY if style==1 else (Color("dac6ad") if style==2 else Color("e5d6c3"))
	if enabled:
		zones.append([rect,action])
	tile(rect,(base.lightened(0.115) if hot else base) if enabled else TILE,HONEY if hot else (LINE if style==0 else Color.TRANSPARENT))
	var col:=BG if style==1 else (MINT if style==2 else FG)
	word(x,y+height/2+6,label,17,col if enabled else Color("847462"),width,HORIZONTAL_ALIGNMENT_CENTER)


func grid(name,x):
	var rows=w.data.bins[name]
	var cap=w.limits(name)
	var cols:=int(cap[0])
	var num:=int(cap[1])
	var weight: float = w.mass(rows)
	var t: String = "Рюкзак" if name==bag else w.data.sites[name].title
	word(x,124,t,26)
	word(x,123,"%.1f  /  %d кг"%[weight,cap[2]],17,PATINA,544,HORIZONTAL_ALIGNMENT_RIGHT)
	tile(Rect2(x,139,544,4),LINE)
	tile(Rect2(x,139,544*clampf(weight/float(cap[2]),0,1),4),HONEY if weight/float(cap[2])>0.85 else MINT)
	for i in cols*num:
		var p := Vector2(x+i%cols*PITCH,GRID_Y+int(i/cols)*PITCH)
		var r := Rect2(p,Vector2.ONE*(PITCH-3))
		tile(r,Color("d5bf9f") if r.has_point(mouse) else TILE,Color("b19d86"))
	for r in rows:
		var a: Rect2i=w.rect(r,cols)
		var area:=Rect2(Vector2(x,GRID_Y)+Vector2(a.position)*PITCH,Vector2(a.size)*PITCH-Vector2(3,3))
		var cur: bool = chosen==r.id and origin==name
		var hot:=area.has_point(mouse)
		tile(area,Color("d6baa0") if cur else (Color("e1cdb4") if hot else Color("eee3d5")),HONEY if cur or hot else Color("a28e78"))
		if cur:
			draw_rect(area,HONEY,false,2.0)
			Folio.leaf(self,area.position+Vector2(4,11),.19,HONEY)
		var wide: bool = area.size.x>100
		var center:=area.get_center()
		icon(r.k,center,minf(95,area.size.y+3))
		if wide:
			draw_line(area.position+Vector2(7,8),area.position+Vector2(20,8),LINE)
		if r.n>1:
			tile(Rect2(area.end-Vector2(29,22),Vector2(29,22)),Color("f6eddde8"))
			word(area.end.x-29,area.end.y-5,str(r.n),15,FG,29,HORIZONTAL_ALIGNMENT_CENTER)
		if name==bag and w.data.equipped.get(game.local_id,{}).get(r.k)==r.id:
			word(area.position.x+9,area.end.y-9,"НА ПОЯСЕ" if r.k in ["hammer","katana"] else ("НАДЕТО" if r.k=="vest" else "НА СПИНЕ"),13,MINT)
	if dragged:
		var cell:=cell_at(name,x)
		if cell>=0:
			var r = selected()
			if r:
				var p=Vector2(x+cell%cols*PITCH,GRID_Y+int(cell/cols)*PITCH)
				var copy=r.duplicate()
				copy.rot=rotate
				copy.cell=cell
				var others=rows.duplicate()
				if name==origin and qty==r.n:
					others.erase(r)
				var ok: bool=w.free_at(others,copy,cap)
				var area = Rect2(p,Vector2(w.dimensions(copy))*PITCH-Vector2(3,3))
				tile(area,Color("73d6b844") if ok else Color("db8f6c55"),MINT if ok else BAD)


func cell_at(name,x) -> int:
	if not w.data.bins.has(name):
		return -1
	var cap=w.limits(name)
	var p:Vector2=(mouse-Vector2(x,GRID_Y))/PITCH
	if p.x<0 or p.y<0 or p.x>=cap[0] or p.y>=cap[1]:
		return -1
	return floori(p.x)+floori(p.y)*int(cap[0])


func row_at(name,x):
	var cell:=cell_at(name,x)
	if cell<0:
		return null
	var cols:=int(w.limits(name)[0])
	for r in w.data.bins[name]:
		if w.rect(r,cols).has_point(Vector2i(cell%cols,int(cell/cols))):
			return r
	return null


func detail(r):
	if not r:
		word(SIDE,621,"В рюкзаке пока пусто",22)
		word(SIDE,656,"В вагоне 02 проверьте остатки на складе.",17,PATINA)
		word(SIDE,689,"За сырьём выходите через вагон 03 на стоянке.",17,PATINA)
		return
	var spec=w.items[r.k]
	word(SIDE,614,spec.title,22,HONEY)
	word(SIDE,614,"%.2f кг  ·  %d × %d"%[w.unit_mass(r)*qty,spec.w,spec.h],16,PATINA,544,HORIZONTAL_ALIGNMENT_RIGHT)
	var tank=w.cartridge(r)
	word(SIDE,642,"Пар   %.1f / %d    ·    Прочность резервуара  %d %%"%[tank.charge,w.cfg.reservoirs[tank.k],tank.hp] if tank else spec.desc,16,PATINA,553)
	button("less",SIDE,662,37,"−",0,38,qty>1)
	word(86,687,"%d / %d"%[qty,r.n],17,FG,80,HORIZONTAL_ALIGNMENT_CENTER)
	button("more",166,662,37,"+",0,38,qty<r.n)
	button("all",211,662,65,"Все",0,38,qty<r.n)
	button("split",286,662,137,"Разделить",0,38,origin==bag and r.n>1)
	button("drop",433,662,159,"Выложить",0,38,origin==bag)
	if w.data.bins.has(key):
		button("quick",SIDE,715,544,"←  В рюкзак    ·    %d шт."%qty if origin==key else "В хранилище  →   %d шт."%qty,1)
	elif key=="armory" and r.k in w.TOOLS:
		button("unpack",SIDE,715,544,"Разобрать на компоненты",2,43,w.data.jobs.armory.phase=="idle")
	elif key=="assembly" and not r.parts.is_empty() and not r.k in w.TOOLS and r.k!="vest":
		button("unpack",SIDE,715,544,"Разобрать на компоненты",2,43,w.data.jobs.assembly.phase=="idle")
	elif key=="bunker":
		button("deposit",SIDE,715,544,"Вернуть уголь в тендер",2,43,r.k=="coal")
	elif origin==bag:
		var peers := []
		for id in game.g.players:
			if id!=game.local_id and game.g.players[id].pos.distance_to(game.g.players[game.local_id].pos)<=w.cfg.giveRange:
				peers.append(id)
		if not peers.is_empty():
			if peer not in peers:
				peer=peers[0]
			button("peer",SIDE,715,237,"Напарник № %d  ›"%(game.g.players[peer].slot+1),0,43,peers.size()>1)
			button("give",296,715,296,"Передать    ·    %d шт."%qty,2)
		else:
			word(SIDE,744,"Для передачи подойдите к напарнику.",16,PATINA)


func ingredients(output,top,loaded:=false) -> bool:
	var a=w.recipes[output]
	var enough:=true
	for k in a.needs:
		var n: int=int(a.needs[k])
		var have: int=w.count(w.data.bins[bag],k)
		if k in ["iron","copper"]: have+=w.count(w.data.bins[bag],k+"_ore")
		for alt in w.Rifle.OPTIONS:
			if w.Rifle.slot(alt)==k: have+=w.count(w.data.bins[bag],alt)
		if have<n:
			enough=false
		tile(Rect2(SIDE_R,top,528,30 if output in ["carbine","katana"] else 45),TILE)
		icon(k,Vector2(SIDE_R+30,top+(15 if output in ["carbine","katana"] else 22)),32 if output in ["carbine","katana"] else 47)
		var title: String=w.items[k].title
		if k in ["iron","copper"]: title+=" / руда"
		if k=="coal":
			title+="   ·   топливо"
		word(SIDE_R+62,top+(21 if output in ["carbine","katana"] else 29),title,17)
		word(SIDE_R,top+(21 if output in ["carbine","katana"] else 29),"✓   %d"%n if loaded else "%d  /  %d"%[have,n],18,MINT if loaded or have>=n else BAD,504,HORIZONTAL_ALIGNMENT_RIGHT)
		top+=33 if output in ["carbine","katana"] else 49
	return enough


func station():
	var job=w.data.jobs[key]
	var idle: bool=job.phase=="idle"
	var ready: bool=job.phase=="ready"
	var loaded: bool=job.phase=="loaded"
	var active: bool=job.phase=="running"
	var s: String=w.phase(key,game.g.time)
	word(SIDE_R,124,w.data.sites[key].title,23)
	word(SIDE_R,123,s,16,MINT if ready else HONEY,528,HORIZONTAL_ALIGNMENT_RIGHT)
	var y:=156
	var choices=w.recipes.keys().filter(func(k):return w.recipes[k].site==key)
	if key in ["steam","armory"]:
		button("production",SIDE_R,148,243,"Изготовление",2 if not maintenance else 0,40,idle or not maintenance)
		button("service",976,148,272,"Обслуживание",2 if maintenance else 0,40,idle or maintenance)
		if maintenance:
			service_panel(job)
			return
		y=205
		if choices.size()>3:
			if not idle:
				page=maxi(0,choices.find(job.k)/3)
			var pages:=ceili(choices.size()/3.0)
			button("page_back",SIDE_R,y,51,"‹",0,35,idle)
			button("page_next",1197,y,51,"›",0,35,idle)
			word(SIDE_R,y+24,"Изделия и модули   ·   %d / %d"%[page+1,pages],17,FG,528,HORIZONTAL_ALIGNMENT_CENTER)
			y+=45
			choices=choices.slice(page*3,page*3+3)
	for k in choices:
		var a=w.recipes[k]
		var height:=45 if key=="armory" else 61
		var area:=Rect2(SIDE_R,y,528,height-5)
		var cur: bool=k==recipe
		tile(area,Color("dcc5aa") if cur else (Color("d7c4a9") if area.has_point(mouse) and idle else TILE),HONEY if cur else LINE)
		if idle:
			zones.append([area,"select:"+k])
		icon(k,Vector2(SIDE_R+35,y+height/2-3),height-2)
		word(SIDE_R+78,y+height/2+4,w.items[k].title+("  ×%d"%a.qty if a.qty>1 else ""),18,HONEY if cur else FG)
		word(SIDE_R,y+height/2+3,"%d с"%a.seconds,16,PATINA,507,HORIZONTAL_ALIGNMENT_RIGHT)
		y+=height
	var output: String = recipe if idle else job.k
	if output=="":
		return
	y+=17 if key=="armory" else 31
	word(SIDE_R,y,"ЗАГРУЖЕНО" if loaded or active else ("ИЗРАСХОДОВАНО" if ready else "В РЮКЗАКЕ   /   ТРЕБУЕТСЯ"),15,PATINA)
	var enough := ingredients(output,y+16,not idle)
	if active:
		var pct:=clampf(inverse_lerp(job.start,job.finish,game.g.time),0,1)
		tile(Rect2(SIDE_R,685,528,8),LINE)
		tile(Rect2(SIDE_R,685,528*pct,8),HONEY)
		word(SIDE_R,678,"%s    ·    %.1f с"%( [s,maxf(0,job.finish-game.g.time)] ),18,HONEY)
		word(SIDE_R,738,"Можно уйти. Станок закончит работу сам.",17,PATINA)
	elif loaded:
		button("return",SIDE_R,708,205,"Вернуть сырьё")
		button("run",937,708,311,"Запустить    ·    %d с"%w.recipes[output].seconds,1)
	elif ready:
		button("collect",SIDE_R,708,528,"Забрать    ·    "+w.items[output].title,1)
	else:
		button("load",SIDE_R,708,528,"Загрузить материалы" if enough else "Не хватает материалов",1,46,enough)


func info(r):
	button("inspect",SIDE_R,99,250,"Осмотр",2 if not recipe_mode else 0)
	button("book",SIDE_R+263,99,265,"Все рецепты",2 if recipe_mode else 0)
	if not r and not recipe_mode:
		word(SIDE_R,215,"Где найти материалы",25)
		var lines=[
			["01","Пройдите вправо от угольного бункера."],
			["02","Пройдите через мастерскую и склад в вагон 03."],
			["03","На стоянке опустите трап жёлтым рычагом."],
			["04","Спуститесь и откройте ящик клавишей E."],
			["05","Переложите сырьё правой кнопкой мыши."],
			["06","Вернитесь на поезд и поднимите трап."]]
		for i in lines.size():
			word(SIDE_R,286+i*52,lines[i][0],18,HONEY)
			word(SIDE_R+50,286+i*52,lines[i][1],18,FG)
		button("book",SIDE_R,687,528,"Посмотреть рецепты",1)
		return
	var k: String=w.recipes.keys()[book_index] if recipe_mode else r.k
	var spec=w.items[k]
	var box:=Rect2(SIDE_R,166,528,228)
	tile(box,Color("e5d8c7"),LINE)
	for i in 3:
		draw_arc(box.get_center(),63+i*23,0,TAU,64,Color("cdbba6"),1,true)
	draw_texture_rect(preview.get_texture(),Rect2(box.get_center()-Vector2(139,113),Vector2(278,226)),false)
	word(SIDE_R+17,191,spec.category.to_upper(),13,PATINA)
	word(SIDE_R+16,374,"ЛКМ    Вращать",14,PATINA)
	if recipe_mode:
		button("prev",SIDE_R,407,48,"‹")
		button("next",1200,407,48,"›")
		word(SIDE_R+58,436,spec.title,21,HONEY,409,HORIZONTAL_ALIGNMENT_CENTER)
		var rec=w.recipes[k]
		word(SIDE_R,485,"%02d / %d     %s    ·    %d с    ·    %d шт."%[book_index+1,w.recipes.size(),w.cfg.stations[rec.site][0],rec.seconds,rec.qty],17,PATINA)
		ingredients(k,501)
		if rec.needs.size()<5:
			word(SIDE_R,735,"Подойдите к рабочему месту для изготовления.",16,PATINA)
	else:
		word(SIDE_R,439,spec.title,25,HONEY)
		word(SIDE_R,475,"№ %04d   ·   %s   ·   Прочность %d %%"%[r.id,r.state,r.hp],17,FG)
		word(SIDE_R,510,"Масса единицы   %.2f кг     /     В стопке до %d шт."%[w.unit_mass(r),spec.max],17,PATINA)
		word(SIDE_R,558,"СОСТАВ УЗЛА" if r.parts else "ПРИМЕНЕНИЕ",15,PATINA)
		var names: Array=[]
		for part in r.parts:
			names.append(w.items[part.k].title+("  %d %%"%part.hp if k in w.TOOLS or k=="vest" else " ×%d"%part.n))
		if k in w.Rifle.OPTIONS or w.Vest.slot(k) in w.Vest.SLOTS: names.append(spec.desc)
		if names.is_empty():
			for dest in spec.fits:
				names.append(w.items[dest].title)
		if names.is_empty():
			names.append("Склад готовых деталей")
		draw_multiline_string(Folio.font(),Vector2(SIDE_R,591),"   ·   ".join(names),HORIZONTAL_ALIGNMENT_LEFT,524,17,3,FG)
		if k in w.TOOLS or k=="vest":
			var worn:bool=w.data.equipped.get(game.local_id,{}).get(k)==r.id
			var quick:String="1    Достать молот" if k=="hammer" else "2    Достать карабин    ·    Болтов %d / %d"%[r.get("rounds",[]).size(),w.Rifle.capacity(r)]
			if k=="katana": quick="3    Достать катану     ·     ПКМ    Усиленный удар"
			if k=="vest": quick="H   Общий пар Р-160 / автономное питание"
			word(SIDE_R,679,quick if worn else "Закрепите на персонаже для быстрого доступа.",16,MINT)
			button("mount",SIDE_R,702,310,"Снять с крепления" if worn else ("На пояс" if k in ["hammer","katana"] else ("Надеть" if k=="vest" else "На спину")),1)
			button("book",1042,702,206,"К рецепту",2)
		else:
			button("book",SIDE_R,702,528,"К рецепту" if w.recipes.has(k) else "Посмотреть применение",2)


func _draw():
	if not visible or not w.data.bins.has(bag):
		return
	zones.clear()
	tile(Rect2(Vector2.ZERO,size),Color("211813bb"))
	draw_set_transform(origin_pos)
	Folio.paper(self,Rect2(Vector2.ZERO,AREA))
	if overview and portrait:
		equipment_page()
		return
	if modifying and selected():
		draw_mods(selected())
		return
	Folio.band(self,Rect2(0,0,AREA.x,77))
	Folio.leaf(self,Vector2(18,49),.57,Folio.SILVER)
	tile(Rect2(0,77,AREA.x,1),LINE)
	tile(Rect2(647,100,1,653),LINE)
	if key=="": button("overview",600,20,208,"К снаряжению",2,38)
	word(96,49,"Северный ход",22,BG)
	word(270,50,"/     "+("ИНВЕНТАРЬ" if key=="" else ("ПРОИЗВОДСТВО" if w.data.jobs.has(key) else "СНАБЖЕНИЕ")),17,BG)
	button("exit",1112,20,136,"Esc    Закрыть",0,38)
	word(836,46,"Трап открыт" if w.data.deployed else "Поездка продолжается",15,BG)
	grid(bag,SIDE)
	var r=selected()
	detail(r)
	if key=="":
		info(r)
	elif w.data.bins.has(key):
		grid(key,SIDE_R)
		var is_box: bool=w.data.sites[key].kind=="box"
		if is_box:
			word(SIDE_R,515,"Ящик и содержимое    %.1f кг"%(w.cfg.crateMass+w.mass(w.data.bins[key])),20,HONEY)
			word(SIDE_R,555,"Поднимите ящик и отнесите к рабочему месту.",17,PATINA)
			word(SIDE_R,586,"G    Поставить на пол",17,PATINA)
			button("lift",SIDE_R,708,528,"Поднять ящик",2)
		else:
			word(SIDE_R,613,"ПКМ   Быстро переложить стопку",19,HONEY)
			word(SIDE_R,649,"ЛКМ   Выбрать предмет или перетащить в ячейку",17,PATINA)
			word(SIDE_R,682,"R   Повернуть предмет при перетаскивании",17,PATINA)
			word(SIDE_R,715,"– / +   Изменить количество перед переносом",17,PATINA)
	elif w.data.jobs.has(key):
		station()
	elif w.data.sites.has(key):
		var s=w.data.sites[key]
		word(SIDE_R,124,s.title,26)
		if key=="bunker":
			icon("coal",Vector2(973,289),208)
			word(SIDE_R,471,"Тендер    %.1f / %d кг"%[game.g.loco.s.coal,game.g.loco.c.tenderKg],23,HONEY)
			word(SIDE_R,511,"Этот запас нужен и паровозу, и мастерской.",17,FG)
			word(SIDE_R,544,"Для возврата выберите уголь в рюкзаке.",17,PATINA)
			button("one",SIDE_R,705,244,"Взять 1 кг",2)
			button("five",982,705,266,"Взять 5 кг",1)
		else:
			word(SIDE_R,186,"МАТЕРИАЛЫ ПОСЛЕ РАЗБОРКИ",16,PATINA)
			var y:=208
			for k in w.cfg.salvage[key][3]:
				tile(Rect2(SIDE_R,y,528,71),TILE)
				icon(k,Vector2(SIDE_R+42,y+35),74)
				word(SIDE_R+91,y+41,w.items[k].title,20,FG)
				word(SIDE_R,y+41,"× %d"%w.cfg.salvage[key][3][k],20,HONEY,496,HORIZONTAL_ALIGNMENT_RIGHT)
				y+=80
			word(SIDE_R,606,"После разборки объект исчезнет.",17,PATINA)
			button("salvage",SIDE_R,708,528,"Разобрать на сырьё",1)
	var foot: String="ЛКМ    Выбор и перенос      /      R    Поворот      /      ПКМ    Переложить      /      Tab или Esc    Вернуться"
	if game.hud.expiry>Time.get_ticks_msec()*0.001:
		foot=game.hud.note
		tile(Rect2(284,AREA.y-37,728,35),Color("d8bda2"))
	word(0,AREA.y-12,foot,16,HONEY if foot==game.hud.note else PATINA,AREA.x,HORIZONTAL_ALIGNMENT_CENTER)
	if dragged and r:
		icon(r.k,mouse,84)
	else:
		var hover=row_at(bag,SIDE)
		if not hover:
			hover=row_at(key,SIDE_R)
		if hover:
			var desc:String=w.items[hover.k].title+"   ·   %.2f кг"%(w.unit_mass(hover)*hover.n)
			var width:=Folio.font().get_string_size(desc,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x+32
			var x:=clampf(mouse.x+16,0,AREA.x-width)
			tile(Rect2(x,mouse.y+12,width,37),BG,HONEY)
			word(x+16,mouse.y+37,desc,16,FG)


func route(dst,cell):
	var op: String
	if dst==origin:
		op="move" if dst==bag else "arrange"
	else:
		op="store" if dst==key else "fetch"
	game.order(op,key,chosen,"",qty,cell,rotate)


func trigger(action):
	var r=selected()
	if action.begins_with("gear:"):
		open_detail(game.g.battle.equipped(game.g,game.local_id,action.get_slice(":",1)))
		return
	if action.begins_with("select:"):
		recipe=action.get_slice(":",1)
		return
	match action:
		"overview":
			overview=true
			recipe_mode=false
		"health": health_page=not health_page
		"view": open_detail(r)
		"recipes":
			overview=false
			recipe_mode=true
			book_index=0
		"mods": enter_mods()
		"mount": game.order("mount","",chosen)
		"production","service":
			maintenance=action=="service"
			if not maintenance:
				page=0
				recipe=w.recipes.keys().filter(func(k):return w.recipes[k].site==key)[0]
		"page_back","page_next":
			var list=w.recipes.keys().filter(func(k):return w.recipes[k].site==key)
			page=posmod(page+(1 if action=="page_next" else -1),ceili(list.size()/3.0))
			recipe=list[page*3]
		"cycle_part": part_index+=1
		"swap":
			var parts=spares(r)
			if parts:
				game.order(action,key,chosen,"",parts[part_index%parts.size()].id)
		"charge","inspect_seal","remove","test","repair":
			game.order("inspect" if action=="inspect_seal" else action,key,chosen)
		"exit": close()
		"less": qty=maxi(1,qty-1)
		"more": qty=mini(r.n,qty+1)
		"all": qty=r.n
		"split":
			game.order("split","",chosen,"",int(r.n/2) if qty==r.n else qty)
		"drop": game.order("drop","",chosen,"",qty)
		"quick": route(key if origin==bag else bag,-1)
		"peer":
			var nearby: Array=[]
			for id in game.g.players:
				if id!=game.local_id and game.g.players[id].pos.distance_to(game.g.players[game.local_id].pos)<=w.cfg.giveRange:
					nearby.append(id)
			if not nearby.is_empty():
				peer=nearby[(nearby.find(peer)+1)%nearby.size()]
		"give": game.order("give","",chosen,"",qty,-1,false,peer)
		"lift","salvage": game.order(action,key)
		"unpack": game.order(action,key,chosen)
		"load","run","return","collect": game.order(action,key,0,recipe)
		"one","five": game.order("withdraw",key,0,"",1 if action=="one" else 5)
		"deposit": game.order("deposit",key,chosen,"",qty)
		"inspect": recipe_mode=false
		"book":
			overview=false
			recipe_mode=true
			if r:
				var k=r.k if w.recipes.has(r.k) else w.items[r.k].fits[0]
				book_index=w.recipes.keys().find(k)
		"prev","next": book_index=posmod(book_index+(1 if action=="next" else -1),w.recipes.size())


func handle(e):
	if modifying:
		mod_input(e)
		return
	if e is InputEventKey and not e.echo and e.pressed:
		match e.physical_keycode:
			KEY_I, KEY_ESCAPE, KEY_TAB, KEY_E: close()
			KEY_R:
				if selected():
					rotate=not rotate
			KEY_LEFT, KEY_RIGHT:
				if recipe_mode:
					trigger("next" if e.physical_keycode==KEY_RIGHT else "prev")
		return
	if e is InputEventMouse:
		mouse=e.position-origin_pos
	if e is InputEventMouseMotion:
		if pose_drag:
			mannequin.rotation.y+=e.relative.x*.015
		elif turning:
			spin+=e.relative.x*0.022
		elif active_order=="drag" and mouse.distance_to(press)>6:
			dragged=true
		return
	if not e is InputEventMouseButton:
		return
	if not e.pressed:
		if e.button_index==MOUSE_BUTTON_LEFT:
			pose_drag=false
			if dragged and selected():
				for name in [bag,key]:
					var cell:=cell_at(name,SIDE if name==bag and not overview else SIDE_R)
					if cell>=0:
						route(name,cell)
						break
			dragged=false
			turning=false
			active_order=""
		return
	if e.button_index==MOUSE_BUTTON_LEFT:
		for zone in zones:
			if zone[0].has_point(mouse):
				trigger(zone[1])
				return
		if overview and Rect2(162,80,319,497).has_point(mouse):
			pose_drag=true
			return
		if not overview and key=="" and Rect2(SIDE_R,166,528,228).has_point(mouse):
			turning=true
			return
	if overview and health_page: return
	if e.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
		for name in [bag,key]:
			var r=row_at(name,SIDE if name==bag and not overview else SIDE_R)
			if r:
				if r.id!=chosen or origin!=name:
					select_item(name,r.id)
				if e.button_index==MOUSE_BUTTON_RIGHT or e.double_click:
					if w.data.bins.has(key):
						trigger("quick")
					elif key=="":
						open_detail(r)
				else:
					active_order="drag"
					press=mouse
				return



func spares(r):
	if r.k in ["carbine","katana"]: return w.data.bins[bag].filter(func(p):return p.k=="pc80")
	return w.data.bins[bag].filter(func(p):return p.k!="body" and w.recipes[r.k].needs.has(w.Rifle.slot(p.k)))


func service_panel(job):
	var idle:bool=job.phase=="idle"
	var ready:bool=job.phase=="ready"
	var steam:bool=key=="steam"
	var r=selected() if idle else (job.out[0] if ready else job.input[0])
	var pressure:float=game.g.loco.s.pressure
	if steam:
		word(SIDE_R,231,"Магистраль котла    %.2f бар"%pressure,19,MINT if pressure>game.g.loco.c.minBar else BAD)
		word(SIDE_R,265,"ПК-80 и Р-160    /    Снимите резервуар перед заправкой.",16,PATINA)
	else:
		word(SIDE_R,231,"Стенд ПМ-01 и ПК-01",21,HONEY)
		if idle and r and r.k=="vest":
			button("mods",SIDE_R,242,528,"Оснастить ЭЖ-01",1,39)
		elif idle and r and r.k=="katana":
			button("mods",SIDE_R,242,528,"Модифицировать КТ-01",1,39)
		elif idle and r and r.k=="carbine":
			button("mods",SIDE_R,242,528,"Модифицировать ПК-01",1,39)
		else:
			word(SIDE_R,265,"Пробный ход расходует пар и изнашивает механизм.",16,PATINA)
	if not steam and r and r.k=="vest":
			word(SIDE_R,344,"ЭЖ-01    /    %d из 8 модулей"%r.parts.size(),22,HONEY)
			word(SIDE_R,390,"Снимите модуль для ремонта или заправки.",17,PATINA)
			return
	if not r or (steam and r.k not in ["pc80","r160","drive"]) or (not steam and not r.k in w.TOOLS and not r.k in w.cfg.moduleRepair):
		word(SIDE_R,351,"Выберите предмет в рюкзаке",22,FG)
		word(SIDE_R,391,"Резервуар или паровой привод" if steam else "Молот, карабин или сменный модуль",17,PATINA)
		return
	tile(Rect2(SIDE_R,290,528,117),TILE,LINE)
	icon(r.k,Vector2(SIDE_R+65,347),115)
	word(SIDE_R+139,330,w.items[r.k].title,20,HONEY)
	word(SIDE_R+139,362,"№ %04d    /    Прочность %d %%"%[r.id,r.hp],17,FG)
	var tank=w.cartridge(r)
	word(SIDE_R+139,388,r.state,16,PATINA)
	if tank:
		var ratio:float=tank.charge/w.cfg.reservoirs[tank.k]
		word(SIDE_R,447,"Пар    %.1f / %d ед."%[tank.charge,w.cfg.reservoirs[tank.k]],20,FG)
		word(SIDE_R,447,"Герметичность   %d %%"%tank.hp,17,MINT if tank.hp>=w.cfg.sealMinimum else BAD,528,HORIZONTAL_ALIGNMENT_RIGHT)
		tile(Rect2(SIDE_R,465,528,9),LINE)
		tile(Rect2(SIDE_R,465,528*ratio,9),MINT)
		if steam:
			word(SIDE_R,502,"Давление в резервуаре    %.2f бар"%(ratio*game.g.loco.c.nominalBar),16,PATINA)
	elif not steam and r.k in w.TOOLS:
		word(SIDE_R,447,"Нет картриджа ПК-80",19,BAD)
	if not idle:
		word(SIDE_R,551,job.status,24,HONEY)
		if ready:
			button("collect",SIDE_R,708,528,"Забрать изделие",1)
		else:
			var progress:=clampf(inverse_lerp(job.start,job.finish,game.g.time),0,1)
			tile(Rect2(SIDE_R,606,528,8),LINE)
			tile(Rect2(SIDE_R,606,528*progress,8),HONEY)
			word(SIDE_R,658,"Осталось    %.1f с"%maxf(0,job.finish-game.g.time),19,FG)
			word(SIDE_R,738,"Можно уйти. Станок закончит работу сам.",17,PATINA)
		return
	if steam:
		if tank:
			word(SIDE_R,525,"Требуется %.1f кг пара    /    Подача от %.1f бар"%[(w.cfg.reservoirs[tank.k]-tank.charge)*w.cfg.steamPerUnit,game.g.loco.c.minBar],17,FG)
			button("inspect_seal",SIDE_R,561,528,"Проверить герметичность и давление",2)
			button("charge",SIDE_R,708,528,"Установить и заправить",1,43,tank.charge<w.cfg.reservoirs[tank.k])
		button("repair",SIDE_R,623,528,"Ремонт    ·    1 уплотнитель",0,43,r.hp<100)
	elif r.k in w.cfg.moduleRepair:
		var mat=w.cfg.moduleRepair[r.k]
		word(SIDE_R,507,"Для ремонта требуется",18,PATINA)
		word(SIDE_R,544,w.items[mat].title+"  × 1",19,HONEY)
		button("repair",SIDE_R,708,528,"Отремонтировать модуль",1,43,r.hp<100)
	else:
		var list=spares(r)
		if list:
			var part=list[part_index%list.size()]
			var label:String=w.items[part.k].title+"  № %d"%part.id
			button("cycle_part",SIDE_R,501,349,label+("   ›" if list.size()>1 else ""),0)
			if part.k in w.Rifle.OPTIONS: word(SIDE_R,492,w.items[part.k].desc,15,MINT)
			button("swap",1081,501,167,"Установить",2)
		else:
			word(SIDE_R,531,"Для замены нужен запасной ПК-80." if r.k=="carbine" else "Для замены положите запасной модуль в рюкзак.",16,PATINA)
		button("remove",SIDE_R,561,528,"Снять ПК-80",2,43,tank!=null)
		button("repair",SIDE_R,623,528,"Ремонт    ·    1 крепёж",0,43,r.hp<100)
		button("test",SIDE_R,708,528,"Пробный ход    ·    %d ед. пара"%(12 if r.k=="hammer" else 10),1,43,tank!=null)

const SLOTS={"barrel":"Ствол","adjuster":"Паровой блок","butt":"Приклад","foreend":"Цевьё","feed":"Магазин"}
const CARDS=[Vector2(50,119),Vector2(350,119),Vector2(653,119),Vector2(194,491),Vector2(534,491)]
const Blade=preload("res://src/katana.gd")
var sword_mode:=false
var armor_mode:=false
var armor_model
var modifying:=false
var socket:="barrel"
var candidate:=0
var offset_mod:=0
var studio:SubViewport
var pivot:Node3D
var assembly:Node3D
var draft
var zoom:=1.0
var draft_key:=""

func enter_mods():
	if not studio:
		studio=scene(1350,750,.39)
		pivot=Node3D.new()
		studio.add_child(pivot)
	if assembly: assembly.free()
	sword_mode=selected().k=="katana"
	assembly=Blade.build(pivot,"katana") if sword_mode else w.Rifle.build(pivot,"carbine")
	assembly.position=Vector3(-.375,0,0) if sword_mode else Vector3(-.052,-.015,0)
	armor_mode=selected().k=="vest"
	assembly.visible=not armor_mode
	if armor_model: armor_model.visible=false
	modifying=true
	draft_key=""
	socket="front" if armor_mode else ("edge" if sword_mode else "barrel")
	candidate=0
	offset_mod=0
	reset_angle()
	refresh_mods()

func reset_angle():
	pivot.rotation=Vector3(-.12,PI-.32,0) if armor_mode else Vector3(0,PI,0)
	zoom=1.0

func leave_mods():
	modifying=false
	turning=false
	if studio: studio.render_target_update_mode=SubViewport.UPDATE_DISABLED

func compatible():
	if armor_mode: return w.data.bins[bag].filter(func(t):return w.Vest.slot(t.k)==socket)
	return w.data.bins[bag].filter(func(t):return w.Rifle.slot(t.k)==socket)

func fitted(r,s):
	for t in r.parts:
		if w.Rifle.slot(t.k)==s: return t
	return {"id":0,"k":s,"hp":100}

func refresh_mods():
	var r=selected()
	if not r or r.k!=("vest" if armor_mode else ("katana" if sword_mode else "carbine")) or key!="armory" or w.data.jobs.armory.phase!="idle":
		leave_mods()
		return
	var stamp:="%d/%d/%d/%s"%[w.data.revision,chosen,candidate,socket]
	studio.get_camera_3d().size=(.85 if armor_mode else (.71 if sword_mode else .39))/zoom
	studio.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	if draft_key==stamp: return
	draft_key=stamp
	var t=w.by_id(compatible(),candidate)
	if not t: candidate=0
	draft=r.duplicate(true)
	if t:
		draft.parts.erase(w.Vest.part(draft,socket) if armor_mode else fitted(draft,socket))
		draft.parts.append(t)
	if armor_mode:
		if armor_model: armor_model.free()
		armor_model=goods.item(pivot,"vest",Vector3.ZERO,1.0,true,draft)
	elif sword_mode: Blade.fit(assembly,draft)
	else:
		w.Rifle.fit(assembly,draft)

func mod_input(e):
	if e is InputEventKey and e.pressed and not e.echo:
		if e.physical_keycode in [KEY_ESCAPE,KEY_TAB,KEY_E,KEY_I]: leave_mods()
		if e.physical_keycode==KEY_R: reset_angle()
	if e is InputEventMouse: mouse=e.position-origin_pos
	if e is InputEventMouseMotion and turning:
		pivot.rotation.y+=e.relative.x*.012
		pivot.rotation.x=clampf(pivot.rotation.x+e.relative.y*.008,-1.2,1.2)
	if not e is InputEventMouseButton: return
	if not e.pressed:
		turning=false
		return
	if e.button_index==MOUSE_BUTTON_RIGHT:
		candidate=0
		reset_angle()
		return
	if e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		var dir:=1 if e.button_index==MOUSE_BUTTON_WHEEL_UP else -1
		if mouse.x>938: offset_mod=clampi(offset_mod-dir,0,maxi(0,compatible().size()-3))
		else: zoom=clampf(zoom+.1*dir,.7,1.6)
		return
	if e.button_index!=MOUSE_BUTTON_LEFT: return
	for z in zones:
		if not z[0].has_point(mouse): continue
		var cmd:String=z[1]
		if armor_mode and cmd in w.Vest.SLOTS:
			socket=cmd
			candidate=0
			offset_mod=0
			pivot.rotation.y=.35 if cmd in ["rear","rack160","r160"] else PI-.32
		elif cmd=="strip":
			var old=w.Vest.part(selected(),socket)
			if old: game.order("strip_vest",key,chosen,"",old.id)
		elif cmd in SLOTS or cmd in Blade.SLOTS:
			socket=cmd
			candidate=0
			offset_mod=0
		elif cmd=="back": leave_mods()
		elif cmd=="apply":
			if candidate and w.by_id(compatible(),candidate):
				game.order("fit_vest" if armor_mode else "swap",key,chosen,"",candidate)
		elif cmd=="reset": reset_angle()
		else: candidate=int(cmd)
		return
	turning=Rect2(32,90,900,500).has_point(mouse)

func blade_metrics(r):
	var m=Blade.stats(r)
	return [w.unit_mass(r),m.cut,m.power,m.cost,m.cycle,m.reset,m.draw,m.reach]

func metrics(r):
	var c=w.cfg.combat
	return [w.unit_mass(r),w.Rifle.capacity(r),c.flight*(1.25 if w.Rifle.has(r,"barrel_long") else 1.0),
		c.shotCost-(2 if w.Rifle.has(r,"adjuster_eco") else 0),
		c.reload+(.5 if w.Rifle.has(r,"feed_large") else 0.0)-(.35 if w.Rifle.has(r,"foreend_light") else 0.0),
		c.shotDelay+(.12 if w.Rifle.has(r,"barrel_long") else 0.0)+(.15 if w.Rifle.has(r,"adjuster_eco") else 0.0),
		.27 if w.Rifle.has(r,"butt_short") else .41,
		138 if w.Rifle.has(r,"butt_short") else 100]

func draw_mods(r):
	if armor_mode:
		draw_armor(r)
		return
	Folio.band(self,Rect2(0,0,1296,75))
	Folio.leaf(self,Vector2(14,51),.61,Folio.SILVER)
	word(89,49,"КТ-01" if sword_mode else "ПК-01",28,BG)
	word(210,47,"Модификация катаны" if sword_mode else "Модификация карабина",22,BG)
	word(650,47,"№ %04d      ·      Прочность %d %%"%[r.id,r.hp],16,BG)
	button("reset",952,20,136,"R   Сброс вида",0,40)
	button("back",1100,20,164,"Esc   К стенду",2,40)
	var area=Rect2(32,90,900,500)
	tile(area,Color("e7dbca"),LINE)
	for i in 35:
		draw_line(Vector2(57+25*i,91),Vector2(57+25*i,589),Color("725c480c"))
	for i in 19:
		draw_line(Vector2(33,115+25*i),Vector2(931,115+25*i),Color("725c480c"))
	for radius in [116,157]:
		draw_arc(area.get_center(),radius,0,TAU,128,Color("8f77595a"),1,true)
	draw_texture_rect(studio.get_texture(),area,false)
	var index:=0
	var slots=Blade.SLOTS if sword_mode else SLOTS
	for s in slots:
		var pos:Vector2=CARDS[index]
		var rect=Rect2(pos,Vector2(240,70))
		var active:bool=s==socket
		var col:Color=HONEY if active or rect.has_point(mouse) else PATINA
		var mesh=assembly.get_node(NodePath(s))
		var point:Vector2=area.position+studio.get_camera_3d().unproject_position(mesh.to_global(mesh.mesh.get_aabb().get_center()))/1.5
		var edge=pos+Vector2(120,70 if index<3 else 0)
		if area.has_point(point):
			draw_polyline(PackedVector2Array([edge,Vector2(edge.x,lerpf(edge.y,point.y,.42)),point]),col,1.5,true)
			draw_circle(point,5,BG)
			draw_arc(point,5,0,TAU,24,col,2,true)
		var t=fitted(draft,s)
		tile(rect,Color("e0c6a9") if active else BG,col if active or rect.has_point(mouse) else LINE)
		zones.append([rect,s])
		icon(t.k,pos+Vector2(36,35),72)
		word(pos.x+72,pos.y+24,slots[s].to_upper(),13,col)
		word(pos.x+72,pos.y+50,w.items[t.k].title,15,FG,165)
		tile(Rect2(pos.x+1,pos.y+66,238*t.hp/100.0,3),MINT if t.hp>=50 else BAD)
		index+=1
	tile(Rect2(952,90,312,500),Color("e7dac8"),LINE)
	word(972,124,slots[socket],22,HONEY)
	word(972,153,"УСТАНОВЛЕНО",13,PATINA)
	var parts=compatible()
	offset_mod=clampi(offset_mod,0,maxi(0,parts.size()-3))
	word(972,255,"В РЮКЗАКЕ    ·    %d"%parts.size(),13,PATINA)
	if parts.size()>3: word(1142,255,"↕   %d–%d"%[offset_mod+1,offset_mod+3],14,MINT)
	var rows=[fitted(r,socket)]+parts.slice(offset_mod,offset_mod+3)
	for i in rows.size():
		var t=rows[i]
		var y=164 if i==0 else 266+(i-1)*65
		var rect=Rect2(968,y,280,59)
		var uid:int=0 if i==0 else t.id
		var active:bool=candidate==uid
		tile(rect,Color("cfbea2") if active else TILE,HONEY if rect.has_point(mouse) else (MINT if active else LINE))
		zones.append([rect,str(uid)])
		icon(t.k,Vector2(1002,y+30),65)
		word(1036,y+24,w.items[t.k].title,16)
		word(1036,y+46,"%.2f кг    ·    %d %%    ·    № %04d"%[w.items[t.k].kg,t.hp,t.id],13,PATINA)
	if parts.is_empty():
		word(972,301,"Нет совместимых деталей.",16)
		word(972,329,"Изготовьте их в мастерской.",15,PATINA)
	var blocked:bool=socket=="feed" and r.get("rounds",[]).size()>w.Rifle.capacity(draft)
	var hint:String="Сначала израсходуйте лишние болты." if blocked else ("Снятая деталь вернётся в рюкзак." if candidate else "Выберите деталь для примерки.")
	word(968,503,hint,14,BAD if blocked else PATINA)
	button("apply",968,524,280,"Установить",1,49,candidate!=0 and not blocked)
	var base=metrics(r)
	var alt=metrics(draft)
	var labels=["Масса, кг","Магазин, шт.","Болт, м/с","Пар на выстрел","Перезарядка, с","Интервал, с","Извлечение, с","Отдача, %"]
	var limits=[9.,12.,80.,15.,4.,1.2,.6,160.]
	if sword_mode:
		labels=["Масса, кг","Удар","Усиление","Пар за удар","Интервал, с","Возврат, с","Извлечение, с","Дальность, м"]
		limits=[5.,35.,60.,12.,.7,1.3,.6,3.]
		base=blade_metrics(r)
		alt=blade_metrics(draft)
	for i in 8:
		var x:int=32+(i%4)*312
		var y:int=613+(i/4)*66
		var delta:float=alt[i]-base[i]
		var col:Color=PATINA if is_zero_approx(delta) else (MINT if (delta>0)==(i in [1,2] or (sword_mode and i==7)) else BAD)
		word(x,y+21,labels[i],16,PATINA)
		var fmt:String="%.2f" if i in [0,4,5,6] or (sword_mode and i==7) else "%d"
		word(x,y+21,(fmt%base[i]+" → " if not is_zero_approx(delta) else "")+fmt%alt[i],16,col,284,HORIZONTAL_ALIGNMENT_RIGHT)
		tile(Rect2(x,y+35,284,4),LINE)
		tile(Rect2(x,y+35,284*minf(1,alt[i]/limits[i]),4),col)
	var foot="ЛКМ   Вращать модель       /       Колесо   Масштаб       /       ПКМ   Отменить примерку"
	if game.hud.expiry>Time.get_ticks_msec()*.001: foot=game.hud.note
	word(32,775,foot,16,HONEY if candidate else PATINA)

func draw_armor(r):
	Folio.band(self,Rect2(0,0,1296,75))
	Folio.leaf(self,Vector2(14,51),.61,Folio.SILVER)
	word(89,49,"ЭЖ-01     /     Экспедиционный жилет",23,BG)
	word(642,47,"№ %04d    ·    %.2f кг"%[r.id,w.unit_mass(draft)],17,BG)
	button("reset",952,20,136,"R   Сброс вида",0,40)
	button("back",1100,20,164,"Esc   К стенду",2,40)
	tile(Rect2(32,90,900,500),Color("e7dbca"),LINE)
	for i in 35: draw_line(Vector2(57+25*i,91),Vector2(57+25*i,589),Color("725c480c"))
	for i in 19: draw_line(Vector2(33,115+25*i),Vector2(931,115+25*i),Color("725c480c"))
	draw_texture_rect(studio.get_texture(),Rect2(32,90,900,500),false)
	var i:=0
	for s in w.Vest.SLOTS:
		var x:=46 if i<4 else 697
		var y:=111+(i%4)*120
		var t=w.Vest.part(draft,s)
		var rect=Rect2(x,y,220,96)
		tile(rect,Color("d9bfa5") if s==socket else BG,HONEY if s==socket or rect.has_point(mouse) else LINE)
		zones.append([rect,s])
		word(x+14,y+24,w.Vest.SLOTS[s].to_upper(),13,HONEY)
		if t:
			icon(t.k,Vector2(x+34,y+57),62)
			word(x+65,y+52,w.items[t.k].title,15)
			word(x+65,y+76,"%d %%    ·    %.2f кг"%[t.hp,w.items[t.k].kg],14,MINT if t.hp>0 else BAD)
		else: word(x+14,y+62,"Свободно",16,PATINA)
		i+=1
	tile(Rect2(952,90,312,500),TILE,LINE)
	word(970,130,w.Vest.SLOTS[socket],22,HONEY)
	var old=w.Vest.part(r,socket)
	word(970,165,w.items[old.k].title if old else "Нет модуля",17)
	button("strip",968,183,280,"Снять в рюкзак",0,39,old!=null)
	var parts=compatible()
	offset_mod=clampi(offset_mod,0,maxi(0,parts.size()-3))
	word(970,253,"В РЮКЗАКЕ    ·    %d"%parts.size(),14,PATINA)
	if not parts: word(970,295,"Нет подходящих модулей",16,PATINA)
	i=0
	for t in parts.slice(offset_mod,offset_mod+3):
		var y:=270+i*71
		var rect=Rect2(968,y,280,64)
		tile(rect,BG,HONEY if rect.has_point(mouse) or candidate==t.id else LINE)
		zones.append([rect,str(t.id)])
		icon(t.k,Vector2(1002,y+31),62)
		word(1035,y+24,w.items[t.k].title,16)
		word(1035,y+47,"%d %%    ·    № %04d"%[t.hp,t.id],14,MINT)
		i+=1
	button("apply",968,524,280,"Установить",1,49,candidate!=0)
	var tank=w.Vest.part(draft,"r160")
	var ready:bool=w.Vest.shared(w,draft,4)!=null
	word(32,632,"Р-160    /    "+("%.0f из 160"%tank.charge if tank else "нет резервуара"),20,HONEY)
	word(410,632,"Контур готов" if ready else "Нужны рама и заправленный Р-160",17,MINT if ready else BAD)
	word(32,671,"H    Общий пар для оружия и брони    /    Защита поглощает ещё 3 урона за 4 ед. пара",17)
	var item=w.Vest.part(draft,socket)
	word(32,712,w.items[item.k].desc if item else "Выберите деталь в рюкзаке.",17,MINT)
	word(32,771,game.hud.note if game.hud.expiry>Time.get_ticks_msec()*.001 else "ЛКМ   Вращать модель       /       Колесо   Масштаб       /       ПКМ   Отменить примерку",16,PATINA)

var overview:=false
var health_page:=false
var rifle_card:SubViewport
var rifle_stamp:=""
var portrait:SubViewport
var mannequin
var pose_drag:=false

func portrait_update():
	if not portrait:
		portrait=scene(568,904,2.0)
		mannequin=preload("res://src/person.gd").new()
		portrait.add_child(mannequin)
		mannequin.build(game.g.players[game.local_id].slot)
		mannequin.position.y=-.91
		mannequin.rotation.y=PI-.34
		for surface in mannequin.skeleton.get_children():
			if surface is MeshInstance3D:
				for i in surface.mesh.get_surface_count():
					var mat=surface.get_active_material(i)
					if mat is StandardMaterial3D:
						var paper_mat=mat.duplicate()
						var tone=mat.albedo_color.get_luminance()
						paper_mat.albedo_color=Color(tone*1.1,tone,tone*.86)
						surface.set_surface_override_material(i,paper_mat)
	mannequin.sync_equipment(game.local_id,game.cab,w)
	var rifle=game.g.battle.equipped(game.g,game.local_id,"carbine")
	if rifle:
		var stamp:String=str(rifle.id)+w.Rifle.signature(rifle)
		if stamp!=rifle_stamp:
			rifle_stamp=stamp
			if not rifle_card:
				rifle_card=scene(544,188,.247)
				var camera=rifle_card.get_camera_3d()
				camera.position=Vector3(.049,.018,-2)
				camera.rotation.y=PI
				rifle_card.get_child(1).light_energy=.74
			rifle_card.get_child(2).light_energy=.35
			rifle_card.get_child(1).rotation_degrees=Vector3(-35,155,0)
			if rifle_card.has_node("PK"): rifle_card.get_node("PK").free()
			w.Rifle.build(rifle_card,"carbine",rifle)
			rifle_card.render_target_update_mode=SubViewport.UPDATE_ONCE
	portrait.render_target_update_mode=SubViewport.UPDATE_ALWAYS

func open_detail(row):
	if row:
		select_item(bag,row.id)
		overview=false
		recipe_mode=false
		pose_drag=false

func reversed_curve(points):
	var copy=points.duplicate()
	copy.reverse()
	return copy

func equipment_page():
	var id=game.local_id
	var v=w.Vest.worn(w,id)
	var b=game.g.players[id].fight
	var tank=w.Vest.part(v,"r160")
	var steam:float=tank.charge if tank else 0
	var rows=w.data.bins[bag]
	draw_texture_rect(Folio.WINTER,Rect2(0,78,654,491),false,Color(1,1,1,.46))
	Folio.band(self,Rect2(0,0,411,78))
	var curve=PackedVector2Array()
	for j in 49:
		var u=j/48.0
		curve.append(Vector2(410+238*u,75-72*smoothstep(0,1,u)))
	draw_colored_polygon(PackedVector2Array([Vector2(410,0),Vector2(648,0)])+reversed_curve(curve),Folio.WOOD)
	draw_polyline(curve,Folio.SILVER,1.5,true)
	Folio.leaf(self,Vector2(23,55),.91,Folio.SILVER)
	word(146,52,"Снаряжение",37,BG)
	draw_line(Vector2(654,76),Vector2(1260,76),LINE)
	button("health",693,18,161,"Снаряжение" if health_page else "Здоровье",0,41)
	button("recipes",872,18,161,"Рецепты",0,41)
	button("exit",1052,18,195,"Esc    Закрыть",0,41)
	draw_texture_rect(portrait.get_texture(),Rect2(166,82,314,496),false)
	var slots=["collar","front","belt","r160","rack160","pockets"]
	for i in slots.size():
		var side=i>2
		var x=462 if side else 18
		var y=160+122*(i%3)
		var t=w.Vest.part(v,slots[i])
		var area=Rect2(x,y,174,62)
		var point=Vector2(415 if side else 250,[151,225,314,191,252,338][i])
		var edge=Vector2(x if side else x+174,y+55)
		draw_polyline(PackedVector2Array([edge,edge+Vector2(-20 if side else 20,0),point]),PATINA,1,true)
		draw_circle(point,3,BG)
		draw_circle(point,2,HONEY)
		if v:
			zones.append([area,"gear:vest"])
			if area.has_point(mouse): tile(area,Color("f1e8dbbd"),LINE)
		tile(area,Color("f6ead994"))
		if t: icon(t.k,Vector2(x+29,y+27),63)
		word(x+59,y+24,w.Vest.SLOTS[slots[i]],16,FG)
		word(x+59,y+46,("%.0f / 160"%t.charge if t and t.k=="r160" else ("%d %%"%t.hp if t else "—")),14,PATINA)
		draw_line(Vector2(x,y+55),Vector2(x+174,y+55),LINE)
	for i in 3:
		var k=["carbine","hammer","katana"][i]
		var gun=game.g.battle.equipped(game.g,id,k)
		var x=24 if i==0 else 379
		var rect=Rect2(x,585+(53 if i==2 else 0),343 if i==0 else 252,106 if i==0 else 52)
		Folio.band(self,rect)
		word(x+15,rect.position.y+34,["ПК-01","ПМ-01","КТ-01"][i],18,BG)
		if i==0: Folio.leaf(self,Vector2(x+17,659),.51,Folio.SILVER)
		if gun:
			zones.append([rect,"gear:"+k])
			if i==0 and rifle_card:
				draw_texture_rect(rifle_card.get_texture(),Rect2(x+79,592,258,89),false,Color(1.05,1.04,1.02))
			else: icon(k,Vector2(x+165,rect.position.y+25),61 if i==1 else 112)
			if rect.has_point(mouse): draw_rect(rect,Folio.SILVER,false,2)
		else: word(x+95,rect.position.y+34,"Свободно",18,Folio.SILVER)
	if health_page:
		word(706,129,"Состояние экипировки",29)
		var i=0
		for s in w.Vest.SLOTS:
			var t=w.Vest.part(v,s)
			var y=191+55*i
			word(708,y,w.Vest.SLOTS[s],18)
			word(874,y,w.items[t.k].title if t else "—",17,PATINA)
			word(1140,y,"%d %%"%t.hp if t else "—",17,FG)
			tile(Rect2(708,y+10,530,2),LINE)
			i+=1
		word(706,659,"Скорость   %.2f м/с    ·    Масса   %.1f кг"%[w.speed(id),w.total_weight(id)],18)
	else:
		grid(bag,SIDE_R)
		var r=selected()
		if not r:
			word(SIDE_R,610,"Рюкзак пуст",21)
			word(SIDE_R,647,"Запасы находятся на стеллажах в вагоне 02.",17,PATINA)
		if r:
			word(SIDE_R,609,w.items[r.k].title,21)
			word(1070,609,"%.2f кг"%w.unit_mass(r),16,PATINA,181,HORIZONTAL_ALIGNMENT_RIGHT)
			button("view",SIDE_R,634,234,"Осмотреть",1)
			if r.k in ["hammer","carbine","vest","katana"]:
				var on=w.data.equipped.get(id,{}).get(r.k)==r.id
				button("mount",970,634,290,"Снять" if on else "Экипировать",2)
			else: button("book",970,634,290,"К рецепту",2)
	Folio.band(self,Rect2(0,709,1296,89))
	var armor=0
	for s in ["front","rear","pads","collar"]:
		var t=w.Vest.part(v,s)
		if t: armor+=t.hp
	var values=[b.life,b.get("stamina",100),armor/4.0]
	for i in 3:
		var x=31+i*282
		word(x,749,["Здоровье","Выносливость","Броня"][i],20,BG)
		word(x+185,749,"%d"%values[i],20,BG, 50,HORIZONTAL_ALIGNMENT_RIGHT)
		tile(Rect2(x,764,235,6),PATINA,Folio.SILVER)
		tile(Rect2(x,764,2.35*values[i],6),BG)
	Folio.gauge(self,Vector2(929,752),35,steam/160.)
	word(988,761,"Пар    %d / 160"%steam,22,BG)
	Folio.leaf(self,Vector2(1190,772),.86,Folio.SILVER)
	if dragged and selected(): icon(selected().k,mouse,84)
	if game.hud.expiry>Time.get_ticks_msec()*.001:
		tile(Rect2(190,677,916,31),BG,LINE)
		word(190,699,game.hud.note,16,HONEY,916,HORIZONTAL_ALIGNMENT_CENTER)
