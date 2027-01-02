class_name Stats
extends RefCounted
## Stat cards and crit. World.stat_values holds one integer per Stat (empty = no card yet:
## every stat at its base). Cards stack multiplicatively in per mille, rounded half up at each card:
## - MULT stats: value x (1000 + amount) / 1000, never over the cap (max HP, area, move speed, shard gain, pickup
##   range; base 1000 = x1); an additive table (StatTable.additive: damage, attack speed, Glass
##   Cannon) adds instead, value + amount within the cap;
##   health cards compound within each track and add their gains to the same core HP.
## - CUT stats: value x (1000 - amount) / 1000, never under the cap (cooldowns, armour = damage taken);
## - ADD stats: value + amount (crit chance and crit damage in per mille points on top of the player's base, capped
##   in total; regen in per mille of max HP per second).
## Every hit the player owns goes through outgoing() in Damage.hit: x damage, then (direct hits only, never a DoT
## tick) a crit roll on the `crit` stream: chance = base + cards (capped at 75 %), crit = x crit damage (base x1.5,
## capped at x4) and TAG_CRIT. A DoT tick takes the damage stat but never crits. Hits the player takes go through
## armour. The other stats are read where the sim computes them (cooldowns, reach, move speed, shards, regen ...).
## v0.5.0 CP, five rule cards that make a decision rather than a flat gain (StatTable.side and limit_permille):
## - GLASS_CANNON (MULT): x damage; each card also cuts the max HP stat by its side amount, never under the limit
##   (offers stop once either end is reached);
## - ONRUSH (ADD): + damage while the player moves (InputFrame move held);
## - OVERKILL (ADD): a direct hit that kills splashes this share of its excess damage onto the nearest other enemy
##   within the limit's metres (once; the splash never splashes, never re-rolls crit or the damage stats);
## - HOARDER (ADD): + damage per full 100 shards held (at most the limit's shards count); each card also raises
##   the shard gain stat by its side amount, so spending at a chest trades power for a card;
## - FAST_HANDS (CUT): the auto abilities' cooldowns and periods only (auto_cooldown, auto_period).
## LIFESPROUT (ADD), the heal-orb card: the first card sets the kill's heal-orb drop chance to
## its amount, each further card adds its side amount; the chance is read capped (heal_orb_chance). Without the card
## no orb drops (HealOrbs.on_kill). disabled, weight 0: kills earn orbs for every run
## (HealOrbs), this stat changes nothing now; the code stays so the card can come back.
## Damage stats fold into one multiplier (damage_permille). one additive bucket, (damage +
## onrush while moving + hoarder) x glass cannon; the curses stay explicit multipliers. Attack speed reads one curve
## with the attack's wand bonus (AttackRate).
## Theory audit P2: seven more rule cards, VENT_MEND.. SCAVENGER (RuleCards has each Trigger -> Condition
## -> Payoff); HEAT_SHIELD is a CUT, the rest ADD. The eight flat cards they replace keep their stats and tables at
## weight 0 (never offered; an old save's cards still count).
## From loop 2 the caps lift (cap_of). Crit chance is capped
## at 200 %; past 100 % the one `crit` roll also picks a double crit (roll < chance - 1000): the crit multiplier twice,
## at most x10, TAG_CRIT and TAG_DOUBLE_CRIT. The crit multiplier's cap is x6 at loop 2, x8 from loop 3. Attack speed
## has no cap: its raw bonus past the rate curve's top (AttackRate) adds no rate but +10 per mille damage per 20 (in
## the damage bucket, bucket_at).

enum Stat {
	MAX_HP,
	DAMAGE,
	CRIT_CHANCE,
	CRIT_DAMAGE,
	ATTACK_SPEED,
	AREA,
	COOLDOWNS,
	MOVE,
	REGEN,
	SHARDS,
	PICKUP,
	ARMOUR,
	GLASS_CANNON,
	ONRUSH,
	OVERKILL,
	HOARDER,
	FAST_HANDS,
	LIFESPROUT,
	# Theory audit P2: the rule cards that replace the flat stats (RuleCards has each rule)
	VENT_MEND,
	HEAT_SHIELD,
	ADRENALINE,
	CLOSE_QUARTERS,
	THIRD_STRIKE,
	REFLEX,
	SCAVENGER,
}
enum Rarity { COMMON, RARE, EPIC, LEGENDARY }  # LEGENDARY, the boss's tier

