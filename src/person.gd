extends Node3D
## One skinned GLB instance per crew member. Only pose data lives on the client.
const MODEL = preload("res://src/player/railworker.glb")
const Teleprinter = preload("res://src/teleprinter.gd")
const COLORS = ["495d7b", "965040", "416858", "755779", "896432", "416779"]
const SIDES = ["L", "R"]

var model: Node3D
var skeleton: Skeleton3D
var animation: AnimationPlayer
var sockets := {}
var clips := {}
var pose := PackedVector4Array()
var hips := Vector3.ZERO
var active := ""
var upper_body := []
var arms := []
var seated := false
var slot := 0
var hand_side := 1
var hand_goals := [Vector3.ZERO, Vector3.ZERO]
var weights := [0.0, 0.0]
var last_stride := 0.0
var stride := 0.0
var walking := 0.0
var approach := Vector3.ZERO
var foot_phase := 0.0
var foot_mix := 0.0
var foot_clip := "Walk"
var leg_tracks := {}
var finger_tracks := [[], []]
var paper: Teleprinter
var paper_note := []
var read_amount := 0.0
const Wrench=preload("res://src/wrench_view.gd")
var wrench_index:=-1
var wrench_pose:=Transform3D.IDENTITY


func spanner_grip(p,first:bool,aim:Vector3,time:float)->Vector3:
	var basis_tool:Basis
	var target:Vector3
	if p.use in ["joint","repair"]:
		# The jaws stay on the nut while the hand moves in an arc.
		var turn:=sin(time*TAU*1.35)
		var facing:=global_position-aim
		facing.y=0.
		var angle:=atan2(facing.x,facing.z)
		basis_tool=Basis(Vector3.UP,angle)*Basis(Vector3.BACK,.49*turn+2.17)
		target=aim+basis_tool*(Wrench.GRIP-Wrench.BITE+Vector3.BACK*(.115 if p.use=="joint" else .045))
	else:
		var eye=get_viewport().get_camera_3d() if first else null
		var sway:=sin(stride)*.009
		var breath:=sin(time*2.7)*.006
		if eye:
			var zoom:=clampf(eye.fov/72.,.65,1.)
			target=eye.to_global(Vector3(.175*zoom+sway,-.202*zoom+breath,-.46))
			basis_tool=eye.global_basis*Basis.from_euler(Vector3(-.25,-.36,-.22+sway))
		else:
			target=to_global(Vector3(.27+sway,1.14+breath,-.37))
			basis_tool=global_basis*Basis.from_euler(Vector3(-.48,-.29,-.18+sway))
	wrench_pose=global_transform.affine_inverse()*Transform3D(basis_tool,target-basis_tool*Wrench.GRIP)
	return target


func build(idx: int):
	slot = idx
	model = MODEL.instantiate()
	add_child(model)
	skeleton = model.get_node("RailWorker/Skeleton3D")
	animation = model.get_node("AnimationPlayer")
	animation.active = false
	skeleton.reset_bone_poses()
	pose.resize(skeleton.get_bone_count())
	for child in skeleton.get_children():
		if not child is MeshInstance3D:
			continue
		var sleeve: bool = child.name.begins_with("Sleeve") or child.name.begins_with("Glove")
		(arms if sleeve else upper_body).append(child)
		if slot % COLORS.size() != 0:
			tint(child)
	for key in animation.get_animation_list():
		var clip := animation.get_animation(key)
		var tracks := PackedInt32Array()
		leg_tracks[key] = []
		for i in clip.get_track_count():
			var path := clip.track_get_path(i)
			var bone := skeleton.find_bone(path.get_subname(0)) if path.get_subname_count() else -1
			tracks.append(bone)
			if bone < 0 or clip.track_get_type(i) != Animation.TYPE_ROTATION_3D:
				continue
			var prefix := String(skeleton.get_bone_name(bone)).get_slice("_", 0)
			if prefix in ["Thigh", "Shin", "Foot", "Toes"]:
				leg_tracks[key].append(i)
			if key == "Grip" and prefix.left(-1) in ["Thumb", "Index", "Middle", "Ring", "Little"]:
				var hand := int(String(skeleton.get_bone_name(bone)).ends_with("_R"))
				finger_tracks[hand].append(i)
		clips[key] = tracks
	socket("Back", "Chest", Vector3(0, 1.24, 0.185))
	socket("ChestRig", "Chest", Vector3(0, 1.228, -0.178))
	socket("HipFrame", "Hips", Vector3(0, 0.94, 0.169))
	for i in 2:
		var s := float(i * 2 - 1)
		var suffix: String = "_" + SIDES[i]
		socket("Grip" + suffix, "Hand" + suffix, Vector3(0.315 * s, 0.746, -0.063))
		socket("Belt" + suffix, "Hips", Vector3(0.207 * s, 0.95, 0))
		socket("Knee" + suffix, "Shin" + suffix, Vector3(0.129 * s, 0.474, -0.127))
		socket("Sole" + suffix, "Foot" + suffix, Vector3(0.147 * s, 0.012, -0.042))
	sample("Idle", 0.0)


