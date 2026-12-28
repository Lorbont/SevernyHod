extends Node3D
const Crew = preload("res://src/crew.gd")
const Cab = preload("res://src/cab.gd")
const Person = preload("res://src/person.gd")
const Showcase = preload("res://src/player/showcase.gd")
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
var cab
var world
var audio
var hud
var showcase
var inventory
var cam: Camera3D
var yaw := -0.111
var pitch := -0.293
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
var stock_revision := -1
var stock_seq := 0
var journal
var save_elapsed := 0.0
var sensitivity:=1.0


func _ready():
	var args = OS.get_cmdline_user_args()
	var options=get_tree().root.get_meta("departure",{})
	get_tree().root.set_meta("departure",{})
	var prefs=ConfigFile.new()
	prefs.load("user://preferences.cfg")
	sensitivity=0.25+1.5*prefs.get_value("game","sens",0.5)
	dedicated = "--server" in args
	graphics = DisplayServer.get_name() != "headless" and not dedicated
	test_mode = "--verify" in args
	capture_mode = capture_mode or test_mode or "--titlecheck" in args or "--capture" in args or "--warehouse" in args or "--fieldtest" in args or "--battlecheck" in args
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
	var persist:bool = (graphics or dedicated) and not test_mode and not capture_mode and not "--nosave" in args and not options.has("join")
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
		if options.get("starter",false) and journal.enabled and journal.status=="":
			g.battle.kit(g.stock,1)
			g.stock.Vest.kit(g.stock,1)
			g.battle.Blade.kit(g.stock,1)
			g.players[1].pos=Vector3(0.55,0,22.58)
			yaw=-PI/2
			pitch=-0.42
	if graphics or (test_mode and not dedicated and not "--supply" in args):
		cab = Cab.new()
		add_child(cab)
		cab.build(g)
	if graphics:
		get_tree().auto_accept_quit = false
		world = World.new()
		add_child(world)
		world.build()
		cam = Camera3D.new()
		add_child(cam)
		cam.near = 0.034
		cam.far = 340
		cam.current = true
		hud = Hud.new()
		add_child(hud)
		hud.build(self)
		inventory = preload("res://src/inventory.gd").new()
		add_child(inventory)
		inventory.build(self)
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
		runner = load("res://tests/battle_net.gd" if "--combat" in args else ("res://tests/supply_net.gd" if "--supply" in args else "res://tests/network.gd")).new()
		runner.run(self, args)
	if "--capture" in args:
		runner = load("res://tests/capture.gd").new()
		runner.run(self)
	if "--warehouse" in args:
		runner = load("res://tests/warehouse.gd").new()
		runner.run(self)
	if "--fieldtest" in args and graphics:
		runner = load("res://tests/field_capture.gd").new()
		runner.run(self)
	if "--battlecheck" in args and graphics:
		runner=load("res://tests/battle_capture.gd").new()
		runner.run(self)


func peer_joined(id):
	if not authority:
		return
	g.join(id)
	send_config.rpc_id(id, g.loco.c, g.stock.cfg)
	warehouse.rpc_id(id,g.stock.data)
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
		close_showcase()
		inventory.hide()
		set_menu(true)
	message("Связь потеряна. Можно подключиться повторно.")


@rpc("authority", "call_remote", "reliable")
func send_config(config: Dictionary, production: Dictionary):
	var changed: bool = g.loco.c != config
	g.loco.c = config
	g.stock.setup(production)
	if changed and cab:
		cab.queue_free()
		cab = Cab.new()
		add_child(cab)
		cab.build(g)
	config_ready = true


@rpc("authority","call_remote","reliable")
func warehouse(state: Dictionary):
	g.stock.data = state
	g.rebuild()


@rpc("any_peer","call_remote","reliable")
func inventory_action(serial: int, op: String, keyname: String, number: int, recipe: String, n: int, cell: int, rot: bool, peer: int, version: int):
	if authority and op.length() < 24 and keyname.length() < 40 and recipe.length() < 32:
		g.stock.command(g,multiplayer.get_remote_sender_id(),serial,op,keyname,number,recipe,n,cell,rot,peer,version)


