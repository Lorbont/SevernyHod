extends RefCounted
## Server simulation. A projectile owns one actual round until impact.
var shots:=[]
var guards:={}

func default_state():
	return {"hand":"","uid":0,"action":"","since":0.0,"until":0.0,"aim":false,
		"life":100,"hurt":-5.0,"hit":-5.0,"damage":0,"down":0.0,"swing":0,"strike":false}

func clear_hand(b):
	b.hand=""
	b.uid=0
	b.action=""
	b.aim=false
	b.strike=false

func kit(w,id):
	var bag=w.bag(id)
	w.data.equipped[id]={}
	for k in ["hammer","carbine"]:
		var r=w.make(k)
		for part in w.recipes[k].needs:
			var piece=w.make(part)
			r.parts.append(piece)
		w.cartridge(r).charge=w.cfg.reservoirs.pc80
		if w.insert(w.data.bins[bag],r,w.cfg.bag):
			w.data.equipped[id][k]=r.id
	w.fill_bin(bag,"bolt",12)
	for k in Rifle.OPTIONS:
		if Rifle.slot(k) in Rifle.FIT: w.fill_bin(bag,k,1)
	var spare=w.make("pc80")
	spare.charge=w.cfg.reservoirs.pc80
	w.insert(w.data.bins[bag],spare,w.cfg.bag)
	w.data.revision+=1

func arrive(g,stop):
	if not guards.has(stop):
		var sign_z:=1 if stop%2==0 else -1
		guards[stop]=[]
		for i in 3:
			var at:=Vector3([22.0,28.0,33.0][i],0,23.65+sign_z*[-2.7,14.4,-20.3][i]-g.stock.field.Regions.station(g.stock.data.world_seed,stop))
			guards[stop].append({"station_id":stop,"guard":true,"id":"post%d_%d"%[stop,i],"pos":at,"home":at,
				"search":0.0,"target":at,"life":g.stock.cfg.combat.enemyLife,"hurt":-9.0,"next":0.0})
	g.enemies.append_array(guards[stop])
	guards.erase(stop)

func depart(g,stop):
	var stored:=[]
	for e in g.enemies.duplicate():
		if e.get("station_id") == stop:
			g.enemies.erase(e)
			stored.append(e)
	guards[stop]=stored

func equipped(g,id,k):
	var w=g.stock
	var uid=w.data.equipped.get(id,{}).get(k,-1)
	return w.by_id(w.data.bins.get(w.bag(id),[]),uid)

const Blade=preload("res://src/katana.gd")
const Rifle=preload("res://src/rifle.gd")
func part(r,k):
	for piece in r.parts:
		if Rifle.slot(piece.k)==k: return piece
	return null

func noise(g,id,kind):
	g.loco.sound.emit(kind,"actor"+str(id))

func fail(g,id,reason):
	noise(g,id,"dry")
	return g.fail(id,reason)

func begin(g,b,action,duration):
	b.action=action
	b.since=g.time
	b.until=g.time+duration
	b.strike=false

func direction(p):
	return Vector3.FORWARD.rotated(Vector3.RIGHT,p.pitch).rotated(Vector3.UP,p.yaw)

const Vest=preload("res://src/vest.gd")

