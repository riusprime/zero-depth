extends MultiMeshInstance3D
## A shared projected material with one footprint per danger zone. Only use
## geometry supplied by the existing attack cue, including clipped charge lanes.
## In Trials the field supplies both edge and body. In the campaign a quieter
## pass sits inside the original outlines, over each boss's bespoke material.
## The same batch carries the copies reaching an arrival altar's steps.

const ArrivalWarnings := preload("arrival_warnings.gd")
const MAX_MARKS := 64
const INK := preload("runic_warnings.gdshader")
const HEIGHT := 0.081
const FLOOR_HEIGHT := 0.039
const DISC := 0
const LANE := 1
const ARC := 2
## 0–7 are BossStrikeLooks.Pattern. Regional fixtures and mines have their own
## silhouettes even when the underlying impact uses stone, steel or fire.
const ROOT := 8
const BRASS := 9
const CORD := 10
const MINE := 11
const RUNE := 12
const GENERIC := 13
const PRISM_AIM := 14
const NEMESIS_AIM := 15
const BURROW := 16
const BY_KIND := {
	WorldReader.KIND_GRAFTHEART: ROOT,
	WorldReader.KIND_ROOTBINDER: ROOT,
	WorldReader.KIND_TOLLMASTER: BRASS,
	WorldReader.KIND_BELL_KEEPER: BRASS,
	WorldReader.KIND_ECHO_WARDEN: BRASS,
	WorldReader.KIND_CLOCKWORK_JUDGE: BRASS,
	WorldReader.KIND_SILK_LEVIATHAN: CORD,
	WorldReader.KIND_CARPET_RIDER: CORD,
	WorldReader.KIND_CHAIN_WRAITH: CORD,
	WorldReader.KIND_WIRE_WEAVER: CORD,
	WorldReader.KIND_GATEKEEPER: BossStrikeLooks.Pattern.STONE,
	WorldReader.KIND_BREAKER: BossStrikeLooks.Pattern.STONE,
	WorldReader.KIND_IRON_DUELIST: BossStrikeLooks.Pattern.BLADE,
	WorldReader.KIND_RAMPART: BossStrikeLooks.Pattern.STONE,
	WorldReader.KIND_STANDARD_BEARER: BossStrikeLooks.Pattern.LIGHT,
	WorldReader.KIND_HARPOONER: CORD,
	WorldReader.KIND_RUBBLE_WARDEN: BossStrikeLooks.Pattern.STONE,
	WorldReader.KIND_KILN_BEETLE: BossStrikeLooks.Pattern.MOLTEN,
	WorldReader.KIND_GLACIER_TURTLE: BossStrikeLooks.Pattern.WATER,
	WorldReader.KIND_ROCK_LURKER: BossStrikeLooks.Pattern.STONE,
	WorldReader.KIND_STONE_THROWER: BossStrikeLooks.Pattern.STONE,
	WorldReader.KIND_RIFT_HUNTER: BossStrikeLooks.Pattern.VOID,
	WorldReader.KIND_FAULT_REGENT: BossStrikeLooks.Pattern.VOID,
	WorldReader.KIND_STAR_WARPER: BossStrikeLooks.Pattern.VOID,
	WorldReader.KIND_FROST_SPITTER: BossStrikeLooks.Pattern.WATER,
	WorldReader.KIND_CONDUIT: BossStrikeLooks.Pattern.LIGHT,
	WorldReader.KIND_WARDEN: BossStrikeLooks.Pattern.BLADE,
}

var used := 0
## A radial or longitudinal front can carry the whole progress fill.
## The separate hard outline and overflow fallback remain in TelegraphViews.
var advances := false
var _ink := ShaderMaterial.new()
var _heat := 0.0
var _lock := 0.0
var _family := GENERIC
var _inlay := false
var _overflow := false
var _surface: ArrivalWarnings


func _init(inlay := false) -> void:
	_inlay = inlay
	name = "WarningInlays" if inlay else "RunicWarnings"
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
	_ink.render_priority = 2 if inlay else 1
	_ink.set_shader_parameter(&"inlay", inlay)
	_ink.set_shader_parameter(&"grain_tex", ProjectileMeshes.noise())
	_ink.set_shader_parameter(&"hue", ThemePalette.color(&"telegraph_hostile"))
	material_override = _ink


func set_surface(source: ArrivalWarnings) -> void:
	_surface = source
	if source != null:
		_ink.set_shader_parameter(&"altar", source.center)


func set_lock_glow(strength: float) -> void:
	if used > 0:
		_ink.set_shader_parameter(&"lock_glow", strength)


