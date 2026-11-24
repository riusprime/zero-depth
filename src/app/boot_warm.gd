class_name BootWarm
extends Node
## The title splash's own warm-up job (BootSplash.WARM_GROUP): the model files every run's first floor reads
## (ViewWarmup.warm_common: the bosses, the enemies, the devices, the kit and the shop stall), read on one worker
## thread from Main's arrival, beside the effect pack's warm-up, so the first floor's load finds them in their caches
## (cold, the boss models alone held a floor's load for seconds). One task, not one per cache: two model tasks beside
## the effect scenes' reads (the pool has 4 threads) hung the game at the title, every launch (evidence
## STARTUP_FREEZE). BootSplash starts it once Main is in the tree (it loads this script by path); it frees itself when
## the read is done. On a later launch the menu is up while it reads: the hub, a floor's load and the Playground wait
## for ViewWarmup.common_done() before they read the same caches. App only: nothing here reads or writes the sim.


## Adds the job under `main` (BootSplash calls it by name).
static func start(main: Node) -> void:
	main.add_child(BootWarm.new())


func _ready() -> void:
	name = "BootWarm"
	add_to_group(BootSplash.WARM_GROUP)
	ViewWarmup.start_common()


## 0 while the worker reads, 1 once it is done.
func boot_warm_progress() -> float:
	return 1.0 if ViewWarmup.common_done() else 0.0


## Waits for the worker (a first launch's title lifts only after it).
func boot_warm_finish() -> void:
	ViewWarmup.finish_common()


func _process(_delta: float) -> void:
	if ViewWarmup.common_done():
		queue_free()


func _exit_tree() -> void:
	ViewWarmup.finish_common()  # Main going (the game quits): nothing frees the caches while the worker fills them
