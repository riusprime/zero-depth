extends RefCounted
## Geometry shared by the Heart and its encounter. The view looks from
## (1,1,1) at normal pitch. Keep the disk inclined even looking down on it.
const PropRig := preload("../prop_vat.gd")
const SCREEN := Basis(
	Vector3(0.70710678, 0, -0.70710678),
	Vector3(-0.40824829, 0.81649658, -0.40824829),
	Vector3(0.57735027, 0.57735027, 0.57735027)
)
const HEIGHT := 2.67
const RADIUS := 1.34
const MAGNIFICATION := 1.58
const OFF := GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
const SAFE := Vector3(10000.0, 0.0, 10000.0)
const GRAIN := "res://assets/textures/vfx/fx_void_noise.png"
# The hero's projected body and feet must remain legible on the further side
# of the disk, a shell plate, an obelisk or a projected tether. Surface samples
# behind the player are never clipped. This is local to these materials.
const GUARD := """
#define ABYSS_OPTIC
uniform vec3 abyss_hero = vec3(10000.0, 0.0, 10000.0);
uniform float screen_guard = 1.0;
float clear_view(vec3 v, mat4 view) {
	vec3 feet = (view * vec4(abyss_hero, 1.0)).xyz;
	vec3 head = feet + view[1].xyz * 1.36;
	vec2 line = head.xy - feet.xy;
	float h = clamp(dot(v.xy - feet.xy, line) / max(0.005, dot(line, line)), 0.0, 1.0);
	vec3 near_hero = mix(feet, head, h);
	float d = length(v.xy - near_hero.xy);
	float blocked = smoothstep(-0.25, 0.19, v.z - near_hero.z) * screen_guard;
	return mix(1.0, smoothstep(0.45, 0.76, d), blocked);
}
"""
const OPENING := """
	float cut = clear_view(VERTEX, VIEW_MATRIX);
	float grain = fract(52.982 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711,0.005838))));
	if (cut < 1.0 && cut < grain) {
		discard;
	}
"""

## Light the gold facets and the stones facing the split jewel. This term
## uses the deformed local position, so it remains registered when VAT spins.
const FIRELIGHT := """
	vec3 sun = vec3(2.14,0.70,0.052);
	float incidence = max(0.0,dot(NORMAL, normalize(vec3(0.57,0.42,0.77))));
	if (zd_emit.r > 0.65 && zd_emit.b < 0.25 && zd_mode > 0.5) {
		float face = 0.36 + 0.47 * abs(dot(NORMAL,VIEW)) + 0.65 * incidence;
		float gleam = pow(max(0.0,dot(NORMAL,normalize(vec3(-0.49,0.51,0.8)))),12.0);
		float y = abs(zd_jewel_position.y - zd_focus);
		float inset = exp2(-abs(y - 0.06) * 28.0);
		float spine = exp2(-abs(zd_jewel_position.x + 0.063) * 38.0);
		float edge = 0.11 * inset + 0.92 * spine + 0.87 * gleam;
		ALBEDO *= 0.32;
		EMISSION = (sun * face * face + vec3(2.72,2.1,0.87)*edge) * max(0.55,zd_glow);
	} else if (zd_focus > 1.0) {
		float fall = distance(zd_jewel_position,vec3(0.0,zd_focus,0.0));
		float power = smoothstep(0.73, 1.02, zd_glow);
		EMISSION += sun * power * (0.25 + 0.86 * incidence) * exp2(-3.2 * fall);
	}
"""


## A preview restore can carry the compact encounter. Scale the complete
## assembly and its attachment points from that actor's own contact radius.
static func magnification(s: Dictionary) -> float:
	return clampf(float(s.get("radius", 2.45)) / 1.55, 1.0, MAGNIFICATION)


static func crown(s: Dictionary) -> float:
	return HEIGHT * magnification(s)


static func socket_scale(s: Dictionary) -> float:
	return float(s.anchor_radius) / 1.15


static func optical(source: Shader, priority: int, guard := false) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	if guard:
		var head := "void fragment() {"
		var code := source.code
		if code.contains("ALPHA ="):
			# Use the actual opacity of glass and gas for a soft boundary.
			code = code.replace(head, GUARD + head)
			code = code.replace("ALPHA =", "ALPHA = clear_view(VERTEX, VIEW_MATRIX) * ")
		else:
			code = code.replace(head, GUARD + head + OPENING)
		mat.shader = FxTextures.shader(code)
	else:
		mat.shader = source
	mat.render_priority = priority
	return mat


