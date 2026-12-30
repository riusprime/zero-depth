class_name BuildPicker
extends Control
## The portal shows a lineup of live actors. The two-weapon sandbox retains its
## original screen ("pick at start, have a two card screen with a cool animation of appearing that
## shows both"): one BuildCard per BuildDefinition (Blade, then Gun), staggered in (each rises and fades in), under
## the title. The last pick has focus.
## The title sits on a carved stone plaque with a glowing groove, the cards are
## stone tablets (BuildCard); behind them the menus' ember backdrop (MenuBackdrop). (v0.6.1 R2b's crystal
## title plaque and frames are retired.)
## v0.10.5 W3-O20 (owner 2026-11-04 night: "remake every single UI element into this new style even the main menu";
## Astral): the screen is Astral: the menus' Astral theme (AstralMenu), Astral's own night behind (MenuBackdrop.astral),
## the title in letter-spaced Cinzel over a fading hairline with a star (no plaque), the cards Astral cards (BuildCard),
## the key hint in Astral's grey and Back a slim lozenge plate (AstralButton PLATE).
## - Mouse: hover focuses a card, a click picks it.
## - Keyboard: Left/Right move the focus, Enter picks, Esc goes back.
## - Pad: d-pad or left stick move the focus, A (Cross) picks, B (Circle) goes back.
## It only reports the choice (`picked`); the app starts the run with it.

signal picked(id: StringName)
signal back_pressed

const Lineup := preload("character_lineup.gd")
const STAGGER_S := 0.16
const FIRST_DELAY_S := 0.12
const TITLE_S := 0.45
## The title's type size (px), and the room it has (W3-O20: no plaque drawn); it fits en and es (test_plaques.gd).
const TITLE_FONT := 40
const TITLE_PLAQUE := Vector2(760, 96)
## The hairline under the title (px each way from its star).
const TITLE_RULE := 210.0


## A hall visit prepares the four models without connecting live viewports
## or touching the profile. Wardrobe and locks are applied when the portal opens.
class PortalActors:
	extends RefCounted
	var rigs := {}
	var portraits := {}

	func prepare() -> void:
		for i in RobePreview.Heroes.LINEUP.size():
			var actor: PlayerAvatar = RobePreview.Heroes.LINEUP[i].new()
			actor.sets_energy = false
			actor.setup()
			rigs[i] = actor
		MenuBackdrop.warm()
		for character: Array in Lineup.INFO:
			for ability: Array in character:
				AstralCardArt.icon(ability[1])

	# Viewports belong to the render thread's owner. Create one per slice.
	func stage(i: int) -> void:
		var portrait := Lineup.Figure.new()
		portrait.install(rigs[i])
		rigs.erase(i)
		portraits[i] = portrait

	## Draw each portrait once under the first title, using the same
	## lighting, silhouette, camera and render target as the real menu.
	func rehearse(
		q: ViewBuildQueue, host: Node, builds: Array, locks: Dictionary, outfit: Dictionary
	) -> void:
		for def: BuildDefinition in builds:
			var kind := kind_of(def)
			var figure: Lineup.Figure = portraits[kind]
			figure.size = Lineup.Figure.STAGE_SIZE
			figure.present(kind, outfit, locks.has(def.id), BuildCard.accent(kind))
			host.add_child(figure)
		q.add_next_graphics("portrait_surfaces")
		for figure: Lineup.Figure in portraits.values():
			q.add_next_draw("portrait_draw", figure.show, true)
		q.add_next_graphics("portrait_specializations")
		for figure: Lineup.Figure in portraits.values():
			q.add_next("portrait_park", host.remove_child.bind(figure))

	static func kind_of(def: BuildDefinition) -> int:
		return 2 if def.id == &"summoner" else (3 if def.id == &"engineer" else int(def.weapon))

	func take(i: int) -> Lineup.Figure:
		var portrait: Lineup.Figure = portraits.get(i)
		portraits.erase(i)
		return portrait

	func store(menu: BuildPicker) -> void:
		menu.process_mode = Node.PROCESS_MODE_DISABLED
		menu.hide()
		for card in menu.cards:
			if card is Lineup.Spot:
				var spot := card as Lineup.Spot
				spot.remove_child(spot.figure)
				portraits[spot.weapon] = spot.figure

	func _notification(what: int) -> void:
		if what == NOTIFICATION_PREDELETE:
			for actor: PlayerAvatar in rigs.values():
				actor.free()
			for portrait: Lineup.Figure in portraits.values():
				if is_instance_valid(portrait):
					portrait.free()


var cards: Array[BuildCard] = []
var _ids: Array[StringName] = []
var _focus_index := 0
var _title := Label.new()
var _plaque := PanelContainer.new()
var _hint := Label.new()
var _back := AstralButton.new(AstralButton.Kind.PLATE, 260.0)
var _t := 0.0
var _backdrop := MenuBackdrop.new()  # From the main menu, so its own scene (W3-O20: Astral's)


