extends "res://src/goods.gd"
## Articulate the weapon in crew space. The same grip transforms feed both IK solvers.
var kind: String
var body
var tank
var slider
var damage
var plume:=[]
var goals:=[Vector3.ZERO,Vector3.ZERO]
var two_hands:=false
var sight:=0.0

func build(k):
	kind=k
	body=group(self)
	if k=="katana":
		Blade.build(body,k)
		tank=item(self,"pc80")
		for i in 7:
			plume.append(ball(self,Vector3.ZERO,Vector3.ONE*.03,mat("d3e6e3",0,.36)))
		return
	if k=="hammer":
		tool_model(body,k,false,true)
		batch(body)
	else:
		Rifle.build(body,k)
	tank=item(self,"pc80")
	slider=group(self)
	if k=="hammer":
		cyl(slider,Vector3.LEFT*0.106,0.043,0.142,BRASS,XAX)
		cyl(slider,Vector3.LEFT*0.166,0.095,0.082,STEEL,XAX,8)
		cyl(slider,Vector3.LEFT*0.213,0.088,0.022,RIM,XAX,8)
	else:
		slider.free()
		slider=body.get_node("PK/feed")
	damage=group(self)
	for i in 4:
		box(damage,Vector3(0.011*i,0.008*sin(i),0),Vector3(0.006,0.039,0.004),RUST,Vector3(0,0,-0.31))
	for i in 7:
		plume.append(ball(self,Vector3.ZERO,Vector3.ONE*0.03,mat("d3e6e3",0,0.36)))

func pose(actor,g,id,p,first,dt):
	var b=p.fight
	var r=g.battle.equipped(g,id,kind)
	var hammer:bool=kind=="hammer"
	var a:String=b.action
	var elapsed:float=g.time-b.since
	var u:=clampf(elapsed/maxf(0.01,b.until-b.since),0,1)
	var extend:=smoothstep(0,1,u)
	var take_out:=extend if a=="draw" else (1.0-extend if a=="sheathe" else 1.0)
	var check:=sin(u*PI) if a=="check" else 0.0
	var change:=sin(u*PI) if a=="exchange" else 0.0
	var reload:=sin(PI*smoothstep(0,1,u)) if a=="reload" else 0.0
	if kind=="katana":
		blade_pose(actor,p,r,a,elapsed,take_out,first,check,change)
		return
	var boost:bool=a=="smash"
	var breath:=0.007*sin(g.time*3+p.walk)
	sight=move_toward(sight,1 if b.aim else 0,dt*6.2)
	two_hands=not hammer or change>0 or a=="wind" or boost or check>0
	var rot:=Basis.IDENTITY
	var right:=Vector3.ZERO
	var hold:=Vector3.ZERO
	var scale_part:=1.04 if hammer else 1.53
	var pitch:=clampf(p.pitch,-0.96,1.05)
	var hand_height:=1.29+breath
	if hammer:
		var pull:=smoothstep(0,0.8,elapsed) if a=="wind" else 0.0
		var forward:=0.0
		if a in ["chop","sweep","smash"]:
			var prep:=smoothstep(0,0.14,elapsed) if not boost else 1.0
			forward=smoothstep(0.12,0.259,elapsed)*(1-smoothstep(0.30,0.61,elapsed))
			pull=prep*(1.0-smoothstep(0.13,0.239,elapsed))
		var sweep:float=1.0 if a=="sweep" else 0.0
		hold=Vector3(0,-0.102,0)
		right=Vector3(0.297+0.2*pull*sweep-0.36*forward*sweep,hand_height+0.25*pull-0.17*forward,-0.345-0.174*forward+0.2*pull)
		right=right.lerp(Vector3(0.096,1.27,-0.456),maxf(change,check))
		var tilt:float=-0.38+pull*0.86-forward*1.14
		rot=Basis(Vector3.UP,0.91*forward*sweep)*Basis(Vector3.RIGHT,tilt)*Basis(Vector3.BACK,-1.34*pull*sweep+0.29*forward)*Basis(Vector3.UP,-PI/2+1.05*check)
		slider.position=Vector3(-0.104*(smoothstep(0.1,0.23,elapsed)-smoothstep(0.25,1.2,elapsed)) if boost else 0.0,0.158,0)
		tank.position=Vector3(0.096,0.038-0.25*change,0.094*change)
		tank.rotation=Vector3.ZERO
		tank.scale=Vector3.ONE*0.285
		damage.position=Vector3(-0.087,0.168,0.061)
	else:
		Rifle.fit(body.get_node("PK"),r)
		var recoil:=sin(PI*clampf(elapsed/0.201,0,1)) if a=="fire" else 0.0
		right=Vector3(0.208-0.145*sight,hand_height+0.121*sight+0.027*recoil,-0.284+0.075*recoil+0.039*reload)
		if first:
			right+=Vector3(-0.057*sight,-0.068+0.039*sight,-0.124)
			scale_part=1.32
		hold=Vector3(-0.105,-0.037,0)
		rot=Basis(Vector3.RIGHT,(0.135 if Rifle.has(r,"butt_short") else 0.098)*recoil-0.145*(1.0-sight)+0.22*reload)*Basis(Vector3.UP,PI/2-0.19*(1.0-sight)-check*0.89)*Basis(Vector3.RIGHT,0.6*maxf(change,reload))
		slider.position+=Vector3(0,-reload*0.174,reload*0.065)
		tank.position=Vector3(.009,.036-change*.188,change*.05)
		tank.rotation.z=PI/2
		tank.scale=Vector3.ONE*.138
		damage.position=Vector3(-0.011,0.031,0.039)
	tank.visible=g.stock.cartridge(r)!=null and (change<0.98) and (hammer or change>0.08)
	damage.visible=r.hp<45
	var pivot:=Vector3(0,1.585 if first else 1.479,0)
	var aim_rot:=Basis(Vector3.RIGHT,pitch)
	right=pivot+aim_rot*(right-pivot)
	rot=aim_rot*rot
	var goal=Transform3D(rot.scaled(Vector3.ONE*scale_part),right-rot*hold*scale_part)
	if take_out<1:
		var origin:Transform3D=actor.global_transform.affine_inverse()*actor.equipment[kind].global_transform
		goal=origin.interpolate_with(goal,take_out)
	transform=goal
	goals[1]=to_global(hold)
	var left:Vector3=Vector3(0,0.028,0) if hammer else Vector3(0.063,-0.043,0)
	if change>0:
		left=left.lerp(tank.position,smoothstep(0,0.32,change))
	if reload>0:
		left=left.lerp(slider.position,smoothstep(0,0.36,reload))
	goals[0]=to_global(left)
	for i in plume.size():
		var v:float=(elapsed-(0.22 if boost else 0.0)-i*0.012)/0.373
		var n=plume[i]
		n.visible=(a=="fire" or boost) and v>=0 and v<1
		if n.visible:
			var start:=Vector3(-0.251,0.156,0) if hammer else Vector3(.368 if Rifle.has(r,"barrel_long") else .325,.032,0)
			n.position=start+Vector3((-0.41 if hammer else 0.39)*v,0.18*v+sin(i*7.9)*v*0.18,cos(i*13.4)*0.156*v)
			n.scale=Vector3.ONE*(0.012+sin(v*PI)*0.058)

