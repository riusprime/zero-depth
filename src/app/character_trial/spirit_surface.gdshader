shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

// Each vertex keeps its authored part-space position and normal. UV.y names a
// single rigid joint. UV.x, COLOR and the facet shading below stay unchanged.
uniform vec4 joints[72];

void vertex() {
	int row = int(UV.y + 0.5) * 3;
	vec4 x = joints[row];
	vec4 y = joints[row + 1];
	vec4 z = joints[row + 2];
	vec4 p = vec4(VERTEX, 1.0);
	VERTEX = vec3(dot(x, p), dot(y, p), dot(z, p));
	NORMAL = vec3(dot(x.xyz, NORMAL), dot(y.xyz, NORMAL), dot(z.xyz, NORMAL));
}

// Keep small silhouettes legible on unlit floors. Facet colors are linear.
void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	vec3 n = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	float sky = clamp(n.y * 0.5 + 0.5, 0.0, 1.0);
	vec3 base = COLOR.rgb;
	ALBEDO = base * 0.85;
	ROUGHNESS = 0.52;
	SPECULAR = 0.23;
	EMISSION = base * (0.17 + sky * 0.27 + UV.x) + rim * (0.11 + 0.38 * sky) * (base + vec3(0.055,0.11,0.15));
}
