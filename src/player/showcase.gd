extends Control
const Folio=preload("res://src/folio.gd")
## A local inspection copy, with its own camera and world. Never touches Crew state.
const Studio = preload("res://src/player/studio.gd")
const Cab = preload("res://src/cab.gd")
const NAMES = {
	"Idle": "В покое", "Walk": "Шаг вперёд", "Backstep": "Шаг назад",
	"LeftStep": "Шаг влево", "RightStep": "Шаг вправо",
	"ReachLeft": "Рычаг левой рукой", "ReachRight": "Рычаг правой рукой",
	"Wheel": "Вращение маховика", "Pull": "Шнур свистка", "Grip": "Сжатие кистей",
	"Crouch": "Приседание", "Lift": "Подъём ведра", "Carry": "Удержание груза",
	"CarryWalk": "Ходьба с грузом", "Fill": "Набор угля", "Stoke": "Загрузка в топку",
	"SetDown": "Постановка ведра"
}
const ONCE = ["Lift", "SetDown", "Grip", "ReachLeft", "ReachRight", "Pull"]
const GOLD = Color("dec29d")
const CREAM = Color("f6efdb")
const MUTED = Color("d0c1ad")
const NAVY = Color("392f29")
const WIDTH = 331
const TOP = 151
const ROW = 36
var sub: SubViewport
var studio
var actor
var props
var lever: Node3D
var eyelet: Node3D
var cursor := 0
var paused := false
var bones := false
var elapsed := 0.0
var phase := 0.0
var dragging := false
var manual_angle := false
var scrubbing := false
var base_y := 0.93
var world_view: TextureRect


func build(slot: int):
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	sub = SubViewport.new()
	sub.own_world_3d = true
	sub.msaa_3d = Viewport.MSAA_4X
	add_child(sub)
	studio = Studio.new()
	sub.add_child(studio)
	studio.build()
	studio.camera.size = 2.33
	actor = studio.actor(0, PI + 0.41, slot)
	build_props()
	# Behind this control's annotations, above the main viewport.
	world_view = TextureRect.new()
	world_view.texture = sub.get_texture()
	world_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	world_view.show_behind_parent = true
	world_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(world_view)
	resized.connect(layout)
	layout()


func build_props():
	props = Cab.new()
	actor.add_child(props)
	props.make_bucket()
	props.make_wheel(Vector3(0.255, 1.26, -0.61))
	lever = props.group(props, Vector3.ZERO)
	props.cyl(lever, Vector3.UP * 0.255, 0.03, 0.51, Cab.BRASS)
	props.cyl(lever, Vector3.UP * 0.51, 0.054, 0.245, Cab.RED, Cab.XAX)
	props.cyl(lever, Vector3.ZERO, 0.083, 0.18, Cab.IRON, Cab.XAX)
	for s in [-1, 1]:
		props.cyl(lever, Vector3(s * 0.11, 0.51, 0), 0.056, 0.022, Cab.BRASS, Cab.XAX)
	eyelet = props.group(props, Vector3.ZERO)
	props.ring(eyelet, Vector3.ZERO, 0.087, 0.02, Cab.BRASS)
	props.cyl(eyelet, Vector3.UP * 1.08, 0.014, 2, Cab.IVORY)


func layout():
	world_view.position = Vector2(WIDTH, 0)
	world_view.size = Vector2(size.x - WIDTH, size.y - 78)
	sub.size = Vector2i(world_view.size)


func select(index: int):
	cursor = posmod(index, NAMES.size())
	if not manual_angle:
		var clip: String = NAMES.keys()[cursor]
		actor.rotation.y = PI + (0.41 if cursor < 5 or clip == "Grip" else 1.0)
		if clip == "ReachLeft":
			actor.rotation.y = PI - 1.0
	elapsed = 0.0
	paused = false
	scrubbing = false


func scrub(x: float):
	paused = true
	phase = clampf((x - WIDTH - 32) / (size.x - WIDTH - 64), 0, 1)
	var clip: String = NAMES.keys()[cursor]
	elapsed = phase * actor.animation.get_animation(clip).length