const COUNT := 25
## The stats before O9. A world's values grow to this many at its first card (grow), and past it only
## for an O9 card, so a world without one keeps its value array, and its hash, as before.
const LEGACY_COUNT := 18
const MULT := 0
const CUT := 1
const ADD := 2
const MODE: Array[int] = [
	MULT,
	MULT,
	ADD,
	ADD,
	MULT,
	MULT,
	CUT,
	MULT,
	ADD,
	MULT,
	MULT,
	CUT,
	MULT,
	ADD,
	ADD,
	ADD,
	CUT,
	ADD,
	ADD,
	CUT,
	ADD,
	ADD,
	ADD,
	ADD,
	ADD
]
const BASE: Array[int] = [
	1000,
	1000,
	0,
	0,
	1000,
	1000,
	1000,
	1000,
	0,
	1000,
	1000,
	1000,
	1000,
	0,
	0,
	0,
	1000,
	0,
	0,
	1000,
	0,
	0,
	0,
	0,
	0
]
## Hoarder counts shards in steps of this many.
const HOARD_STEP := 100
## The loops' caps (cap_of). From loop 2 crit chance is capped at 200 % (past
## 100 % a double crit's chance), and the crit multiplier at x6 (loop 2) and x8 (loop 3 on); a double crit's
## multiplier (the crit multiplier twice) is at most x10.
const CRIT_CHANCE_CAP_LOOPS := 2000
const CRIT_MULT_CAP_LOOP2 := 6000
const CRIT_MULT_CAP_LOOP3 := 8000
const DOUBLE_CRIT_MAX := 10000
## Every HASTE_STEP per mille of raw attack speed past the curve's top adds HASTE_DAMAGE per
## mille to the damage bucket (AttackRate.overflow_at).
const HASTE_STEP := 20
const HASTE_DAMAGE := 10
const EFFECT_OVERKILL := &"overkill"
## One HP of stat regen in the accumulator: per mille x ticks per second.
const REGEN_UNIT := 1000 * SimTick.TICKS_PER_SECOND


## Stat cards are part of this world's loadout (a run): offers include them and the gamble shrine pays in them.
static func enabled(w: World) -> bool:
	return not w.stat_tables.is_empty()


## The stat's raw value (BASE until a card raised it).
static func value(w: World, s: int) -> int:
	return w.stat_values[s] if s < w.stat_values.size() else BASE[s]


## The stat's table (null when the loadout has none for it).
static func table(w: World, s: int) -> StatTable:
	return w.stat_tables[s] if s < w.stat_tables.size() else null


## Adds one card of stat `s` at `rarity`: the value moves by the card's amount within the cap. Max HP rises at once
## and heals by as much. No-op without a table for the stat.
static func add_card(w: World, s: int, rarity: int) -> void:
	var t := table(w, s)
	if t != null:
		var r := clampi(rarity, 0, t.amounts.size() - 1)
		var amount := card_amount(w, s, r)  # Count previous rewards before recording this one.
		add_amount(w, s, amount, r if s == Stat.MAX_HP else -1)
		w.stat_cards.append(Offers.stat_code(s, r))  # The shop can sell it back
		if s != Stat.LIFESPROUT:
			_side(w, t, s, t.side[r] if r < t.side.size() else 0)


## What a card of stat `s` at `rarity` adds now: its amount, but for Lifesprout only the first card
## adds the amount and every further card its side amount. HP diminishes per track.
static func card_amount(w: World, s: int, rarity: int) -> int:
	var t := table(w, s)
	if t == null:
		return 0
	var r := clampi(rarity, 0, t.amounts.size() - 1)
	if s == Stat.MAX_HP:
		var legendary := r == Rarity.LEGENDARY
		return hp_reward(w, t.amounts[r], hp_picks(w.stat_cards, legendary) + 1, legendary)
	if s == Stat.LIFESPROUT and value(w, s) > 0:
		return t.side[r] if r < t.side.size() else 0
	return t.amounts[r]


