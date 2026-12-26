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
		var u := float(i) / n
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
			"bell":
				v = (0.7 * sin(TAU * 1140 * t) + 0.26 * sin(TAU * 1698 * t)) * exp(-5 * t)
			"coal":
				v = filter * (0.78 + 0.55 * sin(t * 53)) + white * 0.38 * float(white > 0.86)
			"hinge":
				v = filter + 0.18 * sin(563 * t + 12 * sin(63 * t)) + 0.61 * sin(t * 764) * exp(-14 * t)
			"impact":
				v = (filter * 2 + sin(t * 296)) * exp(-6 * t)
			"dry","latch":
				v=(filter+0.36*sin(t*4000))*(exp(-t*100)+exp(-absf(t-0.16)*100))
			"swing","prime":
				v=(filter*1.65+0.12*white)*sin(PI*u)*sin(PI*u)
			"shot","burst":
				v=(1.34*filter+0.44*white+0.48*sin(t*(714-509*t)))*exp(-9*t)
			"spindle":
				v = 0.48*filter + 0.29*sin(TAU*t*97) + 0.14*sin(TAU*t*194 + 0.32*sin(TAU*t*4))
			"seam":
				v = (0.32*sin(TAU*t*88)+white*0.68)*exp(-45*fmod(t,0.125))
			"hammer":
				v = (0.55*sin(TAU*t*523)+0.25*sin(TAU*t*917)+filter)*exp(-12*t)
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
	a.position = pos
	a.stream = bank[kind]
	a.max_distance = radius
	a.unit_size = 2.2
	a.max_db = 0
	return a


func build(g):
	crew = g
	rng.seed = 83
	for kind in ["whistle", "chuff", "hiss", "flame", "slip","spindle","hammer","seam"]:
		sample(kind, 1.0, true)
	for kind in ["click", "impact", "bell", "alarm", "emergency", "hinge", "coal","dry","latch","swing","prime","shot","burst"]:
		sample(kind, {"click": 0.16, "emergency": 1.5, "alarm": 0.9}.get(kind, 0.54), false)
	for item in [
		["whistle", "whistle", Vector3(0, 3.8, -3.7)],
		["flame", "flame", g.points.fire],
		["steam", "hiss", g.points.valve],
		["running", "chuff", Vector3(0, 0, -5)],
		["slip", "slip", Vector3(0, -1, -4)],
		["pump", "hiss", g.points.injector],
		["air", "hiss", g.points.brake],
		["sand", "hiss", g.points.sander]
	]:
		var a = emitter(item[1], item[2], 38)
		a.volume_db = -80
		a.play()
		loops[item[0]] = a
	loops.whistle.unit_size = 32
	var sounds={"smelter":"flame","lathe":"spindle","forge":"hammer","woodshop":"chuff","sewing":"seam","assembly":"seam","armory":"hammer","steam":"hiss"}
	for k in g.stock.cfg.stations:
		var source=emitter(sounds[k],g.stock.data.sites[k].pos,11)
		source.volume_db=-80
		source.pitch_scale=1.27 if k=="forge" else (0.64 if k=="assembly" else 1.0)
		loops[k]=source


func effect(kind, source):
	if stopped:
		return
	if not bank.has(kind):
		kind = "hiss" if kind in ["relief", "release"] else "click"
	if kind == "hiss":
		return
	var at:Vector3=crew.points.get(source,Vector3.ZERO)
	if source.begins_with("actor"):
		var id=source.trim_prefix("actor").to_int()
		if crew.players.has(id): at=crew.players[id].pos+Vector3.UP*1.24
	var a = emitter(kind, at, 77)
	a.volume_db = -6 if kind != "click" else -11
	a.pitch_scale = rng.randf_range(0.94, 1.06)
	a.finished.connect(a.queue_free)
	a.play()


func volume(key, linear, dt):
	var a = loops[key]
	a.volume_db = move_toward(a.volume_db, linear_to_db(maxf(0.0001, linear)), dt * 650)


func update(dt):
	if stopped:
		return
	clock += dt
	var s = crew.loco.s
	for k in crew.stock.data.jobs:
		var working: bool=crew.stock.data.jobs[k].phase=="running"
		var source=loops[k]
		if working and not source.playing:
			source.play()
		if not working and source.playing and source.volume_db< -60:
			source.stop()
		volume(k,0.3 if working else 0.0,dt)
	loops.whistle.max_distance = (
		crew.loco.c.audiblePlayerM * (crew.loco.c.indoorRangeFactor if s.tunnel else 1)
	)
	volume("whistle", 0.48 * float(s.whistle), dt)
	volume("flame", (0.044 + 0.36 * s.door) * s.flame / 12, dt)
	volume("steam", 0.79 * float(s.relief) + 0.033 * s.regulator / 100, dt)
	volume("slip", 0.52 * float(s.slip), dt)
	volume("sand", 0.19 * float(s.sanding), dt)
	volume("pump", 0.15 * s.flow / 180, dt)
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
