shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;
#include "abyss/dais_cut.gdshaderinc"
uniform float abyss_scar = 0.0;

// The same world projection, field and carved floor mask as the ordinary
// paving. Hidden tiles share the room's material and its continuous currents.
uniform sampler2D ground_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 tint : source_color;
uniform float repeats_per_metre;
uniform int region = -6;
uniform bool art_light = true;
uniform bool art_stone = true;
uniform bool carved = false;
uniform sampler2D cut_mask : filter_linear, repeat_disable;
uniform vec2 cut_at;
uniform vec2 cut_size = vec2(1.0);
uniform float time_s = 0.0;
uniform float strength = 1.0;

varying vec2 world_point;
varying vec2 cut_uv;

void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	UV = world_point * repeats_per_metre;
	vec2 d = world_point - cut_at;
	cut_uv = vec2(d.x - d.y, d.x + d.y) * 0.70710678 / cut_size + 0.5;
}

float fleck(vec2 cell) {
	vec3 v = fract(cell.xyx * vec3(0.1031, 0.1030, 0.0973));
	v += dot(v, v.yzx + 33.33);
	return fract((v.x + v.y) * v.z);
}

// Bend the surface coordinates before sampling the veins. Each eddy shrinks
// to the identity before its cell edge. No UV wrap at a doorway or wall.
vec3 current(vec2 p, float grain) {
	vec2 field = vec2(dot(p, vec2(0.988, -0.156)), dot(p, vec2(0.156, 0.988)));
	float run = field.y + 1.47 * sin(0.387 * field.x) + 0.53 * cos(0.571 * field.x + field.y * 0.19);
	float cross_m = field.x - 1.33 * sin(run * 0.52 + 0.52 * sin(0.44 * field.x));
	cross_m -= 0.45 * sin(run * 0.91) + 0.89 * cos(run * 0.21 + field.x * 0.38);
	cross_m += 0.99 * sin(field.x * 0.413 + run * 0.237);
	float lane = floor(cross_m / 6.8 + 0.5);
	float x = cross_m - lane * 6.8;
	float y = run + lane * 2.345;
	float bend = floor(y / 6.5 + 0.5);
	float seed = fleck(vec2(lane + 13.4, bend));
	float side = seed < 0.5 ? -1.0 : 1.0;
	vec2 center = vec2(side * (1.22 + 0.32 * fract(seed * 6.0)), bend * 6.5 + 0.78 * (seed - 0.5));
	vec2 curl = vec2(x, y) - center;
	float r = length(curl);
	float twist = side * (1.41 + 3.42 * fract(seed * 7.8)) * (1.0 - smoothstep(0.05, 2.1, r));
	float co = cos(twist);
	float si = sin(twist);
	vec2 spun = vec2(co * curl.x - si * curl.y, si * curl.x + co * curl.y);
	float along = center.y + spun.y;
	float arm = center.x + spun.x;
	float t = time_s * 0.52;
	float breath = 0.5 + 0.5 * sin(along * 1.14 + lane * 9.0 - t + 0.63 * sin(along * 1.94));
	float taper = smoothstep(0.0, 0.8, breath);
	float pulse = 0.58 + 0.42 * sin(0.63 * along + lane * 0.923 - t * 1.14);
	float span = 0.088 + 0.34 * (0.53 + 0.47 * sin(0.65 * along - t * 0.42 + 1.24 * sin(along * 1.1)));
	float d = x + 0.14 * sin(y * 1.52 + 0.18 * taper) + 0.026 * grain;

	// Concave, shadowed banks. Threads accelerate through a narrowing
	// channel and spread into a soft mineral halo at the outside of a bend.
	float bed = exp2(-abs(d) * 7.4);
	float crest = exp2(-abs(d) * 36.0);
	vec2 edges = exp2(-abs(d + vec2(-0.67, 0.9) * span) * vec2(29.0, 23.0));
	float vein = 0.5 + 0.5 * sin(d / span * 12.6 + 0.37 * sin(along * 1.2 - t));
	float thread = mix(0.23, 1.0, vein * vein);
	float wash = exp2(-abs(d) * 1.44 / span);
	float glow = 0.12 + crest * 0.37 + (edges.x + edges.y) * 0.2 + thread * 0.46;
	glow = (bed * 0.33 + wash * glow) * (pulse * 0.73 + 0.35) * (0.44 + 0.56 * taper);

	// Branches separate from the current, then curl and taper to a point.
	float fork = arm - center.x * (0.95 + 0.12 * sin(along * 1.72) - 0.68 * smoothstep(0.28, 1.92, r));
	float window = (1.0 - smoothstep(1.15, 2.32, r)) * smoothstep(0.08, 0.38, r);
	window *= smoothstep(-0.75, 0.71, 0.45 - spun.y);
	float shell = exp2(-abs(fork) * 5.1) * 0.24 + exp2(-abs(fork) * 25.0) * 0.40;
	shell += exp2(-abs(fork - 0.21 * side * sin(along * 0.91)) * 29.0) * 0.15;
	float pool = exp2(-abs(arm) * 22.0) + 0.34 * exp2(-abs(arm) * 7.1);
	float spill = exp2(-abs(d - span * 1.85 * sin(along * 0.91)) * 22.0) * 0.25 * taper;
	glow += pool * (0.054 + 0.24 * taper) * (1.0 - smoothstep(1.64, 2.22, r));
	glow += 0.96 * (shell * window + spill);
	// Subordinate capillaries run along an oblique grain and fade into the principal seam.
	float spoke = d - 1.15 * sin(run * 0.6 - lane * 1.3 + 0.55 * sin(run * 0.91));
	glow += exp2(-abs(spoke) * 17.0) * (0.13 + 0.2 * pulse) * taper;

	// The current cuts through the paving in occasional stepped fractures.
	// A common crack branches at hard corners, exposing both banks as it
	// widens. Only the light travels along it, so the stone never slides.
	float s = y * 0.62 - lane * 0.263;
	vec3 broken = abs(fract(s * vec3(1.11, 2.4, 5.37)) - 0.5) - 0.25;
	float gap = x + dot(broken, vec3(0.52, -0.22, 0.088));
	float tear = smoothstep(-0.15, 0.76, sin(s * 1.86 + lane * 6.14));
	float spur = fract((s + 0.44) * 0.53);
	float branch = gap + (step(0.5, fract(lane * 0.47)) - 0.5) * 2.0 *
		max(0.0, spur - 0.39) * (1.55 - 0.55 * broken.x);
	float cut_m = min(abs(gap), abs(branch) + smoothstep(0.59, 0.94, spur) * 0.18);
	float bank = exp2(-cut_m * 13.0) * tear;
	float lip = exp2(-cut_m * 61.0) * tear;
	glow += (0.32 * bank + 0.61 * lip) * (0.68 + 0.32 * pulse);
	return vec3(glow, bed + shell * window + bank, wash);
}

