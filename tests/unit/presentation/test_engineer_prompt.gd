extends GutTest

const HeroWorld := preload("res://src/app/character_trial/hero_world.gd")

var _locale := ""
var _world: HeroWorld
var _reader: WorldReader
var _row: AbilitySquares
var _camera: Camera3D
var _viewport: SubViewport


func before_each() -> void:
	_locale = TranslationServer.get_locale()
	TranslationServer.set_locale("en")
	InputDefaults.apply()
	_world = HeroWorld.new(3, PlayerTable.starting_values())
	_world.mode = HeroWorld.Kit.WORKSHOP
	_world.hero_id = &"engineer"
	_world.machine.form = HeroWorld.BASE
	_world.campaign = true
	_world.tick = 400
	_world.actors.set_pos(0, Vector2.ZERO)
	_reader = WorldReader.new(_world)
	_viewport = SubViewport.new()
	_viewport.size = Vector2i(1280, 720)
	_viewport.own_world_3d = true
	add_child_autofree(_viewport)
	_camera = Camera3D.new()
	_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_camera.position = Vector3(0, 8, 8)
	_viewport.add_child(_camera)
	_camera.look_at(Vector3.ZERO)
	_camera.make_current()
	await get_tree().process_frame
	_row = AbilitySquares.new()
	_viewport.add_child(_row)


func after_each() -> void:
	TranslationServer.set_locale(_locale)


func test_wear_follows_the_hero_and_camera_then_expires() -> void:
	_world.say("HERO_RIG_WEAR", 30)
	_row.sync(_reader)
	var cue := _row.engineer_prompt
	var feet := _camera.unproject_position(SimPlane.to_3d(_reader.player_pos()))
	assert_true(cue.visible)
	assert_eq(cue.text, "Worn down · Dash nearby to repair")
	assert_almost_eq(cue.get_rect().get_center().x, feet.x, 1.0)
	assert_gt(cue.position.y, feet.y)
	assert_eq(_row.row_height(), AbilitySquares.SIDE)
	var old := cue.get_rect().get_center().x
	_camera.position.x += 1.0
	cue._process(0.0)
	assert_lt(cue.get_rect().get_center().x, old)
	_world.actors.set_pos(0, Vector2(3.0, 0.0))
	_row.sync(_reader)
	assert_gt(cue.get_rect().get_center().x, old)
	_world.tick = _world.feedback_until
	_row.sync(_reader)
	assert_false(cue.visible)


func test_bomb_takes_priority_and_shows_the_current_binding_in_both_languages() -> void:
	_world.say("HERO_RIG_WEAR", 150)
	_world.machine.tool = {"kind": &"bomb", "start": _world.tick, "duration": 78}
	_row.pad_active = false
	_row.sync(_reader)
	var cue := _row.engineer_prompt
	var key := AbilitySquares.glyph_text(&"interact", false)
	assert_eq(cue.text, "[%s] Detonate" % key)
	TranslationServer.set_locale("es")
	_row.pad_active = true
	_row.sync(_reader)
	var pad := AbilitySquares.glyph_text(&"interact", true)
	assert_ne(key, pad)
	assert_eq(cue.text, "[%s] Detonar" % pad)
	_world.tick += 78
	_row.sync(_reader)
	assert_eq(cue.text, "Desgaste · Esquiva cerca para reparar")
	_world.tick = _world.feedback_until
	_row.sync(_reader)
	assert_false(cue.visible)


func test_world_interaction_keeps_its_space_and_its_button() -> void:
	var interaction := InteractPrompt.new()
	_viewport.add_child(interaction)
	interaction.show_prompt(_reader, "Open")
	_world.say("HERO_RIG_WEAR", 150)
	_row.sync(_reader)
	var cue := _row.engineer_prompt
	assert_true(cue.visible)
	assert_false(cue.get_global_rect().intersects(interaction.get_global_rect()))
	_world.machine.tool = {"kind": &"bomb", "start": _world.tick, "duration": 78}
	_row.sync(_reader)
	assert_false(cue.visible)
	interaction.hide_prompt()
	cue._process(0.0)
	assert_true(cue.visible)
