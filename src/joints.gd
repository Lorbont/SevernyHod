extends RefCounted

# Four union centres per section. The freight deck only has a clear aisle
# on the right, so both steam branches run alongside the cargo there.
static func points(cars:int)->Array[Vector3]:
	var out:Array[Vector3]=[]
	for side in [-1.,1.]:
		for z in [.05,.81]: out.append(Vector3(side*1.72,.60,z))
	for i in cars:
		var z:=3.65+8.*i
		for side in [-1.,1.]:
			var x:float=1.2*side if i<3 else 1.31
			var y:float=.36 if i<3 or side<0. else .71
			var offset:float=0. if i<3 or side<0. else .83
			out.append(Vector3(x,y,z+1.77+offset))
			out.append(Vector3(x,y,z+5.68+offset))
	return out
