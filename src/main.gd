extends Node3D
const Crew = preload("res://src/crew.gd")
const Cab = preload("res://src/cab.gd")
const Person = preload("res://src/person.gd")
const World = preload("res://src/world.gd")
const Sound = preload("res://src/sound.gd")
const Hud = preload("res://src/hud.gd")
const PORT = 24704

var g = Crew.new()
var authority := true
var online := false
var dedicated := false
var local_id := 1
var network_status := "Одиночная поездка"
var address := "127.0.0.1"
var packet_tick := 0
var people := {}
var tools_view
var cab
var world
var audio
var hud
var cam: Camera3D
var yaw := 0.0
var pitch := -0.325
var first := false
var exterior := false
var zoom := false
var focus := ""
var held := ""
var seq := 0
var source_button := 0
var waiting := 0.0
var wanted_delta := 0.0
var movement := Vector2.ZERO
var menu := false
var help := false
var chart := false
var order_index := 1
var fire_zone := -1
var connected := true
var test_mode := false
var graphics := true
var capture_mode := false
var mouse_ready := false
var packets_received := 0
var last_frame_time := -1.0
var config_ready := true
var runner
var quitting := false
var journal
var save_elapsed := 0.0
var sensitivity:=1.0
var prefs=ConfigFile.new()
const Options=preload("res://src/options.gd")


func _ready():
	var args = OS.get_cmdline_user_args()
	if "--capture" in args or "--titlecheck" in args:
		get_tree().root.set_flag(Window.FLAG_NO_FOCUS, true)
	var options=get_tree().root.get_meta("departure",{})
	get_tree().root.set_meta("departure",{})
	prefs.load("user://preferences.cfg")
	sensitivity=0.25+1.5*prefs.get_value("game","sens",0.5)
	dedicated = "--server" in args
	graphics = DisplayServer.get_name() != "headless" and not dedicated
	test_mode = "--verify" in args
	capture_mode = capture_mode or test_mode or "--titlecheck" in args or "--capture" in args
	multiplayer.peer_connected.connect(peer_joined)
	multiplayer.peer_disconnected.connect(peer_left)
	multiplayer.connected_to_server.connect(on_connected)
	multiplayer.connection_failed.connect(on_lost)
	multiplayer.server_disconnected.connect(on_lost)
	g.rejected.connect(reject)
	g.loco.sound.connect(noise)
	if not dedicated:
		g.join(1)
	var slot := "server_regions" if dedicated else "host_regions"
	slot=options.get("slot",slot)
	var persist:bool = (graphics or dedicated) and not test_mode and (not capture_mode or "--titlecheck" in args) and not "--nosave" in args and not options.has("join")
	for arg in args:
		if arg.begins_with("--join="):
			persist=false
		if arg.begins_with("--world=") and arg.trim_prefix("--world=").is_valid_identifier():
			slot+="_"+arg.trim_prefix("--world=")
	if persist:
		journal=preload("res://src/journal.gd").new(slot)
		if journal.claim() and journal.restore(g) and not dedicated:
			yaw=g.players[1].yaw
			pitch=g.players[1].pitch
		print("WORLD ",journal.path," ",journal.status," time=",g.time)
	if (options.get("cold",false) or "--cold" in args) and (not journal or journal.status=="") and not options.has("join"):
		g.cold_start()
		if not dedicated:
			pitch=g.players[1].pitch
			first=true
	order_index=g.loco.s.order
	if graphics or (test_mode and not dedicated):
		cab = Cab.new()
		add_child(cab)
		cab.build(g)
		if graphics:
			tools_view=preload("res://src/wrench_view.gd").new()
			cab.add_child(tools_view)
	if graphics:
		get_tree().auto_accept_quit = false
		world = World.new()
		add_child(world)
		world.build()
		cam = Camera3D.new()
		add_child(cam)
		cam.near = 0.034
		get_viewport().size_changed.connect(resize_video)
		apply_options()
		cam.current = true
		hud = Hud.new()
		add_child(hud)
		hud.build(self)
		audio = Sound.new()
		add_child(audio)
		audio.build(g)
		if journal and journal.status!="":
			message(journal.status)
		if not capture_mode:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		get_tree().create_timer(0.25).timeout.connect(func(): mouse_ready = true)
	if dedicated or "--host" in args or options.get("host",false):
		host()
	if options.has("join"):
		join_game(options.join)
		if not online:
			set_menu(true)
	for arg in args:
		if arg.begins_with("--join="):
			join_game(arg.trim_prefix("--join="))
	if test_mode:
		runner = load("res://tests/network.gd").new()
		runner.run(self, args)
	if "--capture" in args:
		runner = load("res://tests/capture.gd").new()
		runner.run(self)


