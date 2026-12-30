extends MultiMeshInstance3D
## A short helix of brass flecks and crystal slivers above each waking socket. One depth-
## writing draw serves the whole ring. Tiny fragments emerge, orbit once and fall away.

const LIMIT := 96
const GOLD := Color("#FFD679")
const MATERIAL := """
shader_type spatial;
render_mode cull_disabled;
void fragment() {
	vec3 c = COLOR.rgb;
	float rim = pow(1.0 - clamp(abs(dot(VIEW, NORMAL)), 0.0, 1.0), 2.0);
	ALBEDO = c;
	METALLIC = 0.4;
	ROUGHNESS = 0.34;
	EMISSION = c * (0.32 + UV.x * 2.1 + 1.12 * rim);
}
"""

static var _crystal: ArrayMesh
static var _lit: ShaderMaterial
var _n := 0


func _init() -> void:
	name = "RuneShimmer"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if _crystal == null:
		_crystal = _build()
		_lit = ShaderMaterial.new()
		_lit.shader = HubProps._shader(MATERIAL)
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = _crystal
	batch.instance_count = LIMIT
	batch.visible_instance_count = 0
	multimesh = batch
	material_override = _lit
	custom_aabb = AABB(Vector3(-10, -1, -10), Vector3(20, 6, 20))


func begin() -> void:
	_n = 0


func settle() -> void:
	multimesh.visible_instance_count = _n


func scatter(center: Vector3, slot: int, color: Color, t: float) -> void:
	if t >= 1.0 or t <= 0.0 or ViewPrefs.reduced_motion:
		return
	var count := 6 if ViewPrefs.effects_density == "low" else 14
	for k in count:
		if _n >= LIMIT:
			return
		var variation := sin(k * 13.49 + float(slot)) * 0.5 + 0.5
		var s := clampf((t - variation * 0.24) / 0.76, 0.0, 1.0)
		if s <= 0.0 or s >= 1.0:
			continue
		var arc := 4.0 * s * (1.0 - s)
		var gold := k % 3 == 0
		var turn := k * 2.4 + slot * 1.13 + s * (3.3 if gold else -2.13)
		var radial := Vector3.RIGHT.rotated(Vector3.UP, turn)
		var p := center + radial * (0.13 + s * (0.31 + variation * 0.64))
		p.y += 0.18 + arc * (0.46 + variation * (1.11 if gold else 0.73))
		var h := (0.19 + variation * 0.22) * sqrt(arc)
		var w := h * (0.38 if gold else 0.28)
		var b := Basis(Vector3.UP, turn - k * 0.44).rotated(radial, s * 4.1 + k)
		var xf := Transform3D(b.scaled_local(Vector3(w, h, w)), p)
		var tint := GOLD if gold else color.lerp(HubProps.BLUE_CORE, 0.23 + 0.53 * variation)
		multimesh.set_instance_color(_n, tint.srgb_to_linear())
		multimesh.set_instance_transform(_n, xf)
		_n += 1


static func _build() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 5:
		var a := Vector3.RIGHT.rotated(Vector3.UP, TAU * float(k) / 5.0) * 0.5
		var b := a.rotated(Vector3.UP, TAU / 5.0)
		for upper: bool in [true, false]:
			var tip := Vector3(0.13, 0.69, -0.07) if upper else Vector3(-0.15, -0.35, 0.0)
			var n := (a - tip).cross(b - tip).normalized()
			if n.dot(a) < 0:
				n *= -1.0
			for vertex: Vector3 in [a, b, tip]:
				st.set_normal(n)
				st.set_uv(Vector2((0.58 if upper else 0.17) + 0.28 * float(k % 2), 0.0))
				st.add_vertex(vertex)
	return st.commit()
