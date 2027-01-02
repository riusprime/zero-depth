class_name AffinityState
extends RefCounted
## AFFINITIES.md: the run's rune affinity on this floor (World.affinity; null for None, so a run without
## one hashes and snapshots as before RB). Hashed whenever it exists.

## The numbers (content, kept by the snapshot as loadout).
var table: AffinityTable
## Guardian wards recharge on a sealed arena clear or a new floor. The tick the last one broke
## (-1: none yet).
var ward := 0
var ward_tick := -1
## Ember and Storm share the current dash tick and its grazed actor ids.
var dash_tick := -1
var dash_shocked := PackedInt32Array()
## Counts the presentation and the tests read: the dash shocks given and the poison jumps made on this floor.
var shocks := 0
var jumps := 0


func hash_into(h: StateHasher) -> void:
	for v in [ward, ward_tick, dash_tick, shocks, jumps]:
		h.add_int(v)
	h.add_ints(dash_shocked)