func command(g,id,op,serial):
	if not g.players.has(id) or serial<=g.last_command[id]:
		return false
	g.last_command[id]=serial
	var w=g.stock
	var p=g.players[id]
	var b=p.fight
	var c=w.cfg.combat
	if b.life<=0 or p.use!="" or g.bucket.owner==id or w.data.carried.has(id):
		return g.fail(id,"Сначала освободите руки")
	if op=="link":
		b.link=not b.get("link",true)
		return true
	if op=="cancel":
		b.aim=false
		if b.action=="wind": b.action=""
		return true
	if op=="lower":
		b.aim=false
		return true
	if op=="release" and b.action!="wind":
		return false
	if b.action!="" and not (b.action=="wind" and op in ["release","holster"]):
		return false
	if op=="holster":
		if b.hand!="":
			b.aim=false
			begin(g,b,"sheathe",0.38)
		return true
	if op in w.TOOLS:
		var chosen=equipped(g,id,op)
		if not chosen:
			return fail(g,id,"Закрепите изделие через Tab  ·  Осмотр")
		b.hand=op
		b.uid=chosen.id
		b.aim=false
		begin(g,b,"draw",Blade.stats(chosen).draw if op=="katana" else (0.27 if Rifle.has(chosen,"butt_short") else 0.41))
		noise(g,id,"click")
		return true
	var r=equipped(g,id,b.hand)
	if not r or r.id!=b.uid:
		clear_hand(b)
		return false
	var hammer:bool=r.k!="carbine"
	var bag=w.data.bins[w.bag(id)]
	match op:
		"aim":
			b.aim=not hammer
			return b.aim
		"inspect":
			b.aim=false
			begin(g,b,"check",1.24)
			noise(g,id,"click")
			return true
		"reload":
			if hammer: return false
			if r.get("rounds",[]).size()>=Rifle.capacity(r): return fail(g,id,"Магазин полон")
			if not w.count(bag,"bolt"): return fail(g,id,"Нет болтов Б-01")
			b.aim=false
			begin(g,b,"reload",c.reload-(.25 if Vest.active(Vest.worn(w,id),"pockets") else 0.0)+(0.5 if Rifle.has(r,"feed_large") else 0.0)-(0.35 if Rifle.has(r,"foreend_light") else 0.0))
			noise(g,id,"latch")
			return true
		"exchange":
			if not spare(w,bag):
				return fail(g,id,"Нужен запасной исправный ПК-80")
			b.aim=false
			begin(g,b,"exchange",1.65)
			noise(g,id,"latch")
			return true
		"wind","attack","release":
			if r.hp<=0:
				return fail(g,id,"Требуется ремонт в оружейной мастерской")
			if r.k=="katana": return sword_action(g,id,p,r,op)
			if not hammer:
				return op=="attack" and shoot(g,id,p,r)
			var grip=part(r,"grip")
			var head=part(r,"head")
			if not grip or not head or grip.hp<=0 or head.hp<=0:
				b.action=""
				return fail(g,id,"Требуется ремонт рукояти или головки")
			if op=="attack":
				b.swing=1-b.swing
				begin(g,b,"sweep" if b.swing else "chop",0.64+(0.21 if grip.hp<40 else 0.0))
				noise(g,id,"swing")
				return true
			if op=="release":
				b.action=""
				if g.time-b.since+0.0001<c.prepare:
					return fail(g,id,"Рано отпустили. Удерживайте ПКМ 0,8 с")
			if r.get("cool",0.0)>g.time:
				return fail(g,id,"Охлаждение привода")
			var drive=part(r,"drive")
			if not drive or drive.hp<=0: return fail(g,id,"Привод неисправен")
			var cost:int=int(c.heavyCost)+(2 if drive.hp<35 else 0)
			if not Vest.source(g,id,r,cost):
				return fail(g,id,"Недостаточно пара в Р-160 и ПК-80")
			if op=="wind":
				begin(g,b,"wind",8.0)
				noise(g,id,"prime")
				return true
			Vest.source(g,id,r,cost).charge-=cost
			r.series=(int(r.get("series",0))+1) if g.time-r.get("last_heavy",-20.0)<5.0 else 1
			r.last_heavy=g.time
			if r.series>=3:
				r.cool=g.time+c.cool
				r.series=0
			begin(g,b,"smash",c.reset)
			noise(g,id,"burst")
			wear(w,r,"drive")
			return true
	return false

func spare(w,rows):
	var best=null
	for t in rows:
		if t.k=="pc80" and t.hp>=w.cfg.sealMinimum and (not best or t.charge>best.charge):
			best=t
	return best

func wear(w,r,module):
	r.hp=maxi(0,r.hp-1)
	r.state="Изношено" if r.hp<40 else "В работе"
	for piece in r.parts:
		if Rifle.slot(piece.k)==module or (piece.k!="pc80" and r.hp%2==0):
			piece.hp=maxi(0,piece.hp-1)
			piece.state="Изношено" if piece.hp<40 else "В работе"
	w.data.revision+=1

