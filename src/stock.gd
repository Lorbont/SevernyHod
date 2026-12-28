extends RefCounted
## Server inventory. A batch has one uid. Splitting creates a fresh uid,
## moving the whole batch keeps it. Installed parts retain their own uids.
var cfg = JSON.parse_string(FileAccess.get_file_as_string("res://src/production.json"))
var items: Dictionary = {}
var recipes: Dictionary = {}
var data := {"bins":{}, "sites":{}, "jobs":{}, "carried":{}, "revision":0, "motions":{}}
var serials := {}
var next_uid := 100
var message := ""
const Rifle=preload("res://src/rifle.gd")
const Vest=preload("res://src/vest.gd")
const TOOLS = ["hammer","carbine","katana"]
var field = preload("res://src/field.gd").new()
signal sound(kind, source)


func _init():
	setup(cfg)
	for key in cfg.stations:
		var s = cfg.stations[key]
		site(key, s[0], "station", Vector3(s[1],1.09,s[2]))
		data.jobs[key] = empty_job(0)
	for key in cfg.storage:
		var s = cfg.storage[key]
		var kind := "box" if key.begins_with("box") else "rack"
		site(key, s[0], kind, Vector3(s[1],0.22 if kind == "box" else 1.03,s[2]))
		for k in s[3]:
			fill_bin(key,k,int(s[3][k]))
	for key in cfg.salvage:
		var s = cfg.salvage[key]
		site(key,s[0],"salvage",Vector3(s[1],0.69,s[2]))
	site("bunker","Угольный лоток","bunker",Vector3(0.54,1.0,2.52))
	site("ramp","Экспедиционный трап","ramp",Vector3(1.59,1.12,22.58))
	data.world_seed=randi_range(1,2147483646)
	data.loaded_stops={}
	data.deployed = false
	data.stop = 0
	data.equipped={}
	for find in cfg.finds:
		spawn(make(find[0],int(find[1])),Vector3(find[2],0.19,find[3]))


func setup(config):
	cfg = config
	items.clear()
	recipes.clear()
	for k in cfg.items:
		var a = cfg.items[k]
		items[k] = {"title":a[0], "desc":a[1], "kg":float(a[2]), "w":int(a[3]), "h":int(a[4]),
			"max":int(a[5]), "category":"Сырьё", "fits":[]}
	for k in cfg.recipes:
		var a = cfg.recipes[k]
		recipes[k] = {"site":a[0], "seconds":float(a[1]), "qty":int(a[2]), "needs":a[3]}
		items[k].category = "Материал" if k in ["steel","brass","fabric","seal","strap","timber","elastic"] else "Деталь"
		for mat in a[3]:
			items[mat].fits.append(k)


func empty_job(version: int):
	return {"k":"", "phase":"idle", "start":0.0, "finish":0.0, "input":[], "out":[], "v":version}


func site(key, title, kind, pos):
	data.sites[key] = {"title":title,"kind":kind,"pos":pos}
	if kind in ["rack","box","pack","ground"]:
		data.bins[key] = []


func fill_bin(key,k,quantity):
	while quantity > 0:
		var n := mini(quantity,items[k].max)
		var ok := insert(data.bins[key],make(k,n),limits(key))
		assert(ok, "Initial storage full: " + key)
		quantity -= n


func uid() -> int:
	next_uid += 1
	return next_uid


func make(k, n = 1):
	var r = {"id":uid(),"k":k,"n":n,"cell":-1,"rot":false,"hp":100,"state":"Новое","parts":[]}
	if cfg.reservoirs.has(k):
		r.charge = 0.0
	if k=="carbine":
		r.rounds=[]
	return r


func bag(id) -> String:
	return "bag" + str(id)


func join(id):
	data.bins[bag(id)] = []
	serials[id] = -1
	data.revision += 1


