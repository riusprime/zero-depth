extends Control
## A single exhibit for the focused entry. Avatars use their real posed geometry without
## a live world, AI, bodies or attack effects. The grid uses stills captured from these same models.

const STAGE := Vector2(612, 314)
const INK := Color("#090e1b")
const PALE := Color("#9fc7f1")
const AssetJob := preload("../asset_job.gd")

var locked := false
var subject: Node3D
var viewport: SubViewport
var _turntable: Node3D
var _camera: Camera3D
var _picture: TextureRect
var _entry := {}
var _accent := PALE
var _scenery: Array[Texture2D] = []
var _bounds := AABB()
var _request := -1
var _portrait: Texture2D
var _work := AssetJob.new()
var _building := -1
var _standby: Node3D


func _init() -> void:
	name = "Exhibit"
	custom_minimum_size = STAGE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	set_process(false)
	hide()


func clear() -> void:
	_request = -1
	_portrait = null
	set_process(_work.active())
	if subject != null:
		_turntable.remove_child(subject)
		subject.free()
		subject = null
	if viewport != null:
		_picture.hide()
		viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_scenery.clear()
	_entry = {}
	hide()


func _exit_tree() -> void:
	_work.finish()
	if _standby != null:
		_standby.free()
		_standby = null


func show_entry(entry: Dictionary, dark: bool) -> void:
	if entry == _entry and dark == locked:
		return
	clear()
	_entry = entry
	locked = dark
	_accent = PALE if locked else CodexIcon.color_of(entry)
	if not locked:
		if entry.page == &"biomes":
			_accent = Color(entry.palette[0]).lerp(PALE, 0.62)
			_scenery.append(CodexIcon.art(entry))
		elif entry.page == &"bosses" and DisplayServer.get_name() != "headless":
			# The tile already owns this portrait. Show it as soon as the cursor
			# moves, even if a different encounter's files are still loading.
			_portrait = CodexIcon.art(entry)
			_request = int(entry.kind)
			if viewport == null:
				_build_stage()
			set_process(true)
		else:
			_show_model(int(entry.kind), entry.page == &"bosses")
	show()
	queue_redraw()


func _build_stage() -> void:
	viewport = SubViewport.new()
	viewport.size = Vector2i(STAGE * 1.5)
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.msaa_3d = Viewport.MSAA_4X
	add_child(viewport)
	_picture = TextureRect.new()
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.set_anchors_preset(Control.PRESET_FULL_RECT)
	_picture.texture = viewport.get_texture()
	add_child(_picture)
	_picture.hide()
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#d0d5f3")
	env.ambient_light_energy = 0.53
	var world := WorldEnvironment.new()
	world.environment = env
	viewport.add_child(world)
	for source: Array in [
		[Vector3(3, 4, -2), Color("#fff1e0"), 0.8],
		[Vector3(2, 1, 3), Color("#a5c4ff"), 0.37],
		[Vector3(-3, 2, 1), Color("#dce4ff"), 0.8],
	]:
		var light := DirectionalLight3D.new()
		light.light_color = source[1]
		light.light_energy = source[2]
		light.transform = Transform3D(Basis(), source[0]).looking_at(Vector3.ZERO, Vector3.UP)
		viewport.add_child(light)
	_camera = Camera3D.new()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.transform = Transform3D(Basis(), Vector3(15, 4.5, 0)).looking_at(Vector3.ZERO)
	viewport.add_child(_camera)
	_turntable = Node3D.new()
	_turntable.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	viewport.add_child(_turntable)


## Prepare just one detached boss at a time. No viewport, stage or UI access
## on the model thread. Headless tools use this same builder on their owner.
static func _build_boss(group: Node3D, kind: int) -> void:
	var avatar := BossAvatars.of_kind(kind)
	avatar.setup()
	group.add_child(avatar)
	if kind == WorldReader.KIND_TWIN_WARDEN:
		var twin := BossAvatars.of_kind(WorldReader.KIND_TWIN_WARDEN_VIOLET)
		twin.setup()
		twin.position.z = 1.6
		avatar.position.z = -1.6
		group.add_child(twin)


func _poll_boss() -> void:
	if _work.active():
		if _work.pending():
			return
		_work.finish()
		if _building == _request:
			_portrait = null
			_present(_standby, _building)
			_request = -1
			queue_redraw()
		else:
			_standby.free()
		_standby = null
	# Any entries skipped during a fast scroll never enter the queue.
	if _request >= 0:
		_building = _request
		_standby = Node3D.new()
		_work.start(_build_boss.bind(_standby, _building), "codex_boss")
	elif subject == null:
		set_process(false)


