extends "res://src/workshop.gd"
const Crew = preload("res://src/crew.gd")
var frame
var pivots := {}
var handles := {}
var needles := {}
var instruments
var pipe_view
var fire_light
var water
var door
var water_label
var alarm
var lamp_glass
var rope
var bin
var bucket
var contents
var coals
var count := 0
var observer_pos:=Vector3.ZERO
var eco:=false
var detail_ranges:=[]
var light_ranges:=[]

var car_nodes := []
var deck
var glass
var steam := []
var shafts := []
var side_rods := []
var valve_stem
var shutters := []
var vents := []
var grains := []
var rng := RandomNumberGenerator.new()
var clock := 0.0
var points := {}
var factory
var ark
var signals={}
var headlight_knob


func build(g):
	rng.seed = 121
	points = g.points
	frame = group(self, Vector3.ZERO, "Cab")
	shell()
	backhead(g.loco.c)
	firebox()
	controls()
	tender()
	exterior()
	batch(frame)
	make_cars(g)
	update(g, 0.0)


func shell():
	for i in 20:
		var x = (i - 9.5) * 0.213
		box(
			frame,
			Vector3(x, -0.062, 0.87),
			Vector3(0.208, 0.12, 5.88),
			["78543c", "80573b", "865c43", "75513a"][i % 4]
		)
		for z in [-1.4, 1.9, 3.44]:
			cyl(frame, Vector3(x, 0, z), 0.015, 0.008, IRON, Vector3.ZERO, 8)
	box(frame, Vector3(0, 3.19, 0.86), Vector3(4.44, 0.14, 6.1), IRON)
	for i in 7:
		box(frame, Vector3(0, 3.092, -1.89 + i * 0.9), Vector3(4.24, 0.1, 0.092), PAINT)
	for side in [-1, 1]:
		var x = side * 2.08
		for segment in [[-.47,3.04],[3.,1.24]]:
			box(frame,Vector3(x,.53,segment[0]),Vector3(.11,1.1,segment[1]),IRON)
			box(frame,Vector3(x,1.08,segment[0]),Vector3(.17,.09,segment[1]),BRASS)
		for z in [-1.98,-.08,1.04,2.38,3.6]:
			box(frame,Vector3(x,2.,z),Vector3(.14,2.2,.12),IRON)
		box(frame, Vector3(side * 1.57, 0.68, -2.01), Vector3(1.0, 1.4, 0.16), TEAL)
		for y in [1.42, 2.91]:
			box(frame, Vector3(side * 1.53, y, -2.01), Vector3(1.16, 0.092, 0.18), BRASS)
		for i in 3:
			var x0 = side * (0.83 + i * 0.093)
			pipe(
				frame,
				[
					Vector3(x0, 0.04, -1.31),
					Vector3(x0, 1.64 + i * 0.12, -1.31),
					Vector3(side * (0.74 + i * 0.086), 2.12 + i * 0.12, -1.34),
					Vector3(side * 0.28, 2.57 + i * 0.1, -1.45),
					Vector3(side * 0.28, 2.57 + i * 0.1, -2.2)
				],
				0.029,
				COPPER if i != 1 else BRASS
			)
			for y in [0.26, 0.66, 1.29, 1.57]:
				cyl(frame, Vector3(x0, y, -1.31), 0.043, 0.054, BRASS, Vector3.ZERO, 8)
	box(frame, Vector3(0, 0.55, -1.74), Vector3(2.22, 1.1, 0.73), IRON)
	cyl(frame, Vector3(0, 1.37, -1.75), 1.16, 0.8, IRON, ZAX, 48)
	cyl(frame, Vector3(0, 1.37, -1.354), 1.087, 0.055, TEAL, ZAX, 48)
	ring(frame, Vector3(0, 1.37, -1.305), 1.07, 0.025, BRASS)
	for i in 36:
		var a := i * TAU / 36
		cyl(frame, Vector3(sin(a) * 1.125, 1.37 + cos(a) * 1.125, -1.33), 0.031, 0.06, RIM, ZAX, 6)
	box(frame, Vector3(0, 0.8, -1.31), Vector3(1.51, 1.09, 0.1), IRON)
	for side in [-1, 1]:
		var x = 1.52 * side
		box(frame, Vector3(x, 0.89, -1.56), Vector3(1.01, 1.73, 0.55), TEAL)
		box(frame, Vector3(x, 1.74, -1.44), Vector3(1.05, 0.56, 0.19), IRON)
		box(frame, Vector3(x, 2.02, -1.44), Vector3(1.06, 0.039, 0.22), BRASS)
		for y in [0.12, 0.83]:
			box(frame, Vector3(x, y, -1.26), Vector3(1.02, 0.042, 0.048), BRASS)
		for z in [-0.62, 2.5]:
			cyl(frame, Vector3(x, 2.975, z), 0.15, 0.112, BRASS)
			ball(frame, Vector3(x, 2.91, z), Vector3(0.226, 0.16, 0.226), mat("ffdc93", 0, 1))
	lamp(self, Vector3(0.23, 2.76, 0.1), "ffd69d", 0.92, 4.35)
	lamp(self, Vector3(-1, 2.4, 2.11), "ffe2b7", 0.67, 3.4)
	lamp(self, Vector3(1.47, 1.71, 0.12), "ffdcb6", 0.49, 2.62)


