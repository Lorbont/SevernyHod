extends RefCounted
const Model=preload("res://src/katana.glb")
const Parts=preload("res://src/rifle.gd")
const SLOTS={"edge":"Клинок","tsuba":"Гарда","pommel":"Навершие","booster":"Паровой узел","wrap":"Рукоять"}

static func kit(w,id):
	var v=w.make("katana")
	var bag=w.data.bins[w.bag(id)]
	for k in w.recipes.katana.needs: v.parts.append(w.make(k))
	w.cartridge(v).charge=80.0
	if w.insert(bag,v,w.cfg.bag):
		w.data.equipped[id].katana=v.id
		for k in Parts.OPTIONS:
			if Parts.slot(k) in SLOTS: w.insert(bag,w.make(k),w.cfg.bag)
		w.data.revision+=1

static func stats(r):
	var heavy=Parts.has(r,"pommel_heavy")
	var light=Parts.has(r,"tsuba_light")
	var eco=Parts.has(r,"booster_eco")
	var long_edge=Parts.has(r,"edge_long")
	return {"cut":28 if heavy else 24,"power":48+(4 if heavy else 0)-(4 if eco else 0),
		"reach":2.52 if long_edge else 2.4,"cost":6 if eco else 9,
		"cycle":.49+(.07 if long_edge else 0.0)-(.06 if light else 0.0),
		"reset":.79 if Parts.has(r,"wrap_thick") else .96,
		"draw":.35+(.05 if heavy else 0.0)-(.09 if light else 0.0)}

static func fit(model,r):
	for m in model.get_children():
		var scale=Vector3.ONE
		var anchor=Vector3.ZERO
		match str(m.name):
			"edge":
				if Parts.has(r,"edge_long"):
					scale.x=1.205
					anchor.x=.245
			"tsuba":
				if Parts.has(r,"tsuba_light"): scale.y=.8; scale.z=.85
			"pommel":
				if Parts.has(r,"pommel_heavy"): scale.y=1.22; scale.z=1.24
			"booster":
				if Parts.has(r,"booster_eco"): scale.y=.85; scale.z=.85
			"wrap":
				if Parts.has(r,"wrap_thick"): scale.y=1.24; scale.z=1.24
		m.scale=scale
		m.position=anchor-anchor*scale

static func build(n,k,r=null):
	var m=Model.instantiate()
	n.add_child(m)
	m.name="KT"
	if k=="katana": fit(m,r)
	else:
		var part=m.get_node(NodePath(Parts.slot(k)))
		for child in m.get_children():
			if child!=part: child.free()
		fit(m,{"parts":[{"k":k}]})
		var box=part.mesh.get_aabb()
		part.position=-part.scale*box.get_center()
		var dims=part.scale*box.size
		m.scale=Vector3.ONE*.46/dims[dims.max_axis_index()]
	return m