func peer_joined(id):
	if not authority:
		return
	g.join(id)
	send_config.rpc_id(id, g.loco.c)
	full_state.rpc_id(id, g.snapshot())
	message("Игрок присоединился")


func peer_left(id):
	if authority:
		g.leave(id)


func host():
	if online:
		return
	var peer = ENetMultiplayerPeer.new()
	var result = peer.create_server(PORT, 12)
	if result != OK:
		message("Порт %d занят" % PORT)
		return
	multiplayer.multiplayer_peer = peer
	authority = true
	online = true
	connected = true
	network_status = "Сервер"
	print("HOST READY ", PORT)


func join_game(ip: String):
	if online and authority:
		return
	if ip.strip_edges() == "":
		return
	address = ip.strip_edges()
	var peer = ENetMultiplayerPeer.new()
	var result = peer.create_client(address, PORT)
	if result != OK:
		message("Не удалось открыть соединение")
		return
	if authority and journal:
		save_world(false)
		journal.release()
	authority = false
	connected = false
	config_ready = false
	last_frame_time = -1.0
	online = true
	held = ""
	multiplayer.multiplayer_peer = peer
	local_id = peer.get_unique_id()
	network_status = "Соединение…"


func on_connected():
	local_id = multiplayer.get_unique_id()
	network_status = "В сети"
	connected = true
	print("CONNECTED ", local_id)


func on_lost():
	connected = false
	online = false
	network_status = "Связь потеряна"
	held = ""
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	if graphics:
		set_menu(true)
	message("Связь потеряна. Можно подключиться повторно.")


@rpc("authority", "call_remote", "reliable")
func send_config(config: Dictionary):
	var changed: bool = g.loco.c != config
	g.loco.c = config
	if changed and cab:
		cab.queue_free()
		cab = Cab.new()
		add_child(cab)
		cab.build(g)
		if graphics:
			tools_view=preload("res://src/wrench_view.gd").new()
			cab.add_child(tools_view)
		if graphics: cab.set_eco(Options.eco(prefs))
	config_ready = true


@rpc("authority", "call_remote", "reliable")
func full_state(data: Array):
	receive_snapshot(data)


@rpc("authority", "call_remote", "unreliable_ordered", 1)
func frame_state(packet: PackedByteArray):
	var data=g.decode_frame(packet)
	if not data.is_empty():
		receive_snapshot(data)


func receive_snapshot(data: Array):
	if authority or data[5] <= last_frame_time:
		return
	var first_snapshot:=last_frame_time<0.
	last_frame_time = data[5]
	g.apply(data)
	if first_snapshot and g.players.has(local_id):
		yaw=g.players[local_id].yaw
		pitch=g.players[local_id].pitch
		order_index=g.loco.s.order
	packets_received += 1


@rpc("any_peer", "call_remote", "unreliable_ordered", 2)
func move_input(vec: Vector2, angle: float, tilt: float, sprint:bool):
	if authority:
		g.walk(multiplayer.get_remote_sender_id(), vec, angle, tilt,sprint)


@rpc("any_peer", "call_remote", "reliable")
func action(op: String, key: String, serial: int, value: float):
	if authority:
		accept_action(multiplayer.get_remote_sender_id(), op, key, serial, value)


func accept_action(id, op, key, serial, value):
	if not is_finite(value) or not g.players.has(id) or key.length() > 30 or serial < 0:
		return
	if op in ["take","reprint","fold","pocket","pin","reply","quick"]:
		g.paper(id,op,serial,Crew.PRINTERS.find(key),int(value))
		return
	if g.players[id].reading: return
	match op:
		"take_tool","slot","throw_tool":
			Crew.Kit.action(g,id,op,int(value))
		"begin":
			g.start(id, key, int(clampf(value, 0, 13)), serial)
		"change":
			g.adjust(id, serial, value)
		"end":
			g.release(id, serial)
		"switch":
			g.Rail.toggle(g,id)
		"climb":
			Crew.Ark.climb(g,id)
		"drop":
			if g.players[id].use == "":
				g.drop(id)


