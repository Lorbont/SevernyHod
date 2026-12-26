extends RefCounted

# Units at the integration boundary: metres, seconds, kg, bar, percent.
# Only the authority advances the model. The JSON-compatible state also drives all instruments.
signal sound(kind: String, source: String)
signal whistle_heard(position: Vector3, player_range: float, enemy_range: float)
signal consist_changed

var c: Dictionary
var s: Dictionary
var history: Array = []
var last_reg := 0.0
var surge := 0.0
var slip_time := 0.0
var grip_time := 0.0
var wheel_excess := 0.0
var last_direction := 0
var neutral_passed := true
var embers := 0.0
var last_fire := 0.0
var door_timer := 0.0
var whistle_program: Array = []
var previous_alerts := {}
var clock := 0.0
var previous_brake := 0.0
var brake_reserve := 1.0
var workshop_steam := 0.0


func _init(config = null):
	c = (
		config
		if config != null
		else JSON.parse_string(FileAccess.get_file_as_string("res://locomotive.json"))
	)
	s = {
		"regulator": 0.0,
		"reverser": 0.0,
		"brake": 0.0,
		"independent": 0.0,
		"pipe": c.pipeBar,
		"cylinder": 0.0,
		"brake_n": 0.0,
		"coupling_n": 0.0,
		"emergency": false,
		"recharging": false,
		"emergency_handle": 0.0,
		"reserve": 1.0,
		"cars": [],
		"mass": c.engineKg,
		"speed": 0.0,
		"wheel_speed": 0.0,
		"wheel_angle": 0.0,
		"position": 0.0,
		"traction": 0.0,
		"accel": 0.0,
		"cutoff": 0.0,
		"grade": 0.0,
		"rail": "dry",
		"tunnel": false,
		"slip": false,
		"slip_ratio": 0.0,
		"sander": false,
		"sanding": false,
		"sand": c.sandKg,
		"mu": c.adhesion.dry,
		"fire": c.initialFireKg,
		"coal": c.tenderKg,
		"door": 0.0,
		"opening": false,
		"damper": c.initialDamperPct,
		"burn": 0.0,
		"flame": 0.0,
		"production": 0.0,
		"demand": 0.0,
		"injector": 0.0,
		"flow": 0.0,
		"water": c.initialWaterPct,
		"tank": c.tankL,
		"pressure": c.initialBar,
		"temperature": c.initialTemperature,
		"relief": false,
		"water_lock": false,
		"whistle": false,
		"signals": 0,
		"alerts": [],
		"draft_loss": false,
		"load": 0.0
	}
	for i in int(c.carCount):
		attach(c.carKg)
	last_fire = (c.burnMin + c.burnPerPct * c.initialDamperPct) * minf(1, s.fire / c.lowCoalKg)


func attach(kg: float, condition := 1.0, secured := false):
	assert(kg > 0)
	s.cars.append(
		{
			"kg": kg,
			"condition": clampf(condition, 0, 1),
			"line": true,
			"pipe": s.pipe,
			"secured": secured,
			"shift": 0.0,
			"damage": 0.0,
			"stress": 0.0,
			"force": 0.0
		}
	)
	s.mass += kg
	consist_changed.emit()


func detach():
	if s.cars.is_empty():
		return null
	var car = s.cars.pop_back()
	s.mass -= car.kg
	consist_changed.emit()
	return car


func cutoff(p: float) -> float:
	var a := absf(p)
	if a <= c.neutral:
		return 0
	for i in range(1, c.cutoffs.size()):
		var low = c.cutoffs[i - 1]
		var high = c.cutoffs[i]
		if a <= high[0]:
			return remap(a, low[0], high[0], low[1], high[1])
	return c.cutoffs.back()[1]


func set_reverser(value: float) -> String:
	var v := clampf(value, -100, 100)
	var direction := 0 if absf(v) <= c.neutral else int(signf(v))
	if direction == 0:
		s.reverser = v
		neutral_passed = true
		return ""
	if (
		(absf(s.speed) * 3.6 > c.reverseLockKmh and direction * s.speed < 0)
		or (last_direction != 0 and last_direction != direction and absf(s.speed) > 0.02)
	):
		return "Для смены направления остановите состав"
	if last_direction != 0 and direction != last_direction:
		if s.regulator > 0.01:
			return "Сначала закройте регулятор"
		if not neutral_passed:
			return "Проведите рычаг через нейтраль"
	s.reverser = v
	last_direction = direction
	neutral_passed = false
	return ""