## `locked`: {build id: condition tr key} for the builds shown padlocked (the Blade); a pick of one does
## nothing but flash its padlock. The Playground (a dev tool) passes none.
func _init(
	builds: Array,
	last_id: StringName,
	locked: Dictionary = {},
	outfit: Dictionary = {},
	prepared: PortalActors = null
) -> void:
	name = "BuildPicker"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	AstralMenu.apply(self)
	_backdrop.own_scene = true
	_backdrop.astral = true
	add_child(_backdrop)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(centre)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 22)
	centre.add_child(col)
	_plaque.name = "TitlePlaque"
	_plaque.custom_minimum_size = TITLE_PLAQUE
	_plaque.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_plaque.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plaque.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	col.add_child(_plaque)
	_title.name = "Title"
	_title.text = "UI_CHOOSE_CHARACTER" if builds.size() > 2 else "UI_CHOOSE_BUILD"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	AstralUi.title(_title, TITLE_FONT)
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var head := VBoxContainer.new()
	head.name = "Head"
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_theme_constant_override("separation", 2)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plaque.add_child(head)
	head.add_child(_title)
	var rule := AstralChrome.Rule.new(TITLE_RULE)
	rule.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	head.add_child(rule)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 24 if builds.size() > 2 else 64)
	col.add_child(row)
	var lineup := Lineup.new(outfit) if builds.size() > 2 else null
	var k := 0
	for def: BuildDefinition in builds:
		var c: BuildCard
		var lag := FIRST_DELAY_S + STAGGER_S * k
		if lineup:
			var kind := PortalActors.kind_of(def)
			var portrait := prepared.take(kind) if prepared else null
			c = lineup.stand(kind, def, lag, locked.get(def.id, &""), portrait)
		else:
			c = BuildCard.new(def.weapon, def.name_key, def.desc_key, def.damage_permille, lag)
		c.name = String(def.id).capitalize()
		c.taken_permille = def.damage_taken_permille  # v0.8.0 N1
		var id := def.id
		c.locked_key = StringName(locked.get(id, &""))
		if c.is_locked():
			c.set_meta(GameCursor.META_INVALID, true)  # The cursor shows INVALID over it
		c.pressed.connect(
			func() -> void:
				if c.is_locked():
					c.deny()
				else:
					picked.emit(id)
		)
		row.add_child(c)
		cards.append(c)
		_ids.append(id)
		if id == last_id:
			_focus_index = k
		k += 1
	for i in cards.size():
		var c := cards[i]
		c.focus_neighbor_left = c.get_path_to(cards[maxi(0, i - 1)])
		c.focus_neighbor_right = c.get_path_to(cards[mini(cards.size() - 1, i + 1)])
		c.focus_neighbor_top = c.get_path_to(c)
	if lineup:
		col.add_child(lineup)
	_hint.text = "BUILD_HINT"
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	AstralMenu.body(_hint, AstralMenu.NOTE_SIZE, AstralUi.HINT)
	col.add_child(_hint)
	_back.text = "UI_BACK"
	_back.name = "Back"
	_back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_back.pressed.connect(func() -> void: back_pressed.emit())
	if lineup:
		var actions := HBoxContainer.new()
		actions.alignment = BoxContainer.ALIGNMENT_CENTER
		actions.add_theme_constant_override("separation", 24)
		col.add_child(actions)
		actions.add_child(_back)
		actions.add_child(lineup.select)
	else:
		col.add_child(_back)


func show_challenge(id: StringName) -> void:
	_title.text = "CHALLENGE_" + String(id).to_upper()
	_hint.text = "CHALLENGE_HERO"


func _ready() -> void:
	for c in cards:
		c.focus_neighbor_bottom = c.get_path_to(_back)
	if not cards.is_empty():
		_back.focus_neighbor_top = _back.get_path_to(cards[_focus_index])
	if HudStyle.reduced_motion:  # Accessibility pass: reduced motion shows the cards in place
		settle()


func focus_first() -> void:
	if not cards.is_empty():
		cards[_focus_index].grab_focus()


## The id of the focused card (&"" when none has focus).
func focused_id() -> StringName:
	for i in cards.size():
		if cards[i].has_focus():
			return _ids[i]
	return &""


## Ends the appear animation at once (screenshots).
func settle() -> void:
	seek(TITLE_S + 2.0)


## Sets the animation clock of the title, the backdrop and every card (the screenshot tool scrubs with it).
func seek(t: float) -> void:
	_t = t
	for c in cards:
		c.seek(t)
	_animate()


func _process(delta: float) -> void:
	_t += delta
	_animate()


func _animate() -> void:
	# The hint and Back fade in once the last card has landed.
	var last := FIRST_DELAY_S + STAGGER_S * maxi(0, cards.size() - 1) + BuildCard.APPEAR_S
	var a := clampf((_t - last) / 0.25, 0.0, 1.0)
	_hint.modulate.a = a
	_back.modulate.a = a
	# The title plaque fades in.
	_plaque.modulate.a = clampf(_t / TITLE_S, 0.0, 1.0)


## The title label (tests).
func title_label() -> Label:
	return _title


## The title's box (tests; it draws nothing, the title and its rule sit in it).
func title_plaque() -> PanelContainer:
	return _plaque


func _unhandled_input(event: InputEvent) -> void:
	if (
		event.is_action_pressed(&"ui_cancel")
		or (
			event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_B
		)
	):
		get_viewport().set_input_as_handled()
		back_pressed.emit()
