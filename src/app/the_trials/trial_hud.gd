extends Control
## Read only. The arena draws its own tells in world space. Keep the centre
## open for the player, with a goal and timer rather than another meter.

const TrialWorld := preload("trial_world.gd")
const Words := preload("rewards/trial_reward_text.gd")
const Altars := preload("arena/relic_altars.gd")
const INK := Color(0.018, 0.023, 0.063, 0.90)
const SILVER := Color("#d7e2fc")
const DIM := Color("#a6b6d7")
const GOLD := Color("#ffda94")
const MINT := Color("#88f4eb")
const ROSE := Color("#ff7799")
const HUES := {
	&"fireball": Color("#ffae6d"),
	&"frost_nova": Color("#9fe4ff"),
	&"ball_lightning": Color("#d1acff"),
	&"meteor": Color("#ff7783"),
	&"sky_strike": Color("#8de9ff"),
	&"blood_thorns": Color("#ff98ad"),
	&"blizzard": Color("#b5dfff"),
	&"ice_lances": Color("#7dbaff"),
	&"venom_orb": Color("#bdf585"),
	&"burning_ground": Color("#ffc386"),
	&"cinder_wheel": Color("#ffaf6e"),
	&"furnace_wall": Color("#ffa076"),
	&"hail_volley": Color("#8abfff"),
	&"glacier_gate": Color("#98e5ff"),
	&"arc_lash": Color("#b2baff"),
	&"thunderstep": Color("#b6caff"),
	&"toxic_cloud": Color("#ade782"),
	&"spitter_vine": Color("#e0ee6e"),
	&"acid_fan": Color("#c2ed62"),
	&"blight_bloom": Color("#bbefad"),
	&"hemorrhage": Color("#fc95a6"),
	&"leech": Color("#ff909c"),
	&"crescent_blades": Color("#ff93b9"),
	&"red_thread": Color("#ff93a3"),
	&"static_field": Color("#e1b5ff"),
}
const ELITE_NAMES := {
	ActorStore.Kind.IRON_DUELIST: &"ELITE_IRON_DUELIST",
	ActorStore.Kind.RAMPART: &"ELITE_RAMPART",
	ActorStore.Kind.STANDARD_BEARER: &"ELITE_STANDARD_BEARER",
	ActorStore.Kind.HARPOONER: &"ELITE_HARPOONER",
	ActorStore.Kind.BREAKER: &"ELITE_BREAKER",
	ActorStore.Kind.RIFT_HUNTER: &"ELITE_RIFT_HUNTER",
	ActorStore.Kind.CONDUIT: &"ELITE_CONDUIT",
	ActorStore.Kind.FAULT_REGENT: &"ELITE_FAULT_REGENT",
}
const HAZARDS := ["TR_SEAL", "TR_HAZARD_STARS", "TR_HAZARD_ORBIT", "TR_HAZARD_LANES"]
const STARTER_HINTS := ["TR_ALTAR_MELEE", "TR_ALTAR_FLAME", "TR_ALTAR_STORM"]

var abilities := AbilitySquares.new()
var spells := SpellSquares.new()
var boss := BossBar.new()
var pad_active := false

var _sim: TrialWorld
var _camera: Camera3D
var _head := AstralUi.serif(600, 24)
var _body := HudStyle.font(false)
var _keys := {}
var _notice := ""
var _detail := ""
var _until := 0
var _accent := SILVER
var _star := ""
var _reader: WorldReader
var _panel := Control.new()
var _vitals := preload("res://src/presentation/hud/keeper_vitals.gd").new()
var _warning := LowHpVignette.new()
var _objective := HudStyle.label(16)
var _clock := HudStyle.label(22, true)
var _status := HudStyle.label(15)
var _wealth := HudStyle.label(16)
var _hint := HudStyle.label(16)
var _event := ""
var _advice := ""
var _target := -1
var _leader := -1
var _guard := -1
var _titles: Dictionary[StringName, String] = {}


func _init() -> void:
	name = "TrialHud"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel.mouse_filter = MOUSE_FILTER_IGNORE
	_panel.show_behind_parent = true
	add_child(_panel)
	_panel.add_child(AstralHudParts.Wash.new())
	_panel.add_child(_warning)
	_panel.add_child(_vitals)
	_panel.add_child(abilities)
	_panel.add_child(spells)
	_panel.add_child(boss)
	_top()
	_panel.hide()


