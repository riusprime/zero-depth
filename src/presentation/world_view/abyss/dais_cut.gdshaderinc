// The same cut on the dressed tile and the structural rock underneath.
// A small outside shelf survives the seal to carry door jambs and sconces.
uniform vec4 abyss_fault = vec4(0.0); // socket spacing, cell extent, pressure, collapse
uniform vec4 abyss_extent = vec4(0.0); // world centre and half-width, in metres
uniform vec4 abyss_stage = vec4(0.0); // radius, seal, rupture count, warning

bool beyond_ring(vec2 point) {
	if (abyss_fault.x > 0.0) {
		vec2 socket = floor((point - abyss_extent.xy) / abyss_fault.x) + 0.5;
		if (dot(socket, socket) < abyss_fault.y * abyss_fault.y) {
			return true;
		}
	}
	if (abyss_stage.y <= 0.001) {
		return false;
	}
	vec2 p = abs(point - abyss_extent.xy);
	vec2 edge = abyss_extent.zw - p;
	float gap = length(p) - abyss_stage.x - 0.025;
	float opening = 14.0 * abyss_stage.y;
	return min(edge.x, edge.y) > 0.88 && gap > 0.0 && gap < opening;
}
