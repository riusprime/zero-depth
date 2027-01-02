extends Control
## Separate from the wand and skill rows. The title occupies the pillar line
## only during the encounter. Cues stay readable with all audio turned off.

const PH := WorldReader.FORGOTTEN_PHASE
const M := WorldReader.FORGOTTEN_MOVE
const VIOLET := Color("#C7ACFF")
const INK := Color("#090B1A")
const BODY := Color("#F7F1FF")
const WARN := Color("#FFD0B6")
const CAPTIONS := {
	M.VOLLEY: "FORGOTTEN_VOLLEY",
	M.ORB: "FORGOTTEN_ORB",
	M.BEAM: "FORGOTTEN_BEAM",
	M.CUT: "FORGOTTEN_CUT",
	M.RECALL: "FORGOTTEN_RECALL",
	M.MINE: "FORGOTTEN_MINE",
}
var _cue := {}
var _soul := {}
var _tick := 0
var _notice := ""
var _detail := ""
var _age := -1
var _locale := ""
var _credit_from := Vector2.ZERO
var _target: Node3D
var _camera: Camera3D


func _init() -> void:
	name = "BoundSoul"
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	hide()


func sync(reader: WorldReader) -> void:
	if reader.forgotten_room() < 0 and not reader.has_soul():
		if visible:
			_cue.clear()
			_soul.clear()
			_notice = ""
			hide()
		return
	var z := reader.forgotten_cue()
	var s := reader.bound_soul()
	var locale := TranslationServer.get_locale()
	if z.is_empty() and _cue.is_empty() and s == _soul and _notice.is_empty() and locale == _locale:
		return
	_locale = locale
	_cue = z
	_soul = s
	_tick = reader.tick()
	_notice = ""
	_detail = ""
	visible = not z.is_empty() or not s.is_empty()
	if not s.is_empty():
		var last := maxi(s.bound_tick, maxi(s.sacrifice_tick, s.devour_tick))
		if last >= 0 and _tick - last < WorldReader.SOUL_BANNER:
			_age = _tick - last
			if last == s.sacrifice_tick:
				_notice = tr("SOUL_SACRIFICED")
			elif last == s.devour_tick:
				_notice = tr("DEVOUR_CREDIT") % s.credit
			else:
				_notice = tr(SoulStyle.title(s.id))
				_detail = tr(SoulStyle.detail(s.id))
	queue_redraw()


func occupies_title() -> bool:
	return not _cue.is_empty() or not _notice.is_empty()


func from_card(at: Vector2, view: WorldViewRoot) -> void:
	_credit_from = get_global_transform().affine_inverse() * at
	if view != null and view.forgotten != null:
		_target = view.forgotten.follower.ball
		_camera = view.rig.camera


func _draw() -> void:
	if not _cue.is_empty():
		_duel()
	if not _soul.is_empty():
		var col := SoulStyle.color(_soul.id)
		_status(col)
		if not _notice.is_empty():
			_banner(col)


func _text(font: Font, value: String, y: float, px: int, color: Color, dx := 0.0) -> void:
	var start := Vector2(dx, y)
	draw_string_outline(
		font, start, value, HORIZONTAL_ALIGNMENT_CENTER, size.x, px, 4, Color(INK, 0.84 * color.a)
	)
	draw_string(font, start, value, HORIZONTAL_ALIGNMENT_CENTER, size.x, px, color)


func _back(w: float, y: float, h: float, tint: Color) -> void:
	var x := size.x * 0.5
	var rect := Rect2(x - w * 0.5, y, w, h)
	draw_colored_polygon(HudStyle.plate_points(rect, 12.0), Color(INK, 0.83 * tint.a))
	for sign_x: float in [-1, 1]:
		var p := Vector2(x + sign_x * w * 0.5, y + h * 0.5)
		draw_line(p - Vector2(0, 6), p + Vector2(0, 6), tint, 1.3, true)
		draw_line(p - Vector2(0, 6), p - Vector2(12 * sign_x, 18), tint, 1.1, true)
		draw_line(p + Vector2(0, 6), p + Vector2(-12 * sign_x, 18), tint, 1.1, true)