func leave(g,id):
	if data.carried.has(id):
		place(g,id)
	var name := bag(id)
	if not data.bins[name].is_empty():
		var key := "pack" + str(uid())
		site(key,"Сумка бригады","pack",drop_position(g,id,0.2))
		data.bins[key] = data.bins[name]
	data.bins.erase(name)
	data.equipped.erase(id)
	data.motions.erase(id)
	serials.erase(id)
	data.revision += 1


func limits(key) -> Array:
	if key.begins_with("bag") or key.begins_with("pack"):
		return cfg.bag
	if key.begins_with("box"):
		return cfg.box
	return cfg.rack


func mass(rows) -> float:
	var kg := 0.0
	for r in rows:
		kg += unit_mass(r) * r.n
	return kg


func unit_mass(r) -> float:
	if r.k=="vest": return items.vest.kg+mass(r.parts)
	var delta:=0.0
	for t in r.parts:
		if t.k in Rifle.OPTIONS:
			delta+=items[t.k].kg-items[Rifle.slot(t.k)].kg
	return items[r.k].kg + delta - (items.pc80.kg if r.k in TOOLS and not cartridge(r) else 0.0) + items.bolt.kg*r.get("rounds",[]).size()


func cartridge(r):
	if r.has("charge"):
		return r
	for part in r.parts:
		if part.k == "pc80":
			return part
	return null


func count(rows, k) -> int:
	var total := 0
	for r in rows:
		if r.k == k:
			total += r.n
	return total


func by_id(rows, number):
	for r in rows:
		if r.id == number:
			return r
	return null


func dimensions(r) -> Vector2i:
	var d = items[r.k]
	return Vector2i(d.h,d.w) if r.rot else Vector2i(d.w,d.h)


func rect(r, cols: int) -> Rect2i:
	return Rect2i(Vector2i(r.cell % cols, int(r.cell / cols)), dimensions(r))


func free_at(rows, r, cap) -> bool:
	if r.cell < 0 or r.cell >= int(cap[0]*cap[1]):
		return false
	var area := rect(r,int(cap[0]))
	if area.end.x > cap[0] or area.end.y > cap[1]:
		return false
	for other in rows:
		if area.intersects(rect(other,int(cap[0]))):
			return false
	return true


func compatible(r, other):
	return r.k == other.k and r.state == other.state and r.hp == other.hp and r.parts.is_empty() and other.parts.is_empty()


# Callers modify private copies until every space, ownership and mass check passes.
func insert(rows, r, cap, cell := -1, rotated := false) -> bool:
	if mass(rows) + unit_mass(r) * r.n > float(cap[2])+0.0001:
		return false
	for other in rows:
		if not compatible(r,other):
			continue
		if cell >= 0 and not rect(other,int(cap[0])).has_point(Vector2i(cell % int(cap[0]),int(cell / int(cap[0])))):
			continue
		var add := mini(items[r.k].max - other.n, r.n)
		other.n += add
		r.n -= add
		if r.n == 0:
			return true
	r.rot = rotated
	if cell >= 0:
		r.cell = cell
		if not free_at(rows,r,cap):
			return false
		rows.append(r)
		return true
	for flip in 2:
		for i in int(cap[0]*cap[1]):
			r.cell = i
			if free_at(rows,r,cap):
				rows.append(r)
				return true
		r.rot = not r.rot
	return false


func take(rows,r,n):
	if n == r.n:
		rows.erase(r)
		return r
	r.n -= n
	var part = r.duplicate(true)
	part.n = n
	part.id = uid()
	return part


func spawn(r, pos: Vector3):
	var key := "loose" + str(r.id)
	site(key,items[r.k].title,"ground",pos)
	r.cell = 0
	data.bins[key] = [r]


