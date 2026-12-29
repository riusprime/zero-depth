extends GutTest

const Fracture := preload("res://src/presentation/world_view/abyss/fracture.gd")
const Pit := preload("res://src/presentation/world_view/abyss/sinkhole.gd")
const FEET := Vector3(2.85, 0.0, -0.75)
var _calm := false
var _density := ""


func before_each() -> void:
	_calm = ViewPrefs.reduced_motion
	_density = ViewPrefs.effects_density
	ViewPrefs.reduced_motion = false
	ViewPrefs.effects_density = "high"


func after_each() -> void:
	ViewPrefs.reduced_motion = _calm
	ViewPrefs.effects_density = _density


func _idle() -> Dictionary:
	return {
		"state": &"idle",
		"active": true,
		"arena_radius": 18.0,
		"radius": 2.45,
		"phase": 0,
		"age": 35,
		"exposed": 0,
		"wells": [],
		"ray": {},
		"attack": &"",
		"length": 120,
	}


func _build() -> Fracture:
	var ground := Fracture.new()
	var host: Node3D = add_child_autofree(Node3D.new())
	ground.build(host)
	ground.draw(_idle(), FEET, 0.0, 0.0, true)
	return ground


func test_every_broken_edge_sheds_a_chip_that_spirals_into_the_heart() -> void:
	var ground := _build()
	var mm := ground.paving.multimesh
	var mat := ground.paving.material_override as ShaderMaterial
	assert_eq(mat.get_shader_parameter(&"abyss_hero"), FEET)
	assert_true(mat.shader.code.contains("float flint"))
	assert_true(mat.shader.code.contains("float clear_view"))
	assert_eq(ground.chips.size(), Pit.LIP.size())
	assert_lte(mm.visible_instance_count, mm.instance_count)
	var corners: Dictionary = {}
	for i in ground.chips.size():
		var chip := ground.chips[i]
		var socket := ground.stones.size() + i
		var idx := (i * 13) % Pit.LIP.size()
		corners[idx] = true
		var origin := Pit.rim(idx) * float(Pit.LIP[idx])
		assert_lt(chip.origin.distance_to(origin), 0.04)
		var below := ground._pose(ground.paving, socket, chip, 0.0)
		var loose := ground._pose(ground.paving, socket, chip, 0.29)
		var orbit := ground._pose(ground.paving, socket, chip, 0.69)
		var end := ground._pose(ground.paving, socket, chip, 0.999)
		assert_lt(below.origin.y, 0.0)
		assert_lt(below.basis.x.length(), 0.001)
		assert_gt(loose.origin.y, 0.0)
		assert_between(loose.basis.x.length(), 0.10, 0.32)
		assert_gt(orbit.origin.y, loose.origin.y)
		var a := SimPlane.to_sim(loose.origin)
		var b := SimPlane.to_sim(orbit.origin)
		assert_lt(b.length(), a.length() * 0.8)
		assert_gt(absf(a.angle_to(b)), 1.0)
		assert_lt(end.basis.x.length(), 0.001)
		assert_lt(end.origin.distance_to(Vector3.UP * ground._heart), 0.03)
	assert_eq(corners.size(), Pit.LIP.size())


func test_chips_obey_effect_density_motion_legacy_scale_and_collapse() -> void:
	var ground := _build()
	var s := _idle()
	var mm := ground.paving.multimesh
	var t := 0.0
	for i in 200:
		t += 1.0 / 30.0
		ground.draw(s, FEET, t, 0.0, true)
		assert_true(ground.ledge.visible and ground.shadow.visible)
		assert_eq(mm.visible_instance_count, ground.stones.size() + Pit.LIP.size())
	ViewPrefs.effects_density = "low"
	ground.draw(s, FEET, t + 0.1, 0.0, true)
	assert_eq(mm.visible_instance_count, ground.stones.size() + 10)
	ViewPrefs.reduced_motion = true
	var flow := ground.flow
	ground.draw(s, FEET, t + 1.0, 0.0, true)
	assert_eq(ground.flow, flow)
	assert_eq(mm.visible_instance_count, ground.stones.size())
	assert_true(ground.ledge.visible)
	ViewPrefs.reduced_motion = false
	var base := ground.chips[0].origin
	s.arena_radius = 13.0
	s.radius = 1.55
	ground.draw(s, FEET, t + 1.1, 0.0, true)
	assert_eq(ground.chips.size(), Pit.LIP.size())
	assert_lt(ground.chips[0].origin.distance_to(base * (13.0 / 18.0)), 0.0001)
	s.state = &"victory"
	s.burst_tick = 108
	s.age = 106
	ground.draw(s, FEET, t + 1.2, 0.0, true)
	assert_eq(mm.visible_instance_count, 0)
	assert_false(ground.ledge.visible or ground.shadow.visible)
