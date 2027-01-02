extends RefCounted
## Only the Mac game uses this speculative work. The normal floor queue
## still owns the handoff and can finish any partially prepared cache.

const Assembly := preload("floor_assembly.gd")
const SLICE_US := 1800

var _programs := ViewBuildQueue.new()
var _meshes: Array = []
var _surface := 0
var _available := Semaphore.new()
var _assets := Semaphore.new()
var _reading := false
var _started := false


## Run alongside kit loading, after the last enemy file and
## before common_done() publishes the caches to the first floor.
func prepare_assets() -> void:
	# Hand off a snapshot of the immutable imports. The model worker
	# never reads the surface array cache while preparing poses.
	_meshes = EnemyModels._surfaces.keys()
	_available.post()
	Assembly._warm_assets()
	if ViewPrefs.enemy_vat and RenderSwitches.SHADER_WARMUP:
		var kinds: Array[int] = []
		for kind: int in (
			ShaderWarmup.HORDE_KINDS
			+ [WorldReader.KIND_CHARGER, WorldReader.KIND_HATCHLING]
			+ SoloVat.KINDS
		):
			if VatCrowd.supports(kind):
				kinds.append(kind)
		VatBake.warm_poses(kinds)
	_assets.post()


## Read only immutable imported meshes on the render owner. Never retain
## runtime wardrobe meshes or start a second worker on the shared caches.
func step(main: Main) -> bool:
	if main.loads.stopping or main.run != null or main.view != null:
		return ViewWarmup.common_done()
	if not _reading:
		_reading = _available.try_wait()
	if not _reading or not _meshes.is_empty():
		if _reading:
			_read_surfaces()
		return false
	if not _started:
		if not _assets.try_wait():
			return false
		_started = true
		# With no prepared shaders, leave compilation under the floor cover.
		if not DirAccess.dir_exists_absolute(BootSplash.MacMetal.SOURCE):
			return true
		Assembly.FloorPrograms.queue(_programs)
	if not _programs.done():
		_programs.run_owner_slice(SLICE_US * .001)
		return false
	return ViewWarmup.common_done() and not main.loads.busy() and WorldViewRoot.prebuild(1.0)


func _read_surfaces() -> void:
	# On Metal the first read can wait for the preceding draw. Give
	# subsequent reads a small budget after that fence, once per frame.
	var deadline := 0
	while not _meshes.is_empty():
		var mesh: Mesh = _meshes.back()
		if _surface == mesh.get_surface_count():
			_meshes.pop_back()
			_surface = 0
			continue
		EnemyModels.surface_arrays(mesh, _surface)
		_surface += 1
		var now := Time.get_ticks_usec()
		if deadline == 0:
			deadline = now + SLICE_US
		elif now >= deadline:
			return