func tint(part: MeshInstance3D):
	for i in part.mesh.get_surface_count():
		var source := part.mesh.surface_get_material(i)
		if not source or source.resource_name not in ["Jacket", "Yoke", "Cuff", "Cap"]:
			continue
		var material := source.duplicate() as StandardMaterial3D
		var colour := Color(COLORS[slot % COLORS.size()])
		match source.resource_name:
			"Yoke": colour = colour.darkened(0.18)
			"Cuff": colour = colour.lightened(0.09)
			"Cap": colour = colour.darkened(0.31)
		material.albedo_color = colour
		part.set_surface_override_material(i, material)


func socket(key: String, bone: String, origin: Vector3):
	var anchor := BoneAttachment3D.new()
	anchor.name = "Mount" + key
	skeleton.add_child(anchor)
	anchor.bone_name = bone
	var point := Marker3D.new()
	point.name = key
	anchor.add_child(point)
	var bind := skeleton.get_bone_global_rest(skeleton.find_bone(bone))
	point.transform = bind.affine_inverse() * Transform3D(Basis.IDENTITY, origin)
	sockets[key] = point


# Sample by server progress or distance travelled. Keep the underlying pose separate
# from IK so a wrist correction can never feed back into the next animation frame.
func sample(key: String, phase: float, dt := 0.0):
	var clip := animation.get_animation(key)
	var t := clampf(phase, 0, 1) * clip.length
	var indices: PackedInt32Array = clips[key]
	var alpha := 1.0 if dt <= 0 or active == "" else 1.0 - exp(-dt * 22)
	active = key
	for i in indices.size():
		var bone := indices[i]
		if bone < 0:
			continue
		match clip.track_get_type(i):
			Animation.TYPE_ROTATION_3D:
				var target := clip.rotation_track_interpolate(i, t).normalized()
				if alpha < 1:
					var v := pose[bone]
					target = Quaternion(v.x, v.y, v.z, v.w).slerp(target, alpha).normalized()
				pose[bone] = Vector4(target.x, target.y, target.z, target.w)
				skeleton.set_bone_pose_rotation(bone, target)
			Animation.TYPE_POSITION_3D:
				hips = hips.lerp(clip.position_track_interpolate(i, t), alpha)
				skeleton.set_bone_pose_position(bone, hips)


func orient(bone: int, desired: Basis, weight: float):
	var parent := skeleton.get_bone_global_pose(skeleton.get_bone_parent(bone)).basis
	var local := (parent.inverse() * desired).orthonormalized().get_rotation_quaternion()
	var initial := skeleton.get_bone_pose_rotation(bone)
	skeleton.set_bone_pose_rotation(bone, initial.slerp(local, weight).normalized())


