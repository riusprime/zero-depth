extends RefCounted
## Choose the next construction slice from the observed cadence and the cost
## of recent submissions. One outstanding callback samples command latency.
## It never waits on the render thread or claims to measure GPU execution.
## Headless builds and synchronous tools do not create a budget.

const FIRST_US := 5000
const FLOOR_US := 2000
const SUBMIT_US := 2500
const MAX_HOLDS := 2
const LATE_US := 33000

var cpu_us := FIRST_US
var render_us := SUBMIT_US
var defer_render := false
var previous_us := 0
var lag_us := 0
var pressure_frames := 0
var peak_lag_us := 0
var holds := 0
var _good := 0
var _display_us := 0
var _since := 0
var _last_us := 0
var _mutex := Mutex.new()
var _separate := false


## Read the window once per transition. The game cap can change when a
## new settings profile is applied, so sample it on each process frame.
func setup() -> void:
	_separate = not RenderingServer.is_on_render_thread()
	if DisplayServer.window_get_vsync_mode() != DisplayServer.VSYNC_DISABLED:
		var hz := DisplayServer.screen_get_refresh_rate(DisplayServer.window_get_current_screen())
		if hz >= 15.0:
			_display_us = roundi(1000000.0 / hz)


func begin(now: int, elapsed: int, limit_us: int) -> void:
	var cap := _display_us
	if Engine.max_fps > 0:
		cap = maxi(cap, roundi(1000000.0 / Engine.max_fps))
	_mutex.lock()
	var delay := _last_us
	_last_us = 0
	if _since != 0:
		delay = maxi(delay, now - _since)
	_mutex.unlock()
	adjust(elapsed, limit_us, cap, delay)


## At 60 Hz a normal frame already includes roughly 16.7 ms. Allow small
## scheduler jitter and use two good samples to recover from a miss.
func adjust(elapsed: int, limit_us: int, cap_us: int, delay: int) -> void:
	previous_us = elapsed
	lag_us = delay
	peak_lag_us = maxi(peak_lag_us, delay)
	var stable := maxi(12000, cap_us + 1000)
	var busy := maxi(16500, cap_us + 2000)
	var slow := maxi(25000, cap_us + 3500)
	var pressure := maxi(elapsed, delay)
	if pressure > maxi(cap_us + 3500, LATE_US):
		pressure_frames += 1
	defer_render = pressure > slow and holds < MAX_HOLDS
	holds = holds + 1 if defer_render else 0
	if pressure > busy:
		_good = 0
		cpu_us = maxi(FLOOR_US, cpu_us - (1500 if pressure > slow else 750))
		render_us = maxi(1000, render_us - 750)
		if pressure > slow:
			render_us = mini(render_us, SUBMIT_US)
	elif pressure <= stable:
		_good += 1
		if _good >= 2:
			_good = 0
			cpu_us += 500
			# Repeated pool fills are cheap on the renderer. Let them
			# share the full slice only while draws are keeping up.
			render_us += 1000 if delay < 3000 else 250
	else:
		_good = 0
	cpu_us = mini(cpu_us, limit_us)
	render_us = mini(render_us, cpu_us)


## Only this small measurement object crosses threads. The queued callback
## has no reference to a view, a build queue, or any of their resources.
func submitted() -> void:
	if not _separate:
		return
	_mutex.lock()
	var available := _since == 0
	if available:
		_since = Time.get_ticks_usec()
	_mutex.unlock()
	if available:
		RenderingServer.call_on_render_thread(_received)


func _received() -> void:
	var now := Time.get_ticks_usec()
	_mutex.lock()
	_last_us = now - _since
	_since = 0
	_mutex.unlock()