func nearby(g,id,key) -> bool:
	if not g.players.has(id) or not data.sites.has(key) or key in data.carried.values():
		return false
	var p: Vector3 = g.players[id].pos
	var at: Vector3 = data.sites[key].pos
	if absf(at.x) > 2.08 or at.y < -0.5:
		if not data.deployed or not field.offboard(p):
			return false
	elif field.offboard(p) or at.z > 3.65 + g.loco.s.cars.size()*8:
		return false
	if at.y>=-0.5 and absf(at.x) <= 2.08 and (p.z < 2.4 and at.z > 3.75 or at.z < 2.4 and p.z > 3.75):
		return false
	return (p + Vector3.UP*1.03).distance_to(at) <= cfg.reach


func total_weight(id) -> float:
	var kg := mass(data.bins.get(bag(id),[]))
	if data.carried.has(id):
		kg += cfg.crateMass + mass(data.bins[data.carried[id]])
	return kg


func speed(id) -> float:
	if data.carried.has(id):
		return lerpf(cfg.crateWalk,1.25,clampf(total_weight(id)/cfg.carryLimit,0,1))
	return lerpf(3.1,cfg.minWalk,clampf(total_weight(id)/cfg.bag[2],0,1))


func drop_position(g,id,height) -> Vector3:
	var p = g.players[id]
	var best: Vector3 = p.pos + Vector3.UP*height
	var best_gap := -1.0
	for radius in [0.74,1.15,0.5]:
		for i in [0,1,-1,2,-2,3,-3,4,-4,5,-5,6]:
			var facing: Vector3 = Vector3.FORWARD.rotated(Vector3.UP,p.yaw+i*PI/6)
			var point: Vector3 = g.constrain(p.pos,p.pos+facing*radius)
			if point.x>2.08 and point.x<5.88 and point.y> -1.86:
				point=Vector3(1.48,0,23.65) if point.x<4.0 else Vector3(6.23,-1.86,23.65)
			if point.y>=0 and absf(point.x) <= 2.08 and point.z>=4.12 and point.z<19.05:
				point.x=clampf(point.x,-0.68,0.68)
			var gap: float = point.distance_to(p.pos)
			for key in data.sites:
				var s=data.sites[key]
				if s.kind in ["ground","box","pack","salvage"] and not key in data.carried.values():
					gap=minf(gap,point.distance_to(Vector3(s.pos.x,point.y,s.pos.z)))
			if g.bucket.owner==0:
				gap=minf(gap,point.distance_to(Vector3(g.bucket.pos.x,0,g.bucket.pos.z)))
			if gap>best_gap:
				best_gap=gap
				best=point+Vector3.UP*height
				if p.pos.y> -15: best.y=maxf(best.y,field.terrain.WATER+height)
			if gap>=0.63:
				return best
	return best


func place(g,id):
	var key = data.carried[id]
	var p = g.players[id]
	data.sites[key].pos = drop_position(g,id,0.22)
	data.carried.erase(id)
	data.motions[id] = {"kind":"SetDown","at":g.time,"key":key,"origin":p.pos,"yaw":p.yaw}


func refuse(reason: String) -> bool:
	message = reason
	return false