func _top() -> void:
	var plate := HudFrame.new(Vector2(20, 6))
	plate.name = "TopPlate"
	plate.set_anchors_preset(Control.PRESET_CENTER_TOP)
	plate.position = Vector2(-270, 10)
	plate.custom_minimum_size = Vector2(540, 0)
	_panel.add_child(plate)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	plate.add_child(col)
	_objective.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	HudStyle.serif_label(_objective, 16, 5, HudStyle.A_TEXT)
	col.add_child(_objective)
	var marks := AstralHudParts.FloorMarks.new()
	marks.label = _objective
	_objective.add_child(marks)
	_objective.resized.connect(marks.queue_redraw)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 18)
	col.add_child(row)
	for label in [_clock, _status]:
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(label)
	HudStyle.serif_label(_clock, 22, 2)
	HudStyle.serif_label(_status, 15, 2, HudStyle.A_METAL)
	HudStyle.serif_label(_wealth, 17, 2, HudStyle.A_METAL)
	_wealth.position = Vector2(34, 30)
	_panel.add_child(_wealth)
	_hint.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hint.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_hint.position = Vector2(-480, 30)
	_hint.size = Vector2(446, 36)
	_panel.add_child(_hint)


func setup(w: TrialWorld, reader: WorldReader = null) -> void:
	_reader = reader if reader != null else WorldReader.new(w)
	_panel.hide()
	_sim = w
	_until = 0
	_star = ""
	_camera = null
	_controls(pad_active)
	queue_redraw()


func track_keeper(camera: Camera3D) -> void:
	_camera = camera
	_panel.visible = not _sim.at_altars() and _sim.phase_number > 0
	if _panel.visible:
		_vitals.sync(_reader, _warning)
		abilities.sync(_reader)
		spells.sync(_reader)
		CornerStack.place([abilities, spells], AbilitySquares.MARGIN_BOTTOM)
		_sync_phase()
	queue_redraw()


func _process(delta: float) -> void:
	if _panel.visible and visible:
		_vitals.advance(delta)


func _controls(pad: bool) -> void:
	pad_active = pad
	abilities.pad_active = pad
	abilities.queue_redraw()
	for id: StringName in [&"shoot", &"primary", &"skill", &"dash", &"pause", &"interact"]:
		_keys[id] = Words.binding(id, pad)
	var keys: PackedStringArray = []
	for action: StringName in [&"move_up", &"move_left", &"move_down", &"move_right"]:
		keys.append(Words.binding(action, pad))
	_keys.move = tr("TR_PICK_STICK") if pad and not Words._custom_stick() else " ".join(keys)
	_hint.text = "%s   ·   %s" % [_keys.pause, tr("TR_HUD_PAUSE")]
	queue_redraw()


func _input(event: InputEvent) -> void:
	var pad := AbilitySquares.pad_after(event, pad_active)
	if pad != pad_active:
		_controls(pad)


func announce(title: String, note := "", color := GOLD, duration := 96) -> void:
	_notice = title
	_detail = note
	_accent = color
	_until = _sim.tick + duration


func hazard(pattern: int) -> void:
	var key: String = HAZARDS[pattern]
	announce(tr(key), tr(key + "_GUIDE"), MINT, 150 if pattern == 3 else 107)


