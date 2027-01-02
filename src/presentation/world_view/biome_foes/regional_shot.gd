extends RefCounted
## One surface per hostile dart. A bright tip and dark silhouette
## stay legible on a bright floor even when bloom and particles are disabled.
const THORN := WorldReader.KIND_THORNBACK
const GLASS := WorldReader.KIND_GLASSBLOWER
const NEEDLE := WorldReader.KIND_SLING_NEEDLE
const SENTRY := WorldReader.KIND_VOID_SENTRY
const WEAVER := WorldReader.KIND_VOID_WEAVER
const MAX_IDLE := 64
const INK := Color("#281426")
const FLARE := Color("#fff9a4")
const AMBER := Color("#ffc11d")
const TRAILS := {
	THORN: Color("#ec7922"),
	GLASS: Color("#42df99"),
	NEEDLE: Color("#6e9cff"),
	SENTRY: Color("#FA6637"),
	WEAVER: Color("#FF68A8"),
}
const TRAIL := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec3 trail_color : source_color;
uniform float strand;
void fragment() {
	if (UV.x < -0.5) {
		vec3 dye = pow(COLOR.rgb, vec3(2.2));
		float bright = smoothstep(0.55,0.97,dye.r);
		ALBEDO = dye * (0.65 + 2.45 * bright);
		ALPHA = 1.0;
	} else {
		vec2 p = vec2(UV.x, UV.y * 2.0 - 1.0);
		float k = smoothstep(0.0, 0.62, p.x) * (1.0-smoothstep(0.78,1.0,p.x));
		float halo = pow(max(0.0,1.0-abs(p.y)),2.0) * k;
		float curl = (0.1 + 0.18 * strand) * sin(p.x * (6.2 + 5.3 * strand));
		float braid = abs(abs(p.y) - abs(curl));
		float thread = (1.0 - smoothstep(0.0,0.21,braid)) * k;
		ALBEDO = trail_color * (0.48 + 0.67 * halo + 1.23 * thread);
		ALPHA = min(0.98,0.67*halo+thread);
	}
}
"""

var _mesh := {}
var _pool := {}


func make(kind: int) -> Node3D:
	if not TRAILS.has(kind):
		return null
	if not _mesh.has(kind):
		_mesh[kind] = _carve(kind)
		_pool[kind] = []
	var idle: Array = _pool[kind]
	if not idle.is_empty():
		var reused: Node3D = idle.pop_back()
		reused.visible = true
		return reused
	var n := MeshInstance3D.new()
	n.mesh = _mesh[kind]
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.set_meta(&"regional_kind", kind)
	return n


func recycle(n: Node3D) -> bool:
	if not n.has_meta(&"regional_kind"):
		return false
	var idle: Array = _pool[n.get_meta(&"regional_kind")]
	if idle.size() >= MAX_IDLE:
		n.queue_free()
	else:
		n.visible = false
		idle.append(n)
	return true


## Faceted spearhead along +X. Colour seams are split deliberately to keep
## the cutting edge sharp even on a half-pixel-wide spark.
static func _dart(
	st: SurfaceTool, start: Vector3, end: Vector3, width: float, base: Color, tip: Color
) -> void:
	var axis := end - start
	var mid := start + axis * 0.39
	var normal := axis.normalized().cross(Vector3.UP) * width
	var up := Vector3.UP * width * 0.7
	var prev := mid + normal
	for i in range(1, 7):
		var a := i * TAU / 6.0
		var edge := mid + normal * cos(a) + up * sin(a)
		st.set_color(base)
		st.add_vertex(start)
		st.add_vertex(prev)
		st.add_vertex(edge)
		st.set_color(tip)
		st.add_vertex(end)
		st.add_vertex(edge)
		st.add_vertex(prev)
		prev = edge


## A broken piece of the Glassblower's globe. The flat facets let its
## indigo, green and polished faces read on the small seven-shot fan.
static func _shard(st: SurfaceTool) -> void:
	var ring: Array[Vector3] = [
		Vector3(-.21, 0, -.048),
		Vector3(-.078, 0, -.145),
		Vector3(.105, 0, -.096),
		Vector3(.227, 0, .018),
		Vector3(-.042, 0, .145),
		Vector3(-.184, 0, .088)
	]
	var facets: Array[Color] = [
		Color("#56379e"),
		Color("#64d7aa"),
		Color("#f0fff2"),
		Color("#dafff4"),
		Color("#3d967e"),
		Color("#8175eb")
	]
	for rim: bool in [true, false]:
		var scale_f := 1.23 if rim else 1.0
		var lift := -0.019 if rim else 0.0
		var peak := Vector3(-.025, lift + .107, -.008)
		for k in ring.size():
			st.set_color(INK if rim else facets[k])
			st.add_vertex(peak)
			st.add_vertex(ring[k] * scale_f + Vector3.UP * lift)
			st.add_vertex(ring[(k + 1) % ring.size()] * scale_f + Vector3.UP * lift)


static func _carve(kind: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mat := ShaderMaterial.new()
	mat.shader = FxTextures.shader(TRAIL)
	mat.render_priority = 5
	mat.set_shader_parameter(&"trail_color", TRAILS[kind])
	mat.set_shader_parameter(&"strand", 0.91 if kind == NEEDLE else (0.6 if kind == THORN else 0.1))
	# Render the soft tail underneath the silhouette in the same submission.
	var back := -1.51 if kind == NEEDLE else (-1.16 if kind == THORN else -1.34)
	st.set_color(Color.WHITE)
	for uv: Vector2 in [
		Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.ZERO, Vector2.ONE, Vector2.DOWN
	]:
		st.set_uv(uv)
		st.add_vertex(Vector3(lerpf(back, 0.38, uv.x), 0.0, (uv.y - 0.5) * 0.62))
	st.set_uv(Vector2(-1, -1))
	if kind == GLASS:
		_shard(st)
	else:
		# The Sling Needle keeps its two threads and the ordinary Needle's cold plasma.
		var width := 0.101 if kind == THORN else (0.129 if kind == WEAVER else 0.082)
		var base := Color("#8fabff") if kind == NEEDLE else AMBER
		var point := Color("#e0ebff") if kind == NEEDLE else FLARE
		_dart(st, Vector3(-.355, -.035, 0), Vector3(.365, -.035, 0), width * 1.37, INK, INK)
		_dart(st, Vector3(-.3, 0, 0), Vector3(.31, 0, 0), width, base, point)
	for s in [-1.0, 1.0]:
		match kind:
			THORN:
				# Barbed, paired seed husks.
				_dart(
					st,
					Vector3(-0.29, 0, 0.15 * s),
					Vector3(0.06, 0.01, 0),
					0.042,
					Color("#ee5821"),
					AMBER
				)
			GLASS:
				# The two smaller shards tumble away from the fracture.
				_dart(
					st,
					Vector3(-0.42, 0, 0.10 * s),
					Vector3(-0.24, 0.028, 0.063 * s),
					0.045,
					Color("#8a77dc"),
					Color("#9dffcf")
				)
			WEAVER:
				_dart(
					st,
					Vector3(-0.49, 0.025, 0.162 * s),
					Vector3(0.081, 0.041, 0),
					0.059,
					Color("#B242D9"),
					FLARE
				)
				_dart(
					st,
					Vector3(-0.367, 0.085 * s, 0),
					Vector3(0.082, 0.038, 0),
					0.033,
					Color("#FF6E36"),
					AMBER
				)
			SENTRY:
				# Three glowing orange diamond tips, held apart from violet spell light.
				_dart(
					st,
					Vector3(-0.15, 0.017, 0),
					Vector3(0.06, 0.017, 0.132 * s),
					0.031,
					Color("#FF6D24"),
					FLARE
				)
			NEEDLE:
				# Two tightly plied threads behind the needle.
				_dart(
					st,
					Vector3(-0.53, 0, 0.048 * s),
					Vector3(-0.15, 0, 0.026 * s),
					0.021,
					Color("#6786ff"),
					Color("#c8dcff")
				)
	st.set_material(mat)
	return st.commit()
