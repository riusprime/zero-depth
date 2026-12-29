extends RefCounted
## Keep the floor private until the handoff. Its temporary scene objects use
## the main thread in small jobs so they can be released safely between draws.
## File reads, icon generation and placement math can still overlap rendering.

const FloorPrograms := preload("res://src/presentation/world_view/floor_programs.gd")

var _view: WorldViewRoot
var _hud: Hud
var _fixtures: Main.CharacterFlow.Fixtures
var _biome: BiomeDefinition
var _reader: WorldReader
var _outfit: Dictionary
var _hero: StringName
var _lines: RunicLinesDefinition
var _lighting: String


func schedule(main: Main, plan: FloorPlan, driver: SimDriver, staged: bool) -> Dictionary:
	_biome = plan.biome
	_reader = driver.reader
	_outfit = Wardrobe.hero_look(plan.repo, main.profile, main.run.affinity)
	_hero = main.run.build_id
	_lines = plan.repo.get_def(&"runic_lines", &"main") as RunicLinesDefinition
	_lighting = GameSettings.get_value(main.profile, "lighting")
	var q := ViewBuildQueue.new()
	var nodes := {"plan": plan, "driver": driver, "queue": q, "biome": _biome}
	if staged:
		nodes["assembly"] = self  # Bound methods keep a weak reference to their target.
		var first := FloorPrograms.pending()
		if first:
			q.add_render("floor_assets", _warm_assets)
			q.add("prime_effects", FloorPrograms.queue.bind(q))
		q.add("floor_parts", _parts.bind(q, first))
		q.add("floor_pools", _plan_pools.bind(main, nodes, plan.world))
	else:
		_make_view()
		_mount(main, nodes, false)
	return nodes


## Fill only the caches read by the first group of constructors. The
## serialized worker finishes before the view builds any of the pieces.
static func _warm_assets() -> void:
	BossStrikeMeshes.warm_textures()
	for key: String in ["fx_trails", "fx_rail_streak", "fx_beam_impact", "fx_aim_lines"]:
		FxTextures.get_tex(key)
	StoneSpikeViews.spike_mesh()
	# Six shared 64px icons. Compute the coverage here once, before the
	# view is allowed to read any of these textures, even on a later floor.
	for kind: int in DoorRuneViews.ICONS:
		DoorRuneViews.glyph(kind)
	for spec: Array in FireballViews.TEX_CORES.values():
		FxTextures.get_tex(spec[0])
	for id: StringName in [&"siege_cart", &"war_banner", &"hour_clock"]:
		BossPieceModels.get_piece(id)
	BossSignatureViews.javelin_mesh()


## Break up the first view's constructors and crack meshes. The next view
## takes these same objects, so the cover can draw without rebuilding them.
static func _parts(q: ViewBuildQueue, first: bool) -> void:
	if WorldViewRoot.prebuild(1.0 if first else 3.0):
		return
	if first:
		q.add_next_draw("floor_parts", _parts.bind(q, first))
	else:
		q.add_next("floor_parts", _parts.bind(q, first))


func _make_view() -> void:
	_view = WorldViewRoot.new()
	_view.name = "WorldView"
	_view.stage.prop_style = _biome.id
	_view.stage.mood = ArtLayers.mood_for(_biome.id, _biome.mood)
	_view.stage.look = _biome.look
	if _biome.look != null:
		_view.actors.enemy_tint = _biome.look.enemy_tint
	_view.actors.hero_look = _outfit
	Main.CharacterFlow.rig(_view, _hero)
	_view.heart_lines = _lines
	_view.stage.lighting = _lighting
	_view.process_mode = Node.PROCESS_MODE_DISABLED
	_view.visible = false