func dial(key, title, limit, r, step, warn = -1, good = -1):
	var p: Vector3 = points[key]
	var d = group(frame, p, key)
	cyl(d, Vector3(0, 0, -0.063), r * 1.13, 0.136, BLACK, ZAX, 40)
	cyl(d, Vector3.ZERO, r * 1.08, 0.04, mat(BRASS, 0.48), ZAX, 48)
	cyl(d, Vector3(0, 0, 0.022), r * 0.965, 0.022, mat(IVORY, 0, 0.12), ZAX, 48)
	ring(d, Vector3(0, 0, 0.035), r * 0.99, r * 0.042, GOLD)
	var divisions := int(round(float(limit) / step)) * 4
	for i in divisions + 1:
		var a := deg_to_rad(130 - 260 * float(i) / divisions)
		var k := Vector3(-sin(a), cos(a), 0)
		var major := i % 4 == 0
		var value = float(i) * limit / divisions
		var col := (
			"ae3024"
			if warn >= 0 and value >= warn
			else ("247c62" if good >= 0 and value >= good else BLACK)
		)
		box(
			d,
			k * r * 0.84 + Vector3.BACK * 0.035,
			Vector3(r * 0.026, r * (0.15 if major else 0.07), 0.004),
			col,
			Vector3(0, 0, a)
		)
		if major:
			lettering(
				d,
				k * r * 0.625 + Vector3.BACK * 0.039,
				str(int(round(value))),
				r * (0.165 if limit < 1000 else 0.13),
				BLACK
			)
	if key == "pressure":
		cyl(d, Vector3(0, 0, -.155), .081, .085, BRASS, ZAX, 8)
		lettering(d, Vector3(0, r * .27, .04), "КОТЁЛ", r * .135, TEAL)
	lettering(d, Vector3(0, -r * 0.325, 0.04), title, r * 0.16, BLACK)
	var pivot = group(self, p + Vector3.BACK * 0.046, key + " needle")
	box(pivot, Vector3(0, 0.313 * r, 0), Vector3(0.036 * r, r * 1.09, 0.007), "9c261d")
	cyl(pivot, Vector3(0, 0, 0.008), 0.092 * r, 0.018, BLACK, ZAX)
	needles[key] = [pivot, limit]


