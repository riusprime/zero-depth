class_name EliteBar
extends Node3D
## v0.9.0 EL (owner W58: "larger, above the elite, distinct colour or frame, readable from the iso camera … Consider
## adding a small elite name"; Q26: "Small name above (Recommended)"): the elite's own health bar, built here in
## place of the G2 mockups (none were approved before the step; the owner judges it in play): a bar WIDTH wide (the
## normal enemy bar is ActorViews.BAR_W, 0.55 m) on a dark track inside a thin gold frame (the elite's gold, never the
## hero's colours), the boss bar's red fill (ThemePalette enemy_bar), a lighter chunk that holds where the last hits
## took HP and then drains (as the boss bar's HealthBarTrail), and the elite's name small above it. Turned to face the
## camera each frame (the iso camera's own basis), drawn over the world (no depth test) so walls never hide it, and
## always shown while the elite is out (not only once hurt). Presentation only: ActorViews feeds it the HP share
## (EI-07).

const WIDTH := 1.4
const HEIGHT := 0.11
const FRAME := 0.03
## Hold once per burst, then follow continuous damage without restarting the pause.
const HOLD_S := 0.1
const DRAIN_S := 0.2
const GOLD := Color("#F2C14E")
const TRACK := Color(0.06, 0.05, 0.05, 0.85)
const CHUNK := Color("#FFD9B0")
const NAME_PX := 28
const NAME_M := 0.18

## The gold frame, track, trailing health and fill used to draw on top of
## one another. Evaluate their boundaries on one camera-facing quad.
const BAR_SHADER := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled;
uniform vec4 gold : source_color;
uniform vec4 track : source_color;
uniform vec4 chunk : source_color;
uniform vec4 fill : source_color;
uniform vec2 border;
uniform vec2 levels = vec2(1.0);
void fragment() {
	vec2 at = (UV - border) / (vec2(1.0) - 2.0 * border);
	vec3 rgb = gold.rgb;
	if (min(at.x, at.y) >= 0.0 && max(at.x, at.y) <= 1.0) {
		rgb = mix(gold.rgb, track.rgb, track.a);
		if (at.x <= levels.y) { rgb = chunk.rgb; }
		if (at.x <= levels.x) { rgb = fill.rgb; }
	}
	ALBEDO = rgb;
	ALPHA = 1.0;
}
"""

static var _shader: Shader
var _material: ShaderMaterial
var _name := Label3D.new()
var _frac := 1.0
var _shown := 1.0
var _hold := 0.0
var _rate := 0.0


func setup(name_text: String) -> void:
	var bar := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(WIDTH + FRAME * 2.0, HEIGHT + FRAME * 2.0)
	bar.mesh = quad
	_material = bar_material()
	bar.material_override = _material
	bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bar)
	_name.text = name_text
	_name.font_size = NAME_PX
	_name.pixel_size = NAME_M / NAME_PX
	_name.no_depth_test = true
	_name.render_priority = 4
	_name.modulate = GOLD.lightened(0.35)
	_name.outline_size = 8
	_name.outline_modulate = Color(0, 0, 0, 0.9)
	_name.position = Vector3(0, HEIGHT + NAME_M * 0.9, 0)
	_name.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_name)
	_layout()


## The HP share now (0..1). A drop holds the chunk; a heal moves both.
func set_fraction(frac: float) -> void:
	var f := clampf(frac, 0.0, 1.0)
	var before_shown := _shown
	var before_frac := _frac
	if f < _frac:
		if _shown <= _frac:
			_hold = HOLD_S
			_rate = 0.0
		_rate = maxf(_rate, (_shown - f) / DRAIN_S)
	elif f > _frac:
		_shown = f
		_hold = 0.0
		_rate = 0.0
	_frac = f
	if f != before_frac or _shown != before_shown:  # The layout is a function of these two only
		_layout()


func fraction() -> float:
	return _frac


## The chunk's share now (tests).
func chunk_fraction() -> float:
	return _shown


func name_text() -> String:
	return _name.text


func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	advance_bar(delta, cam != null, cam.global_basis if cam != null else Basis.IDENTITY)


func advance_bar(delta: float, has_camera: bool, facing: Basis) -> void:
	if has_camera and global_basis != facing:
		global_basis = facing
	if _shown <= _frac:
		return
	if _hold > 0.0:
		var waited := minf(_hold, delta)
		_hold -= waited
		delta -= waited
		if delta <= 0.0:
			return
	_shown = maxf(_frac, _shown - _rate * delta)
	_layout()


## The fill and the chunk grow from the bar's left end (in the billboard's own plane).
func _layout() -> void:
	_material.set_shader_parameter(&"levels", Vector2(maxf(_frac, 0.001), maxf(_shown, 0.001)))


static func bar_material() -> ShaderMaterial:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = BAR_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = _shader
	mat.render_priority = 3
	mat.set_shader_parameter(&"gold", GOLD)
	mat.set_shader_parameter(&"track", TRACK)
	mat.set_shader_parameter(&"chunk", CHUNK)
	mat.set_shader_parameter(&"fill", ThemePalette.color(&"enemy_bar"))
	mat.set_shader_parameter(
		&"border", Vector2(FRAME / (WIDTH + 2.0 * FRAME), FRAME / (HEIGHT + 2.0 * FRAME))
	)
	return mat
