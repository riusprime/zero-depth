extends GutTest

const Roster := preload("res://src/app/character_trial/roster.gd")
const Hero := preload("res://src/app/character_trial/hero_world.gd")
const CLICK := InputFrame.PRIMARY
var repo: ContentRepository


func before_all() -> void:
	repo = ContentRepository.load_all()


func _floor(id: StringName) -> FloorPlan:
	var plan := FloorPlan.new_run(Main.RUN_ID, 4404, id, true)
	plan.repo = repo
	plan.build()
	return plan


func _choose(w: Hero, id: int) -> void:
	w.constellation_offer = PackedInt32Array([id])
	Constellations.take(w, 0)
	w.refresh_forms()


func _start(w: Hero) -> void:
	for tick in 200:
		w.step(InputFrame.new())


func _fire(w: Hero) -> void:
	for k in w.item_tables.size():
		if w.item_tables[k].id == &"ember_core":
			assert_true(BuildSlots.take(w, k))
			CardLevels.set_level(w, k, 3)
			break
	assert_true(Starfall.meteor_on(w))


func _damage(w: Hero, i: int, part := -1) -> int:
	var before := w.actors.hp[i]
	w.strike(i, 100, w.player_pos(), w.take_root(), part, part >= 0)
	return before - w.actors.hp[i]


func test_twin_star_and_relative_damage_of_children() -> void:
	for id in Roster.IDS:
		var w := _floor(id).world as Hero
		_start(w)
		w.player.crit_chance_permille = 0
		var spirit := id == Roster.SPIRIT
		var form := w.card_base + (2 if spirit else 1)
		var local: int = Hero.Hunt.Rune.BROOD if spirit else WorkshopParts.Part.SPLITTER
		var card := w.card_base + 6 + local
		var i := w.actors.index_of(w.add_dummy(w.player_pos() + Vector2.RIGHT * 1.35, 0.3, 999999))
		assert_true(BuildSlots.take(w, form))
		assert_true(BuildSlots.take(w, card))
		assert_eq(CardLevels.cap(w, form), 1)
		assert_eq(CardLevels.cap(w, card), 3)
		CardLevels.set_level(w, card, 3)
		w.refresh_forms()
		assert_eq(_damage(w, i), 100)
		var allies := w.hunt.host.size()
		var mastery := w.machine.mastery
		w.loop = 2
		assert_true(BuildSlots.take(w, form))
		w.refresh_forms()
		assert_eq(_damage(w, i), 115)
		_choose(w, Constellations.TWIN_STAR)
		assert_eq(_damage(w, i), 130)
		assert_true(BuildSlots.take(w, card))
		w.refresh_forms()
		assert_eq(_damage(w, i), 130)
		assert_eq(_damage(w, i, local), 169)
		w.loop = 3
		CardLevels.set_level(w, form, 3)
		CardLevels.set_level(w, card, 5)
		w.refresh_forms()
		assert_eq(_damage(w, i), 160)
		assert_eq(_damage(w, i, local), 256)
		assert_eq(w.hunt.host.size(), allies)
		assert_eq(w.machine.mastery, mastery)
		assert_eq(w.rank(local), 3)
		_choose(w, Constellations.PRISM)
		_choose(w, Constellations.PRISM)
		assert_eq(AttackSlots.limit(w, AttackSlots.ELEMENT), 4)
		var hp := w.actors.max_hp[0]
		_choose(w, Constellations.GLASS_SKY)
		assert_lt(w.actors.max_hp[0], hp)
		assert_eq(w.actors.hp[0], w.actors.max_hp[0])
		assert_eq(_damage(w, i, local), 512)