func reading()->bool:
	return connected and g.players.has(local_id) and g.players[local_id].reading

func handle_sheet(op:String,station:int=-1,choice:int=0):
	if not connected or not g.players.has(local_id): return
	stop_grab()
	var ticket:int=g.loco.s.ticket
	if reading() and not g.players[local_id].note.is_empty():
		var copy:Array=g.players[local_id].note
		ticket=copy[0]
		station=copy[2]
	var key= Crew.PRINTERS[station] if station>=0 and station<3 else ""
	if authority:
		accept_action(local_id,op,key,ticket,choice)
	else:
		action.rpc_id(1,op,key,ticket,float(choice))

func send(op: String, key := "", value := 0.0):
	if not connected:
		return
	if authority:
		accept_action(local_id, op, key, seq, value)
	else:
		action.rpc_id(1, op, key, seq, value)


func reject(id, reason):
	if id == local_id:
		message(reason)
	elif online:
		show_message.rpc_id(id, reason)


@rpc("authority", "call_remote", "reliable")
func show_message(txt: String):
	message(txt)


func message(txt):
	if hud:
		hud.notice(txt)


func noise(kind, key):
	if audio:
		audio.effect(kind, key)
	if online and authority:
		play_sound.rpc(kind, key)


@rpc("authority", "call_remote", "reliable")
func play_sound(kind: String, key: String):
	if audio:
		audio.effect(kind, key)


func _physics_process(dt):
	if (menu and not online) or quitting:
		return
	packet_tick += 1
	if not dedicated and connected and not test_mode:
		movement = Vector2.ZERO
		if (
			graphics
			and not menu
			and not help
			and not chart
			and not reading()
			and not exterior
			and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
		):
			movement = (
				Vector2(float(key(KEY_D)) - float(key(KEY_A)), float(key(KEY_S)) - float(key(KEY_W)))
				. limit_length()
			)
			if held in Crew.ANALOG:
				wanted_delta += (
					(float(key(KEY_UP)) - float(key(KEY_DOWN))) * dt * (12 if key(KEY_SHIFT) else 55)
				)
		if authority:
			g.walk(1, movement, yaw, pitch,key(KEY_SHIFT))
		elif packet_tick % 2 == 0:
			move_input.rpc_id(1, movement, yaw, pitch,key(KEY_SHIFT))
		if absf(wanted_delta) > 0.001:
			send("change", "", wanted_delta)
			wanted_delta = 0.0
	if authority:
		g.step(dt)
		if journal and journal.enabled and not quitting:
			save_elapsed+=dt
			if save_elapsed>=30:
				save_world(false)
		if online and packet_tick % 3 == 0 and multiplayer.get_peers().size() > 0:
			var packet := g.encode_frame()
			for client in multiplayer.get_peers():
				var connection=multiplayer.multiplayer_peer.get_peer(client)
				if not connection or connection.get_state()!=ENetPacketPeer.STATE_CONNECTED:
					continue
				frame_state.rpc_id(client,packet)


func key(code):
	return Input.is_physical_key_pressed(code)


func resize_video():
	Options.apply_video(prefs,get_viewport())

func apply_options():
	Options.audio(prefs)
	var metres=Options.distance(Options.get_amount(prefs,"distance"))
	resize_video()
	var low=Options.eco(prefs)
	cam.far=2050. if low else metres
	world.quality(low)
	cab.set_eco(low)
	world.view_radius=int(metres/128.)
	world.next_refresh=0.

func set_menu(value):
	menu = value
	chart = false
	help = false
	stop_grab()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if value or capture_mode else Input.MOUSE_MODE_CAPTURED
	hud.show_menu(value)


func open_chart():
	stop_grab()
	zoom = false
	chart = true

func post_control(k:String):
	if not g.at_post(local_id,k):
		message("Подойдите к пульту в рубке" if k in ["purge","telegraph"] else "Подойдите к топке")
		return
	stop_grab()
	seq+=1
	send("begin",k,order_index if k=="telegraph" else 0)

