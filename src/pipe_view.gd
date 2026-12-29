extends "res://src/workshop.gd"
const Joints=preload("res://src/joints.gd")
var unions:Array[Vector3]
var sections:Array
var damage:Node3D
var spray:Array[Node3D]=[]
var active:=-1

func build(parts:Array):
	sections=parts
	unions=Joints.points(parts.size()-1)
	for section in parts.size():
		var root=group(parts[section],Vector3.ZERO,"Steam lines")
		for side in 2:
			var idx:int=4*section+2*side
			var pt:=unions[idx]
			var s:=signf(pt.x)
			if section==0:
				# Boiler takeoff to the underfloor manifold, clear of the steps.
				pipe(root,[Vector3(.91*s,.60,-1.30),Vector3(pt.x,.60,-1.30),
					Vector3(pt.x,.60,1.),Vector3(pt.x,-.14,1.),Vector3(pt.x,-.14,3.21),
					Vector3(1.20*s,-.14-.1*side,3.65)],.068,COPPER)
				for z in [-.63,.43,.98]:
					bracket(root,Vector3(pt.x,.60,z))
			else:
				var z:=3.65+8.*(section-1)
				var a:=Vector3(pt.x,pt.y,z+(1.05 if section==1 else .48))
				var b:=Vector3(pt.x,pt.y,z+7.58)
				var floor_y:float=-.14 if side==0 else -.24
				pipe(root,[Vector3((-1.2 if section==4 and side==0 else pt.x),floor_y,z),Vector3(pt.x,floor_y,a.z),a,b,
					Vector3(pt.x,floor_y,b.z),Vector3(pt.x,floor_y,z+8.)],.066,COPPER)
				for at in [a.z+.19,z+3.94,b.z-.19]:
					bracket(root,Vector3(pt.x,pt.y,at))
				if section==1:
					for dz in [2.4,4.6,6.8]:
						rod(root,Vector3(pt.x,pt.y,z+dz),Vector3(s*1.745,.52,z+dz),.048,BRASS)
						cyl(root,Vector3(pt.x,pt.y,z+dz),.083,.116,IRON,ZAX,14)
			coupling(root,pt)
			coupling(root,unions[idx+1])
		batch(root)
	damage=group(parts[0],Vector3.ZERO,"Split packing")
	damage.visible=false
	cyl(damage,Vector3(.008,.013,0),.127,.039,"a63622",Vector3(1.71,0,.12),12)
	cyl(damage,Vector3(.015,.018,.023),.117,.018,"4c2b21",Vector3(1.71,0,.12),12)
	# Displaced packing and a streak of rust stay visible after venting.
	for i in 3:
		var h:=.072+.035*i
		rod(damage,Vector3(.099,-.059,.024*i-.03),Vector3(.088,-h-.06,.024*i-.03),.009,"803b21",7)
		ball(damage,Vector3(.088,-h-.06,.024*i-.03),Vector3(.026,.043,.026),"994822")
	var texture:=GradientTexture2D.new()
	texture.gradient=Gradient.new()
	texture.gradient.colors=PackedColorArray([Color("fafaf0c9"),Color("cbe4eb00")])
	texture.fill=GradientTexture2D.FILL_RADIAL
	texture.fill_from=Vector2(.5,.5)
	texture.fill_to=Vector2(1.,.5)
	var fog:=StandardMaterial3D.new()
	fog.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	fog.billboard_mode=BaseMaterial3D.BILLBOARD_ENABLED
	fog.billboard_keep_scale=true
	fog.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	fog.albedo_texture=texture
	var shape:=QuadMesh.new()
	for i in 16:
		var puff=mesh(damage,shape,Vector3.ZERO,Vector3.ONE,fog)
		puff.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		spray.append(puff)

func bracket(root,at:Vector3):
	box(root,Vector3(at.x,at.y*.5,at.z),Vector3(.046,at.y,.064),IRON)
	box(root,Vector3(at.x,.028,at.z),Vector3(.21,.055,.16),RIM)
	cyl(root,at,.084,.085,IRON,ZAX,16)
	cyl(root,at,.086,.029,BRASS,ZAX,16)

func coupling(root,p:Vector3):
	cyl(root,p,.102,.31,IRON,ZAX,14)
	for side in [-1.,1.]:
		cyl(root,p+Vector3.BACK*(.153*side),.108,.033,BRASS,ZAX,14)
		cyl(root,p+Vector3.BACK*(.078*side),.128,.098,"e2af62",ZAX,6)
		cyl(root,p+Vector3.BACK*(.208*side),.069,.048,TEAL,ZAX,14)

func update(s,clock:float):
	var idx:int=s.get("joint",-1) if s.leak else -1
	if idx<0 or idx>=unions.size():
		damage.visible=false
		active=-1
		return
	if idx!=active:
		active=idx
		var point:=unions[idx]
		var parent=sections[idx>>2]
		if damage.get_parent()!=parent: damage.reparent(parent,false)
		damage.position=point
		damage.rotation.y=PI if point.x>0. else 0.
		damage.visible=true
	var power:=clampf(s.line_bar/8.,.05,1.)
	for i in spray.size():
		var puff:=spray[i]
		puff.visible=s.line_bar>.1
		if not puff.visible: continue
		var t:=fposmod(clock*(.83+power*.69)+i/16.,1.)
		var span:=t*sqrt(power)
		puff.position=Vector3(.081+.48*span,.09+span*(.46+.76*t),sin(3.*i+clock)*.087*span)
		puff.scale=Vector3.ONE*(.088+span*.54)*maxf(.001,1.-smoothstep(.72,1.,t))
