extends Control
## One stage shared by four actors. A single detail strip follows focus.
## The two-weapon sandbox keeps its own original picker.

const Figure := preload("roster_figure.gd")
const INFO := [
	[
		[&"primary", &"combo_sword", &"ABILITY_COMBO_SWORD", &"ROSTER_SLASH"],
		[&"skill", &"lunge_step", &"SKILL_LUNGE_CLEAVE", &"ROSTER_LUNGE"]
	],
	[
		[&"shoot", &"pulse_gun", &"ABILITY_PULSE_GUN", &"ROSTER_SHOOT"],
		[&"skill", &"gun_backfire", &"SKILL_SCATTER_BLAST", &"ROSTER_BLAST"]
	],
	[
		[&"primary", &"summoner", &"HERO_SUMMONER_BASE", &"HERO_SUMMONER_BASE_DESC"],
		[&"skill", &"decoy", &"ROSTER_DECOY", &"ROSTER_DECOY_DESC"],
		[&"interact", &"recall", &"HERO_RECALL", &"ROSTER_RECALL_DESC"]
	],
	[
		[&"primary", &"engineer", &"HERO_ENGINEER_BASE", &"HERO_ENGINEER_BASE_DESC"],
		[&"skill", &"engineer_barrier", &"ROSTER_BARRIER", &"ROSTER_BARRIER_DESC"],
		[&"interact", &"engineer_bomb", &"ROSTER_CELL", &"ROSTER_CELL_DESC"]
	]
]


class Spot:
	extends BuildCard
	var figure: Figure
	var chosen := false

	func _init(
		kind: int,
		definition: BuildDefinition,
		lag: float,
		outfit: Dictionary,
		lock: StringName,
		portrait: Figure
	) -> void:
		super(kind, definition.name_key, definition.desc_key, definition.damage_permille, lag)
		locked_key = lock
		custom_minimum_size = Vector2(394, 466)
		figure = portrait if portrait != null else Figure.new()
		figure.present(weapon, outfit, is_locked(), accent(weapon))
		figure.position = Vector2(0, 0)
		figure.size = Figure.STAGE_SIZE
		add_child(figure)
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	func highlight(on: bool) -> void:
		if on and not chosen and not is_locked() and not HudStyle.reduced_motion:
			if figure.avatar.has_method("play_flourish"):
				figure.avatar.call("play_flourish")
		chosen = on
		figure.selected = on
		queue_redraw()

	func _process(delta: float) -> void:
		super(delta)
		if not figure.visible and _t + 0.04 >= delay:
			figure.show()

	func _draw() -> void:
		var t := smoothstep(0.0, 1.0, appear())
		var ink := Color("#d6dbed") if not is_locked() else Color("#8793b5")
		var col := accent(weapon) if chosen else ink
		var title := tr(title_key)
		var font := name_font()
		var px := 30
		var w := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var x := roundf((size.x - w) * 0.5)
		modulate.a = t
		figure.position.y = (1.0 - t) * 26.0
		draw_string(font, Vector2(x, 442.0), title, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)
		if is_locked():
			padlock(self, Vector2(x - 30, 426), col.lerp(HudStyle.A_WARN, _deny), 0.43)
		if chosen:
			AstralChrome.rule(self, size.x * 0.5, 459, 139, col, 9)
			AstralChrome.star4(self, Vector2(size.x * 0.5, 459), 5.0, col)


var focus: Spot
var pad := false
var select := AstralButton.new(AstralButton.Kind.PLATE, 410)
var _outfit: Dictionary


func _init(outfit: Dictionary) -> void:
	_outfit = outfit
	pad = not Input.get_connected_joypads().is_empty()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(1570, 225)
	select.name = "Confirm"
	select.pressed.connect(func() -> void: focus.pressed.emit())


func stand(
	kind: int, definition: BuildDefinition, lag: float, lock: StringName, portrait: Figure = null
) -> BuildCard:
	var spot := Spot.new(kind, definition, lag, _outfit, lock, portrait)
	spot.focus_entered.connect(_choose.bind(spot))
	return spot


func _choose(spot: Spot) -> void:
	if focus and focus != spot:
		focus.highlight(false)
	focus = spot
	focus.highlight(true)
	select.text = "ROSTER_ENTER"
	select.visible = not spot.is_locked()
	select.focus_neighbor_top = select.get_path_to(spot)
	queue_redraw()


func _input(event: InputEvent) -> void:
	var device := AbilitySquares.pad_after(event, pad)
	if device != pad:
		pad = device
		queue_redraw()


func _draw() -> void:
	if focus == null:
		return
	var k := focus.weapon
	var col := BuildCard.accent(k)
	var cx := size.x * 0.5
	var body := AstralMenu.sans(false)
	var bold := AstralMenu.sans(true)
	var intro := tr("ROSTER_" + String(focus.name).to_upper())
	draw_string(
		body, Vector2(0, 32), intro, HORIZONTAL_ALIGNMENT_CENTER, size.x, 23, Color("#c1cce3")
	)
	var list: Array = INFO[k]
	var span := 480.0 if list.size() == 3 else 526.0
	var left := cx - span * list.size() * 0.5
	for i in list.size():
		var a: Array = list[i]
		var at := Vector2(left + span * i + 20, 98.0)
		var key := AbilitySquares.glyph_text(a[0], pad)
		var head := "[%s]   %s" % [key, tr(a[2])]
		var icon := at + Vector2(35, 10)
		draw_arc(icon, 34, 0, TAU, 64, Color(col, 0.54), 1.2, true)
		draw_texture_rect(
			AstralCardArt.icon(a[1]), Rect2(icon - Vector2.ONE * 31, Vector2.ONE * 62), false
		)
		at.x += 85.0
		var width := span - 129.0
		draw_string(bold, at, head, HORIZONTAL_ALIGNMENT_LEFT, width, 20, col)
		var desc := tr(a[3])
		var px := TextFit.fit_size(body, desc, width, 56, [19, 18, 17], 2)
		draw_multiline_string(
			body,
			at + Vector2(0, 28),
			desc,
			HORIZONTAL_ALIGNMENT_LEFT,
			width,
			px,
			2,
			Color("#adb9d2")
		)
		if i > 0:
			AstralChrome.vline(self, at.x - 109, 77, 142, Color("#343f62"))
	AstralChrome.rule(self, cx, 181, 510, Color("#515d81"), 12)
	AstralChrome.star4(self, Vector2(cx, 181), 7.0, col)
	if focus.is_locked():
		draw_string(
			bold,
			Vector2(0, 224),
			tr(focus.locked_key),
			HORIZONTAL_ALIGNMENT_CENTER,
			size.x,
			21,
			Color("#f1ce96")
		)
