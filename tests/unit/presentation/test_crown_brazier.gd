extends GutTest

const Brazier := preload("res://src/presentation/world_view/crown_brazier.gd")
var _motion: bool
var _density: String
var _fire: Brazier


func before_each() -> void:
	_motion = ViewPrefs.reduced_motion
	_density = ViewPrefs.effects_density
	ViewPrefs.reduced_motion = false
	ViewPrefs.effects_density = "high"
	_fire = add_child_autofree(Brazier.new())
	_fire.set_process(false)


func after_each() -> void:
	ViewPrefs.reduced_motion = _motion
	ViewPrefs.effects_density = _density


func _mount(index: int) -> Node3D:
	var root := Node3D.new()
	add_child_autofree(root)
	_fire.mount(root, index)
	return root


func test_bowls_share_one_mesh_and_the_burn_is_a_separate_batch() -> void:
	var a := _mount(0)
	var b := _mount(3)
	var bowl: Mesh = a.get_node("Bowl").mesh
	assert_same(bowl, b.get_node("Bowl").mesh)
	assert_eq(bowl.get_surface_count(), 1)
	assert_lt(bowl.get_aabb().size.y, 1.0, "no frozen flame extends above the crown")
	assert_almost_eq(bowl.get_aabb().position.y, 0.0, 0.001)
	var plume: MultiMesh = a.get_node("StarFire").multimesh
	var other: MultiMesh = b.get_node("StarFire").multimesh
	assert_same(plume.mesh, other.mesh)
	assert_eq(plume.visible_instance_count, Brazier.LAYERS)
	var mat: ShaderMaterial = plume.mesh.material
	assert_same(mat.get_shader_parameter("atlas"), FxTextures.get_tex("fx_flame_shapes"))
	assert_same(mat.get_shader_parameter("noise_sheet"), FxTextures.get_tex("fx_fire_noise"))
	assert_false(a.get_node("Glow").shadow_enabled)


func test_lights_flicker_out_of_phase_and_reduced_motion_freezes_the_whole_effect() -> void:
	var a := _mount(0)
	var b := _mount(3)
	var plume: MultiMesh = a.get_node("StarFire").multimesh
	var mat: ShaderMaterial = plume.mesh.material
	_fire._process(0.25)
	assert_ne(a.get_node("Glow").light_energy, b.get_node("Glow").light_energy)
	var energy: float = a.get_node("Glow").light_energy
	var seconds: float = mat.get_shader_parameter("seconds")
	assert_gt(seconds, 0.0)
	ViewPrefs.reduced_motion = true
	_fire._process(0.23)
	assert_eq(a.get_node("Glow").light_energy, energy)
	assert_eq(mat.get_shader_parameter("seconds"), seconds)
	assert_eq(plume.visible_instance_count, 4)
	ViewPrefs.reduced_motion = false
	ViewPrefs.effects_density = "low"
	_fire._process(0.11)
	assert_gt(mat.get_shader_parameter("seconds"), seconds)
	assert_eq(plume.visible_instance_count, 2)
