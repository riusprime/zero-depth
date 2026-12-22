extends Node3D
## Three physical reliquaries in the court. The session owns movement, proximity
## and selection. These pooled displays never change collision or a run's state.

const Sculptor := preload("relic_sculptor.gd")
const METAL := preload("relic_metal.gdshader")
const WARD := preload("relic_ward.gdshader")
const COLORS := {
	&"thorn_guard": Color("#8af6bd"),
	&"pilgrims_thread": Color("#ff9957"),
	&"storm_quill": Color("#78dfff"),
	&"first_light": Color("#ffe4a0"),
	&"dusk_mirror": Color("#be9bff"),
	&"ruby_heart": Color("#ff6989"),
	&"glass_star": Color("#cceeff"),
	&"storm_dial": Color("#929fff"),
	&"void_boots": Color("#db9aff"),
	&"iron_vow": Color("#b0cadb"),
	&"spark_engine": Color("#ffc958"),
	&"choir_bell": Color("#ffa5ce"),
}
const SLOTS := 3

var _altars: Array[Altar] = []
var _castings := {}
var _nearby := -1
var _time := 0.0


class Altar:
	extends Node3D
	var id := &""
	var focus := 0.0
	var metal := ShaderMaterial.new()
	var halo := ShaderMaterial.new()
	var ward := ShaderMaterial.new()
	var treasure := MeshInstance3D.new()
	var light := OmniLight3D.new()

	func build(base: ArrayMesh, circle: PlaneMesh, haze: QuadMesh) -> void:
		rotation_degrees.y = IsoRig.YAW_DEG
		metal.shader = METAL
		halo.shader = WARD
		halo.set_shader_parameter(&"motes", ViewPrefs.effects_density != "low")
		ward.shader = WARD
		ward.set_shader_parameter(&"floor_ring", true)
		var plinth := MeshInstance3D.new()
		plinth.name = "Plinth"
		plinth.mesh = base
		plinth.material_override = metal
		add_child(plinth)
		treasure.name = "Relic"
		treasure.material_override = metal
		add_child(treasure)
		var glow := MeshInstance3D.new()
		glow.name = "Aura"
		glow.mesh = haze
		glow.material_override = halo
		glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		glow.position = Vector3(0, 1.21, -0.51)
		glow.rotation_degrees.x = -35.26
		add_child(glow)
		var ring := MeshInstance3D.new()
		ring.name = "Sigil"
		ring.mesh = circle
		ring.material_override = ward
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring.position.y = 0.027
		add_child(ring)
		light.name = "Starlight"
		light.position.y = 1.24
		light.omni_range = 3.2
		light.light_specular = 0.21
		add_child(light)
		visible = false

	func show_treasure(key: StringName, body: ArrayMesh, color: Color) -> void:
		id = key
		treasure.mesh = body
		metal.set_shader_parameter(&"hue", color)
		halo.set_shader_parameter(&"hue", color)
		ward.set_shader_parameter(&"hue", color)
		light.light_color = color
		focus = -1.0

	func pose(phase: float, intensity: float, still: bool) -> void:
		if focus != intensity:
			focus = intensity
			metal.set_shader_parameter(&"focus", focus)
			ward.set_shader_parameter(&"focus", focus)
			halo.set_shader_parameter(&"focus", focus)
			light.light_energy = 1.65 + 1.86 * focus
		var clock := 0.0 if still else phase
		halo.set_shader_parameter(&"time", clock)
		ward.set_shader_parameter(&"time", clock)
		treasure.position.y = 1.55 if still else 1.55 + 0.09 * sin(phase * 1.8) + focus * 0.16
		treasure.rotation = Vector3(-0.49, 0.21 * sin(clock * 0.88), 0.047 * sin(clock * 0.73))
		treasure.scale = Vector3.ONE if still else Vector3.ONE * (1.0 + 0.08 * focus)


static func tint(id: StringName) -> Color:
	return COLORS.get(id, Color("#c7bfff"))


func setup(centre: Vector2) -> void:
	name = "RelicAltars"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	position = SimPlane.to_3d(centre)
	var base := Sculptor.new().pedestal()
	var circle := PlaneMesh.new()
	circle.size = Vector2.ONE * 3.6
	var haze := QuadMesh.new()
	haze.size = Vector2.ONE * 2.86
	for i in SLOTS:
		var altar := Altar.new()
		altar.name = "Altar%d" % i
		altar.build(base, circle, haze)
		_altars.append(altar)
		add_child(altar)
	visible = false
	set_process(false)


func sync(points: PackedVector2Array, ids: Array[StringName], nearby: int) -> void:
	var count := mini(_altars.size(), mini(points.size(), ids.size()))
	_nearby = nearby
	if visible != (count > 0):
		visible = count > 0
		set_process(visible)
	for i in _altars.size():
		var altar := _altars[i]
		if i >= count:
			altar.visible = false
			continue
		var key := ids[i]
		if key != altar.id:
			if not _castings.has(key):
				_castings[key] = Sculptor.new().treasure(key)
			altar.show_treasure(key, _castings[key], tint(key))
		altar.position = SimPlane.to_3d(points[i]) - position
		if not altar.visible or altar.focus < 0.0:
			altar.pose(_time + 1.9 * i, 1.0 if nearby == i else 0.0, ViewPrefs.reduced_motion)
		altar.visible = true


func _process(delta: float) -> void:
	var still := ViewPrefs.reduced_motion
	if not still:
		_time += delta
	for i in _altars.size():
		var altar := _altars[i]
		if not altar.visible:
			continue
		var target := 1.0 if i == _nearby else 0.0
		var show := target if still else move_toward(altar.focus, target, 5.2 * delta)
		altar.pose(_time + 1.9 * i, show, still)