func test_echo_hits_on_tick_ten_without_rerolling_or_chaining() -> void:
	for id in Roster.IDS:
		var w := _floor(id).world as Hero
		_start(w)
		w.loop = 2
		_choose(w, Constellations.STARFALL)
		_choose(w, Constellations.SUPERNOVA)
		_fire(w)
		for count in 2:
			Starbound.take(w, Starbound.ECHO_CAST)
		Starbound.take(w, Starbound.ARC_JUMP)
		var at := w.player_pos() + Vector2.RIGHT
		var i := w.actors.index_of(w.add_dummy(at, 0.3, 99999))
		w.add_dummy(at + Vector2.RIGHT * 0.9, 0.3, 99999)
		w.step(InputFrame.new())
		for n in 5:
			var root := w.begin_attack(10)
			w.trace(root, at, at, 0.55, 10)
			w.strike(i, 10, w.player_pos(), root)
			w.strike(i, 10, w.player_pos(), root)
			w.strike(i, 10, w.player_pos(), w.take_root(), -1, true)
		assert_eq(w.pending.size(), 5)
		assert_eq(w.starbound_jump_roots.size(), 5)
		assert_eq(w.meteors.size(), Starfall.METEOR_FIELDS)
		var hp := w.actors.hp[i]
		w.tick += 9
		w._advance_repeats()
		assert_eq(w.actors.hp[i], hp)
		w.tick += 1
		w._advance_repeats()
		assert_lt(w.actors.hp[i], hp)
		assert_true(w.pending.is_empty())
		assert_eq(w.starbound_jump_roots.size(), 5)
		assert_eq(w.meteor_attacks, 5)
		assert_true(w.machine.devices.is_empty())
		assert_true(w.hunt.brood.is_empty())


func _verify_resume(stage: FloorPlan) -> void:
	var w := stage.world as Hero
	var errors := PackedStringArray()
	WorldSnapshot.take(w, errors)
	assert_true(errors.is_empty(), str(errors))
	var save := RunSaver.payload_of(w, stage.run, stage.stage_seed, PackedByteArray())
	var back := FloorPlan.continued(Main.RUN_ID, bytes_to_var(var_to_bytes(save)), true)
	back.repo = repo
	back.build()
	assert_eq(back.err, "")
	if not back.world:
		return
	assert_eq(back.world.state_hash(), w.state_hash())
	for t in 24:
		var frame := InputFrame.make(
			Vector2i.ZERO, 800, 230, 0, InputFrame.INTERACT if t == 1 else 0
		)
		w.step(frame)
		back.world.step(frame)
		if t == 15 and w.hero_id == Roster.SPIRIT:
			assert_eq(w.hunt.returning, 0)
			assert_true(w.hunt.brood.is_empty())
	assert_eq(back.world.state_hash(), w.state_hash())


func _rails(w: Hero) -> WorkshopDevice:
	var a := WorkshopDevice.new(w.player_pos() + Vector2.RIGHT * 0.25)
	a.end = a.pos + Vector2.RIGHT * 3
	var b := WorkshopDevice.new(a.pos + Vector2(1.2, -1.7))
	b.end = b.pos + Vector2.DOWN * 3.4
	w.machine.devices.append(a)
	w.machine.devices.append(b)
	return a


func test_featured_builds_cross_the_loop_gate_and_resume_mid_attack() -> void:
	for id in Roster.IDS:
		var spirit := id == Roster.SPIRIT
		var plan := _floor(id)
		var first := plan.world as Hero
		var form := first.card_base + (2 if spirit else 1)
		var local := first.card_base + (12 if spirit else 16)
		for idx in [form, local, first.card_base + (13 if spirit else 15)]:
			assert_true(BuildSlots.take(first, idx))
		CardLevels.set_level(first, local, 3)
		first.refresh_forms()
		first.boss_flow.ascension = true
		first.boss_flow.ascend_choice = Ascension.Choice.LOOP
		plan.run.finish_floor(first)
		var stage := FloorPlan.next_floor(plan.run, plan.run_biomes, {}, true)
		stage.repo = repo
		stage.build()
		var w := stage.world as Hero
		assert_eq(w.loop, 2)
		assert_eq(w.constellation_offer.size(), 3)
		assert_eq(CardLevels.level(w, local), 3)
		assert_true(BuildSlots.take(w, form))
		assert_true(BuildSlots.take(w, local))
		_choose(w, Constellations.STARFALL)
		_start(w)
		_fire(w)
		for n in 4:
			Starbound.take(w, Starbound.ECHO_CAST)
		w.add_dummy(w.player_pos() + Vector2(1.6, 0.6), 0.3, 99999)
		w.add_dummy(w.player_pos() + Vector2(1.6, -0.6), 0.3, 99999)
		var saw: WorkshopDevice
		if not spirit:
			saw = _rails(w)
		for tick in 50:
			w.step(InputFrame.make(Vector2i.ZERO, 700, 245, CLICK if spirit else 0, 0))
			if spirit and w.hunt.marks.min() > 0 and not w.pending.is_empty():
				break
			if not spirit and not saw.split.is_empty():
				break
		assert_false(w.pending.is_empty())
		if spirit:
			assert_eq(w.hunt.brood.size(), 2)
			assert_gt(w.hunt.marks.min(), 0)
			assert_ne(w.hunt.marks[0], w.hunt.marks[1])
			assert_true(w.hunt.host.any(func(ally): return ally.kind == Hero.Hunt.Host.HOUND))
		else:
			assert_false(saw.split.is_empty())
			assert_eq(saw.rail, w.machine.devices[1].pos)
			assert_eq(w.meteor_attacks, 2)
		_verify_resume(stage)


