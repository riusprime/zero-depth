extends GutTest
## The playable loadout uses the same identities in the gun, the spell row and
## the arena. Rendering those actions must never modify the world.

const TrialWorld := preload("res://src/app/the_trials/trial_world.gd")
const TrialHud := preload("res://src/app/the_trials/trial_hud.gd")
const Magic := preload("res://src/app/the_trials/arena/court_magic.gd")
const Marks := preload("res://src/presentation/world_view/runic_warnings.gd")
const ArenaFx := preload("res://src/presentation/world_view/attack_forms/trial_spell_fx.gd")

var _repo: ContentRepository


func before_all() -> void:
	_repo = ContentRepository.load_all()


func _world() -> TrialWorld:
	var biome: BiomeDefinition = _repo.get_def(&"biomes", &"starfall")
	var w: TrialWorld = PlaygroundScenario.build(
		_repo, &"gun", biome, Vector2i(3, 3), false, TrialWorld, 114
	)
	w.prepare(_repo)
	return w


func _claim(w: TrialWorld, index: int) -> void:
	w.actors.set_pos(0, w.altars[index])
	w.step(InputFrame.make(Vector2i.ZERO, 0, 0, 0, InputFrame.INTERACT))
	assert_false(w.at_altars())


func test_extra_projectile_keeps_the_centre_bolt_and_fans_partial_side_shots() -> void:
	for count in 3:
		var w := _world()
		var powers := PackedInt32Array([40, 85])
		w.ledger.extra_shots = powers.slice(0, count)
		_claim(w, 1)
		w.step(InputFrame.make(Vector2i.ZERO, 0, 0, InputFrame.SHOOT, 0))
		var shots := w.projectiles
		assert_eq(shots.size(), count + 1)
		if shots.size() != count + 1:
			continue
		var base := PlayerBuild.bolt_damage(w, Attacks.bolt_base_damage(Modifiers.bolt(w)))
		assert_eq(shots.damage[0], base)
		assert_eq(shots.second_of(0), 0)
		for j in count:
			var i := j + 1
			assert_eq(shots.damage[i], maxi(1, base * powers[j] / 100))
			assert_eq(shots.second_of(i), ProjectileStore.SECONDARY | ProjectileStore.REPEAT)
			assert_gt(shots.vel_x[i], 0.0)
			assert_gt(shots.vel_y[i] * (1 if j == 0 else -1), 0.0)
		if count == 2:
			assert_eq(shots.root_id[1], shots.root_id[2])
			assert_ne(shots.root_id[0], shots.root_id[1])
		w.step(InputFrame.new())
		assert_eq(shots.size(), count + 1, "extra bolts never echo")


func test_bonus_bolts_cannot_both_proc_on_one_body_but_can_hit_different_enemies() -> void:
	for split: bool in [true, false]:
		var w := _world()
		w.ledger.extra_shots = PackedInt32Array([85, 85])
		_claim(w, 1)
		w.step(InputFrame.make(Vector2i.ZERO, 0, 0, InputFrame.SHOOT, 0))
		var p := w.player_pos()
		for n in 2:
			var id := w.add_enemy(ActorStore.Kind.CHARGER, p + Vector2(3, n))
			var i := w.actors.index_of(id)
			w.actors.invuln[i] = 0
		var a := w.actors.size() - 2
		var b := a + 1 if split else a
		assert_true(ProjectileContacts.apply(w, 1, p, Vector2.RIGHT, 0.1, a, -1))
		var hp := w.actors.hp[b]
		assert_true(ProjectileContacts.apply(w, 2, p, Vector2.RIGHT, 0.1, b, -1))
		assert_eq(w.actors.hp[b] < hp, split)
		var hp_a := w.actors.hp[a]
		assert_true(ProjectileContacts.apply(w, 0, p, Vector2.RIGHT, 0.1, a, -1))
		assert_lt(w.actors.hp[a], hp_a, "the middle shot remains independent")


func test_control_hint_and_ability_caps_switch_together_and_ignore_stick_drift() -> void:
	var hud: TrialHud = add_child_autofree(TrialHud.new())
	hud.setup(_world())
	hud._controls(false)
	var mouse_hint := hud._hint.text
	var motion := InputEventJoypadMotion.new()
	motion.axis_value = 0.06
	hud._input(motion)
	assert_false(hud.pad_active or hud.abilities.pad_active)
	assert_eq(hud._hint.text, mouse_hint)
	motion.axis_value = 0.87
	hud._input(motion)
	assert_true(hud.pad_active and hud.abilities.pad_active)
	assert_ne(hud._hint.text, mouse_hint)
	hud._input(InputEventMouseMotion.new())
	assert_false(hud.pad_active or hud.abilities.pad_active)
	assert_eq(hud._hint.text, mouse_hint)


