extends Node3D
const RATE = 22050
var bank := {}
var loops := {}
var crew
var last_values := {}
var last_noise := {}
var rng := RandomNumberGenerator.new()
var clock := 0.0
var stopped := false


func shutdown():
	stopped = true
	for child in get_children():
		child.stop()
		child.stream = null
	bank.clear()


func sample(kind: String, sec: float, repeat: bool):
	var data := PackedByteArray()
	var n := int(sec * RATE)
	data.resize(n * 2)
	var filter := 0.0
	for i in n:
		var t := float(i) / RATE
		var white := rng.randf_range(-1, 1)
		filter = lerpf(filter, white, 0.158)
		var pulse := sin(TAU * 2 * t)
		var v := 0.0
		match kind:
			"whistle":
				v = (
					0.45 * sin(TAU * 364 * t + 0.3 * pulse)
					+ 0.29 * sin(TAU * 456 * t)
					+ 0.16 * sin(TAU * 548 * t)
					+ 0.076 * sin(TAU * 1092 * t)
					+ 0.18 * filter
				)
			"chuff":
				v = (filter * 1.6 + 0.22 * sin(TAU * 76 * t)) * pow(maxf(0, pulse), 1.45)
			"flame":
				v = filter * 1.15 + white * 0.36 * float(absf(white) > 0.98) + 0.09 * sin(TAU * 44 * t)
			"hiss":
				v = filter + 0.4 * white
			"slip":
				v = 0.25 * sin(TAU * 825 * t + 3.1 * pulse) + 0.17 * sin(TAU * 1327 * t) + filter
			"alarm", "emergency":
				v = (0.54 * sin(TAU * 565 * t) + 0.29 * sin(TAU * 846 * t)) * float(fmod(t, 0.31) < 0.173)
			"print":
				# Feed teeth, type bars and a single end-of-line bell.
				var age:=fmod(t,.081)
				var pass_t:=fmod(t,.405)
				v=(.37*white+.23*sin(TAU*645.*age))*exp(-145*age)
				v+=filter*.18+sin(TAU*119*t)*.042
				v+=.21*sin(TAU*288*pass_t)*exp(-27.*pass_t)
				if t>1.47: v+=.39*sin(TAU*1210*t)*exp(-18.*(t-1.47))
			"paper":
				v=(.72*filter+.15*white)*sin(PI*t/sec)*(.7+.3*sin(48*t))
			"dispatch","confirm":
				var ring_age:=fmod(t,.25) if kind=="dispatch" else t
				v=(.55*sin(TAU*852*ring_age)+.25*sin(TAU*1382*ring_age))*exp(-14*ring_age)
			"generator":
				v=.24*sin(TAU*t*81)+.13*sin(TAU*t*162)+.1*filter
			"bell":
				v = (0.7 * sin(TAU * 1140 * t) + 0.26 * sin(TAU * 1698 * t)) * exp(-5 * t)
			"coal":
				v = filter * (0.78 + 0.55 * sin(t * 53)) + white * 0.38 * float(white > 0.86)
			"hinge":
				v = filter + 0.18 * sin(563 * t + 12 * sin(63 * t)) + 0.61 * sin(t * 764) * exp(-14 * t)
			"impact":
				v = (filter * 2 + sin(t * 296)) * exp(-6 * t)
			_:
				v = (white * 0.37 + 0.69 * sin(t * 1473) + 0.42 * sin(t * 415)) * exp(-32 * t)
		var fade := minf(1, minf(i, n - 1 - i) / 86.0)
		data.encode_s16(i * 2, int(clampf(v * fade, -1, 1) * 29800))
	var sound := AudioStreamWAV.new()
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	sound.mix_rate = RATE
	sound.data = data
	if repeat:
		sound.loop_mode = AudioStreamWAV.LOOP_FORWARD
		sound.loop_end = n
	bank[kind] = sound


func emitter(kind, pos, radius = 14.0):
	var a := AudioStreamPlayer3D.new()
	add_child(a)
	a.bus="Machinery"
	a.position = pos
	a.stream = bank[kind]
	a.max_distance = radius
	a.unit_size = 2.2
	a.max_db = 0
	return a


