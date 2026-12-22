extends MultiMeshInstance3D
## A shared projected material with one footprint per danger zone. Only use
## geometry supplied by the existing attack cue, including clipped charge lanes.
## Keep special boss signals (javelin return, moving sweeps and mines) intact.

const MAX_MARKS := 64
const INK := preload("runic_warnings.gdshader")
const HEIGHT := 0.081
const DISC := 0
const LANE := 1
const ARC := 2

var used := 0
var _ink := ShaderMaterial.new()
var _heat := 0.0
var _lock := 0.0


func _init() -> void:
	name = "RunicWarnings"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = PlaneMesh.new()
	mm.instance_count = MAX_MARKS
	mm.visible_instance_count = 0
	multimesh = mm
	_ink.shader = INK
	_ink.render_priority = 1
	material_override = _ink


func begin() -> void:
	used = 0
	multimesh.visible_instance_count = 0
	_ink.set_shader_parameter(&"hue", ThemePalette.color(&"telegraph_hostile"))
	_ink.set_shader_parameter(&"still", ViewPrefs.reduced_motion)


func project(tg: Dictionary) -> bool:
	var style: StringName = tg.get("style", &"")
	if style not in [&"", &"bash", &"snipe", &"bolt", &"rune"]:
		return false
	var count := 1
	if tg.shape == &"lanes":
		count = tg.obbs.size()
	elif tg.shape == &"discs":
		count = tg.centers.size()
	if used + count > MAX_MARKS or tg.get("move", -1) == WorldReader.MOVE_SHADOW_RETURN:
		return false
	_heat = clampf(float(tg.progress) * 0.001, 0.0, 1.0)
	_lock = 0.0
	if tg.get("tracked", false):
		_lock = 1.0 if tg.get("locked", false) else 0.5
	match tg.shape:
		&"marks":
			if not _group(tg.get("items", [])):
				return false
		&"disc":
			_emit(DISC, tg.center, Vector2.ONE * float(tg.radius))
		&"discs":
			for c: Vector2 in tg.centers:
				_emit(DISC, c, Vector2.ONE * float(tg.radius))
		&"lane":
			var lane: Obb = tg.obb
			_emit(LANE, lane.center, lane.half, lane.angle)
		&"lanes":
			for lane: Obb in tg.obbs:
				_emit(LANE, lane.center, lane.half, lane.angle)
		&"ring":
			_emit(DISC, tg.center, Vector2.ONE * float(tg.outer), 0, tg.inner)
		&"arc":
			var r := float(tg.own_r) + float(tg.reach)
			_emit(ARC, tg.center, Vector2.ONE * r, tg.angle, tg.own_r, tg.half_arc)
		_:
			return false
	multimesh.visible_instance_count = used
	return true


## The Gatekeeper locks successive impact areas separately. Submit the full
## group or fall back to the original renderer, never part of a warning.
func _group(items: Array) -> bool:
	if items.is_empty():
		return false
	var count := used
	for item: Dictionary in items:
		count += item.obbs.size() if item.has("obbs") else 1
		if count > MAX_MARKS or (item.shape not in [&"disc", &"arc"] and not item.has("obbs")):
			return false
	for item: Dictionary in items:
		_lock = 1.0 if item.locked else 0.5
		if item.shape == &"disc":
			_emit(DISC, item.center, Vector2.ONE * float(item.radius))
		elif item.shape == &"arc":
			var r := float(item.own_r) + float(item.reach)
			_emit(ARC, item.center, Vector2.ONE * r, item.angle, item.own_r, item.half_arc)
		else:
			for lane: Obb in item.obbs:
				_emit(LANE, lane.center, lane.half, lane.angle)
	return true


## A two-metre PlaneMesh has local corners (±1, 0, ±1). The simulation's
## positive Y points along camera-space -Z on the floor.
static func footprint(centre: Vector2, half: Vector2, angle: int) -> Transform3D:
	var basis := Basis(Vector3.UP, SimPlane.yaw_of(angle)).scaled_local(Vector3(half.x, 1, half.y))
	return Transform3D(basis, SimPlane.to_3d(centre, HEIGHT))


func _emit(shape: int, centre: Vector2, half: Vector2, angle := 0, inner := 0.0, arc := 0) -> void:
	if half.x <= 0.0 or half.y <= 0.0:
		return
	multimesh.set_instance_transform(used, footprint(centre, half, angle))
	multimesh.set_instance_color(used, Color(shape * 0.5, inner / half.x, arc / 2048.0, _lock))
	multimesh.set_instance_custom_data(used, Color(half.x, half.y, _heat, 0.0))
	used += 1
