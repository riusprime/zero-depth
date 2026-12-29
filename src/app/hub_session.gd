class_name HubSession
extends Node
## The hub while it runs. The hero walks it with the normal
## controls on the run's own World rules (HubScenario, HubDriver: a deterministic World stepped at 60 Hz, walls and
## dash and all, no combat), HubView draws it, and this node tells which station the hero stands at (HubLayout) and
## sends the interact there. Why a World and not a scene of its own: the hero's walk, dash, collision and feel are the
## run's, from the one movement code, and the World is pure and holds nothing of a run; the stations are presentation
## reading the hero's position. The hub never touches a run's save (RunSaver never sees this World) and reads the
## profile only (HubFlags).
## The stations whose panels Main owns (the Portal Machine's build pick, the Codex, the achievements) go
## out as `station_used`; the Wardrobe's and Progression Station's panels and the hub's pause menu (Esc /
## Start: Resume, Options, Main menu) are this node's own (`overlay`).
## COLLECTIBLES.md #16, W47: the Archive's shelf lights each collectible found (HubView.show_found); once
## the north gate is open (12 on the shelves) the Keystone waits on the alcove's pedestal, and walking up to it takes
## it: written to the profile at once with its Rune Fragment, its floor rune and niche light, and the hub's line says it
## was added to the Rune Archive (no toast: the hub's changes stay silent, W46).

signal station_used(id: StringName, panel: StringName)
signal options_requested
signal main_menu_requested
## A sound the hub asks Main to play (AudioDirector.play: cue, position or null, pitch).
signal cue_requested(id: StringName, pos: Variant, pitch: float)
## The hero walked down the south door's lane: Main opens the Training Room.
signal training_requested
signal trials_requested
signal archive_changed

const HallRunes := preload("res://src/application/hall_runes.gd")
const HallReveal := preload("res://src/presentation/world_view/hall_reveal.gd")
const HUB_ID := &"rune_ring"
## The light the hub is drawn in (its biome's mood and palette).
const BIOME := &"ruins"
## The stations whose panels are this node's own: the Wardrobe's (v0.9.0 RB, WardrobePanel) and the Progression
## Station's (v0.9.0 MP, ProgressionPanel).
const STAND_INS: Array[StringName] = [&"wardrobe", &"progression"]
## How near the alcove's middle (m) the hero takes the Keystone, and how long the hub's line says so.
const KEYSTONE_M := 1.6
const FOUND_LINE_TICKS := 240

var hub: HubDefinition
var layout: HubLayout
var flags: HubFlags
var driver: HubDriver
var view: HubView
var hud: HubHud
var runic: HubRunic
var ui: CanvasLayer
var player_input: PlayerInput
## The station the hero stands at now (&"": none).
var at := &""
## A panel or menu of Main's is over the hub (Main sets it), or one of this node's (`overlay`).
var held := false
var overlay: MenuPanel
## The hero is walking into the portal (the hub holds; input is ignored but for a press that skips it).
var walking := false
var reveal: HallReveal
## The content and the profile the Wardrobe reads and writes (its robe and affinity).
var repo: ContentRepository
var portal_actors := BuildPicker.PortalActors.new()
var profile: ProfileStore
## The collectibles in shelf order (the catalog's), the hub's own (the Keystone; null without one) and the
## ticks left of the line that says it was found.
var collectibles: Array[CollectibleDefinition] = []
var keystone: CollectibleDefinition
var aligned_key: CollectibleDefinition
var _prepared_for: Array = []
var _found: CollectibleDefinition
var _after_walk: Callable
var _found_ticks := 0
var _training_asked := false


## Passed to a single worker while both the driver and the 3D scene are
## absent. The worker never reads the profile or a node in the live tree.
class Preparation:
	var world: World
	var view: HubView

	func prepare(
		repo: ContentRepository,
		layout: HubLayout,
		build_id: StringName,
		states: Dictionary,
		trophies: Array[bool]
	) -> void:
		world = HubScenario.build(repo, layout, build_id)
		var biome: BiomeDefinition = repo.get_def(&"biomes", BIOME)
		view = HubView.new()
		view._assemble(layout, states, trophies, biome.mood, biome.palette)

	func _notification(what: int) -> void:
		if what == NOTIFICATION_PREDELETE and is_instance_valid(view):
			view.free()  # cancelled before the main thread took ownership


