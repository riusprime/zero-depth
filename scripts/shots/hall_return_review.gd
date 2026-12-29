extends SceneTree
## Inspect the real hall, its authored stones and translated skip prompt at fixed musical beats.
## Run with a renderer and -- out=<folder> [only=es|one|still].

const Ledger := preload("res://src/application/hall_runes.gd")

var _out := ""
var _only := ""
var _viewport: SubViewport
var _session: HubSession


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("out="):
			_out = arg.trim_prefix("out=").trim_suffix("/") + "/"
		elif arg.begins_with("only="):
			_only = arg.trim_prefix("only=")
	if _out == "" or DirAccess.make_dir_recursive_absolute(_out) != OK:
		push_error("Specify an output folder with -- out=<folder>.")
		quit(1)
		return
	InputDefaults.apply()
	ProfileStore.use_shared(ProfileStore.new(""))
	RunSaveStore.use_shared(RunSaveStore.new(""))
	_viewport = SubViewport.new()
	_viewport.size = Vector2i(1600, 900)
	_viewport.msaa_3d = Viewport.MSAA_4X
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_viewport.own_world_3d = true
	root.add_child(_viewport)
	_render.call_deferred()


func _render() -> void:
	TranslationServer.set_locale("es" if _only == "es" else "en")
	ViewPrefs.reduced_motion = _only == "still"
	var profile := ProfileStore.shared()
	var repo := ContentRepository.load_all()
	var defs := CollectibleBook.defs(repo)
	var order := [6, 3, 10, 4, 7, 2, 8, 1, 0, 9, 5]
	for i in 3 if _only == "one" else order.size():
		var id := defs[order[i]].id
		CollectibleBook.record(profile, id, 424242)
		Ledger.record(profile, defs, id, i >= 2)
	var catalog := CodexCatalog.build(repo)
	var stores := [CodexStore.new(profile), AchievementStore.new(profile), catalog]
	var ui := CanvasLayer.new()
	_session = HubSession.new()
	_viewport.add_child(_session)
	_viewport.add_child(ui)
	_session.setup(repo, profile, stores, ui)
	_session.set_process(false)
	_session.driver.set_physics_process(false)
	_session.view.rig.camera.make_current()
	if OS.get_cmdline_user_args().has("--film"):
		await _film()
		_viewport.free()
		await process_frame
		quit()
		return
	await _grab("arrival", 0.0, 14)
	await _grab("strike", 0.47)
	if _only != "one":
		await _grab("chord", 1.91)
		await _grab("settle", 3.46)
	await _grab("return", 5.2, 14)
	_viewport.free()
	await process_frame
	quit()


func _film() -> void:
	var film := preload("review_sequence.gd").new()
	film.begin(_out, "runes")
	for n in 314:
		_session._process(1.0 / 60.0)
		await RenderingServer.frame_post_draw
		film.write(_viewport)
	film.finish()
	if _session.reveal != null:
		push_error("The hall did not return control")


func _grab(file: String, moment: float, settle := 6) -> void:
	while _session.reveal != null and _session.reveal.elapsed < moment:
		_session._process(0.01)
	for k in settle:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := _viewport.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	var err := img.save_png(_out + file + ".png")
	if err != OK:
		push_error(error_string(err))
	print("hall ", file, " -> ", _out)
