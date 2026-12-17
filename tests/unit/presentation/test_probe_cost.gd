extends GutTest

const Probe := preload("res://scripts/checks/perf_probe.gd")


func test_catch_up_latches_each_tick_and_syncs_only_the_final_state() -> void:
	var rows := {
		"sim_ms": [8, 1, 1, 1, 1],
		"latch_ms": [9, 2, 2, 2, 2],
		"sync_ms": [10, 20, 30, 40, 50],
		"frame_ms": [100, 200, 300, 400, 500],
	}
	var expected := [100.0, 223.0, 336.0, 449.0, 562.0]
	for steps in expected.size():
		assert_eq(Probe.frame_cost(rows, 1, steps), expected[steps], "%d steps" % steps)


func test_fixed_probe_uses_frames_and_refills_once_after_a_slow_frame() -> void:
	var spans := preload("res://scripts/checks/frame_spans.gd").new()
	assert_true(spans.parse("fixed-run"))
	assert_true(spans.valid_clock(1.0 / 60.0))
	assert_false(spans.elapsed(2000000, 59, 1.0))
	assert_true(spans.elapsed(1000, 60, 1.0))
	assert_false(spans.refill_due(0.99))
	assert_true(spans.refill_due(1.04))
	assert_false(spans.refill_due(1.05))
	spans.per_frame()
	spans.start_clock()
	assert_eq(spans.frames, 0)
	assert_true(spans.refill_due(1.0))