func _plan_pools(main: Main, nodes: Dictionary, world: World) -> void:
	_make_view()
	var q: ViewBuildQueue = nodes["queue"]
	var dress: ViewBuildQueue.AssetJob
	var limit: int = ProjectSettings.get_setting("threading/worker_pool/max_threads", -1)
	if OS.get_processor_count() >= 4 and (limit < 0 or limit >= 3):
		dress = _view.stage.start_dress(_reader)
	# Expanding the ordinary job list preserves setup order and lets the cover
	# draw between pools. Never run this entire list inside a loader thread.
	_view.queue_pools(q, _reader, _biome.palette)
	q.add("floor_hero", _prepare_hero.bind(world))
	q.add("floor_hud", _prepare_hud)
	q.add_render("floor_icons", _icons.bind(main.loads.skip_icons))
	if dress != null:
		q.add_started_worker("floor_dress", dress)
	q.add("attach", _mount.bind(main, nodes, true))


func _prepare_hero(world: World) -> void:
	_view.actors.prepare_hero(_view.reader)
	_fixtures = Main.CharacterFlow.prepare(_view, world, _reader.actor_id(0))


func _prepare_hud() -> void:
	_hud = Hud.new()


static func _icons(skip_icons: Semaphore) -> void:
	if not skip_icons.try_wait():
		AstralCardArt.warm_icons(true)


func _mount(main: Main, nodes: Dictionary, staged: bool) -> void:
	nodes["view"] = _view
	nodes["hud"] = _hud
	var q: ViewBuildQueue = nodes["queue"]
	if staged and main.loads.stopping:
		# The scene tree owns the pools and HUD on exit as well. Skip the
		# stage geometry, first sync and shader rehearsal.
		main.add_child(_view)
		_mount_hud(_hud, main.ui, q)
		nodes.erase("assembly")
		return
	if staged:
		# Entering the tree fires every descendant's _ready and registers
		# its rendering instances. Mount one branch at a time, in order.
		for child in _view.get_children():
			_view.remove_child(child)
			var label := "mount_" + child.name
			if child == _view.rig:
				# The first camera submits queued material pipelines, even for
				# hidden meshes. Let them run while the cover can still draw.
				q.add_next_draw(label, _view.add_child.bind(child))
				q.add_next_graphics("floor_camera")
			else:
				q.add_next(label, _view.add_child.bind(child))
	main.add_child(_view)
	if not staged:
		_view.queue_pools(q, _reader, _biome.palette)
	var b := _reader.floor_bounds()
	var half := maxf(maxf(-b.position.x, b.end.x), maxf(-b.position.y, b.end.y))
	_view.queue_stage(q, ArtLayers.palette_for(_biome.id, _biome.palette), half + 4.0)
	if staged:
		if _fixtures != null:
			nodes["fixtures"] = _fixtures
			q.add("character_pose", _fixtures.sync)
		q.add("hud_mount", _mount_hud.bind(_hud, main.ui, q))
		q.add("reveal", _reveal.bind(_view, q))
	nodes.erase("assembly")


## Split the first normal-size draw under the closed cover. Showing each
## material family separately avoids starting every specialization at once.
static func _reveal(view: WorldViewRoot, q: ViewBuildQueue) -> void:
	var scenery: Array[Node3D] = []
	for branch in view.stage.get_children():
		if branch is Node3D and branch.visible and not branch is Light3D:
			branch.hide()
			scenery.append(branch)
	q.add_next_graphics("floor_surfaces")
	q.add_next_draw("draw_actors", view.show)
	for start in range(0, scenery.size(), 8):
		q.add_next_draw("draw_floor", _reveal_batch.bind(scenery.slice(start, start + 8)))
	q.add_next_graphics("floor_specializations")


static func _reveal_batch(parts: Array[Node3D]) -> void:
	for part in parts:
		part.show()


## Queue the HUD's off-screen buffers individually as it enters the tree.
static func _mount_hud(hud: Hud, ui: CanvasLayer, q: ViewBuildQueue) -> void:
	hud.buffer_queue = q
	hud.process_mode = Node.PROCESS_MODE_DISABLED
	hud.hide()
	ui.add_child(hud)
	ui.move_child(hud, 0)
	hud.buffer_queue = null
