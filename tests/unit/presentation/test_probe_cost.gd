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