func backhead(c):
	dial("pressure", "БАР", 20.0, 0.232, 2, 16, 12)
	dial("temperature", "°C", 300, 0.266, 50, 250, 180)
	dial("pipe", "БАР • ТМ", 6, 0.175, 1, 6, 5)
	dial("speed", "КМ/Ч", c.maxKmh, 0.232, 10, 75)
	dial("tank", "ВОДА • Л", c.tankL, 0.18, c.tankL / 4)
	dial("coal", "УГОЛЬ • КГ", c.tenderKg, 0.173, c.tenderKg / 3)
	dial("fuel", "ТОПКА • КГ", c.fireboxKg, 0.142, c.fireboxKg / 3)
	dial("sand", "ПЕСОК • КГ", c.sandKg, 0.146, 10)
	var p: Vector3 = points.water
	box(frame, p + Vector3.FORWARD * 0.07, Vector3(0.25, 0.67, 0.12), BLACK)
	for band in [
		[0, 25, "d64229"],
		[25, 40, "e7822e"],
		[40, 55, "f4c652"],
		[55, 75, "5ac587"],
		[75, 85, "b2c89d"],
		[85, 100, "e59541"]
	]:
		box(
			frame,
			p + Vector3(0.086, ((band[0] + band[1]) * 0.005 - 0.5) * 0.57, 0.024),
			Vector3(0.026, (band[1] - band[0]) * 0.0057, 0.018),
			band[2]
		)
	for i in 11:
		box(
			frame,
			p + Vector3(-0.082, 0.057 * i - 0.285, 0.026),
			Vector3(0.037 if i % 2 == 0 else 0.022, 0.006, 0.022),
			IVORY
		)
	for side in [-1, 1]:
		cyl(frame, p + Vector3(0, side * 0.317, 0), 0.079, 0.067, BRASS, Vector3.ZERO, 8)
		cyl(frame, p + Vector3(0.06 * side, 0, 0.026), 0.008, 0.59, GOLD)
	glass = mat("abdeea", 0.25)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color.a = 0.24
	cyl(frame, p, 0.058, 0.59, glass)
	water = cyl(self, p, 0.05, 1, mat("38aed1", 0.12, 0.46))
	water_label = lettering(self, p + Vector3(0, -0.38, 0.04), "65%", 0.056)
	lamp_glass = ball(self, Vector3(0.53, 1.59, -1.23), Vector3(0.14, 0.16, 0.11), RED)
	alarm = lamp(self, Vector3(0.53, 1.6, -0.96), "ff3716", 0, 1.3)
	plaque(frame, Vector3(0.55, 1.43, -1.22), "ТРЕВОГА", 0.337)
	plaque(frame, Vector3(0, 2.53, -1.13), "КОТЕЛЬНАЯ    /    04", 0.91)
	# The space vacated by the driver's desk now carries the feed and return pipes.
	for i in 3:
		var x=1.09+i*.28
		var h=1.91-i*.25
		pipe(frame,[Vector3(x,.08,-1.13),Vector3(x,h,-1.13),Vector3(1.95,h,-1.13),Vector3(1.95,h,.94)],.045,COPPER if i!=1 else RIM)
		for y in [.34,.95,1.3]:
			cyl(frame,Vector3(x,y,-1.13),.082,.071,BRASS,Vector3.ZERO,10)
		for z in [-.79,.3,.85]:
			cyl(frame,Vector3(1.95,h,z),.066,.072,BRASS,ZAX,10)
	for side in [-1,1]:
		var signboard=plaque(frame,Vector3(1.99*side,2.52,1.71),"РУБКА   ↑",.71,Vector3(0,-side*PI/2,0))
		signboard.scale=Vector3.ONE*1.48
		box(frame,Vector3(side*2.08,2.58,1.71),Vector3(.1,.86,1.37),IRON)
		box(frame,Vector3(side*2.02,2.33,1.71),Vector3(.08,.035,1.25),mat("efab4b",0.,1.4))


func firebox():
	var p := Vector3(0, 0.89, -1.174)
	box(frame, p + Vector3.FORWARD * 0.063, Vector3(1.088, 0.764, 0.109), BLACK)
	box(frame, p + Vector3.FORWARD * 0.005, Vector3(0.941, 0.596, 0.018), "251612")
	for side in [-1, 1]:
		box(frame, p + Vector3(side * 0.507, 0, 0), Vector3(0.07, 0.72, 0.085), RIM)
		box(frame, p + Vector3(0, side * 0.337, 0), Vector3(1.051, 0.067, 0.085), RIM)
	instruments=preload("res://src/crew_instruments.gd").new()
	add_child(instruments)
	instruments.setup(p)
	fire_light = lamp(self, p + Vector3.BACK * 0.47, "ff5d13", 0, 3.1)
	door = group(self, p + Vector3(-0.536, 0, 0.095), "Firebox door")
	box(door, Vector3(0.536, 0, 0.016), Vector3(1.082, 0.755, 0.1), BLACK)
	box(door, Vector3(0.536, 0, 0.066), Vector3(0.981, 0.677, 0.043), "39464a")
	box(door, Vector3(0.536, 0, 0.09), Vector3(0.852, 0.54, 0.02), IRON)
	for y in [-0.226, 0.226]:
		cyl(door, Vector3(0, y, 0.074), 0.051, 0.153, BRASS)
		for i in 5:
			cyl(door, Vector3(0.166 + 0.183 * i, y, 0.105), 0.025, 0.034, RIM, ZAX, 6)
	for i in 5:
		box(door, Vector3(0.327 + 0.078 * i, 0, 0.11), Vector3(0.04, 0.177, 0.03), BLACK)
		vents.append(
			box(
				door,
				Vector3(0.327 + 0.078 * i, 0, 0.126),
				Vector3(0.014, 0.135, 0.015),
				mat("e9611b", 0, 0.5)
			)
		)
	pipe(
		door,
		[
			Vector3(0.939, -0.145, 0.13),
			Vector3(0.939, -0.145, 0.23),
			Vector3(0.939, 0.145, 0.23),
			Vector3(0.939, 0.145, 0.13)
		],
		0.034,
		BRASS
	)
	handles.door = group(door, Vector3(0.939, 0, 0.23))
	for i in 7:
		shutters.append(box(self, Vector3(0, 0.127 + 0.047 * i, -1.19), Vector3(1.1, 0.025, 0.13), RIM))


