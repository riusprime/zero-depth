extends RefCounted
## Applies a run's choices to this Keeper only. Rebuild from the unmodified gun
## and blade numbers so revisiting a shop never multiplies earlier bonuses.

const Ledger := preload("rewards/trial_rewards.gd")
const S := Stats.Stat
const DASH_TICKS := 84
const SPELL_IDS := {
	&"fireball": Spells.FIREBALL,
	&"frost_nova": Spells.FROST_NOVA,
	&"ball_lightning": Spells.BALL_LIGHTNING,
	&"meteor": Spells.METEOR,
	&"blood_thorns": Spells.BLOOD_THORNS,
	&"sky_strike": Spells.SKY_STRIKE,
	&"ice_lances": Spells.ICE_LANCES,
	&"venom_orb": Spells.VENOM_ORB,
	&"static_field": Spells.STATIC_FIELD,
	&"blizzard": Spells.BLIZZARD,
	&"burning_ground": Spells.BURNING_GROUND,
	&"toxic_cloud": Spells.TOXIC_CLOUD,
	&"spitter_vine": Spells.SPITTER_VINE,
	&"hemorrhage": Spells.HEMORRHAGE,
	&"leech": Spells.LEECH,
	&"cinder_wheel": TrialSpells.CINDER_WHEEL,
	&"furnace_wall": TrialSpells.FURNACE_WALL,
	&"hail_volley": TrialSpells.HAIL_VOLLEY,
	&"glacier_gate": TrialSpells.GLACIER_GATE,
	&"arc_lash": TrialSpells.ARC_LASH,
	&"thunderstep": TrialSpells.THUNDERSTEP,
	&"acid_fan": TrialSpells.ACID_FAN,
	&"blight_bloom": TrialSpells.BLIGHT_BLOOM,
	&"crescent_blades": TrialSpells.CRESCENT_BLADES,
	&"red_thread": TrialSpells.RED_THREAD,
}

var melee := false
var _hp := 0
var _speed := 0.0
var _bolt := 0
var _blade := 0
var _guard := 1000
var _attacks := 0
var _kills := 0
var _mirror_ready := 0
var _regen := 0
var _last_spin := -1


func setup(w: World, repo: ContentRepository) -> void:
	_hp = w.player.hp
	_speed = w.player.move_speed
	_bolt = w.player.bolt_damage_permille
	_blade = repo.get_def(&"build", &"blade").damage_permille
	# These are per-world compiled tables. Make room for all eight critical ranks
	# even when the campaign's first-loop ceiling would hide the final pick.
	w.stat_tables[S.CRIT_CHANCE].cap = 1000
	w.stat_tables[S.CRIT_DAMAGE].cap = 5000
	w.spell_rules.slots = Ledger.SPELL_CAP


func apply(w: World, book: Ledger) -> void:
	var hp := _hp + book.extra_hp()
	w.actors.hp[0] += hp - w.actors.max_hp[0]
	w.actors.max_hp[0] = hp
	w.player.hp = hp
	w.player.move_speed = _speed * book.speed_multiplier()
	w.player.dash_cooldown_ticks = roundi(DASH_TICKS * book.dash_cooldown_multiplier())
	w.player.bolt_damage_permille = roundi(_bolt * book.weapon_multiplier())
	w.player.melee_damage_permille = roundi(_blade * book.weapon_multiplier())
	# Keep Scatter Blast on Q. Changing the primary also changes the actual
	# weapon ability so the animation, hit arc and finisher all use the blade.
	if not melee and &"thorn_guard" in book.relics:
		melee = true
		while not w.ability_owned.is_empty():
			Abilities.remove_slot(w, 0)
		w.player.weapons = PlayerTable.WEAPON_BLADE
		Abilities.grant_start(w)
		Abilities.start_floor(w)
	var haste := 500 if &"storm_quill" in book.relics else 0
	var glass := &"glass_star" in book.relics
	_guard = 800 if melee else 1000
	if glass:
		_guard = _guard * 1200 / 1000
	Stats.grow(w, S.ARMOUR)
	w.stat_values[S.ATTACK_SPEED] = 1000 + haste + book.stat(&"attack_speed") * 10
	w.stat_values[S.CRIT_CHANCE] = book.stat(&"crit_chance") * 10
	w.stat_values[S.CRIT_DAMAGE] = book.stat(&"crit_damage") * 10
	w.stat_values[S.ARMOUR] = 1000 - book.stat(&"armour") * 10
	w.stat_values[S.AREA] = 1000 + book.stat(&"area") * 10
	w.stat_values[S.DAMAGE] = 1350 if glass else 1000
	_regen = book.stat(&"regen")
	defend(w, book)
	Modifiers.invalidate(w)
	var spells := w.trial_spells
	spells.mastered.clear()
	spells.ranks.clear()
	spells.extra_shots = book.extra_shots.duplicate()
	# Rebuild from the ledger in acquisition order. A rank or mutation must
	# never create a second instance or move an attack to another square.
	w.spell_slots.clear()
	w.spell_levels.clear()
	w.spell_cast_tick.clear()
	w.spell_cd.clear()
	for key in book.spells:
		if w.spell_slots.size() == Ledger.SPELL_CAP:
			break
		var k: int = SPELL_IDS[key]
		if not Spells.held(w, k):
			Spells.take(w, k)
		if book.mastered(key):
			spells.mastered.append(k)
		if book.spell_rank(key) > 0:
			spells.ranks[k] = book.spell_rank(key)
	spells.cooldown_multiplier = book.spell_cooldown_multiplier()
	spells.damage_multiplier = book.spell_multiplier()
	spells.begin_wave(w, book.relics + book.mutations)