func new_phase() -> void:
	var dir := _sim.director
	var arena := dir.arena
	_titles.clear()
	spells.artwork.clear()
	for id in _sim.ledger.spells:
		spells.artwork[StringName("spell_" + String(id))] = Words.icon(id)
	for id in _sim.ledger.mutations:
		_titles[id] = Words.title(id)
	_target = -1
	_guard = -1
	_leader = -1
	_star = ""
	_event = ""
	_advice = ""
	var kind := dir.star_kind
	if kind in ELITE_NAMES:
		_star = tr(ELITE_NAMES[kind])
	elif kind >= 0:
		_star = tr(_sim.boss_table_of_kind(kind).name_key)
	var phase := tr("TR_PHASE") % _sim.phase_number
	_objective.text = phase + "   ·   " + tr("TR_CYCLE") % _sim.cycle()
	_wealth.text = (
		tr("TR_CROWNS") % _sim.ledger.crowns + "     ·     " + tr("TR_LUCK") % _sim.ledger.luck
	)
	if arena.active:
		var key := "TR_ARENA_" + String(arena.kind).to_upper()
		_event = tr(key)
		_advice = tr(key + "_GUIDE")
		var title := tr("TR_ARENA_CURSE") if arena.is_curse() else _event
		announce(title, _advice, ROSE if arena.is_curse() else MINT, 178)
	else:
		var aim := tr("TR_ARENA_UNTIL_BELL") % _star if dir.marked() else tr("TR_ARENA_HOLD")
		if _sim.phase_number == 1:
			aim = Words.description(_sim.ledger, _sim.Ledger.Offer.new(_sim.ledger.mutations[0]))
		announce(phase, aim, GOLD, 190 if _sim.phase_number == 1 else 90)
	queue_redraw()


func _sync_phase() -> void:
	var dir := _sim.director
	var arena := dir.arena
	var left := maxi(0, dir.duration - _sim.combat_ticks + _sim.SECOND - 1) / _sim.SECOND
	var n := _sim.actors.index_of(_sim.star_id) if _sim.star_id >= 0 else -1
	if n > 0 and dir.star_kind in ELITE_NAMES:
		boss.sync_elite(_reader, n, _star)
	else:
		boss.sync(_reader)
	_clock.text = "%d:%02d" % [left / 60, left % 60] if left > 0 else tr("TR_ARENA_KILL")
	_clock.add_theme_color_override("font_color", GOLD if left <= 5 else SILVER)
	_status.text = tr("TR_ARENA_HOLD") if _event.is_empty() else _event
	if dir.marked():
		if n > 0:
			_status.text = tr("TR_HUNT") % _star if left > 0 else tr("TR_FINAL_DUEL")
		elif _sim.star_id >= 0:
			_status.text = tr("TR_ARENA_CLEARED")
		else:
			_status.text = tr("TR_INCOMING") % _star
	if _target >= 0 and n < 0 and left > 0:
		announce(tr("TR_ARENA_CLEARED"), "", MINT)
	_target = n
	if not arena.active:
		return
	if arena.kind == &"hunt" and _leader >= 0 and arena.leader_id < 0:
		announce(tr("TR_ARENA_HUNT_DONE"), "", MINT)
	if arena.kind == &"double_trouble" and _guard >= 0 and arena.guard_id < 0:
		announce(tr("TR_ARENA_GRACE"), "", MINT)
	if arena.kind == &"blackout" and arena.lit(_sim.player_pos()):
		_status.text += "   ·   " + tr("TR_ARENA_LIT")
	if arena.kind == &"divide" and arena.casting:
		_status.text = tr("TR_ARENA_SHIFT")
	_leader = arena.leader_id
	_guard = arena.guard_id


static func spell_label(sim: TrialWorld, id: StringName) -> String:
	var label := Words.title(id)
	if sim.ledger.mastered(id):
		label = TranslationServer.translate("TR_MASTER_SHORT") % label
	var rank := sim.ledger.spell_rank(id)
	label += "   ·   " + TranslationServer.translate("UI_PG_LV") % (rank + 1)
	if rank > 0:
		label += "  +%d%%" % (rank * sim.Ledger.SPELL_RANK_POWER)
	return label


func _draw() -> void:
	if _sim == null or not is_instance_valid(_camera):
		return
	if _sim.at_altars():
		_altars()
		return
	if _sim.phase_number == 0:
		return
	var middle := size.x * 0.5
	if _target > 0 and _target < _sim.actors.size():
		_target_arrow(_sim.actors.pos(_target))
	_incoming()
	var arena := _sim.director.arena
	if arena.active and arena.is_curse():
		_target_arrow(arena.throne)
	elif _leader >= 0:
		var leader := _sim.actors.index_of(_leader)
		if leader > 0:
			_target_arrow(_sim.actors.pos(leader))
	if _until > _sim.tick:
		var alpha := minf(1.0, (_until - _sim.tick) / 22.0)
		var at := Vector2(middle, size.y - 100)
		_text(_notice, at, 25, Color(_accent, alpha), 1, true)
		_lines(_detail, at + Vector2(0, 30), 19, Color(SILVER, alpha), 790)
	elif arena.active:
		_lines(_advice, Vector2(middle, size.y - 45), 18, HudStyle.A_METAL, 726)
	_court_reaction()
	_activations()


