extends SceneTree
## On-demand generation sweep. Run with --headless -s scripts/checks/forgotten_rooms.gd
## Optional user args: seed count per destination and first seed.

const Lab := preload("res://tests/support/forgotten_lab.gd")


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var count := clampi(int(args[0]), 1, 10000) if args.size() > 0 else 100
	var first := int(args[1]) if args.size() > 1 else 1
	var failures := 0
	var dead_ends := 0
	var retries := 0
	for cycle in [1, 2]:
		for destination in [2, 3, 4]:
			for n in range(first, first + count):
				var p := Lab.plan(n, destination, Lab.HEROES[n % 4], cycle)
				var error := p.err if p.world == null else Lab.layout_error(p.world)
				if not error.is_empty() or p.run.fusion_room == p.world.floor_layout.forgotten_room:
					print("FAIL seed=", n, " floor=", destination, " loop=", cycle, " ", error)
					failures += 1
					continue
				var f := p.world.floor_layout
				dead_ends += int(f.neighbours(f.forgotten_room).size() == 1)
				retries += p.run.layout_variant
			print("Loop ", cycle, " floor ", destination, " seeds ", first, "..", first + count - 1)
	print(
		"Forgotten rooms: ",
		6 * count,
		" layouts, ",
		failures,
		" failures, ",
		dead_ends,
		" dead ends, ",
		retries,
		" retries"
	)
	quit(int(failures != 0))
