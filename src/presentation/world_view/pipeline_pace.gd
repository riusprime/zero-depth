extends RefCounted
## Forward+ queues a surface's fallback pipeline on first registration, even
## for a hidden mesh. Drawing it before that job completes makes the renderer
## wait on the driver. Godot counts submissions, but exposes no completion
## fence. Check the same worker pool for spare capacity before the reveal.
##
## This is a pacing hint only. The driver still owns correctness. No worker
## waits on another task, a lock held by the main thread, or the next draw.
## A delayed probe can only lengthen the cover, never hold a rendered frame.

const OVERLAP_US := 650
const MAX_RETRIES := 120
const RETRY_US := 50000

var _group := -1
var _lock := Mutex.new()
var _running := 0
var _peak := 0
var _width := 0
var _retries := 0
var _next_check := 0


static func supported() -> bool:
	return (
		DisplayServer.get_name() != "headless"
		and RenderingServer.get_current_rendering_method() in [&"forward_plus", &"mobile"]
		and slots() > 0
	)


static func slots() -> int:
	# Use the game's configured pool. Treat an unknown or automatic pool
	# as unsupported rather than guessing how many workers Godot started.
	var count := int(ProjectSettings.get_setting("threading/worker_pool/max_threads", -1))
	return count if count >= 1 and count <= 8 else 0


## Poll once per frame after submitting the hidden scene. The hall can open
## while the boot worker is still reading the unrelated combat kits.
func ready(reserved := 0) -> bool:
	if _group >= 0:
		if not WorkerThreadPool.is_group_task_completed(_group):
			return false
		WorkerThreadPool.wait_for_group_task_completion(_group)
		_group = -1
		if _peak >= _width or _retries >= MAX_RETRIES:
			return true
		_retries += 1
		_next_check = Time.get_ticks_usec() + RETRY_US
	if Time.get_ticks_usec() < _next_check:
		return false
	# In separate mode the rendering server already owns a pool task.
	# During the draw it cannot also run a probe. Count the workers left
	# for graphics jobs. Querying the live thread honors --render-thread safe.
	var renderer := 0 if RenderingServer.is_on_render_thread() else 1
	_width = maxi(1, slots() - reserved - renderer)
	_peak = 0
	_group = WorkerThreadPool.add_group_task(
		_check, _width, _width, true, "Graphics queue availability"
	)
	return false


func _check(_index: int) -> void:
	_lock.lock()
	_running += 1
	_peak = maxi(_peak, _running)
	_lock.unlock()
	# Let the scheduler wake all idle workers. A single worker otherwise
	# finishes these tiny tasks in succession, even when the pool is empty.
	OS.delay_usec(OVERLAP_US)
	_lock.lock()
	_running -= 1
	_lock.unlock()


func pending() -> bool:
	return _group >= 0 and not WorkerThreadPool.is_group_task_completed(_group)


func finish() -> void:
	if _group >= 0:
		WorkerThreadPool.wait_for_group_task_completion(_group)
		_group = -1


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _group >= 0:
		WorkerThreadPool.wait_for_group_task_completion(_group)
