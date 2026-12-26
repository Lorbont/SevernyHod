extends "res://src/workshop.gd"

var ground
var woods
var track
var tunnel
var foes := {}
var bolts := {}
var ties
var fog
var sparks := []
var tick := 0.0


func build():
	var env = Environment.new()
	var atmosphere = Sky.new()
	var sky = ProceduralSkyMaterial.new()
	sky.sky_top_color = Color("397596")
	sky.sky_horizon_color = Color("ffdeae")
	sky.ground_horizon_color = Color("e9c79d")
	sky.ground_bottom_color = Color("617579")
	atmosphere.sky_material = sky
	env.background_mode = Environment.BG_SKY
	env.sky = atmosphere
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("b8ceda")
	env.ambient_light_energy = 0.39
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.tonemap_exposure = 0.87
	env.fog_enabled = true
	env.fog_density = 0.0058
	env.fog_light_color = Color("dbdacf")
	fog = env
	var sky_node = WorldEnvironment.new()
	sky_node.environment = env
	add_child(sky_node)
	var sun = DirectionalLight3D.new()
	add_child(sun)
	sun.rotation_degrees = Vector3(-32, -42, 0)
	sun.light_color = Color("ffdeb0")
	sun.light_energy = 0.68
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 44.0
	sun.shadow_bias = 0.045
	sun.shadow_normal_bias = 1.4
	ground = box(self, Vector3(0, -2.36, 0), Vector3(660, 1, 710), "82805d")
	track = group(self)
	box(track, Vector3(0, -1.78, 0), Vector3(4.93, 0.28, 620), "635d52")
	ties = group(self)
	for i in range(-130, 160):
		box(ties, Vector3(0, -1.623, i * 0.794), Vector3(3.43, 0.157, 0.226), "453934")
	batch(ties)
	for side in [-1, 1]:
		box(track, Vector3(side * 1.14, -1.505, 0), Vector3(0.117, 0.128, 620), RIM)
	woods = group(self)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4014
	for i in 560:
		var x := rng.randf_range(6, 140) * (1 if i % 2 == 0 else -1)
		if x>0 and x<41:
			x+=36.0
		var z := rng.randf_range(-220, 220)
		var h := rng.randf_range(4, 17)
		cyl(woods, Vector3(x, h * 0.28 - 2, z), h * 0.023, h * 0.55, "503e32", Vector3.ZERO, 6)
		for j in 3:
			cyl(
				woods,
				Vector3(x, h * (0.39 + j * 0.192) - 2, z),
				h * (0.26 - j * 0.054),
				h * 0.57,
				["355f55", "3e685c", "53765e", "234946"][i % 4],
				Vector3.ZERO,
				7,
				0
			)
	for i in 68:
		var x := rng.randf_range(112, 224) * (1 if i % 2 == 0 else -1)
		cyl(
			woods,
			Vector3(x, 0, rng.randf_range(-246, 246)),
			rng.randf_range(49, 102),
			rng.randf_range(57, 146),
			"68818c",
			Vector3.ZERO,
			6,
			0.25
		)
	for i in range(-7, 8):
		var z := i * 28.0
		cyl(woods, Vector3(-4.84, 1.34, z), 0.136, 6.8, WOOD, Vector3.ZERO, 8)
		box(woods, Vector3(-4.84, 4.35, z), Vector3(2.15, 0.13, 0.138), WOOD)
		for x in [-5.71, -4.01]:
			rod(woods, Vector3(x, 4.44, z), Vector3(x, 4.44, z + 28), 0.022, BLACK, 5)
	batch(woods)
	# Fifteen telegraph spans make one tile. Repeat the same instances at the seam.
	for offset in [-420.0, 420.0]:
		var tile := Node3D.new()
		for node in woods.get_children():
			if node is MultiMeshInstance3D:
				tile.add_child(node.duplicate())
		woods.add_child(tile)
		tile.position.z = offset
	tunnel = group(self)
	for side in [-1, 1]:
		box(tunnel, Vector3(side * 4.4, 1.9, 0), Vector3(0.9, 8.52, 220), "383c40")
		for i in range(-8, 9):
			box(tunnel, Vector3(side * 3.94, 1.9, i * 12.7), Vector3(0.278, 8.52, 0.66), IRON)
			box(
				tunnel,
				Vector3(side * 3.78, 2.1, i * 12.7),
				Vector3(0.24, 0.4, 0.335),
				mat("ffaa4a", 0, 1.86)
			)
	box(tunnel, Vector3(0, 6.1, 0), Vector3(9.4, 1, 220), IRON)
	batch(tunnel)
	for i in 26:
		sparks.append(box(self, Vector3.ZERO, Vector3(0.019, 0.034, 0.138), mat("ffad47", 0, 2)))