func transfer(g,id,op,key,number,n,cell,rot,peer) -> bool:
	var own := bag(id)
	var src := own
	var dst := own
	var kind: String = data.sites[key].kind if key != "" else ""
	if op in ["store","fetch","arrange"] and kind not in ["rack","box","pack","ground"]:
		return false
	if op in ["fetch","arrange"]:
		src = key
	if op in ["store","arrange"]:
		if kind == "ground":
			return false
		dst = key
	if op == "give":
		if peer == id or not g.players.has(peer) or g.players[id].pos.distance_to(g.players[peer].pos) > cfg.giveRange:
			return refuse("Напарник слишком далеко")
		dst = bag(peer)
		if data.carried.has(peer):
			return refuse("У напарника заняты руки")
	var source: Array = data.bins[src].duplicate(true)
	var target: Array = source if src == dst else data.bins[dst].duplicate(true)
	var r = by_id(source,number)
	if not r or n < 1 or n > r.n:
		return refuse("Содержимое уже изменилось")
	var part = take(source,r,n)
	if op == "drop":
		if part.k=="bolt":
			while part.n>1:
				spawn(make("bolt"),drop_position(g,id,0.18))
				part.n-=1
		spawn(part,drop_position(g,id,0.18))
		data.motions[id] = {"kind":"Crouch","at":g.time}
	elif op == "split":
		if r.n <= 0 or not source.has(r):
			return false
		for i in int(cfg.bag[0]*cfg.bag[1]):
			part.cell = i
			if free_at(source,part,cfg.bag):
				source.append(part)
				break
		if not source.has(part):
			return refuse("Нет свободного места")
	else:
		if not insert(target,part,limits(dst),cell,rot):
			return refuse("Проверьте свободные ячейки и массу")
		data.bins[dst] = target
	data.bins[src] = source
	if kind in ["ground","pack"] and source.is_empty() and src == key:
		data.sites.erase(key)
		data.bins.erase(key)
	if kind == "ground" or (op=="fetch" and key.begins_with("cache")):
		data.motions[id] = {"kind":"Crouch","at":g.time}
	return true


func salvage(g,id,key):
	if data.sites[key].kind != "salvage":
		return false
	var results: Dictionary = cfg.salvage[key][3]
	var rows: Array = data.bins[bag(id)].duplicate(true)
	for k in results:
		var left := int(results[k])
		while left > 0:
			var n := mini(left,items[k].max)
			if not insert(rows,make(k,n),cfg.bag):
				return refuse("Разгрузите рюкзак перед разборкой")
			left -= n
	data.bins[bag(id)] = rows
	data.sites.erase(key)
	data.motions[id] = {"kind":"Crouch","at":g.time}
	return true


func unpack(id,number):
	var rows: Array = data.bins[bag(id)].duplicate(true)
	var item = by_id(rows,number)
	if not item or item.parts.is_empty():
		return refuse("У этой детали нет съёмных частей")
	rows.erase(item)
	for part in item.parts+item.get("rounds",[]):
		if not insert(rows,part,cfg.bag):
			return refuse("В рюкзаке не хватит места для частей")
	data.bins[bag(id)] = rows
	return true


