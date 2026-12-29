shader_type spatial;
#include "dais_cut.gdshaderinc"
uniform vec4 stone : source_color;
varying vec2 world_point;

void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	if (beyond_ring(world_point)) {
		discard;
	}
	ALBEDO = stone.rgb;
	ROUGHNESS = 0.90;
	RIM = 0.45;
	RIM_TINT = 0.50;
}
