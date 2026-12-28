extends RefCounted

const EngineModel = preload("res://src/engine.gd")
const ANALOG = ["regulator", "reverser", "brake", "independent", "damper", "injector"]
const REACH = 1.65
const CAR_START = 3.65
const CAR_LEN = 8.0
const POINTS = {
	"regulator": Vector3(1.02, 1.42, -0.96),
	"reverser": Vector3(1.48, 1.33, -0.91),
	"brake": Vector3(1.85, 1.26, -0.46),
	"independent": Vector3(1.85, 1.14, 0.12),
	"sander": Vector3(1.87, 1.33, 0.68),
	"whistle": Vector3(1.04, 1.94, -0.75),
	"injector": Vector3(-1.48, 1.39, -1.10),
	"damper": Vector3(-0.88, 1.13, -1.06),
	"door": Vector3(0.39, 0.92, -1.09),
	"fire": Vector3(0, 0.91, -1.28),
	"hopper": Vector3(-0.74, 1.05, 2.59),
	"emergency": Vector3(-1.91, 1.35, 0.22),
	"pressure": Vector3(0, 2.09, -1.23),
	"temperature": Vector3(-0.51, 1.98, -1.23),
	"pipe": Vector3(0.51, 1.98, -1.23),
	"water": Vector3(-0.56, 1.48, -1.19),
	"tank": Vector3(-1.77, 1.76, -1.26),
	"coal": Vector3(-1.31, 1.76, -1.26),
	"speed": Vector3(1.37, 1.79, -1.23),
	"sand": Vector3(1.82, 1.75, -1.23),
	"fuel": Vector3(0.0, 1.54, -1.25),
	"valve": Vector3(0, 3.8, -2.35)
}
const LABELS = {
	"regulator": "Регулятор тяги",
	"reverser": "Реверс",
	"brake": "Поездной тормоз",
	"independent": "Независимый тормоз",
	"damper": "Поддув",
	"injector": "Инжектор",
	"door": "Дверца топки",
	"fire": "Топка",
	"hopper": "Угольный бункер",
	"bucket": "Угольное ведро",
	"whistle": "Паровой свисток",
	"sander": "Песочница",
	"emergency": "Аварийный тормоз",
	"pressure": "Давление котла",
	"pipe": "Магистраль",
	"temperature": "Температура",
	"water": "Водомерное стекло",
	"tank": "Вода в тендере",
	"coal": "Уголь в тендере",
	"speed": "Скорость",
	"sand": "Запас песка",
	"fuel": "Уголь в топке"
}
const READ_ONLY = [
	"pressure", "pipe", "water", "temperature", "tank", "coal", "speed", "sand", "fuel", "valve"
]
signal rejected(id: int, reason: String)
var loco = EngineModel.new()
var stock = preload("res://src/stock.gd").new()
const Expedition=preload("res://src/expedition.gd")
var battle = preload("res://src/battle.gd").new()
var seen_revision := -1
var players := {}
var locks := {}
var points := POINTS.duplicate()
var bucket := {
	"owner": 0, "kg": 0.0, "pos": Vector3(-0.6, 0.35, 2.02),
	"picked_at": -1.0, "placed_at": -1.0, "placed_by": 0
}
var enemies := []
var route_enabled := true
var input_time := {}
var last_command := {}
var time := 0.0


func _init():
	stock.sound.connect(loco.sound.emit)
	rebuild()
	loco.consist_changed.connect(rebuild)
	loco.whistle_heard.connect(hear)


func rebuild():
	points = POINTS.duplicate()
	for i in loco.s.cars.size():
		points["emergency" + str(i)] = Vector3(1.57 if i < 2 else 1.38, 1.35, CAR_START + (0.66 if i < 2 else 1.3) + i * CAR_LEN)
	points.bucket = bucket.pos
	for k in stock.data.sites:
		var at: Vector3 = stock.data.sites[k].pos
		if (at.y< -0.5 or absf(at.x)>2.08 or at.z <= CAR_START + loco.s.cars.size() * CAR_LEN) and k not in stock.data.carried.values():
			points[k] = at
	seen_revision = stock.data.revision


func hear(pos: Vector3, _range: float, radius: float):
	for e in enemies:
		if e.pos.distance_to(pos) <= radius:
			e.target = pos
			e.search = 55.0