func build(g):
	crew = g
	rng.seed = 83
	for kind in ["whistle", "chuff", "hiss", "flame", "slip", "generator"]:
		sample(kind, 1.0, true)
	for kind in ["click", "impact", "bell","dispatch","confirm","print","paper", "alarm", "emergency", "hinge", "coal"]:
		sample(kind, {"print":g.PRINT_SEC,"paper":.33,"dispatch":.49,"confirm":.38,"click": 0.16, "emergency": 1.5, "alarm": 0.9}.get(kind, 0.54), false)
	for item in [
		["whistle", "whistle", Vector3(0, 3.8, -3.7)],
		["flame", "flame", g.points.fire],
		["steam", "hiss", g.points.valve],
		["running", "chuff", Vector3(0, 0, -5)],
		["slip", "slip", Vector3(0, -1, -4)],
		["pump", "hiss", g.points.injector],
		["air", "hiss", g.points.brake],
		["sand", "hiss", g.points.sander],
		["leak","hiss",g.points.repair],
		["purge","hiss",Vector3(0,0,-6.5)],
		["generator","generator",g.points.generator],
		["compressor","chuff",g.points.compressor]
	]:
		var a = emitter(item[1], item[2], 38)
		a.volume_db = -80
		a.play()
		loops[item[0]] = a
	loops.whistle.unit_size = 32


func effect(kind, source):
	if stopped:
		return
	if not bank.has(kind):
		kind = "hiss" if kind in ["relief", "release"] else "click"
	if kind == "hiss":
		return
	var at:Vector3=crew.points.get(source,Vector3.ZERO)
	if source.begins_with("hand_"):
		var player=crew.players.get(int(source.trim_prefix("hand_")))
		if player: at=player.pos+Vector3.UP
	var a = emitter(kind, at, 77)
	if kind in ["dispatch","confirm"]: a.unit_size=8.
	a.bus="Effects"
	a.volume_db = -6 if kind != "click" else -11
	a.pitch_scale = rng.randf_range(0.94, 1.06)
	a.finished.connect(a.queue_free)
	a.play()


func volume(key, linear, dt):
	var a = loops[key]
	a.volume_db = move_toward(a.volume_db, linear_to_db(maxf(0.0001, linear)), dt * 650)


func update(dt,route_view=null):
	if stopped:
		return
	clock += dt
	var s = crew.loco.s
	if s.leak and crew.points.has("joint"):
		loops.leak.position=route_view.passenger(crew.points.joint)*crew.points.joint if route_view else crew.points.joint
		loops.leak.max_distance=13.
	loops.whistle.max_distance = (
		crew.loco.c.audiblePlayerM * (crew.loco.c.indoorRangeFactor if s.tunnel else 1)
	)
	volume("whistle", 0.48 * float(s.whistle), dt)
	volume("flame", (0.044 + 0.36 * s.door) * s.flame / 12, dt)
	volume("steam", 0.79 * float(s.relief) + 0.033 * s.regulator / 100, dt)
	volume("slip", 0.52 * float(s.slip), dt)
	volume("sand", 0.19 * float(s.sanding), dt)
	volume("pump", 0.15 * s.flow / crew.loco.c.injectorLMin, dt)
	volume("generator",s.voltage*.0018,dt)
	volume("compressor",.13*minf(1.,s.aux_bar/8.)*s.compressor*.01 if not s.tripped[1] and s.air<99.9 else 0.,dt)
	volume("leak",.52*minf(1.,s.line_bar/8.) if s.leak else 0.,dt)
	volume("purge",.43*minf(1.,s.pressure/8.) if s.purge else 0.,dt)
	volume(
		"air",
		(
			0.31
			if s.emergency or s.recharging or absf(crew.loco.c.pipeBar - s.brake * 0.03 - s.pipe) > 0.02
			else 0
		),
		dt
	)
	volume(
		"running",
		minf(1, absf(s.speed) * 1.9) * (0.26 + 0.53 * absf(s.traction) / 180000 + 0.15 * s.load),
		dt
	)
	loops.running.pitch_scale = clampf(0.37 + absf(s.wheel_speed) * 0.156, 0.36, 3.79)
	for key in crew.ANALOG:
		if absf(s[key] - last_values.get(key, s[key])) >= 2 and clock - last_noise.get(key, -1) > 0.125:
			effect("click", key)
			last_noise[key] = clock
			last_values[key] = s[key]
		if not last_values.has(key):
			last_values[key] = s[key]