func control(e):
	if e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_LEFT, KEY_UP: select(cursor - 1)
			KEY_RIGHT, KEY_DOWN: select(cursor + 1)
			KEY_SPACE: paused = not paused
			KEY_B: bones = not bones
			KEY_HOME:
				manual_angle = false
				studio.camera.size = 2.33
				studio.camera.position.y = base_y
				actor.rotation.y = PI
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_LEFT:
			dragging = false
			scrubbing = false
			if e.pressed:
				if e.position.x < WIDTH:
					var item := floori((e.position.y - TOP) / ROW)
					if item >= 0 and item < NAMES.size():
						select(item)
				elif absf(e.position.y - (size.y - 94)) < 14:
					scrubbing = true
					scrub(e.position.x)
				else:
					dragging = true
		elif e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			var step := 1 if e.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1
			if e.position.x < WIDTH:
				select(cursor + step)
			else:
				var previous: float = studio.camera.size
				studio.camera.size = clampf(previous * pow(1.13, step), 0.44, 2.65)
				var dy: float = (0.5 - e.position.y / world_view.size.y) * (previous - studio.camera.size)
				studio.camera.position.y = clampf(studio.camera.position.y + dy, 0.1, 1.8)
	if e is InputEventMouseMotion:
		if dragging:
			manual_angle = true
			actor.rotation.y += e.relative.x * 0.012
			studio.camera.position.y = clampf(studio.camera.position.y + e.relative.y * studio.camera.size / world_view.size.y, 0.1, 1.8)
		if scrubbing:
			scrub(e.position.x)


func _process(dt):
	if not actor:
		return
	var clip: String = NAMES.keys()[cursor]
	var seconds: float = actor.animation.get_animation(clip).length
	if not paused:
		elapsed += dt
		phase = pingpong(elapsed / seconds, 1.0) if clip in ONCE else fposmod(elapsed / seconds, 1.0)
	actor.sample(clip, phase)
	rehearse(clip)
	queue_redraw()


func rehearse(clip: String):
	var wheel: Node3D = props.pivots.injector
	var bucket: Node3D = props.bucket
	wheel.visible = clip == "Wheel"
	lever.visible = clip in ["ReachLeft", "ReachRight"]
	eyelet.visible = clip == "Pull"
	bucket.visible = clip in ["Carry","CarryWalk","Lift","SetDown","Fill","Stoke"]
	var amount := smoothstep(0.08, 0.52, phase)
	if lever.visible:
		var side := int(clip == "ReachRight")
		lever.position = Vector3((side * 2 - 1) * 0.29, 0.79, -0.465)
		lever.rotation.x = lerpf(0.24, -0.23, smoothstep(0.52, 1, phase))
		actor.grasp(side, lever.to_global(Vector3.UP * 0.51), amount)
	elif wheel.visible:
		wheel.rotation.z = -phase * TAU
		actor.grasp(1, props.aim("injector"), 1.0)
	elif eyelet.visible:
		eyelet.position = Vector3(0.32, 1.94 - 0.16 * smoothstep(0.52, 1, phase), -0.295)
		var handle := eyelet.to_global(Vector3.DOWN * 0.087)
		actor.lean(1, handle, amount)
		actor.grasp(1, handle, amount)
	elif bucket.visible:
		var t := 1.0 - phase if clip == "SetDown" else phase
		var pickup := clip in ["Lift", "SetDown"]
		var high := smoothstep(0.42, 0.97, t) if pickup else 1.0
		var raised := Vector3(0, 0.622, -0.41)
		var pour := phase if clip == "Stoke" else 0.0
		bucket.rotation.x = -1.92 * minf(1, sin(PI * pour) * 1.47)
		props.contents.visible = clip != "Fill" or t > 0.5
		if clip == "Stoke":
			raised = raised.lerp(Vector3(0, 1.002, -0.62), minf(1, sin(PI * t) * 2.7))
			props.contents.visible = t < 0.6
		if clip == "Fill":
			raised = raised.lerp(Vector3(0, 1.12, -0.51), minf(1, sin(PI * t) * 2.7))
		bucket.position = Vector3(0, 0.213, -0.51).lerp(raised, high)
		for i in 2:
			actor.grasp(i, actor.bucket_target(bucket, i, pour), smoothstep(0.08, 0.42, t) if pickup else 1.0)