func lever(k, title, col, length, side := false):
	var p: Vector3 = points[k]
	var base = group(frame, p - Vector3.UP * length, k)
	if side:
		base.rotation.y = -PI / 2
	var pivot = group(self, base.position, k + " pivot")
	pivot.rotation.y = base.rotation.y
	pivots[k] = pivot
	box(base, Vector3(0, -0.103, 0), Vector3(0.285, 0.27, 0.29), IRON)
	cyl(base, Vector3.ZERO, 0.1, 0.252, BRASS, XAX)
	for i in 11:
		var angle := deg_to_rad(34 - 6.8 * i)
		var v := Vector3(0, cos(angle), sin(angle))
		box(
			base,
			v * length * 0.68 + Vector3(-0.09, 0, 0),
			Vector3(0.071, 0.052, length * 0.101),
			RIM,
			Vector3(angle, 0, 0)
		)
		box(
			base,
			v * (length * 0.68 + 0.03) + Vector3(-0.09, 0, 0),
			Vector3(0.062, 0.013, 0.009),
			GOLD if i % 5 == 0 else IVORY,
			Vector3(angle, 0, 0)
		)
	if p.y<3.:
		plaque(base,Vector3(0,-.115,.16),title,.398)
	else:
		var panel=plaque(frame,Vector3(p.x,4.185,-6.32),title,.45,Vector3(-.72,0,0))
		panel.scale=Vector3.ONE*1.12
		box(frame,Vector3(p.x,4.14,-6.36),Vector3(.508,.072,.16),BLACK)
	cyl(pivot, Vector3(0, length * 0.47, 0), 0.029, length, mat(BRASS, 0.5))
	cyl(pivot, Vector3(0, length * 0.8, 0), 0.044, 0.066, RIM)
	cyl(pivot, Vector3(0, length, 0), 0.054, 0.245, col, XAX)
	for i in [-1, 1]:
		cyl(pivot, Vector3(i * 0.109, length, 0), 0.056, 0.019, GOLD, XAX)
	box(pivot, Vector3(-0.058, length * 0.72, 0), Vector3(0.135, 0.025, 0.023), RED)
	handles[k] = group(pivot, Vector3.UP * length)


func panic(k, root, side):
	var p: Vector3 = points[k]
	var base = group(root, p, k)
	base.rotation.y = side * PI / 2
	box(base, Vector3(0, 0, -0.039), Vector3(0.41, 0.63, 0.11), RED)
	box(base, Vector3(0, 0, 0.019), Vector3(0.35, 0.56, 0.03), BLACK)
	plaque(base, Vector3(0, 0.217, 0.057), "СТОП", 0.313)
	var pivot = group(base, Vector3(0, -0.122, 0.065))
	pivots[k] = pivot
	cyl(pivot, Vector3(0, 0.139, 0), 0.034, 0.31, RED)
	cyl(pivot, Vector3(0, 0.267, 0), 0.053, 0.306, mat("ec3827", 0.15, 0.16), XAX)
	handles[k] = group(pivot, Vector3(0, 0.267, 0))


func controls():
	lever("regulator","ТЯГА",RED,.325)
	lever("reverser","РЕВЕРС",WOOD,.325)
	lever("brake","ПОЕЗДНОЙ",BLUE,.325)
	lever("independent","ЛОКОМОТИВ",BLACK,.218)
	lever("sander","ПЕСОК",BRASS,.218)
	lever("damper","ПОДДУВ",COPPER,.394)
	panic("emergency_bridge",self,-1)
	driver_panel()
	panic("emergency", self, 1)
	var p: Vector3 = points.injector
	pipe(
		frame,
		[p + Vector3(0, -1.34, -0.056), p + Vector3(0, 0, -0.056), p + Vector3(0.304, 0, -0.056)],
		0.052,
		COPPER
	)
	for i in 3:
		cyl(frame, p + Vector3(0, -0.14 - i * 0.25, -0.06), 0.081, 0.09, BRASS, Vector3.ZERO, 8)
	make_wheel(p)
	plaque(frame, p + Vector3(0, -0.297, 0), "ИНЖЕКТОР", 0.496)
	var w: Vector3 = points.whistle
	rope = cyl(self, w, 0.014, 1, IVORY)
	pivots.whistle = group(self, w, "Whistle cord")
	ring(pivots.whistle, Vector3.ZERO, 0.087, 0.02, BRASS)
	handles.whistle = group(pivots.whistle, Vector3.DOWN * 0.087)
	cyl(frame, Vector3(w.x, 5.79, w.z), 0.09, 0.17, BRASS)
	plaque(frame, w + Vector3(0, 0.305, -0.054), "СВИСТОК", 0.436)


