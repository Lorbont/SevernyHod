extends "res://src/workshop.gd"

const GRIP=Vector3(0,-.074,0)
const BITE=Vector3(.034,.151,0)
var tools=[]

# Side profiles of the forged head and moving jaw, in millimetres.
func forge(root,outline:Array,depth:float,col):
	var shape=PackedVector2Array()
	for i in range(0,outline.size(),2):
		shape.append(Vector2(outline[i],outline[i+1])*.001)
	var faces=Geometry2D.triangulate_polygon(shape)
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	for side in [-1,1]:
		for i in faces.size():
			var v=shape[faces[i if side<0 else faces.size()-i-1]]
			st.add_vertex(Vector3(v.x,v.y,depth*side))
	for i in shape.size():
		var a=shape[i-1]
		var b=shape[i]
		var p=Vector3(a.x,a.y,depth)
		var q=Vector3(b.x,b.y,depth)
		var d=Vector3.BACK*depth*2.
		for v in [p,q,q-d,p,q-d,p-d]: st.add_vertex(v)
	st.generate_normals()
	mesh(root,st.commit(),Vector3.ZERO,Vector3.ONE,col)

func create_tool():
	var n=group(self,Vector3.ZERO,"AdjustableSpanner")
	var steel=mat("bcc5bd",.54)
	var chrome=mat("f4e3ba",.46)
	var bronze=mat("dc9d43",.44)
	forge(n,[-14,-148,14,-148,14,55,26,78,24,127,7,143,6,181,-5,190,-25,176,-44,148,-50,118,-39,89,-17,60],.014,steel)
	forge(n,[22,114,52,115,68,124,70,162,63,179,54,180,51,141,25,136],.012,chrome)
	# Recess, rack and threaded adjusting wheel.
	box(n,Vector3(-.004,.095,0),Vector3(.055,.032,.029),IRON)
	cyl(n,Vector3(-.005,.095,0),.015,.044,BRASS,XAX)
	for i in 7:
		cyl(n,Vector3(-.023+i*.006,.095,0),.018,.003,chrome,Vector3(.08,.14,PI/2),16)
	box(n,Vector3(.029,.125,0),Vector3(.062,.014,.028),RIM)
	for side in [-1,1]:
		box(n,Vector3(-.003,.024,side*.014),Vector3(.016,.095,.002),IRON)
		for j in 8:
			box(n,Vector3(-.016+.005*j,.143,side*.014),Vector3(.001,.006 if j%4 else .012,.002),BLACK)
		cyl(n,Vector3(-.034,.122,.014*side),.008,.004,bronze,ZAX,8)
	# Dark grip with brass retaining bands, hanging eye and painted collar.
	cyl(n,Vector3(0,-.083,0),.021,.151,IRON,Vector3.ZERO,12)
	for i in 12:
		cyl(n,Vector3(0,-.021-i*.011,0),.022,.008,"65402c",Vector3(0,0,.06),16)
	for h in [-.154,-.01,.064]:
		cyl(n,Vector3(0,h,0),.023,.008,bronze)
	cyl(n,Vector3(0,-.022,0),.023,.014,RED)
	ring(n,Vector3(0,-.173,0),.019,.007,steel)
	batch(n)
	return n

# Called after route projection, matching the same articulated car as its owner.
func update(game,_dt):
	var state=game.g.loco.s.wrenches
	while tools.size()<state.size(): tools.append(create_tool())
	for i in tools.size():
		var tool=tools[i]
		tool.visible=false
		if i>=state.size(): continue
		var item=state[i]
		if item.owner==0:
			var spin:float=sin(game.g.time*8.)*.85*smoothstep(.055,.34,item.pos.y-item.floor)
			var rot=Basis.from_euler(Vector3(-PI/2+spin,item.yaw,0))
			var loc:Vector3=item.pos-Vector3.UP*.021
			tool.global_transform=game.route_view.passenger(loc)*Transform3D(rot,loc)
		else:
			if not game.people.has(item.owner): continue
			var actor=game.people[item.owner]
			if actor.wrench_index!=i: continue
			tool.global_transform=actor.global_transform*actor.wrench_pose
		tool.visible=true
