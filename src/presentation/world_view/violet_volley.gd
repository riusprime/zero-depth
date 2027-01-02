extends RefCounted
## The Twin Wardens' violet flame. Reuse the selected pack's ball and flame materials and
## the actual flame card, but draw the entire barrage with three MultiMeshes. Only the
## decorative particle motion and sphere tessellation change. The ordinary look's outline,
## projectile interpolation, danger lights, hit timing and reduced-density path stay intact.

const KEY := &"warden_violet_ember"
const PACK_ID := &"w3o7_bolt_a"
const SOURCE := "res://assets/vfx_zd/tinted_fire/tinted_fire_ball.tscn"
const MAX_BALLS := 128

var visible := 0
var _scale := 1.0
var _body: MultiMesh
var _flame: MultiMesh
var _spark: MultiMesh


func prepare(parent: Node3D, colors: Dictionary) -> bool:
	var defs := PackFx.shared_def()
	var row := defs.row(PACK_ID) if defs != null else -1
	if row < 0 or defs.scenes[row] != SOURCE:
		return false
	var scene := PackFx.scene_at(SOURCE)
	if scene == null:
		return false
	var sample := scene.instantiate() as Node3D
	var ball := sample.get_node_or_null("Ball") as MeshInstance3D
	var plume := sample.get_node_or_null("Flame") as GPUParticles3D
	if ball == null or plume == null or not ball.mesh is SphereMesh or plume.draw_pass_1 == null:
		sample.free()
		return false
	_scale = defs.scales[row]
	# The source is shared by the pool. Never recolor or retessellate the source itself.
	var sphere := ball.mesh.duplicate() as SphereMesh
	sphere.radial_segments = 24
	sphere.rings = 12
	_body = _batch(parent, sphere, _tint(ball, colors), false, ball.cast_shadow)
	_flame = _batch(parent, plume.draw_pass_1, _tint(plume, colors), true)
	# A short tapered segment follows each spark for the original 0.1 seconds.
	var tube := CylinderMesh.new()
	tube.top_radius = 0.02
	tube.bottom_radius = 0.001
	tube.radial_segments = 4
	tube.rings = 0
	tube.height = 1.0
	tube.cap_bottom = false
	var spark := StandardMaterial3D.new()
	spark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var c: Color = colors[&"primary"]
	spark.albedo_color = Color(c.r * 2.0, c.g * 2.0, c.b * 2.0)
	_spark = _batch(parent, tube, spark, false)
	sample.free()
	return true


func _tint(part: GeometryInstance3D, colors: Dictionary) -> ShaderMaterial:
	var material := part.material_override.duplicate() as ShaderMaterial
	for key: StringName in colors:
		material.set_shader_parameter(StringName(String(key) + "_color"), colors[key])
	return material


func _batch(
	parent: Node3D,
	mesh: Mesh,
	material: Material,
	with_color: bool,
	shadows := GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = with_color
	mm.mesh = mesh
	mm.visible_instance_count = 0
	var node := MultiMeshInstance3D.new()
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	node.multimesh = mm
	node.material_override = material
	node.cast_shadow = shadows
	parent.add_child(node)
	return mm


func draw(
	writer: Object,
	ids: Array,
	edges: PackedFloat32Array,
	count: int,
	tip: float,
	edge_radius: float,
	dt: float
) -> void:
	if count == 0 and visible == 0:
		return
	# The native particle budget limits only plumes. Every ball shares one mesh,
	# including when bullets leave the volley in a different order than they entered.
	var decorated := mini(count, MAX_BALLS)
	var k := _scale / edge_radius
	var data: Array = writer.ember_rows(ids, edges, decorated, tip, k, dt)
	var bodies: PackedFloat32Array = data[0]
	if count > decorated:
		bodies.resize(count * 12)
		for j in range(decorated * 12, count * 12, 12):
			# Recover the same axes as ember_rows from the stretched outline.
			bodies[j] = edges[j] * k / tip
			bodies[j + 2] = edges[j + 2] * k
			bodies[j + 3] = edges[j + 3]
			bodies[j + 5] = edges[j + 5] * k
			bodies[j + 7] = edges[j + 7]
			bodies[j + 8] = edges[j + 8] * k / tip
			bodies[j + 10] = edges[j + 10] * k
			bodies[j + 11] = edges[j + 11]
	_upload(_body, bodies, 12)
	_upload(_flame, data[1], 16)
	_upload(_spark, data[2], 12)
	visible = count


func _upload(mm: MultiMesh, buf: PackedFloat32Array, stride: int) -> void:
	@warning_ignore("integer_division")
	var n := buf.size() / stride
	if n > mm.instance_count:
		mm.instance_count = maxi(32, maxi(n, mm.instance_count * 2))
	if n > 0:
		buf.resize(mm.instance_count * stride)
		mm.buffer = buf
	mm.visible_instance_count = n
