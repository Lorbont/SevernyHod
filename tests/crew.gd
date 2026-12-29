extends SceneTree
const Crew = preload("res://src/crew.gd")
var g = Crew.new()
var checks := 0
var failures := 0


func check(ok, label):
	checks += 1
	if not ok:
		printerr("FAIL ", label)
		failures += 1


func tick(frames):
	for frame in frames:
		for id in g.players:
			g.walk(id, Vector2.ZERO, 0, 0)
		g.step(1.0 / 60)


func _initialize():
	g.join(1)
	g.join(2)
	var s = g.loco.s
	var p = g.players[1]
	var q = g.players[2]
	check(not g.start(1, "hopper", 0, 1), "distance")
	check(g.start(1, "regulator", 0, 2), "start")
	q.pos = p.pos
	check(not g.start(2, "regulator", 0, 1), "reservation")
	q.pos = Vector3(-1, 0, 0)
	check(g.start(2, "damper", 0, 2), "parallel")
	g.adjust(2, 2, 50)
	g.adjust(1, 2, 80)
	tick(80)
	check(s.damper == 88 and s.regulator == 80, "smooth simultaneous controls")
	g.release(1, 1)
	check(g.locks.has("regulator"), "stale release")
	g.leave(1)
	check(not g.locks.has("regulator"), "disconnect")
	g.release(2)
	q.pos = Vector3(-0.74, 0, 1.58)
	check(g.start(2, "bucket", 0, 3), "pickup")
	check(not g.start(2, "bucket", 0, 3), "duplicate")
	check(g.start(2, "hopper", 0, 4), "fill")
	tick(119)
	check(g.bucket.kg == 0, "hold required")
	tick(1)
	check(g.bucket.kg == 25 and s.coal == 1775, "fill complete")
	q.pos = Vector3.ZERO
	check(not g.start(2, "fire", 0, 5), "closed")
	check(g.start(2, "door", 0, 6), "open")
	tick(36)
	s.fire = 294
	check(g.start(2, "fire", 0, 7), "pour")
	tick(150)
	check(absf(s.fire - 300) < 0.01 and g.bucket.kg > 18, "partial")
	g.leave(2)
	check(g.bucket.owner == 0 and g.bucket.kg > 18, "drop")
	g.join(3)
	g.players[3].pos = Vector3(-1, 0, 0)
	s.speed = 14
	check(g.start(3, "emergency", 0, 1), "emergency handle")
	tick(23)
	check(not s.emergency, "emergency delay")
	tick(1)
	check(s.emergency and s.pipe == 0 and s.speed > 13, "emergency priority")
	g.players[3].pos = Crew.DRIVER
	check(not g.start(3, "brake", 0, 2), "priority")
	check(g.start(3, "whistle", 2, 3), "whistle")
	check(s.signals==1 and not g.loco.whistle_program.is_empty(), "whistle program")
	var other = Crew.new()
	other.apply(bytes_to_var(var_to_bytes(g.snapshot())))
	check(other.loco.s == s and other.players == g.players, "snapshot")
	print("CREW ", checks, " checks, ", failures, " failures")
	quit(int(failures > 0))