static func stencil(
	node: MultiMeshInstance3D, focus := -1.0, orbit := false, paving := false
) -> void:
	var mat := node.material_override as ShaderMaterial
	var original := mat.shader.code
	var head := "void fragment() {"
	var shaded := original.replace(head, GUARD + head + OPENING)
	# Only the volcanic surfaces catch a thin violet reflection from the disk.
	shaded = shaded.replace("ALBEDO = zd_albedo;", "ALBEDO = zd_albedo * vec3(1.12,0.98,1.08);")
	shaded = (
		shaded
		. replace(
			"#ifdef ZD_CRITTER",
			"""float edge_light = 1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
		EMISSION += zd_albedo * (0.11 + 0.41 * edge_light * edge_light);
		#ifdef ZD_CRITTER"""
		)
	)
	if paving:
		# The side toward the disk catches light only after a stone lifts.
		# Paving at rest retains the dark value of the walkable surface.
		var facets := """
	float lit = max(dot(NORMAL, normalize(vec3(0.39,0.84,-0.65))),0.0);
	float lifting = smoothstep(0.32,0.90,zd_glow);
	float seam = edge_light*edge_light;
	EMISSION += vec3(0.17,0.066,0.29) * lifting * (0.13 + 0.58*lit + 0.42*seam);
	float flint = smoothstep(1.28,1.81,zd_glow);
	EMISSION += vec3(0.33,0.12,0.74) * flint * (0.30 + 0.54*lit + 0.48*seam);
"""
		shaded = shaded.replace("#ifdef ZD_CRITTER", facets + "\n#ifdef ZD_CRITTER")
	if focus >= 0.0:
		var vertex_head := "varying vec3 zd_jewel_position;\nuniform float zd_focus=0.0;\n"
		shaded = shaded.replace("void vertex() {", vertex_head + "void vertex() {")
		shaded = shaded.replace(
			"zd_albedo = CUSTOM0.rgb;", "zd_jewel_position = VERTEX;\n\tzd_albedo = CUSTOM0.rgb;"
		)
		shaded = shaded.replace("#ifdef ZD_CRITTER", FIRELIGHT + "\n#ifdef ZD_CRITTER")
	if orbit:
		var vertex_head := "varying vec3 orbit_xyz;\n"
		shaded = shaded.replace("void vertex() {", vertex_head + "void vertex() {")
		shaded = shaded.replace(
			"zd_albedo = CUSTOM0.rgb;", "orbit_xyz = VERTEX;\n\tzd_albedo = CUSTOM0.rgb;"
		)
		var occlusion := """
	float trough = smoothstep(-0.25,0.58,orbit_xyz.z);
	float in_shadow = 0.27 * (1.0 - smoothstep(1.71,2.52,length(orbit_xyz.xy)));
	float reflected = max(0.0,dot(NORMAL, normalize(vec3(0.34,0.64,-0.73))));
	ALBEDO *= 0.81 + 0.29 * trough - in_shadow;
	EMISSION += vec3(0.19,0.041,0.37) * reflected * (0.24 + 0.76 * edge_light);
"""
		shaded = shaded.replace("#ifdef ZD_CRITTER", occlusion + "\n#ifdef ZD_CRITTER")
	mat.shader = FxTextures.shader(shaded)
	if focus >= 0.0:
		mat.set_shader_parameter(&"zd_focus", focus)
	if ArtLayers.has(ArtLayers.ACTORS):
		VatLooks.Field.apply(mat, &"void")
	node.cast_shadow = OFF


static func piece(parent: Node3D, label: String, mesh: Mesh, mat: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = label
	node.mesh = mesh
	node.material_override = mat
	node.cast_shadow = OFF
	node.set_meta(&"shader_warm", true)
	parent.add_child(node)
	return node


static func ball(radius := 1.0, segments := 32, rows := 14) -> SphereMesh:
	var sphere := SphereMesh.new()
	sphere.radial_segments = segments
	sphere.rings = rows
	sphere.height = radius * 2.0
	sphere.radius = radius
	return sphere


static func tube(rows := 24, sides := 10) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = 1.0
	mesh.bottom_radius = 1.0
	mesh.height = 1.0
	mesh.cap_top = false
	mesh.cap_bottom = false
	mesh.rings = rows
	mesh.radial_segments = sides
	return mesh


## Column local Y runs from zero to one along the segment. Cross-section
## directions remain a metre, even across a very long ray.
static func beam(a: Vector3, b: Vector3) -> Transform3D:
	var delta := b - a
	var d := delta.normalized()
	var pole := Vector3.RIGHT if absf(d.y) > 0.97 else Vector3.UP
	var x := d.cross(pole).normalized()
	var z := x.cross(d).normalized()
	return Transform3D(Basis(x, delta, z), a)


static func plate(radius := 1.0) -> PlaneMesh:
	var tile := PlaneMesh.new()
	tile.size = Vector2.ONE * (radius * 2.0)
	return tile


static func batch(
	parent: Node3D, label: String, mesh: Mesh, mat: Material, slots: int, bounds: AABB
) -> MultiMeshInstance3D:
	var node := MultiMeshInstance3D.new()
	node.name = label
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = slots
	mm.visible_instance_count = 0
	mm.custom_aabb = bounds
	node.multimesh = mm
	node.material_override = mat
	node.cast_shadow = OFF
	node.set_meta(&"shader_warm", true)
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	parent.add_child(node)
	return node


static func put(batch_node: MultiMeshInstance3D, i: int, xf: Transform3D, d: Vector4) -> void:
	var mm := batch_node.multimesh
	mm.set_instance_transform(i, xf)
	mm.set_instance_custom_data(i, Color(d.x, d.y, d.z, d.w))


static func fraction(age: float, ticks: float) -> float:
	return clampf(age / maxf(1.0, ticks), 0.0, 1.0)


static func progress(s: Dictionary, sub := 0.0) -> float:
	return fraction(float(s.age) + sub, float(s.length))