## Match the camera crop. Only a hostile committing to an attack earns this
## cue. Keep simple movement, the player's shots and ordinary spawns quiet.
func _incoming() -> void:
	var a := _sim.actors
	for i in range(1, a.size()):
		if a.dead[i] != 0 or a.state[i] != EnemyAi.State.WINDUP:
			continue
		var point := _camera.unproject_position(SimPlane.to_3d(a.pos(i), 0.6))
		if Rect2(Vector2(15, 15), size - Vector2(30, 30)).has_point(point):
			continue
		var delta := point - size * 0.5
		var bound := (size * 0.5 - Vector2(29, 86)) / delta.abs().max(Vector2.ONE)
		var p := size * 0.5 + delta * minf(bound.x, bound.y)
		var d := delta.normalized()
		var t := d.orthogonal()
		var u := clampf(float(a.state_t[i]) / maxi(1, a.windup[i]), 0.0, 1.0)
		var c := ROSE.lerp(Color("#fff1c8"), u * u)
		var tip := p + d * 14
		var left := p - d * 8 + t * 9
		var right := p - d * 8 - t * 9
		draw_colored_polygon(
			PackedVector2Array(
				[tip + d * 4, left - d * 3 + t * 4, p - d * 4, right - d * 3 - t * 4]
			),
			INK
		)
		draw_colored_polygon(PackedVector2Array([tip, left, p, right]), c)


func _target_arrow(target: Vector2) -> void:
	var pos := _camera.unproject_position(SimPlane.to_3d(target))
	if Rect2(Vector2(18, 18), size - Vector2(36, 36)).has_point(pos):
		return
	var delta := pos - size * 0.5
	var into := (size * 0.5 - Vector2(44, 58)) / delta.abs().max(Vector2.ONE)
	var p := size * 0.5 + delta * minf(into.x, into.y)
	var d := delta.normalized()
	var t := d.orthogonal()
	var points := PackedVector2Array([p - d * 13 + t * 9, p, p - d * 13 - t * 9])
	draw_polyline(points, INK, 8, true)
	draw_polyline(points, GOLD, 4, true)


func _altars() -> void:
	var middle := size.x * 0.5
	var opening := _sim.ledger.relics.is_empty()
	var inset := Vector2(middle, 48)
	var row := _camera.unproject_position(SimPlane.to_3d(_sim.altars[1], 3.35))
	if row.y >= 176:
		_text(tr("TR_TITLE"), inset, 20, GOLD, 1, true)
		_text(
			tr("TR_ALTAR_OPEN" if opening else "TR_ALTAR_GIFT"),
			inset + Vector2(0, 50),
			39,
			SILVER,
			1,
			true
		)
	_target_arrow(_sim.altars[1])
	var sub := tr("TR_ALTAR_WALK" if opening else "TR_ALTAR_BONUS")
	for i in _sim.altars.size():
		var id := _sim.altar_ids[i]
		var at := _camera.unproject_position(SimPlane.to_3d(_sim.altars[i], 3.35))
		at.y = maxf(at.y, 74)
		var hue := Altars.tint(id)
		var active := i == _sim.nearby
		var text := Words.title(id)
		var width := size.y * _sim.ALTAR_STEP / _camera.size - 22.0
		var px := 23
		while px > 15 and _head.get_string_size(text.to_upper(), 0, -1, px).x > width:
			px -= 1
		_text(text, at - Vector2(0, 32), px, hue if active else Color.WHITE, 1, true)
		if opening:
			_text(tr(STARTER_HINTS[i]), at, 19, hue, 1)
		else:
			AstralUi.star(get_canvas_item(), at - Vector2(0, 9), 8, hue)
	if _sim.nearby < 0:
		_text(sub, Vector2(middle, size.y - 126), 24, SILVER, 1)
		var instruction := tr("TR_ALTAR_CONTROLS") % [_keys.move, _keys.interact]
		_text(instruction, Vector2(middle, size.y - 86), 23, GOLD, 1)
		return
	var offer := _sim.ledger.offers[_sim.nearby]
	var tone := Altars.tint(offer.id)
	var base := Vector2(middle, size.y - 176)
	var box := Rect2(base - Vector2(514, 46), Vector2(1028, 177))
	draw_rect(box, Color(INK, 0.92))
	for y: float in [box.position.y, box.end.y]:
		draw_line(Vector2(box.position.x, y), Vector2(box.end.x, y), Color(tone, 0.75), 1.5)
		AstralUi.diamond(get_canvas_item(), Vector2(middle, y), 5, tone, INK)
	var heading := tr("TR_ALTAR_TAKE") % [_keys.interact, Words.title(offer.id)]
	_text(heading, base, 27, tone, 1, true)
	_lines(Words.description(_sim.ledger, offer), base + Vector2(0, 39), 23, SILVER, 866)
	var starter := offer.id if opening else _sim.ledger.relics[0]
	_text(Words.actions(pad_active, starter), base + Vector2(0, 105), 19, DIM, 1)