func order(op: String, target := "", number := 0, recipe := "", n := 1, cell := -1, rot := false, peer := 0) -> bool:
	if not connected:
		return false
	stock_seq += 1
	var ver: int = g.stock.data.jobs.get(target,{}).get("v",0)
	if authority:
		return g.stock.command(g,local_id,stock_seq,op,target,number,recipe,n,cell,rot,peer,ver)
	inventory_action.rpc_id(1,stock_seq,op,target,number,recipe,n,cell,rot,peer,ver)
	return true


@rpc("authority", "call_remote", "reliable")
func full_state(data: Array):
	receive_snapshot(data)


@rpc("authority", "call_remote", "unreliable_ordered", 1)
func frame_state(packet: PackedByteArray):
	receive_snapshot(bytes_to_var(packet.decompress_dynamic(1048576, FileAccess.COMPRESSION_DEFLATE)))


func receive_snapshot(data: Array):
	if authority or data[5] <= last_frame_time:
		return
	last_frame_time = data[5]
	g.apply(data)
	packets_received += 1


@rpc("any_peer", "call_remote", "unreliable_ordered", 2)
func move_input(vec: Vector2, angle: float, tilt: float):
	if authority:
		g.walk(multiplayer.get_remote_sender_id(), vec, angle, tilt)


@rpc("any_peer", "call_remote", "reliable")
func action(op: String, key: String, serial: int, value: float):
	if authority:
		accept_action(multiplayer.get_remote_sender_id(), op, key, serial, value)


func accept_action(id, op, key, serial, value):
	if not is_finite(value) or not g.players.has(id) or key.length() > 30 or serial < 0:
		return
	match op:
		"begin":
			g.start(id, key, int(clampf(value, 0, 2)), serial)
		"change":
			g.adjust(id, serial, value)
		"end":
			g.release(id, serial)
		"drop":
			if g.players[id].use == "":
				g.drop(id)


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
			and not showcase
			and not inventory.visible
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
			g.walk(1, movement, yaw, pitch)
		elif packet_tick % 2 == 0:
			move_input.rpc_id(1, movement, yaw, pitch)
		if absf(wanted_delta) > 0.001:
			send("change", "", wanted_delta)
			wanted_delta = 0.0
	if authority:
		g.step(dt)
		if journal and journal.enabled and not quitting:
			save_elapsed+=dt
			if save_elapsed>=30:
				save_world(false)
		if online and stock_revision != g.stock.data.revision:
			stock_revision = g.stock.data.revision
			for client in multiplayer.get_peers():
				var connection = multiplayer.multiplayer_peer.get_peer(client)
				if connection and connection.get_state()==ENetPacketPeer.STATE_CONNECTED:
					warehouse.rpc_id(client,g.stock.data)
		if online and packet_tick % 3 == 0 and multiplayer.get_peers().size() > 0:
			var packet := var_to_bytes(g.snapshot()).compress(FileAccess.COMPRESSION_DEFLATE)
			for client in multiplayer.get_peers():
				var connection=multiplayer.multiplayer_peer.get_peer(client)
				if not connection or connection.get_state()!=ENetPacketPeer.STATE_CONNECTED:
					continue
				frame_state.rpc_id(client,packet)


func key(code):
	return Input.is_physical_key_pressed(code)


func set_menu(value):
	menu = value
	help = false
	stop_grab()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if value or capture_mode else Input.MOUSE_MODE_CAPTURED
	hud.show_menu(value)


func fight(op):
	seq+=1
	if authority:
		g.walk(local_id,movement,yaw,pitch)
		return g.battle.command(g,local_id,op,seq)
	combat_input.rpc_id(1,op,seq,yaw,pitch)
	return true


@rpc("any_peer","call_remote","reliable")
func combat_input(op:String,serial:int,angle:float,tilt:float):
	var id=multiplayer.get_remote_sender_id()
	if authority and g.players.has(id) and is_finite(angle) and is_finite(tilt) and op.length()<20 and serial>g.last_command[id]:
		g.walk(id,g.players[id].move,angle,tilt)
		g.battle.command(g,id,op,serial)