func environment(dt: float):
	var s = loco.s
	var d := fposmod(s.position, 1800.0)
	var climate=stock.field.terrain.climate
	climate.setup(stock.data.world_seed)
	s.rail=climate.rail(climate.sample(0,s.position+23.65))
	s.grade = preload("res://src/route.gd").grade(s.position)
	s.tunnel = d > 1220 and d < 1440
	var zone := floori(s.position / 260)
	for i in range(zone - 3, zone + 5):
		if not enemies.any(func(e): return not e.has("guard") and e.id == i):
			enemies.append(
				{
					"id": i,
					"pos": Vector3(11 if i % 2 == 0 else -14, 0, -i * 260 - 42),
					"search": 0.0,
					"target": Vector3.ZERO
				}
			)
	for e in enemies.duplicate():
		if e.has("guard"):
			continue
		if absf(e.pos.z + s.position) > 1450:
			enemies.erase(e)
		elif e.search > 0:
			e.search -= dt
			e.pos = e.pos.move_toward(Vector3(signf(e.pos.x) * 3.1, 0, e.target.z), dt * 2.7)


func join(id: int):
	if players.has(id):
		return
	stock.join(id)
	var index := 0
	while players.values().any(func(player): return player.slot == index):
		index += 1
	players[id] = {
		"fight":battle.default_state(),
		"pos": Vector3(0.79 if index % 2 == 0 else -0.74, 0, 0.29 + 0.46 * (index / 2 % 4)),
		"yaw": 0.0,
		"pitch": -0.18,
		"move": Vector2.ZERO,
		"slot": index,
		"use": "",
		"arm": 1,
		"started_at": 0.0,
		"target": 0.0,
		"progress": 0.0,
		"walk": 0.0,
		"seq": -1
	}
	input_time[id] = time
	last_command[id] = -1


func leave(id: int):
	if not players.has(id):
		return
	release(id)
	drop(id)
	stock.leave(self,id)
	players.erase(id)
	input_time.erase(id)
	last_command.erase(id)


func walk(id: int, movement: Vector2, yaw: float, pitch: float):
	if not players.has(id) or not movement.is_finite() or not is_finite(yaw) or not is_finite(pitch):
		return
	var p = players[id]
	p.move = movement.limit_length()
	p.yaw = wrapf(yaw, -PI, PI)
	p.pitch = clampf(pitch, -1.35, 1.3)
	input_time[id] = time


func reachable(id: int, key: String) -> bool:
	if stock.data.sites.has(key):
		return stock.nearby(self,id,key)
	if not points.has(key) or not players.has(id):
		return false
	var a: Vector3 = players[id].pos + Vector3.UP * 1.25
	var b: Vector3 = points[key]
	if key == "door":
		b = door_handle()
	if a.distance_to(b) > REACH:
		return false
	# Solid back of the coal bunker separates the cab from the first wagon.
	if a.z > 2.65 and b.z <= 2.65 and b.x < 0.7:
		return false
	return true


func door_handle() -> Vector3:
	var hinge := Vector3(-0.536, 0.89, -1.079)
	return hinge + Vector3(0.939, 0, 0.23).rotated(Vector3.UP, -1.85 * smoothstep(0, 1, loco.s.door))


func drop(id: int):
	if bucket.owner != id:
		return
	var pos: Vector3 = players[id].pos
	bucket.pos = (
		constrain(pos, pos + Vector3(0, 0, -0.56).rotated(Vector3.UP, players[id].yaw)) + Vector3.UP * 0.32
	)
	bucket.pos.y=maxf(bucket.pos.y,stock.field.terrain.WATER+.26)
	points.bucket = bucket.pos
	bucket.owner = 0
	bucket.placed_at = time
	bucket.placed_by = id
	loco.sound.emit("click", "bucket")


func fail(id: int, msg: String):
	rejected.emit(id, msg)
	return false


