extends SceneTree
## Shared turntable lighting, ground and orthographic camera for character reviews.

var _camera := Camera3D.new()
var _contact := MeshInstance3D.new()


func _studio() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#242731")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#e1e7ff")
	env.ambient_light_energy = 0.43
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.tonemap_white = 4.0
	var sky := WorldEnvironment.new()
	sky.environment = env
	root.add_child(sky)
	_light(Vector3(-50, 37, 0), Color("#ffecd7"), 1.04, true)
	_light(Vector3(-28, -115, 0), Color("#cbdfff"), 0.52, false)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(250, 250)
	ground.mesh = plane
	var stage := AvatarBase.plain_material(Color("#262832"))
	stage.metallic_specular = 0.0
	ground.material_override = stage
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ground.position.y = -0.003
	root.add_child(ground)
	_foot_shadow()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	root.add_child(_camera)
	_camera.current = true


func _foot_shadow() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(0.95, 0.97)
	var falloff := GradientTexture2D.new()
	falloff.gradient = Gradient.new()
	falloff.gradient.colors = PackedColorArray([Color(0, 0, 0, 0.68), Color(0, 0, 0, 0)])
	falloff.fill = GradientTexture2D.FILL_RADIAL
	falloff.fill_from = Vector2(0.5, 0.5)
	falloff.fill_to = Vector2(1.0, 0.5)
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture = falloff
	_contact.mesh = plane
	_contact.material_override = mat
	_contact.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(_contact)


func _light(angles: Vector3, color: Color, power: float, shadows: bool) -> void:
	var light := DirectionalLight3D.new()
	light.rotation_degrees = angles
	light.light_color = color
	light.light_energy = power
	light.shadow_enabled = shadows
	light.directional_shadow_max_distance = 22
	light.shadow_blur = 0.8
	light.shadow_bias = 0.08
	light.shadow_normal_bias = 0.9
	root.add_child(light)