func driver_panel():
	# Side binnacles and the central signalling strip leave a clear view of the track.
	for s in [-1,1]:
		box(frame,Vector3(1.49*s,4.51,-7.226),Vector3(1.04,.724,.129),IRON)
		box(frame,Vector3(1.49*s,4.87,-7.23),Vector3(1.08,.061,.17),WOOD)
		for x in [.998,1.981]:
			for y in [4.23,4.81]:
				cyl(frame,Vector3(x*s,y,-7.15),.018,.027,BRASS,ZAX,8)
	box(frame,Vector3(0,4.115,-6.38),Vector3(3.88,.08,.19),WOOD)
	rod(frame,Vector3(-1.88,4.08,-6.249),Vector3(1.88,4.08,-6.249),.032,BRASS)
	box(frame,Vector3(0,4.325,-7.172),Vector3(1.92,.309,.115),BLACK)
	box(frame,Vector3(0,4.487,-7.155),Vector3(1.94,.027,.145),BRASS)
	for i in 4:
		var x=(i-1.5)*.314
		var at=Vector3(x,4.387,-7.096)
		cyl(frame,at,.072,.052,BRASS,ZAX)
		signals[i]=ball(self,at+Vector3.BACK*.031,Vector3(.096,.096,.052),BLACK)
		lettering(frame,Vector3(x,4.262,-7.10),["ВОДА","ТОПКА","БУКС","ТОРМОЗ"][i],.047,IVORY)
	# Only a warning repeater in the wheelhouse. The live steam gauge is on the boiler.
	var steam_at := Vector3(1.25, 4.68, -7.125)
	cyl(frame, steam_at, .138, .081, BLACK, ZAX, 32)
	cyl(frame, steam_at + Vector3.BACK * .042, .121, .022, BRASS, ZAX, 32)
	ring(frame, steam_at + Vector3.BACK * .058, .093, .012, IRON)
	signals[4] = ball(self, steam_at + Vector3.BACK * .055, Vector3(.173, .173, .091), BLACK)
	plaque(frame, steam_at + Vector3(0, -.211, -.028), "ПАР < 8 БАР", .438)
	var v=points.headlight
	rod(frame,v,Vector3(v.x,5.83,v.z),.036,RIM)
	box(frame,v,Vector3(.315,.245,.09),IRON)
	cyl(frame,v+Vector3.BACK*.05,.094,.035,BRASS,ZAX)
	headlight_knob=group(self,v+Vector3.BACK*.091)
	box(headlight_knob,Vector3.ZERO,Vector3(.043,.142,.046),IVORY)
	handles.headlight=headlight_knob
	plaque(frame,v+Vector3.UP*.191,"B   /   СВЕТ",.4)

func update_panel(s,c):
	headlight_knob.rotation.z=-.66 if s.get("headlight",true) else .66
	var states = [
		s.water < 55 or s.water >= 85,
		s.fire < c.lowCoalKg or s.draft_loss,
		s.slip,
		s.emergency or s.recharging or s.brake > 1 or s.independent > 1,
		s.pressure < 8,
	]
	for i in states.size():
		var hot = (
			(i == 0 and s.water < 25) or (i == 1 and s.fire <= 0)
			or (i == 3 and s.emergency) or (i == 4 and s.pressure < c.minBar)
		)
		signals[i].material_override=mat("ff4731" if hot else "ffb642",0.,2.1) if states[i] and s.voltage>5. else mat("2d2926")

func make_wheel(p: Vector3):
	var wheel = group(self, p, "Injector wheel")
	pivots.injector = wheel
	ring(wheel, Vector3.ZERO, 0.202, 0.028, BLUE)
	for i in 6:
		var angle := i * TAU / 6
		rod(wheel, Vector3.ZERO, Vector3(sin(angle), cos(angle), 0) * 0.188, 0.019, BLUE)
	cyl(wheel, Vector3.ZERO, 0.06, 0.16, BRASS, ZAX, 6)
	cyl(wheel, Vector3(0, 0.2, 0.063), 0.032, 0.123, GOLD, ZAX)
	handles.injector = group(wheel, Vector3(0, 0.2, 0.105))


