extends SceneTree
const EngineModel = preload("res://src/engine.gd")
var failures := 0
var checks := 0


func check(ok: bool, label: String):
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", label)


func close(a, b, label, tol = 0.0001):
	check(absf(a - b) < tol, "%s  %.7f vs %.7f" % [label, a, b])


func advance(m, seconds):
	for i in roundi(seconds * 60):
		m.step(1.0 / 60)


func distance_to_stop(cars):
	var m = EngineModel.new()
	for i in cars:
		m.attach(60000)
	m.s.speed = 18
	m.s.brake = 100
	for i in 6000:
		m.step(1.0 / 60)
		if m.s.speed == 0:
			return m.s.position
	return INF


func _initialize():
	var m = EngineModel.new()
	var s = m.s
	close(s.mass, 360000, "масса")
	for pair in [
		[0, 0], [5, 0], [10, 20], [17.5, 24.5], [-40, 38], [55, 48], [70, 57], [85, 66], [100, 75]
	]:
		close(m.cutoff(pair[0]), pair[1], "отсечка")
	m.set_reverser(100)
	s.regulator = 100
	m.last_reg = 100
	for p in [6, 9, 12]:
		s.pressure = p
		s.main_bar = p # Isolated traction test at a known cylinder inlet pressure.
		s.sander = true
		m.motion(0.01)
		close(s.traction, 30000 * (p - 6), "тяга при " + str(p))
	s.speed = 20
	m.motion(0.01)
	close(s.traction, 60000, "мощность")
	check(m.set_reverser(-50) != "", "блокировка")
	s.speed = 0
	s.regulator = 0
	check(m.set_reverser(-50) != "", "нейтраль обязательна")
	m.set_reverser(0)
	check(m.set_reverser(-50) == "", "реверс назад")
	s.regulator = 40
	advance(m, 2)
	check(s.speed < 0, "задний ход")
	m = EngineModel.new()
	s = m.s
	s.speed = 20
	s.brake = 100
	advance(m, 0.35)
	close(s.cars[0].pipe, 5, "до волны")
	advance(m, 0.05)
	check(s.cars[0].pipe < 5 and s.cars[1].pipe == 5, "первый вагон")
	advance(m, 3)
	close(s.pipe, 2, "служебное")
	close(s.brake_n / s.mass, 0.45, "замедление")
	s.cars[0].line = false
	advance(m, 0.1)
	check(s.brake_n < 162000, "обрыв")
	s.cars[0].line = true
	m.emergency()
	s.brake = 0
	advance(m, 1.2)
	close(s.brake_n / s.mass, 0.8, "экстренное")
	check(s.emergency and m.emergency() != "", "сброс в движении")
	advance(m, 30)
	close(s.speed, 0, "остановка")
	check(s.cars[2].damage > 0, "смещение груза")
	m.emergency()
	advance(m, 19)
	close(s.pipe, 4.75, "зарядка")
	advance(m, 1.05)
	check(not s.recharging, "восстановление")
	advance(m, 1.2)  # the last wagon also needs the release wave
	s.independent = 100
	advance(m, 0.5)
	close(s.brake_n, 30000, "независимый")
	advance(m, 0.5)
	close(s.brake_n, 60000, "независимый макс")
	check(distance_to_stop(3) > distance_to_stop(0), "тормозной путь")
	m = EngineModel.new()
	s = m.s
	# Integrate the dynamic bed and check the conserved masses and energy.
	s.damper = 100
	var coal:=0.
	var steam:=0.
	var net:=0.
	for frame in 3600:
		m.step(1./60)
		coal+=s.burn/3600.
		steam+=s.production/3600.
		net+=s.steam_balance/3600.
	close(s.fire+coal,m.c.initialFireKg,"баланс угля")
	close(s.ash,coal*m.c.ashPerKg,"образование золы")
	check(s.production>180. and s.production<260., "выработка с горячей решётки")
	check(s.pressure>m.c.initialBar and s.pressure<=m.c.limitBar,"рост давления")
	close(s.water+steam*100./m.c.boilerL,m.c.initialWaterPct,"баланс воды")
	m=EngineModel.new()
	s=m.s
	s.injector = 100
	steam=0.
	net=0.
	for frame in 3600:
		m.step(1./60)
		steam+=s.production/3600.
		net+=s.steam_balance/3600.
	close(s.tank,m.c.tankL-m.c.injectorLMin,"резервуар")
	close(s.water,m.c.initialWaterPct+(m.c.injectorLMin-steam)*100./m.c.boilerL,"подпитка")
	close(s.pressure,m.c.initialBar+net/m.c.steamKgPerBar,"баланс тепла с подпиткой")
	close(s.demand,m.c.idleSteamMin+s.aux_demand+m.c.injectorSteamMin,"расход")
	s.pressure = 5
	advance(m, 1)
	close(s.flow, 0, "блокировка инжектора")
	close(m.stoke(25), 0, "закрытая дверца")
	s.opening = true
	advance(m, 0.6)
	close(s.door, 1, "дверца")
	s.fire = 290
	close(m.stoke(25), 10, "частичная выгрузка")
	advance(m, 11)
	check(s.draft_loss and s.production<90., "потеря тепла при открытой дверце")
	s.fire = 0
	advance(m, 15)
	check(s.production > 0 and s.production < 60, "угасание")
	advance(m, 15.1)
	close(s.production, 0, "угасание 30 с")
	m=EngineModel.new()
	s=m.s
	s.pressure=16.
	s.production=95.
	advance(m, 1)
	check(s.relief and s.pressure < 16, "клапан")
	advance(m, 60)
	check(not s.relief, "закрытие клапана")
	s.water = 9
	advance(m, 0.1)
	check(s.water_lock and not s.alerts.is_empty(), "защита")
	m = EngineModel.new()
	s = m.s
	s.rail = "snow"
	m.set_reverser(100)
	s.regulator = 100
	advance(m, 1)
	check(s.slip, "буксование")
	s.sander = true
	s.regulator = 60
	advance(m, 4)
	check(not s.slip, "сцепление")
	close(s.sand, 49.2, "песок")
	s.speed = 18
	advance(m, 1)
	close(s.sand, 49.2, "отключение")
	for mode in 3:
		m.whistle(mode)
		var total := 0.0
		for i in 120:
			total += m.signal_steam(1.0 / 60)
		close(total, [0.4, 1.8, 0.8][mode] * 2 / 1.8, "сигнал")
	long_run()
	print("PHYSICS ", checks, " checks, ", failures, " failures")
	quit(int(failures > 0))