func emergency() -> String:
	if s.emergency:
		if absf(s.speed) > 0.001:
			return "Сброс возможен только после остановки"
		s.emergency = false
		s.recharging = true
		s.brake = 0.0
		sound.emit("release", "brake")
	else:
		s.emergency = true
		s.recharging = false
		s.pipe = 0.0
		sound.emit("emergency", "brake")
	s.emergency_handle = float(s.emergency)
	return ""


func brake_fraction(bar: float) -> float:
	var drop := float(c.pipeBar - bar)
	var service := clampf(drop / c.serviceDropBar, 0, 1)
	var extra := clampf((drop - c.serviceDropBar) / (c.pipeBar - c.serviceDropBar), 0, 1)
	return lerpf(service * c.serviceDecel * brake_reserve, c.emergencyDecel, extra)


func brakes(dt: float) -> float:
	var target: float = c.pipeBar - c.serviceDropBar * s.brake * 0.01
	if s.emergency:
		s.pipe = 0.0
	elif s.recharging:
		s.pipe = move_toward(s.pipe, c.pipeBar, c.pipeRestoreBarSec * dt)
		if s.pipe >= c.pipeBar:
			s.recharging = false
	else:
		if s.brake > previous_brake and target < s.pipe and previous_brake < 0.01:
			brake_reserve = lerpf(0.65, 1.0, s.pipe / c.pipeBar)
		var rate: float = c.pipeApplyBarSec if target < s.pipe else c.pipeRestoreBarSec
		s.pipe = move_toward(s.pipe, target, rate * dt)
	if s.pipe >= c.pipeBar:
		brake_reserve = 1.0
	previous_brake = s.brake
	s.reserve = brake_reserve
	history.append([clock, s.pipe])
	var n: int = s.cars.size()
	var oldest: float = clock - c.firstDelaySec - c.nextDelaySec * maxi(0, n - 1)
	while history.size() > 1 and history[1][0] <= oldest + 0.000001:
		history.pop_front()
	s.cylinder = move_toward(s.cylinder, s.independent * 0.01, dt / c.independentSec)
	var engine_force: float = (
		brake_fraction(s.pipe) * c.referenceBrakeKg * c.engineServiceShare + s.cylinder * c.independentN
	)
	var total := minf(engine_force, c.engineKg * c.gravity * s.mu)
	var unit_mass: float = c.referenceBrakeKg * (1.0 - c.engineServiceShare) / c.referenceCars
	var sample := history.size() - 1
	for i in n:
		var car = s.cars[i]
		var arrival: float = clock - c.firstDelaySec - c.nextDelaySec * i
		while sample >= 0 and history[sample][0] > arrival + 0.000001:
			sample -= 1
		if sample >= 0 and car.line:
			car.pipe = history[sample][1]
		var decel := brake_fraction(car.pipe) if car.line else 0.0
		car.force = minf(decel * unit_mass * car.condition, car.kg * c.gravity * c.adhesion[s.rail])
		total += car.force
		car.stress = move_toward(car.stress, decel / c.emergencyDecel, dt * 0.6)
		if not car.secured and absf(s.speed) > 0.8 and decel > c.serviceDecel + 0.1:
			var before: float = car.shift
			car.shift = move_toward(before, -signf(s.speed) * 0.68, dt * 0.8)
			if absf(car.shift) >= 0.68 and absf(before) < 0.68:
				car.damage = minf(1, car.damage + absf(s.speed) / 65.0)
				sound.emit("impact", "emergency" + str(i))
	return total