func shoot(g,id,p,r):
	var w=g.stock
	var c=w.cfg.combat
	var reg=part(r,"adjuster")
	var feed=part(r,"feed")
	var tube=part(r,"barrel")
	if not reg or not feed or not tube or mini(reg.hp,mini(feed.hp,tube.hp))<=0:
		return fail(g,id,"Модуль карабина неисправен")
	if r.get("rounds",[]).is_empty(): return fail(g,id,"Нет болтов в магазине  ·  R")
	var cost:int=int(c.shotCost)-(2 if reg.k=="adjuster_eco" else 0)+(2 if reg.hp<50 else 0)
	if not Vest.source(g,id,r,cost): return fail(g,id,"Недостаточно пара  ·  X  Сменить ПК-80")
	var d=direction(p)
	var start:Vector3=p.pos+Vector3.UP*1.585
	if tube.hp<60:
		d=d.rotated(Vector3.UP,randf_range(-0.02,0.02))
	Vest.source(g,id,r,cost).charge-=cost
	var bolt=r.rounds.pop_back()
	shots.append({"owner":id,"pos":start,"vel":d*c.flight*(1.25 if tube.k=="barrel_long" else 1.0),"travel":0.0,"round":bolt})
	begin(g,p.fight,"fire",c.shotDelay+(0.12 if tube.k=="barrel_long" else 0.0)+(0.15 if reg.k=="adjuster_eco" else 0.0)+(0.38 if feed.hp<50 else 0.0))
	noise(g,id,"shot")
	wear(w,r,"feed")
	return true

func complete(g,id,p,r):
	var w=g.stock
	var b=p.fight
	var bag=w.data.bins[w.bag(id)]
	match b.action:
		"sheathe": clear_hand(b)
		"reload":
			if not r.has("rounds"): r.rounds=[]
			for row in bag.duplicate():
				if row.k!="bolt": continue
				while row in bag and r.rounds.size()<Rifle.capacity(r):
					r.rounds.append(w.take(bag,row,1))
			noise(g,id,"latch")
			w.data.revision+=1
		"exchange":
			var replacement=spare(w,bag)
			if replacement:
				var previous=w.cartridge(r)
				bag.erase(replacement)
				if previous:
					r.parts.erase(previous)
					previous.cell=replacement.cell
					previous.rot=replacement.rot
					bag.append(previous)
				r.parts.append(replacement)
				noise(g,id,"latch")
				w.data.revision+=1
	b.action=""

func target_pos(g,e):
	var pos:Vector3=e.pos+Vector3(0,0,g.loco.s.position)
	pos.y=g.stock.field.terrain.at(g,pos)
	return pos

func hit(g,id,e,damage):
	e.life=maxi(0,e.get("life",int(g.stock.cfg.combat.enemyLife))-damage)
	e.hurt=g.time
	e.search=14.0
	if g.players.has(id):
		var b=g.players[id].fight
		b.hit=g.time
		b.damage=damage
		noise(g,id,"impact")

func strike(g,id,p,r,boost):
	var c=g.stock.cfg.combat
	var from:Vector3=p.pos+Vector3.UP*1.16
	var best:float=Blade.stats(r).reach if r.k=="katana" else c.reach
	var victim=null
	for enemy in g.enemies:
		if enemy.get("life",1)<=0: continue
		var v:Vector3=target_pos(g,enemy)+Vector3.UP*1.14-from
		if v.length()<=best and direction(p).dot(v.normalized())>0.54:
			best=v.length()
			victim=enemy
	if victim:
		var damage:int=int(c.heavy if boost else c.hammer)
		if r.k=="katana": damage=Blade.stats(r).power if boost else Blade.stats(r).cut
		elif boost: damage-=roundi(maxf(0,55-part(r,"drive").hp)*0.2)
		hit(g,id,victim,damage)
	if not boost: wear(g.stock,r,"edge" if r.k=="katana" else "head")

func projectiles(g,dt):
	var w=g.stock
	var c=w.cfg.combat
	for shot in shots.duplicate():
		var a:Vector3=shot.pos
		shot.vel.y-=2.7*dt
		var b:Vector3=a+shot.vel.normalized()*minf(c.range-shot.travel,shot.vel.length()*dt)
		var target=null
		var end=b.y<=w.field.terrain.at(g,b)+.04 or (w.field.beside_train(g,b) and not w.field.beside_train(g,a))
		for s in w.data.sites.values():
			if not s.has("cache"): continue
			var obstacle=AABB(s.pos-Vector3(0.52,0.5,0.69),Vector3(1.0,0.9,1.38))
			var hit_box=obstacle.intersects_segment(a,b)
			if hit_box!=null:
				end=true
				b=hit_box
		for e in g.enemies:
			if e.get("life",1)<=0: continue
			var foot:Vector3=target_pos(g,e)
			var points=Geometry3D.get_closest_points_between_segments(a,b,foot+Vector3.UP*0.25,foot+Vector3.UP*1.65)
			if points[0].distance_to(points[1])<=0.34:
				b=points[0]
				target=e
				end=true
		shot.pos=b
		shot.travel+=a.distance_to(b)
		if target:
			var scale:=1.0-0.45*clampf((shot.travel-c.effective)/(c.range-c.effective),0,1)
			hit(g,shot.owner,target,roundi(c.shot*scale))
		if end or shot.travel>=c.range-0.001:
			shots.erase(shot)
			if randf()<c.recover and not w.field.beside_train(g,b):
				w.spawn(shot.round,Vector3(b.x,maxf(w.field.terrain.WATER,w.field.terrain.at(g,b))+.17,b.z))
				if not w.data.deployed: w.field.stream(g,true,true)
				w.data.revision+=1

