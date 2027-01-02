class_name IceViews
extends Node3D
## Frozen Shore's slicks share a textured mesh. Keep their bounds on the simulation
## rectangles, with small chips in the frosted edge to break up the straight lines.

const ICE := preload("res://assets/textures/kit/shore_ice.png")
const LIFT := 0.014
const CORNER := 0.29
const CHIP := 0.095

var patch_count := 0


func build(reader: WorldReader, seed_value: int) -> void:
	patch_count = reader.ice_patch_count()
	if patch_count == 0:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 7919 + 9001
	var sheet := SurfaceTool.new()
	sheet.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in patch_count:
		_patch(sheet, reader.ice_patch(i), rng)
	var mi := MeshInstance3D.new()
	mi.name = "IceSheet"
	mi.mesh = sheet.commit()
	mi.material_override = sheet_material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


static func sheet_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = ICE
	m.texture_repeat = false
	m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	m.roughness = 0.28
	m.metallic_specular = 0.9
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.emission_enabled = true
	m.emission_texture = ICE
	m.emission = Color("#C7E9FF")
	m.emission_energy_multiplier = 0.53
	return m


## A fan keeps the reflection continuous across the entire patch. Vary the crop
## and turn it half a turn so neighbouring cracks differ but the light agrees.
static func _patch(st: SurfaceTool, r: Rect2, rng: RandomNumberGenerator) -> void:
	var corners := [
		r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)
	]
	var outline := PackedVector2Array()
	for i in 4:
		var a: Vector2 = corners[i]
		var b: Vector2 = corners[(i + 1) % 4]
		var along := a.direction_to(b)
		var inward := -along.orthogonal()
		var start := a + along * rng.randf_range(0.14, CORNER)
		var end := b - along * rng.randf_range(0.14, CORNER)
		var steps := ceili(a.distance_to(b) / 0.32)
		outline.append(start)
		for j in range(1, steps):
			var t := (j + rng.randf_range(-0.3, 0.3)) / steps
			outline.append(start.lerp(end, t) + inward * rng.randf_range(0.0, CHIP))
		outline.append(end)
	var turn := rng.randf() < 0.5
	var crop := Vector2(rng.randf(), rng.randf()) * 0.06
	for i in outline.size():
		for p: Vector2 in [r.get_center(), outline[i], outline[(i + 1) % outline.size()]]:
			var uv := (p - r.position) / r.size
			uv = crop + uv * (Vector2.ONE - crop * 2.0)
			st.set_uv(Vector2.ONE - uv if turn else uv)
			st.set_normal(Vector3.UP)
			st.add_vertex(SimPlane.to_3d(p, LIFT))