func grab(button, mode := 0):
	if focus == "" or focus in Crew.READ_ONLY or not g.reachable(local_id, focus):
		return
	if held != "":
		stop_grab()
	if g.stock.data.sites.has(focus):
		var site = g.stock.data.sites[focus]
		if site.kind=="ramp":
			order("stow" if g.stock.data.deployed else "deploy",focus)
		elif site.kind=="ground":
			var pile = g.stock.data.bins[focus][0]
			order("fetch",focus,pile.id,"",pile.n)
		else:
			inventory.open(focus)
		return
	seq += 1
	held = focus
	source_button = button
	waiting = 0.22
	send("begin", focus, mode)
	if focus in ["door", "whistle", "bucket"]:
		held = ""


func stop_grab():
	if connected and g.players.has(local_id):
		var b=g.players[local_id].fight
		if b.action=="wind" or b.aim: fight("cancel")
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


func close_showcase():
	if showcase:
		showcase.queue_free()
		showcase = null
		hud.show()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if capture_mode else Input.MOUSE_MODE_CAPTURED


func _input(e):
	if not graphics or not hud or capture_mode:
		return
	if e is InputEventKey and not e.echo and e.pressed and e.physical_keycode==KEY_F5:
		save_world()
		return
	if inventory.visible:
		inventory.handle(e)
		get_viewport().set_input_as_handled()
		return
	if showcase:
		if e is InputEventKey and not e.echo and e.pressed and e.physical_keycode in [KEY_ESCAPE, KEY_F3]:
			close_showcase()
		else:
			showcase.control(e)
		get_viewport().set_input_as_handled()
		return
	if e is InputEventKey and not e.echo and e.pressed and e.keycode == KEY_ESCAPE:
		if help:
			help = false
		else:
			set_menu(not menu)
		get_viewport().set_input_as_handled()
		return
	if menu or not connected:
		return
	if e is InputEventKey and not e.echo and e.pressed:
		match e.physical_keycode:
			KEY_J: order("switch")
			KEY_K: order("dig")
			KEY_I, KEY_TAB:
				if not help and not exterior and g.players.has(local_id):
					inventory.open("")
				return
			KEY_F1:
				stop_grab()
				help = not help
			KEY_F2:
				set_menu(true)
			KEY_F3:
				if not g.players.has(local_id):
					return
				stop_grab()
				help = false
				showcase = Showcase.new()
				add_child(showcase)
				showcase.build(g.players[local_id].slot)
				hud.hide()
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
				return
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
	var hand:String=g.players[local_id].fight.hand if g.players.has(local_id) else ""
	if e is InputEventKey and not e.echo and e.pressed and held=="":
		if e.physical_keycode==KEY_H:
			fight("link")
			return
		if e.physical_keycode in [KEY_1,KEY_2,KEY_3] and focus!="whistle":
			fight("hammer" if e.physical_keycode==KEY_1 else ("katana" if e.physical_keycode==KEY_3 else "carbine"))
			return
		if hand!="":
			match e.physical_keycode:
				KEY_Q: fight("holster")
				KEY_R: fight("reload" if hand=="carbine" else "exchange")
				KEY_F: fight("inspect")
				KEY_X: fight("exchange")
			if e.physical_keycode!=KEY_E: return
	if e is InputEventMouseButton:
		if hand!="":
			if e.button_index==MOUSE_BUTTON_LEFT and e.pressed: fight("attack")
			if e.button_index==MOUSE_BUTTON_RIGHT:
				if hand in ["hammer","katana"]:
					fight("wind" if e.pressed else "release")
				else:
					fight("aim" if e.pressed else "lower")
			return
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
		if e.physical_keycode == KEY_E:
			if e.pressed:
				grab(2)
			elif source_button == 2:
				stop_grab()
		if e.pressed and e.physical_keycode == KEY_G:
			if g.stock.data.carried.has(local_id):
				order("place")
			else:
				send("drop")
		if e.pressed and focus == "whistle" and e.physical_keycode in [KEY_1, KEY_2, KEY_3]:
			grab(3, e.physical_keycode - KEY_1)