func begin() -> void:
	used = 0
	if multimesh.visible_instance_count > 0:
		multimesh.visible_instance_count = 0


static func family(kind: int, look: StringName, style: StringName) -> int:
	if style == &"mine":
		return MINE
	if style == &"rune":
		return RUNE
	if BY_KIND.has(kind):
		return BY_KIND[kind]
	return BossStrikeLooks.pattern_of(look) if look != &"" else GENERIC


func _supports_style(tg: Dictionary, style: StringName) -> bool:
	if not _inlay and style not in [&"", &"bash", &"snipe", &"bolt", &"rune"]:
		return false
	if not _inlay and tg.get("shape") == &"ripple":
		return false
	return style != &"molten" and tg.has("shape")


func project(tg: Dictionary, kind := -1, look := &"", aim_half := 0.0) -> bool:
	advances = false
	var style: StringName = tg.get("style", &"")
	if not _supports_style(tg, style):
		return false
	var count := 1
	if tg.shape == &"lanes":
		count = tg.obbs.size()
	elif tg.shape == &"discs":
		count = tg.centers.size()
	elif tg.shape == &"ripple":
		count = 3
	if used + count > MAX_MARKS or tg.get("move", -1) == WorldReader.MOVE_SHADOW_RETURN:
		return false
	if used == 0:
		_ink.set_shader_parameter(&"still", ViewPrefs.reduced_motion)
		_ink.set_shader_parameter(&"lean", ViewPrefs.effects_density == "low")
	var start := used
	_overflow = false
	_family = family(kind, look, style)
	# Ordinary circular charges and locked elite lanes use the same
	# contrast pair. Runes, mines, stars and bespoke boss fills stay intact.
	var disc: bool = (
		tg.shape == &"disc" and style == &"" and kind >= 0 and not WorldReader.is_boss_kind(kind)
	)
	var beam: bool = tg.shape == &"lane" and WorldReader.is_elite_kind(kind)
	advances = (disc or beam) and (not tg.get("tracked", false) or tg.get("locked", false))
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
			if aim_half > 0.0:
				# A projectile's aim always stays a hairline inside the
				# original strip. Never fill the projectile's wider OBB.
				_family = PRISM_AIM if kind == WorldReader.KIND_PRISM else NEMESIS_AIM
				for lane: Obb in tg.obbs:
					_emit(LANE, lane.center, Vector2(lane.half.x, aim_half), lane.angle)
			else:
				for lane: Obb in tg.obbs:
					_emit(LANE, lane.center, lane.half, lane.angle)
		&"ripple":
			# The Brood Mother's submerged locator has three non-damaging
			# rings. Keep the centre clear and follow each existing crest.
			_family = BURROW
			for k in 3:
				var rr := float(tg.radius) * (0.45 + 0.3 * k)
				_emit(DISC, tg.center, Vector2.ONE * rr, 0, maxf(0.0, rr - 0.17))
		&"ring":
			_emit(DISC, tg.center, Vector2.ONE * float(tg.outer), 0, tg.inner)
		&"arc":
			var r := float(tg.own_r) + float(tg.reach)
			_emit(ARC, tg.center, Vector2.ONE * r, tg.angle, tg.own_r, tg.half_arc)
		_:
			return false
	if _overflow:
		used = start
		advances = false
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
	var head := _heat
	for item: Dictionary in items:
		_lock = 1.0 if item.locked else 0.5
		_heat = clampf(float(item.get("progress", head * 1000.0)) * 0.001, 0.0, 1.0)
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
	var xf := footprint(centre, half, angle)
	if _inlay:
		xf.origin.y = FLOOR_HEIGHT
	# Non-arcs use blue as a flag for their moving front.
	var style := Color(shape * 0.5, inner / half.x, 1.0 if advances else arc / 2048.0, _lock)
	if _surface == null or not _surface.reaches(centre, half.length()):
		_stamp(xf, style, 0.0, 0.0)
		return
	var from := 0.0
	var d := centre.distance_to(_surface.center)
	var rr := half.x if shape != LANE else half.length()
	for step in _surface.steps:
		if d - rr < step.x:
			_stamp(xf.translated(Vector3.UP * step.y), style, from, step.x * step.x)
			if d + rr <= step.x:
				return
		from = step.x * step.x
	_stamp(xf, style, from, -1.0)


func _stamp(xf: Transform3D, style: Color, near_sq: float, far_sq: float) -> void:
	if used >= MAX_MARKS:
		_overflow = true
		return
	multimesh.set_instance_transform(used, xf)
	multimesh.set_instance_color(used, style)
	multimesh.set_instance_custom_data(used, Color(near_sq, far_sq, _heat, _family))
	used += 1