func _lines(content: String, at: Vector2, px: int, hue: Color, width: float) -> void:
	var pos := (at - Vector2(width * 0.5, 0)).round()
	draw_multiline_string_outline(
		_body, pos, content, HORIZONTAL_ALIGNMENT_CENTER, width, px, 2, 5, Color(INK, hue.a)
	)
	draw_multiline_string(_body, pos, content, HORIZONTAL_ALIGNMENT_CENTER, width, px, 2, hue)


func _court_reaction() -> void:
	var court := _sim.court
	var frenzy := court.frenzy_tick >= 0 and _sim.tick - court.frenzy_tick < 130
	var start := court.frenzy_tick if frenzy else court.stir_tick
	var left := start + (130 if frenzy else 84) - _sim.tick
	if start < 0 or left <= 0:
		return
	var alpha := minf(1.0, left / 22.0)
	var label := tr("TR_FRENZY" if frenzy else "TR_STIR")
	_text(label, Vector2(35, 101), 24, Color(GOLD if frenzy else MINT, alpha), 0, true)
	if frenzy:
		_text(tr("TR_FRENZY_NOTE"), Vector2(35, 129), 19, Color(SILVER, alpha))


## Use the campaign's cooldown icons. A brief label above them identifies a
## mutation as it fires, without adding one permanent meter per spell.
func _activations() -> void:
	var powers := _sim.trial_spells
	var edge := size.x - AbilitySquares.MARGIN_RIGHT
	var y := size.y - 182
	if powers.thread_multiplier(_sim.tick) > 1.0:
		var bonus := "%s  +%d%%" % [Words.title(&"spell_damage"), TrialSpells.THREAD_POWER]
		_text(bonus, Vector2(edge, y), 19, GOLD, 2)
		y -= 26
	if _titles.has(&"rapid_conduit"):
		for i in TrialSpells.CONDUIT_HITS:
			var p := Vector2(edge - 86 + i * 16, y - 5)
			AstralUi.diamond(
				get_canvas_item(),
				p,
				5,
				GOLD if i < powers.conduit_charge else DIM,
				GOLD if i < powers.conduit_charge else INK
			)
		y -= 22
	for id in _titles:
		var age := _sim.tick - int(powers.last_trigger.get(id, -100))
		if age < 0 or age > 70:
			continue
		var hue: Color = HUES[_sim.Ledger.MUTATIONS[id]]
		var tint := hue.lerp(GOLD, clampf(1.0 - age / 18.0, 0, 1))
		_text(_titles[id], Vector2(edge, y), 18, Color(tint, minf(1.0, (70 - age) / 20.0)), 2)
		y -= 22


func _text(
	content: String, at: Vector2, px: int, color: Color, align := 0, header := false
) -> void:
	if content.is_empty():
		return
	var font: Font = _head if header else _body
	if header:
		content = content.to_upper()
	if align != 0:
		at.x -= font.get_string_size(content, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x * align * 0.5
	at = at.round()
	draw_string_outline(font, at, content, 0, -1, px, 5, Color(INK, 0.91 * color.a))
	draw_string(font, at, content, 0, -1, px, color)
