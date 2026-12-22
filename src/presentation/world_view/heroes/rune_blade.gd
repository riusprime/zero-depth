extends RefCounted
## One two-handed light blade shared by the portal, HeroArms and SummonedBlade.
## Local +X runs from the pommel to the exact attack tip. Give the grip the
## first 34% of the span, leaving the shape above the guard as drawn in the
## portrait. Geometry, the halo batch and their materials are immutable.
const Cut := preload("cut.gd")
const LENGTH := 1.10
const GUARD := 0.34 * LENGTH
const SCALE := (LENGTH - GUARD) / 0.447
const CYAN := Color("#34DAFF")
const CORE := Color("#CEFCFF")
const LIGHT := Color("#23C8FF")

# Keep the resource alive only while a portrait, a blade or a guard uses it.
static var _blade: WeakRef
static var _halo: WeakRef


static func install(holder: Node3D, portrait := false) -> float:
	var metal := MeshInstance3D.new()
	metal.name = "Blade"
	if _blade:
		metal.mesh = _blade.get_ref()
	if metal.mesh == null:
		metal.mesh = _forge()
		_blade = weakref(metal.mesh)
	var glow := MultiMeshInstance3D.new()
	glow.name = "Glow"
	if _halo:
		glow.multimesh = _halo.get_ref()
	if glow.multimesh == null:
		glow.multimesh = _aura()
		_halo = weakref(glow.multimesh)
	for part: GeometryInstance3D in [metal, glow]:
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if portrait:
			# The glove is the pivot. The guard sits 66 mm beyond the knuckles.
			part.rotation.y = -PI * 0.5
			part.scale = Vector3.ONE / SCALE
			part.position.z = 0.066 - GUARD / SCALE
		holder.add_child(part)
	return LENGTH


static func luminous(tint: Color, strength: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = tint
	mat.emission_enabled = strength > 0
	mat.emission = tint
	mat.emission_energy_multiplier = strength
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


static func radial(opacity: float) -> StandardMaterial3D:
	var radial_map := GradientTexture2D.new()
	radial_map.fill = GradientTexture2D.FILL_RADIAL
	radial_map.fill_from = Vector2(0.5, 0.5)
	radial_map.fill_to = Vector2(0.5, 0.0)
	radial_map.width = 64
	radial_map.height = 64
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.21, 0.67, 1.0])
	var blue := Color("#2583FF")
	gradient.colors = PackedColorArray(
		[
			Color(CYAN, opacity),
			Color(blue, opacity * 0.59),
			Color(blue, opacity * 0.155),
			Color(blue, 0.0)
		]
	)
	radial_map.gradient = gradient
	var mat := luminous(Color.WHITE, 0.0)
	mat.albedo_texture = radial_map
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	return mat


static func _aura() -> MultiMesh:
	# Billboard each light around its own point, with depth testing so the
	# ribbon of light disappears behind the wielder and scenery.
	var aura := QuadMesh.new()
	aura.size = Vector2.ONE * (0.244 * SCALE)
	var mat := radial(0.59)
	mat.billboard_keep_scale = true
	aura.material = mat
	var glow := MultiMesh.new()
	glow.transform_format = MultiMesh.TRANSFORM_3D
	glow.mesh = aura
	glow.instance_count = 6
	for i in glow.instance_count:
		var at := Vector3(GUARD + (0.013 + i * 0.079) * SCALE, 0, -0.007 * SCALE)
		glow.set_instance_transform(i, Transform3D(Basis.IDENTITY, at))
	return glow


static func _layer(model: ArrayMesh, shape: Cut, dye: Color, energy: float) -> void:
	model.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, shape.mesh().surface_get_arrays(0))
	model.surface_set_material(model.get_surface_count() - 1, luminous(dye, energy))


static func _forge() -> ArrayMesh:
	var model := ArrayMesh.new()
	var grip := Cut.new()
	var pivot := Vector3.RIGHT * GUARD
	grip.pin(Vector3.ZERO, pivot, 0.019 * SCALE, Color.WHITE, 6)
	_layer(model, grip, Cut.NIGHT, 0.0)
	var guard := Cut.new()
	var span := Vector3.UP * 0.057 * SCALE
	guard.pin(pivot - span, pivot + span, 0.012 * SCALE, Color.WHITE, 5)
	_layer(model, guard, CYAN, 1.25)

	var sword := Cut.new()
	var line := Cut.new()
	var a := pivot + Vector3.RIGHT * 0.003 * SCALE
	var b := pivot + Vector3.RIGHT * 0.348 * SCALE
	var tip := Vector3.RIGHT * LENGTH
	var flat := Vector3.FORWARD * 0.012 * SCALE
	for side: float in [-1, 1]:
		var edge := Vector3.UP * side * 0.034 * SCALE
		sword.quad(a + edge, b + edge, b + flat, a + flat, a, Color.WHITE)
		sword.quad(a - flat, b - flat, b + edge, a + edge, a, Color.WHITE)
		sword.tri(b + edge, b + flat, tip, a, Color.WHITE)
		sword.tri(b - flat, b + edge, tip, a, Color.WHITE)
		line.pin(a + edge, b + edge, 0.0025 * SCALE, Color.WHITE, 4)
		line.pin(b + edge, tip, 0.0025 * SCALE, Color.WHITE, 4)
		line.pin(a + flat * side, b + flat * side, 0.003 * SCALE, Color.WHITE, 4)
	_layer(model, sword, LIGHT, 2.4)
	_layer(model, line, CORE, 2.85)
	return model
