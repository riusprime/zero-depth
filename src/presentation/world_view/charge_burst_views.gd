class_name ChargeBurstViews
extends Node3D
## The burst at the end of a boss's charge (any boss whose charge bursts), drawn from WorldReader (EI-07: where it
## ends, when it locks and when it bursts are the sim's, BossChargeBurst).
## - Through the wind-up: a red-orange ring of the burst's exact radius where the lane ends (the telegraph's
##   "burst"), the floor inside it darkened and cracked as the slam will crack it. It follows the aim, dull and slowly
##   pulsing, while the aim tracks; once the aim locks it flashes white-hot and pulses fast, like every other
##   telegraph's lock.
## - Armed (the run has stopped, WorldReader.boss_charge_bursts): the circle stays where it was armed and darkens from
##   its middle out as the burst comes.
## - The burst, once, where an armed circle went off, sized to the radius: the charge slams into the stone floor
##   (GroundSlamViews: faceted chunks of the floor kicked up and falling back, a fractured floor, a brief dust kick; no
##   fire or light), the amber Warden's and the Warlord's lunge alike.
## - The amber Warden's shade (The Fallen remembering the ward, WorldReader.boss_fallen "shade" and "burst"): the same
##   circle at its run's end, locked as its aim locks, then armed and smashing down the same way.
## Every slot is built hidden at the start. Reduced motion stills the pulse. Nothing here decides.