// The four anchor roads lead into the missing paving. The straight courses
// cleave and turn toward the vortex. Moving light follows the rock fracture,
// travelling inwards from the foundation of each obelisk.
vec3 breach(vec2 m, float r, float stone, float flow, float pressure) {
	vec2 folded = abs(m);
	vec2 road = folded.x > folded.y ? m.xy : vec2(m.y,-m.x);
	float sign_x = sign(road.x);
	float along = abs(road.x);
	float rise = smoothstep(0.0, 7.3, 12.5 - along);
	float s = along * 0.83;
	vec3 cut = abs(fract(s*vec3(0.81,1.79,4.0) + vec3(0.21,0.07,0.28)) - 0.5) - 0.25;
	float fault = sign_x * road.y + rise * rise * 2.4 + dot(cut,vec3(1.59,0.53,0.178));
	float limb = fault - (1.3 + cut.x) * max(0.0,10.01 - along);
	float seam = min(abs(fault), abs(limb) + smoothstep(2.34,4.1,abs(road.y)) * 0.32);
	float side = 0.41 + 0.31 * sin(s*2.7 + 0.34*sin(s*1.14) + flow);
	float travel = exp2(-abs(fract(along * 0.141 + flow * 0.41) - 0.5) * 9.0);
	float flicker = 0.16 + 0.23 * side + travel * (0.32 + pressure * 0.64);
	float spine = exp2(-seam*38.0) + exp2(-seam*9.8)*0.43 + exp2(-seam*2.6)*0.24;
	float mouth = 1.0 - smoothstep(5.9,10.6,r);
	float cracks = stone * (0.08 + side * 0.14 + 0.19 * travel) * mouth;
	float fault_light = spine * flicker * (1.0 - smoothstep(12.1,13.4,along));
	vec3 hue = mix(vec3(0.27,0.034,0.61), vec3(0.47,0.048,0.74), pressure);
	return hue * (cracks + fault_light) * (0.73 + 0.81*pressure);
}

