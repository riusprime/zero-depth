extends GutTest
## Project the original sim footprint onto each arrival tread. Endpoints
## outside the dais must not hide a crossing lane or float floor warnings.
const CENTER := Vector2(17, -8)
const Ink := preload("res://src/presentation/world_view/biome_foes/cast_ink.gd")


## The headless renderer does not retain MultiMesh transforms. Record each
## submission to the real batch, including the radial clipping interval.
class Probe:
	extends Ink
	var strokes: Array[Transform3D] = []
	var bounds: Array[Vector2] = []

	func _stroke(
		basis: Basis, at: Vector3, c: Color, shape: float, inner := 0.0, outer := 0.0
	) -> void:
		strokes.append(Transform3D(basis, at))
		bounds.append(Vector2(inner, outer))
		super._stroke(basis, at, c, shape, inner, outer)


func _host(model := true) -> TelegraphViews:
	var view: TelegraphViews = add_child_autofree(TelegraphViews.new())
	var altar := AltarStage.new()
	altar.position = SimPlane.to_3d(CENTER)
	altar.uses_model = model
	view.set_arrival_altar(altar)
	for r in [0., 1.9, 2.38, 2.69, 2.97, 3.11, 3.28, 3.44]:
		var at := CENTER + Vector2.UP * float(r)
		assert_almost_eq(view._surface.height_at(at), altar.height_at(SimPlane.to_3d(at)), .0001)
	altar.free()
	return view


func test_a_lane_crosses_three_steps_while_its_endpoints_stay_on_the_floor() -> void:
	var view := _host()
	var o := Obb.make(CENTER, Vector2(7, .35), 256)
	for cue: Dictionary in [
		{"shape": &"lanes", "obbs": [o], "progress": 1000},
		{"shape": &"lane", "obb": o, "progress": 1000}
	]:
		view.draw_extra([cue], &"")
		var live := view._surface._live
		assert_gte(live.size(), 2)
		if live.is_empty():
			continue
		var src: MeshInstance3D = view.extra_nodes()[0].get_node("Fill")
		var projection: MultiMeshInstance3D = view._surface._pool[src]
		assert_same(projection.multimesh.mesh, src.mesh)
		assert_eq(projection.multimesh.instance_count, 3)
		var clip := projection.material_override as ShaderMaterial
		assert_eq(clip.get_shader_parameter("altar"), CENTER)
		assert_false("depth_test_disabled" in clip.shader.code)
		assert_almost_eq(view._surface.height_at(CENTER), .45, .001)
	view.draw_extra([], &"")
	assert_eq(view._surface._live.size(), 0)


func test_partial_disc_and_ring_have_raised_edges_but_a_far_disc_does_not() -> void:
	var view := _host(false)
	var disc := {
		"shape": &"disc", "center": CENTER + Vector2.RIGHT * 4., "radius": 2., "progress": 1000
	}
	var ring := {"shape": &"ring", "center": CENTER, "inner": 1.8, "outer": 2.55, "progress": 500}
	view.draw_extra([disc, ring], &"")
	assert_eq(view._surface._live.size(), 4)
	disc.center = CENTER + Vector2.RIGHT * 10.
	view.draw_extra([disc], &"")
	assert_eq(view._surface._live.size(), 0)
	assert_eq(view.extra_nodes()[0].position, SimPlane.to_3d(disc.center, TelegraphViews.Y))


func test_replacing_one_of_multiple_shapes_keeps_the_other_mesh_in_its_slot() -> void:
	var view := _host()
	var disc := {"shape": &"disc", "center": CENTER, "radius": 2., "progress": 500}
	var ring := {"shape": &"ring", "center": CENTER, "inner": 1., "outer": 2., "progress": 500}
	view.draw_extra([ring, ring], &"")
	var other := view.extra_nodes()[1]
	view.draw_extra([disc, ring], &"")
	assert_same(view.extra_nodes()[1], other)
	assert_true((view.extra_nodes()[0].get_node("Edge") as MeshInstance3D).mesh is TorusMesh)


func test_regional_strokes_split_only_when_crossing_the_altar() -> void:
	var view := _host()
	var ink := Probe.new()
	ink.set_surface(view._surface)
	ink.prepare(view)
	ink.mark(
		CENTER - Vector2.RIGHT * 6.,
		CENTER + Vector2.RIGHT * 6.,
		.2,
		.09,
		Color.WHITE,
		Ink.LEAF,
		.27
	)
	assert_eq(ink.count, 4)
	for k in AltarStage.MODEL_STEPS.size():
		var tr := ink.strokes[k]
		assert_almost_eq(ink.bounds[k].y, AltarStage.MODEL_STEPS[k].x ** 2, .001)
		assert_almost_eq(tr.origin.y, AltarStage.MODEL_STEPS[k].y + .09 + .135, .001)
		assert_almost_eq(tr.basis.x.y, .27, .001)
	ink.mark(CENTER + Vector2.RIGHT * 7., CENTER + Vector2.RIGHT * 8., .1, .09, Color.WHITE)
	assert_eq(ink.count, 5)
	assert_almost_eq(ink.strokes[4].origin.y, .09, .001)
	assert_eq(ink.bounds[4], Vector2.ZERO)
