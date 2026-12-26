extends RefCounted
## Only the open stop is replicated. Archived sites use track coordinates.
const SPACING = 300.0
const WINDOW = 30.0
const Z = 23.65
const EDGE = 2.08
const FOOT = 5.88
const DURATION = 1.15
var archive := {}


func index(distance: float) -> int:
	return roundi(distance / SPACING)


func offset(distance: float) -> float:
	return distance - index(distance)*SPACING


func title(w,stop: int) -> String:
	return w.cfg.outposts[posmod(stop,w.cfg.outposts.size())][0]


func fraction(g) -> float:
	var d = g.stock.data
	var t := smoothstep(0.0,DURATION,g.time-d.get("changed",-10.0))
	return t if d.deployed else 1.0-t


func toggle(g,id,open: bool) -> bool:
	var w=g.stock
	var d=w.data
	var s=g.loco.s
	if open==d.deployed or g.time-d.get("changed",-10.0)<DURATION:
		return w.refuse("Дождитесь окончания движения трапа")
	if open:
		if absf(s.speed)>0.0001 or s.regulator>0 or g.locks.has("regulator"):
			return w.refuse("Остановите состав и закройте регулятор")
		if s.tunnel or absf(offset(s.position))>WINDOW:
			return w.refuse("Остановитесь в пределах 30 м от стоянки вне тоннеля")
		d.stop=index(s.position)
		arrive(w,offset(s.position))
		g.battle.arrive(g)
		s.parked=true
	else:
		for p in g.players.values():
			if p.pos.x>1.75:
				return w.refuse("Дождитесь возвращения всей бригады")
		if g.bucket.owner==0 and g.bucket.pos.x>EDGE:
			return w.refuse("Верните угольное ведро в поезд")
		g.battle.depart(g)
		depart(w,offset(s.position))
	d.deployed=open
	d.changed=g.time
	d.motions[id]={"kind":"ReachRight","at":g.time,"key":"ramp"}
	g.loco.sound.emit("hinge","ramp")
	return true


func arrive(w,dz):
	var d=w.data
	if archive.has(d.stop):
		for key in archive[d.stop]:
			var entry = archive[d.stop][key]
			d.sites[key]=entry[0]
			d.sites[key].pos.z+=dz
			d.bins[key]=entry[1]
		archive.erase(d.stop)
		return
	var loot = [{"iron":15,"oil":4,"rubber":8,"coal":10},
		{"copper":10,"zinc":5,"iron":9,"oil":3},
		{"wood":8,"fiber":9,"hide":4,"tannin":4},
		w.cfg.outposts[posmod(d.stop,w.cfg.outposts.size())][1]]
	var names=["Путевой запас","Ремонтный комплект","Склад бригады",title(w,d.stop)]
	for i in loot.size():
		var at = cache_position(i,d.stop)
		var key = "cache"+str(w.uid())
		w.site(key,names[i],"pack",at+Vector3(0,0.5,dz))
		d.sites[key].cache=i
		for k in loot[i]:
			w.fill_bin(key,k,int(loot[i][k]))
		if i==1:
			var worn = w.make("pc80")
			worn.hp=45
			worn.state="Изношено"
			w.insert(d.bins[key],worn,w.limits(key))
			w.fill_bin(key,"seal",1)
	for i in 4:
		w.spawn(w.make(["iron","copper","rubber","wood"][i],3),Vector3(8.7+3.1*i,-1.68,Z+dz+sin(i*13.4+d.stop)*4.0))


func cache_position(i:int,stop:int) -> Vector3:
	var side := 1.0 if stop%2==0 else -1.0
	return Vector3([11.5,20.0,25.0,32.0][i],-1.86,Z+side*[2.0,-7.0,9.0,0][i])


func depart(w,dz):
	var d=w.data
	archive[d.stop]={}
	for key in d.sites.keys():
		var site=d.sites[key]
		if site.pos.x<=EDGE:
			continue
		if key in d.carried.values():
			site.pos=Vector3(0,0.22,Z)
			continue
		site.pos.z-=dz
		archive[d.stop][key]=[site,d.bins[key]]
		d.sites.erase(key)
		d.bins.erase(key)


func outside(g,old:Vector3,pos:Vector3) -> Vector3:
	var dz := offset(g.loco.s.position)
	if old.x>=FOOT and absf(old.z-Z)>0.72:
		pos.x=maxf(pos.x,FOOT)
	if pos.x<FOOT:
		pos.z=clampf(pos.z,Z-0.72,Z+0.72)
		pos.y=-1.86*clampf((pos.x-EDGE)/(FOOT-EDGE),0,1)
		return pos
	pos.x=minf(pos.x,37.68)
	pos.y=-1.86
	pos.z=clampf(pos.z,Z+dz-50.0,Z+dz+50.0)
	for site in g.stock.data.sites.values():
		if site.has("cache"):
			var v:Vector3 = pos-Vector3(site.pos.x,pos.y,site.pos.z)
			if v.length()<0.94:
				pos+=v.normalized()*(0.94-v.length())
			if site.cache==3:
				var rear:Vector3 = pos-Vector3(site.pos.x+1.4,pos.y,site.pos.z)
				if absf(rear.x)<0.75 and absf(rear.z)<1.76:
					if absf(old.z-site.pos.z)>=1.76:
						pos.z=site.pos.z+1.77*signf(rear.z)
					else:
						pos.x=site.pos.x+1.4+0.76*signf(rear.x)
	return pos