func camera_pose(p, dt):
	var eye: Vector3 = p.pos + Vector3.UP * 1.638
	cam.rotation = Vector3(pitch, yaw, 0)
	var pov:bool=first or zoom or held in Crew.ANALOG or p.fight.aim
	if not g.stock.field.offboard(p.pos) and p.pos.z > 3.78 and p.pos.z < 27.4 and absf(sin(yaw))>0.67:
		pov=true
	var goal_fov := 46.0 if p.fight.aim else (51.0 if zoom else 72.0)
	cam.fov = lerpf(cam.fov, goal_fov, 1 - exp(-dt * 12))
	if p.pos.y< -15:
		cam.position=eye
		return true
	if exterior:
		cam.position = p.pos + Vector3(0, 4.0, 12.5).rotated(Vector3.UP, yaw + 1.18)
		cam.position.y += pitch * 4
		cam.look_at(p.pos + Vector3(0, 0.48, -2.3))
		return false
	if pov:
		cam.position = eye + (-cam.basis.z) * 0.064
		if p.fight.hand=="carbine":
			cam.position=eye+Vector3.DOWN*0.053
		if held in Crew.ANALOG:
			cam.look_at(g.points.injector if held == "injector" else cab.aim(held), Vector3.UP)
		return true
	var boom: Vector3 = Vector3(0.54, 0.398, 1.59).rotated(Vector3.UP, yaw)
	if g.stock.field.offboard(p.pos):
		boom=Vector3(0.49,0.42,2.42).rotated(Vector3.UP,yaw)
		boom.y+=sin(-pitch)*1.32
		if p.fight.hand=="carbine":
			boom=cam.basis*Vector3(0.43,0.17,2.15)
		cam.position=eye+boom
		var stop=g.stock.data.stop
		var post:=Vector3(9,-0.52,23.65+g.loco.s.position-g.stock.field.Regions.station(g.stock.data.world_seed,stop)-2.61*(1 if stop%2==0 else -1))
		var screen_block=AABB(post-Vector3(0.18,1.42,1.38),Vector3(0.36,2.84,2.76))
		var collision=screen_block.intersects_segment(eye,cam.position)
		if collision!=null:
			cam.position=eye.lerp(collision,0.82)
			if cam.position.distance_to(eye)<0.89:
				cam.position=eye
				return true
		cam.position.y=maxf(cam.position.y,maxf(g.stock.field.terrain.WATER,g.stock.field.terrain.at(g,cam.position))+.24)
		if p.fight.hand=="carbine":
			cam.look_at(eye+Vector3.DOWN*0.053+g.battle.direction(p)*14.0)
		if absf(cam.position.x)<2.11 and cam.position.z> -10 and cam.position.z<4+g.loco.s.cars.size()*8:
			cam.position=eye
			return true
		return false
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
	if exterior or menu or help or inventory.visible:
		return ""
	var armed:bool=g.players[local_id].fight.hand!=""
	if held != "":
		return held
	var best := ""
	var best_angle := 0.119
	for k in g.points:
		if armed and not k.begins_with("emergency"):
			continue
		if (
			k == "valve"
			or (k == "bucket" and g.bucket.owner != 0)
			or (k == "fire" and g.loco.s.door < 0.99)
		):
			continue
		var point: Vector3 = cab.aim(k)
		var d := point - cam.position
		if d.length() > 5.45 or d.length() < 0.061:
			continue
		var angle := (-cam.basis.z).angle_to(d)
		if k == "injector":
			angle = minf(angle, (-cam.basis.z).angle_to(g.points.injector - cam.position))
		if k == "door" and g.loco.s.door < 0.2:
			angle = minf(angle, (-cam.basis.z).angle_to(Vector3(0, 0.9, -0.97) - cam.position))
		if g.stock.data.sites.has(k):
			var site = g.stock.data.sites[k]
			var allowance: float = 0.32 if site.kind in ["station","rack","salvage","pack","ramp"] else 0.135
			angle=maxf(0,angle-atan(allowance/d.length()))+0.006*d.length()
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
	cab.factory.observer_id=local_id
	cab.update(g, dt)
	if graphics:
		world.tool(self)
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
	audio.update(dt)
	hud.queue_redraw()