func operation(g,id,op,key,number,k,n,cell,rot,peer,version) -> bool:
	if data.carried.has(id):
		if op != "place":
			return refuse("Сначала поставьте ящик клавишей G")
		place(g,id)
		return true
	if op=="switch": return g.Expedition.toggle(g,id)
	if op=="dig": return g.Expedition.dig(g,id)
	if key != "" and not nearby(g,id,key):
		return refuse("Подойдите ближе к объекту")
	match op:
		"fit_vest","strip_vest":
			if key!="armory" or data.jobs.armory.v!=version or data.jobs.armory.phase!="idle": return false
			var rows=data.bins[bag(id)].duplicate(true)
			var v=by_id(rows,number)
			if not v or v.k!="vest": return false
			var put=op=="fit_vest"
			var t=by_id(rows if put else v.parts,n)
			if not t or t.n!=1 or not Vest.SLOTS.has(Vest.slot(t.k)): return false
			var old=Vest.part(v,Vest.slot(t.k))
			if put and t.k=="r160" and not Vest.active(v,"rack160"): return refuse("Сначала установите раму Р-160")
			if not put and t.k=="rack160" and Vest.part(v,"r160"): return refuse("Сначала снимите Р-160")
			if put: rows.erase(t)
			if old:
				v.parts.erase(old)
				if not insert(rows,old,cfg.bag): return refuse("Освободите место в рюкзаке")
			if put: v.parts.append(t)
			data.bins[bag(id)]=rows
			data.jobs.armory.v+=1
			return true
		"mount":
			var obj=by_id(data.bins[bag(id)],number)
			if not obj or (obj.k not in TOOLS and obj.k!="vest"):
				return false
			if not data.equipped.has(id):
				data.equipped[id]={}
			if data.equipped[id].get(obj.k)==obj.id:
				data.equipped[id].erase(obj.k)
			else:
				data.equipped[id][obj.k]=obj.id
			data.motions[id]={"kind":"ReachRight","at":g.time}
			return true
		"deploy","stow":
			return key=="ramp" and field.toggle(g,id,op=="deploy")
		"swap","remove","charge","inspect","repair","test":
			if key not in ["armory","steam"] or data.jobs[key].v != version or data.jobs[key].phase!="idle":
				return refuse("Станция занята")
			return service(g,id,op,key,number,n)
		"move","store","fetch","arrange","give","drop","split":
			return transfer(g,id,op,key,number,n,cell,rot,peer)
		"lift":
			if not key.begins_with("box") or g.bucket.owner == id:
				return refuse("Освободите руки")
			if total_weight(id) + cfg.crateMass + mass(data.bins[key]) > cfg.carryLimit:
				return refuse("Ящик слишком тяжёлый. Разгрузите его или рюкзак")
			for other in data.motions.keys():
				if data.motions[other].get("key","")==key:
					data.motions.erase(other)
			data.carried[id] = key
			data.motions[id] = {"kind":"Lift","at":g.time,"key":key,"origin":data.sites[key].pos,"yaw":g.players[id].yaw}
			return true
		"salvage":
			return key != "" and salvage(g,id,key)
		"unpack":
			var obj = by_id(data.bins[bag(id)],number)
			return obj != null and key == ("armory" if obj.k in TOOLS or obj.k=="vest" else "assembly") and data.jobs[key].phase == "idle" and unpack(id,number)
		"withdraw","deposit":
			if key != "bunker" or n < 1 or n > items.coal.max:
				return false
			var rows: Array = data.bins[bag(id)].duplicate(true)
			var kg: float = n*items.coal.kg
			if op == "withdraw":
				if g.loco.s.coal < kg or not insert(rows,make("coal",n),cfg.bag):
					return refuse("Недостаточно угля или места")
				g.loco.s.coal -= kg
			else:
				var r = by_id(rows,number)
				if not r or r.k != "coal" or n > r.n or g.loco.s.coal + kg > g.loco.c.tenderKg:
					return refuse("Выберите уголь и проверьте место в тендере")
				take(rows,r,n)
				g.loco.s.coal += kg
			data.bins[bag(id)] = rows
			return true
		"load","run","return","collect":
			if not data.jobs.has(key) or data.jobs[key].v != version:
				return refuse("Станцию уже использовал напарник")
			return station(g,id,op,key,k)
	return false


func command(g,id,seq,op,key := "",number := 0,k := "",n := 1,cell := -1,rot := false,peer := 0,version := 0) -> bool:
	if not serials.has(id) or seq <= serials[id] or seq < 0:
		return false
	serials[id] = seq
	message = "Действие недоступно"
	if g.players[id].use != "" or cell < -1 or cell >= 1024:
		return g.fail(id,message)
	var combat=g.players[id].fight
	if combat.action!="" or combat.life<=0:
		return g.fail(id,"Дождитесь окончания действия")
	if op=="lift" and combat.hand!="": return g.fail(id,"Уберите оружие клавишей Q")
	if not operation(g,id,op,key,number,k,n,cell,rot,peer,version):
		return g.fail(id,message)
	var gear=data.equipped.get(id,{})
	for kind in gear.keys():
		if not by_id(data.bins[bag(id)],gear[kind]):
			gear.erase(kind)
	if combat.hand!="" and gear.get(combat.hand)!=combat.uid:
		combat.hand=""
		combat.aim=false
	data.revision += 1
	sound.emit("click",key)
	return true