func blade_pose(actor,p,r,a,t,take,first,check,change):
	Blade.fit(body.get_node("KT"),r)
	var power:bool=a=="smash"
	var cut:bool=a in ["sweep","chop","smash"]
	var side:=1.0 if a=="sweep" else -1.0
	var draw_back:=smoothstep(0,.15,t) if a=="wind" else 0.0
	var angle:float=1.86+check*.97
	var pitch:float=.62+draw_back*.86
	var thrust:=0.0
	if cut:
		var step:=smoothstep(.085,.35,t)
		var recovery:=smoothstep(.35,Blade.stats(r).reset if power else Blade.stats(r).cycle,t)
		var arc:=sin(PI*step)
		thrust=arc*(.26 if power else .185)
		var wind:=1.0 if power else smoothstep(0,.085,t)
		angle=lerpf(angle,PI/2+side*(step-.5)*(1.12 if power else 2.45),wind*(1-recovery))
		pitch=lerpf(pitch,lerpf(1.48 if power else .67,-.62 if power else -.27,step),wind*(1-recovery))
	var pos=Vector3(.269+cos(angle)*.17,1.235+sin(pitch)*.144,-.32-thrust)
	if first: pos+=Vector3(.015,-.03,-.12)
	pos=pos.lerp(Vector3(.125,1.34,-.42),maxf(change,check))
	var aim=Basis(Vector3.RIGHT,clampf(p.pitch,-1,1))
	var rot=aim*Basis(Vector3.UP,angle)*Basis(Vector3.BACK,pitch)*Basis(Vector3.RIGHT,check*.84)
	var eye=Vector3.UP*1.52
	var goal=Transform3D(rot,eye+aim*(pos-eye))
	if take<1:
		goal=(actor.global_transform.affine_inverse()*actor.equipment.katana.global_transform).interpolate_with(goal,take)
	transform=goal
	goals[1]=to_global(Vector3(.019,0,0))
	two_hands=power or a=="wind" or change>0
	tank.visible=change>.09 and change<.99
	tank.scale=Vector3.ONE*.13
	tank.position=Vector3(.193,-change*.185,0)
	tank.rotation.z=PI/2
	goals[0]=to_global(tank.position if change>0 else Vector3(-.076,0,0))
	for i in plume.size():
		var v:float=(t-.18-i*.013)/.32
		plume[i].visible=power and v>=0 and v<1
		if plume[i].visible:
			plume[i].position=Vector3(.18+.21*v,v*.15,v*cos(i)*.12)
			plume[i].scale=Vector3.ONE*(.01+.034*sin(PI*v))