func update(g, dt):
	tick += dt
	var s = g.loco.s
	var pos: float = s.position
	ties.position.z = fposmod(pos, 0.794)
	woods.position.z = fposmod(pos + 210, 420) - 210
	tunnel.position.z = fposmod(pos - 1330 + 900, 1800) - 900
	ground.material_override = mat(
		"cfdbdb" if s.rail == "snow" else ("625744" if s.rail == "dirty" else "82805d")
	)
	fog.fog_density = 0.012 if s.rail in ["wet", "snow"] else 0.0058
	for i in sparks.size():
		var n = sparks[i]
		n.visible = s.slip
		if s.slip:
			var t := fposmod(tick * 2 + i * 0.116, 1)
			n.position = Vector3(
				(1 if i % 2 == 0 else -1) * (1.2 + t * 0.8),
				-1.42 + sin(t * PI) * 0.84,
				-6 + i % 4 * 1.76 + t * 1.52
			)
	var visible_ids := {}
	trace(g)
	for e in g.enemies:
		if absf(e.pos.z + pos) > 167 or (e.get("life",1)<=0 and g.time-e.hurt>0.67):
			continue
		visible_ids[e.id] = true
		if not foes.has(e.id):
			var n = group(self)
			foes[e.id] = n
			cyl(n,Vector3(0,1.112,-0.063),0.226,0.706,"382824",Vector3(-0.2,0,0),7,1.32)
			ball(n,Vector3(0,1.612,-0.182),Vector3(0.339,0.394,0.351),"736450")
			cyl(n,Vector3(0,1.757,-0.188),0.19,0.178,IRON,Vector3(-0.18,0,0),8,0.65)
			cyl(n,Vector3(0,1.71,-0.188),0.217,0.035,RIM,Vector3(-0.18,0,0),8)
			cyl(n,Vector3(0,0.942,-0.025),0.281,0.093,BLACK,Vector3.ZERO,8)
			cyl(n,Vector3(0,1.32,-0.377),0.063,0.045,mat("f85b23",0,2.25),ZAX,7)
			for side in [-1, 1]:
				var leg=group(n,Vector3(0.143*side,0.869,0),"Leg"+str(side))
				rod(leg,Vector3.ZERO,Vector3(0,-0.422,-0.08),0.108,"3a393a")
				rod(leg,Vector3(0,-0.403,-0.08),Vector3(0,-0.789,0),0.086,BLACK)
				box(leg,Vector3(0,-0.774,-0.065),Vector3(0.188,0.17,0.31),IRON)
				var arm=group(n,Vector3(side*0.268,1.38,-0.125),"Arm"+str(side))
				rod(arm,Vector3.ZERO,Vector3(side*0.086,-0.32,0),0.097,IRON)
				rod(arm,Vector3(side*0.086,-0.32,0),Vector3(side*0.064,-0.432,-0.32),0.072,"745144")
				ball(arm,Vector3(side*0.064,-0.432,-0.32),Vector3.ONE*0.187,BLACK)
				ball(n, Vector3(side * 0.067, 1.69, -0.346), Vector3.ONE * 0.058, mat("ff6420", 0, 2.8))
			var bar=group(n,Vector3.UP*2.03,"Life")
			box(bar,Vector3.ZERO,Vector3(0.94,0.089,0.025),BLACK)
			box(bar,Vector3(0,0,0.025),Vector3(0.89,0.055,0.021),mat("ef7848",0,1.35)).name="Meter"
		var enemy = foes[e.id]
		enemy.position = e.pos + Vector3(0, -1.85, pos)
		enemy.rotation.y = e.get("yaw",signf(e.pos.x)*PI/2-PI)+PI
		enemy.rotation.z = 0.091 * sin(tick * 11) if e.search > 0 else 0.0
		var since:float=g.time-e.get("hurt",-10)
		enemy.rotation.x=1.53*smoothstep(0,0.58,since) if e.get("life",1)<=0 else maxf(0,0.22-since)
		for side in [-1,1]:
			var walk:float=sin(tick*8.6)*side*0.44 if e.search>0 else 0.0
			enemy.get_node("Leg"+str(side)).rotation.x=walk
			enemy.get_node("Arm"+str(side)).rotation.x=-walk*0.78+maxf(0,e.get("next",0.0)-g.time-1.11)*2.87
		var hp=enemy.get_node("Life")
		hp.visible=e.get("life",1)>0 and since<4.2
		if hp.visible and get_viewport().get_camera_3d():
			hp.global_basis=get_viewport().get_camera_3d().global_basis
			var ratio:float=e.life/g.stock.cfg.combat.enemyLife
			hp.get_node("Meter").scale.x=0.89*ratio
			hp.get_node("Meter").position.x=-0.445*(1-ratio)
	for k in foes.keys():
		if not visible_ids.has(k):
			foes[k].queue_free()
			foes.erase(k)


func trace(g):
	var active:={}
	for shot in g.battle.shots:
		var id=shot.round.id
		active[id]=true
		if not bolts.has(id):
			var bolt=group(self)
			cyl(bolt,Vector3.ZERO,0.026,0.46,RIM,ZAX,8)
			cyl(bolt,Vector3.BACK*0.31,0.016,0.54,mat("ffbe69",0,2.65),ZAX,6)
			bolts[id]=bolt
		var node=bolts[id]
		node.position=shot.pos
		node.look_at(shot.pos+shot.vel)
	for id in bolts.keys():
		if not active.has(id):
			bolts[id].queue_free()
			bolts.erase(id)