## Builds the hub from the content and the profile (read only): `stores` = [CodexStore, AchievementStore,
## CodexCatalog].
func setup(
	p_repo: ContentRepository, p_profile: ProfileStore, stores: Array, p_ui: CanvasLayer
) -> void:
	var q := ViewBuildQueue.new()
	queue_setup(q, p_repo, p_profile, stores, p_ui)
	q.run_all()
	present_returns()


## The covered game path uses the same jobs as setup(). The session and
## its descendants stay still and ignore input until all parts are wired.
func queue_setup(
	q: ViewBuildQueue,
	p_repo: ContentRepository,
	p_profile: ProfileStore,
	stores: Array,
	p_ui: CanvasLayer,
	prepare_only := false
) -> void:
	name = "Hub"
	var previous := process_mode
	process_mode = Node.PROCESS_MODE_DISABLED
	ui = p_ui
	repo = p_repo
	profile = p_profile
	hub = repo.get_def(&"hub", HUB_ID)
	flags = HubFlags.new(profile, stores[0], stores[1])
	var states := flags.states(hub)
	layout = HubLayout.new(hub, bool(states.get(&"gate_open", false)))
	var pending := Preparation.new()
	var trophies := _trophies(stores[2])
	if prepare_only:
		_prepared_for = _signature(states, trophies, stores[2])
	q.add_render(
		"hub_resources",
		pending.prepare.bind(repo, layout, Wardrobe.build_of(profile), states, trophies)
	)
	q.add("hub_view", _build_view.bind(q, pending))
	q.add("hub_profile", _display_profile.bind(stores[2]))
	if not prepare_only:
		queue_controls(q, stores, previous)


func _trophies(catalog: CodexCatalog) -> Array[bool]:
	var bosses := catalog.section_entries(&"bosses", &"bosses").map(
		func(e: Dictionary) -> StringName: return e["id"]
	)
	return flags.boss_trophies(bosses)


func _signature(states: Dictionary, trophies: Array[bool], catalog: CodexCatalog) -> Array:
	var found := CollectibleBook.found_flags(profile, catalog.collectibles)
	return [Wardrobe.build_of(profile), states, trophies, found, look()]


func matches_visit(catalog: CodexCatalog) -> bool:
	return _prepared_for == _signature(flags.states(hub), _trophies(catalog), catalog)


## Dormant behind the title. No 3D camera, HUD, input or simulation on the menu.
func park() -> void:
	view.hide()
	if view.stage.vignette != null:
		view.stage.vignette.hide()
	view.rig.camera.clear_current(false)


func resume_view() -> void:
	_prepared_for.clear()
	apply_settings(profile)
	if view.stage.vignette != null:
		view.stage.vignette.show()
	view.rig.camera.make_current()
	view.show()
	view.sync()


func queue_controls(q: ViewBuildQueue, stores: Array, previous: ProcessMode) -> void:
	q.add("hub_hud", _make_hud)
	q.add("hub_input", _controls.bind(stores, previous))


func _build_view(q: ViewBuildQueue, pending: Preparation) -> void:
	driver = HubDriver.new()
	driver.name = "HubDriver"
	driver.setup(pending.world)
	add_child(driver)
	view = pending.view
	pending.view = null
	add_child(view)
	var lighting := String(GameSettings.get_value(profile, "lighting"))
	view._install(q, driver.reader, lighting)


func _display_profile(catalog: CodexCatalog) -> void:
	view.set_look(look())  # The hero wears the Wardrobe's choice
	collectibles = catalog.collectibles  # v0.9.0 CL
	for d in collectibles:
		if d.source == &"hub_keystone":
			keystone = d
		elif d.id == &"aligned_key":
			aligned_key = d
	show_collectibles()
	apply_settings(profile)


