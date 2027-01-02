class_name BootWarm
extends Node
## The title splash's own warm-up job (BootSplash.WARM_GROUP): the model files every run's first floor reads
## (ViewWarmup: the hall, the enemies, the devices, the kit and the shop stall), read on one worker
## thread from Main's arrival, beside the effect pack's warm-up. The hall and
## combat batches run one at a time on a dedicated thread, leaving pool
## slots available for effect scenes and graphics. Each boss loads with its floor.
## BootSplash starts this job once Main is in the tree. It frees itself when
## the read is done. On later launches the hall can open after the first group. Floor builds wait
## for ViewWarmup.common_done(). A staged hall does not take input or step.

const MacFloorWarm := preload("mac_floor_warm.gd")

var _mac: MacFloorWarm
var _prefetch: Callable
var _preparing := false


## On a first launch the title still holds input. Give the same worker
## the hall's assets and content while the effect pack is warming up.
static func start(main: Main, cold: bool) -> void:
	var job := BootWarm.new()
	if cold and DisplayServer.get_name() != "headless":
		job._prefetch = main.loads.prefetch_content
	if BootSplash.MacMetal.enabled():
		job._mac = MacFloorWarm.new()
		main.tree_exiting.connect(WorldViewRoot.drop_prebuilt)
		AstralCardArt.warm_icons()
		main.tree_exiting.connect(AstralCardArt.finish_icons)
	main.add_child(job)


func _ready() -> void:
	name = "BootWarm"
	add_to_group(BootSplash.WARM_GROUP)
	ViewWarmup.start_common(_prefetch, _mac.prepare_assets if _mac != null else Callable())


## A cold menu also waits for the real hall's first render.
func boot_warm_progress() -> float:
	if _preparing or _prefetch.is_valid():
		return 0.45 if ViewWarmup.hall_ready() else 0.0
	return 1.0 if ViewWarmup.common_done() else 0.0


## A timeout may leave model reads running as on a repeat visit. Never
## join a busy worker here or reveal the Hall while it is being staged.
func boot_warm_finish() -> bool:
	if _preparing:
		return false
	_prefetch = Callable()  # No late rehearsal once the title has lifted.
	return true


func _process(_delta: float) -> void:
	if _mac != null and _mac.step(get_parent() as Main):
		_mac = null
	if _preparing or not ViewWarmup.hall_ready():
		return
	if _prefetch.is_valid():
		_prefetch = Callable()
		var main := get_parent() as Main
		if not main.loads.stopping:
			_preparing = true
			await HubFlow.prepare(main)
			_preparing = false
	if _mac == null and ViewWarmup.common_done():
		queue_free()


func _exit_tree() -> void:
	# A direct quit can bypass the normal window-close cancellation.
	ViewWarmup.stop_boot()
	ViewWarmup.finish_common()
