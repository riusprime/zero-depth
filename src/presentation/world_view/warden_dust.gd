class_name WardenDust
extends MeshInstance3D
## Crumbling contact edge and airborne grit. One shared surface, kept live
## by BatchWarden even when the body is drawn by the vertex animation texture.
## The clock, centre and outer radius still come from the avatar's slam.

const SECONDS := 0.45
const START := 0.3
const CLUMPS := 15
const SILT := Color("#AF8966")
const DUST := Color("#E6D0AE")

static var _shared: ArrayMesh
var _mat := StandardMaterial3D.new()


func _init() -> void:
	name = "SlamDust"
	set_meta(SoloVat.LIVE, true)
	if _shared == null:
		_shared = _ring_mesh()
	mesh = _shared
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat.vertex_color_use_as_albedo = true
	_mat.vertex_color_is_srgb = true
	_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_mat.albedo_color = Color(Color.WHITE, 0.0)
	material_override = _mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	position = Vector3(0, 0.035, 0)
	visible = false


## The ring `t` seconds after the impact (-1: none showing), run out toward `radius`.
func show_at(t: float, radius: float) -> void:
	if t < 0.0 or t >= SECONDS or radius <= 0.0:
		visible = false
		return
	var u := t / SECONDS
	var ease := 1.0 - (1.0 - u) * (1.0 - u)
	var r := radius * lerpf(START, 1.0, ease)
	visible = true
	# All chips leave the floor together. The dust beneath them stays low.
	var lift := 4.0 * u * (1.0 - u)
	var calm := ViewPrefs.reduced_motion
	scale = Vector3(r, maxf(0.01, lift * (0.25 if calm else 1.0)), r)
	var fade := (1.0 - u) * (1.0 - u * 0.32)
	_mat.albedo_color = Color(Color.WHITE, fade * (0.67 if calm else 1.0))


static func _ring_mesh() -> ArrayMesh:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Broken arcs with a bright crest, drifting inner edge and gaps where
	# the paving shows through. Every point stays within the unit disc.
	var step := TAU / CLUMPS
	for i in CLUMPS:
		var span := 0.80 + 0.15 * sin(7.81 * i)
		var height := 0.065 + 0.033 * cos(4.05 * i)
		var reach := 0.93 + 0.065 * cos(i * 11.87)
		for k in 7:
			var t := float(k) / 6.0
			var a := step * (float(i) + span * t)
			var d := Vector3(cos(a), 0.0, sin(a))
			var w := maxf(0.0, sin(PI * t))
			var outer := reach - 0.022 * cos(i * 4.8 + k * 1.68)
			outer = minf(1.0, outer)
			var j := (i * 7 + k) * 3
			_point(s, d * outer, Color(SILT, 0.0))
			_point(s, d * (outer - 0.054 * w) + Vector3.UP * 0.026 * w, Color(DUST, w * 0.90))
			_point(s, d * (outer - (0.21 + height) * w) + Vector3.UP * height * w, Color(SILT, 0.0))
			if k > 0:
				for h in 2:
					for offset in [-3, 0, 1, -3, 1, -2]:
						s.add_index(j + h + offset)
	# Tiny raised facets catch the same warm edge as the Warden's crushed stone.
	for i in 32:
		var a := float(i) * 2.40
		var d := Vector3(cos(a), 0.0, sin(a))
		var p := d * (0.75 + 0.18 * cos(13.45 * i)) + Vector3.UP * (0.15 + 0.13 * sin(8.9 * i))
		var size := 0.016 + 0.009 * sin(9.15 * i)
		var side := Vector3(-d.z, 0.0, d.x) * size
		var j := CLUMPS * 21 + i * 4
		_point(s, p + side, SILT.darkened(0.28))
		_point(s, p - d * size, SILT.darkened(0.58))
		_point(s, p - side, SILT)
		_point(s, p + d * size + Vector3.UP * 1.8 * size, DUST)
		for offset in [0, 1, 2, 0, 2, 3]:
			s.add_index(j + offset)
	return s.commit()


static func _point(s: SurfaceTool, at: Vector3, tint: Color) -> void:
	s.set_normal(Vector3.UP)
	s.set_color(tint)
	s.add_vertex(at)
