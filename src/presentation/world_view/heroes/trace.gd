extends RefCounted
## Share the hall's occlusion pass with the boss gates. Only the hero wears it.

## Only the occluded cloth and hood show through solid scenery. The
## orthographic camera uses reversed depth. Ignore overlaps within the hero
## and keep the depth test in the shader local to the avatar's small meshes.
const SILHOUETTE := """
shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, shadows_disabled, fog_disabled, cull_disabled;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform vec3 shade = vec3(1.0, 0.21, 0.04);
uniform vec3 highlight = vec3(1.5, 1.0, 0.38);
void fragment() {
	float gap = texture(depth_tex, SCREEN_UV).r - FRAGCOORD.z;
	if (gap < 0.012) discard;
	ALBEDO = mix(shade, highlight, smoothstep(0.2,0.8,NORMAL.y));
	ALPHA = 0.76;
}
"""


static func make() -> ShaderMaterial:
	var trace := ShaderMaterial.new()
	trace.shader = HubProps._shader(SILHOUETTE)
	trace.render_priority = 6
	return trace


static func apply(avatar: PlayerAvatar, trace: Material) -> void:
	avatar.cloak.material_overlay = trace
	if avatar.epic != null:
		avatar.epic.cape.material_overlay = trace
	for part: Node in avatar.hood.get_children():
		if part is MeshInstance3D:
			part.material_overlay = trace
