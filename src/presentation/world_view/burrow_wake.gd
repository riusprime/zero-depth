extends MultiMeshInstance3D
## The Brood Mother's submerged body pushes up the stone already under it.
## The pressure moves from cell to cell. The grit stays in floor coordinates.
## Targeting and the separate eruption footprint belong to TelegraphViews.

const MAX_CHIPS := 130
const CELL := 0.39

var _written := 0


func _init() -> void:
	name = "BurrowWake"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = GroundSlamViews.rock_mesh()
	mm.instance_count = MAX_CHIPS
	mm.visible_instance_count = 0
	multimesh = mm
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT
	mat.roughness = 0.93
	mat.metallic_specular = 0.17
	material_override = mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	extra_cull_margin = 3.0
	visible = false


func begin() -> void:
	_written = 0


func finish() -> void:
	if _written != multimesh.visible_instance_count:
		multimesh.visible_instance_count = _written
	if visible != (_written > 0):
		visible = _written > 0


func push(at: Vector2, radius: float, tick: int, floor_fx: GroundSlamViews) -> void:
	var still := ViewPrefs.reduced_motion
	var sparse := ViewPrefs.effects_density == "low"
	var cell := CELL * (1.24 if sparse else 1.0)
	var span := radius * 1.13
	var reach := ceili(span / cell) + 1
	var home := Vector2i(floori(at.x / cell), floori(at.y / cell))
	for v in range(home.y - reach, home.y + reach + 1):
		for u in range(home.x - reach, home.x + reach + 1):
			if _written >= MAX_CHIPS:
				return
			var key := (u * 73856093) ^ (v * 19349663)
			var dx := VfxCore.h(key, 13)
			var dy := VfxCore.h(key, 87)
			var here := (Vector2(u, v) + Vector2(dx, dy) * 0.82 + Vector2(0.09, 0.09)) * cell
			var offset := here - at
			if offset.length_squared() >= span * span:
				continue
			var distance := offset.length()
			var f := distance / span
			var grit := VfxCore.h(key, 7)
			# Short, staggered upheavals keep moving once the body stops under the target.
			var ripple := 0.0 if still else sin(tick * 0.155 - distance * 5.2 + 3.8 * dy)
			var lift := smoothstep(0.0, 0.29, 1.0 - f) * (0.77 + 0.23 * ripple)
			var ridge := smoothstep(0.27, 0.73, f)
			var size := (0.19 + 0.33 * grit) * (0.69 + 0.37 * ridge) * lift
			if size < 0.026:
				continue
			var direction := offset / maxf(distance, 0.01)
			var pos := here + direction * lift * (0.05 + 0.085 * ridge)
			var high := size * (0.42 + 0.35 * dx + ridge * 0.19)
			var y := (high * 0.31 + lift * 0.06) * (0.54 + 0.46 * ridge)
			var face := Basis(Vector3.UP, TAU * dx + lift * (dy - 0.5))
			face = face.rotated(Vector3.RIGHT, (dx - 0.5) * 0.83 * lift)
			face = face.scaled_local(Vector3(size, high, size * (0.64 + 0.45 * dy)))
			var col := floor_fx.stone_dark.lerp(floor_fx.stone, 0.35 + 0.6 * dx).lightened(
				0.06 + 0.12 * dy
			)
			if grit < 0.1:
				col = col.lerp(Color("#a5bf4a"), 0.54)
			multimesh.set_instance_color(_written, col)
			multimesh.set_instance_transform(_written, Transform3D(face, SimPlane.to_3d(pos, y)))
			_written += 1