func defend(w: World, book: Ledger) -> void:
	var low := w.actors.hp[0] * 2 < w.actors.max_hp[0]
	w.player.damage_taken_permille = (
		_guard * 3 / 4 if low and &"iron_vow" in book.relics else _guard
	)


## Holding primary chains the four original swings. A queued Scatter Blast
## gets the next opening even when the player is still holding the button.
func actions(w: World, frame: InputFrame) -> InputFrame:
	if not melee:
		return frame
	var pressed := frame.pressed
	if frame.held & InputFrame.PRIMARY:
		pressed |= InputFrame.PRIMARY
	if pressed & InputFrame.SKILL or w.kit.skill_buffer > 0:
		pressed &= ~InputFrame.PRIMARY
		w.input_buffer[PlayerKit.PRIMARY_SLOT] = 0
		if pressed & InputFrame.SKILL and w.swing_t > 0:
			PlayerKit.cancel_recovery(w)
	return InputFrame.make(frame.move, frame.aim_angle, frame.aim_dist_cm, frame.held, pressed)


func advance(w: World, book: Ledger, cursor: int, elapsed: int) -> void:
	var relics := book.relics
	if _regen > 0 and elapsed % SimTick.TICKS_PER_SECOND == 0:
		_heal(w, _regen)
	var attack := w.swing_t == 1 if melee else w.shot_tick == w.tick - 1 and w.shot_cd > 0
	if &"spark_engine" in relics and attack:
		_attacks += 1
		if _attacks == 8:
			_attacks = 0
			for i in w.spell_cd.size():
				w.spell_cd[i] = maxi(0, w.spell_cd[i] - SimTick.TICKS_PER_SECOND)
	for e in w.events_since(cursor):
		if e.kind == SimEvent.Kind.SKILL_USED and &"void_boots" in relics:
			w.dash_cooldown_left = 0
		if e.owner_id != w.actors.ids[0] or e.target_id == w.actors.ids[0]:
			continue
		if e.kind == SimEvent.Kind.KILL and &"ruby_heart" in relics:
			_kills += 1
			if _kills == 4:
				_kills = 0
				_heal(w, 3)
		if e.kind != SimEvent.Kind.DAMAGE:
			continue
		if e.tags & SimEvent.TAG_CRIT and &"storm_dial" in relics:
			w.kit.skill_cd = maxi(0, w.kit.skill_cd - 15)
		if e.tags & SimEvent.TAG_SKILL:
			w.trial_spells.skill_hit(w, e)
		if e.tags & (SimEvent.TAG_SKILL | SimEvent.TAG_ABILITY | SimEvent.TAG_DOT):
			continue
		# Reward a committed finisher once, regardless of how many bodies the
		# spin catches. The slash wave is a separate projectile.
		if melee and e.tags & SimEvent.TAG_MELEE and e.root_id != _last_spin:
			if PlayerKit.is_finisher(w, w.combo_step) and e.root_id == w.swing_root:
				_last_spin = e.root_id
				_heal(w, 1)
		if e.tags & (SimEvent.TAG_PROJECTILE | SimEvent.TAG_MELEE):
			w.trial_spells.weapon_hit(w, e.target_id, e)


func respond(w: World, book: Ledger, dodged: bool, frenzy: bool) -> void:
	if dodged and w.tick >= _mirror_ready and &"dusk_mirror" in book.relics:
		_mirror_ready = w.tick + 3 * SimTick.TICKS_PER_SECOND
		w.trial_spells.queue_echo()
	if frenzy and &"choir_bell" in book.relics:
		_heal(w, 10)


func _heal(w: World, amount: int) -> void:
	if w.player_dead() or w.actors.hp[0] >= w.actors.max_hp[0]:
		return
	w.actors.hp[0] = mini(w.actors.max_hp[0], w.actors.hp[0] + amount)
	w.ab.regen_tick = w.tick
