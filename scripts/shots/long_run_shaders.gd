extends "fold_detail.gd"
## Sample the optional path in the disposable shader recorder. The normal
## transition controller never activates a dais or mints a pair of ingredients.
## Each pose uses the same scene, world reader and materials as the review.
const Warm := preload("res://src/presentation/world_view/attack_forms/power_warmup.gd")
var _samples: Dictionary = {}
var _motion := false


func _initialize() -> void:
	_motion = OS.get_cmdline_user_args().has("--boost-graphics")
	if _motion:
		_prime_motion.call_deferred()
	else:
		super._initialize()


## Match the recorder in transition_frames, including the first 3D draw.
## Main applies the same anti-aliasing setting from its in-memory profile.
func _prime_motion() -> void:
	root.use_taa = true
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.current = true
	var mesh := MeshInstance3D.new()
	mesh.mesh = BoxMesh.new()
	mesh.position = Vector3(0, 0, -3)
	root.add_child(mesh)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	mesh.queue_free()
	camera.queue_free()
	await process_frame
	await RenderingServer.frame_post_draw
	RenderingServer.force_sync()
	print("BOOST motion primed")
	_review.call_deferred()


## Render the staged shots without reading the framebuffer back to the CPU.
func _save(label: String, settle: int = 4) -> void:
	for i in maxi(2, settle):
		await RenderingServer.frame_post_draw
	_samples[label] = true


func _gates() -> void:
	await super._gates()
	if (
		not _samples.has("near-0")
		or not _samples.has("near-1")
		or _world.boss_flow.route_taken != Routes.Route.DEEP
	):
		push_error("Missing one of the portal mouths or the crossing")
		_failed = true
	_finish_pass()


func _region() -> void:
	await super._region()
	if not _samples.has("altar") or not _samples.has("details-136") or not Warm.ready():
		push_error("The shrine, Void actors or powered weapons did not reach their samples")
		_failed = true
	var face := ColorRect.new()
	face.size = Vector2(275, 450)
	face.color = Color("#54446b")
	var card := CardFx.new(face)
	root.add_child(card)
	card.lay_out(face.size)
	card.set_side(true)
	card.paint(4, Color("#ffd15c"), true, true)
	card.set_light(0.5, 0.0)
	await _save("card")
	card.set_burn(0.47)
	await _save("burn")
	card.queue_free()
	_finish_pass()


func _finish_pass() -> void:
	if _motion and not root.use_taa:
		push_error("Missing the motion vector pass")
		_failed = true
	if not _failed:
		print("LONG RUN ", _study, " motion=", _motion, " samples=", _samples.size())
	if _motion:
		root.use_taa = false