func _make_hud() -> void:
	hud = HubHud.new()
	ui.add_child(hud)
	ui.move_child(hud, 0)


func _controls(stores: Array, previous: ProcessMode) -> void:
	player_input = PlayerInput.new(view.rig, driver.reader)
	player_input.name = "PlayerInput"
	view.add_child(player_input)
	driver.input_source = player_input.sample
	driver.ticked.connect(_on_tick)
	runic = HubRunic.new()  # The Runic Stone (was the Credits stone)
	add_child(runic)
	runic.setup(self, stores)
	runic.cue_requested.connect(cue_requested.emit)
	_on_tick()
	process_mode = previous


## The hub always uses its own lighting and silhouettes. Respect the player's lighting quality.
func apply_settings(profile: ProfileStore) -> void:
	view.stage.set_lighting(GameSettings.get_value(profile, "lighting"))


func _on_tick() -> void:
	view.sync()
	at = layout.station_at(driver.reader.player_pos())
	view.focus(at)
	var keys := runic.keys(at, layout.keys_of(at))
	var pos := driver.reader.player_pos()
	if at == &"" and layout.near_training_door(pos):  # The door's name, no press (walk in)
		keys = [hub.training_name_key, &""]
	if layout.in_training_door(pos) and not _training_asked and not (held or overlay != null):
		_training_asked = true
		training_requested.emit()
	var near := _at_pedestal()
	if near and view.keystone_shown():
		_take_keystone()
	runic.tick(at, near)
	if _found_ticks > 0:
		_found_ticks -= 1
		keys = [_found.name_key, CollectibleBook.HEADER_KEY]
	elif near and pedestal_ready():
		keys = [&"HUB_EMPTY_PEDESTAL", &"HUB_KNOCK"]
	elif near and trials_ready():
		keys = [&"TR_TITLE", &"TR_ENTER"]
	hud.show_station(keys[0], keys[1], driver.reader)


## The shelf's niches, the floor runes (one per collectible found) and the Keystone, from the profile.
func show_collectibles() -> void:
	var colors: Array[Color] = []
	for d in collectibles:
		colors.append(d.color)
	var found := CollectibleBook.found_flags(profile, collectibles)
	view.show_found(found, colors)
	var lit: Array = flags.states(hub).get(&"runes", [])
	if hub.rune_flag == "count:collectibles:%d":
		var count := found.count(true)
		for i in lit.size():
			lit[i] = i < count
	view.set_runes(lit)
	var waits := (
		keystone != null and layout.gate_open and not CollectibleBook.found(profile, keystone.id)
	)
	view.set_keystone(waits, keystone.color if keystone != null else HubProps.BLUE)


func _at_pedestal() -> bool:
	if not layout.gate_open:
		return false
	var mid := HubLayout.to_sim(hub.alcove_at)
	return Kin.length(driver.reader.player_pos() - mid) <= KEYSTONE_M


func pedestal_ready() -> bool:
	return (
		layout.gate_open
		and keystone != null
		and aligned_key != null
		and CollectibleBook.found(profile, keystone.id)
		and not CollectibleBook.found(profile, aligned_key.id)
	)


## Keep the third knock and its reward distinct from entering. An old key works too.
func trials_ready() -> bool:
	return (
		layout.gate_open
		and aligned_key != null
		and CollectibleBook.found(profile, aligned_key.id)
		and _found_ticks == 0
	)


## Both hall finds use the same archive, currency and completion checks as run finds.
func _bank_find(def: CollectibleDefinition) -> void:
	if not CollectibleBook.record(profile, def.id):
		return
	HallRunes.record(profile, collectibles, def.id, false)
	var rules := MetaProgress.definition(repo)
	MetaProgress.bank(profile, rules.collectible if rules != null else 0)
	_found = def
	_found_ticks = FOUND_LINE_TICKS
	show_collectibles()
	archive_changed.emit()
	profile.save_file()


func _take_keystone() -> void:
	var g := view.keystone
	view.keystone = null
	if g is CollectibleLooks:
		(g as CollectibleLooks).vanish()
	_bank_find(keystone)