func tender():
	var p := Vector3(-0.722, 0.52, 3.06)
	box(frame, p, Vector3(2.59, 1.06, 0.88), TEAL)
	for i in [-1, 1]:
		box(frame, p + Vector3(i * 1.249, 0.749, 0), Vector3(0.082, 0.7, 0.91), IRON)
		box(frame, p + Vector3(0, i * 0.446, -0.47), Vector3(2.574, 0.062, 0.075), BRASS)
	box(frame, p + Vector3(0, 0.897, 0.465), Vector3(2.56, 0.9, 0.092), IRON)
	bin = group(self, p + Vector3.UP * 0.675)
	for i in 86:
		cyl(
			bin,
			Vector3(
				rng.randf_range(-1.12, 1.12), rng.randf_range(-0.02, 0.199), rng.randf_range(-0.319, 0.31)
			),
			rng.randf_range(0.088, 0.198),
			0.232,
			[BLACK, IRON, "313535"][i % 3],
			Vector3(i, 0, i * 0.54),
			5,
			0.5
		)
	batch(bin)
	plaque(frame, p + Vector3(0, 0.146, -0.475), "У Г О Л Ь    •    Т Е Н Д Е Р", 1.17, Vector3(0, PI, 0))
	make_bucket()
	for i in 16:
		grains.append(cyl(self, Vector3.ZERO, 0.033, 0.061, BLACK, Vector3(i, 0, i), 5))


func make_bucket():
	bucket = group(self, Vector3.ZERO, "Coal scuttle")
	cyl(bucket, Vector3.ZERO, 0.178, 0.424, RIM, Vector3.ZERO, 18, 1.29)
	for y in [-0.187, 0.151, 0.205]:
		ring(bucket, Vector3.UP * y, 0.201 + y * 0.122, 0.016, BRASS, Vector3.ZERO)
	cyl(bucket, Vector3.UP * 0.215, 0.209, 0.013, BLACK)
	pipe(
		bucket,
		[
			Vector3(-0.215, 0.133, 0),
			Vector3(-0.186, 0.431, 0),
			Vector3(0.186, 0.431, 0),
			Vector3(0.215, 0.133, 0)
		],
		0.015,
		BRASS
	)
	cyl(bucket, Vector3.UP * 0.431, 0.032, 0.228, WOOD, XAX)
	contents = group(bucket, Vector3.UP * 0.22)
	for i in 13:
		cyl(
			contents,
			Vector3(0.127 * sin(i * 2.7), 0.027, 0.127 * cos(i * 2.7)),
			0.074,
			0.127,
			IRON,
			Vector3(i, i, 0),
			6
		)


func exterior():
	box(frame, Vector3(0, -0.354, -3.04), Vector3(3.23, 0.51, 13.55), BLACK)
	ark=preload("res://src/ark.gd").new()
	add_child(ark)
	ark.build(frame)
	valve_stem = cyl(self, Vector3(0, 3.925, -2.35), 0.159, 0.079, IRON)
	for side in [-1, 1]:
		box(frame, Vector3(side * 1.214, 0.035, -0.45), Vector3(0.39, 0.316, 1.4), IRON)
		var linkage = group(self, Vector3(side * 1.4, -0.65, -4.17))
		side_rods.append(linkage)
		box(linkage, Vector3.ZERO, Vector3(0.13, 0.122, 7.44), RIM)
		for i in 5:
			cyl(linkage, Vector3(0, 0, -3.72 + i * 1.86), 0.122, 0.187, BRASS, XAX, 12)
		batch(linkage)
		rod(frame, Vector3(side * 1.51, 1.185, -9.4), Vector3(side * 1.51, 1.185, -2.012), 0.048, BRASS)
		for j in 5:
			var z := -7.89 + j * 1.86
			var w = group(self, Vector3(side * 1.214, -0.65, z), "Driving wheel")
			shafts.append(w)
			ring(w, Vector3.ZERO, 0.744, 0.076, RIM, Vector3(0, 0, PI / 2))
			cyl(w, Vector3.ZERO, 0.16, 0.255, RED, XAX)
			for i in 6:
				box(w, Vector3.ZERO, Vector3(0.124, 0.081, 1.416), RED, Vector3(i * PI / 6, 0, 0))
			batch(w)
	for i in 48:
		var tint = mat("dee4e2" if i < 32 else "635f56", 0)
		tint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		tint.albedo_color.a = 0.36
		steam.append(ball(self, Vector3.ZERO, Vector3.ONE, tint))


# Only the presentation changes. The renderer evaluates each range against
# the actual camera, including free views and the articulated coach transforms.
func set_eco(enabled:bool):
	if enabled==eco: return
	eco=enabled
	if eco: limit_detail()
	else: restore_detail()

func restore_detail():
	for item in detail_ranges:
		var obj=item[0]
		if not is_instance_valid(obj): continue
		obj.visibility_range_end=item[1]
		obj.visibility_range_end_margin=item[2]
		obj.cast_shadow=item[3]
	detail_ranges.clear()
	for item in light_ranges:
		var light=item[0]
		if not is_instance_valid(light): continue
		light.distance_fade_enabled=item[1]
		light.distance_fade_begin=item[2]
		light.distance_fade_length=item[3]
	light_ranges.clear()

