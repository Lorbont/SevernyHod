extends Node3D
## Lighting shared by the in-game inspection view and the model sheet.
const Person = preload("res://src/person.gd")
var camera: Camera3D


func build():
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("d5c6b9")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("fff3e8")
	env.ambient_light_energy = 0.54
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	camera = Camera3D.new()
	add_child(camera)
	camera.environment = env
	camera.position = Vector3(0, 0.93, 5)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.16
	camera.current = true
	light(Vector3(3.2, 4, 4.5), 0.94, Color("fff3e1"))
	light(Vector3(-2, 2, -2.4), 2.25, Color("ffcd95"))
	light(Vector3(-2.2, 1, 3.3), 0.38, Color("d5e5ff"))


func light(dir: Vector3, power: float, color: Color):
	var lamp := DirectionalLight3D.new()
	add_child(lamp)
	lamp.look_at(-dir)
	lamp.light_energy = power
	lamp.light_color = color


func actor(x: float, angle: float, slot: int):
	var worker := Person.new()
	add_child(worker)
	worker.build(slot)
	worker.position.x = x
	worker.rotation.y = angle
	shadow_at(x)
	return worker


func shadow_at(x: float):
	# A soft contact shadow, built from concentric rings on a tilted ground plane.
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for n in 16:
		for j in 48:
			for corner in [Vector2(0,0), Vector2(1,0), Vector2(0,1), Vector2(0,1), Vector2(1,0), Vector2(1,1)]:
				var t: float = TAU * (j + corner.y) / 48.0
				var r: float = (n + corner.x) / 16.0
				surface.set_color(Color(0.13, 0.064, 0.035, 0.53 * pow(1 - r * r, 3)))
				surface.add_vertex(Vector3(x + cos(t) * 0.53 * r, 0.012 + sin(t) * 0.059 * r, -0.49))
	var shadow := MeshInstance3D.new()
	add_child(shadow)
	shadow.mesh = surface.commit()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shadow.material_override = mat
