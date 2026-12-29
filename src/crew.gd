extends RefCounted

const EngineModel = preload("res://src/engine.gd")
const Kit=preload("res://src/kit.gd")
const Joints=preload("res://src/joints.gd")
const Pipes=preload("res://src/pipes.gd")
const ANALOG = ["divider", "regulator", "reverser", "brake", "independent", "damper", "injector", "generator", "compressor", "pump"]
const Orders = preload("res://src/orders.gd")
const ORDERS = Orders.NAMES
const PRINT_SEC = Orders.PRINT_SEC
const PRINTERS = Orders.PRINTERS
const SERVICE = {"joint":3.0, "ashpan":3.0, "lubricator":3.0, "repair":4.5, "bearing":4.0}
const INSTANT = ["telegraph","answer","mechanic_note","purge","bypass","ignite","headlight","bucket","whistle","door"]
const REACH = 1.65
const CAR_START = 3.65
const CAR_LEN = 8.0
const DRIVER = Vector3(0,3.26,-5.64)
const POINTS = {
	"telegraph":Vector3(-1.85,4.69,-6.02),
	"purge":Vector3(-1.68,4.34,-6.49),
	"answer":Vector3(1.43,1.58,-.86),
	"mechanic_note":Vector3(1.34,1.56,7.14),
	"ashpan":Vector3(.88,.81,-.96),
	"ignite":Vector3(1.43,.94,-.87),
	"divider":Vector3(-1.22,1.32,7.15),
	"generator":Vector3(-1.22,1.32,6.05),
	"compressor":Vector3(-1.22,1.32,8.25),
	"pump":Vector3(-1.22,1.32,10.45),
	"lubricator":Vector3(1.22,1.32,6.05),
	"bypass":Vector3(1.22,1.32,8.25),
	"repair":Vector3(1.22,1.32,10.45),
	"bearing":Vector3(2.28,.78,.85),
	# One interaction point per instrument, shared by the model, focus and server.
	"regulator": Vector3(-.57,4.52,-6.76),
	"reverser": Vector3(0,4.52,-6.76),
	"brake": Vector3(.57,4.52,-6.76),
	"independent": Vector3(1.13,4.41,-6.61),
	"sander": Vector3(-1.13,4.41,-6.61),
	"whistle": Vector3(-.88,5.25,-6.59),
	"headlight": Vector3(.92,5.13,-6.8),
	"emergency_bridge": Vector3(1.94,4.51,-6.01),
	"injector": Vector3(-1.48, 1.39, -1.10),
	"damper": Vector3(-0.88, 1.13, -1.06),
	"door": Vector3(0.39, 0.92, -1.09),
	"fire": Vector3(0, 0.91, -1.28),
	"hopper": Vector3(-0.74, 1.05, 2.59),
	"emergency": Vector3(-1.91, 1.35, 0.22),
	"pressure": Vector3(.58,2.035,-1.157),
	"temperature": Vector3(0,2.035,-1.23),
	"pipe": Vector3(1.735,4.61,-7.12),
	"water": Vector3(-0.56, 1.48, -1.19),
	"tank": Vector3(-1.77, 1.76, -1.26),
	"coal": Vector3(-1.31, 1.76, -1.26),
	"speed": Vector3(-1.25,4.73,-7.12),
	"sand": Vector3(-1.735,4.61,-7.12),
	"fuel": Vector3(0.0, 1.54, -1.25),
	"valve": Vector3(1.12,7.44,.1)
}
const LABELS = {
	"telegraph":"Телеграф капитана", "answer":"Телеграф кочегара",
	"mechanic_note":"Телеграф механика",
	"purge":"Продувка цилиндров", "ashpan":"Зольник", "ignite":"Запальник",
	"divider":"Распределитель пара",
	"generator":"Турбогенератор", "compressor":"Компрессор", "pump":"Питательный насос",
	"lubricator":"Маслёнка", "bypass":"Обходной клапан", "joint":"Утечка на стыке", "repair":"Ремонт агрегатов",
	"bearing":"Обслуживание букс",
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
	"headlight": "Прожектор",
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
const Ark = preload("res://src/ark.gd")
const Rail = preload("res://src/rail.gd")
var terrain = preload("res://src/terrain.gd").new()
var world_seed := randi_range(1,2147483646)
var turns := {}
var players := {}
var locks := {}
var points := POINTS.duplicate()
var bucket := {
	"owner": 0, "kg": 0.0, "pos": Vector3(-0.6, 0.35, 2.02),
	"picked_at": -1.0, "placed_at": -1.0, "placed_by": 0
}
var route_enabled := true
var input_time := {}
var last_command := {}
var time := 0.0
var frame_fields:Array
var fittings:Array[Vector3]


func _init():
	frame_fields=loco.s.keys()
	frame_fields.sort()
	rebuild()
	loco.consist_changed.connect(rebuild)


func rebuild():
	points = POINTS.duplicate()
	for i in loco.s.cars.size():
		points["emergency" + str(i)] = Vector3(1.57 if i < 2 else 1.38, 1.35, CAR_START + (0.66 if i < 2 else 1.3) + i * CAR_LEN)
	points.bucket = bucket.pos
	fittings=Joints.points(loco.s.cars.size())
	locate_leak()
	Kit.sync(self)

func locate_leak():
	var s=loco.s
	if not s.leak:
		points.erase("joint")
		return
	if s.joint<0 or s.joint>=fittings.size():
		s.joint=posmod(hash([world_seed,int(time*60.)]),fittings.size())
	points.joint=fittings[s.joint]

func environment():
	var s = loco.s
	var d := fposmod(s.position, 1800.0)
	var climate=terrain.climate
	climate.setup(world_seed)
	s.rail=climate.rail(climate.sample(0,s.position+23.65))
	s.grade = preload("res://src/route.gd").grade(s.position)
	s.tunnel = d > 1220 and d < 1440
	s.speed_limit=Rail.limit(self)
	var ahead=Rail.ahead(self)
	s.next_limit=ahead.speed
	s.next_grade=ahead.grade
	s.limit_distance=ahead.distance


func join(id: int):
	if players.has(id):
		return
	var index := 0
	while players.values().any(func(player): return player.slot == index):
		index += 1
	players[id] = {
		"note":[], "reading":false, "equipped":-1, "loose":-1, "slots":[-1,-1,-1],
		"stamina":100.0, "scoop":false, "zone":-1,
		"pos": DRIVER if index==0 else Vector3(.79 if index%2==0 else -.74,0,.29+.46*(index/2%4)),
		"yaw": 0.0,
		"pitch": -.325 if index==0 else -.18,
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
	if index==2:
		players[id].pos=Vector3(0,0,6.05)
		players[id].yaw=PI/2
	input_time[id] = time
	last_command[id] = -1


func leave(id: int):
	if not players.has(id):
		return
	release(id)
	drop(id)
	for tool in loco.s.wrenches:
		if tool.owner==id: Kit.release_tool(players[id],tool,false)
	Kit.sync(self)
	players.erase(id)
	input_time.erase(id)
	last_command.erase(id)


func walk(id: int, movement: Vector2, yaw: float, pitch: float, sprint:bool=false):
	if not players.has(id) or not movement.is_finite() or not is_finite(yaw) or not is_finite(pitch):
		return
	var p = players[id]
	p.sprint=sprint
	p.move = movement.limit_length()
	p.yaw = wrapf(yaw, -PI, PI)
	p.pitch = clampf(pitch, -1.35, 1.3)
	input_time[id] = time


func reachable(id: int, key: String) -> bool:
	if not points.has(key) or not players.has(id):
		return false
	var a: Vector3 = players[id].pos + Vector3.UP * 1.25
	var b: Vector3 = points[key]
	if POINTS.has(key) and b.y>=Ark.U and (absf(players[id].pos.y-Ark.U)>.02 or absf(players[id].pos.x)>1.75):
		return false
	if key in PRINTERS:
		return post(id)==PRINTERS.find(key) and a.distance_to(b)<=2.15
	if key=="joint":
		return players[id].pos.y==0 and a.distance_to(b)<=1.85
	if key.begins_with("wrench"):
		return Kit.can_reach(players[id],loco.s.wrenches[int(key.trim_prefix("wrench"))])
	if key=="bearing":
		return players[id].pos.x>=2.1 and players[id].pos.y<.3 and a.distance_to(b)<=REACH
	if key=="door": b=door_handle()
	if a.distance_to(b) > (2.9 if key in READ_ONLY else REACH):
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
	points.bucket = bucket.pos
	bucket.owner = 0
	bucket.placed_at = time
	bucket.placed_by = id
	loco.sound.emit("click", "bucket")


func fail(id: int, msg: String):
	rejected.emit(id, msg)
	return false


func cold_start():
	loco.cold_start()
	rebuild()
	if players.has(1):
		players[1].pos=Vector3(-.88,0.,.26)
		players[1].pitch=-.39

func post(id:int)->int:
	if not players.has(id): return -1
	var pos:Vector3=players[id].pos
	if absf(pos.x)>=1.76: return -1
	if absf(pos.y-Ark.U)<.02 and pos.z< -3.4: return 0
	if pos.y==0 and pos.z<2.66: return 1
	if pos.y==0 and pos.z>=CAR_START and pos.z<CAR_START+CAR_LEN and not loco.s.cars.is_empty(): return 2
	return -1

func at_post(id:int,key:String)->bool:
	if key in ["purge","telegraph"]: return post(id)==0
	if key in ["ignite","answer"]: return post(id)==1
	return key=="mechanic_note" and post(id)==2

func dispatch(mode:int)->bool:
	var s=loco.s
	if mode<0 or mode>=ORDERS.size(): return false
	s.ticket+=1
	s.order=mode
	s.issued=time
	for i in 3:
		s.trays[i]=s.ticket
		s.printed_at[i]=time
		s.responses[i]=0
		loco.sound.emit("print",PRINTERS[i])
	loco.sound.emit("dispatch","telegraph")
	return true

# Only the server can take a sheet from a tray, pin it or change a reply.
# The packet carries the serial seen by the reader, even for repeated modes.
func paper(id:int,op:String,serial:int,station:int,choice:int=0)->bool:
	if not players.has(id): return false
	var p=players[id]
	var s=loco.s
	if p.has("climb") or p.use!="": return false
	if op=="fold":
		if not p.reading: return false
		p.reading=false
		return true
	if bucket.owner==id: return fail(id,"Сначала поставьте ведро клавишей G")
	if op=="pocket":
		if p.note.is_empty(): return fail(id,"Возьмите листок из телеграфа")
		p.reading=true
		p.move=Vector2.ZERO
		return true
	if station<0 or station>2 or post(id)!=station:
		return fail(id,"Вернитесь на свой пост")
	var key:String=PRINTERS[station]
	if op=="pin" and p.reading and not p.note.is_empty() and p.note[2]==station and p.note==s.pins[station]:
		s.pins[station]=[]
		p.reading=false
		return true
	if s.ticket==0: return fail(id,"Капитан ещё не передал приказ")
	if s.ticket!=serial: return fail(id,"Пришёл новый приказ. Возьмите свежий листок")
	if op=="take" or op=="reprint":
		if p.reading: return false
		if not reachable(id,key): return fail(id,"Подойдите к телеграфу")
		if op=="reprint":
			if s.trays[station]!=0: return false
			s.trays[station]=serial
			s.printed_at[station]=time
			loco.sound.emit("print",key)
			return true
		if s.trays[station]==0: return fail(id,"Листок уже взяли. Нажмите E для копии")
		if time-s.printed_at[station]<PRINT_SEC: return fail(id,"Дождитесь конца печати")
		s.trays[station]=0
		p.note=[serial,s.order,station,s.issued]
		p.reading=true
		p.move=Vector2.ZERO
		loco.sound.emit("paper",key)
		return true
	if op=="quick":
		if s.responses[station]!=0 or p.reading: return false
		choice=1
	else:
		if not p.reading or p.note.is_empty() or p.note[0]!=serial or p.note[2]!=station:
			return fail(id,"Ответьте с того поста, которому адресован листок")
		if op=="pin":
			s.pins[station]=p.note.duplicate()
			p.reading=false
			loco.sound.emit("click",key)
			return true
		if op!="reply": return false
	if station==0 or choice<1 or choice>3: return false
	if time-s.issued<PRINT_SEC: return fail(id,"Дождитесь конца печати")
	if choice!=s.responses[station]:
		s.responses[station]=choice
		loco.sound.emit("confirm","telegraph")
	return true

func start(id: int, key: String, mode := 0, seq := 0) -> bool:
	if not players.has(id) or seq <= last_command[id]:
		return false
	last_command[id] = seq
	var p = players[id]
	var s = loco.s
	if p.has("climb") or p.reading: return false
	if key in ["purge","telegraph","ignite","answer"] and not at_post(id,key):
		return fail(id,"Подойдите к прибору на своём посту")
	if not (reachable(id, key) or at_post(id,key)) or key in READ_ONLY:
		return fail(id, "Подойдите ближе")
	var emergency := key.begins_with("emergency")
	if not p.use.is_empty():
		if not emergency:
			return false
		release(id)
	if locks.has(key):
		return fail(id, "Механизм занят")
	if emergency and locks.has("panic"):
		return fail(id, "Рычаг уже перемещают")
	match key:
		"telegraph":
			return dispatch(mode)
		"ignite":
			if s.lit: return fail(id,"Огонь уже горит")
			if s.opening or s.door>.01: return fail(id,"Закройте дверцу топки")
			if s.fire<1.: return fail(id,"Загрузите уголь")
			if s.damper<25.: return fail(id,"Откройте поддув хотя бы на 25 %")
			s.lit=true
			loco.sound.emit("coal",key)
			return true
		"bypass":
			if locks.has("repair") or locks.has("joint"): return fail(id,"Дождитесь окончания ремонта")
			s.bypass=not s.bypass
			loco.sound.emit("hinge",key)
			return true
		"purge":
			s.purge=not s.purge
			loco.sound.emit("click",key)
			return true
	if key=="headlight":
		s.headlight=not s.get("headlight",true)
		loco.sound.emit("click",key)
		return true
	if key == "brake" and (s.emergency or s.recharging):
		return fail(id, "Магистраль заблокирована")
	if key == "door":
		if (s.door > 0 and s.door < 1) or locks.has("fire") or locks.has("ashpan"):
			return fail(id, "Дверца занята")
		s.opening = not s.opening
		loco.sound.emit("hinge", "door")
	elif key == "bucket":
		if Kit.held(p)>=0: return fail(id,"Сначала уберите ключ в слот")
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
		if mode<0 or mode>13: return false
		p.scoop=mode>=7
		p.zone=mode%7-1
		if p.zone>=0 and s.bed[p.zone]>=loco.c.fireboxKg/6.-.01:
			return fail(id,"Секция заполнена")
	elif key in SERVICE:
		if key=="ashpan" and (s.opening or s.door>.01):
			return fail(id,"Закройте топку перед очисткой")
		if key in ["repair","joint"]:
			var job:=Pipes.repair_target(s)
			if key=="repair" and s.leak: return fail(id,"Найдите шипящий стык на трубе")
			if key=="joint" and not s.leak: return false
			if job>=0 and Kit.held(p)<0: return fail(id,"Возьмите разводной ключ в руку")
			var reason:=Pipes.blocked(s,job)
			if not reason.is_empty(): return fail(id,reason)
			p.repair_job=job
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
	var handle:Vector3=points[key]
	var local_goal: Vector3 = (handle - p.pos).rotated(Vector3.UP, -p.yaw)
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
	p.erase("repair_job")
	p.progress = 0.0


func constrain(old: Vector3, pos: Vector3) -> Vector3:
	var deck=Ark.travel(old,pos,loco.s.cars.size())
	if deck.is_finite(): return deck
	pos.y=0.0
	pos.z = clampf(pos.z, -0.43, CAR_START + loco.s.cars.size() * CAR_LEN - 0.3)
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
	if pos.z >= 3.45 and pos.z < 4.12:
		pos.x = clampf(pos.x, 0.74, 1.19)
	elif pos.z >= 4.12:
		var width := 1.26 if pos.z < 4.68 else 1.08
		pos.x = clampf(pos.x, -width, width)
	if old.z >= 4.12 and pos.z < 4.12 and old.x < 0.7:
		pos.z = 4.12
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
	if p.reading:
		p.move=Vector2.ZERO
		return
	if p.has("climb"):
		Ark.climb_step(p,time)
		return
	if time - input_time[id] > 1:
		p.move = Vector2.ZERO
		release(id)
	var d := Vector3(p.move.x, 0, p.move.y).rotated(Vector3.UP, p.yaw)
	var moving: float = dt * (2.15 if bucket.owner == id else 3.1)
	var walking := d.length_squared() > .01
	if p.stamina >= 25.: p.exhausted = false
	if walking and p.get("sprint",false) and not p.get("exhausted",false) and p.use == "" and bucket.owner != id:
		moving *= 1.75
		p.stamina = maxf(0., p.stamina - dt*14.)
		if p.stamina <= 0.: p.exhausted = true
	else:
		p.stamina = minf(100., p.stamina + dt*(9. if walking else 12.))
	var next := constrain(p.pos, p.pos + d * moving)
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
	if k in ["repair","joint"]:
		var reason:=Pipes.blocked(s,p.repair_job)
		if not reason.is_empty() or p.repair_job!=Pipes.repair_target(s):
			release(id)
			fail(id,"Проверьте магистраль" if reason.is_empty() else reason)
			return
	var duration: float = {"hopper": c.fillSec, "fire": .8 if p.scoop else c.pourSec, "door": c.doorSec, "whistle": 0.27}.get(
		k, SERVICE.get(k,c.emergencySec)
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
		var kg:float=minf(5.,bucket.kg) if p.scoop else bucket.kg
		bucket.kg=maxf(0.,bucket.kg-loco.stoke(kg,p.zone))
		loco.sound.emit("coal", k)
	elif k in SERVICE:
		match k:
			"ashpan": s.ash=0.
			"lubricator": s.oil=100.
			"bearing":
				s.bearing_temp=32.
				s.oil=maxf(s.oil,35.)
			"joint","repair":
				if p.repair_job==Pipes.PIPE:
					s.leak=false
					s.pipe_stress=0.
					s.joint=-1
				else:
					s.tripped[p.repair_job]=false
		loco.sound.emit("bell",k)
	elif k.begins_with("emergency"):
		var msg: String = loco.emergency()
		if msg != "":
			fail(id, msg)
	release(id)


func step(dt: float):
	time += dt
	if route_enabled:
		environment()
	for id in players:
		tick_player(id, dt)
	var previous=loco.s.position
	loco.step(dt)
	locate_leak()
	Kit.step(self,dt)
	if route_enabled: Rail.travel(self,previous)


func snapshot() -> Array:
	return [loco.s, players, bucket, locks, turns, time, world_seed]


# ENet's unreliable frames must stay small even with three players and
# several slips in circulation. The initial reliable snapshot remains named.
func encode_frame()->PackedByteArray:
	var data=snapshot()
	var values:=[]
	for k in frame_fields: values.append(loco.s[k])
	data[0]=values
	return var_to_bytes(data).compress(FileAccess.COMPRESSION_DEFLATE)

func decode_frame(packet:PackedByteArray)->Array:
	var data=bytes_to_var(packet.decompress_dynamic(1048576,FileAccess.COMPRESSION_DEFLATE))
	if not data is Array or data.size()!=7 or not data[0] is Array or data[0].size()!=frame_fields.size():
		return []
	var state:={}
	for i in frame_fields.size(): state[frame_fields[i]]=data[0][i]
	data[0]=state
	return data

func apply(data: Array):
	loco.s = data[0]
	players = data[1]
	bucket = data[2]
	locks = data[3]
	turns = data[4]
	time = data[5]
	world_seed = data[6]
	rebuild()