func motion(dt: float):
	var kmh := absf(s.speed) * 3.6
	var sand_factor := clampf((c.sandStopKmh - kmh) / (c.sandStopKmh - c.sandFadeKmh), 0, 1)
	s.sanding = s.sander and s.sand > 0.00001 and sand_factor > 0
	if s.sanding:
		s.sand = maxf(0, s.sand - c.sandKgSec * dt)
	s.mu = minf(c.maxAdhesion, c.adhesion[s.rail] + (c.sandBonus * sand_factor if s.sanding else 0.0))
	s.brake_n = brakes(dt)
	s.cutoff = cutoff(s.reverser)
	var pf := clampf((s.pressure - c.minBar) / (c.nominalBar - c.minBar), 0, 1)
	var demand: float = pf * s.regulator * 0.01 * s.cutoff / 75.0
	if s.emergency or s.recharging or s.water_lock or s.get("parked",false):
		demand = 0.0
	var effort: float = minf(c.maxForceN, c.maxPowerW / maxf(0.1, absf(s.speed))) * demand
	# A fast valve opening temporarily unloads the driving axles.
	surge = clampf(surge + maxf(0, s.regulator - last_reg) * 0.006 - dt * 0.18, 0, 0.42)
	last_reg = s.regulator
	var limit: float = s.mu * c.gravity * c.drivenKg * (1 - surge * clampf(1.0 - kmh / 18, 0, 1))
	var excess := maxf(0.0, (effort - limit) / maxf(1, limit))
	wheel_excess = move_toward(wheel_excess, excess * 5.0, dt * 3.5)
	s.slip_ratio = wheel_excess / maxf(1.0, absf(s.speed))
	slip_time = slip_time + dt if s.slip_ratio > c.slipEnter else 0
	grip_time = grip_time + dt if s.slip_ratio < c.slipExit else 0
	if slip_time > c.slipEnterSec:
		s.slip = true
	if grip_time >= c.slipExitSec:
		s.slip = false
	s.traction = signf(s.reverser) * minf(limit, effort) * (1.0 - c.slipLoss if s.slip else 1.0)
	var slope: float = s.mass * c.gravity * sin(atan(s.grade / 1000.0))
	var resistance: float = s.mass * c.gravity * c.rollingResistance + c.airResistance * s.speed * s.speed
	var net_drive: float = s.traction - slope
	var v: float = s.speed + dt * net_drive / s.mass
	# Static friction and brakes must never accelerate a stopped train backwards.
	v = move_toward(v, 0, (resistance + s.brake_n) * dt / s.mass)
	v = clampf(v, -c.maxKmh / 3.6, c.maxKmh / 3.6)
	if s.get("parked",false):
		v = 0.0
	s.accel = (v - s.speed) / dt
	s.position += (s.speed + v) * 0.5 * dt
	s.speed = v
	s.wheel_speed = v + signf(s.reverser if s.reverser != 0 else 1) * wheel_excess
	s.wheel_angle = fposmod(s.wheel_angle + dt * s.wheel_speed / 0.82, TAU)
	var tail: float = s.mass - c.engineKg
	var wagon_brakes := 0.0
	for car in s.cars:
		wagon_brakes += car.force
	s.coupling_n = (
		tail * (s.accel + slope / s.mass) + signf(v) * (wagon_brakes + resistance * tail / s.mass)
	)
	s.load = absf(s.coupling_n) / c.maxForceN


func stoke(kg: float) -> float:
	if s.door < 1 or not s.opening:
		return 0
	var accepted := clampf(kg, 0, c.fireboxKg - s.fire)
	s.fire += accepted
	return accepted


func furnace(dt: float):
	s.door = move_toward(s.door, float(s.opening), dt / c.doorSec)
	if absf(s.door - float(s.opening)) < 0.00001:
		s.door = float(s.opening)
	if s.door >= 1:
		door_timer += dt
	elif s.door <= 0:
		door_timer = 0.0
	s.draft_loss = door_timer > c.draftLossSec
	var fuel: float = c.burnMin + c.burnPerPct * s.damper
	s.burn = minf(s.fire * 60.0 / dt, fuel)
	if s.fire > 0:
		last_fire = fuel * minf(1.0, s.fire / c.lowCoalKg)
		s.flame = last_fire
		embers = c.embersSec
		s.fire = maxf(0, s.fire - s.burn * dt / 60.0)
	else:
		embers = maxf(0, embers - dt)
		s.flame = last_fire * embers / c.embersSec
	s.production = minf(
		s.water * c.boilerL * 0.01 * 60.0 / dt,
		s.flame * c.steamPerCoal * (1 - c.draftPenalty if s.draft_loss else 1)
	)


func whistle(mode: int) -> bool:
	if not whistle_program.is_empty() or s.pressure < 0.1:
		return false
	var short: float = c.whistleShortSec
	whistle_program = (
		[[true, short]]
		if mode == 0
		else (
			[[true, c.whistleLongSec]]
			if mode == 1
			else [[true, short], [false, c.whistleGapSec], [true, short]]
		)
	)
	s.signals += 1
	var f: float = c.indoorRangeFactor if s.tunnel else 1.0
	whistle_heard.emit(Vector3(0, 3.8, -s.position - 3.7), c.audiblePlayerM * f, c.audibleEnemyM * f)
	return true


func signal_steam(dt: float) -> float:
	var used := 0.0
	s.whistle = false
	while not whistle_program.is_empty() and dt > 0.0000001:
		var phase = whistle_program[0]
		var part := minf(dt, phase[1])
		s.whistle = phase[0]
		if s.whistle:
			used += part * c.whistleLongKg / c.whistleLongSec
		phase[1] -= part
		dt -= part
		if phase[1] < 0.0000001:
			whistle_program.pop_front()
	return used


