extends RefCounted

var game
var failures := 0
var checks := 0
var limits_seen := {}
var saw_both := false
var saw_conflict := false
var saw_stop := false
var saw_rejoin := false
var expected_peers := 2
var previous_peers := 0
var remote_poses := {}


func check(ok, label):
	checks += 1
	if not ok:
		printerr("FAIL ", label)
		failures += 1


func pause(seconds):
	await game.get_tree().create_timer(seconds).timeout


func use_control(name, delta, duration):
	game.seq += 1
	game.send("begin", name, 0)
	if delta != 0:
		game.send("change", "", delta)
	await pause(duration)
	game.send("end")


func monitor():
	if not game.connected:
		return
	var g = game.g
	var s = g.loco.s
	if not game.authority:
		game.move_input.rpc_id(1, Vector2.ZERO, 0.0, 0.0, false)
		for id in g.players:
			if id == game.local_id or not game.people.has(id):
				continue
			var actor = game.people[id]
			var p = g.players[id]
			if p.use == "" or g.time - p.started_at < 0.24 or actor.weights[p.arm] < 0.98:
				continue
			var handle: Vector3 = game.cab.aim(p.use)
			var grip = actor.sockets["Grip_R" if p.arm else "Grip_L"]
			if grip.global_position.distance_to(handle) < 0.055:
				remote_poses[p.use] = actor.active
	if g.players.size() == expected_peers:
		if previous_peers == expected_peers-1 and saw_both:
			saw_rejoin = true
		saw_both = true
	previous_peers = g.players.size()
	if s.speed > 0.085 and s.regulator > 40 and s.damper >= 75:
		limits_seen.running = true
	if s.flow > 20:
		limits_seen.injector = true
	if s.emergency and s.pipe == 0:
		saw_stop = true
	if s.slip:
		limits_seen.slip = true
	if s.water_lock:
		limits_seen.water = true
	if s.relief:
		limits_seen.relief = true
	if s.pressure < 6:
		limits_seen.pressure = true
	if s.fire < 1:
		limits_seen.fire = true
	if s.temperature > 250:
		limits_seen.temperature = true
	if s.recharging:
		limits_seen.recovery = true
	if s.signals > 0:
		limits_seen.whistle = true
	if s.brake > 20:
		limits_seen.brake = true
	if s.independent > 10:
		limits_seen.independent = true
	if s.sanding:
		limits_seen.sand = true
	if s.reverser == 50:
		limits_seen.cutoff = true


func run(root, args):
	game = root
	var g = root.g
	var tree = root.get_tree()
	if game.authority:
		g.route_enabled = false
		g.rejected.connect(
			func(_id, msg):
				if msg == "Механизм занят":
					saw_conflict = true
		)
	var start = Time.get_ticks_msec()
	expected_peers=3 if "--trio" in args else 2
	while g.players.size() < expected_peers or not game.connected or (not game.authority and game.packets_received == 0):
		if Time.get_ticks_msec() - start > 12000:
			printerr("FAIL network startup")
			tree.quit(1)
			return
		await tree.process_frame
	tree.physics_frame.connect(monitor)
	if game.authority:
		var s = g.loco.s
		var driver = g.players.values().filter(func(player): return player.slot == 0).front()
		var stoker = g.players.values().filter(func(player): return player.slot == 1).front()
		var bridge := Vector3(0, 3.26, -5.84)
		var boiler := Vector3(-1.11, 0, 0)
		if expected_peers==3:
			var mechanic=g.players.values().filter(func(player):return player.slot==2).front()
			mechanic.pos=Vector3(0,0,7.14)
		driver.pos = bridge
		stoker.pos = boiler
		await pause(1.65)
		# The second player must be within reach for a genuine lever lock conflict.
		stoker.pos = bridge + Vector3.LEFT * 0.65
		await pause(0.6)
		stoker.pos = boiler
		await pause(1.1)
		s.rail = "snow"
		s.pressure = 12.0
		await pause(2.4)
		check(s.signals == 1, "one whistle")
		check(s.order==6 and s.responses[1]==1,"telegraph acknowledged")
		if expected_peers==3:
			check(s.responses[2]==2 and not s.pins[2].is_empty(),"mechanic ready and pinned")
		check(s.damper == 80 and s.regulator == 95, "server controls")
		check(saw_conflict, "same lever conflict")
		await pause(3.8)
		check(s.emergency, "emergency action")
		s.water = 8
		s.fire = 0
		s.temperature = 265
		s.pressure = 5
		await pause(0.7)
		s.pressure = 16
		s.relief = true
		await pause(1)
		check(g.locks.is_empty(), "released")
		check(saw_rejoin, "reconnection")
		await pause(1.5)
	else:
		var slot = g.players[game.local_id].slot
		await pause(0.32)
		if slot == 0:
			game.seq+=1
			game.send("begin","telegraph",6)
			await use_control("reverser", 100, 1.05)
			await use_control("regulator", 95, 1.57)
			await use_control("whistle", 0, 0.5)
			await pause(1)
			check(g.loco.s.responses[1]==1,"received reply")
			if expected_peers==3:
				check(g.loco.s.responses[2]==2,"second reply")
			await use_control("sander", 0, 0.66)
			await use_control("reverser", -50, 0.73)
			await use_control("brake", 51, 0.87)
			await use_control("independent", 36, 0.72)
			await pause(4.2)
		elif slot==2:
			await pause(2.24)
			check(g.loco.s.trays[2]==1,"mechanic print")
			game.handle_sheet("take",2)
			await pause(.38)
			check(game.reading() and g.players[game.local_id].note[2]==2,"mechanic reading")
			game.handle_sheet("reply",-1,2)
			game.handle_sheet("pin")
			await pause(.4)
			check(not game.reading() and not g.loco.s.pins[2].is_empty(),"pin synced")
			await pause(9.7)
		else:
			await use_control("damper", 42, 0.83)
			check(g.loco.s.order==6 and g.loco.s.responses[1]==0,"received dispatch")
			await pause(0.72)
			await use_control("regulator", -54, 0.18)
			await pause(0.35)
			await use_control("injector", 55, 1.08)
			game.handle_sheet("quick",1)
			await pause(4.49)
			await use_control("emergency", 0, 0.64)
			await pause(0.25)
			game.multiplayer.multiplayer_peer.close()
			game.on_lost()
			await pause(0.33)
			game.join_game("127.0.0.1")
			await pause(2.35)
			check(game.connected and g.players.has(game.local_id), "client reconnect")
		check(game.packets_received >= 100, "snapshots")
		print("REMOTE HANDS ", remote_poses)
		if slot == 0:
			check(remote_poses.get("injector") == "Wheel", "other player turns wheel")
		else:
			check(remote_poses.get("regulator") in ["ReachRight", "ReachLeft"], "other player moves regulator")
	check(saw_both and saw_stop, "multiplayer emergency")
	for name in [
		"running",
		"injector",
		"pressure",
		"relief",
		"water",
		"fire",
		"temperature",
		"whistle",
		"brake",
		"independent",
		"sand",
		"cutoff",
		"slip"
	]:
		check(limits_seen.has(name), name)
	print(
		"NET ", args, " ", checks, " checks, ", failures, " failures, ", game.packets_received, " snapshots"
	)
	tree.quit(int(failures > 0))
