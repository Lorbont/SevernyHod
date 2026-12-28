extends RefCounted
const Regions=preload("res://src/regions.gd")
var next_update:=0.0
const Z = 23.65
const EDGE = 2.08
const FOOT = 5.88
const DURATION = 1.15
var archive := {}
var terrain=preload("res://src/terrain.gd").new()


static func offboard(pos:Vector3)->bool:
	return pos.y< -0.01 or absf(pos.x)>EDGE

static func beside_train(g,pos:Vector3)->bool:
	return absf(pos.x)<2.46 and pos.z> -11 and pos.z<4.2+g.loco.s.cars.size()*8

func type_id(w,stop:int)->int:
	return 0 if stop==0 else Regions.roll(w.data.world_seed,stop,0,2)%w.cfg.outposts.size()

func title(w,stop: int) -> String:
	return w.cfg.outposts[type_id(w,stop)][0]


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
		if s.tunnel or absf(fposmod(s.position+Z-1330+900,1800)-900)<114:
			return w.refuse("Для выхода остановитесь вне тоннеля")
		d.stop=Regions.nearest(d.world_seed,s.position)
		stream(g,true)
		s.parked=true
	else:
		for p in g.players.values():
			if offboard(p.pos) or p.pos.x>1.75:
				return w.refuse("Дождитесь возвращения всей бригады")
		if g.bucket.owner==0 and offboard(g.bucket.pos):
			return w.refuse("Верните угольное ведро в поезд")
		stream(g,true,true)
	d.deployed=open
	d.changed=g.time
	d.motions[id]={"kind":"ReachRight","at":g.time,"key":"ramp"}
	g.loco.sound.emit("hinge","ramp")
	return true


func arrive(w,dz,stop):
	var d=w.data
	if archive.has(stop):
		for key in archive[stop]:
			var entry = archive[stop][key]
			d.sites[key]=entry[0]
			d.sites[key].pos.z+=dz
			d.bins[key]=entry[1]
		archive.erase(stop)
		return
	var loot = [{"iron":15,"oil":4,"rubber":8,"coal":10},
		{"copper":10,"zinc":5,"iron":9,"oil":3},
		{"wood":8,"fiber":9,"hide":4,"tannin":4},
		w.cfg.outposts[type_id(w,stop)][1]]
	var names=["Путевой запас","Ремонтный комплект","Склад бригады",title(w,stop)]
	for i in loot.size():
		var at = cache_position(i,stop)
		var key = "cache"+str(w.uid())
		w.site(key,names[i],"pack",at+Vector3(0,0.5,dz))
		d.sites[key].cache=i
		d.sites[key].station_id=stop
		for k in loot[i]:
			w.fill_bin(key,k,int(loot[i][k]))
		if i==1:
			var worn = w.make("pc80")
			worn.hp=45
			worn.state="Изношено"
			w.insert(d.bins[key],worn,w.limits(key))
			w.fill_bin(key,"seal",1)
	var trip=preload("res://src/expedition.gd")
	var caches=[Vector3(32,-31.63,Z+dz-51)]
	for h in trip.homes(d.world_seed,stop):
		caches.append(Vector3(h.x,-1.59,Z+dz+h.z-2.55*signf(h.z)))
	for i in caches.size():
		var key="pack"+str(w.uid())
		w.site(key,"Шахтёрская сумка" if i==0 else "Запасы жителей","pack",caches[i])
		d.sites[key].station_id=stop
		if i==0:
			w.fill_bin(key,"seal",2)
			w.fill_bin(key,"coal",2)
		else:
			w.fill_bin(key,["oil","rubber","wood","fiber","copper"][Regions.roll(d.world_seed,stop,i,87)%5],2)
	for i in 4:
		w.spawn(w.make(["iron","copper","rubber","wood"][i],3),Vector3(8.7+3.1*i,-1.68,Z+dz+sin(i*13.4+stop)*4.0))


func cache_position(i:int,stop:int) -> Vector3:
	var side := 1.0 if stop%2==0 else -1.0
	return Vector3([11.5,20.0,25.0,32.0][i],-1.86,Z+side*[2.0,-7.0,9.0,0][i])


# Integers identify persistent station inventories. Vector2i keys store
# loose cargo in tile-local metres, independent of the train's position.
func stream(g,force=false,closing=false):
	if not force and g.time<next_update: return
	next_update=g.time+.4
	var w=g.stock
	var d=w.data
	var distance:float=g.loco.s.position
	var cells={} if closing else Regions.wanted(g,1)
	var desired={}
	for c in cells:
		var base=Regions.origin(c,distance)
		if c.x==0:
			for n in Regions.nearby(d.world_seed,(c.y+.5)*Regions.SIZE,Regions.SIZE*.5):
				var dz=distance-Regions.station(d.world_seed,n)
				if absf(dz)<190:
					desired[n]=true
				else:
					for player in g.players.values():
						if absf(player.pos.x)<190 and absf(player.pos.z-Z-dz)<190:
							desired[n]=true
							break
		if archive.has(c):
			for key in archive[c]:
				var entry=archive[c][key]
				d.sites[key]=entry[0]
				d.sites[key].pos+=base
				d.bins[key]=entry[1]
			archive.erase(c)
			d.revision+=1
	for n in d.loaded_stops.keys():
		if desired.has(n): continue
		archive[n]={}
		g.battle.depart(g,n)
		d.loaded_stops.erase(n)
		d.revision+=1
	for key in d.sites.keys():
		var site=d.sites[key]
		if key in d.carried.values():
			if closing: site.pos=Vector3(0,.22,Z)
			continue
		if not site.has("station_id") and site.pos.y>=-.5 and absf(site.pos.x)<=EDGE: continue
		var cell=Regions.cell(site.pos,distance)
		var owner=site.get("station_id",cell)
		if site.has("station_id"):
			if desired.has(owner): continue
			site.pos.z-=distance-Regions.station(d.world_seed,owner)
		else:
			if cells.has(cell): continue
			site.pos-=Regions.origin(cell,distance)
		if not archive.has(owner): archive[owner]={}
		archive[owner][key]=[site,d.bins[key]]
		d.sites.erase(key)
		d.bins.erase(key)
		d.revision+=1
	for n in desired:
		if d.loaded_stops.has(n): continue
		d.loaded_stops[n]=true
		arrive(w,distance-Regions.station(d.world_seed,n),n)
		g.battle.arrive(g,n)
		d.revision+=1

func outside(g,old:Vector3,pos:Vector3) -> Vector3:
	var ramp=absf(old.z-Z)<=.72 and (old.x>=0 and old.x<FOOT and old.y> -1.86 or old.x>=FOOT and pos.x<FOOT)
	if ramp and pos.x<FOOT:
		pos.z=clampf(pos.z,Z-.72,Z+.72)
		pos.y=-1.86*clampf((pos.x-EDGE)/(FOOT-EDGE),0,1)
		return pos
	if beside_train(g,pos):
		if absf(old.x)>=2.46: pos.x=signf(old.x)*2.46
		else: pos.z=old.z
	if pos.x>EDGE and pos.x<FOOT and absf(pos.z-Z)<.73:
		pos.z=Z+(.74 if old.z>Z else -.74)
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
	pos.y=terrain.at(g,pos)
	return pos
