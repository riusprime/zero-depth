extends RefCounted
## Each temporary avatar is created and freed on the main thread. The queue
## can draw between enemy kinds. The mesh worker only consumes captured
## arrays, poses and immutable look data after those temporary nodes are gone.
const READ_US := 1550
const MacMetal := preload("../mac_metal.gd")

var tint: Color
var outline: Color
var glow: float
var shadows: bool
var _poses: Array[int] = []
var _meshes: Array[Dictionary] = []
var _proxies := {}
var _elites := {}
var _surfaces := {}
var _pending := []
var _metal := MacMetal.enabled()


func _init(enemy_tint: Color, outline_color: Color, energy: float) -> void:
	tint = enemy_tint
	outline = outline_color
	glow = energy
	shadows = ViewPrefs.enemy_shadows == "proxy"


func queue_capture(q: ViewBuildQueue, horde: Array[int], vat: bool) -> void:
	for kind: int in EliteAvatar.HEIGHTS:
		q.add_next("actor_capture", _capture_elite.bind(kind))
	if not vat:
		return
	var chargers := [WorldReader.KIND_CHARGER, WorldReader.KIND_HATCHLING]
	for kind: int in horde + chargers + SoloVat.KINDS:
		if VatCrowd.supports(kind):
			q.add_next("actor_capture", _capture_mesh.bind(kind, false))
			q.add_next("actor_capture", _capture_shadow.bind(kind))
	for kind: int in VatCrowd.VARIANT_KINDS:
		if VatCrowd.supports(kind):
			q.add_next("actor_capture", _capture_mesh.bind(kind, true))


func _capture_mesh(kind: int, variant: bool) -> void:
	var color := VariantLooks.cast(kind, tint) if variant else tint
	var input := VatBake.capture_mesh(kind, color, glow, outline, _request)
	if not input.is_empty():
		_meshes.append(input)
	if not variant:
		_poses.append(kind)


func _capture_shadow(kind: int) -> void:
	if not shadows or EnemyShadows.has_proxy(kind):
		return
	var avatar := VatBake.reference_of(kind, Color.TRANSPARENT, 0.0)
	_proxies[kind] = EnemyShadows.capture_proxy(avatar, _request)
	avatar.free()


func _capture_elite(kind: int) -> void:
	var avatar := _elite(kind)
	if shadows and not EnemyShadows.has_proxy(kind):
		_proxies[kind] = EnemyShadows.capture_proxy(avatar, _request)
	var sources := {}
	for part: MeshInstance3D in RigMerge.pieces_under(avatar):
		var mesh := part.mesh
		if mesh != null and not sources.has(mesh):
			var surfaces := []
			for s in mesh.get_surface_count():
				surfaces.append(_request(mesh, s))
			sources[mesh] = surfaces
	_elites[kind] = sources
	avatar.free()


## ArrayMesh readback is synchronous on the render thread, particularly
## on Vulkan. Share one read between each skin, variant and shadow and
## allow a frame boundary in the middle of a many-surface enemy.
func _request(mesh: Mesh, surface: int) -> Array:
	var cached: Dictionary = _surfaces.get_or_add(mesh, {})
	if not cached.has(surface):
		var dst := []
		cached[surface] = dst
		_pending.append([mesh, surface, dst])
	return cached[surface]


func read(q: ViewBuildQueue) -> void:
	# The first Metal read can spend the entire slice waiting on the
	# previous draw. Budget the remaining reads after that first fence.
	var deadline := 0 if _metal else Time.get_ticks_usec() + READ_US
	while not _pending.is_empty():
		var row: Array = _pending.pop_back()
		var mesh: Mesh = row[0]
		(row[2] as Array).assign(EnemyModels.surface_arrays(mesh, row[1]))
		if deadline == 0:
			deadline = Time.get_ticks_usec() + READ_US
		elif not _pending.is_empty() and Time.get_ticks_usec() >= deadline:
			q.add_next("capture_surfaces", read.bind(q))
			return


func _elite(kind: int) -> EliteAvatar:
	var avatar := EliteAvatar.new()
	avatar.enemy_tint = tint
	avatar.role_glow = glow
	avatar.setup(kind)
	return avatar


## Pose lookup can construct an avatar the first time a rig is used. Cache
## every requested body before the worker packs its vertices.
func queue_bake(q: ViewBuildQueue) -> void:
	_surfaces.clear()
	for kind: int in _poses:
		q.add_next("actor_poses", VatBake.pose_for.bind(kind))
	q.add_next_render("actor_bakes", _bake_meshes)
	for kind: int in _elites:
		q.add_next("actor_merge", _merge_elite.bind(kind))


func _bake_meshes() -> void:
	for input in _meshes:
		VatBake.bake_captured(input)
		var kind: int = input.kind
		# Setting Shader.code alone still defers compilation to the first
		# material that requests the rendering handle on the main thread.
		VatLooks.body_shader(VatBake.pose_for(WorldReader.body_kind(kind)), input.two).get_rid()
		input.clear()
	for kind: int in _proxies:
		EnemyShadows.bake_proxy(kind, _proxies[kind])
		_proxies[kind].clear()


func _merge_elite(kind: int) -> void:
	var avatar := _elite(kind)
	RigMerge.merge(avatar, kind, _elites[kind])
	avatar.free()
	_elites.erase(kind)