func station(g,id,op,key,k) -> bool:
	var job = data.jobs[key]
	var rows: Array = data.bins[bag(id)].duplicate(true)
	match op:
		"load":
			if job.phase != "idle" or not recipes.has(k) or recipes[k].site != key:
				return refuse("Проверьте рецепт и состояние станции")
			var need: Dictionary = recipes[k].needs
			var staged := []
			for mat in need:
				var left := int(need[mat])
				for r in rows.duplicate():
					if Rifle.slot(r.k) == mat or (key=="smelter" and r.k==mat+"_ore"):
						var qty := mini(left,r.n)
						staged.append(take(rows,r,qty))
						left -= qty
						if left == 0:
							break
				if left > 0:
					return refuse("Не хватает материала — " + items[mat].title)
			job.input = staged
			job.phase = "loaded"
			job.k = k
		"run":
			if job.phase != "loaded":
				return false
			job.start = g.time
			job.finish = g.time + recipes[job.k].seconds
			job.phase = "running"
		"return","collect":
			if job.phase != ("ready" if op == "collect" else "loaded"):
				return false
			var cargo: Array = job.out if op == "collect" else job.input
			for r in cargo.duplicate(true):
				if not insert(rows,r,cfg.bag):
					return refuse("Освободите место в рюкзаке")
			data.jobs[key] = empty_job(job.v)
	data.bins[bag(id)] = rows
	data.jobs[key].v += 1
	data.motions[id] = {"kind":"ReachRight","at":g.time,"key":key}
	return true


func tick(now: float, loco=null, dt:=0.0):
	for key in data.jobs:
		var job = data.jobs[key]
		if job.phase != "running":
			continue
		if job.has("service"):
			if not process_service(job,now,loco,dt):
				continue
		else:
			if job.finish > now:
				continue
			var output = make(job.k,recipes[job.k].qty)
			if job.k in ["valve","piston","cylinder"] or job.k in TOOLS:
				output.parts = job.input
			job.out = [output]
		job.input = []
		job.phase = "ready"
		job.v += 1
		data.revision += 1
		sound.emit("bell",key)


func phase(key,now) -> String:
	var job = data.jobs[key]
	if job.has("service"):
		return job.status
	match job.phase:
		"idle": return "Свободно"
		"loaded": return "Загружено"
		"ready": return "Готово"
	return cfg.stations[key][3 if now < lerpf(job.start,job.finish,cfg.heating) else 4]


