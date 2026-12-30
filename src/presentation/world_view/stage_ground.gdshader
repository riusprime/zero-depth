shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D ground_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 tint : source_color;
uniform float repeats_per_metre;
uniform int region = 0;
uniform bool art_light = true;
uniform bool art_stone = true;
uniform bool art_water = false;
uniform float wind = 0.0;
uniform sampler2D courses : source_color, filter_linear_mipmap, repeat_disable;
uniform bool carved = false;
uniform sampler2D cut_mask : filter_linear, repeat_disable;
uniform vec2 cut_at;
uniform vec2 cut_size = vec2(1.0);
varying vec2 cut_uv;
varying vec2 world_point;

void vertex() {
	// All StageView tiles face up. Only the XZ weight of world triplanar is nonzero.
	vec2 ground = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	UV = ground * repeats_per_metre;
	world_point = ground;
	vec2 d = ground - cut_at;
	cut_uv = vec2(d.x - d.y, d.x + d.y) * 0.70710678 / cut_size + 0.5;
}

float hash2(vec2 point) {
	vec3 v = fract(point.xyx * vec3(0.1031, 0.1030, 0.0973));
	v += dot(v, v.yzx + 33.33);
	return fract((v.x + v.y) * v.z);
}

float grain(vec2 point) {
	vec2 i = floor(point);
	vec2 f = smoothstep(vec2(0.), vec2(1.), fract(point));
	return mix(mix(hash2(i), hash2(i + vec2(1,0)), f.x),
		mix(hash2(i + vec2(0,1)), hash2(i + vec2(1,1)), f.x), f.y);
}

// The top row is a pair of related paving fields. Change the bond only at
// real mortar joints. Derivatives come from unwrapped coordinates so the
// atlas boundaries don't select a whole-atlas mip and leave coloured seams.
vec3 paving(vec2 uv, vec2 p) {
	vec2 sector = floor(uv);
	float stamp = hash2(sector);
	vec2 local = fract(uv);
	vec2 du = dFdx(uv) * 0.493;
	vec2 dv = dFdy(uv) * 0.493;
	if (region == 3) {
		// Individually laid plain and stamped terracotta tiles.
		vec2 cell = floor(uv * 6.0);
		float t = hash2(cell + 73.1);
		stamp = t;
		local = (floor(vec2(t, hash2(cell + 9.1)) * 6.0) + fract(uv * 6.0)) / 6.0;
	} else {
		// A strip of patched flagstones between the main courses.
		stamp = hash2(vec2(sector.x, floor(sector.y * 0.5)));
		if (hash2(sector + 5.3) > 0.5) local.x = 1.0 - local.x;
		if (hash2(sector + 0.7) > 0.5) local.y = 1.0 - local.y;
	}
	float field = step(region == 1 ? 0.61 : 0.72, stamp);
	vec2 at = vec2(field * 0.5, 0.) + local * 0.493 + 0.0035;
	vec3 tiles = textureGrad(courses, at, du, dv).rgb;
	vec3 patina = texture(ground_texture, uv * 0.83 + 0.1).rgb;
	float cloud = grain(p * 0.19) - 0.5;
	if (region == 3) {
		vec3 desert = mix(tiles, patina * vec3(1.0,0.82,0.72), 0.27);
		return desert * (0.97 + 0.4*cloud + 0.14*(grain(p*2.7)-0.5));
	}
	return tiles * (0.89 + 0.28 * cloud + 0.35 * patina);
}

vec3 leaf_light(vec2 p, vec3 base) {
	// Interleave broad pools of skylight with smaller moving leaf shadows.
	vec2 q = p + vec2(0.06, 0.035) * sin(TIME * wind * 0.46 + p.y * 0.6 + p.x);
	float openings = grain(q*0.335);
	float leaves = 0.58*grain(q*2.25) + 0.42*grain(q*4.9);
	float pool = smoothstep(0.56, 0.88, openings + 0.17 * (leaves - 0.5));
	if (!art_light) {
		float soft = smoothstep(0.53, 0.80, leaves);
		return base * (vec3(0.33,0.474,0.616) + pool * (0.15+soft) * vec3(3.86,2.41,0.58));
	}
	float tips = smoothstep(0.478, 0.718, leaves);
	// Jade shade and broken yellow-green canopy light. Keep warning circles dominant.
	vec3 shade = vec3(0.029, 0.352, 0.56);
	return base * (shade + pool * (0.049+tips) * vec3(9.50, 7.43, 0.18));
}