## Ordinary cards share a counter. Boss Vitality has its own. Read the actual
## pickup ledger for both, including the unmodified rewards from older saves.
static func hp_picks(cards: PackedInt32Array, legendary := true) -> int:
	if legendary:
		return cards.count(Offers.stat_code(Stat.MAX_HP, Rarity.LEGENDARY))
	var n := 0
	for r in Rarity.LEGENDARY:
		n += cards.count(Offers.stat_code(Stat.MAX_HP, r))
	return n


## Each track keeps its first two full rewards. A rebuild also preserves all
## cards earned before the diminishing return was introduced.
static func hp_reward(w: World, base: int, pick: int, legendary := true) -> int:
	var legacy := w.legacy_hp_rewards if legendary else w.legacy_hp_ordinary
	if pick <= maxi(2, legacy):
		return base
	return maxi(1, (base * 2 + pick / 2) / pick)


## x = new ordinary card factor, y = new legendary card factor. Each track grows
## on its own. Both contribute to the same core HP, so alternating the two does
## not multiply one track's gains by the other. Legacy cards stay in the base.
static func _hp_tracks(w: World, pending := -1) -> Vector2i:
	var t := table(w, Stat.MAX_HP)
	var factors := Vector2i(1000, 1000)
	if t == null:
		return factors
	var counts := Vector2i.ZERO
	var previous := Vector2i(w.legacy_hp_ordinary, w.legacy_hp_rewards)
	for i in w.stat_cards.size() + int(pending >= 0):
		var r := pending
		if i < w.stat_cards.size():
			var code := w.stat_cards[i]
			if Offers.stat_of(code) != Stat.MAX_HP:
				continue
			r = clampi(Offers.rarity_of(code), 0, t.amounts.size() - 1)
		var track := int(r == Rarity.LEGENDARY)
		counts[track] += 1
		if counts[track] > previous[track]:
			var rate := hp_reward(w, t.amounts[r], counts[track], track == 1)
			factors[track] += (factors[track] * rate + 500) / 1000
	return factors


## Preserve the exact old stat when replaying a migrated card. Shrine bonuses
## and Glass Cannon remain multiplicative outside the two reward tracks.
static func hp_step(w: World, v: int, amount: int, rarity: int) -> int:
	var legendary := rarity == Rarity.LEGENDARY
	var legacy := w.legacy_hp_rewards if legendary else w.legacy_hp_ordinary
	if hp_picks(w.stat_cards, legendary) < legacy:
		return (v * (1000 + amount) + 500) / 1000
	var tracks := _hp_tracks(w)
	var before := tracks.x + tracks.y - 1000
	var add := (tracks[int(legendary)] * amount + 500) / 1000
	return v + (v * add + before / 2) / before


## A rule card's second number: Glass Cannon cuts the max HP stat (never under its limit), Hoarder raises
## shard gain. Both move the other stat's value directly, so they work without that stat's own card table.
static func _side(w: World, t: StatTable, s: int, a: int) -> void:
	if a <= 0:
		return
	match s:
		Stat.GLASS_CANNON:
			var before := max_hp(w)
			var v := (w.stat_values[Stat.MAX_HP] * (1000 - a) + 500) / 1000
			w.stat_values[Stat.MAX_HP] = maxi(v, t.limit_permille)
			var gain := max_hp(w) - before
			# The max-HP push, twin of add_amount's: this one floors max HP at 1 and keeps HP at least 1; that one
			# doesn't floor. They have drifted, so they stay apart: merging would change one call site (audit G-17).
			w.actors.max_hp[0] = maxi(1, w.actors.max_hp[0] + gain)
			w.actors.hp[0] = clampi(w.actors.hp[0], 1, w.actors.max_hp[0])
		Stat.HOARDER:
			w.stat_values[Stat.SHARDS] = (w.stat_values[Stat.SHARDS] * (1000 + a) + 500) / 1000


