extends RefCounted
const R=preload("res://src/route.gd")
const Regions=preload("res://src/regions.gd")
const GATE=Vector3(24,0,-29)
const VEINS=[Vector3(20,0,-37),Vector3(28,0,-43),Vector3(37,0,-49)]
const ROOMS=[Rect2(18,-41,12,14),Rect2(26,-49,5,12),Rect2(27,-54,14,9)]
const TYPES=["Деревня","Город","Промзона"]

static func kind(seed_id,n):
	return 0 if n==0 else Regions.roll(seed_id,n,1,86)%3

static func homes(seed_id,n):
	var result=[]
	var k=kind(seed_id,n)
	for side in [-1,1]:
		for i in [3,6,4][k]:
			var x=12.+(i%3)*15.
			var z=side*(21.+floori(i/3.)*13.)
			if side<0 and i>=3 and i!=5: continue
			result.append(Vector3(x,0,z))
	return result

static func near_stop(g,p):
	var d=g.stock.data
	var north=g.loco.s.position+23.65-p.z
	var n=Regions.nearest(d.world_seed,north)
	var base=Vector3(0,-1.86,g.loco.s.position+23.65-Regions.station(d.world_seed,n))
	return [n,base]

static func free_room(p):
	for r in ROOMS:
		if r.grow(-.32).has_point(Vector2(p.x,p.z)): return true
	return false

static func collision(g,old,pos):
	var at=near_stop(g,old)
	var q:Vector3=pos-at[1]
	if old.y< -15:
		pos.y=-31.86
		return pos if free_room(q) else old
	if absf(q.z)>45 or q.x<6 or q.x>52: return pos
	for h in homes(g.stock.data.world_seed,at[0]):
		var a=q-h
		if absf(a.x)>4.4 or absf(a.z)>4.4: continue
		var wall=absf(absf(a.x)-4.)<.37 or absf(absf(a.z)-4.)<.37
		if wall and not (absf(a.x)<.85 and a.z*h.z<0): return old
	if absf(q.x-42.8)<3.8 and absf(q.z)<7.8: return old
	return pos

static func next_switch(g):
	var s=g.loco.s
	var north=s.position+35.
	var cycle=floori((north-370.)/1800.)
	var spur=cycle*1800.+370.
	return spur if north<=spur+1 else (spur+530. if north<spur+530. else spur+1800.)

static func choice(g,n):
	return g.stock.data.get("turns",{}).get(int(n),false)

static func toggle(g,id):
	var w=g.stock
	var d=w.data
	var n=next_switch(g)
	var p=g.players[id].pos
	var lever=Vector3(-3.6,-1.86,g.loco.s.position+23.65-n+18.)
	if w.field.offboard(p):
		if p.distance_to(lever)>3: return w.refuse("Подойдите к рычагу перед стрелкой")
	elif p.z>3.65: return w.refuse("Переведите стрелку из кабины")
	if n-g.loco.s.position<35.: return w.refuse("Состав уже на стрелке")
	if not d.has("turns"): d.turns={}
	d.turns[int(n)]=not choice(g,n)
	R.turns=d.turns
	return true

static func travel(g,previous):
	var s=g.loco.s
	var w=g.stock
	var d=w.data
	R.turns=d.get("turns",{})
	var cycle=floori((s.position+470.)/1800.)
	var limit=cycle*1800.+555.
	if choice(g,cycle*1800.+370.) and s.position>=limit and previous<=limit:
		s.position=limit
		s.speed=0.
		s.regulator=0.
	var boundary=cycle*1800.-470.
	if previous>s.position: boundary+=1800.
	if (previous<boundary)==(s.position<boundary): return
	var switch_id=int(boundary-430.)
	if not choice(g,switch_id): return
	if not s.has("parents"): s.parents={}
	var current=d.world_seed
	var dest=Regions.roll(current,switch_id,0,981)
	if previous<s.position: s.parents[switch_id]=current
	else:
		if not s.parents.has(switch_id): return
		dest=s.parents[switch_id]
		s.parents.erase(switch_id)
	if not w.field.archive.has("lines"): w.field.archive.lines={}
	var lines=w.field.archive.lines
	w.field.archive.erase("lines")
	lines[current]=[w.field.archive,g.battle.guards,d.get("deposits",{})]
	var saved=lines.get(dest,[{},{},{}])
	lines.erase(dest)
	w.field.archive=saved[0]
	w.field.archive.lines=lines
	g.battle.guards=saved[1]
	d.deposits=saved[2]
	d.world_seed=dest
	d.revision+=1

static func prompt(g,p):
	var at=near_stop(g,p)
	var q:Vector3=p-at[1]
	var underground=p.y< -15
	q.y=0
	if q.distance_to(GATE)<2.6: return ["K   Вернуться наружу" if underground else "K   Спуститься в шахту",-1,at]
	if underground:
		for i in VEINS.size():
			if q.distance_to(VEINS[i])<2.6:
				var count=g.stock.data.get("deposits",{}).get(Vector2i(at[0],i),0)
				return [("K   Кирка · %s · %d/9"%[["Железо","Медь","Цинк"][i],count]) if count<9 else "Жила истощена",i,at]
		return ["Шахта   ·   Ищите руду   /   Выход %d м"%roundi(q.distance_to(GATE)),-2,at]
	return ["Шахта   ·   %d м"%roundi(q.distance_to(GATE)),-2,at]

static func dig(g,id):
	var w=g.stock
	var p=g.players[id]
	if not w.data.deployed or not w.field.offboard(p.pos): return false
	var action=prompt(g,p.pos)
	if action[1]==-1:
		p.pos=action[2][1]+GATE+Vector3.UP*(0. if p.pos.y< -15 else -30.)
		return true
	if p.fight.hand!="": return w.refuse("Q   Уберите оружие для работы киркой")
	if action[1]<0 or g.time<p.get("strike_at",-2.)+.56: return false
	if not w.data.has("deposits"): w.data.deposits={}
	var index=Vector2i(action[2][0],action[1])
	var used=w.data.deposits.get(index,0)
	if used>=9: return w.refuse("Жила истощена")
	var bag=w.bag(id)
	if not w.insert(w.data.bins[bag],w.make(["iron_ore","copper_ore","zinc"][index.y]),w.limits(bag)): return w.refuse("Рюкзак заполнен")
	w.data.deposits[index]=used+1
	p.strike_at=g.time
	return true
