extends SceneTree
## Exercise isolated review-room materials omitted by the portal route.
## Run from prepare_windows_shaders.ps1 against the same staged game pack.
const Room := preload("res://src/app/studio/review_room.gd")
const FULL_SETS := [&"breaker", &"rift_hunter", &"conduit", &"enemies", &"keeper"]
var room: Room
var count := 0


func _initialize() -> void:
	if OS.get_cmdline_user_args().has("--effects"):
		_effects.call_deferred()
	else:
		_record.call_deferred()


func _record() -> void:
	room = (load("res://src/app/studio/review_room.tscn") as PackedScene).instantiate()
	root.add_child(room)
	current_scene = room
	await _draw()
	for costume in [1, 2, 0]:
		room.robe_pick.item_selected.emit(costume)
		await _draw()
	for idx in room.list.size():
		var foe: StringName = room.list[idx]
		room.foe_pick.item_selected.emit(idx)
		await _draw()
		if foe in FULL_SETS:
			for move in range(1, room.match_data.moves[foe].size()):
				room.act_pick.item_selected.emit(move)
				await _draw()
	print("STUDIO DONE ", count)
	room.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)


func _draw() -> void:
	while room.building or not room.ended:
		await process_frame
	await RenderingServer.frame_post_draw
	count += 1
	print("STUDIO ", room.match_data.foe, " ", room.match_data.move, " ", room.match_data.hero)


## Render the game's effects pages without saving any images. Skip the unused
## vendor gallery, which needs the unpacked source texts to find unreferenced assets.
func _effects() -> void:
	ViewPrefs.effects_density = "high"
	var catalog := EffectsCatalog.new()
	catalog.repo = ContentRepository.load_all()
	catalog.biome = catalog.repo.get_def(&"biomes", &"ruins")
	catalog._add_hero()
	catalog._add_enemies_and_bosses()
	catalog._add_pack_used()
	# A gallery builds its current grid when added to the tree. Choose the page
	# beforehand and release it before the next page, avoiding two sets of
	# live game worlds sharing the instance-uniform buffer for a frame.
	for group: StringName in [&"hero", &"enemies", &"bosses", &"pack_used"]:
		var page := 0
		var pages := 1
		while page < pages:
			var gallery := EffectsGallery.new(catalog)
			gallery.grid = true
			gallery.group = EffectsCatalog.GROUPS.find(group)
			gallery.page = page
			root.add_child(gallery)
			gallery.set_process_unhandled_input(false)
			gallery.set_process_input(false)
			pages = gallery.pages()
			if gallery.stages.is_empty() or gallery.page != page or gallery.group_id() != group:
				push_error("Missing effects page %s %d" % [group, page])
				quit(2)
				return
			var ticks := 308 if group in [&"enemies", &"bosses"] else 135
			while gallery.stages[0].ticks < ticks:
				await process_frame
			await RenderingServer.frame_post_draw
			count += gallery.stages.size()
			page += 1
			print("EFFECTS ", group, " ", page, "/", pages, " ", gallery.stages.size())
			gallery.queue_free()
			await process_frame
			await RenderingServer.frame_post_draw
	PackFx.finish_reads()
	WorldViewRoot.drop_prebuilt()
	BossPieceModels.clear_cache()
	print("EFFECTS DONE ", count)
	quit()
