extends RefCounted

const SLOTS={"front":"Грудь","rear":"Спина","pads":"Плечи","collar":"Шея","pockets":"Подсумки","belt":"Пояс","rack160":"Рама","r160":"Резервуар"}
const DEF={"front":8,"heavyfront":11,"rear":7,"pads":6,"collar":5}
const KIT=["front","rear","pads","collar","pockets","belt","rack160","r160"]

static func slot(k):
	return "front" if k=="heavyfront" else k

static func part(v,s):
	if v:
		for t in v.parts:
			if slot(t.k)==s: return t
	return null

static func active(v,s)->bool:
	var t=part(v,s)
	return t!=null and t.hp>0 and v.hp>0

static func worn(w,id):
	return w.by_id(w.data.bins.get(w.bag(id),[]),w.data.equipped.get(id,{}).get("vest",-1))

static func kit(w,id):
	var v=w.make("vest")
	for k in KIT:
		var t=w.make(k)
		if k=="r160": t.charge=160.0
		v.parts.append(t)
	var bag=w.data.bins[w.bag(id)]
	if w.insert(bag,v,w.cfg.bag):
		w.data.equipped[id].vest=v.id
		w.insert(bag,w.make("heavyfront"),w.cfg.bag)
		w.data.revision+=1

static func shared(w,v,cost):
	var t=part(v,"r160")
	if t and active(v,"rack160") and t.hp>=w.cfg.sealMinimum and t.charge>=cost:
		return t
	return null

static func source(g,id,r,cost):
	if g.players[id].fight.get("link",true):
		var t=shared(g.stock,worn(g.stock,id),cost)
		if t: return t
	var local=g.stock.cartridge(r)
	return local if local and local.hp>=g.stock.cfg.sealMinimum and local.charge>=cost else null

static func hit(g,id,dir,raw,neck=false,pierce=0):
	var p=g.players[id]
	var v=worn(g.stock,id)
	var b=p.fight
	var dot=Vector3.FORWARD.rotated(Vector3.UP,p.yaw).dot(dir.normalized())
	var s="collar" if neck else ("pads" if absf(dot)<.48 else ("front" if dot>0 else "rear"))
	b.zone=s
	b.pierced=false
	var damage:int=raw
	if active(v,s):
		var t=part(v,s)
		var resistance:int=mini(DEF[t.k],t.hp)
		b.pierced=pierce>0 and pierce>=resistance
		var protection:int=0 if b.pierced else resistance
		var tank=shared(g.stock,v,4) if b.get("link",true) else null
		if tank:
			tank.charge-=4
			protection+=3
		damage=maxi(1,raw-protection)
		t.hp=maxi(0,t.hp-(24 if b.pierced else 12))
		t.state="Разрушено" if not t.hp else "В работе"
		g.stock.data.revision+=1
	b.received=damage
	b.life=maxi(0,b.life-damage)

static func signature(v):
	var result=""
	if v:
		for t in v.parts: result+=t.k+str(t.hp>0)
	return result

# Torso-local blockout, negative Z faces forward.
static func draw(a,n,v,only=""):
	var leather="674932"
	var steel="516570"
	if only=="":
		a.box(n,Vector3.ZERO,Vector3(.38,.39,.33),"23393b")
		for side in [-1,1]:
			a.box(n,Vector3(.14*side,.117,0),Vector3(.064,.27,.374),leather)
	for t in v.parts:
		var m=a.group(n,Vector3.ZERO,t.k)
		var col=steel if t.hp>0 else "803829"
		match slot(t.k):
			"front","rear":
				var sign_z=-1 if slot(t.k)=="front" else 1
				m.position=Vector3(0,.034,sign_z*.19)
				a.box(m,Vector3.ZERO,Vector3(.32,.255,.07 if t.k=="heavyfront" else .042),col)
				for i in [-1,1]:
					a.box(m,Vector3(0,.098*i,.036*sign_z),Vector3(.29,.012,.014),a.BRASS)
			"pads":
				for i in [-1,1]: a.box(m,Vector3(i*.237,.162,0),Vector3(.129,.13,.26),col,Vector3(0,0,-.2*i))
			"collar":
				m.position.y=.23
				a.cyl(m,Vector3.ZERO,.152,.093,col,Vector3.ZERO,10)
			"belt":
				m.position.y=-.197
				a.box(m,Vector3.ZERO,Vector3(.424,.076,.375),leather)
				a.box(m,Vector3(0,0,-.196),Vector3(.074,.05,.024),a.BRASS)
			"pockets":
				m.position=Vector3(0,-.113,-.217)
				for i in [-1,0,1]:
					a.box(m,Vector3(.112*i,0,0),Vector3(.098,.115,.088),leather)
					a.box(m,Vector3(.112*i,.021,-.045),Vector3(.09,.035,.012),a.TAN)
			"rack160":
				m.position.z=.234
				for i in [-1,1]: a.box(m,Vector3(.084*i,0,0),Vector3(.032,.42,.055),col)
			"r160":
				m.position.z=.31
				a.cyl(m,Vector3.ZERO,.093,.37,a.TEAL,Vector3.ZERO,12)
				for i in [-1,1]: a.cyl(m,Vector3(0,.145*i,0),.1,.035,a.BRASS)
				a.cyl(m,Vector3.UP*.206,.033,.05,a.COPPER)
		if only!="": m.position=Vector3.ZERO
