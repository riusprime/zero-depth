shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec4 hot : source_color = vec4(1.0);
uniform vec4 body : source_color = vec4(0.25, 0.55, 1.0, 1.0);
uniform vec4 edge : source_color = vec4(0.25, 0.55, 1.0, 1.0);
uniform float speed = 2.2;
uniform float crowd = 0.0; // overlaid main lanes, after joining Homing segments
uniform vec4 tip;    // position on trace, distance travelled
uniform vec4 shape;  // hit radius, core width multiplier, fade, halo intensity
uniform vec4 flares; // muzzle size, impact size, shot time, fraction drawn
uniform vec3 heading;
varying flat float cap;
varying vec2 coord;

void vertex() {
	// Collapse the undrawn part onto its moving tip. Both ends of every
	// hidden segment share an axis, so bends cannot leave a fan of triangles.
	bool past = UV.x >= tip.w;
	vec3 center = past ? tip.xyz : VERTEX;
	vec3 tangent = past ? heading : NORMAL;
	vec2 axis = (VIEW_MATRIX * vec4(tangent, 0.0)).xy;
	axis *= inversesqrt(max(dot(axis, axis), 0.00001));
	vec2 side = vec2(-axis.y, axis.x);
	vec4 p = VIEW_MATRIX * vec4(center, 1.0);
	float thin = 0.35 + 0.65*shape.z;
	cap = UV.y > 1.5 ? UV.y - 1.0 : 0.0;
	if (cap > 0.5) {
		float size = cap < 1.5 ? flares.x : flares.y;
		p.xy += (axis*UV2.x + side*UV2.y)*size*thin;
		coord = UV2;
	} else {
		// The luminous body ends at the hit radius. Soft bloom falls off outside.
		float radius = UV2.x > 0.0 ? UV2.x : shape.x;
		p.xy += side*UV.y*radius*thin*2.35;
		coord = vec2(min(UV.x, tip.w), UV.y*2.35);
	}
	POSITION = PROJECTION_MATRIX * p;
}

float line(float d, float width) {
	return 1.0 - smoothstep(0.0, width, abs(d));
}

void fragment() {
	float t = flares.z;
	float fade = shape.z;
	// Keep the saturated colours at the rim even under the game's bloom.
	vec3 tint = body.rgb * (0.32 + 0.96*body.rgb);
	vec3 rim = edge.rgb * (0.22 + 1.12*edge.rgb);
	vec3 colour;
	if (cap > 0.5) {
		// Focal point and short optical streaks share the lance's draw call.
		float r2 = dot(coord, coord);
		float ray = line(coord.x, 0.048)*line(coord.y, 0.96);
		ray += line(coord.y, 0.085)*line(coord.x, 0.89);
		float star = max(0.0, 1.0-r2);
		colour = rim * star*star*0.55 + tint * exp(-10.0*r2)*1.8;
		colour += hot.rgb*(exp(-60.0*r2)*3.1 + ray*2.15);
		// There is only one muzzle flash. Multiple tips can coincide during the draw.
		float near_tip = 1.0 - smoothstep(0.35, 2.4, tip.w);
		colour *= 1.0 - crowd * (cap < 1.5 ? 0.5 : 0.23 + 0.57 * near_tip);
	} else {
		float x = coord.x;
		float y = coord.y;
		float d = abs(y);
		float flow = x - t*(9.0 + speed*1.8);
		float pulse = line(x - t*34.0, 1.05);
		float front = line(tip.w - x, 0.85)*(1.0 - flares.w*0.65);
		float ripple = sin(flow*3.4) + 0.46*sin(flow*7.9 + x);
		float w = 0.19*shape.y + 0.036*ripple + 0.12*pulse;
		float aa = max(fwidth(y), 0.001);
		float core = 1.0-smoothstep(w-aa*0.46, w+aa*0.66, d);
		float shell = line(y, 1.0);
		float aura = line(y, 2.35);
		// Light splits into fine longitudinal filaments as the core recedes.
		float wave = sin(2.2*flow + y*1.8) + 0.42*sin(4.5*flow + y*2.0);
		float gap = 0.84 + 0.19*ripple + 0.22*wave + 0.36*(1.0-fade);
		float arc = line(d-gap, 0.095 + aa*0.42);
		float thread = arc*smoothstep(-0.3, 0.75, wave);
		float spark = line(d-1.42-0.18*wave, 0.12 + aa*0.4) * line(ripple-1.29, 0.28);
		float crest = pulse + front;
		// Share light where the additive surfaces converge. Trace distance is continuous
		// across every curved leg, so each lance recovers its hot core as it fans out.
		float hub = crowd * (1.0 - smoothstep(0.32, 2.35, x));
		colour = rim*(aura*aura*shape.w*1.25 + 0.95*thread + crest*aura*0.9);
		colour += tint*(1.7*shell + 0.8*crest*shell);
		colour *= 1.0 - 0.23*crowd - 0.67*hub;
		colour += hot.rgb*(2.45*core + 0.21*shell*shell + 0.27*thread + spark*0.72)*(1.0 - 0.81*hub);
		colour *= 0.38 + 0.62*smoothstep(0.0, 0.23, min(tip.w-x, x));
	}
	ALBEDO = colour * fade;
}