func long_run():
	var m = EngineModel.new()
	var s = m.s
	m.set_reverser(90)
	s.regulator = 85
	s.damper = 65
	advance(m, 115)
	check(s.speed > 4 and s.pressure < 8. and s.speed <= 80.0 / 3.6, "потеря давления при затянутом разгоне")
	var cost: float = s.demand
	m.set_reverser(40)
	advance(m, 4)
	check(s.demand < cost, "экономичная отсечка")
	var water: float = s.water
	advance(m, 100)
	check(s.water < water, "расход воды при движении")
	s.injector = 80
	water = s.water
	advance(m, 120)
	check(s.water > water and s.tank < 12000, "подпитка при движении")
	s.regulator = 0
	s.brake = 100
	advance(m, 58)
	close(s.speed, 0, "служебная остановка")
	s.brake = 0
	advance(m, 14)
	s.grade = 9
	s.independent = 100
	advance(m, 2)
	close(s.speed, 0, "удержание на уклоне")
	s.independent = 0
	advance(m, 4)
	check(s.speed < 0, "откат на уклоне")
	s.grade = 0
	s.speed = 0
	s.sander = true
	s.sand = 50
	advance(m, 250.1)
	close(s.sand, 0, "конечный песок")
	check(not s.sanding, "пустая песочница")
	var old_mass: float = s.mass
	m.attach(87000)
	close(s.mass, old_mass + 87000, "сцепка")
	m.detach()
	close(s.mass, old_mass, "отцепка")
	var ratio = EngineModel.new()
	ratio.s.pressure = 12
	ratio.s.rail = "dry"
	ratio.set_reverser(100)
	ratio.s.regulator = 100
	ratio.last_reg = 100
	ratio.motion(0.01)
	var old_accel: float = ratio.s.accel
	ratio.attach(60000)
	ratio.motion(0.01)
	check(ratio.s.accel < old_accel, "зависимость от нагрузки")
	var empty = EngineModel.new()
	empty.s.tank = 0
	empty.s.injector = 100
	advance(empty, 1)
	close(empty.s.flow, 0, "пустой резервуар")
	check(not empty.s.alerts.is_empty(), "отказ инжектора")