## Called only for a real visit, after building or resuming a parked hall. A title
## preload, teardown or interrupted visit must not consume any outstanding discovery.
func present_returns(cover: LoadingCover = null) -> void:
	if reveal != null:
		return
	var batch := HallRunes.pending(profile, collectibles, view.runes.size())
	if batch.is_empty():
		set_process(false)
		return
	reveal = HallReveal.new()
	reveal.struck.connect(_rune_note)
	reveal.begin(view, hud, batch, cover)
	_sync_hold()
	set_process(true)


func _rune_note(_id: StringName, _slot: int, pitch: float) -> void:
	cue_requested.emit(&"shard_collect", null, pitch)


func _process(delta: float) -> void:
	if reveal != null and not held and overlay == null and reveal.advance(delta):
		finish_reveal()


func finish_reveal() -> void:
	if reveal == null:
		return
	reveal.finish()
	HallRunes.acknowledge(profile, reveal.batch)
	reveal = null
	set_process(false)
	_sync_hold()


func _unhandled_input(event: InputEvent) -> void:
	if reveal != null and not held and overlay == null:
		get_viewport().set_input_as_handled()
		var confirm := event.is_action_pressed(&"interact") or event.is_action_pressed(&"ui_accept")
		var click: bool = (
			event is InputEventMouseButton
			and event.pressed
			and event.button_index == MOUSE_BUTTON_LEFT
		)
		if confirm or click or event.is_action_pressed(&"pause"):
			finish_reveal()
		return
	if walking:  # Every input is the walk's; a press of interact or accept skips it
		get_viewport().set_input_as_handled()
		if event.is_action_pressed(&"interact") or event.is_action_pressed(&"ui_accept"):
			view.finish_walk()
		return
	if held or overlay != null:
		return
	if event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		open_pause()
	elif event.is_action_pressed(&"interact") and _at_pedestal() and pedestal_ready():
		get_viewport().set_input_as_handled()
		_found_ticks = 0
		if runic.knock():
			_bank_find(aligned_key)
	elif event.is_action_pressed(&"interact") and _at_pedestal() and trials_ready():
		get_viewport().set_input_as_handled()
		trials_requested.emit()
	elif at != &"" and event.is_action_pressed(&"interact"):
		get_viewport().set_input_as_handled()
		var panel := layout.panel_of(at)
		if at == HubRunic.STATION:
			runic.press()  # The stone speaks (or hums) in the hub; no panel
		elif at in STAND_INS:
			_open_stand_in(at)
		else:
			station_used.emit(at, panel)


## the weapon is picked; `before` (Main's: the build pick closes) runs, the hero walks up the machine's steps and
## through its ring (HubView.walk_into_portal, about 2-3 s, a press skips it), then `done` (Main's: the run's load
## behind the cover, as before). The hub holds through it all (the World doesn't step). Returns the walk's length (s).
func walk_into_portal(done: Callable, before: Callable = Callable()) -> float:
	walking = true
	_after_walk = done
	_sync_hold()
	if before.is_valid():
		before.call()
	view.walk_finished.connect(func() -> void: _after_walk.call(), CONNECT_ONE_SHOT)
	return view.walk_into_portal()


## Main's panel or menu over the hub (true) or gone; the hero holds while anything is over it.
func set_held(on: bool) -> void:
	held = on
	_sync_hold()


## The hub's pause menu: Resume, Options (Main's; its Back reopens this), Main menu.
func open_pause() -> void:
	var m := HubPauseMenu.new()
	m.resume_pressed.connect(close_overlay)
	m.options_pressed.connect(
		func() -> void:
			close_overlay()
			options_requested.emit()
	)
	m.main_menu_pressed.connect(func() -> void: main_menu_requested.emit())
	_show_overlay(m)


## The hero's look from the profile's Wardrobe choice (Wardrobe.look).
func look() -> Dictionary:
	return Wardrobe.look(
		repo, Wardrobe.worn_robe(repo, profile), Wardrobe.chosen_affinity(repo, profile)
	)