## Moves stat `s` by `a` per mille (a card's amount, or a gamble win's) within its cap.
static func add_amount(w: World, s: int, a: int, pending_rarity := -1) -> void:
	var t := table(w, s)
	if t == null:
		return
	grow(w, s)
	var before_hp := max_hp(w) if s == Stat.MAX_HP else 0
	if s == Stat.MAX_HP and pending_rarity >= 0:
		w.stat_values[s] = hp_step(w, w.stat_values[s], a, pending_rarity)
	else:
		w.stat_values[s] = stepped(t, s, w.stat_values[s], a, cap_of(w, s, t))
	if s == Stat.MAX_HP:
		var gain := max_hp_at(w, w.stat_values[s], pending_rarity) - before_hp
		# Twin of _side's Glass Cannon push, without its floor of 1 (see there; audit G-17).
		w.actors.max_hp[0] += gain
		w.actors.hp[0] = mini(w.actors.max_hp[0], w.actors.hp[0] + maxi(0, gain))


## Makes room for stat `s` in the world's values: at least LEGACY_COUNT, more only for an O9 stat (the new
## ones at their BASE).
static func grow(w: World, s: int) -> void:
	var n := maxi(LEGACY_COUNT, s + 1)
	if w.stat_values.size() >= n:
		return
	var old := w.stat_values
	w.stat_values = PackedInt32Array(BASE.slice(0, n))
	for k in old.size():
		w.stat_values[k] = old[k]


## Stat `s`'s raw value `v` moved by `a` per mille within table `t`'s cap (add_amount's step, and the
## pick card's forecast: CardForecast). Pure. `cap` is the loop's (cap_of; -1: the table's).
static func stepped(t: StatTable, s: int, v: int, a: int, cap := -1) -> int:
	var c := t.cap if cap < 0 else cap
	match MODE[s]:
		MULT:
			v = v + a if t.additive else (v * (1000 + a) + 500) / 1000
			return mini(v, c) if c > 0 else v
		CUT:
			v = (v * (1000 - a) + 500) / 1000
			return maxi(v, c) if c > 0 else v
	# Crit has a separate effective cap that includes base and external bonuses.
	if c > 0 and s != Stat.CRIT_CHANCE and s != Stat.CRIT_DAMAGE:
		return mini(v + a, c)
	return v + a


## Stat `s`'s cap in world `w` (table `t`'s, per mille; 0 = none). Loop 1:
## the table's. From loop 2: crit chance at least CRIT_CHANCE_CAP_LOOPS, the crit multiplier at least
## CRIT_MULT_CAP_LOOP2 (CRIT_MULT_CAP_LOOP3 from loop 3), attack speed none. A table without a cap stays without.
static func cap_of(w: World, s: int, t: StatTable) -> int:
	if w.challenge_id == &"overdrive" and s in [Stat.ATTACK_SPEED, Stat.DAMAGE]:
		return 0
	if t == null or t.cap <= 0 or w.loop < 2:
		return t.cap if t != null else 0
	match s:
		Stat.CRIT_CHANCE:
			return maxi(t.cap, CRIT_CHANCE_CAP_LOOPS)
		Stat.CRIT_DAMAGE:
			return maxi(t.cap, CRIT_MULT_CAP_LOOP2 if w.loop == 2 else CRIT_MULT_CAP_LOOP3)
		Stat.ATTACK_SPEED:
			return 0
	return t.cap