func start(id: int, key: String, mode := 0, seq := 0) -> bool:
	if not players.has(id) or seq <= last_command[id]:
		return false
	last_command[id] = seq
	var p = players[id]
	var s = loco.s
	if p.fight.life<=0: return false
	if not reachable(id, key) or key in READ_ONLY:
		return fail(id, "Подойдите ближе")
	var emergency := key.begins_with("emergency")
	if p.fight.hand!="" and not emergency:
		return fail(id,"Сначала уберите оружие клавишей Q")
	if emergency:
		battle.clear_hand(p.fight)
	if key=="regulator" and s.get("parked",false):
		return fail(id,"Сначала поднимите трап в третьем вагоне")
	if stock.data.carried.has(id):
		if not emergency:
			return fail(id,"Сначала поставьте ящик клавишей G")
		stock.place(self,id)
		stock.data.revision += 1
	if not p.use.is_empty():
		if not emergency:
			return false
		release(id)
	if locks.has(key):
		return fail(id, "Механизм занят")
	if emergency and locks.has("panic"):
		return fail(id, "Рычаг уже перемещают")
	if key == "brake" and (s.emergency or s.recharging):
		return fail(id, "Магистраль заблокирована")
	if key == "door":
		if (s.door > 0 and s.door < 1) or locks.has("fire"):
			return fail(id, "Дверца занята")
		s.opening = not s.opening
		loco.sound.emit("hinge", "door")
	elif key == "bucket":
		if bucket.owner != 0:
			return false
		bucket.owner = id
		bucket.picked_at = time
		loco.sound.emit("click", "bucket")
		return true
	elif key == "whistle":
		if mode < 0 or mode > 2 or not loco.whistle(mode):
			return fail(id, "Свисток недоступен")
	elif key == "hopper":
		if bucket.owner != id:
			return fail(id, "Возьмите ведро у бункера")
		if s.coal <= 0:
			return fail(id, "В тендере нет угля")
		if bucket.kg >= loco.c.bucketKg:
			return fail(id, "Ведро полное")
	elif key == "fire":
		if s.door < 1 or not s.opening:
			return fail(id, "Сначала откройте дверцу")
		if bucket.owner != id or bucket.kg <= 0:
			return fail(id, "Принесите уголь")
		if s.fire >= loco.c.fireboxKg:
			return fail(id, "Топка полная")
	elif key == "sander":
		s.sander = true
	elif emergency:
		if s.emergency and absf(s.speed) > 0.001:
			return fail(id, "Дождитесь остановки")
		locks.panic = id
	elif key in ANALOG:
		p.target = s[key]
	else:
		return false
	locks[key] = id
	var local_goal: Vector3 = (points[key] - p.pos).rotated(Vector3.UP, -p.yaw)
	p.arm = int(key in ["whistle", "injector"] or (key != "door" and local_goal.x >= -0.02))
	p.started_at = time
	p.use = key
	p.seq = seq
	p.progress = 0.0
	input_time[id] = time
	loco.sound.emit("click", key)
	return true


func adjust(id: int, seq: int, delta: float):
	if not players.has(id) or not is_finite(delta):
		return
	var p = players[id]
	if p.seq == seq and p.use in ANALOG:
		p.target = clampf(p.target + clampf(delta, -200, 200), -100 if p.use == "reverser" else 0, 100)


func release(id: int, seq: int = -1):
	if not players.has(id):
		return
	var p = players[id]
	if p.use == "" or (seq >= 0 and seq != p.seq):
		return
	if p.use == "sander":
		loco.s.sander = false
	if p.use.begins_with("emergency"):
		locks.erase("panic")
		loco.s.emergency_handle = float(loco.s.emergency)
	locks.erase(p.use)
	p.use = ""
	p.progress = 0.0


func constrain(old: Vector3, pos: Vector3) -> Vector3:
	if stock.data.deployed and stock.field.fraction(self)>=1 and (stock.field.offboard(old) or (pos.x>2.08 and absf(old.z-23.65)<=0.72)):
		return Expedition.collision(self,old,stock.field.outside(self,old,pos))
	pos.y=0.0
	pos.z = clampf(pos.z, -0.43, CAR_START + loco.s.cars.size() * CAR_LEN - 0.3)
	if pos.z>=19.05 and pos.z<27.35:
		var opening:bool=stock.data.deployed and stock.field.fraction(self)>=1 and absf(pos.z-23.65)<=0.72
		pos.x=clampf(pos.x,-0.87,2.08 if opening else 1.65)
		if pos.z<19.94:
			pos.x=minf(pos.x,1.23)
		return pos
	pos.x = clampf(pos.x, -1.72, 1.72)
	if pos.x > 1.49 and pos.z < 1.02:
		if old.z >= 1.02:
			pos.z = 1.02
		else:
			pos.x = 1.49
	if pos.z > 2.37 and pos.z < 3.8 and pos.x < 0.78:
		if old.z <= 2.37:
			pos.z = 2.37
		elif old.z >= 3.8:
			pos.z = 3.8
		else:
			pos.x = 0.78
	if pos.z >= 3.45 and pos.z < 4.12 or pos.z >= 19.05:
		pos.x = clampf(pos.x, 0.74, 1.19)
	elif pos.z >= 4.12:
		var width := 0.84 if pos.z < 11.6 else 0.92
		if pos.z < 4.68 or pos.z > 18.83:
			width = 1.26
		pos.x = clampf(pos.x, -width, width)
	if old.z >= 4.12 and pos.z < 4.12 and old.x < 0.7:
		pos.z = 4.12
		pos.x = old.x
	if old.z < 27.35 and pos.z >= 27.35 and old.x < 0.7:
		pos.z = 27.34
		pos.x = old.x
	# Keep the crew on the free side of the solid door as the hinge swings.
	if loco.s.door > 0.1 and pos.z < 0.44:
		var hinge := Vector3(-0.536, 0, -1.079)
		var end := hinge + Vector3.RIGHT.rotated(Vector3.UP, -1.85 * smoothstep(0, 1, loco.s.door)) * 1.08
		var surface := Geometry3D.get_closest_point_to_segment(pos, hinge, end)
		var n: Vector3 = pos - surface
		if n.length() < 0.315:
			pos = surface + (n.normalized() if n.length() > 0.001 else Vector3.RIGHT) * 0.315
			pos.z = maxf(-0.43, pos.z)
	return pos


