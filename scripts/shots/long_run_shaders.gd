extends "fold_detail.gd"
## Sample the optional path in the disposable shader recorder. The normal
## transition controller never activates a dais or mints a pair of ingredients.
## Each pose uses the same scene, world reader and materials as the review.
const HeartShaders := preload("heart_shaders.gd")
const Inlay := preload("res://src/presentation/world_view/regional_gear/attack_cues.gd")
const Warm := preload("res://src/presentation/world_view/attack_forms/power_warmup.gd")
const Embers := preload("res://src/presentation/world_view/attack_forms/ember_bed.gd")
const Teeth := preload("res://src/presentation/world_view/crown_recall_view.gd")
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
	await _enamel()
	await _keeper()
	if not await record_forgotten(_main, _save):
		push_error("Missing the seal, reflection or soul light")
		_failed = true
	if not await HeartShaders.record(self):
		push_error("Missing one or more Heart passes")
		_failed = true
	_finish_pass()


## The gate route skips this side room. Record the seal, woven outfit, threads,
## spherical shell and light spill before visiting the Heart in the same world.
## This recorder also runs against the shipping pack without tests or shortcuts.
static func record_forgotten(main: Main, draw: Callable) -> bool:
	var w := main.driver.world
	var z := w.forgotten
	var view := main.view.forgotten
	if z == null or view == null or z.phase != ForgottenState.Phase.WAIT:
		return false
	w.actors.set_pos(0, ForgottenEncounter.fit(w, z.spawn - Vector2(3.0, 0.0)))
	w.vel = Vector2.ZERO
	step_review(main, 1)
	if z.phase != ForgottenState.Phase.INTRO:
		return false
	step_review(main, 106)
	main.view.rig.view_size = 10.1
	main.view.rig.snap_to(SimPlane.to_3d(z.spawn, 0.55))
	await draw.call("forgotten-cloth")
	if not view.reflection.is_visible_in_tree():
		return false
	step_review(main, ForgottenState.INTRO_TICKS - 106 + ForgottenDuel.READY + 9)
	var i := w.actors.index_of(z.actor_id)
	if i <= 0:
		return false
	await draw.call("forgotten-aim")
	Damage.share(w, i, w.actors.hp[i], w.actors.ids[0], z.spawn, &"echo")
	step_review(main, 1 + ForgottenState.IGNITE + 8)
	main.view.rig.snap_to(SimPlane.to_3d(z.spawn, 0.55))
	await draw.call("forgotten-winner")
	if z.winner < 0 or not view.rising[z.winner].is_visible_in_tree():
		return false
	step_review(main, ForgottenState.REVEAL_TICKS - ForgottenState.IGNITE)
	main.view.rig.snap_to(SimPlane.to_3d(w.player_pos(), 0.55))
	await draw.call("forgotten-bound")
	return w.soul != null and view.follower.ball.is_visible_in_tree()


## The palette sheet shares its material across all eight districts. Record
## the actual MultiMesh while a Mender connects, including its custom data.
func _enamel() -> void:
	var cues := Inlay.new()
	var stage := Node3D.new()
	root.add_child(stage)
	var at := _reader.player_pos()
	_focus(at)
	for key: StringName in Inlay.Swatch.SWATCH:
		cues.begin(11, at, false, false)
		cues.mend(key, at + Vector2.UP * 1.3, at + Vector2.RIGHT * 2.6)
		cues.batch.finish(stage)
		if cues.batch.used < 2 or not cues.batch.node.is_visible_in_tree():
			push_error("Unpainted local attack for " + key)
			_failed = true
		await _save("enamel-" + key, 2)
	stage.queue_free()


## The normal path never guarantees an elemental Void wand or so many
## simultaneous lenses. Record the single and batched material variants.
class LensFrame:
	extends WorldReader
	var rows: Array[Dictionary] = []
	var frame := 0

	func tick() -> int:
		return frame

	func attack_spec(_id: StringName) -> Dictionary:
		return {"elements": PackedStringArray(["ember"])}

	func attack_digest() -> String:
		return "ember"

	func void_shots() -> Array[Dictionary]:
		return rows


func _keeper() -> void:
	var f := _world.floor_layout
	if f.pillar_rooms.size() != VoidPillars.COUNT:
		push_error("Missing Void chambers")
		_failed = true
		return
	_focus(f.boss_door_center, 13.0)
	await _save("barrier")
	var p := f.rooms[f.pillar_rooms[0]].get_center()
	_focus(p, 14.0)
	await _save("pillar")
	var stage := Node3D.new()
	root.add_child(stage)
	var bed := Embers.make_pool(1)
	stage.add_child(bed)
	bed.begin()
	bed.add(Transform3D(Basis.IDENTITY, SimPlane.to_3d(p + Vector2.UP * 3.0, 0.06)), Color.WHITE)
	bed.finish()
	var crown := Teeth.new()
	stage.add_child(crown)
	crown.sync(
		{
			"shape": &"crown_recall",
			"returning": false,
			"progress": 800,
			"radius": 0.61,
			"fraction": 0.6,
			"lanes": PackedVector2Array([p, p + Vector2.LEFT * 3.0, p, p + Vector2.RIGHT * 3.0])
		}
	)
	var reader := LensFrame.new(_world)
	var lenses := VoidView.new()
	stage.add_child(lenses)
	for i in VoidView.DETAIL + 4:
		var at := p + Vector2(i % 5 - 2, i / 5 - 1) * 1.6
		reader.rows.append(
			{"id": i + 1, "pos": at, "dir": Vector2.RIGHT, "aura": 1.0, "pull": 2.5, "hit_age": 2}
		)
	lenses.sync(reader)
	reader.frame = 10
	lenses.sync(reader)
	if lenses.voids != reader.rows.size() or lenses._burst.count != 4:
		push_error("Missing batched Void bodies")
		_failed = true
	await _save("keeper")
	stage.queue_free()


func _finish_pass() -> void:
	if _motion and not root.use_taa:
		push_error("Missing the motion vector pass")
		_failed = true
	if not _failed:
		print("LONG RUN ", _study, " motion=", _motion, " samples=", _samples.size())
	if _motion:
		root.use_taa = false
