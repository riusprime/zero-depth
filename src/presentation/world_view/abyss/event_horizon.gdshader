shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, fog_disabled;

uniform vec4 furnace = vec4(0.0); // elapsed seconds, stress, gold eruption, aftermath
uniform float breach = 0.0;
uniform float bright = 1.0;

void fragment() {
	float t = furnace.x;
	float approach = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float r = sqrt(max(0.0, 1.0 - approach * approach));
	float edge = max(0.0, 1.0 - r);
	float halo = exp2(-edge * 16.0);
	float rim = exp2(-edge * 53.0) + 1.8 * exp2(-edge * 204.0);
	float a = atan(NORMAL.y, NORMAL.x + 0.0001);
	float chip = sin(a * 3.0 - t) * 0.44 + sin(a * 8.0 + t * 1.7) * 0.23;
	vec3 lavender = vec3(1.14, 0.29, 1.93);
	vec3 violet = vec3(0.41, 0.064, 0.93);
	vec3 shine = violet * (0.25 + 0.17 * chip) * halo + lavender * (0.87 + 0.32 * chip) * rim;
	shine += vec3(2.13, 1.41, 2.45) * exp2(-edge * 90.0) * (0.48 + 0.52 * furnace.y);
	shine += vec3(0.051, 0.002, 0.106) * pow(r, 5.0) * (0.25 + chip * 0.12 + furnace.w);
	// A gold impact fractures the vanishing point from within. It cannot
	// brighten the entire sphere or hide the edge for more than a heartbeat.
	float fissures = abs(sin(a * 4.0 + 1.8 * r + sin(r * 18.0 + a * 7.0) * 0.20));
	float branches = exp2(-fissures * (3.0 + r * 9.0)) * (1.0 - r * 0.83);
	shine += vec3(3.1, 1.29, 0.073) * furnace.z * (branches + 1.62 * exp2(-r * 7.4));
	float breach_edge = abs(NORMAL.x + NORMAL.y * 0.31 + chip * 0.12);
	float open_seam = (1.0 - smoothstep(0.07,0.19,breach_edge));
	vec3 magma = vec3(2.51, 0.97, 0.074) * (0.32*halo + 1.43 * branches);
	magma += vec3(3.4, 2.12, 0.77) * open_seam * (0.24 + 1.02 * exp2(-r * 2.7));
	shine += magma * breach;
	ALBEDO = vec3(0.0008, 0.00008, 0.002) + shine * bright;
}