func test_all_forms_advance_meteor_and_schedule_echo_cast() -> void:
	for id in Roster.IDS:
		var w := _floor(id).world as Hero
		_start(w)
		w.loop = 2
		_choose(w, Constellations.STARFALL)
		_fire(w)
		for n in 4:
			Starbound.take(w, Starbound.ECHO_CAST)
		w.add_dummy(w.player_pos() + Vector2.RIGHT * 1.6, 0.3, 999999)
		for k in 6:
			assert_true(BuildSlots.take(w, w.card_base + k))
			w.refresh_forms()
			var before := w.meteor_attacks
			var fired := false
			var root := w.take_root()
			for i in 156:
				var phase := i % 52
				var press := CLICK if phase == 0 or phase == 8 else 0
				var held := CLICK if phase == 0 or (phase >= 8 and phase <= 34) else 0
				w.step(InputFrame.make(Vector2i.ZERO, 0, 180, held, press))
				if w.meteor_attacks > before and w.pending.any(func(e): return e.root > root):
					fired = true
					break
			assert_true(fired, "%s / form %s" % [id, k])


func test_personal_card_order_and_twin_star_match_the_build_page() -> void:
	for id in Roster.IDS:
		var w := _floor(id).world as Hero
		w.loop = 2
		var idx := w.card_base + 7
		assert_true(BuildSlots.take(w, idx))
		assert_true(BuildSlots.take(w, w.card_base + 8))
		CardLevels.set_level(w, idx, 3)
		_choose(w, Constellations.TWIN_STAR)
		var face := PickPanel.card_face(self, WorldReader.new(w), idx)
		assert_eq(face.form_line, tr("HERO_PAYLOAD") % 30)
		assert_true(BuildSlots.take(w, idx))
		w.refresh_forms()
		var page := BuildPage.new()
		add_child_autofree(page)
		page.open(Wand.read(w), Wand.slots(w), WorldReader.new(w))
		assert_string_contains(page._detail.text, tr("HERO_LOCAL_NOW") % 30)
		assert_string_contains(page._detail.text, "→   " + tr(Roster.key(id, 7)))
		page._pick_up(0)
		page._carry(1)
		assert_string_contains(page._detail.text, tr("HERO_PATH_ONLY"))
		await wait_physics_frames(2)


func test_mid_track_reversal_does_not_start_a_new_attack() -> void:
	var w := _floor(Roster.RIG).world as Hero
	_start(w)
	w.loop = 2
	_choose(w, Constellations.STARFALL)
	_fire(w)
	for n in [1, 15, 16]:
		assert_true(BuildSlots.take(w, w.card_base + n))
	w.refresh_forms()
	var saw := _rails(w)
	for t in 13:
		w.step(InputFrame.make(Vector2i.ZERO, 700, 245, 0, 0))
	assert_false(saw.split.is_empty())
	if saw.split.is_empty():
		return
	var before := w.meteor_attacks
	var child: Vector2 = saw.split.pos
	var blade := saw.finish
	w.machine._drive(w, saw)
	w.step(InputFrame.make(Vector2i.ZERO, 700, 245, 0, 0))
	assert_lt(saw.split.pos.x, child.x)
	assert_lt(saw.finish.y, blade.y)
	assert_eq(w.meteor_attacks, before)
	assert_eq(w.machine.devices.size(), 2)