func limit_detail():
	for obj in find_children("*","GeometryInstance3D",true,false):
		var cutoff:=0.
		if obj is Label3D:
			# Preserve large signs down the aisle. Dial numerals are tiny.
			cutoff=clampf(obj.pixel_size*obj.font_size*180.,6.,22.)
		elif obj is MeshInstance3D or obj is MultiMeshInstance3D:
			if obj in steam or obj in pipe_view.spray: continue
			var extent:Vector3=obj.get_aabb().size*obj.global_basis.get_scale().abs()
			var longest:=extent[extent.max_axis_index()]
			if longest<=.32: cutoff=8. if longest<=.12 else 15.
		if cutoff==0.: continue
		detail_ranges.append([obj,obj.visibility_range_end,obj.visibility_range_end_margin,obj.cast_shadow])
		obj.visibility_range_end=cutoff
		obj.visibility_range_end_margin=.8
		obj.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for light in find_children("*","OmniLight3D",true,false):
		light_ranges.append([light,light.distance_fade_enabled,light.distance_fade_begin,light.distance_fade_length])
		light.distance_fade_begin=7.5
		light.distance_fade_length=3.
		light.distance_fade_enabled=true

func make_cars(g):
	if eco: restore_detail()
	if deck:
		deck.free()
	deck = group(self, Vector3.ZERO, "Wagons")
	car_nodes.clear()
	count = g.loco.s.cars.size()
	factory = preload("res://src/factory.gd").new()
	deck.add_child(factory)
	factory.build(count)
	pipe_view=preload("res://src/pipe_view.gd").new()
	factory.add_child(pipe_view)
	pipe_view.build(factory.sections)
	instruments.engine_room(factory.sections[1] if count else null)
	instruments.collect_lights(self)
	for i in count:
		var z := Crew.CAR_START + Crew.CAR_LEN * (i + 0.5)
		var base = group(deck, Vector3.BACK * z)
		if i<3:
			car_nodes.append(base)
			panic("emergency" + str(i), deck, -1)
			continue
		box(base, Vector3.DOWN * 0.153, Vector3(3.123, 0.3, 7.91), WOOD)
		for side in [-1, 1]:
			box(base, Vector3(side * 1.51, 0.48, 0), Vector3(0.114, 0.97, 7.94), TEAL)
			box(base, Vector3(side * 1.51, 1.012, 0), Vector3(0.141, 0.1, 7.94), BRASS)
			for j in [-3, -2, 2, 3]:
				cyl(base, Vector3(side * 1.049, -0.87, j), 0.601, 0.257, IRON, XAX)
		var cargo = group(base, Vector3(-0.499, 0, 0))
		car_nodes.append(cargo)
		for j in [-2, 0, 2]:
			box(cargo, Vector3(0, 0.742, j), Vector3(1.76, 1.484, 1.76), "996441")
			for x in [-0.73, 0.73]:
				box(cargo, Vector3(x, 0.756, j), Vector3(0.11, 1.55, 1.798), IRON)
		batch(cargo)
		panic("emergency" + str(i), deck, -1)
	if eco: limit_detail()


func aim(k):
	if instruments.handles.has(k):
		return instruments.handles[k].global_position
	if handles.has(k) and is_instance_valid(handles[k]):
		return handles[k].global_position
	if k == "bucket":
		return bucket.position
	return points.get(k, Vector3.ZERO)