func grab(button, mode := 0):
	if focus.begins_with("wrench"): return
	if focus in Crew.PRINTERS:
		var station=Crew.PRINTERS.find(focus)
		handle_sheet("take" if g.loco.s.trays[station]!=0 else "reprint",station)
		return
	if focus == "rail_plan":
		open_chart()
		return
	if focus == "" or focus in Crew.READ_ONLY or not g.reachable(local_id, focus):
		return
	if held != "":
		stop_grab()
	seq += 1
	held = focus
	source_button = button
	waiting = 0.22
	if focus=="fire": mode=1+fire_zone+(7 if button==4 else 0)
	send("begin", focus, mode)
	if focus in Crew.INSTANT:
		held = ""


func stop_grab():
	if held != "":
		if absf(wanted_delta) > 0:
			send("change", "", wanted_delta)
		send("end")
	held = ""
	wanted_delta = 0
	zoom = false


func _notification(what):
	if what == NOTIFICATION_WM_CLOSE_REQUEST and (graphics or dedicated):
		shutdown()
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and graphics and hud:
		stop_grab()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func save_world(notify_user:=true):
	save_elapsed=0
	if not authority or not journal:
		if notify_user:
			message("Мир сохраняется на сервере")
		return
	if not journal.enabled:
		if notify_user:
			message(journal.status)
		return
	if journal.save(g):
		if notify_user:
			message("Мир сохранён")
	else:
		message("Не удалось сохранить мир")
		printerr("Save failed ",journal.path)


func _exit_tree():
	if not quitting and journal and authority:
		save_world(false)
	if journal:
		journal.release()


func return_to_title():
	if quitting: return
	if authority and journal and journal.enabled and not journal.save(g):
		message("Не удалось записать поездку")
		return
	quitting=true
	if journal: journal.release()
	if audio: audio.shutdown()
	if online:
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer=OfflineMultiplayerPeer.new()
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	get_tree().change_scene_to_file.call_deferred("res://src/title.tscn")


func shutdown():
	if quitting:
		return
	quitting = true
	if journal and authority:
		save_world(false)
	if audio:
		audio.shutdown()
		await get_tree().create_timer(0.18).timeout
	get_tree().quit()