func tick_player(id: int, dt: float):
	var p = players[id]
	if time - input_time[id] > 1:
		p.move = Vector2.ZERO
		release(id)
	var d := Vector3(p.move.x, 0, p.move.y).rotated(Vector3.UP, p.yaw)
	if p.fight.life<=0: d=Vector3.ZERO
	elif p.fight.aim: d*=0.56
	var moving: float = dt * minf(stock.speed(id), 2.15 if bucket.owner == id else 3.1)
	if stock.field.offboard(p.pos): moving*=stock.field.terrain.pace(self,p.pos)
	var vest=stock.Vest.worn(stock,id)
	var stamina:float=p.fight.get("stamina",100.0)
	if vest and d.length_squared()>.01:
		var drain:float=stock.unit_mass(vest)*.42*(.8 if stock.Vest.active(vest,"belt") else 1.0)
		stamina=maxf(0,stamina-dt*drain)
		moving*=lerpf(.72,1.0,minf(stamina/25,1))
	else:
		stamina=minf(100,stamina+dt*12)
	p.fight.stamina=stamina
	var next := constrain(p.pos, p.pos + d * moving)
	if absf(p.pos.x)>8. and d.length_squared()>.001:
		# Keep walking speed measured along the slope.
		var length:float=p.pos.distance_to(next)
		if length>moving and length<2.*moving:
			next=constrain(p.pos,p.pos+d*moving*moving/length)
	p.walk += p.pos.distance_to(next) * 5.1
	p.pos = next
	var k: String = p.use
	if k == "":
		return
	if not reachable(id, k):
		release(id)
		return
	var s = loco.s
	var c = loco.c
	if k in ANALOG:
		if k == "brake" and (s.emergency or s.recharging):
			release(id)
			return
		var v := move_toward(s[k], p.target, dt * (105 if k == "reverser" else 70))
		if k == "reverser":
			var reason: String = loco.set_reverser(v)
			if reason != "":
				p.target = s.reverser
				fail(id, reason)
		else:
			s[k] = v
		return
	if k == "sander":
		return
	var duration: float = {"hopper": c.fillSec, "fire": c.pourSec, "door": c.doorSec, "whistle": 0.27}.get(
		k, c.emergencySec
	)
	p.progress = minf(1, p.progress + dt / duration)
	if k.begins_with("emergency"):
		s.emergency_handle = 1.0 - p.progress if s.emergency else p.progress
	if p.progress < 0.999999:
		return
	if k == "hopper":
		var amount := minf(s.coal, c.bucketKg - bucket.kg)
		s.coal -= amount
		bucket.kg += amount
		loco.sound.emit("coal", k)
	elif k == "fire":
		bucket.kg -= loco.stoke(bucket.kg)
		loco.sound.emit("coal", k)
	elif k.begins_with("emergency"):
		var msg: String = loco.emergency()
		if msg != "":
			fail(id, msg)
	release(id)


func step(dt: float):
	time += dt
	stock.tick(time,loco,dt)
	if loco.s.get("parked",false) and not stock.data.deployed and stock.field.fraction(self)<=0:
		loco.s.parked=false
	if seen_revision != stock.data.revision:
		rebuild()
	if route_enabled:
		environment(dt)
	for id in players:
		tick_player(id, dt)
	if stock.data.deployed: stock.field.stream(self)
	battle.tick(self,dt)
	var previous=loco.s.position
	loco.step(dt)
	if route_enabled: Expedition.travel(self,previous)


func snapshot() -> Array:
	return [loco.s, players, bucket, locks, enemies, time, battle.shots]


func apply(data: Array):
	loco.s = data[0]
	players = data[1]
	bucket = data[2]
	locks = data[3]
	enemies = data[4]
	time = data[5]
	battle.shots=data[6]
	rebuild()

