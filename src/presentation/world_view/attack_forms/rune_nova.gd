extends Node3D
## Pooled Rune Explosion. One plane and one airborne mesh per active burst.
## All trajectories are evaluated from the simulation clock, including while paused.

const FLOOR_SHADER := preload("rune_nova_floor.gdshader")
const AIR_SHADER := preload("rune_nova_air.gdshader")
const TINT := [Color.WHITE, Color("bc78ff"), Color("51bcff"), Color("e346ff"), Color("ff993c")]
const QUAD := [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]
const TRIANGLES := [0, 1, 2, 0, 2, 3]

var pulse := OmniLight3D.new()
var seals: Array[MeshInstance3D] = []
var flights: Array[MeshInstance3D] = []
var _live := 0
var _glyphs: Texture2D


func setup(glyphs: Texture2D, capacity: int) -> void:
	_glyphs = glyphs
	pulse.visible = false
	pulse.shadow_enabled = false
	pulse.light_specular = 0.25
	add_child(pulse)
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2.ONE * 2.5
	var air_mesh := _air_mesh()
	for k in capacity:
		seals.append(_layer(floor_mesh, FLOOR_SHADER, glyphs, 1))
		flights.append(_layer(air_mesh, AIR_SHADER, glyphs, 2))


func _layer(mesh: Mesh, shader: Shader, glyphs: Texture2D, priority: int) -> MeshInstance3D:
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter(&"runes", glyphs)
	material.set_shader_parameter(&"art_burst", ArtLayers.has(ArtLayers.EFFECTS))
	material.render_priority = priority
	var layer := MeshInstance3D.new()
	layer.mesh = mesh
	layer.material_override = material
	layer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	layer.visible = false
	add_child(layer)
	return layer


## UV carries the local quad. VERTEX encodes group, particle and segment,
## so the per-cast path never rebuilds geometry or emits individual nodes.
static func _air_mesh() -> ArrayMesh:
	var vertices := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	# Sparks, floating sigils, crystal facets, branching discharges, glints.
	var counts := [88, 12, 24, 15, 18]
	var segments := [1, 1, 4, 12, 1]
	for group in counts.size():
		for particle in counts[group]:
			for segment in segments[group]:
				var base := vertices.size()
				for uv: Vector2 in QUAD:
					vertices.append(Vector3(group, particle, segment))
					uvs.append(uv)
				for index: int in TRIANGLES:
					indices.append(base + index)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, 0)
	mesh.custom_aabb = AABB(Vector3(-1.6, -0.2, -1.6), Vector3(3.2, 2.5, 3.2))
	return mesh


func trim(count: int) -> void:
	while seals.size() < count:
		seals.append(_layer(seals[0].mesh, FLOOR_SHADER, _glyphs, 1))
		flights.append(_layer(flights[0].mesh, AIR_SHADER, _glyphs, 2))
	if count == _live:
		return
	if count == 0:
		pulse.visible = false
	for i in range(count, _live):
		seals[i].visible = false
		flights[i].visible = false
	_live = count


func burst(k: int, look: int, b: Dictionary, at: Vector3, low: bool) -> void:
	var radius := maxf(float(b.radius), 0.01)
	var grow := maxf(float(b.grow), 1.0)
	var age := float(b.age)
	var tail := clampf((age - grow) / maxf(float(b.fade), 1.0), 0.0, 1.0)
	var state := Vector4(age / grow, float(b.edge) / radius, tail, float(int(b.uid) % 97))
	var reduced := ViewPrefs.reduced_motion
	var strength := (1.0 if k == 0 else 0.67) * (0.64 if reduced else 1.0)
	var arc := int(b.get("arc", 4096))
	var sector := arc < 4096
	var modified := bool(b.get("modified", false))
	var back := bool(b.get("returning", false))
	var basis := Basis(Vector3.UP, SimPlane.yaw_of(b.angle)) if sector else Basis.IDENTITY
	var transform_3d := Transform3D(basis.scaled(Vector3.ONE * radius), at)
	# The half-width is in metres. Convert once to the floor mesh's local units.
	var band := 0.16 * float(b.size) / radius if modified else 0.0
	var floor_mat := seals[k].material_override as ShaderMaterial
	floor_mat.set_shader_parameter(
		&"front_band", Vector3(band, cos(SimPlane.yaw_of(arc) * 0.5), -1.0 if back else 1.0)
	)
	if modified:
		state.x = 2.0 - state.y if back else state.y
		strength = (0.86 if not reduced else 0.72) if sector else strength
	_pose(seals[k], transform_3d, look, state, strength, reduced)
	# A circular shower would draw outside a shotgun sector or behind the return.
	flights[k].visible = not reduced and not low and not sector and not back
	if k == 0:
		# One short, unshadowed bounce shared by the cast, even with Twin.
		pulse.visible = flights[k].visible
		if pulse.visible:
			pulse.position = at + Vector3.UP * 1.15
			pulse.light_color = TINT[look]
			pulse.omni_range = radius * 1.34
			pulse.light_energy = (0.52 + 2.16 * exp(-state.x * 6.0)) * (1.0 - tail)
	if flights[k].visible:
		_pose(flights[k], transform_3d, look, state, strength, false)


func _pose(
	layer: MeshInstance3D,
	placement: Transform3D,
	look: int,
	state: Vector4,
	strength: float,
	calm: bool
) -> void:
	layer.transform = placement
	layer.visible = true
	var mat := layer.material_override as ShaderMaterial
	mat.set_shader_parameter(&"look", look)
	mat.set_shader_parameter(&"phase", state)
	mat.set_shader_parameter(&"strength", strength)
	if mat.shader == FLOOR_SHADER:
		mat.set_shader_parameter(&"calm", calm)