func _input(e):
	if not graphics or not hud or capture_mode:
		return
	if e is InputEventKey and not e.echo and e.pressed and e.physical_keycode==KEY_F5:
		save_world()
		return
	if not menu and reading():
		if e is InputEventKey and not e.echo and e.pressed:
			match e.physical_keycode:
				KEY_N,KEY_E,KEY_ESCAPE: handle_sheet("fold")
				KEY_X: handle_sheet("pin")
				KEY_1,KEY_2,KEY_3: handle_sheet("reply",-1,e.physical_keycode-KEY_1+1)
				KEY_Y: handle_sheet("reply",-1,1)
			get_viewport().set_input_as_handled()
		return
	if chart:
		if e is InputEventKey and e.pressed and not e.echo:
			if e.physical_keycode in [KEY_M, KEY_ESCAPE, KEY_E]:
				chart = false
			elif e.physical_keycode == KEY_J:
				send("switch")
		return
	if e is InputEventKey and not e.echo and e.pressed and e.keycode == KEY_ESCAPE:
		if menu and hud.options_panel.visible:
			hud.settings_page(false)
		elif help:
			help = false
		else:
			set_menu(not menu)
		get_viewport().set_input_as_handled()
		return
	if menu or not connected:
		return
	if e is InputEventKey and not e.echo and e.pressed:
		match e.physical_keycode:
			KEY_N:
				if not help and not exterior: handle_sheet("pocket")
				return
			KEY_M:
				if not help and g.players.has(local_id):
					open_chart()
				return
			KEY_P,KEY_T,KEY_Y,KEY_R:
				if help or exterior or not g.players.has(local_id): return
				match e.physical_keycode:
					KEY_P: post_control("purge")
					KEY_R: post_control("ignite")
					KEY_T:
						if g.at_post(local_id,"telegraph"):
							order_index=posmod(order_index+(-1 if e.shift_pressed else 1),Crew.ORDERS.size())
						else: message("Приказ выбирают в рубке")
					KEY_Y:
						var station=g.post(local_id)
						if station==0: post_control("telegraph")
						elif station>0: handle_sheet("quick",station)
						else: message("Воспользуйтесь телеграфом на одном из трёх постов")
				return
			KEY_B:
				if not help and not exterior and held=="":
					if g.reachable(local_id,"headlight"):
						seq+=1
						send("begin","headlight",0)
					else: message("Прожектор включается с пульта в рубке")
				return
			KEY_L: send("climb")
			KEY_J: send("switch")
			KEY_F1:
				stop_grab()
				help = not help
			KEY_F2:
				set_menu(true)
			KEY_V:
				first = not first
				exterior = false
			KEY_C:
				stop_grab()
				exterior = not exterior
	if help:
		return
	if (
		e is InputEventMouseButton
		and e.button_index == MOUSE_BUTTON_LEFT
		and e.pressed
		and not capture_mode
		and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED
	):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		return
	if e is InputEventMouseMotion:
		if not mouse_ready or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			return
		if held in Crew.ANALOG:
			wanted_delta += (
				(-e.relative.y + (e.relative.x if held == "injector" else 0.0))
				* (0.05 if key(KEY_SHIFT) else 0.35)
			)
		else:
			var sens := (0.0012 if zoom else 0.0028)*sensitivity
			yaw = wrapf(yaw - e.relative.x * sens, -PI, PI)
			pitch = clampf(pitch - e.relative.y * sens, -1.34, 1.21)
	if exterior:
		return
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_RIGHT:
			zoom = e.pressed
		if e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				grab(1)
			elif source_button == 1:
				stop_grab()
		if (
			e.pressed
			and held in Crew.ANALOG
			and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]
		):
			wanted_delta += (
				(1 if e.button_index == MOUSE_BUTTON_WHEEL_UP else -1) * (1 if key(KEY_SHIFT) else 3)
			)
	if e is InputEventKey and not e.echo:
		if e.pressed and held=="" and g.players.has(local_id):
			var player=g.players[local_id]
			if e.physical_keycode==KEY_Q:
				if Crew.Kit.held(player)>=0: send("throw_tool")
				elif focus.begins_with("wrench"): send("take_tool","",int(focus.trim_prefix("wrench")))
				else: message("Наведитесь на ключ. Ищите на полу у входа в вагон 01")
				return
			var digit=e.physical_keycode-KEY_0
			var tool=player.loose>=0 or player.equipped>=0
			if digit>=0 and digit<=6 and g.at_post(local_id,"ignite") and (digit==0 or digit>=4 or (not tool and (focus=="fire" or g.bucket.owner==local_id))):
				fire_zone=digit-1
				return
			if digit>=1 and digit<=3 and (focus!="whistle" or tool):
				send("slot","",digit-1)
				return
		if e.physical_keycode == KEY_F:
			if e.pressed and focus=="fire": grab(4)
			elif not e.pressed and source_button==4: stop_grab()
		if e.physical_keycode == KEY_E:
			if e.pressed:
				grab(2)
			elif source_button == 2:
				stop_grab()
		if e.pressed and e.physical_keycode == KEY_G:
			send("drop")
		if e.pressed and focus == "whistle" and e.physical_keycode in [KEY_1, KEY_2, KEY_3]:
			grab(3, e.physical_keycode - KEY_1)


func camera_pose(p, dt):
	var eye: Vector3 = p.pos + Vector3.UP * 1.638
	cam.rotation = Vector3(pitch, yaw, 0)
	var pov:bool=first or zoom or held in Crew.ANALOG
	if p.pos.z > 3.78 and p.pos.z < 27.4 and absf(sin(yaw))>0.67:
		pov=true
	var goal_fov := 51.0 if zoom else 72.0
	cam.fov = lerpf(cam.fov, goal_fov, 1 - exp(-dt * 12))
	if not exterior and (p.pos.y>.001 or absf(p.pos.x)>1.72): pov=true
	if exterior:
		cam.position = p.pos + Vector3(0, 6.4, 19.5).rotated(Vector3.UP, yaw + 1.18)
		cam.position.y += pitch * 4
		cam.look_at(p.pos + Vector3(0, 1.65, -2.3))
		return false
	if pov:
		cam.position = eye + (-cam.basis.z) * 0.064
		if held in Crew.ANALOG:
			cam.look_at(g.points[held] if held in ["injector","generator","pump","compressor","divider"] else cab.aim(held), Vector3.UP)
		return true
	var boom: Vector3 = Vector3(0.54, 0.398, 1.59).rotated(Vector3.UP, yaw)
	if p.pos.z > 3.78 and p.pos.z < 27.4:
		boom=Vector3(0.346,0.31,1.21).rotated(Vector3.UP,yaw)
	boom.y += sin(-pitch) * 0.477
	var limit := 1.0
	var back := 3.51 if p.pos.x > 0.67 else 2.45
	if p.pos.z >= 2.41:
		back = 999
	if p.pos.z >= 3.8 and p.pos.z < 27.4:
		back = 27.49
		if eye.z + boom.z < 3.82 and eye.x + boom.x < 0.75:
			limit=minf(limit,(eye.z-3.74)/maxf(0.01,-boom.z))
		if absf(eye.x+boom.x)>1.12 and (eye.z+boom.z)>4.69:
			limit=minf(limit,(1.13-absf(eye.x))/maxf(0.001,absf(boom.x)))
	for pair in [
		[1.89 - eye.x, boom.x], [1.89 + eye.x, -boom.x], [back - eye.z, boom.z], [eye.z + 0.65, -boom.z]
	]:
		if pair[1] > 0.001:
			limit = minf(limit, pair[0] / pair[1])
	if limit < 0.44:
		cam.position = eye
		return true
	cam.position = eye + boom * limit
	return false