void fragment() {
	vec2 p = world_point;
	if (beyond_ring(p)) {
		discard;
	}
	vec4 mask = texture(ground_texture, vec2(p.x - 0.08 * p.y, p.y) / 32.0);
	vec2 cell = p / 0.92;
	vec2 chamber = p - abyss_extent.xy;
	bool heart = abyss_fault.x > 0.0 && dot(chamber,chamber) < abyss_stage.x*abyss_stage.x;
	if (heart) {
		cell = chamber / abyss_fault.x;
	}
	vec2 tile = fract(cell);
	vec2 inset = min(tile, 1.0 - tile);
	float edge = min(inset.x, inset.y);
	float cut = fleck(floor(cell) + 1.6);
	float chip = 0.009 * smoothstep(0.5, 0.66, mask.b);
	float joint = 1.0 - smoothstep(0.0, 0.019 + chip, edge);
	float bevel = 1.0 - smoothstep(0.0, 0.024, abs(edge - 0.025 - chip));
	float ash = (cut - 0.5) * 0.145 + (mask.r - 0.5) * 0.28;
	float plane = art_stone ? (0.52 + ash) * (1.0 - joint * 0.62 + bevel * 0.47) : 0.52;
	// Darken only the rendered paving. The shared UI palette retains its contrast.
	ALBEDO = tint.rgb * plane * vec3(0.342, 0.109, 0.226);
	ROUGHNESS = 1.0;
	EMISSION = vec3(0.0);
	if (art_light) {
		vec3 river = current(p, mask.r - 0.5);
		float light = min(1.1, river.x * (0.89 + mask.b * 0.46));
		float energy = light * (0.13 + light * 0.39) * strength * strength;
		ALBEDO *= 1.0 - river.y * 0.32;
		vec3 violet = mix(vec3(0.087, 0.014, 0.24), vec3(0.27, 0.048, 0.43), light);
		EMISSION = violet * energy + vec3(0.008, 0.001, 0.016) * river.z * strength;
		EMISSION += vec3(0.0012, 0.00145, 0.0015) + vec3(0.0051, 0.002, 0.0092) * bevel;
	}
	if (abyss_stage.x > 0.0) {
		vec2 delta = p - abyss_extent.xy;
		float remaining = abyss_stage.x - length(delta);
		if (heart && art_light) {
			vec2 local = chamber * (0.92 / abyss_fault.x);
			vec3 cracks = breach(local, length(local), joint, time_s, abyss_fault.z);
			EMISSION += cracks * (1.0 - abyss_fault.w) * strength;
		}
		float cut_light = exp2(-abs(remaining) * 7.3);
		float lip = exp2(-abs(remaining) * 58.0);
		float dark = smoothstep(-0.15, 0.46, remaining) * abyss_stage.y;
		float dim = smoothstep(1.0, 2.0, abyss_stage.z);
		ALBEDO *= 1.0 - 0.27 * dim * dark;
		EMISSION *= 1.0 + dark * (0.25 * abyss_stage.z + 0.37 * abyss_stage.w);
		vec3 border = mix(vec3(0.39,0.071,0.89),vec3(0.98,0.25,0.075),abyss_stage.w);
		EMISSION += border * (0.53 * cut_light + lip) * (0.25 + 0.75 * abyss_stage.y) * (1.0 - abyss_scar);
		// Broken paving, below foot level, remembers the rim after the fight.
		if (abyss_scar > 0.0 && abs(remaining + 0.33) < 0.97) {
			float bearing = atan(delta.x,delta.y) * (60.0 / TAU);
			float sector = floor(bearing);
			float split = fract(bearing);
			float worn = fract(sin(sector * 1.313 + 5.19) * 1424.0);
			float w = remaining + 0.37 + 0.15 * sin(sector*3.86);
			w += (split - 0.5) * 0.25 * sin(sector*2.08);
			float s = min(0.5 - abs(split - 0.5), 0.39 + 0.15 * worn - abs(w));
			float side = 0.036 * fract(sin(17.64 + sector*8.46)*417.86);
			float slab = smoothstep(-0.02,0.011,s) * (0.44 + worn*0.56);
			float bevel_light = exp2(-abs(s - 0.014)*83.0);
			float f = abs(fract(3.21*w+sector*1.17)-0.5);
			float fissure = 0.33 + w * sin(3.86*sector) * 0.57 + 0.28 * f;
			float crack = abs(split - fissure + 0.11 * abs(w + 0.22));
			crack = min(crack,abs(split - (fissure - 0.48 * max(0.0, w+0.12))));
			float veins = exp2(-crack * 61.0) * smoothstep(0.37,0.86,worn);
			float left = abyss_scar * smoothstep(0.06,0.29,worn);
			ALBEDO = mix(ALBEDO, vec3(0.057 + side,0.023,0.127), left * slab);
			EMISSION += left * border * (0.059 * bevel_light + slab * (0.024 + 0.19 * veins));
		}
	}
	if (carved && all(lessThan(abs(cut_uv - 0.5), vec2(0.5)))) {
		vec2 step_uv = vec2(0.034, 0.046) / cut_size;
		float depth = texture(cut_mask, cut_uv).a;
		float left = texture(cut_mask, cut_uv - vec2(step_uv.x, 0.0)).a;
		float right = texture(cut_mask, cut_uv + vec2(step_uv.x, 0.0)).a;
		float up = texture(cut_mask, cut_uv - vec2(0.0, step_uv.y)).a;
		float down = texture(cut_mask, cut_uv + vec2(0.0, step_uv.y)).a;
		vec2 slope = vec2(right - left, down - up);
		vec2 xz = vec2(slope.x + slope.y, slope.y - slope.x) * 0.70710678;
		NORMAL = normalize(NORMAL + mat3(VIEW_MATRIX) * vec3(xz.x, 0.0, xz.y) * 0.95);
		float rim = max(abs(slope.x), abs(slope.y)) * (1.0 - depth);
		ALBEDO *= 1.0 - 0.88 * depth;
		EMISSION = mix(EMISSION, vec3(0.23, 0.12, 0.31), rim) * (1.0 - depth);
	}
}