func test_elite_damage_and_deep_wounds_use_shared_status_rules() -> void:
	for id in Roster.IDS:
		var w := _floor(id).world as Hero
		_start(w)
		w.loop = 2
		w.player.crit_chance_permille = 0
		var i := w.actors.index_of(w.add_dummy(w.player_pos() + Vector2.RIGHT, 0.3, 999999))
		_choose(w, Constellations.HUNTERS_SKY)
		assert_eq(_damage(w, i, 0), 100)
		w.actors.kinds[i] = ActorStore.Kind.BREAKER
		assert_eq(_damage(w, i, 0), 150)
		_choose(w, Constellations.STARFALL)
		_fire(w)
		_choose(w, Constellations.DEEP_WOUNDS)
		for n in 10:
			_damage(w, i)
		assert_gt(w.actors.burn_stacks[i], 0)
		assert_gt(ElementLevels.deep_dot(w, 100), 100)
		assert_eq(w.meteor_attacks, 0)


func test_powered_wire_triggers_only_one_chain() -> void:
	var w := _floor(Roster.RIG).world as Hero
	_start(w)
	w.loop = 2
	_choose(w, Constellations.STARFALL)
	_fire(w)
	for n in [4, 11, 15]:
		assert_true(BuildSlots.take(w, w.card_base + n))
	w.refresh_forms()
	var p := w.player_pos()
	var mine := WorkshopDevice.new(p + Vector2.LEFT * 2)
	mine.powered = true
	var second := WorkshopDevice.new(p + Vector2.RIGHT * 2)
	w.machine.devices.append(mine)
	w.machine.devices.append(second)
	w.add_dummy(p + Vector2.UP * 0.3, 0.3, 99999)
	for n in 12:
		w.step(InputFrame.new())
	assert_gt(mine.fired, 0)
	assert_gt(second.fired, mine.fired)
	assert_eq(second.root, mine.root)
	assert_eq(w.meteor_attacks, 1)


func test_older_saves_get_defaults_without_replacing_installed_parts() -> void:
	for id in Roster.IDS:
		var plan := _floor(id)
		var w := plan.world as Hero
		assert_true(BuildSlots.take(w, w.card_base + 1))
		assert_true(BuildSlots.take(w, w.card_base + 6))
		w.refresh_forms()
		if id == Roster.RIG:
			_rails(w)
		var save := RunSaver.payload_of(w, plan.run, plan.stage_seed, PackedByteArray())
		var data: Dictionary = save.world.world
		for field in [
			"rank_key", "ranks", "payloads", "residue", "pending", "repeats", "touched", "arc_used"
		]:
			data.erase(field)
		data.hunt.erase("brood")
		for old in [
			"charges",
			"tool",
			"tool_cd",
			"tool_total",
			"crane",
			"hazards",
			"source",
			"pickup_tick",
			"install_tick",
			"dock"
		]:
			data.machine.erase(old)
		data.machine.upgrades.erase("patches")
		data.machine.upgrades.triggers.resize(9)
		data.machine.upgrades.last_trigger.resize(9)
		for unit in data.machine.devices:
			for old in ["plates", "wear", "engaged_until", "protected_until"]:
				unit.erase(old)
			unit.erase("bomb_id")
			unit.erase("rail")
			unit.erase("split")
		var back := FloorPlan.continued(Main.RUN_ID, bytes_to_var(var_to_bytes(save)), true)
		back.repo = repo
		back.build()
		assert_eq(back.err, "")
		if not back.world:
			return
		var restored := back.world as Hero
		restored.refresh_forms()
		assert_eq(restored.cached_row, w.cached_row)
		assert_eq(restored.machine.devices.size(), w.machine.devices.size())
		assert_eq(restored.machine.upgrades.triggers.size(), WorkshopParts.NAMES.size())
		assert_eq(restored.state_hash(), w.state_hash())