## The look of robe `id` with `affinity` (the Wardrobe's preview, worn or not).
func _robe_look(id: StringName, affinity: StringName) -> Dictionary:
	return Wardrobe.look(repo, repo.get_def(&"robe", id), affinity)


## The Wardrobe's panel; each equip is worn at once and kept in the profile (written when it closes). Its stage
## previews each robe with the look the run would give it.
func open_wardrobe() -> void:
	var robes := Wardrobe.robes(repo)
	var shows: Array = []
	for r: RobeDefinition in robes:
		shows.append(Wardrobe.showcase(profile, r))
	var p := WardrobePanel.new(
		robes,
		shows,
		Wardrobe.worn_robe(repo, profile).id,
		Wardrobe.affinities(repo),
		Wardrobe.chosen_affinity(repo, profile)
	)
	p.look_of = _robe_look
	p.picked.connect(
		func(robe: StringName, affinity: StringName) -> void:
			Wardrobe.set_robe(profile, robe)
			Wardrobe.set_affinity(profile, affinity)
			view.set_look(look())
	)
	p.back_pressed.connect(
		func() -> void:
			profile.save_file()
			close_overlay()
	)
	_show_overlay(p)


## The Progression Station's panel: the robes Rune Fragments buy (MetaProgress.buy_robe, which calls
## Wardrobe.unlock_robe); each buy is written to the profile at once. A bought robe is then worn at the Wardrobe.
## Every row shows its price now (MetaProgress.price_of); buying the "???" robe reveals its name.
func open_progression() -> void:
	var wares := MetaProgress.wares(repo)
	var p := ProgressionPanel.new(
		wares,
		_owned(wares),
		MetaProgress.fragments(profile),
		MetaProgress.portal_travelled(profile),
		_prices(wares)
	)
	p.buy_requested.connect(
		func(id: StringName) -> void:
			var def: RobeDefinition = repo.get_def(&"robe", id)
			if def == null:
				return
			var masked := Wardrobe.shown_name(profile, def)
			if Wardrobe.robe_unlocked(profile, def):
				p.show_status(&"PROGRESSION_ALREADY", String(def.name_key))
			elif MetaProgress.buy_robe(repo, profile, def):
				profile.save_file()
				p.show_state(
					_owned(wares),
					MetaProgress.fragments(profile),
					MetaProgress.portal_travelled(profile),
					_prices(wares)
				)
				var key := &"PROGRESSION_REVEALED" if def.hidden else &"PROGRESSION_BOUGHT"
				p.show_status(key, String(def.name_key))
			else:
				p.show_status(&"PROGRESSION_SHORT", String(masked))
	)
	p.back_pressed.connect(close_overlay)
	_show_overlay(p)


func _owned(wares: Array) -> Array[bool]:
	var out: Array[bool] = []
	for r: RobeDefinition in wares:
		out.append(Wardrobe.robe_unlocked(profile, r))
	return out


## Each ware's price now (MetaProgress.price_of).
func _prices(wares: Array) -> Array[int]:
	var out: Array[int] = []
	for r: RobeDefinition in wares:
		out.append(MetaProgress.price_of(repo, profile, r))
	return out


## The own panel of a station this node handles (the Wardrobe, the Progression Station).
func _open_stand_in(id: StringName) -> void:
	if id == &"wardrobe":
		open_wardrobe()
	elif id == &"progression":
		open_progression()


func _show_overlay(m: MenuPanel) -> void:
	close_overlay()
	overlay = m
	ui.add_child(m)
	m.focus_first()
	_sync_hold()


func close_overlay() -> void:
	if overlay != null:
		overlay.queue_free()
		overlay = null
	_sync_hold()


func _sync_hold() -> void:
	var on := held or overlay != null or walking
	driver.paused = on or reveal != null
	driver.latch.drop_presses()
	hud.visible = not on


## Frees what the hub put on the UI layer with it.
func _exit_tree() -> void:
	for n: Node in [hud, overlay]:
		if n != null and is_instance_valid(n):
			n.queue_free()