func test_every_equipped_attack_has_a_matching_picture_and_cooldown() -> void:
	var w := _world()
	_claim(w, 2)
	var hud: TrialHud = add_child_autofree(TrialHud.new())
	var reader := WorldReader.new(w)
	hud.setup(w, reader)
	for id in w.Ledger.SPELLS:
		w.ledger.spells.assign([id])
		w._apply_build()
		var before := w.state_hash()
		hud.new_phase()
		hud.spells.sync(reader)
		var spell := hud.spells.spell_id(0)
		assert_eq(hud.spells.slot_count(), 5)
		assert_eq(spell, StringName("spell_" + String(id)))
		assert_true(hud.spells.artwork.get(spell) is AtlasTexture)
		assert_gte(hud.spells.sweep(0), 0.0)
		assert_lte(hud.spells.sweep(0), 1.0)
		assert_eq(w.state_hash(), before)


func test_hostile_fields_match_the_angled_lane_and_do_not_leak_into_the_next_frame() -> void:
	var marks: Marks = add_child_autofree(Marks.new())
	var lane := Obb.make(Vector2(14, -3), Vector2(4, 0.9), 765)
	marks.begin()
	assert_true(marks.project({"shape": &"lane", "progress": 352, "obb": lane}))
	var data := marks.multimesh
	assert_eq(data.visible_instance_count, 1)
	assert_eq(data.instance_count, marks.MAX_MARKS)
	var projection := Marks.footprint(lane.center, lane.half, lane.angle)
	for u: int in [-1, 1]:
		for v: int in [-1, 1]:
			var corner := (
				lane.center + lane.axis_u * (lane.half.x * u) + lane.axis_v * (lane.half.y * v)
			)
			var displayed := projection * Vector3(u, 0, -v)
			assert_lt(displayed.distance_to(SimPlane.to_3d(corner, Marks.HEIGHT)), 0.001)
	assert_true(
		marks.project({"shape": &"disc", "progress": 654, "radius": 4.1, "center": lane.center})
	)
	assert_eq(data.visible_instance_count, 2)
	assert_false(marks.project({"shape": &"marks", "progress": 760}))
	assert_false(
		marks.project({"shape": &"ring", "progress": 1000, "move": WorldReader.MOVE_SHADOW_RETURN})
	)
	assert_eq(data.visible_instance_count, 2)
	marks.begin()
	assert_eq(data.visible_instance_count, 0)
	assert_eq(marks.multimesh, data)


func test_a_boss_warning_uses_the_whole_group_or_defers_to_the_bespoke_renderer() -> void:
	var marks: Marks = add_child_autofree(Marks.new())
	var lane := Obb.make(Vector2(1, 2), Vector2(3, 0.8), 2100)
	var lanes := {"shape": &"lanes", "obbs": [lane, lane], "locked": true}
	var disk := {"shape": &"disc", "center": lane.center, "radius": 4.0, "locked": false}
	var group := {"shape": &"marks", "items": [disk, lanes], "progress": 561}
	marks.begin()
	assert_true(marks.project(group))
	assert_eq(marks.multimesh.visible_instance_count, 3)
	for _i in Marks.MAX_MARKS:
		group.items.append(disk)
	assert_false(marks.project(group))
	assert_eq(marks.used, 3)
	assert_eq(marks.multimesh.visible_instance_count, 3)


func test_all_interventions_leave_a_quiet_arena_when_the_bell_rings() -> void:
	var w := _world()
	_claim(w, 0)
	var magic: Magic = add_child_autofree(Magic.new())
	magic.setup(w.centre, w.RADIUS)
	var dir := w.director
	for kind in dir.Calendar.EVENTS + dir.Calendar.CURSES:
		dir.finish(w)
		dir.arena = dir.Arena.new()
		dir.arena.begin(w, kind, w.RADIUS, 17, 100)
		dir.arena.duration = dir.duration
		for i in range(1, w.actors.size()):
			dir.arena.landed(w, i, i - 1)
		for j in range(1, 295):
			dir.arena.advance(w, j)
		var before := w.state_hash()
		magic.sync(w)
		assert_eq(w.state_hash(), before)
		assert_eq(magic.keeper, SimPlane.to_3d(w.player_pos(), 0.72))
		dir.finish(w)
		magic.sync(w)
		assert_eq(magic.count(), 0)
		assert_false(magic._pool.visible)
		for n in magic._veils:
			assert_false(n.visible)


func test_long_lived_fire_is_bounded_and_casts_cannot_reappear_after_a_reward() -> void:
	var view: ArenaFx = add_child_autofree(ArenaFx.new())
	var pos := Vector2(6, 8)
	var zone := {"trial": {"paused": true, "player": pos}}
	view.begin(1, pos)
	for i in 45:
		view._flames(SimPlane.to_3d(pos), 2.8, 1.0, i)
	view.finish()
	for k in view.CAPACITY.size():
		assert_lte(view.count(k), view.CAPACITY[k])
	assert_gt(view.count(view.Form.FLAME), 0)
	assert_gt(view.count(view.Form.SPARK), 0)
	assert_gt(view.count(view.Form.LIGHT), 0)
	view.sync(zone, [], {}, 88, true)
	assert_eq(view.count(), 0)
	assert_eq(view.get_child_count(), view.CAPACITY.size())