## True when another card of `s` would change nothing (offers skip it).
static func at_cap(w: World, s: int) -> bool:
	if w.challenge_id == &"last_breath" and s in [Stat.MAX_HP, Stat.REGEN, Stat.VENT_MEND]:
		return true
	var t := table(w, s)
	if t == null:
		return true
	if s == Stat.GLASS_CANNON and value(w, Stat.MAX_HP) <= t.limit_permille:
		return true  # No more HP to trade
	if (s == Stat.VENT_MEND or s == Stat.HEAT_SHIELD) and w.heat == null:
		return true  # A world without heat has no Vent and is never Hot
	var cap := cap_of(w, s, t)  # The loop's
	if cap <= 0:
		return false
	if s == Stat.CRIT_CHANCE:
		return crit_chance(w) >= cap
	if s == Stat.CRIT_DAMAGE and maxed_doubles(w):
		return true
	match MODE[s]:
		MULT:
			return value(w, s) >= cap
		CUT:
			return value(w, s) <= cap
	return total(w, s) >= cap


## An ADD stat's total with the player's base (crit chance and crit damage in per mille).
static func total(w: World, s: int) -> int:
	return total_at(w, s, value(w, s))


## total() for a raw value `v` of stat `s` (CardForecast's after-card number).
static func total_at(w: World, s: int, v: int) -> int:
	match s:
		Stat.CRIT_CHANCE:
			return w.player.crit_chance_permille + v
		Stat.CRIT_DAMAGE:
			return w.player.crit_mult_permille + v
	return v


## The player's max HP: the table's, x the max HP stat, plus the gamble shrine's old-style wins when
## the shrine doesn't pay in stats.
static func max_hp(w: World) -> int:
	return max_hp_at(w, value(w, Stat.MAX_HP))


## Free floor HP beyond Loop 1 grows unmodified by new health cards. Derive
## the pre-card multiplier from the recorded modifiers to retain the effect
## of old rewards and all other sources on every floor.
static func max_hp_at(w: World, v: int, pending_rarity := -1) -> int:
	if w.challenge_id == &"last_breath":
		return 1
	var late_hp := (
		maxi(0, w.floor_hp_bonus - w.floor_hp_core_cap) if w.floor_hp_core_cap >= 0 else 0
	)
	var scaled := (w.player.hp + w.floor_hp_bonus) * v
	if late_hp > 0:
		var tracks := _hp_tracks(w, pending_rarity)
		var factor := tracks.x + tracks.y - 1000
		scaled -= late_hp * (v - (v * 1000 + factor / 2) / factor)
	var base := (scaled + 500) / 1000
	var cut := Curses.max_hp_permille(w)  # Glass Heart
	if cut != 1000:
		base = maxi(1, (base * cut + 500) / 1000)
	var total_hp := base + Gamble.hook_bonus(w, GambleTable.Stat.MAX_HP)
	if Constellations.has(w, Constellations.GLASS_SKY):  # C3 Glass Sky halves it
		total_hp = maxi(1, Constellations.scale(total_hp, Constellations.GLASS_SKY_HP_PERMILLE))
	return total_hp


# --- Damage ----------------------------------------------------------------------------------------------------
## Crit chance now, per mille (base + cards, at most the cap; the loop's, cap_of).
static func crit_chance(w: World) -> int:
	return crit_chance_at(w, value(w, Stat.CRIT_CHANCE))


static func crit_chance_at(w: World, stat_v: int) -> int:
	var cap := cap_of(w, Stat.CRIT_CHANCE, table(w, Stat.CRIT_CHANCE))
	var c := total_at(w, Stat.CRIT_CHANCE, stat_v) + Curses.crit_chance(w)  # Glass Heart
	return mini(c, cap) if cap > 0 else c


## A crit's multiplier now, per mille (base 1500 + cards, at most the cap; the loop's, cap_of).
static func crit_mult(w: World) -> int:
	return crit_mult_at(w, value(w, Stat.CRIT_DAMAGE))


static func crit_mult_at(w: World, stat_v: int) -> int:
	var cap := cap_of(w, Stat.CRIT_DAMAGE, table(w, Stat.CRIT_DAMAGE))
	var c := total_at(w, Stat.CRIT_DAMAGE, stat_v)
	var capped := mini(c, cap) if cap > 0 else c
	return capped + Starbound.crit_bonus(w)  # Rising Edge, past the cap


