extends SceneTree
## Compare the same Gatekeeper at the same range with one main attack.
## godot --headless --path . -s scripts/balance/trials_projectiles.gd
## Forced builds and a stationary, invulnerable Keeper. No ordinary support,
## drops, casts from other schools, dash interactions or player input variance.

const Trials := preload("res://src/app/the_trials/trial_world.gd")
const TEST_TICKS := 25 * SimTick.TICKS_PER_SECOND
const PHASE := 30
var _repo: ContentRepository
var _failed := false


func _initialize() -> void:
	call_deferred("_start")


func _start() -> void:
	_repo = ContentRepository.load_all()
	for attack: StringName in [&"fireball", &"ice_lances", &"gun"]:
		var split := PackedInt32Array()
		for n in 3:
			split.append(_sample(attack, n))
		if split[0] <= 0 or split[1] <= split[0] or split[2] > split[1] * 1.05:
			push_error("Check single-target extra shots for %s %s" % [attack, split])
			_failed = true
	quit(1 if _failed else 0)


func _sample(attack: StringName, extras: int) -> int:
	var biome: BiomeDefinition = _repo.get_def(&"biomes", &"starfall")
	var w: Trials = PlaygroundScenario.build(
		_repo, &"gun", biome, Vector2i(3, 3), false, Trials, 113
	)
	w.prepare(_repo)
	w.ledger.wave = PHASE - 1
	w.actors.set_pos(0, w.altars[1])
	w.step(InputFrame.make(Vector2i.ZERO, 0, 0, 0, InputFrame.INTERACT))
	var book := w.ledger
	book.relics.clear()
	book.mutations.clear()
	book.spells.clear()
	var shooting := attack == &"gun"
	if shooting:
		book.upgrades[&"attack_speed"] = 4
	else:
		book.spells.append(attack)
	book.extra_shots = PackedInt32Array([55, 55]).slice(0, extras)
	w._apply_build()
	w.actors.set_pos(0, w.centre)
	w.actors.invuln[0] = 100000
	var director := w.director
	director._spawn(w, director.star_kind, w.centre + Vector2(4, 0))
	w.combat_ticks = director.duration
	director.advance(w, w.combat_ticks)
	var i := w.actors.index_of(w.star_id)
	if i != 1 or w.actors.size() != 2 or not w.boss_alive():
		push_error("Missing or unexpected duel opponent")
		_failed = true
		return 0
	var hp := w.actors.hp[i]
	var shots := 0
	var impacts := 0
	while w.combat_ticks - director.duration < TEST_TICKS and not w.choosing_card():
		var aim := w.actors.pos(i) - w.player_pos()
		var cursor := w.last_event_seq()
		w.step(
			InputFrame.make(
				Vector2i.ZERO,
				Kin.angle_of(aim),
				roundi(aim.length() * 100),
				InputFrame.SHOOT if shooting else 0,
				0
			)
		)
		for event in w.events_since(cursor):
			if (
				event.kind == SimEvent.Kind.DAMAGE
				and event.target_id == w.star_id
				and event.amount_applied > 0
			):
				impacts += 1
		shots += int(shooting and w.shot_tick == w.tick - 1)
		if w.player_dead() or w.actors.size() != 2 or w.tick > 2400:
			push_error("Duel did not run under controlled conditions")
			_failed = true
			return 0
	var loss := hp - w.actors.hp[i]
	print(
		attack, " +", extras, "    damage ", loss, "    hits ", impacts, "    gun triggers ", shots
	)
	return loss