func layer(key: String, phase: float, tracks: Array, amount: float):
	var clip := animation.get_animation(key)
	for index in tracks:
		var bone: int = clips[key][index]
		var base := skeleton.get_bone_pose_rotation(bone)
		var value := clip.rotation_track_interpolate(index, phase * clip.length).normalized()
		skeleton.set_bone_pose_rotation(bone, base.slerp(value, amount).normalized())


func adjust_feet(motion: Vector3, dt: float):
	# Blend only leg tracks during a short step towards or away from a control.
	var distance := motion.length()
	if distance > dt * 0.14:
		foot_phase = fposmod(foot_phase + distance / 1.23, 1)
		foot_clip = "Walk" if motion.z <= 0 else "Backstep"
		if absf(motion.x) > absf(motion.z):
			foot_clip = "RightStep" if motion.x > 0 else "LeftStep"
	foot_mix = move_toward(foot_mix, clampf(distance / maxf(0.001, dt * 1.55), 0, 1), dt * 10)
	if foot_mix > 0:
		layer(foot_clip, foot_phase, leg_tracks[foot_clip], foot_mix)


func point_bone(bone: int, child: int, direction: Vector3, weight: float):
	var actual := skeleton.get_bone_global_pose(bone)
	var from := skeleton.get_bone_global_pose(child).origin - actual.origin
	var turn := Quaternion(from.normalized(), direction.normalized())
	orient(bone, Basis(turn) * actual.basis, weight)


func lean(i: int, goal: Vector3, weight: float):
	var shoulder := skeleton.find_bone("UpperArm_" + SIDES[i])
	var target := skeleton.to_local(goal)
	var spine := skeleton.find_bone("Spine")
	var pivot := skeleton.get_bone_global_pose(spine).origin
	var current := skeleton.get_bone_global_pose(shoulder).origin
	if current.distance_to(target) < 0.58:
		return
	# Swing from the lower back towards the handle while the feet stay planted.
	var axis := (current - pivot).cross(target - pivot)
	if axis.length_squared() < 0.00001:
		return
	axis = axis.normalized()
	var limit := minf(0.93, (current - pivot).angle_to(target - pivot))
	var low := 0.0
	for pass_id in 8:
		var mid := (low + limit) * 0.5
		var trial := pivot + (current - pivot).rotated(axis, mid)
		if trial.distance_to(target) > 0.58:
			low = mid
		else:
			limit = mid
	var pose_basis := skeleton.get_bone_global_pose(spine).basis
	orient(spine, Basis(axis, limit) * pose_basis, weight)
	var neck := skeleton.find_bone("Neck")
	orient(neck, Basis(axis, -limit * 0.48) * skeleton.get_bone_global_pose(neck).basis, weight)


func grasp(i: int, goal: Vector3, weight: float):
	var suffix: String = "_" + SIDES[i]
	var sign_x := float(i * 2 - 1)
	var a := skeleton.find_bone("UpperArm" + suffix)
	var b := skeleton.find_bone("Forearm" + suffix)
	var c := skeleton.find_bone("Hand" + suffix)
	var shoulder := skeleton.get_bone_global_pose(a).origin
	var hand := skeleton.to_local(goal)
	var length_a := skeleton.get_bone_rest(b).origin.length()
	var length_b := skeleton.get_bone_rest(c).origin.length()
	var fwd := (hand - shoulder).normalized()
	if fwd.length_squared() < 0.01:
		return
	var palm_up := Vector3.UP.slide(fwd)
	if palm_up.length_squared() < 0.001:
		palm_up = Vector3.BACK.slide(fwd)
	palm_up = palm_up.normalized()
	var bx := palm_up * sign_x
	var by := -fwd
	var bind := skeleton.get_bone_global_rest(c).basis
	var hand_basis := Basis(bx, by, bx.cross(by)) * bind
	var wrist: Vector3 = hand - hand_basis * sockets["Grip" + suffix].position
	var line := (wrist - shoulder).normalized()
	var d := clampf(wrist.distance_to(shoulder), absf(length_a - length_b) + 0.001, length_a + length_b - 0.001)
	var elbow_axis := Vector3(0.55 * sign_x, -1.0, 0.36).slide(line).normalized()
	var x := (length_a * length_a - length_b * length_b + d * d) / (2 * d)
	var elbow := line * x + elbow_axis * sqrt(maxf(0, length_a * length_a - x * x))
	point_bone(a, b, elbow, weight)
	point_bone(b, c, line * d - elbow, weight)
	orient(c, hand_basis, weight)


