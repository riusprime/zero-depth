extends MeshInstance3D

const Seal := preload("turning_seal.gd")
const LIGHT := preload("seal.gdshader")
var _ink := ShaderMaterial.new()


func setup(centre: Vector2, radius: float) -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * (radius * 2.0)
	mesh = plane
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	position = SimPlane.to_3d(centre, 0.055)
	_ink.shader = LIGHT
	_ink.set_shader_parameter(&"radius", radius)
	_ink.set_shader_parameter(&"half_gap", Seal.HALF_GAP)
	_ink.set_shader_parameter(&"half_band", Seal.HALF_BAND)
	_ink.set_shader_parameter(&"star_radius", Seal.STAR_RADIUS)
	_ink.set_shader_parameter(&"star_spacing", Seal.STAR_SPACING)
	_ink.set_shader_parameter(&"half_orbit", Seal.HALF_ORBIT)
	_ink.set_shader_parameter(&"lane_pitch", Seal.LANE_PITCH)
	_ink.set_shader_parameter(&"half_lane", Seal.HALF_LANE)
	_ink.set_shader_parameter(&"reduced_motion", ViewPrefs.reduced_motion)
	material_override = _ink
	visible = false


func sync(s: Seal) -> void:
	visible = s.active
	if not visible:
		return
	var end := s.end_tick()
	_ink.set_shader_parameter(&"age", s.age / 60.0)
	_ink.set_shader_parameter(&"pattern", s.pattern)
	_ink.set_shader_parameter(&"origin", s.origin)
	_ink.set_shader_parameter(&"rings", s.rings)
	_ink.set_shader_parameter(&"lane", s.lane_offset())
	_ink.set_shader_parameter(&"axis", s.axis)
	_ink.set_shader_parameter(&"gap", s.gap)
	_ink.set_shader_parameter(&"warning", s.warning_fraction())
	_ink.set_shader_parameter(&"moving", s.striking())
	_ink.set_shader_parameter(&"front", s.position_m())
	_ink.set_shader_parameter(&"fade", minf(1.0, float(end - s.age) / Seal.RECOVERY))