func enemies(g,dt):
	for e in g.enemies:
		if e.get("life",1)<=0: continue
		var pos:Vector3=target_pos(g,e)
		if not e.has("guard") and absf(pos.z-23.65)>86: continue
		var nearest=null
		var distance:=34.0 if e.search>0 else 6.0
		for id in g.players:
			var p=g.players[id]
			if not g.stock.field.offboard(p.pos) or p.fight.life<=0: continue
			var d:float=p.pos.distance_to(pos)
			if d<distance:
				distance=d
				nearest=id
		if nearest!=null:
			var p=g.players[nearest]
			e.search=8.0
			e.yaw=atan2(p.pos.x-pos.x,p.pos.z-pos.z)
			if distance>1.36:
				var next=g.stock.field.outside(g,pos,pos.move_toward(p.pos,dt*1.42*g.stock.field.terrain.pace(g,pos)))
				e.pos=Vector3(next.x,0,next.z-g.loco.s.position)
			elif g.time>=e.get("next",0.0) and g.time-e.get("hurt",-10)>0.42:
				e.next=g.time+1.55
				var b=p.fight
				b.hurt=g.time
				e.swings=e.get("swings",0)+1
				Vest.hit(g,nearest,pos-p.pos,int(g.stock.cfg.combat.injury),e.swings%5==0,9 if e.swings%4==0 else 0)
				noise(g,nearest,"impact")
				if b.life==0:
					clear_hand(b)
					b.down=g.time+5
					if g.stock.data.carried.has(nearest):
						g.stock.place(g,nearest)
						g.stock.data.revision+=1
					g.drop(nearest)
		elif e.has("guard"):
			e.search=maxf(0,e.search-dt)
			e.pos=e.pos.move_toward(e.home,dt*0.68)

func tick(g,dt):
	for id in g.players:
		var p=g.players[id]
		var b=p.fight
		if b.life<=0:
			p.move=Vector2.ZERO
			if g.time>=b.down:
				p.pos=Vector3(0.33,0,23.65)
				p.fight=default_state()
			continue
		if b.hand=="": continue
		var r=equipped(g,id,b.hand)
		if not r or r.id!=b.uid:
			clear_hand(b)
			continue
		if b.action in ["smash","sweep","chop"] and not b.strike and g.time-b.since>=0.23:
			b.strike=true
			strike(g,id,p,r,b.action=="smash")
		if b.action!="" and g.time>=b.until:
			complete(g,id,p,r)
	projectiles(g,dt)
	if g.stock.data.deployed:
		enemies(g,dt)

func sword_action(g,id,p,r,op):
	var b=p.fight
	var stats=Blade.stats(r)
	if op=="release":
		b.action=""
		if g.time-b.since<g.stock.cfg.combat.prepare-.0001: return fail(g,id,"Удерживайте ПКМ 0,8 с")
	for k in Blade.SLOTS:
		var piece=part(r,k)
		if not piece or (piece.hp<=0 and (k!="booster" or op!="attack")):
			return fail(g,id,"Проверьте модуль КТ-01 · "+Blade.SLOTS[k])
	if op=="attack":
		b.swing=1-b.swing
		begin(g,b,"sweep" if b.swing else "chop",stats.cycle)
		noise(g,id,"swing")
		return true
	var t=Vest.source(g,id,r,stats.cost)
	if not t: return fail(g,id,"Нет пара для КТ-01")
	if op=="wind":
		begin(g,b,"wind",8.0)
		noise(g,id,"prime")
		return true
	t.charge-=stats.cost
	wear(g.stock,r,"booster")
	begin(g,b,"smash",stats.reset)
	noise(g,id,"burst")
	return true