## Only permanent effects retire further crit-damage offers. Rising Edge can expire.
static func maxed_doubles(w: World) -> bool:
	if double_crit_chance(w) < 1000:
		return false
	var permanent := crit_mult(w) - Starbound.crit_bonus(w)
	return doubled(permanent) == DOUBLE_CRIT_MAX


## A double crit's multiplier now, per mille: the crit multiplier twice, at most
## DOUBLE_CRIT_MAX (x10).
static func double_crit_mult(w: World) -> int:
	return doubled(crit_mult(w))


static func doubled(m: int) -> int:
	return mini(m * m / 1000, DOUBLE_CRIT_MAX)


## The chance now that a hit is a double crit, per mille (crit chance past 100 %; 0 in loop 1).
static func double_crit_chance(w: World) -> int:
	return double_chance_at(w, crit_chance(w))


static func double_chance_at(w: World, chance: int) -> int:
	return clampi(chance - 1000, 0, 1000) if w.loop >= 2 else 0


## A hit the player owns, before the target's multipliers (Damage.hit): x damage, then the crit roll. Returns
## [amount, extra tags]. The roll draws the `crit` stream only when the chance is above 0. v0.10.5 W3-P10a (owner
## W7, G1 A1): the same one roll picks none / crit / double: a chance over 1000 always crits, and a roll under
## chance - 1000 is a double crit (double_crit_mult, TAG_CRIT | TAG_DOUBLE_CRIT).
static func outgoing(w: World, amount: int, tags: int, wand := {}) -> Array[int]:
	var m := damage_permille(w)
	var ab := Curses.ability_damage_permille(w, tags)  # Blood Price
	if ab != 1000:
		m = (m * ab + 500) / 1000
	var milli := amount * m  # Thousandths of a point, carried (w.dmg_carry)
	if not wand.is_empty():
		var rate := 0 if tags & SimEvent.TAG_DOT else crit_chance(w)
		return WandAllowance.rolls(w, wand, milli / 1000, rate)
	if tags & SimEvent.TAG_DOT:
		return [carry_hit(w, milli), 0]
	var chance := crit_chance(w)
	if chance <= 0:
		return [carry_hit(w, milli), 0]
	var roll := w.rng_crit.range_int(0, 999)
	if roll >= chance:
		return [carry_hit(w, milli), 0]
	if w.loop >= 2 and roll < chance - 1000:  # A double crit, from loop 2 only
		return [
			carry_hit(w, milli * double_crit_mult(w) / 1000),
			SimEvent.TAG_CRIT | SimEvent.TAG_DOUBLE_CRIT
		]
	return [carry_hit(w, milli * crit_mult(w) / 1000), SimEvent.TAG_CRIT]


## A player hit of `milli` thousandths of a point, in whole points, the
## fraction carried to the next hit (w.dmg_carry), so a 7.3 hit lands 7, 7, 8, 7, 7, 8 … and averages 7.3 exactly.
## A hit at x 1.00 (a whole number of points) lands as it is and leaves the carry alone.
static func carry_hit(w: World, milli: int) -> int:
	if milli <= 0:
		return milli / 1000
	var t := milli + w.dmg_carry
	w.dmg_carry = t % 1000
	return t / 1000


## A DoT tick the player owns: x damage only (DoT never crits). its fraction is carried to the next
## tick (w.dot_carry), as a hit's is.
static func dot(w: World, amount: int) -> int:
	var m := damage_permille(w)
	if m == 1000 or amount <= 0:
		return amount
	var t := amount * m + w.dot_carry
	w.dot_carry = t % 1000
	return t / 1000


## The player's damage multiplier now, per mille: the bucket (damage_bucket: the damage stat
## + Onrush while moving + Hoarder per 100 shards held) x glass cannon.
static func damage_permille(w: World) -> int:
	var m := damage_at(w, damage_bucket(w, w.move_intent != Vector2i.ZERO))
	if w.challenge_id == &"overdrive":
		return mini(1000, m)  # Keep penalties. AttackRate consumes the positive part.
	if w.challenge_id == &"double_edge":
		return 2 * m  # Once at the source, before any already-scaled splash or echo.
	return m


