extends "res://scripts/checks/combat_trace.gd"
## Render the same three boss encounters in sequence, with the combat trace
## clock, controls and counters. Use --cards=gun_twin:1 --fixed-run --control.
const ENCOUNTERS := {"frozen_shore": 0, "red_canyon": 1, "ruins": 2}


func _initialize() -> void:
	super._initialize()
	if _suite or _build.matrix:
		push_error("Boss encounters have their own workload. Omit --suite and --matrix.")
		quit(2)
		return
	_biomes = ENCOUNTERS.keys()
	_enemies = 1


func _setup_scenario() -> void:
	_boss = ENCOUNTERS[_biomes[_bi]]
	super._setup_scenario()


func _finish_biome() -> void:
	if _boss_frames != _frames.size():
		push_error("Boss missing for part of the encounter. Discarding capture.")
		_restore()
		quit(2)
		return
	super._finish_biome()
