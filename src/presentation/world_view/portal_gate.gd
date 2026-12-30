class_name PortalGate
extends Node3D
## The gateway to the next floor. v0.9.0 PT (owner C1-C5, Q15: "shape it into a vertical oval shaped portal like rick
## and morty with a bit of random swirl at edges … and add some particles of the color portal"): no stone frame; the
## swirl (v0.2.0 L8's shader: fbm noise, two counter-rotating layers, three arms, a bright rim) fills a tall, narrow
## vertical oval OVAL_W × OVAL_H whose edge is never flat (noise round the rim, drifting with time), with a soft glow
## round it, its light, its floor glow and motes in its colour drifting off the rim.
## The swirl, its light and its floor glow are the hero visor's light blue (v0.3.5 PT, F19: ThemePalette
## "player_core"). The Void exit has a dark receding core, a pale-violet tear, fragments
## drawn toward the aperture, a glimpse of the suspended city and a local lens.
##
## Growth (Q15: "it should appear from a point and grow out of it in a circle that grows into the full oval … the
## edges should have an effect while they grow from that point like the cards burning but reversed, same way to
## dissapear, it collapses into a specific point"): form() runs 0 (nothing: hidden) .. 1 (the full oval). From a dot
## of light it grows as a circle the oval's width (up to CIRCLE_AT), then stretches to its full height, its edge a
## ragged glowing burn front (CardFx's BURN_SHADER, reversed) that calms once formed. Collapsing runs it backwards.
## form() = min(growth, 1 - collapse): growth comes from the sim (WorldReader.portal_form_progress: the hero can walk
## in once it is 1, EI-03); collapse from the way in (PortalTransitView) or, for the gate not taken, close() over
## CLOSE_SECONDS (presentation time: by then the sim has already closed it).
## Reduced motion (ViewPrefs): no growth or collapse of the shape: the full oval fades in and out, no motes.
## Presentation only (EI-07): it reads nothing from the sim and decides nothing.
##
## Local frame: the oval spans local Z (across) and Y (up), the gate faces local +X; setup() turns +X to the sim facing.

const Relief := preload("res://src/presentation/world_view/portal_relief.gd")

## Starting values: the oval's width and height (m), its centre's height, and the quad it is drawn on
## (QUAD_MARGIN times the oval, room for the ragged edge and its glow).
const OVAL_W := 1.6
const OVAL_H := 3.4
const OVAL_Y := OVAL_H * 0.5 + 0.06
const QUAD_MARGIN := 1.4
## Only the energized rim widens. The trigger remains the original walk-through oval.
const VOID_WIDTH := 1.32
## The growth's shape: a circle the oval's width by CIRCLE_AT, then the stretch to its full height from STRETCH_FROM.
const CIRCLE_AT := 0.45
const STRETCH_FROM := 0.35
## The burning edge fades out over the last part of the growth (from BURN_CALM_FROM).
const BURN_CALM_FROM := 0.82
## The burn's ember colour (CardFx's, mixed into the portal's own light shade by BURN_MIX).
const BURN_ORANGE := Color("#FF8A3D")
const BURN_MIX := 0.3
## The gate not taken closes over this long (presentation time; the sim closed it already).
const CLOSE_SECONDS := 0.6
const LIGHT_ENERGY_OPEN := 2.2
## The arrival portal's light (a later floor's step-out: PortalTransitView).
const LIGHT_ENERGY_ARRIVAL := 1.4
## The flare when the hero goes in: extra light energy, fading over FLARE_SECONDS.
const FLARE_ENERGY := 5.0
const FLARE_SECONDS := 1.2
## Violet core and the pale fracture at the outer edge.
const DEEP_VIOLET := Color("#8B3DFF")
const DEEP_RIM := Color("#FD97FF")
## The rim motes: how many live at once, how long each lives (s), the points round the oval they leave from.
const MOTES := 28
const MOTE_LIFE := 1.5
const MOTE_POINTS := 40
## The motes emit only once the portal is (nearly) whole.
const MOTES_FROM := 0.97

