extends RobePreview
## The portal uses the wardrobe stage's lights and camera with the live player rigs.
## The rig's feet stay on the same ellipse as the camera moves closer on focus.

const Portrait := preload("res://src/presentation/world_view/heroes/portrait.gd")
const STAGE_SIZE := Vector2(394, 401)

var selected := false
var tone := Color.WHITE
var _index := 0
var _prop: Portrait
var _light := 0.0
var _camera: Camera3D
var _time := 0.0
var _stars := PackedVector2Array()


func install(actor: PlayerAvatar) -> void:
	avatar = actor
	avatar.name = "Hero"
	_pivot.add_child(avatar)


func present(which: int, outfit: Dictionary, locked: bool, accent: Color) -> void:
	selected = false
	_stars.clear()
	_light = 0.0
	_time = 0.0
	_index = which
	tone = accent
	_camera = viewport.get_node("Camera")
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.keep_aspect = Camera3D.KEEP_HEIGHT
	_camera.size = 2.0
	_camera.transform = Transform3D(Basis(), Vector3(4.5, 1.52, 0)).looking_at(
		Vector3(0, 0.82, 0), Vector3.UP
	)
	_black.cull_mode = BaseMaterial3D.CULL_DISABLED
	_rig = Heroes.LINEUP[which]
	show_robe(outfit if which == 1 else {}, locked, Slot.LOCKED if locked else Slot.OPEN)
	# Locked models are drawn in ink against a moonlit haze, without their lights.
	var glow: Gradient = _halo.gradient
	glow.set_color(0, Color("#b5c6e8") if locked else tone)
	if glow.get_point_count() == 2:
		glow.add_point(0.55, Color(glow.get_color(0), 0.33))
	else:
		glow.set_color(1, Color(glow.get_color(0), 0.33))
	for j in 35:
		_stars.append(
			Vector2(fmod((j + which * 41) * 0.618, 1.0), fmod(j * j * 0.237 + which * 0.3, 1.0))
		)
	_pose_figure(0.0)
	# Delay each portrait's first draw to its own entrance animation.
	hide()


func show_robe(p_look: Dictionary, dark: bool, p_slot: Slot) -> void:
	# A light billboard becomes a solid rectangle when blackened. Drop the whole
	# display pose, including its material overrides, on a costume or lock change.
	if is_instance_valid(_prop) and (dark or p_look.get("style", &"") != &""):
		_make_avatar()
	super.show_robe(p_look, dark, p_slot)
	_prop = null
	if not dark:
		_prop = Portrait.equip(avatar)


func _process(delta: float) -> void:
	if _camera == null:
		return
	if not HudStyle.reduced_motion:
		_time += minf(delta, 0.05)
	var next := 1.0 if selected else 0.0
	_light = next if HudStyle.reduced_motion else move_toward(_light, next, delta * 4.5)
	_pose_figure(0.0 if HudStyle.reduced_motion else minf(delta, 0.04))
	queue_redraw()


func _pose_figure(dt: float) -> void:
	var keeper := avatar as Heroes.Keeper
	if keeper and (not selected or HudStyle.reduced_motion):
		keeper.end_flourish(HudStyle.reduced_motion)
	avatar.advance(dt)
	var turn := sin(_time * 0.72 + _index) * 0.12
	var view: float = [0.39, 0.188, -0.265, -0.34][_index]
	if keeper:
		view = lerpf(view, 1.068, keeper.offering)
	var arc := 0.075 if _index == 1 else 0.23
	_pivot.rotation.y = view + turn + sin(_time * 0.64) * _light * arc
	var scale_up := (1.11 if _index == 1 else 1.0) * (1.0 + _light * 0.16)
	_pivot.scale = Vector3.ONE * scale_up
	_pivot.position.y = 0.008 * sin(_time * 2.7 + _index)
	if _prop:
		_prop.follow(avatar, _time)
	if silhouette:
		_blacken()


func _draw() -> void:
	var x := size.x * 0.5
	var mid := Vector2(x, size.y * 0.51)
	var ground := Vector2(x, size.y * 0.907)
	var shimmer := Color("#afc3ed") if silhouette else tone
	var glow := (0.50 if silhouette else 0.24) + _light * 0.18
	var r := size.y * 0.55
	draw_texture_rect(
		_halo, Rect2(mid - Vector2.ONE * r, Vector2.ONE * r * 2.0), false, Color(1, 1, 1, glow)
	)
	for pos in _stars:
		var t := fposmod(pos.y + _time * 0.045, 1.0)
		var at := Vector2(x + (pos.x - 0.5) * size.x * 0.95, ground.y - size.y * t * 0.85)
		var alpha := (0.24 + _light * 0.62) * sin(t * PI)
		draw_circle(at, 0.8 + 1.05 * pos.y, Color(shimmer, alpha), true, -1.0, true)
	if _light > 0.0:
		for side in [-1, 1]:
			var start := (0.0 if side == 1 else PI) - 0.58
			draw_arc(mid, 157.0, start, start + 1.16, 40, Color(shimmer, 0.46 * _light), 1.25, true)
			AstralChrome.star4(self, mid + Vector2(side * 157.0, 0), 8.0, Color(shimmer, _light))
	draw_set_transform(ground, 0, Vector2(1, 0.19))
	draw_circle(Vector2.ZERO, 122, Color("#060818cc"))
	draw_arc(Vector2.ZERO, 127.0, 0, TAU, 90, Color(shimmer, 0.45 + 0.44 * _light), 3.0, true)
	draw_arc(Vector2.ZERO, 139.0, 0, TAU, 90, Color(shimmer, 0.18 + 0.32 * _light), 2.0, true)
	draw_set_transform(Vector2.ZERO)
	AstralChrome.dia(self, ground + Vector2(0, 26), 5 + 3 * _light, shimmer, Color(shimmer, _light))
