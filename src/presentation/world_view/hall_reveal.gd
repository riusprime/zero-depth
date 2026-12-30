extends RefCounted
## The loading cover opens on the ring. Hold the camera still while the true discoveries
## light clockwise. The player gets the same framing and input back on completion or skip.

signal struck(id: StringName, slot: int, pitch: float)

const Sparks := preload("hall_sparks.gd")
const NOTES := [0.749, 0.841, 1.0, 1.122, 1.26, 1.498, 1.26, 1.122]
const DIM := 0.24
const LEAD := 0.23
const SETTLE := 0.94
const RETREAT := 0.46
const PITCH := 48.0

var batch: Array[Dictionary] = []
var revealed := 0
var elapsed := 0.0
var _view: HubView
var _hud: HubHud
var _cover: LoadingCover
var _old: Array[bool] = []
var _all: Array[bool] = []
var _rune_reveal := {}
var _sparks: Sparks
var _end := 0.0
var _gap := 0.0
var _still := false
var _position := Vector3.ZERO
var _target := Vector3.ZERO
var _pitch := 0.0
var _size := 0.0
var _framing := 0.0
var _center := Vector3.ZERO


func begin(view: HubView, hud: HubHud, rows: Array[Dictionary], cover: LoadingCover) -> void:
	_view = view
	_hud = hud
	_cover = cover
	batch = rows
	_still = ViewPrefs.reduced_motion
	var beats := maxi(0, batch.size() - 1)
	_gap = minf(0.59, 2.95 / maxi(1, beats)) * (0.82 if _still else 1.0)
	_end = LEAD + beats * _gap + SETTLE
	for i in view.runes.size():
		_all.append(view.rune_lit(i))
	_old.append_array(_all)
	for row in batch:
		_old[row.slot] = false
		_all[row.slot] = true
	view.set_runes(_old)
	if not _still:
		_sparks = Sparks.new()
		view.plan.add_child(_sparks)
	var rig := view.rig
	_position = rig.position
	_target = rig.target
	_pitch = rig.pitch_deg
	_size = rig.view_size
	# Keep the entire southern socket above the name plate, even at 720p. The centre of
	# the 16 sockets sits between a 72px upper margin and the HUD's 220px clear strip.
	var area := view.get_viewport().get_visible_rect().size
	var h := maxf(area.y, 1.0)
	var slope := sin(deg_to_rad(PITCH))
	var diameter := view.layout.hub.rune_ring_m * 2.0
	var usable := maxf(0.5, (h - 292.0) / h)
	_framing = maxf(16.6, maxf(diameter * slope / usable, (diameter + 2.5) / maxf(0.5, area.x / h)))
	var bias := minf(0.13, 74.0 / h) * _framing / slope
	_center = SimPlane.to_3d(HubLayout.to_sim(Vector2(0.0, -bias)))
	_frame(0.0)
	_light(0.0)
	hud.begin_runes(batch.size(), view.reader)


func advance(delta: float) -> bool:
	if is_instance_valid(_cover) and _cover.showing():
		return false
	elapsed += clampf(delta, 0.0, 0.12)
	while revealed < batch.size() and elapsed >= LEAD + _gap * revealed:
		var row := batch[revealed]
		var pitch := (
			float(NOTES[revealed % NOTES.size()]) * (1.0 if revealed < NOTES.size() else 1.059)
		)
		revealed += 1
		_hud.show_station(row.name_key, &"HUB_SKIP_REVEAL", _view.reader)
		struck.emit(row.id, row.slot, pitch)
	var back := smoothstep(_end, _end + RETREAT, elapsed)
	if _still:
		back = 1.0 if elapsed >= _end else 0.0
	_frame(back)
	_light(back)
	return back >= 1.0


func _frame(back: float) -> void:
	var rig := _view.rig
	rig.snap_to(_center.lerp(_position, back))
	rig.set_pitch(lerpf(PITCH, _pitch, back))
	rig.view_size = lerpf(_framing, _size, back)
	rig.camera.size = rig.view_size


func _light(back: float) -> void:
	if _sparks != null:
		_sparks.begin()
	for i in _old.size():
		if _old[i]:
			_reveal_rune(i, HubProps.BLUE, lerpf(DIM, 1.0, back))
	for k in revealed:
		var row := batch[k]
		var i := int(row.slot)
		var t := clampf((elapsed - LEAD - _gap * k) / 0.88, 0.0, 1.0)
		var tint := (row.color as Color).lerp(HubProps.GOLD_CORE, 0.14)
		var pulse := sin(PI * smoothstep(0.0, 0.68, t))
		var shine := 0.0 if _still else 1.65 * pulse
		var strength := lerpf(0.90 + pulse * (0.24 if _still else 0.76), 1.0, back)
		_reveal_rune(i, tint.lerp(HubProps.BLUE, back), strength, shine, -0.7 + 2.23 * t)
		if _sparks != null:
			_sparks.scatter(_view.runes[i].position, i, tint, t)
	if _sparks != null:
		_sparks.settle()


## Temporary, independent groove lighting. A single shared lit material resumes on exit.
func _reveal_rune(i: int, color: Color, power: float, shine := 0.0, front := 0.0) -> void:
	var g := _view.runes[i]
	g.set_meta(&"lit", true)
	if not _rune_reveal.has(i):
		_rune_reveal[i] = (
			_view.lit_material.duplicate() if _view.lit_material != null else g.material_override
		)
		g.material_override = _rune_reveal[i]
	_rune_tint(i, color)
	if _view.lit_material != null:
		var material := g.material_override as ShaderMaterial
		material.set_shader_parameter(&"glow", color)
		material.set_shader_parameter(&"energy", power * 3.2)
		material.set_shader_parameter(&"shine", shine)
		material.set_shader_parameter(&"front", front)
	else:
		var material := g.material_override as StandardMaterial3D
		material.emission = color
		material.emission_energy_multiplier = 2.6 * power
	HubProps.set_glow(_view.rune_glows[i], power, 0.5 + 0.35 * shine)


func _rune_tint(i: int, color: Color) -> void:
	var group := _view.rune_glows[i]
	for kind: String in ["halo", "pool"]:
		var mesh: MeshInstance3D = group[kind]
		(mesh.material_override as ShaderMaterial).set_shader_parameter(&"color", color)
	(group.light as OmniLight3D).light_color = color.lerp(Color.WHITE, 0.25)
	if _view.lit_material == null:
		(_view.runes[i].material_override as StandardMaterial3D).emission = color


func finish() -> void:
	_frame(1.0)
	_view.rig.snap_to(_position)
	_view.rig.target = _target
	if not _rune_reveal.is_empty():
		for i: int in _rune_reveal:
			_rune_tint(i, HubProps.BLUE)
		_rune_reveal.clear()
	_view.set_runes(_all)
	if is_instance_valid(_sparks):
		_sparks.hide()
		_sparks.queue_free()
		_sparks = null
	_hud.end_runes()
