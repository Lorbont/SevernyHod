extends Node3D

# Common workshop primitives. Cylinders run along local Y, instrument faces look along +Z.
const IRON = "202b30"
const BLACK = "10191c"
const RIM = "516066"
const TEAL = "195054"
const PAINT = "256064"
const COPPER = "b16239"
const BRASS = "d39a50"
const GOLD = "f1c57b"
const WOOD = "6a4130"
const RED = "bc3626"
const IVORY = "f2dfb6"
const BLUE = "4296af"
const ZAX = Vector3(PI / 2, 0, 0)
const XAX = Vector3(0, 0, PI / 2)
var materials := {}
var meshes := {}


func mat(col, metal := 0.22, glow := 0.0) -> StandardMaterial3D:
	if col is Material:
		return col
	var key := str(col, metal, glow)
	if materials.has(key):
		return materials[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(col)
	m.metallic = metal
	m.roughness = 0.34 if metal >= 0.4 else 0.68
	if glow > 0:
		m.emission_enabled = true
		m.emission = Color(col)
		m.emission_energy_multiplier = glow
	materials[key] = m
	return m


func group(parent: Node, pos := Vector3.ZERO, title := "Part") -> Node3D:
	var g := Node3D.new()
	parent.add_child(g)
	g.position = pos
	g.name = title
	return g


func mesh(
	parent: Node, shape: Mesh, pos: Vector3, size: Vector3, col, rot := Vector3.ZERO
) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = shape
	n.material_override = mat(col)
	parent.add_child(n)
	n.position = pos
	n.rotation = rot
	n.scale = size
	return n


func box(parent, pos, size, col, rot := Vector3.ZERO):
	if not meshes.has("box"):
		meshes.box = BoxMesh.new()
	return mesh(parent, meshes.box, pos, size, col, rot)


func cyl(parent, pos, r, h, col, rot := Vector3.ZERO, sides := 24, top := 1.0):
	var key := str(sides, "_", top)
	if not meshes.has(key):
		var shape := CylinderMesh.new()
		shape.radial_segments = sides
		shape.rings = 1
		shape.top_radius = 0.5 * top
		shape.bottom_radius = 0.5
		shape.height = 1
		meshes[key] = shape
	return mesh(parent, meshes[key], pos, Vector3(2 * r, h, 2 * r), col, rot)


func ball(parent, pos, size, col):
	if not meshes.has("ball"):
		var shape := SphereMesh.new()
		shape.radial_segments = 14
		shape.rings = 7
		meshes.ball = shape
	return mesh(parent, meshes.ball, pos, size, col)


func ring(parent, pos, r, t, col, rot := ZAX):
	var key := str("ring", r, t)
	if not meshes.has(key):
		var shape := TorusMesh.new()
		shape.inner_radius = r - t
		shape.outer_radius = r + t
		shape.rings = 36
		shape.ring_segments = 8
		meshes[key] = shape
	return mesh(parent, meshes[key], pos, Vector3.ONE, col, rot)


func align_y(obj: Node3D, a: Vector3, b: Vector3):
	var d := b - a
	obj.position = (a + b) * 0.5
	if d.length() < 0.00001:
		return
	var y := d.normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.99 else Vector3.RIGHT).normalized()
	var sc := obj.scale
	obj.basis = Basis(x, y, x.cross(y)).scaled_local(Vector3(sc.x, d.length(), sc.z))


func rod(parent, a, b, r, col, sides := 12):
	var n = cyl(parent, Vector3.ZERO, r, 1.0, col, Vector3.ZERO, sides)
	align_y(n, a, b)
	return n


func pipe(parent, path: Array, r, col):
	for i in range(1, path.size()):
		rod(parent, path[i - 1], path[i], r, col)
		if i < path.size() - 1:
			ball(parent, path[i], Vector3.ONE * r * 2.08, col)


func lettering(parent, pos, txt, height, col := IVORY, rot := Vector3.ZERO):
	var l := Label3D.new()
	l.text = txt
	l.font_size = 56
	l.pixel_size = height / 50.0
	l.modulate = Color(col)
	l.outline_size = 0
	l.double_sided = false
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	parent.add_child(l)
	l.position = pos
	l.rotation = rot
	return l


func plaque(parent, pos, txt, w, rot := Vector3.ZERO):
	var g := group(parent, pos, "Plate")
	g.rotation = rot
	box(g, Vector3.ZERO, Vector3(w, 0.102, 0.022), BRASS)
	box(g, Vector3(0, 0, 0.014), Vector3(w - 0.017, 0.085, 0.012), BLACK)
	lettering(g, Vector3(0, 0, 0.024), txt, minf(0.048, w * 1.35 / txt.length()))
	return g


func lamp(parent, pos, col, power, reach):
	var l := OmniLight3D.new()
	parent.add_child(l)
	l.position = pos
	l.light_color = Color(col)
	l.light_energy = power
	l.omni_range = reach
	return l


# Batch rigid subassemblies while keeping pivots, letter plates and moving parts independent.
func batch(root: Node3D):
	var bins := {}
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var key := str(mi.mesh.get_instance_id(), "/", mi.material_override.get_instance_id())
		if not bins.has(key):
			bins[key] = []
		bins[key].append(mi)
	for items in bins.values():
		if items.size() < 3:
			continue
		var field := MultiMesh.new()
		field.transform_format = MultiMesh.TRANSFORM_3D
		field.mesh = items[0].mesh
		field.instance_count = items.size()
		var instance := MultiMeshInstance3D.new()
		instance.multimesh = field
		instance.material_override = items[0].material_override
		root.add_child(instance)
		var inverse := root.global_transform.affine_inverse()
		for i in items.size():
			field.set_instance_transform(i, inverse * items[i].global_transform)
			items[i].free()