const SHADER := """
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_prepass_alpha, shadows_disabled, fog_disabled;

uniform vec2 quad_size = vec2(2.24, 4.76);
uniform vec2 half_now = vec2(0.8, 1.7);
uniform vec4 color_deep : source_color = vec4(0.03, 0.08, 0.52, 1.0);
uniform vec4 color_mid : source_color = vec4(0.13, 0.36, 1.0, 1.0);
uniform vec4 color_light : source_color = vec4(0.74, 0.9, 1.0, 1.0);
uniform vec4 edge_color : source_color = vec4(1.0, 0.8, 0.6, 1.0);
uniform float swirl_speed = 1.0;
uniform float step_time = 0.0;
uniform float proximity = 0.0;
uniform float darkness = 0.0;
uniform float energy = 1.6;
uniform float burn = 0.0;
uniform float fade = 1.0;
uniform vec4 rim_color : source_color = vec4(0.0, 0.0, 0.0, 0.0);
uniform vec3 hero_offset = vec3(100.0, 0.0, 100.0);
varying vec3 eye;
varying vec3 feet;
varying vec3 head;

void vertex() {
	eye = mat3(MODELVIEW_MATRIX) * VERTEX;
	feet = mat3(VIEW_MATRIX) * hero_offset;
	head = mat3(VIEW_MATRIX) * (hero_offset + vec3(0.0, 1.75, 0.0));
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * vnoise(p);
		p = p * 2.03 + vec2(1.7, 9.2);
		a *= 0.5;
	}
	return v;
}

vec2 rot(vec2 p, float a) {
	float c = cos(a);
	float s = sin(a);
	return vec2(c * p.x - s * p.y, s * p.x + c * p.y);
}

// Silhouette beyond the bright gas. Faceted towers descend at staggered depths from
// the far lip. Translate in opposite directions to the flow to suggest parallax.
float citadel(vec2 p, float t) {
	float x = p.x * 8.0 + 0.43 * sin(0.31 * t) + 1.2 * (1.0 - p.y);
	float id = floor(x);
	float height = 0.36 + hash(vec2(id, 17.1)) * 0.35;
	float ledge = 0.77 - 0.055 * abs(id);
	float outside = abs(fract(x) - 0.5);
	float towers = smoothstep(height - 0.03, height, p.y) * (1.0 - smoothstep(0.34, 0.43, outside));
	return max(smoothstep(ledge, ledge + 0.04, p.y), towers);
}

vec3 abyss(vec2 q, float ang, float r, float d, float t, float n1, float n2) {
	// Fine streams and dark gaps wrap a ring of light around the point of no return.
	float ebb = pow(0.5 + 0.5 * sin(t * 1.08), 3.0);
	float flow = ang * 3.0 + 9.0 * log(0.19 + r) + t * 1.85 + n2 * 3.6;
	float curl = 0.5 + 0.5 * sin(flow);
	float cold = smoothstep(0.2, 0.79, n1 * 0.57 + n2 * 0.57);
	float film = 0.5 + 0.5 * cos(flow * 2.0 + n1 * 4.7 - t * 1.12);
	float sink = 0.4 + (n1 - 0.5) * 0.15 + 0.035 * sin(ang * 2.0 + t * 0.7);
	float eclipse = smoothstep(sink - 0.05, sink + 0.17, r);
	vec3 gas = mix(vec3(0.026, 0.004, 0.094), vec3(0.32, 0.076, 0.76), curl * cold);
	gas += vec3(0.30, 0.10, 0.56) * film * film * cold * (0.32 + ebb * 0.82);
	gas *= 1.0 - 0.85 * citadel(q, t);
	vec3 space = mix(vec3(0.002, 0.0004, 0.008), gas, eclipse);
	float fracture = 1.0 - smoothstep(0.0, 0.12 + n2 * 0.12, d);
	float horizon = 1.0 - smoothstep(0.0, 0.064, abs(r - sink - 0.03));
	space += vec3(0.42, 0.11, 0.82) * horizon * (0.16 + curl * 0.74);
	space += vec3(0.38, 0.042, 0.78) * fracture * (0.47 + film * 0.83);
	space += rim_color.rgb * smoothstep(0.79, 0.98, fracture) * (0.74 + ebb * 0.37);
	return space * (1.0 + 0.26 * proximity);
}

void fragment() {
	// Metres from the oval's centre (y up), then the oval's own frame: 1 on its edge.
	vec2 p = (UV - 0.5) * quad_size * vec2(1.0, -1.0);
	vec2 hs = max(half_now, vec2(0.002));
	vec2 q = p / hs;
	float r = length(q);
	float t = step_time * swirl_speed * 1.25;
	// Looking through the gate at the player must leave a legible silhouette.
	vec3 up = head - feet;
	float h = clamp(dot(eye.xy - feet.xy, up.xy) / max(0.001, dot(up.xy, up.xy)), 0.0, 1.0);
	vec3 rel = eye - (feet + up * h);
	float guard = smoothstep(-0.45, 0.14, rel.z) * (1.0 - smoothstep(0.35, 0.87, length(rel.xy)));
	float clear = fade * (1.0 - guard * 0.76);
	// The edge swirls: noise round the rim (seamless round the angle) drifting with time, never a flat border.
	float ang = atan(q.y, q.x + 0.000001);
	vec2 ring = vec2(cos(ang), sin(ang));
	float wob = (fbm(ring * 1.7 + vec2(t * 0.32, -t * 0.21)) - 0.5) * 0.2 + 0.03 * sin(ang * 7.0 - t * 2.4);
	// CardFx's burn front, reversed: while forming the edge is ragged by a finer noise and glows like an ember.
	float bn = vnoise(p * 5.0 + vec2(t * 0.6, -t * 0.4)) * 0.32 + vnoise(p * 13.0) * 0.14;
	float edge = 1.0 + wob * mix(0.53, 1.13, darkness) - burn * (bn - 0.12);
	float d = edge - r;
	// Outside the edge: a soft glow (metres: it keeps its width as the oval grows), else nothing.
	float dm = -d * min(hs.x, hs.y);
	float halo = d < 0.0 ? 1.0 - smoothstep(0.0, 0.17 + 0.10 * darkness + 0.12 * burn, dm) : 0.0;
	halo *= 1.0 - smoothstep(0.43, 0.5, max(abs(UV.x - 0.5), abs(UV.y - 0.5)));
	if (d < 0.0 && halo <= 0.002) {
		discard;
	}
	// Two noise layers twisted into a vortex that turns faster near the centre.
	vec2 s1 = rot(q, t * 1.3 + (1.4 + 0.16 * proximity) / (r + 0.45));
	vec2 s2 = rot(q, -t * 0.7 + 0.9 / (r + 0.6));
	float n1 = fbm(s1 * 2.2 + vec2(0.0, t * 0.15));
	float n2 = fbm(s2 * 3.6 - vec2(t * 0.1, 0.0));
	// Spiral arms: bands that wind round the centre.
	float arms = 0.5 + 0.5 * sin(ang * 3.0 + log(r + 0.05) * 5.0 - t * 4.0 + n1 * 3.0);
	float v = clamp(arms * 0.6 + n1 * 0.5 + n2 * 0.25 - 0.2, 0.0, 1.0);
	vec3 ocean = mix(vec3(0.001, 0.014, 0.093), color_deep.rgb, 0.55);
	vec3 col = mix(ocean, color_mid.rgb * vec3(0.78, 0.68, 0.98), smoothstep(0.10, 0.68, v));
	col = mix(col, color_light.rgb, smoothstep(0.62, 0.95, v));
	// A lighter core and a bright rim along the edge.
	float core = 1.0 - smoothstep(0.0, 0.55, r);
	col = mix(col, color_light.rgb, core * 0.66);
	// Fine curved caustics in the two original layers catch light independently of the arms.
	float caustic = abs(n1 + n2 * 0.42 + 0.16 * arms - 0.79);
	float ripple = (1.0 - smoothstep(0.0, 0.062, caustic)) * (0.43 + 0.57 * n2);
	col += vec3(0.38, 0.69, 0.92) * ripple * (0.29 + 0.2 * proximity);
	col *= 0.92 + 0.11 * proximity;
	float rim = 1.0 - smoothstep(0.0, 0.084, d + (n2 - 0.5) * 0.055);
	vec3 rim_col = mix(color_light.rgb * 1.4, rim_color.rgb * 1.6, rim_color.a);
	col = mix(col, rim_col, rim * 0.91);
	if (darkness > 0.5) {
		col = abyss(q, ang, r, d, t, n1, n2);
	}
	// The burning edge: a hot band just inside the front while it grows or collapses.
	float ember = burn * (1.0 - smoothstep(0.0, 0.1 + 0.12 * burn, d));
	col = mix(col, edge_color.rgb * 1.8, ember);
	col *= energy * 1.15;
	if (d < 0.0) {
		vec3 glow = mix(mix(color_mid.rgb, rim_col, 0.37), edge_color.rgb * 1.3, burn);
		ALBEDO = glow * energy;
		ALPHA = clear * halo * halo * (0.45 + 0.22 * burn);
	} else {
		ALBEDO = col;
		ALPHA = clear * mix(0.6, 1.0, smoothstep(0.0, 0.06, d));
	}
}
"""