## The additive damage bucket, per mille: the damage stat (its cards and the gamble's wins add) + Hoarder's
## bonus now + Onrush when `moving`.
static func damage_bucket(w: World, moving: bool) -> int:
	return bucket_at(w, value(w, Stat.DAMAGE), moving)


## damage_bucket() with the damage stat at raw value `v` (CardForecast's after-card number).
## plus the haste overflow's damage with the attack-speed stat at `speed_v` (-1: its value now; haste_damage_at).
static func bucket_at(w: World, v: int, moving: bool, speed_v := -1) -> int:
	var sv := value(w, Stat.ATTACK_SPEED) if speed_v < 0 else speed_v
	var b := v + hoard_bonus(w) + haste_damage_at(w, sv)
	if w.trinity_robe and w.actors.hp[0] * 3 <= w.actors.max_hp[0]:
		b += 330
	return b + value(w, Stat.ONRUSH) if moving else b


## The damage the attack-speed stat at raw value `speed_v` adds past the rate
## curve's top, per mille: HASTE_DAMAGE per full HASTE_STEP of AttackRate.overflow_at (0 in loop 1).
static func haste_damage_at(w: World, speed_v: int) -> int:
	return AttackRate.overflow_at(w, speed_v) / HASTE_STEP * HASTE_DAMAGE


## Bucket `b` x glass cannon, per mille. x C3 Glass Sky's damage when held.
static func damage_at(w: World, b: int) -> int:
	var g := value(w, Stat.GLASS_CANNON)
	var m := b if g == 1000 else (b * g + 500) / 1000
	if Constellations.has(w, Constellations.GLASS_SKY):
		m = m * Constellations.GLASS_SKY_DAMAGE_PERMILLE / 1000
	return m


## Hoarder's bonus now, per mille: per full 100 shards held, at most the limit's shards counted.
static func hoard_bonus(w: World) -> int:
	var rate := value(w, Stat.HOARDER)
	var t := table(w, Stat.HOARDER)
	if rate <= 0 or t == null:
		return 0
	return mini(w.shards, t.limit_permille / 1000) / HOARD_STEP * rate


## Overkill (Damage.hit): a direct player hit killed enemy `target` with `excess` damage left over; the share
## splashes onto the nearest other live enemy within the limit's reach. No-op without the card.
static func overkill(w: World, target: int, excess: int, root: int) -> void:
	var share := value(w, Stat.OVERKILL)
	var t := table(w, Stat.OVERKILL)
	if share <= 0 or excess <= 0 or t == null:
		return
	var amount := (excess * share + 500) / 1000
	if amount <= 0:
		return  # before the scan (audit G-16)
	var a := w.actors
	var at := a.pos(target)
	var near := Engines.nearest_enemies(w, target, at, t.limit_permille / 1000.0, 1)
	if near.is_empty():
		return
	var best := near[0]
	var pid := a.ids[0]
	Damage.hit(w, best, amount, pid, pid, root, SimEvent.TAG_AREA, at, a.pos(best), EFFECT_OVERKILL)


## Armour's multiplier on a hit the player takes, per mille.
static func armour_permille(w: World) -> int:
	return value(w, Stat.ARMOUR)


## A kill's heal-orb drop chance from Lifesprout, per mille (0 without the card; at most its cap).
static func heal_orb_chance(w: World) -> int:
	var t := table(w, Stat.LIFESPROUT)
	var c := value(w, Stat.LIFESPROUT)
	return mini(c, t.cap) if t != null and t.cap > 0 else c


# --- Times, areas, speeds --------------------------------------------------------------------------------------
## A cooldown of `ticks` under the cooldowns stat (never under 1 tick when it was above 0).
static func cooldown(w: World, ticks: int) -> int:
	return _scaled_ticks(w, Stat.COOLDOWNS, ticks)