func boiler(dt: float):
	var minutes := dt / 60.0
	var available := minf(s.tank, (100 - s.water) * c.boilerL * 0.01 + s.production * minutes)
	s.flow = (
		minf(c.injectorLMin * s.injector * 0.01, available / minutes) if s.pressure >= c.minBar else 0.0
	)
	s.tank = maxf(0, s.tank - s.flow * minutes)
	var factor := lerpf(c.minSpeedFactor, 1, clampf(absf(s.speed) * 3.6 / c.maxKmh, 0, 1))
	var steam_valve: float = 0 if s.emergency or s.recharging or s.water_lock else s.regulator * 0.01
	s.demand = (
		c.idleSteamMin
		+ c.cylindersSteamMin * steam_valve * s.cutoff / 75.0 * factor
		+ c.injectorSteamMin * s.flow / c.injectorLMin
	)
	s.demand += (signal_steam(dt) + workshop_steam) / minutes
	workshop_steam = 0.0
	s.water = clampf(s.water + (s.flow - s.production) * 100 / c.boilerL * minutes, 0, 100)
	var loss: float = c.reliefKgMin if s.relief else 0
	s.pressure = clampf(
		s.pressure + (s.production - s.demand - loss) * minutes / c.steamKgPerBar, 0, c.limitBar
	)
	if s.pressure >= c.limitBar and not s.relief:
		s.relief = true
		sound.emit("relief", "valve")
	elif s.relief and s.pressure <= c.reliefCloseBar:
		s.relief = false
	if s.water < 10:
		s.water_lock = true
	if s.water >= 10 and absf(s.speed) < 0.01:
		s.water_lock = false
	var target: float = (
		130
		+ 4 * s.pressure
		+ 5 * s.flame
		- 22 * s.flow / c.injectorLMin
		- 0.1 * s.demand
		+ maxf(0, 40 - s.water) * 2
	)
	s.temperature = lerpf(s.temperature, target, 1 - exp(-dt / 45.0))


func warnings():
	var alerts := {}
	if s.emergency:
		alerts["ЭКСТРЕННОЕ ТОРМОЖЕНИЕ"] = true
	elif s.recharging:
		alerts["ЗАРЯДКА МАГИСТРАЛИ"] = false
	if s.slip:
		alerts["БУКСОВАНИЕ"] = true
	if s.water_lock:
		alerts["ОСТАНОВИТЕСЬ • НЕТ ВОДЫ"] = true
	elif s.water < 25:
		alerts["ВОДА • КРИТИЧЕСКИ МАЛО"] = true
	elif s.water < 40:
		alerts["ВОДА • НИЗКИЙ УРОВЕНЬ"] = false
	elif s.water < 55:
		alerts["ПОПОЛНИТЕ КОТЁЛ"] = false
	elif s.water >= 85:
		alerts["ВЫСОКИЙ УРОВЕНЬ ВОДЫ"] = false
	if s.pressure < c.minBar:
		alerts["НЕТ ДАВЛЕНИЯ ДЛЯ ТЯГИ"] = true
	elif s.pressure < 8:
		alerts["НИЗКОЕ ДАВЛЕНИЕ"] = false
	elif s.pressure > 15:
		alerts["ВЫСОКОЕ ДАВЛЕНИЕ"] = true
	if s.relief:
		alerts["СБРОС ПАРА"] = false
	if s.fire < c.lowCoalKg:
		alerts["МАЛО УГЛЯ В ТОПКЕ"] = s.fire <= 0
	if s.injector > 0 and s.flow == 0 and s.water < 100:
		alerts["ИНЖЕКТОР • НЕТ ПОДАЧИ"] = true
	if s.temperature > 250:
		alerts["ПЕРЕГРЕВ"] = true
	elif s.temperature > 230:
		alerts["ВЫСОКАЯ ТЕМПЕРАТУРА"] = false
	if s.draft_loss:
		alerts["ЗАКРОЙТЕ ТОПКУ"] = false
	s.alerts = alerts.keys()
	for k in previous_alerts.keys():
		if not alerts.has(k):
			previous_alerts.erase(k)
	for k in alerts:
		if not previous_alerts.has(k) or (alerts[k] and clock - previous_alerts[k] >= c.alarmRepeatSec):
			previous_alerts[k] = clock
			sound.emit("alarm" if alerts[k] else "bell", "pressure")


func step(dt: float):
	clock += dt
	s.mass = c.engineKg
	for car in s.cars:
		s.mass += car.kg
	motion(dt)
	furnace(dt)
	boiler(dt)
	warnings()