func _show_model(kind: int, boss: bool) -> void:
	if viewport == null:
		_build_stage()
	var group := Node3D.new()
	if boss:
		_build_boss(group, kind)
	elif RuinsRocksAvatar.draws(kind):
		var rock := RuinsRocksAvatar.new()
		rock.setup(kind)
		group.add_child(rock)
	else:
		var tint := VariantLooks.cast(kind, Color.TRANSPARENT)
		group.add_child(VatBake.reference_of(kind, tint, ActorViews.role_glow_energy))
	_present(group, kind)


func _present(group: Node3D, kind: int) -> void:
	_turntable.rotation.y = -0.46
	subject = group
	subject.process_mode = Node.PROCESS_MODE_DISABLED
	_turntable.add_child(subject)
	# Freeze the first fully risen pose, including variants that share an avatar.
	# Measuring the setup pose would frame the folded limbs and buried body.
	for actor in subject.get_children():
		if actor is AvatarBase and actor.has_method(&"apply_state"):
			actor.apply_state({"tick": 0, "pos": Vector2.ZERO, "state": WorldReader.STATE_MOVE})
		elif actor is NemesisAvatar:
			# The Fallen copies the player's weapon in combat. Without a run the
			# default blade projects through the cloak and moves the rotation axis.
			actor.weapon.hide()
	_bounds = AABB()
	_measure(subject, Transform3D.IDENTITY)
	subject.position = -_bounds.get_center()
	if kind == WorldReader.KIND_HIVE_LENS:
		# This imported rig has its bind pose above its actual floating eye.
		subject.position.y = -HiveLensAvatar.MODEL_EYE.y * BossModels.SIZE_SCALE
	# The horizontal diagonal stays inside the frame through an entire revolution.
	var span := Vector2(_bounds.size.x, _bounds.size.z).length()
	var height := _bounds.size.y + span * 0.29
	_camera.size = maxf(0.001, maxf(height, span * STAGE.y / STAGE.x) * 1.14)
	_picture.show()
	viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	set_process(true)


func _measure(node: Node3D, parent: Transform3D) -> void:
	if not node.visible:
		return
	var pose := parent * node.transform
	if node.has_meta(SoloVat.LIVE) or node is GPUParticles3D or node is CPUParticles3D:
		node.hide()
		return
	if node is MeshInstance3D and node.mesh != null:
		var box: AABB = pose * node.get_aabb()
		if box.size.y < 0.008 and box.end.y < 0.07 and box.size.x > 0.1:
			node.hide()
			return
		_bounds = _bounds.merge(box) if _bounds.has_volume() else box
	for child in node.get_children():
		if child is Node3D:
			_measure(child, pose)


func _process(delta: float) -> void:
	if _request >= 0 or _work.active():
		_poll_boss()
	if subject != null and is_visible_in_tree() and not HudStyle.reduced_motion:
		_turntable.rotate_y(minf(delta, 0.05) * 0.36)


func _draw() -> void:
	if _entry.is_empty():
		return
	var rect := Rect2(Vector2.ZERO, size)
	var c := rect.get_center()
	draw_rect(rect, INK)
	for i in range(24, 0, -1):
		draw_circle(c, 9.0 * i, Color(_accent, 0.019 if locked else 0.008))
	if not _scenery.is_empty():
		draw_texture_rect(_scenery[0], rect, false)
	elif not locked:
		_astrolabe(c)
		if _portrait != null:
			draw_texture_rect(
				_portrait, Rect2(c - _portrait.get_size() * 0.5, _portrait.get_size()), false
			)
	draw_rect(rect.grow(-1), Color(_accent, 0.42), false, 1.0, true)
	for corner: Vector2 in [rect.position, Vector2(size.x, 0), Vector2(0, size.y), size]:
		var dx := Vector2.RIGHT * signf(c.x - corner.x)
		var dy := Vector2.DOWN * signf(c.y - corner.y)
		draw_line(corner, corner + dx * 30, _accent, 3.0, true)
		draw_line(corner, corner + dy * 30, _accent, 3.0, true)
		draw_line(corner + dx * 14, corner + dy * 14, _accent, 1.0, true)


func _astrolabe(c: Vector2) -> void:
	var r := c.y * 0.89
	draw_arc(c, r, 0, TAU, 144, Color(_accent, 0.24), 1.0, true)
	draw_arc(c, r - 11, 0, TAU, 144, Color(_accent, 0.14), 1.0, true)
	for i in 48:
		var ray := Vector2.from_angle(TAU * i / 48)
		var major := i % 4 == 0
		draw_line(c + ray * r, c + ray * (r - (11 if major else 4)), Color(_accent, 0.38), 1, true)
	for side: int in [-1, 1]:
		var dx := Vector2.RIGHT * side
		draw_line(c + dx * (r + 22), c + dx * (c.x - 26), Color(_accent, 0.28), 1, true)
		var p := c + dx * (r + 27)
		var v := Vector2.UP * 5
		draw_colored_polygon(PackedVector2Array([p + dx * 9, p + v, p - dx * 9, p - v]), _accent)