const GLOW_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 glow_color : source_color = vec4(0.16, 0.36, 1.0, 1.0);
uniform float strength = 0.55;
uniform float step_time = 0.0;
uniform float darkness = 0.0;

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float a = pow(1.0 - smoothstep(0.0, 1.0, r), 1.55);
	float ang = atan(p.y, p.x + 0.000001);
	float flow = 0.5 + 0.5 * sin(ang * 3.0 + step_time * 2.0 + r * 9.0);
	float ripples = 0.5 + 0.5 * sin(r * 29.0 - step_time * 2.9 + flow * 4.0);
	float reflection = mix(ripples * ripples * (0.32 + flow * 0.38), flow * flow, darkness);
	float foot = exp2(-18.0 * p.y * p.y - 90.0 * (p.x + 0.25) * (p.x + 0.25));
	ALBEDO = glow_color.rgb * strength * (a * (0.59 + reflection * 0.90) + foot * 0.88);
}
"""

var portal: MeshInstance3D
var portal_material: ShaderMaterial
var glow_material: ShaderMaterial
var glow_disc: MeshInstance3D
var light: OmniLight3D
## The motes drifting off the rim, in the portal's colour.
var motes: CPUParticles3D
## The Deep gate's look is on.
var deep := false
## A later floor's arrival portal (PortalTransitView): no floor glow or motes, a softer light.
var arrival := false
## The growth (0..1, the sim's forming) and the collapse (0 whole.. 1 gone to a point).
var growth := 0.0
var collapse := 0.0
var _sealed := true
var _closing := false
var _flare := 0.0
var _mote_ramp := Gradient.new()
var _relief: Relief
var _near := 0.0
var _last_hero := Vector2.INF
var _density := ""
var _calm := false


## The visor's light blue, and the swirl's shades of it, dark to light.
static func visor_blue() -> Color:
	return ThemePalette.color(&"player_core")


static func swirl_colors() -> Array[Color]:
	var c := visor_blue()
	return [c.darkened(0.78), c, c.lightened(0.78)]


static func deep_colors() -> Array[Color]:
	return [DEEP_VIOLET.darkened(0.75), DEEP_VIOLET, DEEP_VIOLET.lightened(0.55)]


## The oval's half extents (m: across, up) at form `f` (0..1): a point, a circle the oval's width by
## CIRCLE_AT, then stretched to the full height. Reduced motion (`calm`) keeps the full oval (it fades instead).
static func half_extents(f: float, calm: bool = false) -> Vector2:
	if calm:
		return Vector2(OVAL_W, OVAL_H) * 0.5
	var a := smoothstep(0.0, CIRCLE_AT, f)
	var b := smoothstep(STRETCH_FROM, 1.0, f)
	return Vector2(OVAL_W * 0.5 * a, lerpf(OVAL_W * 0.5, OVAL_H * 0.5, b) * a)


func _init() -> void:
	_build_portal()
	_build_glow()
	_build_motes()
	_relief = Relief.new(self, OVAL_Y)
	_relief.configure(false, visor_blue())
	set_meta(&"shader_warm", true)
	_apply()


## Places the gate at `sim_pos` facing the sim direction `facing_angle` (1/4096 turn).
func setup(sim_pos: Vector2, facing_angle: int) -> void:
	position = SimPlane.to_3d(sim_pos)
	rotation = Vector3(0, SimPlane.yaw_of(facing_angle), 0)


## The Deep gate's colours (once, at setup).
func set_deep() -> void:
	if deep:
		return
	deep = true
	var oval := portal.mesh as QuadMesh
	oval.size = Vector2(OVAL_W * VOID_WIDTH, OVAL_H) * QUAD_MARGIN
	portal_material.set_shader_parameter("quad_size", oval.size)
	var shades := deep_colors()
	portal_material.set_shader_parameter("color_deep", shades[0])
	portal_material.set_shader_parameter("color_mid", shades[1])
	portal_material.set_shader_parameter("color_light", shades[2])
	portal_material.set_shader_parameter("rim_color", Color(DEEP_RIM, 1.0))
	portal_material.set_shader_parameter("edge_color", DEEP_RIM)
	portal_material.set_shader_parameter("darkness", 1.0)
	glow_material.set_shader_parameter("darkness", 1.0)
	_relief.configure(true, DEEP_VIOLET)
	light.light_color = DEEP_VIOLET
	glow_material.set_shader_parameter("glow_color", DEEP_VIOLET)
	_tint_motes(DEEP_VIOLET)
	_apply()


## A later floor's arrival portal (no floor glow, no motes, a softer light).
func set_arrival() -> void:
	arrival = true
	glow_disc.visible = false
	_apply()


## The portal's own colour (its light's).
func portal_color() -> Color:
	return light.light_color


## Sealed: the sim hasn't opened it (the boss lives), or it closed (the other gate was taken). Opening shows it at
## its growth (set_growth); sealing an open gate collapses it into a point over CLOSE_SECONDS.
func set_sealed(sealed: bool) -> void:
	if sealed and not _sealed:
		_closing = is_inside_tree() and form() > 0.0
		if not _closing:
			collapse = 1.0
	elif not sealed:
		_closing = false
		collapse = 0.0
	_sealed = sealed
	_apply()


func is_sealed() -> bool:
	return _sealed


## Either gate can finish forming later than the other. The unused gate
## closes independently, respecting a saved or restored per-route clock.
func sync(reader: WorldReader, opened: bool) -> void:
	if (deep or reader.has_boss_room()) and is_sealed() == opened:
		set_sealed(not opened)
	if opened:
		var route := WorldReader.ROUTE_DEEP if deep else WorldReader.ROUTE_NORMAL
		set_growth(reader.portal_form_progress(route))
		approach(reader.player_pos())


## Only the light, current and lens respond to approach. The simulation owns entry.
func approach(at: Vector2) -> void:
	var hero := SimPlane.to_3d(at)
	if at != _last_hero:
		_last_hero = at
		var offset := hero - position - Vector3.UP * OVAL_Y
		portal_material.set_shader_parameter("hero_offset", offset)
		_relief.hero_at(offset)
	var amount := 1.0 - smoothstep(0.95, 4.75, position.distance_to(hero))
	if absf(amount - _near) > 0.004:
		_near = amount
		_apply()


## The growth from the sim (0..1; WorldReader.portal_form_progress).
func set_growth(k: float) -> void:
	var next := clampf(k, 0.0, 1.0)
	if growth != next:
		growth = next
		_apply()


## The collapse (0 whole.. 1 gone to a point): the way in (PortalTransitView), the arrival's end.
func set_collapse(k: float) -> void:
	collapse = clampf(k, 0.0, 1.0)
	_apply()


## How formed the portal is now (0 nothing.. 1 the full oval).
func form() -> float:
	return minf(growth, 1.0 - collapse)


## A flare of light (the hero going in: PortalTransitView).
func flare() -> void:
	_flare = FLARE_SECONDS


func _process(delta: float) -> void:
	if visible and (_calm != ViewPrefs.reduced_motion or _density != ViewPrefs.effects_density):
		_apply()
	if visible and not ViewPrefs.reduced_motion:
		var step_time := _relief.step(delta)
		portal_material.set_shader_parameter("step_time", step_time)
		glow_material.set_shader_parameter("step_time", step_time)
	if _closing:
		collapse = minf(1.0, collapse + delta / CLOSE_SECONDS)
		_closing = collapse < 1.0
		_apply()
	if _flare <= 0.0:
		return
	_flare = maxf(0.0, _flare - delta)
	_apply()


## Shows the oval at form(): its shape and burning edge (or, with reduced motion, its fade), its light, its floor
## glow and whether the motes emit.
func _apply() -> void:
	var calm := ViewPrefs.reduced_motion
	_calm = calm
	_density = ViewPrefs.effects_density
	var f := form()
	visible = f > 0.0
	var hs := half_extents(f, calm)
	if deep:
		hs.x *= lerpf(1.0, VOID_WIDTH, 1.0 if calm else smoothstep(0.23, 0.85, f))
	_relief.apply(deep, arrival, hs, f, _near)
	portal_material.set_shader_parameter("proximity", _near)
	portal_material.set_shader_parameter("half_now", hs)
	portal_material.set_shader_parameter(
		"burn", 0.0 if calm else 1.0 - smoothstep(BURN_CALM_FROM, 1.0, f)
	)
	portal_material.set_shader_parameter("fade", smoothstep(0.0, 1.0, f) if calm else 1.0)
	var k := 0.0 if calm else _flare / FLARE_SECONDS
	var base := LIGHT_ENERGY_ARRIVAL if arrival else LIGHT_ENERGY_OPEN
	# The light grows with the oval, from the dot of light up.
	var lift := (0.78 if deep else 0.52) * _near
	light.light_energy = (base + lift) * (0.35 + 0.65 * f) * float(f > 0.0) + FLARE_ENERGY * k * k
	glow_material.set_shader_parameter("strength", (0.58 + 0.23 * _near) * f + 0.6 * k)
	motes.emitting = visible and not deep and not arrival and not calm and f >= MOTES_FROM


func _build_portal() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(OVAL_W, OVAL_H) * QUAD_MARGIN
	portal_material = ShaderMaterial.new()
	portal_material.shader = FxTextures.shader(SHADER)
	portal_material.set_shader_parameter("quad_size", quad.size)
	var shades := swirl_colors()
	portal_material.set_shader_parameter("color_deep", shades[0])
	portal_material.set_shader_parameter("color_mid", shades[1])
	portal_material.set_shader_parameter("color_light", shades[2])
	portal_material.set_shader_parameter("edge_color", shades[2].lerp(BURN_ORANGE, BURN_MIX))
	portal = MeshInstance3D.new()
	portal.name = "Oval"
	portal.mesh = quad
	portal.material_override = portal_material
	portal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The quad faces +Z; a quarter turn makes it face the gate's +X, spanning local Z.
	portal.rotation = Vector3(0, PI * 0.5, 0)
	portal.position = Vector3(0, OVAL_Y, 0)
	add_child(portal)
	light = OmniLight3D.new()
	light.light_color = visor_blue()
	light.omni_range = 5.5
	light.omni_attenuation = 1.4
	light.shadow_enabled = false
	light.position = Vector3(0.9, 1.5, 0)
	add_child(light)


func _build_glow() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(4.2, 3.8)
	glow_material = ShaderMaterial.new()
	glow_material.shader = FxTextures.shader(GLOW_SHADER)
	glow_material.set_shader_parameter("glow_color", visor_blue())
	glow_disc = MeshInstance3D.new()
	glow_disc.mesh = plane
	glow_disc.material_override = glow_material
	glow_disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Mostly in front of the gate (+X), a little behind it.
	glow_disc.position = Vector3(0.6, 0.02, 0)
	add_child(glow_disc)


## "add some particles of the color portal": motes leave points round the oval and drift out and
## up, fading, in the portal's colour; local to the gate (they stand with it).
func _build_motes() -> void:
	motes = CPUParticles3D.new()
	motes.name = "RimMotes"
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.vertex_color_use_as_albedo = true
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.albedo_texture = FxTextures.soft_dot()
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	var quad := QuadMesh.new()
	quad.size = Vector2(0.09, 0.09)
	quad.material = mat
	motes.mesh = quad
	motes.amount = MOTES
	motes.lifetime = MOTE_LIFE
	motes.local_coords = true
	motes.emitting = false
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	for i in MOTE_POINTS:
		var a := TAU * float(i) / float(MOTE_POINTS)
		var out := Vector2(cos(a), sin(a))
		points.append(Vector3(0.04, OVAL_Y + out.y * OVAL_H * 0.5, out.x * OVAL_W * 0.5))
		normals.append(Vector3(0.25, out.y, out.x).normalized())
	motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_DIRECTED_POINTS
	motes.emission_points = points
	motes.emission_normals = normals
	motes.spread = 25.0
	motes.initial_velocity_min = 0.12
	motes.initial_velocity_max = 0.4
	motes.gravity = Vector3(0, 0.22, 0)
	motes.damping_min = 0.1
	motes.damping_max = 0.3
	motes.scale_amount_min = 0.6
	motes.scale_amount_max = 1.5
	motes.color_ramp = _mote_ramp
	add_child(motes)
	_tint_motes(visor_blue())


func _tint_motes(c: Color) -> void:
	_mote_ramp.set_color(0, Color(c.lightened(0.55), 0.95))
	_mote_ramp.set_color(1, Color(c, 0.0))
