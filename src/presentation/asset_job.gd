extends RefCounted
## A load token was retained in 4.7.2 when ResourceLoader.load() ran
## inside a WorkerThreadPool task. Use one normal thread for a whole
## batch of files and for long calculations. In separate render mode a
## waiting renderer can run pool tasks. Keep only short jobs there. The
## caller polls this handle between draws, then joins it exactly once.

var _thread: Thread
var _pool := -1


func start(work: Callable, label: String, dedicated := true) -> void:
	assert(not active())
	if dedicated:
		_thread = Thread.new()
		if _thread.start(work) == OK:
			return
		# A platform that cannot create a thread can still finish the load.
		_thread = null
	_pool = WorkerThreadPool.add_task(work, true, label)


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
		# Safe rendering drains its commands on the owner. During a direct
		# quit there is no next frame to service a worker's material request.
		if _thread.is_alive() and RenderingServer.is_on_render_thread():
			while _thread.is_alive():
				RenderingServer.force_sync()
				OS.delay_usec(1000)
		_thread.wait_to_finish()
		_thread = null
	elif _pool >= 0:
		WorkerThreadPool.wait_for_task_completion(_pool)
		_pool = -1
