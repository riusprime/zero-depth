extends RefCounted
## Assemble the immutable geometry in a single render-capable queue job.
## Each game view still owns its pools, animation uniforms and active instances.

const PropRig := preload("../prop_vat.gd")
const Figures := preload("power_figures.gd")
const FigureFx := preload("reliquary_fx.gd")
const FigureMesh := preload("reliquary_meshes.gd")
const Guard := preload("guard_powers.gd")
const Impacts := preload("impact_powers.gd")
const Forge := preload("fusion_fx.gd")

static var _built := false
static var _shown := false


static func ready() -> bool:
	if not _built:
		return false
	for rig in Figures.RIGS:
		if not PropRig.prepared(rig.KEY):
			return false
	return true


static func queue_parts(q: ViewBuildQueue) -> void:
	if not ready():
		q.add_next_render("power_pieces", build)


static func build() -> void:
	for rig in Figures.RIGS:
		PropRig.prepare(rig.KEY, rig.build)
	# Geometry caches are shared. Do not retain node trees, actor references or
	# one pool per unowned card. Cached duplicates only cost a dictionary lookup.
	for group: Array in Forge.LAYERS.values():
		for layer: StringName in group:
			Forge.geometry(layer)
	for layer: StringName in [&"spark", &"chip"]:
		Forge.MESH.new().mesh(layer)
	Forge.MESH.feather()
	Forge.MESH.wake()
	for group: Array in Impacts.LAYERS.values():
		for layer: StringName in group:
			Impacts.Meshes.new().shape(layer)
	for group: Array in Guard.LAYERS.values():
		for layer: StringName in group:
			Guard.Shapes.new().create(layer)
	for group: Array in FigureFx.LAYERS.values():
		for layer: StringName in group:
			FigureMesh.new().shape(layer)
	FigureMesh.new().shape(&"scale")
	_built = true


static func queue_samples(q: ViewBuildQueue, receive: Callable) -> void:
	if _shown and ready():
		return
	queue_parts(q)
	q.add_next_surface("warm_powers", receive)


## Cover the vertex layouts and shader combinations used by all live batches.
## A sample uses the very same mesh and material as the first visible attack.
static func samples() -> Array[MultiMeshInstance3D]:
	var out: Array[MultiMeshInstance3D] = []
	for kind: int in [Figures.Kind.BEETLE, Figures.Kind.HAND]:
		var model := Figures.make(kind)
		PropRig.set_pose(model, 0, Transform3D.IDENTITY, Vector4.ZERO, 0.1)
		model.multimesh.visible_instance_count = 1
		out.append(model)
	out.append(_single(Forge.MESH.new().mesh(&"rail"), Forge.MESH.matter()))
	out.append(_single(Impacts.Meshes.new().shape(&"chime"), Impacts.Meshes.pressure()))
	out.append(_single(Guard.Shapes.new().create(&"canopy"), Guard.sheet_material()))
	for id: StringName in [&"ember_crown", &"smoke"]:
		out.append(_single(FigureMesh.new().shape(id), FigureMesh.material_for(id)))
	out.append(_single(Forge.MESH.feather(), Forge.MESH.shadow()))
	out.append(_single(Forge.MESH.feather(), AttackFormMeshes.glow()))
	out.append(_single(Forge.MESH.wake(), AttackFormMeshes.glow()))
	return out


static func mark_drawn() -> void:
	_shown = true


static func _single(mesh: Mesh, material: Material) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = 1
	mm.set_instance_transform(0, Transform3D.IDENTITY)
	mm.set_instance_color(0, Color.WHITE)
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = material
	return node
