extends RefCounted
## Flat coals only. Ground decal geometry is independent of the burn radius.

const SHADER := preload("ember_bed.gdshader")
static var _mesh: PlaneMesh


static func make_pool(capacity: int) -> AttackFormPool:
	if _mesh == null:
		_mesh = PlaneMesh.new()
		_mesh.size = Vector2(2.0, 2.0)
	var material := ShaderMaterial.new()
	material.shader = SHADER
	return AttackFormPool.new(&"ember_bed", _mesh, material, capacity)