const SLOTS := 4
## The danger circle (a unit disc; the node's scale is the radius): an inset ring in the tint, dull while `locked` is 0
## and pulsing fast and flashing white-hot once it is 1, over the floor darkened and cracked as the slam will crack it
## (GroundSlamViews' dark crack lines), darkening further from the middle out with `fill` (an armed burst counting
## down).
const CIRCLE_SHADER := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec4 tint : source_color = vec4(1.0, 0.29, 0.14, 1.0);
uniform float alpha = 1.0;
uniform float locked = 0.0;
uniform float flash = 0.0;
uniform float fill = 0.0;
uniform float clock = 0.0;
uniform sampler2D grain_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D cracks_tex : source_color, filter_linear_mipmap;
uniform bool cracks_on = false;
varying vec2 stone;
varying float radius_m;
void vertex() {
	stone = (MODEL_MATRIX * vec4(VERTEX,1.0)).xz;
	radius_m = length(MODEL_MATRIX[0].xyz);
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float r = length(q);
	float a = atan(q.y, q.x + 0.000001) / 6.2831853;
	float grain = texture(grain_tex,stone*0.33).r;
	float pulse = 0.8 + 0.2 * sin(clock * (5.0 + 8.0 * locked));
	float w = a * 9.0 + 0.18 * sin(r * 13.0 + a * 21.0) + 0.1 * sin(r * 29.0);
	float crack = (1.0-smoothstep(0.014,0.075,abs(fract(w)-0.5))) * smoothstep(0.12,0.3,r);
	if (cracks_on) {
		vec4 tx = texture(cracks_tex,clamp(UV,vec2(0.004),vec2(0.996))*0.5);
		crack = max(crack*0.25,tx.a*smoothstep(0.32,0.78,tx.r));
	}

	// Continuous seam in metres. Only the inner stone can chip away.
	float inset = (1.0-r)*radius_m;
	float aa = clamp(0.58*fwidth(inset),0.008,0.054);
	float seam = 1.0-smoothstep(0.061-aa,0.061+aa,inset);
	float chip = texture(grain_tex,stone*0.88+vec2(0.43,0.16)).r;
	float cut = inset - (grain*0.19+chip*0.14-0.165)*smoothstep(0.06,0.23,inset);
	float kerf = 1.0-smoothstep(0.025,0.080+aa,abs(cut-0.112));
	// Sixteen short detents step inward. Broken flanks reflect the lock
	// towards the pressure cracks, leaving the central countdown exposed.
	float tooth = abs(fract(a*16.0+0.5)-0.5);
	float shoulder = 1.0-smoothstep(0.074,0.16,tooth);
	float joint = 1.0-smoothstep(0.014,0.058,tooth);
	float seat = 0.162+0.096*shoulder;
	float bevel = (1.0-smoothstep(0.013,0.042+aa,abs(cut-seat))) * (1.0-joint);
	float glint = bevel * (0.25+0.75*shoulder) * smoothstep(0.19,0.69,chip);
	float split = abs(fract(a*23.0+grain*0.54+chip*0.23+cut*0.19)-0.5);
	float hair = (1.0-smoothstep(0.013,0.061,split)) * smoothstep(0.23,0.68,grain);
	float bank = 1.0-smoothstep(0.11,0.44+0.23*chip,cut);
	float pressure = max(hair,crack)*bank + joint*shoulder*bank*0.59;

	float inside = step(r,0.9);
	float dark = (0.081 + 0.118*grain + 0.44*crack + 0.20*step(r,fill))*inside;
	float heat = (0.66+0.34*locked)*pulse;
	vec3 ember = mix(tint.rgb,vec3(1.50,0.31,0.072),0.34+0.36*locked);
	vec3 hot = mix(ember,vec3(1.53,0.95,0.57),flash);
	vec3 ground = mix(vec3(0.07,0.06,0.06),vec3(1.0,0.95,0.85),0.42*flash*inside);
	float ash = 1.0-smoothstep(0.019,0.064,abs(r-0.738-0.103*grain));
	ground += hot*(0.4*ash*grain+0.41*crack*step(r,fill));
	ground = mix(ground,vec3(0.023,0.008,0.005),kerf*0.93);
	ground += hot*(0.07*bank+0.73*glint+pressure*0.75)*(heat+0.38*flash);
	float shade = dark+0.19*flash*inside+kerf*0.70+bank*0.09+0.55*glint+0.62*pressure;
	ALBEDO = mix(ground,hot*(0.74+0.32*heat+0.28*grain),seam);
	ALPHA = alpha * clamp(max(seam*(0.88+0.11*locked),shade),0.0,0.97) * step(r,1.0);
}
"""

## The lock's flash (s).
const FLASH_S := 0.18

static var _shader: Shader

## The charges' ground slams.
var slams := GroundSlamViews.new()
## True once a frame with nothing to show drew it all hidden: later frames return at once.
var quiet := false
## The circles drawn this frame: [centre (sim), radius, locked, fill 0..1 (an armed one), its key].
var _circles: Array = []
var _discs: Array[MeshInstance3D] = []
## Key -> the seconds since it locked (its flash), and the armed bursts last seen (key -> [centre, radius, left]).
var _locked_at := {}
var _armed := {}
var _clock := 0.0


func _init() -> void:
	name = "ChargeBurstViews"
	for k in SLOTS:
		_discs.append(_circle())
	slams.driven = true
	add_child(slams)


func sync(reader: WorldReader) -> void:
	_circles = []
	for i in reader.boss_indices():
		var tg := reader.telegraph(i)
		var b: Dictionary = tg.get("burst", {})
		if tg.get("shape", &"") != &"lane" or b.is_empty() or float(b["radius"]) <= 0.0:
			continue
		var locked := bool(tg.get("locked", true))
		_circles.append([b["center"], float(b["radius"]), locked, 0.0, "w%d" % reader.actor_id(i)])
	var rows := reader.boss_charge_bursts()
	var fallen := reader.boss_fallen()
	if not fallen.is_empty():  # The amber Warden's shade, as The Fallen remembers the ward: a charge with no actor
		var sh: Dictionary = fallen["shade"]
		if not sh.is_empty() and float(sh["burst_radius"]) > 0.0:
			_circles.append([sh["end"], float(sh["burst_radius"]), bool(sh["locked"]), 0.0, "fs"])
		var bu: Dictionary = fallen["burst"]
		if not bu.is_empty():
			var row := bu.duplicate()
			row["boss"] = -1
			rows.append(row)
	var seen := {}
	for row: Dictionary in rows:
		var key := "a%d" % int(row["boss"])
		seen[key] = true
		_armed[key] = [row["centre"], float(row["radius"]), int(row["left"])]
		_circles.append(
			[row["centre"], float(row["radius"]), true, float(row["progress"]) / 1000.0, key]
		)
	for key: String in _armed.keys():
		if seen.has(key):
			continue
		var last: Array = _armed[key]
		if int(last[2]) <= 2:  # it went off (a burst cancelled early leaves without one)
			_slam(last[0], float(last[1]))
		_armed.erase(key)


func _slam(centre: Vector2, radius: float) -> void:
	slams.slam(SimPlane.to_3d(centre, 0.0), radius)


func _process(delta: float) -> void:
	advance(delta)


## Frame-time animation (the tests and the shot scripts call it too).
func advance(delta: float) -> void:
	slams.advance(delta)
	if _circles.is_empty() and not slams.busy():
		if quiet:
			return
		quiet = true
	else:
		quiet = false
	_clock += delta * (0.0 if ViewPrefs.reduced_motion else 1.0)
	var live := {}
	for k in SLOTS:
		var mi := _discs[k]
		mi.visible = k < _circles.size()
		if not mi.visible:
			continue
		var c: Array = _circles[k]
		var key: String = c[4]
		live[key] = true
		var locked := bool(c[2])
		if locked and not _locked_at.has(key):
			_locked_at[key] = 0.0
		elif locked:
			_locked_at[key] = float(_locked_at[key]) + delta
		var flash := 0.0
		if locked:
			flash = 1.0 - clampf(float(_locked_at[key]) / FLASH_S, 0.0, 1.0)
		var radius: float = c[1]
		mi.position = SimPlane.to_3d(c[0], 0.05 + 0.003 * k)
		mi.scale = Vector3.ONE * radius
		WardenLooks.param(mi, &"locked", 1.0 if locked else 0.0)
		WardenLooks.param(mi, &"flash", flash)
		WardenLooks.param(mi, &"fill", float(c[3]))
		WardenLooks.param(mi, &"alpha", 1.0 if locked else 0.7)
		WardenLooks.param(mi, &"clock", _clock)
	for key: String in _locked_at.keys():
		if not live.has(key):
			_locked_at.erase(key)


## Tests and the shot scripts: the circles drawn now, each [centre (sim), radius, locked, fill].
func circles() -> Array:
	var out := []
	for k in mini(SLOTS, _circles.size()):
		var mi := _discs[k]
		(
			out
			. append(
				[
					SimPlane.to_sim(mi.position),
					mi.scale.x,
					(
						float(
							(mi.material_override as ShaderMaterial).get_shader_parameter("locked")
						)
						> 0.5
					),
					float((mi.material_override as ShaderMaterial).get_shader_parameter("fill")),
				]
			)
		)
	return out


func shown() -> int:
	return _discs.filter(func(n: MeshInstance3D) -> bool: return n.visible).size()


## A hidden danger circle (radius 1; the node's scale is the radius) wearing its own CIRCLE_SHADER material.
func _circle() -> MeshInstance3D:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = CIRCLE_SHADER
	var m := ShaderMaterial.new()
	m.shader = _shader
	m.set_shader_parameter("tint", WardenLooks.DANGER)
	m.set_shader_parameter("grain_tex", ProjectileMeshes.noise())
	var cracks := BossStrikeMeshes.texture("fx_ground_cracks")
	if cracks != null:
		m.set_shader_parameter("cracks_tex", cracks)
		m.set_shader_parameter("cracks_on", true)
	m.render_priority = -1
	var mi := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * 2.0
	mi.mesh = plane
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	add_child(mi)
	return mi
