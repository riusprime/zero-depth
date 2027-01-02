class_name FloorCadence
extends RefCounted
## "every two floors". A floor feature (the shop, cursed chests) is on floor
## `floor_index` when floor_index >= first and (floor_index - first) is a multiple of `every`: with first 1 and every
## 2, floors 1, 3, 5, 7 ... (a 3-floor run gets floors 1 and 3). `every` <= 0: never; `every` 1: every floor from
## `first`. floor_index counts the run's floors from 1 and must keep counting past the run's last floor (an endless
## loop passes the run's absolute floor number, never the floor within a loop, or two featured floors could meet
## where one loop ends and the next begins). A pure function of the floor number: no draw, no state.


static func on(floor_index: int, first: int, every: int) -> bool:
	if every <= 0 or floor_index < first:
		return false
	return (floor_index - first) % every == 0


## One appointment per loop, occasionally two separated by three floors.
## Rebuild from a private loop stream. A room that did not fit can retry
## later, but a declined offer counts and even a loop boundary keeps a gap.
static func pact_due(run: RunState) -> bool:
	if run.final_fight or run.table.floors < 1:
		return false
	var count := 0
	var last := -10
	for floor_no in run.pact_floors:
		if floor_no < run.run_floor():
			last = maxi(last, floor_no)
			count += int(floor_no > run.loop_floors)
	if count >= 2 or run.run_floor() - last < (3 if count > 0 else 2):
		return false
	var rng := RngStream.derive(run.run_seed, "map:pacts:%d" % run.loop)
	var pair := run.table.floors >= 5 and rng.chance_permille(200)
	var first := 2 if run.pact_floors.has(run.loop_floors) else 1
	var end := run.table.floors - (3 if pair else 0)
	if first > end:
		return false
	var target := rng.range_int(first, end)
	return (count == 0 or pair) and run.floor_index >= target + count * 3
