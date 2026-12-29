extends SceneTree
## Inspect the actual VAT draw batches in neutral studio light. A close-up and
## a room-scale check use the same fixed isometric lens as the campaign.
## godot --path . -s scripts/shots/fold_models.gd -- res://build/shots/fold/
const Foes := preload("res://src/presentation/world_view/biome_foes/avatar.gd")
const Rig := preload("res://src/presentation/world_view/biome_foes/fold_motion.gd")
const Forge := preload("res://src/presentation/world_view/forge_view.gd")
const PropRig := preload("res://src/presentation/world_view/prop_vat.gd")
const KINDS := [Rig.STALKER, Rig.SENTRY, Rig.KNIGHT, Rig.RAY, Rig.BLOOM, Rig.WEAVER, Rig.REGENT]
const NAMES := ["stalker", "sentry", "knight", "ray", "bloom", "weaver", "regent"]
var _studio := Node3D.new()
var _crowd := VatCrowd.new()
var _actors: Array[Foes] = []
var _rig := IsoRig.new()
var _altar := Forge.new()
var _out := "res://build/shots/fold/"
var _x := Vector3.RIGHT.rotated(Vector3.UP, PI / 4)


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		_out = args[0]
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out)) != OK:
		quit(3)
		return
	_run.call_deferred()


func _run() -> void:
	ProfileStore.use_shared(ProfileStore.new(""))
	RunSaveStore.use_shared(RunSaveStore.new(""))
	ViewPrefs.enemy_vat = true
	root.add_child(_studio)
	_studio.add_child(_rig)
	_studio.add_child(_crowd)
	_rig.camera.make_current()
	_light()
	_studio.add_child(_altar)
	_altar.setup({"pos": SimPlane.to_sim(_x * -7.02), "used_tick": -1}, &"")
	_altar.set_process(false)
	for i in KINDS.size():
		var obj := Node3D.new()
		obj.position = (i * 2.37 - 4.82) * _x
		obj.visible = KINDS[i] != Rig.REGENT
		_studio.add_child(obj)
		var heading := Node3D.new()
		heading.rotation.y = -1.31
		obj.add_child(heading)
		var a := VatBake.vat_avatar_of(KINDS[i]) as Foes
		_actors.append(a)
		heading.add_child(a)
		a.set_process(false)
		a._fresh = false
		a._t = 0.1 + i
		a._state = WorldReader.STATE_MOVE
		a.advance(1.0 / 60)
		_crowd.add(obj, heading, a, Color.BLACK, true)
	_rig.view_size = 9.55
	_rig.snap_to(Vector3.UP * 0.8)
	await _grab("roster")
	_rig.view_size = 17.0
	await _grab("play-scale")
	_rig.view_size = 9.55
	for a in _actors:
		a._state = WorldReader.STATE_WINDUP
		a._wind = 0.42
		a.advance(1.0 / 30)
	_altar._hot = true
	for i in 22:
		_altar._process(1.0 / 60)
	await _grab("anticipation")
	for a in _actors:
		a._wind = 0.83
		a.advance(1.0 / 30)
	await _grab("strike")
	await _portraits()
	for a in _actors:
		a._state = WorldReader.STATE_RECOVER
		a._wind = 0
		a.advance(1.0 / 30)
		(a.get_parent().get_parent() as Node3D).hide()
	_altar.show()
	_rig.view_size = 2.1
	_rig.snap_to(_altar.position + Vector3.UP * 0.7)
	await _grab("forge")
	_altar.rotation.y -= 0.46
	await _grab("forge-angle")
	_altar.rotation.y += 0.46
	_altar._used = 12
	for i in 92:
		_altar._process(1.0 / 60)
		if i in [19, 34, 41, 52, 89]:
			await _grab("merge-%02d" % i)
	_studio.queue_free()
	await process_frame
	PropRig.clear_cache()
	VatBake.clear_cache()
	await process_frame
	quit(0)


func _portraits() -> void:
	_altar.hide()
	for a in _actors:
		(a.get_parent().get_parent() as Node3D).hide()
	for i in KINDS.size():
		var a := _actors[i]
		var body := a.get_parent().get_parent() as Node3D
		body.show()
		_rig.view_size = [1.65, 1.93, 2.55, 3.03, 2.1, 2.33, 3.35][i]
		var centre := (
			body.position + Vector3.UP * float([0.49, 0.96, 0.93, 0.69, 0.72, 0.65, 1.19][i])
		)
		_rig.snap_to(centre)
		for j in 3:
			(a.get_parent() as Node3D).rotation.y = [-1.34, 0.19, 2.35][j]
			a._state = WorldReader.STATE_WINDUP if j == 1 else WorldReader.STATE_MOVE
			a._wind = 0.48 if j == 1 else 0.0
			for n in 14:
				a.advance(1.0 / 60.0)
			await _grab("%s-%d" % [NAMES[i], j])
		body.hide()


func _light() -> void:
	var room := WorldEnvironment.new()
	var env := Environment.new()
	room.environment = env
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#181322")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#D9DEFF")
	env.ambient_light_energy = 0.36
	env.glow_enabled = true
	env.glow_intensity = 0.63
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.78
	_studio.add_child(room)
	for n in 2:
		var lamp := DirectionalLight3D.new()
		lamp.light_color = Color("#FFF5EB") if n == 0 else Color("#BF9AFF")
		lamp.light_energy = 0.91 if n == 0 else 0.44
		lamp.rotation_degrees = Vector3(-54, 18, 0) if n == 0 else Vector3(-22, -128, 0)
		lamp.shadow_enabled = n == 0
		_studio.add_child(lamp)
	var base := MeshInstance3D.new()
	var tile := PlaneMesh.new()
	tile.size = Vector2(70, 70)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#3E3759")
	mat.roughness = 0.94
	tile.material = mat
	base.mesh = tile
	_studio.add_child(base)


func _grab(id: String) -> void:
	for i in 5:
		await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var result := img.save_png(_out.path_join(id + ".png"))
	print("FOLD_MODEL ", id, " ", error_string(result), " batches ", _crowd.looks())