vec3 window_light(vec2 p, vec3 base) {
	// Long pools of light through four lancets, each divided by a transom.
	vec2 q = vec2(p.x + p.y*0.32, p.y - p.x*0.45);
	float bay = floor((q.x + 7.5) / 15.);
	float across = mod(q.x + 7.5, 15.) - 7.5;
	float along = mod(q.y + 13. + sin(bay*1.218+13.41)*5., 26.) - 13.;
	float col = abs(fract(across / 1.16) - 0.5);
	float row = abs(fract(along / 3.8) - 0.5);
	float bars = (1.-smoothstep(0.29,0.46,col)) * (1.-smoothstep(0.38,0.47,row));
	float top = 7.9 - 1.6*col*col;
	float line = 1. - smoothstep(2.15,2.52,abs(across));
	float pool = line * (1. - smoothstep(2.1,top,abs(along))) * smoothstep(-6.0,3.8,along);
	float halo = exp(-0.15*across*across - 0.023*along*along);
	float sunlight = (bars*pool + 0.245*halo) * (0.78+0.38*grain(p*0.9));
	return base * (vec3(0.705,0.845,1.26) + sunlight*vec3(13.4,7.66,2.61));
}

// The shore is one sheet across all floor tiles. A skewed, jittered lattice
// catches the light in a few broad planes. Keep the snow texture at low weight
// here so snowbanks, warming fires and warning rings own the high contrast.
vec3 shore_ice(vec2 p, vec3 snow) {
	vec2 q = vec2(p.x + p.y * 0.32, p.y - p.x * 0.17) / vec2(5.4, 4.3);
	q += vec2(grain(q * 1.1 + 4.3), grain(q * 1.6)) * 0.3;
	vec2 cell = floor(q);
	vec2 f = fract(q);
	float split = step(f.x + f.y, 1.0);
	float plane = hash2(cell + vec2(47.0, 3.0) * split);
	float depth = grain(p * 0.11);
	vec3 ice = mix(vec3(0.037, 0.051, 0.085), vec3(0.085, 0.118, 0.17),
		plane * 0.49 + depth * 0.51);
	ice += (snow - vec3(0.5)) * 0.006;
	if (art_water) {
		// A deeper glacier below the existing fractured planes.
		float glass = smoothstep(0.31, 0.91, depth + 0.10 * (plane - 0.5));
		ice *= mix(vec3(0.82, 0.97, 1.23), vec3(0.79, 1.71, 1.65), glass);
	}

	// An occasional narrow fissure with a blue lip. Its ends taper before
	// the cell boundary, so the under-ice detail never forms a visible grid.
	vec2 s = vec2(p.x + p.y * 0.37, p.y - p.x * 0.37) / 6.7;
	vec2 uv = fract(s) - 0.5;
	float seed = hash2(floor(s) + 1.81);
	if (seed > 0.51) {
		uv.y += (fract(seed * 19.0) - 0.5) * 0.32;
		float x = uv.x + uv.y * ((fract(seed * 5.3) - 0.5) * 0.85);
		float y = uv.y + (fract(5.3 * seed) - 0.5) * x * 1.51;
		y += abs(x + 0.06) * 0.28 - abs(x - 0.076) * 0.42;
		y += abs(x - 0.14) * 0.26;
		float v = abs(y);
		float chip = max(abs(y + x * 0.61), abs(x - 0.055) - 0.055);
		v = min(v, chip);
		float span = 1.0 - smoothstep(0.092, 0.235 + 0.092 * fract(seed * 72.0), length(uv));
		float seam = exp2(-v * 215.0);
		float lip = exp2(-abs(y + 0.007) * 290.0);
		ice *= 1.0 + (0.33 * lip - 0.95 * seam) * span;
		if (art_water) ice += vec3(0.025,0.075,0.10)*lip*span;
	}
	return ice;
}