func label_at(x, y, value, px, colour):
	draw_string(Folio.font(), Vector2(x, y), value, HORIZONTAL_ALIGNMENT_LEFT, -1, px, colour)


func _draw():
	if not actor:
		return
	draw_rect(Rect2(0, 0, WIDTH, size.y), NAVY)
	draw_rect(Rect2(0, 0, WIDTH, 5), GOLD)
	draw_rect(Rect2(WIDTH, size.y - 78, size.x - WIDTH, 78), Folio.WOOD)
	label_at(27, 44, "С Е В Е Р Н Ы Й   Х О Д", 17, GOLD)
	Folio.leaf(self,Vector2(213,95),.83,GOLD)
	label_at(26, 91, "Экипаж", 36, CREAM)
	label_at(28, 124, "ДВИЖЕНИЯ     /     %02d" % NAMES.size(), 15, MUTED)
	for i in NAMES.size():
		var y := TOP + ROW * i
		if i == cursor:
			draw_rect(Rect2(0, y, WIDTH, ROW), Color("63513f"))
			draw_rect(Rect2(0, y, 4, ROW), GOLD)
		label_at(27, y + 24, "%02d" % (i + 1), 15, GOLD if i == cursor else MUTED)
		label_at(67, y + 25, NAMES.values()[i], 18, GOLD if i == cursor else CREAM)
	label_at(27, size.y - 71, "B    Скелет   ·   %d костей" % actor.skeleton.get_bone_count(), 18, GOLD if bones else MUTED)
	label_at(27, size.y - 34, "F3   /   Esc    В кабину", 18, CREAM)
	label_at(WIDTH + 32, 45, "04    /    ПАРОВОЗНАЯ БРИГАДА", 16, Color("594d44"))
	label_at(WIDTH + 32, 79, NAMES.values()[cursor], 25, NAVY)
	label_at(size.x - 212, 45, "Поездка продолжается", 15, Color("594d44"))
	var bar := Rect2(WIDTH + 32, size.y - 96, size.x - WIDTH - 64, 4)
	draw_rect(bar, Color("ab9b8e"))
	bar.size.x *= phase
	draw_rect(bar, NAVY)
	draw_circle(Vector2(bar.end.x, bar.position.y + 2), 6, NAVY, true, -1, true)
	label_at(WIDTH + 30, size.y - 45, "ЛКМ    Вращать и перемещать       Колесо    Масштаб       Home    Сбросить вид", 17, CREAM)
	label_at(WIDTH + 30, size.y - 18, "↑ ↓    Выбор движения       Пробел    " + ("Продолжить" if paused else "Пауза") + "       Шкала    Выбор кадра", 16, MUTED)
	if bones:
		draw_rig()


func draw_rig():
	var sk: Skeleton3D = actor.skeleton
	var points: Array[Vector2] = []
	for i in sk.get_bone_count():
		var global_point := sk.to_global(sk.get_bone_global_pose(i).origin)
		var point: Vector2 = studio.camera.unproject_position(global_point) + world_view.position
		points.append(point)
		var parent := sk.get_bone_parent(i)
		if parent <= 0 or not world_view.get_rect().has_point(point):
			continue
		var previous := points[parent]
		if not world_view.get_rect().has_point(previous):
			continue
		var fine := point.distance_to(previous) < 30
		draw_line(previous, point, NAVY, 3 if fine else 5, true)
		draw_line(previous, point, GOLD, 1 if fine else 2, true)
		draw_circle(point, 2.3 if fine else 4.2, NAVY, true, -1, true)
		draw_circle(point, 1.4 if fine else 2.8, CREAM, true, -1, true)
