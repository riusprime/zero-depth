extends Node3D
## A small three-dimensional core, flowing glass and real orbiting flecks.
## Seconds always come from the reader, including paused and resumed shots.

const SHELL := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back, fog_disabled;
uniform vec3 dye : source_color;
uniform float time;
uniform float power;
uniform int soul;
varying vec3 p;
void vertex() { p = normalize(VERTEX); }
void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL,VIEW),0.0,1.0),2.1);
	float wave = sin(6.5*p.x + cos(4.0*p.z + time * 2.3) + time);
	float flow = sin(9.0*p.y + wave * 2.1 - time*3.1);
	if (soul == 2) {
		flow = sin(p.y*11.0 + wave*0.9 + sin(time*2.35)*4.0);
	} else if (soul == 3) {
		flow = sin(length(p.xy)*15.0 + wave*1.35 + time*5.2);
	}
	float ribbon = pow(max(0.0,flow),6.0);
	ALBEDO = dye * (1.3 + rim * 1.65 + ribbon*0.8);
	ALPHA = clamp(0.17 + 0.62*rim + ribbon*0.56,0.0,1.0)*power;
}
"""

# A faint volume surrounds the glass. Its edge falls to zero in either
# renderer, including when bloom and local lighting are disabled.
const GLOW := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back, fog_disabled;
uniform vec3 dye : source_color;
uniform float gain;
void fragment() {
	float d = max(0.0,dot(NORMAL,VIEW));
	ALBEDO = dye;
	ALPHA = pow(d,5.6)*gain;
}
"""
const MULT := {&"fallen": 0, &"collector": 1, &"forsaken": 2, &"devourer": 3, &"cartographer": 4}
const DIAMETER := 0.278
var _id := &""
var _core: MeshInstance3D
var _shell: MeshInstance3D
var _ink: StandardMaterial3D
var _glass: ShaderMaterial
var _aura: ShaderMaterial
var _haze: MeshInstance3D
var _band: MeshInstance3D
var _dust: Array[MeshInstance3D] = []
var _light: OmniLight3D
var _tint := SoulStyle.DIM


static func emissive(color: Color, energy: float) -> StandardMaterial3D:
	var ink := StandardMaterial3D.new()
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.albedo_color = color
	ink.emission_enabled = true
	ink.emission = color
	ink.emission_energy_multiplier = energy
	return ink


static func sphere(parent: Node3D, size: float, ink: Material) -> MeshInstance3D:
	var ball := SphereMesh.new()
	ball.radius = size * 0.5
	ball.height = size
	ball.radial_segments = 16
	ball.rings = 8
	return piece(parent, ball, ink)


static func piece(parent: Node3D, mesh: Mesh, ink: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.mesh = mesh
	node.material_override = ink
	parent.add_child(node)
	return node


func build(local_light: bool) -> void:
	_ink = emissive(SoulStyle.DIM, 0.35)
	_core = sphere(self, DIAMETER * 0.64, _ink)
	_core.name = "Ember"
	_glass = ShaderMaterial.new()
	_glass.shader = FxTextures.shader(SHELL)
	_shell = sphere(self, DIAMETER, _glass)
	_aura = ShaderMaterial.new()
	_aura.shader = FxTextures.shader(GLOW)
	_haze = sphere(self, DIAMETER * 2.35, _aura)
	var hoop := TorusMesh.new()
	hoop.rings = 28
	hoop.ring_segments = 6
	hoop.inner_radius = 0.145
	hoop.outer_radius = 0.159
	_band = piece(self, hoop, _ink)
	var dust := SphereMesh.new()
	dust.radius = 0.015
	dust.height = 0.03
	dust.radial_segments = 6
	dust.rings = 3
	for k in 6:
		_dust.append(piece(self, dust, _ink))
	if local_light:
		_light = OmniLight3D.new()
		_light.name = "Spill"
		_light.shadow_enabled = false
		_light.omni_range = 1.36
		add_child(_light)
	tune(&"")


func tune(id: StringName) -> void:
	_id = id
	_tint = SoulStyle.color(id)
	_glass.set_shader_parameter("dye", _tint)
	_aura.set_shader_parameter("dye", _tint)
	_haze.visible = id != &""
	_glass.set_shader_parameter("soul", MULT.get(id, -1))
	_ink.albedo_color = _tint.lightened(0.38 if id != &"" else 0.08)
	_ink.emission = _tint
	_band.visible = id == &"cartographer"
	if _light != null:
		_light.light_color = _tint


func flow(time: float, burst := 0.0, toward := Vector2.ZERO) -> void:
	var calm := ViewPrefs.reduced_motion
	var t := time * (0.32 if calm else 1.0)
	var pulse := 0.5 + 0.5 * sin(t * 3.2)
	match _id:
		&"fallen":
			var beat := fposmod(t, 1.58)
			pulse = exp(-85.0 * pow(beat - 0.18, 2)) + 0.77 * exp(-120.0 * pow(beat - 0.47, 2))
		&"forsaken":
			pulse = 0.5 + sin(t * 2.35) * 0.5
		&"devourer":
			pulse = 1.0 - pow(fposmod(t * 0.72, 1.0), 2)
		&"cartographer":
			_band.rotation = Vector3(0.65 + 0.33 * sin(t * 2.1), t * 1.2, 0.72)
			if not toward.is_zero_approx():
				_band.rotation.y = toward.angle()
	var faint := _id == &""
	var glow := 0.33 if faint else 0.78 + 0.24 * pulse + burst * 0.64
	_glass.set_shader_parameter("time", t)
	_glass.set_shader_parameter("power", minf(glow, 1.0))
	_aura.set_shader_parameter("gain", 0.48 * glow)
	_haze.scale = Vector3.ONE * (0.95 + 0.12 * pulse + burst * 0.42)
	_ink.emission_energy_multiplier = 0.25 if faint else 1.45 + 0.72 * pulse + burst * 1.9
	var width := 1.0 + 0.07 * pulse + burst * 0.13
	_core.position = Vector3(cos(t * 2.5), sin(t * 3.1), sin(t * 2.5)) * 0.013
	_core.scale = Vector3.ONE * (0.78 + 0.22 * pulse if _id == &"devourer" else width)
	_shell.scale = Vector3.ONE * (width + (0.17 * pulse if _id == &"fallen" else 0.0))
	var amount := 6 if _id == &"collector" else 3
	if ViewPrefs.effects_density == "low" or calm:
		amount = 2 if _id == &"collector" else 1
	for k in _dust.size():
		var bit := _dust[k]
		bit.visible = k < amount and not faint
		if not bit.visible:
			continue
		var f := fposmod(t * 0.87 + k * 0.39, 1.0)
		var a := t * 2.25 + k * 2.399
		var reach := 0.18
		if _id in [&"collector", &"devourer"]:
			reach = lerpf(0.255, 0.04, f)
			a += f * 3.0
		bit.position = Vector3(cos(a), 0.65 * sin(a * 1.65), sin(a)) * reach
		bit.scale = Vector3.ONE * (0.42 + sin(f * PI) * 0.75)
	if _light != null:
		_light.visible = not faint and ViewPrefs.effects_density != "low"
		_light.light_energy = glow * 0.46
