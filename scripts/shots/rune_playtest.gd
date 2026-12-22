extends SceneTree
## Standalone Keeper run for comparing Rune Explosion effects.
## Godot --path . -s res://scripts/shots/rune_playtest.gd
## 0 = original. 1–4 select a look. D-pad left/right cycles through all five.

const SEED := 17431


class BurstPreview:
	extends Main

	const NAMES := ["Original", "Sealbreak", "Riftglass", "Eclipse", "Stormcall"]
	const RUNE := &"gun_rune_explosion"

	var selected: int = RuneExplosionView.Look.ECLIPSE
	var _caption: Label
	var _fade: Tween

	## Install the real card before Main snapshots the starting room.
	## Continues and later floors use the build that the player carried in.
	func _floor_nodes(plan: FloorPlan, staged := false) -> Dictionary:
		if plan.mode == FloorPlan.Mode.NEW_RUN and plan.build_id == &"gun":
			var w := plan.world
			for i in w.item_tables.size():
				if w.item_tables[i].id == RUNE:
					if not w.items_owned.has(i):
						BuildSlots.take(w, i)
					break
			if not RuneExplosion.active(w):
				push_error("The Rune Explosion card could not be equipped.")
				get_tree().quit(1)
		return super._floor_nodes(plan, staged)

	func _floor_live(nodes: Dictionary) -> void:
		super._floor_live(nodes)
		view.runes.set(&"look", selected)
		_caption = Label.new()
		_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_caption.set_anchors_preset(Control.PRESET_CENTER_TOP)
		_caption.position = Vector2(-325, 86)
		_caption.size = Vector2(650, 32)
		AstralUi.body(_caption, 20, Color("#efdffd"))
		_caption.add_theme_constant_override("outline_size", 6)
		_hud.add_child(_caption)
		if driver.reader.rune_active():
			_announce(true)

	func _input(event: InputEvent) -> void:
		if not event.is_pressed() or event.is_echo() or loads.busy():
			return
		var next := -1
		if event is InputEventKey:
			var key: Key = event.physical_keycode if event.physical_keycode else event.keycode
			if key >= KEY_0 and key <= KEY_4:
				next = key - KEY_0
			elif key >= KEY_KP_0 and key <= KEY_KP_4:
				next = key - KEY_KP_0
		elif event is InputEventJoypadButton:
			if event.button_index == JOY_BUTTON_DPAD_LEFT:
				next = posmod(selected - 1, NAMES.size())
			elif event.button_index == JOY_BUTTON_DPAD_RIGHT:
				next = (selected + 1) % NAMES.size()
		if next < 0 or driver == null or driver.paused or run == null:
			return
		# Number keys and D-pad navigation still belong to reward cards and menus.
		var r := driver.reader
		if (
			r.outcome() != 0
			or r.choosing()
			or r.swapping()
			or r.event_open()
			or r.shop_open()
			or r.constellation_open()
			or not r.rune_active()
		):
			return
		get_viewport().set_input_as_handled()
		selected = next
		view.runes.set(&"look", selected)
		_announce()

	func _announce(first := false) -> void:
		if _fade != null and _fade.is_valid():
			_fade.kill()
		_caption.text = "%d   %s" % [selected, NAMES[selected]]
		if first:
			_caption.text += "     ·     0–4   /   D-pad left or right"
		_caption.modulate.a = 1.0
		_fade = _caption.create_tween()
		_fade.tween_interval(8.0 if first else 1.7)
		_fade.tween_property(_caption, "modulate:a", 0.0, 0.3)


func _initialize() -> void:
	var profile := ProfileStore.new("")
	FloorPlan.Roster.remember(profile, &"gun")
	Wardrobe.set_robe(profile, Wardrobe.DEFAULT_ROBE)
	ProfileStore.use_shared(profile)
	RunSaveStore.use_shared(RunSaveStore.new(""))
	Main.fixed_seed = SEED
	_start.call_deferred()


func _start() -> void:
	var session := BurstPreview.new()
	root.add_child(session)
	current_scene = session
	root.title = "Zero Depth  /  Rune Explosion  /  0–4 or D-pad left and right"
	if session.profile == null:
		quit(1)
		return
	await session.loads.behind(self, session.ui, session._covered_start, Main.FADE_SECONDS)
	if DisplayServer.get_name() == "headless":
		var ok := await _check(session)
		session.queue_free()
		await process_frame
		quit(0 if ok else 1)


## Headless only. Exercise the live input route as well as the actual card.
func _check(session: BurstPreview) -> bool:
	if not session.is_playing():
		return false
	var reader := session.driver.reader
	for i in 600:
		if not reader.arriving():
			break
		await physics_frame
	var switched := session.selected == RuneExplosionView.Look.ECLIPSE
	var applied: bool = session.view.runes.get(&"look") == 1
	for i in 5:
		var key := InputEventKey.new()
		key.physical_keycode = KEY_0 + i
		key.pressed = true
		root.push_input(key)
		switched = switched and session.selected == i
		applied = applied and session.view.runes.get(&"look") == i
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_DPAD_RIGHT
	pad.pressed = true
	root.push_input(pad)
	switched = switched and session.selected == 0
	applied = applied and session.view.runes.get(&"look") == 0
	pad.button_index = JOY_BUTTON_DPAD_LEFT
	root.push_input(pad)
	switched = switched and session.selected == 4
	applied = applied and session.view.runes.get(&"look") == 4
	var start := reader.player_pos()
	var shoot := InputEventMouseButton.new()
	shoot.button_index = MOUSE_BUTTON_RIGHT
	shoot.pressed = true
	Input.parse_input_event(shoot)
	var stick := InputEventJoypadMotion.new()
	stick.axis = JOY_AXIS_LEFT_X
	stick.axis_value = 1.0
	Input.parse_input_event(stick)
	var burst := false
	for i in 50:
		await physics_frame
		burst = burst or not reader.rune_bursts().is_empty()
	stick.axis_value = 0.0
	Input.parse_input_event(stick)
	shoot.pressed = false
	Input.parse_input_event(shoot)
	var moved := start != reader.player_pos()
	print(
		"Rune lab  equipped=",
		reader.rune_active(),
		" switched=",
		switched,
		" applied=",
		applied,
		" movement=",
		moved,
		" burst=",
		burst
	)
	return switched and applied and moved and burst and reader.rune_active()
