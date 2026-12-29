class_name ElementStack
extends RefCounted
## v0.10.5 W3-P1 + W3-P2 (the progression audit, docs/roadmap/v0.10.5/W3_O4_PROGRESSION_G1.md P1, P2; owner approved
## 2026-11-04): what an element's own damage counts for.
## - P1, the falloff: each element's damage on an enemy that already carries k OTHER elements counts at
##   ElementPairTable.stack_falloff_permille[k] (data 1000 / 700 / 500 / 350 for k = 0 / 1 / 2 / 3+). An enemy carries
##   Fire while it burns, Venom while poisoned, Bleed while bleeding, Frost while it has frost stacks or is frozen, and
##   Lightning while shocked or charged (W3-P1b: the Storm card leaves no status of its own, so a hero Lightning hit
##   leaves its enemy charged for ElementPairTable.storm_mark_ticks, ActorStore.charged_t). The pair rules (X1-X10) are
##   untouched; a pair's own damage (bursts, Sepsis) is not an element's.
## - P2, the level shift: an element's damage at its card's level n counts at the card's el_level_permille[n - 1]
##   (ItemTable; empty = 1000 at every level), so part of Lv 1's power moves to Lv 2-3.
## An element's damage: its status ticks (burn, poison, bleed, Exsanguinate's burst), its hook hits (Fire's burning
## ground, Lightning's chain beam), Overcharge's strike and Shatter's shards (Damage.hit by effect id), the bonus
## part of Heat sync and Frostbite (ElementLevelsFsf.attacker_mult), and (W3-P1b) Thermal Break's hit, Fire's: its
## burn turned into one hit, read before the break consumes the burn and the frost (Engines.thermal_break). Only the
## hero's damage on an enemy, only with the pair table (World.pair_table: none, as before). State: the charge clocks
## (saved; hashed only while an enemy is charged). Integers, rounded to nearest.

const NONE := -1
const FIRE := ElementPairs.FIRE
const STORM := ElementPairs.STORM
const FROST := ElementPairs.FROST
const VENOM := ElementPairs.VENOM
const BLEED := ElementPairs.BLEED


## The element of a status tick's matchup element (Damage.tick_dot) or of a hit's effect id (Damage.hit), or NONE.
static func of_id(id: StringName) -> int:
	match id:
		&"ember", &"ember_core":
			return FIRE
		&"venom":
			return VENOM
		&"bleed", &"exsanguinate":
			return BLEED
		&"storm_core", &"storm_strike":
			return STORM
		&"frost_shard":
			return FROST
	return NONE


## Element `e` is on enemy `i` now.
static func carries(w: World, i: int, e: int) -> bool:
	var a := w.actors
	match e:
		FIRE:
			return a.burn_stacks[i] > 0
		VENOM:
			return a.poison_stacks[i] > 0
		BLEED:
			return a.bleed_stacks[i] > 0
		FROST:
			return a.frost_stacks[i] > 0 or a.frozen_t[i] > 0
		STORM:
			return a.shock_stacks[i] > 0 or a.charged_t[i] > 0
	return false


## How many elements other than `e` enemy `i` carries (each of the five as carries() reads it, written out: every
## element hit of the hero asks).
static func others(w: World, i: int, e: int) -> int:
	var a := w.actors
	var n := 0
	if e != FIRE and a.burn_stacks[i] > 0:
		n += 1
	if e != STORM and (a.shock_stacks[i] > 0 or a.charged_t[i] > 0):
		n += 1
	if e != FROST and (a.frost_stacks[i] > 0 or a.frozen_t[i] > 0):
		n += 1
	if e != VENOM and a.poison_stacks[i] > 0:
		n += 1
	if e != BLEED and a.bleed_stacks[i] > 0:
		n += 1
	return n