// R = slate planes, G = moon pools, B = laid blocks, A = broken sunlight.
// A single lookup covers both the material and light at the scale of a room.
vec3 cut_stone(vec2 p) {
	vec2 field = vec2(p.x - 0.08*p.y, p.y) / 32.0;
	vec4 mask = texture(ground_texture, field);
	if (!art_light) mask.ga = vec2(0.0);
	if (!art_stone) mask.rb = vec2(0.5);
	float facet = mask.r - 0.5;
	if (region == -2) {
		vec3 moon = vec3(5.5, 8.5, 6.10) * mask.g;
		return (0.55 + 0.43*facet) * (vec3(1.0) + moon);
	}
	if (region == -4) {
		// Rusty steps, long sunlit sandbars and cool shadows of the cliffs above.
		vec3 rock = vec3(0.61,0.87,1.29) + vec3(1.48,1.20,0.48) * mask.g;
		return (0.53 + 0.61*facet) * rock;
	}
	if (region == -5) {
		// A soft wash from the nebula crosses the quartz. Keep mineral seams still.
		vec3 aurora = mix(vec3(0.75,0.87,1.14), vec3(1.33,0.72,1.03), mask.g);
		aurora += vec3(2.85,1.18,2.54) * mask.a;
		return (0.49 + 0.35*(mask.b-0.5)) * aurora;
	}
	if (region == -6) {
		// Short rows of ashlar. Vary individual planes and the polish along a chipped bevel.
		vec2 stones = p / 0.82;
		vec2 cell = floor(stones);
		vec2 tile = fract(stones);
		vec2 inset = min(tile, 1.0 - tile);
		float edge = min(inset.x, inset.y);
		float cut = hash2(cell + 1.6);
		float chip = 0.012 * smoothstep(0.5, 0.66, mask.b);
		float groove = 1.0 - smoothstep(0.0, 0.031 + chip, edge);
		float bevel = 1.0 - smoothstep(0.0, 0.032, abs(edge - 0.034 - chip));
		float value = 0.71 + (cut - 0.5) * 0.125 + facet * 0.16;
		value *= 1.0 - groove * 0.28 + bevel * (0.035 + 0.082 * cut);
		vec3 mineral = vec3(0.90, 0.89, 0.96) + mask.g * vec3(0.32, 0.21, 0.32);
		return mineral * value;
	}
	float pavement = 0.59 + 0.57*facet + 0.060*(mask.b - 0.5);
	return pavement * (vec3(1.0) + vec3(12.9, 5.41, 0.76) * mask.a);
}

void fragment() {
	vec3 stone;
	if (region < -1) {
		stone = cut_stone(world_point);
	} else if (region <= 0) {
		stone = texture(ground_texture, UV).rgb;
		if (region < 0) {
			stone = shore_ice(world_point, stone);
		}
	} else {
		vec2 p = world_point;
		stone = paving(UV, p);
		if (region == 1) {
			stone = leaf_light(p, stone);
		} else if (region == 2) {
			stone = window_light(p, stone);
		} else {
			// High awnings cast cool shade along one side of the souk.
			float u = p.y * 0.63 - p.x;
			float band = abs(mod(u + 10.,20.) - 10.);
			float stripe = smoothstep(0.1,0.6,cos(4.5*p.y + p.x));
			float cast = (1. - smoothstep(1.97,3.54,band)) * smoothstep(0.13,0.74,grain(p*0.13));
			stone *= mix(vec3(1.08,0.96,0.86),vec3(0.405,0.54,0.79),cast * (0.76+0.24*stripe));
		}
	}
	ALBEDO = stone * tint.rgb;
	ROUGHNESS = region == -1 ? 0.74 : 1.0;
	if (carved && all(lessThan(abs(cut_uv - 0.5), vec2(0.5)))) {
		// Lower the floor's height field along each chisel stroke. Its inner
		// walls face into the groove and catch the same lights as the stone.
		vec2 step_uv = vec2(0.034, 0.046) / cut_size;
		float depth = texture(cut_mask, cut_uv).a;
		float left = texture(cut_mask, cut_uv - vec2(step_uv.x, 0.0)).a;
		float right = texture(cut_mask, cut_uv + vec2(step_uv.x, 0.0)).a;
		float up = texture(cut_mask, cut_uv - vec2(0.0, step_uv.y)).a;
		float down = texture(cut_mask, cut_uv + vec2(0.0, step_uv.y)).a;
		vec2 slope = vec2(right - left, down - up);
		vec2 xz = vec2(slope.x + slope.y, slope.y - slope.x) * 0.70710678;
		NORMAL = normalize(NORMAL + mat3(VIEW_MATRIX) * vec3(xz.x, 0.0, xz.y) * 0.95);
		// The deep cut shades its own bed. A thin exposed edge keeps the local grain.
		float lip = max(0.0, up - down + 0.38 * (left - right)) * (1.0 - depth);
		float shade = 1.0 - smoothstep(0.055, 0.19, dot(ALBEDO, vec3(0.213, 0.715, 0.072)));
		ALBEDO *= 1.0 - 0.88 * depth;
		ALBEDO += (ALBEDO * 1.7 + stone * 0.42) * lip;
		if (region == -1) {
			ALBEDO += vec3(0.16, 0.23, 0.33) * lip;
		}
		if (region != 3) {
			// A worn mineral edge catches light opposite the dark recess.
			// Keep the carved bed itself and the bright market tiles intact.
			vec3 vein = region == -4 ? vec3(1.0, 0.75, 0.51) : vec3(0.80, 0.87, 1.0);
			float wall = max(abs(slope.x), abs(slope.y)) * (1.0 - depth);
			float face = clamp(0.5 - slope.y * 0.45 - slope.x * 0.18, 0.0, 1.0);
			float edge = wall * (0.53 + 0.47 * face) * shade;
			ALBEDO += vein * edge * 0.43;
			float gain = (region == -4 || region == -2 || region == -1) ? 0.242 : 0.103;
			EMISSION = vein * edge * gain;
		}
	}
}
