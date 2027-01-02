extends "res://scripts/checks/transition_frames.gd"
## Write one fresh archive. Metal can crash serializing a previously loaded
## archive after new descriptors have been added to it.


class BiomeRoute:
	extends "res://scripts/checks/transition_route.gd"
	var recording_more := false

	func _ready_floor(index: int) -> void:
		await super._ready_floor(index)
		if recording_more or index != count:
			return
		recording_more = true
		await _record_hero(&"summoner", 19, 6)
		await _record_hero(&"engineer", 20261006, 5)
		await _record_hero(&"blade", 525, 1)
		print("BIOMES DONE")

	func _record_hero(id: StringName, seed_value: int, floors: int) -> void:
		if id == &"blade":
			SwordLock.grant(main.profile)
		else:
			Main.CharacterFlow.Roster.grant(main.profile, id)
		Main.CharacterFlow.Roster.remember(main.profile, id)
		main._seeds = RunSeeds.new(seed_value)
		_begin("restart_" + String(id))
		main.restart()
		await _ready_floor(1)
		for index in range(2, floors + 1):
			await _gate(index)


func _start() -> void:
	if (
		not OS.has_feature("macos")
		or (
			OS.get_environment("ZD_METAL_RECORD").is_empty()
			and OS.get_environment("ZD_METAL_CAPTURE") != "1"
		)
	):
		quit(2)
		return
	root.add_child(BiomeRoute.new())
	var boot := (load("res://src/app/boot.tscn") as PackedScene).instantiate()
	root.add_child(boot)
	current_scene = boot