## P1: the falloff for element `e`'s damage on enemy `i`, per mille (1000 without the table).
static func falloff_permille(w: World, i: int, e: int) -> int:
	var t := w.pair_table
	if t == null or t.stack_falloff_permille.is_empty():
		return 1000
	var n := others(w, i, e)
	# C1 Prism on a run without an Element limit (the Blade's): prism_falloff_steps steps softer each
	var prisms := Constellations.count(w, Constellations.PRISM) if n > 0 else 0
	if prisms > 0 and AttackSlots.limit(w, AttackSlots.ELEMENT) < 0:
		n = maxi(0, n - t.prism_falloff_steps * prisms)
	var k := mini(n, t.stack_falloff_permille.size() - 1)
	return t.stack_falloff_permille[k]


## P2: the held element `e` card's share at its level, per mille (1000 without the card or its row).
static func level_permille(w: World, e: int) -> int:
	if w.pair_table == null:
		return 1000
	var idx := _card_of(w, e)
	if idx < 0:
		return 1000
	var over := CardLevels.overlevel_now(w, idx)  # Each overlevel past Lv 3 adds to the share
	var row := w.item_tables[idx].el_level_permille
	if row.is_empty():
		return over
	return row[clampi(CardLevels.base_level(w, idx), 1, row.size()) - 1] * over / 1000


## The first held item that is element `e`'s card, or -1. Every element hit asks, so the answer is kept until the
## items held change (ElementCards).
static func _card_of(w: World, e: int) -> int:
	var cacheable := e >= 0 and e < ElementPairs.CARDS.size()
	var slot := ElementCards.STACK_BASE + e
	var idx := ElementCards.cached(w, slot) if cacheable else ElementCards.UNKNOWN
	if idx != ElementCards.UNKNOWN:
		return idx
	idx = -1
	var id := ElementPairs.CARDS[e]
	for k in w.items_owned:
		if w.item_tables[k].id == id and CardLevels.is_card(w, k) and not WandLock.off(w, k):
			idx = k
			break
	if cacheable:
		ElementCards.keep(w, slot, idx)
	return idx


## Both, for element `e`'s damage on enemy `i` (1000 = unchanged).
static func mult(w: World, i: int, e: int) -> int:
	if e == NONE or i <= 0 or w.pair_table == null:
		return 1000
	return falloff_permille(w, i, e) * level_permille(w, e) / 1000


## `amount` × `permille`, rounded to nearest; a hit that had damage keeps at least 1.
static func scale(amount: int, permille: int) -> int:
	if permille == 1000 or amount <= 0:
		return amount
	return maxi(1, (amount * permille + 500) / 1000)


## Element `e`'s bonus multiplier `bonus_mult` (per mille, e.g. Heat sync's 1150) on enemy `i`, its bonus part fallen
## off; the level shift is not applied to a level's own bonus.
static func bonus(w: World, i: int, e: int, bonus_mult: int) -> int:
	if bonus_mult == 1000 or w.pair_table == null:
		return bonus_mult
	return 1000 + (bonus_mult - 1000) * falloff_permille(w, i, e) / 1000


## W3-P1b: a hero Lightning hit of element `e` landed on enemy `i` (Damage.hit): it is charged for storm_mark_ticks.
static func on_hit(w: World, i: int, e: int) -> void:
	if e != STORM or i <= 0 or w.pair_table == null or w.pair_table.storm_mark_ticks <= 0:
		return
	if w.powers != null:
		PowerMagic.coat(w, &"lightning")
	w.actors.charged_t[i] = w.pair_table.storm_mark_ticks


## W3-P1b, tick phase 8 (Engines.tick_statuses): the charges run down.
static func tick(w: World) -> void:
	if w.pair_table == null or w.pair_table.storm_mark_ticks <= 0:
		return
	var a := w.actors
	if a.charged_t.count(0) == a.size():
		return
	for i in range(1, a.size()):
		if a.charged_t[i] > 0:
			a.charged_t[i] -= 1


## W3-P1b (ModifierRuntime.hash_into): the charge clocks, only while an enemy is charged (so every world without one
## hashes as before).
static func hash_into(w: World, h: StateHasher) -> void:
	for v in w.actors.charged_t:
		if v > 0:
			w.actors.hash_stack(h)
			return