func update(g, dt):
	clock += dt
	points = g.points
	var s = g.loco.s
	if count != s.cars.size():
		make_cars(g)
	pipe_view.update(s,clock)
	ark.update(s)
	update_panel(s,g.loco.c)
	for i in count:
		car_nodes[i].position.z = s.cars[i].shift
	for k in pivots:
		if not is_instance_valid(pivots[k]):
			continue
		if k.begins_with("emergency"):
			pivots[k].rotation.x = 0.1 + 1.93 * s.emergency_handle
		elif k == "injector":
			pivots[k].rotation.z = -TAU * s.injector / 50
		elif k == "whistle":
			var y: float = points.whistle.y - 0.16 * float(s.whistle)
			pivots[k].position.y = move_toward(pivots[k].position.y, y, dt * 1.6)
			rope.position.y = (5.82 + pivots[k].position.y) * 0.5
			rope.scale.y = 5.82 - pivots[k].position.y
		else:
			var v: float = (s.reverser + 100) / 200.0 if k == "reverser" else float(s[k]) / 100
			if k == "sander":
				v = float(s.sander)
			pivots[k].rotation.x = (
				move_toward(pivots[k].rotation.x, deg_to_rad(34 - 68 * v), dt * 8.0)
				if dt > 0
				else deg_to_rad(34 - 68 * v)
			)
	for k in needles:
		var v: float = absf(s.speed) * 3.6 if k == "speed" else (s.fire if k == "fuel" else s[k])
		needles[k][0].rotation.z = deg_to_rad(130 - 260 * clampf(v / needles[k][1], 0, 1))
	water.scale.y = maxf(0.0001, 0.57 * s.water / 100)
	water.position.y = points.water.y - 0.285 + water.scale.y / 2
	water_label.text = "%.1f%%" % s.water
	alarm.light_energy = 0 if s.alerts.is_empty() or s.voltage<5. else 0.83 + 0.6 * sin(clock * 7)
	lamp_glass.material_override = mat("401d18") if s.alerts.is_empty() or s.voltage<5. else mat("ff3218", 0, 1.5)
	door.rotation.y = -1.85 * smoothstep(0, 1, s.door)
	var heat: float = s.flame / (g.loco.c.burnMin + g.loco.c.burnPerPct * 100)
	for slot in vents:
		slot.visible = heat > 0.001
	for blade in shutters:
		blade.rotation.x = lerpf(1.53, 0.05, s.damper * 0.01)
	valve_stem.position.y = move_toward(valve_stem.position.y, 4.07 if s.relief else 3.925, dt * 0.7)
	fire_light.light_energy = heat * (0.14 + 3.9 * s.door) * (1 + 0.11 * sin(clock * 18))
	bin.position.y = 0.86 + 0.33 * s.coal / g.loco.c.tenderKg
	bin.visible = s.coal > 0
	bucket.position = g.bucket.pos
	bucket.rotation = Vector3.ZERO
	var pouring := 0.0
	var setting_down: bool = g.bucket.owner == 0 and g.time - g.bucket.placed_at < 0.83
	var carrier: int = g.bucket.placed_by if setting_down else g.bucket.owner
	if g.players.has(carrier):
		var player = g.players[carrier]
		bucket.rotation.y = player.yaw
		var raised: Vector3 = player.pos + Vector3(0, 0.622, -0.41).rotated(Vector3.UP, player.yaw)
		var lift: float = smoothstep(0.35, 0.80, g.time - g.bucket.picked_at)
		if setting_down:
			lift = 1 - smoothstep(0.03, 0.48, g.time - g.bucket.placed_at)
		bucket.position = bucket.position.lerp(raised, lift)
		if not setting_down and player.use in ["fire", "hopper"]:
			bucket.position = raised
			var v: float = sin(PI * player.progress)
			var destination := (
				Vector3(0, 1.002, -0.62) if player.use == "fire" else Vector3(-0.74, 1.2, 2.29)
			)
			bucket.position = bucket.position.lerp(destination, minf(1, v * 2.7))
			if player.use == "fire":
				pouring = minf(v * 1.47, 1)
				bucket.rotation.x = -1.92 * pouring
	instruments.update(self,g,clock)
	if g.players.has(carrier) and g.players[carrier].scoop: pouring=0.
	contents.visible = g.bucket.kg > 0
	contents.scale.y = maxf(0.01, g.bucket.kg / g.loco.c.bucketKg)
	for i in grains.size():
		var f = grains[i]
		f.visible = (pouring > 0.91 or s.sanding) and (not eco or observer_pos.z<9.)
		if not f.visible: continue
		var t := fposmod(clock * 2.6 + i * 0.073, 1)
		if pouring > 0.91:
			f.position = Vector3(sin(53 * i) * 0.11, 1.04 - 0.317 * t * t, -0.79 - 0.34 * t)
		else:
			f.position = Vector3((1 if i % 2 == 0 else -1) * 1.21, -0.51 - 0.92 * t, -7.12 + 0.144 * sin(i))
	for w in shafts:
		w.rotation.x = -s.wheel_angle
	for i in side_rods.size():
		var a: float = s.wheel_angle + PI * i
		side_rods[i].position.y = -0.65 + cos(a) * 0.443
		side_rods[i].position.z = -4.17 - sin(a) * 0.443
	for i in steam.size():
		var f = steam[i]
		var t := fposmod(clock * 0.72 + i * 0.063, 1)
		var smoke := i >= 32
		f.visible = (heat > 0 if smoke else (s.relief if i < 16 else s.whistle))
		if f.visible:
			f.position = Vector3(
				(1.12 if i%2 else -1.12)+0.21*sin(i)*t,
				7.53 + t * 2.8,
				(.1 if smoke else .45) + s.speed * t * 0.33
			)
			f.scale = Vector3.ONE * (0.192 + t * 1.13)
