extends GutTest
## The phase HUD's "New: <enemy>" line skips the enemy kinds the profile had met before the floor began (the Codex's
## enemies), and still announces the others; with no known set (a run that fills no Codex) it announces every kind.

const KIND := WorldReader.KIND_CHARGER


func _world() -> World:
	var w := SaveLab.floor_world(1, 1)
	w.actors.invuln[0] = 1 << 24
	if w.boss_flow != null:
		w.boss_flow.arrive_left = 0
	w.add_enemy(KIND, w.player_pos() + Vector2(6.0, 0.0))
	return w


func _announced(known: Dictionary) -> PackedStringArray:
	var w := _world()
	var hud := PhaseHud.new()
	add_child_autofree(hud)
	hud.set_known_kinds(known)
	hud.sync(WorldReader.new(w))
	return hud.current_entry()


func test_an_unmet_kind_is_announced() -> void:
	var r := WorldReader.new(_world())
	assert_has(Array(r.new_kinds()), KIND, "the floor brings the Charger")
	var line := _announced({})
	assert_eq(line.size(), 2)
	assert_eq(line[0], "HUD_NEW_ENEMY")


func test_a_met_kind_is_not_announced() -> void:
	assert_true(_announced({KIND: true}).is_empty(), "no line for an enemy met in an earlier run")


func test_another_kind_met_does_not_silence_it() -> void:
	assert_eq(_announced({WorldReader.KIND_NEEDLE: true})[0], "HUD_NEW_ENEMY")
