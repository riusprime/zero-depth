class_name Seeds
extends RefCounted
## Local and PR runs sample at most 200 seeds per configurable loop. Manual Verify runs
## set ZD_FULL_SEEDS=1 for the full sweep. Only tests read this flag.
##
## A threshold over the seed set is written as a share of the loop's own count (`seeds * 8 / 10`), so it scales
## exactly and is unchanged at the full count.

const ENV := "ZD_FULL_SEEDS"
const LOCAL_MAX := 200


## The seeds a loop of `full` seeds runs here: `full` in the GitHub full suite, at most 200 elsewhere.
static func count(full: int) -> int:
	return count_for(full, OS.get_environment(ENV))


## The rule under count(): `full` when `flag` (the environment variable's value) is "1", else at most LOCAL_MAX.
static func count_for(full: int, flag: String) -> int:
	return full if flag == "1" else mini(full, LOCAL_MAX)