func select_focus():
	if exterior or menu or help or chart or reading():
		return ""
	if held != "":
		return held
	if Hud.Chart.at_table(g.players[local_id].pos):
		var ray:Vector3 = -cam.basis.z
		if ray.y < -.05:
			var pt:Vector3 = cam.position + ray*((4.127-cam.position.y)/ray.y)
			if absf(absf(pt.x)-1.61)<.43 and absf(pt.z-5.71)<1.12:
				return "rail_plan"
	var best := ""
	var best_angle := 0.119
	for k in g.points:
		if (
			k == "valve"
			or (k == "bucket" and g.bucket.owner != 0)
			or (k == "fire" and g.loco.s.door < 0.99)
		):
			continue
		var at:Vector3=g.players[local_id].pos
		if (k=="joint" or k.begins_with("wrench")) and not g.reachable(local_id,k): continue
		if Crew.POINTS.has(k) and (Crew.POINTS[k].y>=Crew.Ark.U)!=(at.y>=3.): continue
		if at.y>=3. and not g.reachable(local_id,k) and not g.at_post(local_id,k): continue
		var point: Vector3 = cab.aim(k)
		var d := point - cam.position
		if d.length() > 5.45 or d.length() < 0.061:
			continue
		if k in Crew.PRINTERS:
			if not g.at_post(local_id,k): continue
			# Hit the face of the printer, including the emerging sheet.
			var normal:Vector3=[Vector3.RIGHT,Vector3.BACK,Vector3.LEFT][Crew.PRINTERS.find(k)]
			var ray:Vector3=-cam.basis.z
			var dot=normal.dot(ray)
			if dot<-.05:
				var depth=d.dot(normal)/dot
				var offset=ray*depth-d
				if depth>0. and depth<4.2 and absf(offset.y)<.39 and absf(offset.dot(Vector3.UP.cross(normal)))<.354:
					return k
			continue
		var angle := (-cam.basis.z).angle_to(d)
		if k in ["injector","generator","pump","compressor","divider"]:
			angle = minf(angle, (-cam.basis.z).angle_to(g.points[k] - cam.position))
		if k == "door" and g.loco.s.door < 0.2:
			angle = minf(angle, (-cam.basis.z).angle_to(Vector3(0, 0.9, -0.97) - cam.position))
		if angle < best_angle:
			best_angle = angle
			best = k
	return best


var route_view=preload("res://src/route_view.gd").new()

func _process(dt):
	route_view.restore()
	if not cab or not connected or not g.players.has(local_id) or not config_ready:
		return
	var p = g.players[local_id]
	waiting -= dt
	if waiting <= 0 and held != "" and p.use != held:
		held = ""
	var pov = camera_pose(p, dt) if graphics else false
	cab.observer_pos=p.pos
	cab.update(g, dt)
	if graphics:
		world.follow(self)
		world.update(g, dt)
	for id in g.players:
		if not people.has(id):
			var actor = Person.new()
			add_child(actor)
			actor.build(g.players[id].slot)
			people[id] = actor
		people[id].animate(id, g.players[id], cab, g, id == local_id and pov, dt)
	for id in people.keys():
		if not g.players.has(id):
			people[id].queue_free()
			people.erase(id)
	if not graphics:
		return
	focus = select_focus()
	route_view.project(self)
	tools_view.update(self,dt)
	audio.update(dt,route_view)
	hud.queue_redraw()