## `ticks` x stat `s` per mille, rounded half up, never under 1 tick when it was above 0 (Cooldowns and Fast Hands'
## one rule; audit G-17).
static func _scaled_ticks(w: World, s: int, ticks: int) -> int:
	var m := value(w, s)
	if m == 1000 or ticks <= 0:
		return ticks
	return maxi(1, (ticks * m + 500) / 1000)


## An auto ability's cooldown: the cooldowns stat, then Fast Hands (never under 1 tick).
static func auto_cooldown(w: World, ticks: int) -> int:
	return _fast(w, cooldown(w, ticks))


## An auto ability's firing period: attack speed (the curve, the stat alone), then Fast Hands (never
## under 1 tick).
static func auto_period(w: World, ticks: int) -> int:
	return _fast(w, period(w, ticks))


static func _fast(w: World, ticks: int) -> int:
	return _scaled_ticks(w, Stat.FAST_HANDS, ticks)


## A firing period of `ticks` under attack speed without a wand bonus (AttackRate: the stat through the curve, then
## Heavy Hands; never under 1 tick). the Gun's period and the Blade's swing read AttackRate with their
## wand bonus (ItemEffects.shot_period_ticks, BladeForms.step); the old recovery-only swing_end folded into the
## Blade's one rate.
static func period(w: World, ticks: int) -> int:
	var m := AttackRate.auto_rate(w)
	if m == 1000:
		return ticks
	return maxi(1, AttackRate.scaled(ticks, m))


static func area(w: World, metres: float) -> float:
	return _scaled_m(w, Stat.AREA, metres)


## `metres` x stat `s` per mille (Area and Pickup range's one rule; audit G-17).
static func _scaled_m(w: World, s: int, metres: float) -> float:
	var m := value(w, s)
	return metres if m == 1000 else metres * m / 1000.0


## In The Fallen's mimic window the move speed is at most the base (FinalPace.move_cap).
## Adrenaline's burst on top (RuleCards.rush_permille), still under the mimic cap.
static func move_permille(w: World) -> int:
	var v := value(w, Stat.MOVE)
	var rush := RuleCards.rush_permille(w)
	if rush > 0:
		v = (v * (1000 + rush) + 500) / 1000
	return FinalPace.move_cap(w, v)


static func shards(w: World, amount: int) -> int:
	var m := value(w, Stat.SHARDS)
	var c := Curses.shard_permille(w)  # Tunnel Vision
	if c != 1000:
		m = (m * c + 500) / 1000
	return amount if m == 1000 else (amount * m + 500) / 1000


## An interact or pickup reach under pickup range.
static func reach(w: World, metres: float) -> float:
	return _scaled_m(w, Stat.PICKUP, metres)


## Tick phase 6 (Abilities.advance): regen heals regen per mille of max HP a second, in and out of combat.
static func advance_regen(w: World) -> void:
	var rate := value(w, Stat.REGEN)
	var a := w.actors
	if rate <= 0 or w.player_dead() or a.hp[0] >= a.max_hp[0]:
		w.ab.regen_acc = 0
		return
	w.ab.regen_acc += a.max_hp[0] * rate
	while w.ab.regen_acc >= REGEN_UNIT and a.hp[0] < a.max_hp[0]:
		a.hp[0] += 1
		w.ab.regen_acc -= REGEN_UNIT
		w.ab.regen_tick = w.tick


## The gamble shrine pays its overlapping stats into the same stat values, by its own amounts: the stat
## a shrine stat maps to, or -1 (heat, or a world without stat cards).
static func from_gamble(w: World, gamble_stat: int) -> int:
	if not enabled(w):
		return -1
	match gamble_stat:
		GambleTable.Stat.MAX_HP:
			return Stat.MAX_HP
		GambleTable.Stat.MELEE, GambleTable.Stat.SHOT:
			return Stat.DAMAGE
		GambleTable.Stat.MOVE:
			return Stat.MOVE
		GambleTable.Stat.DASH_CD:
			return Stat.COOLDOWNS
		GambleTable.Stat.REGEN:
			return Stat.REGEN
		GambleTable.Stat.SHARDS:
			return Stat.SHARDS
	return -1