func service(g,id,op,key,number,part_id) -> bool:
	var rows: Array = data.bins[bag(id)].duplicate(true)
	var r = by_id(rows,number)
	if not r or r.n != 1:
		return refuse("Выберите изделие в рюкзаке")
	var tank = cartridge(r)
	var seconds: float = cfg.testSeconds
	var job = data.jobs[key]
	var status := "Диагностика"
	if key=="armory":
		if not r.k in TOOLS and not (op=="repair" and r.k in cfg.moduleRepair):
			return refuse("Выберите оружие или модуль")
		if op in ["swap","remove"]:
			var part = by_id(rows,part_id) if op=="swap" else tank
			if not part or not recipes[r.k].needs.has(Rifle.slot(part.k)) or part.k=="body" or part.n != 1:
				return refuse("Нет совместимой детали")
			if op=="swap":
				if Rifle.slot(part.k)=="feed" and r.get("rounds",[]).size()>(9 if part.k=="feed_large" else 6):
					return refuse("Сначала израсходуйте лишние болты")
				rows.erase(part)
				for extra in ["butt","foreend"]:
					if r.k=="carbine" and not r.parts.any(func(t):return Rifle.slot(t.k)==extra):
						r.parts.append(make(extra))
			for old in r.parts.duplicate():
				if Rifle.slot(old.k)==Rifle.slot(part.k):
					r.parts.erase(old)
					if not insert(rows,old,cfg.bag):
						return refuse("Нет места для снятой детали")
					break
			if op=="swap":
				r.parts.append(part)
			if mass(rows)>cfg.bag[2]:
				return refuse("Рюкзак перегружен")
			data.bins[bag(id)] = rows
			job.v += 1
			data.motions[id] = {"kind":"ReachRight","at":g.time,"key":key}
			return true
		if op=="test":
			var cost := 12 if r.k=="hammer" else 10
			if not tank or tank.charge<cost or tank.hp<cfg.sealMinimum:
				return refuse("Вставьте исправный и заправленный ПК-80")
			if r.hp<=0 or r.parts.any(func(p):return p.hp<=0):
				return refuse("Сначала отремонтируйте изделие и модули")
			status = "Пробный ход"
		elif op!="repair":
			return false
	elif op in ["charge","inspect"]:
		if not cfg.reservoirs.has(r.k):
			return refuse("Нужен отдельный ПК-80 или Р-160")
		if op=="charge":
			if r.hp<cfg.sealMinimum:
				return refuse("Негерметично. Требуется ремонт")
			if r.charge>=cfg.reservoirs[r.k]:
				return refuse("Резервуар полон")
			if g.loco.s.pressure<=g.loco.c.minBar or g.loco.s.water_lock:
				return refuse("Проверьте давление и уровень воды в котле")
			seconds += (cfg.reservoirs[r.k]-r.charge)/cfg.chargePerSecond
	elif op!="repair" or r.k not in ["pc80","r160","drive"]:
		return false
	if op=="repair":
		if r.hp>=100:
			return refuse("Изделие исправно")
		var mat:String=cfg.moduleRepair.get(r.k,"fastener") if key=="armory" else "seal"
		var supplies = rows.filter(func(p):return p.k==mat)
		if not supplies:
			return refuse("Для ремонта требуется " + items[mat].title.to_lower())
		take(rows,supplies[0],1)
		seconds = 5.0
		status = "Ремонт"
	rows.erase(r)
	data.bins[bag(id)] = rows
	job.merge({"service":op,"status":status,"k":r.k,"phase":"running","input":[r],
		"start":g.time,"finish":g.time+seconds,"v":job.v+1},true)
	data.motions[id] = {"kind":"ReachRight","at":g.time,"key":key}
	return true


func process_service(job,now,loco,dt) -> bool:
	var r = job.input[0]
	var result := "Готово"
	if job.service=="charge":
		var elapsed: float = now-job.start-cfg.testSeconds
		if elapsed<=0:
			return false
		var amount := minf(cfg.reservoirs[r.k]-r.charge, minf(dt,elapsed)*cfg.chargePerSecond)
		var available: float = maxf(0,loco.s.pressure-loco.c.minBar)*loco.c.steamKgPerBar
		var paid := minf(amount*cfg.steamPerUnit,available) if not loco.s.water_lock else 0.0
		loco.workshop_steam += paid
		r.charge += paid/cfg.steamPerUnit
		job.status = "Заправка"
		if paid<amount*cfg.steamPerUnit:
			result = "Прервано"
		elif r.charge<cfg.reservoirs[r.k]-0.00001:
			if floori(elapsed*4)!=floori((elapsed-dt)*4):
				data.revision += 1
			return false
		else:
			r.charge = float(cfg.reservoirs[r.k])
			r.hp = maxi(0,r.hp-2)
			r.state = "Заправлено"
	elif now<job.finish:
		return false
	elif job.service=="inspect":
		result = "Герметично" if r.hp>=cfg.sealMinimum else "Утечка"
		r.state = result
	elif job.service=="repair":
		r.hp = 100
		r.state = "Исправно"
	elif job.service=="test":
		cartridge(r).charge -= 12 if r.k=="hammer" else 10
		r.hp = maxi(0,r.hp-4)
		for p in r.parts:
			if p.k=="drive":
				p.hp = maxi(0,p.hp-3)
		r.state = "Испытано"
	job.status = result
	job.out = [r]
	return true