func hold_order(note: Array, time: float, first: bool):
	# The slip is a snapshot, including its original station and dispatch time.
	if paper == null or paper_note != note:
		if paper != null:
			paper.free()
		paper_note = note.duplicate()
		paper = Teleprinter.new()
		model.add_child(paper)
		paper.name = "OrderSlip"
		paper.held_paper(paper_note)
		# Stationery mark on the reverse, facing crewmates across the desk.
		var ink := "b99b73"
		paper.ring(paper, Vector3(0, 0, -.0035), .048, .0014, ink)
		paper.lettering(paper, Vector3(0, 0, -.004), "04", .042, ink, Vector3(0, PI, 0))
		for side in [-1, 1]:
			paper.box(paper, Vector3(.134 * side, 0, -.0035), Vector3(.134, .003, .001), ink)
	var breath := sin(time * 2.3 + slot)
	paper.position = Vector3(.008 * breath, 1.305 + .007 * breath - .18 * (1.0 - read_amount), -.419)
	paper.rotation = Vector3(-.59 + .018 * breath, .065, -.043 + .014 * breath)
	paper.visible = not first and read_amount > .85


func animate(id, p, cab, g, first: bool, dt: float):
	if not seated:
		position = p.pos
		rotation.y = p.yaw
		stride = p.walk
		seated = true
	var k: String = p.use
	var carrying: bool = g.bucket.owner == id
	var reading: bool = p.get("reading", false) and p.get("note", []).size() == 4
	read_amount = move_toward(read_amount, 1.0 if reading else 0.0, dt * 7.5)
	if reading:
		hold_order(p.note, g.time, first)
	elif paper != null:
		paper.visible = false
	var putting: bool = not reading and not carrying and g.bucket.owner == 0 and g.bucket.placed_by == id and g.time - g.bucket.placed_at < 0.83 and k == ""
	var lifting: bool = carrying and g.time - g.bucket.picked_at < 0.83 and k == ""
	var handling := k in ["fire", "hopper"]
	var working := k != "" and not handling
	wrench_index=-1
	if not (carrying or reading or putting or p.has("climb")) and k in ["","joint","repair"]:
		wrench_index=p.get("loose",-1)
		if p.get("equipped",-1)>=0: wrench_index=p.slots[p.equipped]
	var key := "Idle"
	var phase: float = fposmod((g.time + slot * 0.41) / 3.0, 1)
	var follow := 1 - exp(-dt * 24)
	position = position.lerp(p.pos, follow)
	rotation.y = lerp_angle(rotation.y, p.yaw, follow)
	if absf(p.walk - last_stride) > 0.0001:
		walking = 0.11
	last_stride = p.walk
	stride = lerpf(stride, p.walk, follow)
	walking -= dt
	if walking > 0:
		phase = fposmod(stride / TAU, 1.0)
		key = "Walk" if p.move.y <= 0 else "Backstep"
		if absf(p.move.x) > absf(p.move.y):
			key = "RightStep" if p.move.x > 0 else "LeftStep"
	if carrying:
		key = "CarryWalk" if walking > 0 else "Carry"
	if lifting or putting:
		key = "Lift" if lifting else "SetDown"
		phase = (g.time - (g.bucket.picked_at if lifting else g.bucket.placed_at)) / 0.83
	if handling:
		key = "Stoke" if k == "fire" else "Fill"
		phase = p.progress
	var aim := Vector3.ZERO
	if working:
		aim = cab.aim(k)
	hand_side = 1 if wrench_index>=0 else p.arm
	if wrench_index>=0:
		aim=spanner_grip(p,first,aim,g.time)
	var action_age: float = g.time - p.started_at + dt
	if working:
		key = "ReachRight" if hand_side else "ReachLeft"
		phase = minf(action_age / 0.43, 1.0)
		if k == "whistle":
			key = "Pull"
		elif k in ["injector","divider","generator","pump","compressor"]:
			key = "Wheel"
			phase = fposmod(g.loco.s[k] * 0.02, 1)
	sample(key, phase, dt)
	var head := skeleton.find_bone("Head")
	var pitch := lerpf(clampf(p.pitch * 0.48, -0.42, 0.32), -.48, read_amount)
	var look := Quaternion(Vector3.RIGHT, pitch)
	skeleton.set_bone_pose_rotation(head, skeleton.get_bone_pose_rotation(head) * look)
	var step := Vector3.ZERO
	if working or handling or lifting or putting:
		var goal: Vector3 = aim if working else cab.bucket.global_position
		if k=="fire" and p.get("scoop",false): goal=cab.instruments.shovel.to_global(Vector3.BACK*.7)
		var offset := to_local(goal)
		if working:
			offset.x -= (hand_side * 2 - 1) * 0.21
		offset.y = 0
		var radius := 0.45 if working else 0.39
		step = offset.normalized() * maxf(0, offset.length() - radius)
		var safe: Vector3 = g.constrain(position, to_global(step))
		step = to_local(safe)
	var previous := approach
	approach = approach.move_toward(step, dt * (3.85 if working else 2.65))
	var shift: Vector3 = approach - previous
	if working or handling or (carrying and (p.move.y > 0 or absf(p.move.x) > absf(p.move.y))):
		shift += Vector3(p.move.x, 0, p.move.y) * dt * (2.15 if carrying else 3.1)
	adjust_feet(shift, dt)
	model.position = approach
	if working:
		lean(hand_side, aim, smoothstep(0, 0.18, action_age))
	for i in 2:
		var engaged := false
		if reading:
			hand_goals[i] = paper.to_global(Vector3((i * 2 - 1) * .224, -.056, 0))
			engaged = true
		elif (working or wrench_index>=0) and i == hand_side:
			hand_goals[i] = aim
			engaged = true
		elif carrying or putting:
			if k=="fire" and p.get("scoop",false):
				hand_goals[i] = cab.instruments.shovel.to_global(Vector3.BACK*(.49 if i==0 else .934))
			else:
				hand_goals[i] = bucket_target(cab.bucket, i, p.progress if k == "fire" else 0.0)
			engaged = (not putting or phase < 0.65) and (not lifting or phase > 0.13)
		weights[i] = move_toward(weights[i], 1 if engaged else 0, dt * 7.5)
		if weights[i] > 0:
			grasp(i, hand_goals[i], weights[i])
			if reading:
				layer("Grip", .65, finger_tracks[i], weights[i])
			elif (wrench_index>=0 and i==1) or (carrying and working and i != hand_side):
				layer("Grip", 1.0, finger_tracks[i], weights[i])
	if wrench_index>=0 and not first and not working:
		# Follow the real palm while the worker steps into reach.
		var palm:Vector3=sockets.Grip_R.global_position
		wrench_pose.origin=to_local(palm)-wrench_pose.basis*Wrench.GRIP
	for piece in upper_body:
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if first else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for piece in arms:
		var used: bool = (working or wrench_index>=0) and piece.name.ends_with("_" + SIDES[hand_side])
		var hidden := first and not (used or carrying or putting)
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if hidden else GeometryInstance3D.SHADOW_CASTING_SETTING_ON


func bucket_target(bucket: Node3D, i: int, pour_phase: float) -> Vector3:
	var grip := Vector3((i * 2 - 1) * 0.075, 0.431, 0)
	var side := Vector3((i * 2 - 1) * 0.192, 0.012, 0)
	return bucket.to_global(grip.lerp(side, minf(1, sin(PI * pour_phase) * 3)))