func _duel() -> void:
	var age: int = _cue.elapsed
	if _cue.phase == PH.REVEAL:
		var words := "FORGOTTEN_UNRAVEL"
		if age >= WorldReader.SOUL_RISE:
			words = "FORGOTTEN_AWAKE" if age >= WorldReader.SOUL_IGNITE else "FORGOTTEN_LIGHTS"
		_text(HudStyle.serif(), tr(words), 132, 21, VIOLET)
		return
	if _cue.phase == PH.INTRO and age < 72:
		_text(
			HudStyle.serif(),
			tr("FORGOTTEN_SEAL" if age < 24 else "FORGOTTEN_RISE"),
			132,
			21,
			VIOLET
		)
		return
	var hint: String = CAPTIONS.get(_cue.move, "")
	if _cue.move == M.CUT and _cue.age >= WorldReader.DOUBLE_TELL + WorldReader.DOUBLE_CUT_SWING:
		hint = "FORGOTTEN_RETURN"
	var x := size.x * 0.5
	_back(502.0, 95.0, 61.0 if hint.is_empty() else 92.0, VIOLET)
	_text(HudStyle.serif(600, 2), tr("FORGOTTEN_NAME"), 126, 23, BODY)
	var ratio := (
		1.0 if _cue.phase == PH.INTRO else clampf(float(_cue.hp) / maxi(1, _cue.max_hp), 0.0, 1.0)
	)
	var bar := Rect2(x - 216.0, 140, 432.0, 6)
	draw_rect(bar.grow(3), Color(VIOLET, 0.45), false, 1.0)
	draw_rect(bar, Color("#351D4A"))
	bar.size.x *= ratio
	draw_rect(bar, Color("#AB76E2"))
	draw_line(bar.position, bar.position + Vector2(bar.size.x, 0), VIOLET, 1.3)
	for j in 3:
		var p := Vector2(x + (j - 1) * 108, 143)
		draw_line(p - Vector2(0, 4), p + Vector2(0, 4), INK, 1.5)
	if not hint.is_empty():
		_text(HudStyle.font(true), tr(hint), 175, 19, WARN)


func _status(col: Color) -> void:
	var c := Vector2(48, 85)
	var live: bool = not _soul.spent and (_soul.id != &"devourer" or _soul.ready)
	var color := col if live else SoulStyle.DIM
	draw_circle(c, 18.0, Color(INK, 0.74), true, -1, true)
	draw_arc(c, 17.0, 0.0, TAU, 36, color, 1.4, true)
	_orb(c, 9.0, color, live)
	if not live:
		draw_line(c - Vector2(12, -12), c + Vector2(12, -12), color, 2.1, true)
	if _soul.id == &"devourer":
		var text := tr("DEVOUR_SHORT_READY" if live else "DEVOUR_SHORT_SPENT")
		var pos := c + Vector2(24, 6)
		draw_string_outline(
			HudStyle.font(true), pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, 4, INK
		)
		draw_string(HudStyle.font(true), pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, color)


func _orb(p: Vector2, r: float, color: Color, live: bool) -> void:
	draw_circle(p, r * 1.35, Color(color, 0.18 * color.a), true, -1, true)
	draw_circle(p, r, Color(color, color.a * (0.8 if live else 0.22)), true, -1, true)
	draw_arc(p, r * 1.12, -2.36, 1.22, 18, color, 1.35, true)
	if live:
		draw_circle(p - Vector2(r * 0.14, r * 0.14), r * 0.49, Color(BODY, color.a), true, -1, true)


func _banner(color: Color) -> void:
	var name_face := HudStyle.serif(600, 1)
	var half := name_face.get_string_size(_notice, HORIZONTAL_ALIGNMENT_LEFT, -1, 25).x * 0.5
	var detail_w := HudStyle.font().get_string_size(_detail, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x
	var w := maxf(460.0, maxf(half * 2.0 + 132.0, detail_w + 74.0))
	var long := not _detail.is_empty()
	var alpha := 1.0 - smoothstep(WorldReader.SOUL_BANNER - 23.0, WorldReader.SOUL_BANNER, _age)
	color.a = alpha
	var y := 95.0
	_back(w, y, 112.0 if long else 66.0, color)
	if long:
		_text(HudStyle.serif(600, 3), tr("SOUL_BOUND"), y + 25, 17, color)
		_text(HudStyle.font(), _detail, y + 94, 21, Color(BODY, alpha))
	var baseline := y + (62.0 if long else 41.0)
	_orb(Vector2(size.x * 0.5 - half - 10, baseline - 9), 12, color, true)
	_text(name_face, _notice, baseline, 25, Color(BODY, alpha), 19.0)
	if (
		_soul.devour_tick >= 0
		and _age < 32
		and not ViewPrefs.reduced_motion
		and _credit_from != Vector2.ZERO
	):
		if not is_instance_valid(_target) or not is_instance_valid(_camera):
			return
		var point := _camera.unproject_position(_target.global_position)
		var goal := get_global_transform_with_canvas().affine_inverse() * point
		var prev := _credit_from.lerp(goal, smoothstep(0, 29, _age))
		prev.y -= 116 * sin(PI * smoothstep(0, 29, _age))
		for i in range(1, 21):
			var t := lerpf(smoothstep(0, 29, _age), smoothstep(0, 14, _age), i / 20.0)
			var p := _credit_from.lerp(goal, t) - Vector2(0, 116 * sin(PI * t))
			draw_line(prev, p, Color(color, i * 0.045), 2.0, true)
			prev = p
		_orb(prev, 7.0 * (1.0 - smoothstep(14, 32, _age)), color, true)
