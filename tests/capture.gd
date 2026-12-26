extends RefCounted

var failed := false
var checks := 0
var output_dir := "res://.check"


func check(ok, title):
	checks += 1
	if not ok:
		failed = true
		printerr("FAIL INPUT ", title)


func button(game, down, key = KEY_E):
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.keycode = key
	event.pressed = down
	game.capture_mode = false
	game._input(event)
	game.capture_mode = true


func aim(game, k, x, z):
	var p = game.g.players[1]
	p.pos = Vector3(x, 0, z)
	var delta: Vector3 = game.cab.aim(k) - (p.pos + Vector3.UP * 1.638)
	game.yaw = atan2(-delta.x, -delta.z)
	game.pitch = asin(delta.normalized().y)
	for i in 3:
		await game.get_tree().process_frame
	check(game.focus == k and game.g.reachable(1, k), k + " focus got " + game.focus)


func drag(game, k, x, z, amount):
	await aim(game, k, x, z)
	button(game, true)
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_WHEEL_UP if amount > 0 else MOUSE_BUTTON_WHEEL_DOWN
	event.pressed = true
	game.capture_mode = false
	for i in absi(amount):
		game._input(event)
	game.capture_mode = true
	await game.get_tree().create_timer(1.11).timeout
	button(game, false)


func exercise(game):
	var s = game.g.loco.s
	game.g.leave(8)
	game.first = true
	game.exterior = false
	game.help = false
	s.opening = false
	s.door = 0
	s.regulator = 0
	await drag(game, "reverser", 1.17, 0.12, 24)
	check(s.reverser == 72, "reverser motion " + str(s.reverser))
	await drag(game, "regulator", 1.02, 0.11, 18)
	check(s.regulator == 54 and s.speed > 0, "acceleration")
	await aim(game, "bucket", -0.6, 1.08)
	button(game, true)
	button(game, false)
	check(game.g.bucket.owner == 1, "bucket picked up")
	await aim(game, "hopper", -0.74, 1.61)
	button(game, true)
	await game.get_tree().create_timer(2.15).timeout
	button(game, false)
	check(game.g.bucket.kg == 25, "filled")
	await aim(game, "door", 0.17, 0.03)
	button(game, true)
	button(game, false)
	await game.get_tree().create_timer(0.78).timeout
	check(s.door == 1, "door open")
	var before: float = s.fire
	await aim(game, "fire", 0.05, 0.01)
	button(game, true)
	await game.get_tree().create_timer(2.68).timeout
	button(game, false)
	check(s.fire > before + 22 and game.g.bucket.kg == 0, "coal transferred")
	await aim(game, "door", 0.07, 0.34)
	button(game, true)
	button(game, false)
	await game.get_tree().create_timer(0.72).timeout
	check(s.door == 0, "door closed")
	button(game, true, KEY_G)
	await aim(game, "emergency0", 0.92, 4.19)
	button(game, true)
	await game.get_tree().create_timer(0.51).timeout
	button(game, false)
	check(s.emergency, "wagon emergency")
	print("INPUT ", checks, " checks, failed = ", failed)


func run(game):
	var tree = game.get_tree()
	if not OS.has_feature("editor"):
		output_dir = "user://checks/" + str(ProjectSettings.get_setting("application/config/version"))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output_dir))
	for i in 12:
		await tree.process_frame
	print("Initial target ", game.focus)
	check(game.focus == "reverser", "spawn")
	await picture(game, "start")
	button(game, true, KEY_F3)
	await picture(game, "crew")
	check(game.showcase.actor.skeleton.get_bone_count() == 56, "skeleton")
	button(game, true, KEY_DOWN)
	button(game, true, KEY_B)
	await picture(game, "skeleton")
	check(game.showcase.actor.active == "Walk" and game.showcase.bones, "inspection")
	button(game, true, KEY_SPACE)
	var frozen: float = game.showcase.phase
	await tree.process_frame
	check(frozen == game.showcase.phase, "stop frame")
	button(game, true, KEY_B)
	for i in game.showcase.NAMES.size():
		game.showcase.select(i)
		game.showcase.paused = true
		game.showcase.phase = 0.55
		await tree.process_frame
		await tree.process_frame
		check(game.showcase.actor.active == game.showcase.NAMES.keys()[i], "pose " + str(i))
		if game.showcase.actor.active in ["Stoke", "Wheel", "Lift"]:
			await picture(game, game.showcase.actor.active)
	button(game, true, KEY_F3)
	check(not game.showcase and game.hud.visible, "return to cab")
	game.set_menu(true)
	await picture(game, "menu")
	game.set_menu(false)
	game.yaw = 0.0
	game.first = true
	game.pitch = -0.08
	game.g.players[1].pos = Vector3(0, 0, 0.82)
	game.g.loco.s.opening = true
	game.g.loco.s.door = 1
	await picture(game, "cab")
	game.g.join(8)
	game.g.players[8].pos = Vector3(-1, 0, 0)
	game.g.start(8, "injector")
	game.g.walk(8, Vector2.ZERO, 0, 0)
	game.g.adjust(8, 0, 60)
	game.g.players[1].pos = Vector3(1.11, 0, 0.07)
	game.yaw = 0.1
	game.pitch = -0.28
	game.focus = "regulator"
	game.grab(1)
	game.send("change", "", 45.0)
	await picture(game, "lever")
	game.stop_grab()
	game.first = false
	game.yaw = 0.44
	game.pitch = -0.22
	await picture(game, "two")
	game.first = true
	game.g.players[1].pos = Vector3(0, 0, 0.82)
	game.yaw = -0.56
	game.pitch = -0.25
	await picture(game, "drive")
	game.yaw = PI
	game.pitch = -0.42
	await picture(game, "coal")
	game.exterior = true
	game.yaw = 0.0
	game.pitch = 0.55
	await picture(game, "outside")
	game.help = true
	await picture(game, "help")
	await exercise(game)
	game.shutdown()


func picture(game, title):
	for i in 6:
		await game.get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image = game.get_viewport().get_texture().get_image()
	check(image.save_png(output_dir.path_join(title + ".png")) == OK, "capture " + title)
	print("CAPTURE ", title)
