extends SceneTree
const Person = preload("res://src/person.gd")
const Crew = preload("res://src/crew.gd")
const Cab = preload("res://src/cab.gd")
const StudioView = preload("res://src/player/showcase.gd")
var failures := 0
var checks := 0


func _initialize():
	run.call_deferred()


func expect(condition, label):
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL ", label)


func run():
	var route=preload("res://src/route.gd")
	for distance in range(-2000,2100,13):
		var n=distance+23.65
		var forward=route.offset(72913,n+.5)-route.offset(72913,n-.5)+Vector3.FORWARD
		expect(absf(forward.length()-1.)<.0002,"track length")
		expect(absf(forward.y*1000.-route.grade(distance))<.02,"gradient")
		var car=route.pose(72913,distance,7.65,3.)
		var next=route.pose(72913,distance,15.65,3.)
		var joint=Vector3.BACK*11.65
		expect((car*joint).distance_to(next*joint)<.08,"coupler gap %d %f"%[distance,(car*joint).distance_to(next*joint)])
		expect(car.basis.is_conformal(),"rigid coach")
	for i in range(-8,9):
		var a=Vector2i(0,i)
		var b=a+Vector2i.DOWN
		var p=route.tile(72913,a,100.)+route.local(72913,a,Vector3(0,0,-128))
		var q=route.tile(72913,b,100.)+route.local(72913,b,Vector3.ZERO)
		expect(p.distance_to(q)<.001,"rail seam")
	var actor = Person.new()
	root.add_child(actor)
	actor.build(0)
	var sk: Skeleton3D = actor.skeleton
	expect(sk.get_bone_count() == 56, "bones")
	expect(actor.sockets.size() == 11, "mounts")
	expect(actor.finger_tracks[0].size() == 15 and actor.finger_tracks[1].size() == 15, "finger tracks")
	for socket in actor.sockets.values():
		expect(socket.get_parent().bone_idx >= 0, socket.name)
	for child in sk.get_children():
		if child is MeshInstance3D:
			expect(child.skin != null and child.get_node(child.skeleton) == sk, child.name)
	var clips = actor.animation.get_animation_list()
	expect(clips.size() == 17, "animations")
	for key in StudioView.NAMES:
		expect(key in clips, key)
		var changed := false
		var seed := []
		for phase in [0.0, 0.25, 0.5, 0.75, 1.0]:
			actor.sample(key, phase)
			for i in sk.get_bone_count():
				var bone := sk.get_bone_global_pose(i)
				if phase == 0:
					seed.append(bone)
				elif not seed[i].is_equal_approx(bone):
					changed = true
				expect(bone.is_finite() and absf(bone.basis.determinant()-1) < 0.005, key + " " + str(i))
		expect(changed, "animated " + key)
	var g = Crew.new()
	g.join(1)
	var cab = Cab.new()
	root.add_child(cab)
	cab.build(g)
	var p = g.players[1]
	var s = g.loco.s
	var tests := {
		"regulator": [1.02,0.11,0], "reverser":[1.17,0.12, -0.24],
		"brake":[0.86,0,-1.23], "independent":[0.89,0.12,-PI/2],
		"sander":[0.91,0.7,-PI/2], "injector":[-1.11,0,0.31],
		"whistle":[1.13,0,-0.1], "emergency":[-0.8,0.23,PI/2],
		"damper":[-0.87,0,0], "door":[0.17,0.03,-0.22],
		"emergency0":[0.92,4.19,-0.52], "fire":[0.05,0.01,0], "hopper":[-0.74,1.61,PI]
	}
	for key in tests:
		var coords: Array = tests[key]
		p.pos = Vector3(coords[0],0,coords[1])
		p.yaw = coords[2]
		g.release(1)
		s.door = float(key == "fire")
		s.opening = key == "fire"
		g.bucket.owner = 1 if key in ["fire","hopper"] else 0
		g.bucket.kg = 25.0 if key == "fire" else 0.0
		expect(g.start(1,key,0,tests.keys().find(key)+1), "start " + key)
		g.time += 0.65
		actor.position = p.pos
		actor.rotation.y = p.yaw
		var max_gap := 0.0
		var row := []
		for value in [0.0,0.25,0.5,0.75,1.0]:
			if key in Crew.ANALOG:
				s[key] = value * 200 - 100 if key == "reverser" else value * 100
			s.door = value if key == "door" else float(key == "fire")
			s.emergency_handle = value
			s.sander = value > 0.5
			s.whistle = true
			p.progress = value
			cab.update(g, 0.4)
			for j in 20:
				actor.animate(1, p, cab, g, false, 1.0 / 30)
			var this_gap := 0.0
			var active_hands := 0
			for i in 2:
				if actor.weights[i] < 0.99:
					continue
				active_hands += 1
				var side := "_L" if i == 0 else "_R"
				var wrist := sk.get_bone_global_pose(sk.find_bone("Hand" + side))
				var marker: Marker3D = actor.sockets["Grip" + side]
				var grip := sk.to_global(wrist * marker.position)
				var gap := grip.distance_to(actor.hand_goals[i])
				this_gap = maxf(this_gap, gap)
			expect(active_hands == (2 if g.bucket.owner else 1), key + " active hands")
			row.append(snappedf(this_gap, 0.001))
			max_gap = maxf(max_gap, this_gap)
		print(key, " / grip errors (m) ", row)
		expect(max_gap < 0.015, key + " grip distance")
	print("RIG ", checks, " checks, ", failures, " failures")
	quit(1 if failures else 0)
