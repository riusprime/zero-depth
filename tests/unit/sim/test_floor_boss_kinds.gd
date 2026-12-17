extends GutTest
## The boss kinds a floor's fights can bring in (WorldReader.floor_boss_kinds): the view draws each once behind the
## loading cover (ShaderWarmup), so a boss's first frame in its room compiles no pipeline.


func _table(kind: int) -> BossTable:
	var t := BossTable.new()
	t.kind = kind
	return t


func _world() -> World:
	var w := CombatLab.world()
	w.boss_tables = [
		_table(WorldReader.KIND_GATEKEEPER),
		_table(WorldReader.KIND_TWIN_WARDEN),
		_table(WorldReader.KIND_COLOSSUS),
		_table(WorldReader.KIND_PRISM),
	]
	return w


func test_no_boss_flow_no_kinds() -> void:
	assert_eq(WorldReader.new(_world()).floor_boss_kinds(), PackedInt32Array())


func test_the_boss_rooms_boss() -> void:
	var w := _world()
	w.boss_flow = BossFlow.create(0)
	assert_eq(
		WorldReader.new(w).floor_boss_kinds(), PackedInt32Array([WorldReader.KIND_GATEKEEPER])
	)


func test_the_twin_wardens_bring_their_second_body() -> void:
	var w := _world()
	w.boss_flow = BossFlow.create(1)
	assert_eq(
		WorldReader.new(w).floor_boss_kinds(),
		PackedInt32Array([WorldReader.KIND_TWIN_WARDEN, WorldReader.KIND_TWIN_WARDEN_VIOLET])
	)


func test_the_final_fights_bodies_once_each() -> void:
	var w := _world()
	w.boss_flow = BossFlow.create(-1)  # the final arena's flow has no boss room boss
	w.final_fight = FinalFight.create(PackedInt32Array([2, 3, 2]), 60)
	assert_eq(
		WorldReader.new(w).floor_boss_kinds(),
		PackedInt32Array([WorldReader.KIND_COLOSSUS, WorldReader.KIND_PRISM])
	)
