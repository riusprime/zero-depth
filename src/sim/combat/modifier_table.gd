class_name ModifierTable
extends RefCounted
## One compiled ModifierDefinition (ContentCompiler.compile_modifier), in sim units. Loadout: compiled
## at setup, never written in play (Modifiers.compile reads it into fresh specs).

## ModifierDefinition.Stage, same numbers. the order of one card's own ops (across cards the slot order
## decides: WandCompile).
enum Stage { FORM, PATTERN, BEHAVIOUR, PAYLOAD, HOOK, SCALE }
## ModifierDefinition.OrderKind, same numbers.
enum OrderKind { FREE, SHAPE, COUNT, MOTION }
const STAGE_COUNT := 6
## Physical changes stay on the attack shaped by this card. Each entry is one real
## field in the compiled operation, independent of the card's damage share.
const EXTRA_FIELDS := {
	&"gun_laser": &"radius_m",
	&"gun_void": &"void_mm",
	&"gun_rune_explosion": &"rune_mm",
	&"gun_wave": &"wave_mm",
	&"gun_glaive": &"radius_m",
	&"gun_seekers": &"radius_m",
	&"gun_wisps": &"wisp_permille",
	&"gun_pierce": &"pierce",
	&"gun_ricochet": &"bounces",
	&"wide_arc": &"reach_bonus_permille",
	&"long_shadow": &"imprint_ticks",
	&"counter": &"counter_ticks",
	&"gun_echo": &"repeat_damage_permille",
	&"double_slash": &"repeat_damage_permille",
	&"blade_orbit": &"orbit_ticks",
}
const EXTRA_STEP := 50  # +5% coverage / duration per standard overlevel

var id := &""
var base_rank := 1
var extra_ranks := 0
var boost := 0
var family := &""
var rarity := 0
## Every tag a spec must carry to be rewritten (empty: all).
var target := PackedStringArray()
var stage: int = Stage.PAYLOAD
var ops: Array[ModifierOp] = []
var overlay := &""
## ModifierDefinition.OrderKind, same numbers (WandCompile: a SHAPE card takes in what is left of it).
var order_kind := 0
## The card's other reading. On a spec matching alt_target (and not
## target) that has no hook child matching target yet, the card's `alt` ops run instead (WandCompile.run): Split Wave
## splits a flying slash, and on a slash with no flying slash its hits throw small crescents. Empty: none.
var alt_target := PackedStringArray()


## The wand trigger's op (a trigger card's one op), or null for a modifier of rewrites.
func trigger_op() -> ModifierOp:
	for o in ops:
		if o.op == ModifierOp.Op.TRIGGER:
			return o
	return null


func is_trigger() -> bool:
	return trigger_op() != null


## WAND.md rule 6, a duplicate levels the card up: this card at `level` (1..5): itself when no op grows
## with the level (or at level 1), else a copy whose ops are at that level (ModifierOp.at_level). Compile-time only.
func at(level: int) -> ModifierTable:
	if level <= 1:
		return self
	var grows := false
	for o in ops:
		grows = grows or o.levels()
	if not grows:
		return self
	var t := _empty_copy()
	t.base_rank = level
	for o in ops:
		t.ops.append(o.at_level(level))
	return t


func _empty_copy() -> ModifierTable:
	var t := ModifierTable.new()
	t.id = id
	t.family = family
	t.rarity = rarity
	t.target = target.duplicate()
	t.stage = stage
	t.overlay = overlay
	t.order_kind = order_kind
	t.alt_target = alt_target.duplicate()
	t.base_rank = base_rank
	return t


## The card's main number is a share of the hit (a hook's child, Twin's or Halo's share:
## ModifierOp.is_share), which its overlevels grow here; a card without one grows the weapon's damage factor instead
## (CardLevels.weapon_overlevel_permille).
func has_share() -> bool:
	for o in ops:
		if o.is_share():
			return true
	return false


## Overlevels; CardLevels.overlevel_permille: this card with each share × `permille` / 1000
## (ModifierOp.overlevelled); itself at 1000 or below, or without a share. Compile-time only
## (Modifiers.build_modifiers_of).
func overlevelled(permille: int, extra_levels := 0) -> ModifierTable:
	var twin := id == &"gun_twin" and extra_levels > 0
	var shape: StringName = EXTRA_FIELDS.get(id, &"") if extra_levels > 0 else &""
	if not twin and shape == &"" and (permille <= 1000 or not has_share()):
		return self
	var t := _empty_copy()
	t.extra_ranks = extra_levels
	t.boost = maxi(0, permille - 1000)
	# Each Twin level adds a lane. Split the scaled volley across the new count once.
	# Twin Star doubles overlevel power without silently adding unadvertised lanes.
	var lanes := twin_lanes() if twin else 0
	for o in ops:
		var g := o.overlevelled(permille)
		if twin and o.field == &"twin":
			g = o.at_level(1)
			g.value = lanes + extra_levels - 1
		elif twin and o.field == &"share_permille":
			var denom := 1000 * (lanes + extra_levels)
			g.value = (roundi(o.value) * lanes * permille + denom / 2) / denom
		elif shape != &"" and o.field == shape:
			g = o.at_level(1)
			g.value = extra_value(shape, o.value, extra_levels, extra_gain(permille))
		t.ops.append(g if g != null else o)
	return t


## An overlevel's extra physical gain, per mille, includes Twin Star. Counts add
## one, keeping total projectile fan-out under the independent ShotCap guard.
static func extra_gain(permille: int) -> int:
	return maxi(0, permille - 1000) * EXTRA_STEP / 150


static func extra_value(field: StringName, value: float, extra_levels: int, gain: int) -> float:
	if field in [&"pierce", &"bounces"]:
		return value + extra_levels
	if field == &"reach_bonus_permille":
		return value + gain
	var scaled := value * float(1000 + gain) / 1000.0
	return float(roundi(scaled)) if AttackSpec.is_int_field(field) else scaled


func twin_lanes() -> int:
	for o in ops:
		if o.field == &"twin":
			return 1 + maxi(0, roundi(o.value))
	return 1
