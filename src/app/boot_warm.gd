class_name BootWarm
extends Node
## The title splash's own warm-up job (BootSplash.WARM_GROUP): the model files every run's first floor reads
## (ViewWarmup.warm_common: the bosses, the enemies, the devices, the kit and the shop stall), read on one worker
## thread while the title is up, beside the effect pack's warm-up, so the first floor's load finds them in their
## caches (cold, the boss models alone held a floor's load for seconds). One task, not one per cache: two model
## tasks beside the effect scenes' reads (the pool has 4 threads) hung the game at the title, every launch
## (evidence STARTUP_FREEZE). BootSplash starts it once Main is in the tree (it loads this script by path); it frees
## itself when the read is done. App only: nothing here reads or writes the sim.

var _task := -1


## Adds the job under `main` (BootSplash calls it by name).
static func start(main: Node) -> void:
	main.add_child(BootWarm.new())


func _ready() -> void:
	name = "BootWarm"
	add_to_group(BootSplash.WARM_GROUP)
	_task = WorkerThreadPool.add_task(ViewWarmup.warm_common, true, "boot_models")


## 0 while the worker reads, 1 once it is done.
func boot_warm_progress() -> float:
	return 1.0 if _task < 0 or WorkerThreadPool.is_task_completed(_task) else 0.0


## Waits for the worker (the title lifts only after it: a floor's load reads the same caches).
func boot_warm_finish() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


func _process(_delta: float) -> void:
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		boot_warm_finish()
		queue_free()


func _exit_tree() -> void:
	boot_warm_finish()  # A task is waited for once
