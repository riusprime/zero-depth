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

#include "facet_light.gdshaderinc"
