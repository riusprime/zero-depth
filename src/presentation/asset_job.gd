extends RefCounted
## Godot 4.7.2 can retain a load token when ResourceLoader.load() runs
## inside a WorkerThreadPool task. Use one normal thread for a whole
## batch of files. Pure calculations still use the pool. The caller owns
## this handle and joins it once, after polling pending() between draws.

var _thread: Thread
var _pool := -1


func start(work: Callable, label: String, reads_assets := true) -> void:
	assert(not active())
	if reads_assets:
		_thread = Thread.new()
		if _thread.start(work) == OK:
			return
		# A platform that cannot create a thread can still finish the load.
		_thread = null
	_pool = WorkerThreadPool.add_task(work, true, label)


## The caller transfers the only responsibility for collecting this task.
func adopt(task_id: int) -> void:
	assert(not active() and task_id >= 0)
	_pool = task_id


func active() -> bool:
	return _thread != null or _pool >= 0


func pending() -> bool:
	if _thread != null:
		return _thread.is_alive()
	return _pool >= 0 and not WorkerThreadPool.is_task_completed(_pool)


func occupies_pool() -> bool:
	return _pool >= 0 and pending()


func finish() -> void:
	if _thread != null:
		_thread.wait_to_finish()
		_thread = null
	elif _pool >= 0:
		WorkerThreadPool.wait_for_task_completion(_pool)
		_pool = -1
