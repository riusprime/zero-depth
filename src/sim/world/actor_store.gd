class_name ActorStore
extends RefCounted
## Actors as parallel arrays in ascending id order (SIM_CONTRACTS §4). Index 0 is always the player.
## Kinds are appended, never renumbered, because they are hashed.

## HATCHLING and the bosses: the Brood Mother's small Charger, then one kind per boss (BossAi). The
## Arc Caster and the Bomb Drone come after them, then the horde kinds (v0.4.0 EN; SPLITLING is what a
## Splitter splits into).
## Arc Caster and the Bomb Drone come after them; then the second boss of each pool and the Hive Lens's
## drones; then the final boss's bodies, the Colossus, the Prism and the Nemesis.
enum Kind {
	PLAYER,
	DUMMY,
	CHARGER,
	WARDEN,
	NEEDLE,
	HATCHLING,
	GATEKEEPER,
	BROOD_MOTHER,
	SIEGE_ENGINE,
	ARC_CASTER,
	BOMB_DRONE,
	SWARMER,
	SPLITTER,
	SPLITLING,
	SHIELD_BEARER,
	MENDER,
	MINE_LAYER,
	SNIPER,
	WARLORD,
	HIVE_LENS,
	FOUNDRY,
	LENS_DRONE,
	COLOSSUS,  # The final boss's three bodies (FinalBoss), one kind each
	PRISM,
	NEMESIS,
	TIDECALLER,  # Floor 4's first new boss (BOSSES_4_5.md N1)
	BREAKER,  # The three elite archetypes (EliteAi; ELITES.md E1-E3)
	RIFT_HUNTER,
	CONDUIT,
	TWIN_WARDEN,  # BOSSES_4_5.md N2: the Twin Wardens' amber body, the boss (its bar, its defeat)
	TWIN_WARDEN_VIOLET,  # The violet body, its twin (BossTwin: one shared HP, linked by the chain)
	CLOCKWORK_JUDGE,  # BOSSES_4_5.md N3: floor 5's first new boss (BossJudge: your echo)
	LANTERN_SHADE,  # BOSSES_4_5.md N4: floor 5's second new boss (BossShade: lights out)
	# PLAN H1, M4; owner Q14: "one horde critter per biome, same rules, its own body": one kind per body,
	# one rule set (EnemyAi.is_critter: contact damage, chase); the Cave Bat flies (EnemyTable.flies).
	DUST_MITE,
	CAVE_BAT,
	EMBER_FLEA,
	ICE_CRAB,
	STAR_MOTE,
	# ENEMIES.md V1-V5; owner Q23: the biome variants, each running its base's behaviour
	# (EnemyAi.behaviour_of) with its own twist (Variants); each spawns only on its own biome's floors.
	RUBBLE_WARDEN,
	DIM_NEEDLE,
	EMBER_CHARGER,
	FROST_CHARGER,
	SPLIT_SNIPER,
	# ENEMIES.md R1-R4; owner Q22: the Ruins' and the Night Rocks' signature enemies (RuinsRocks). The
	# Wire Weaver's posts are actors of their own (10 HP, its cable strung between two of them).
	WIRE_WEAVER,
	WIRE_POST,
	SCRAP_HOUND,
	ROCK_LURKER,
	STONE_THROWER,
	# ENEMIES.md R5-R8: the Red Canyon's and the Frozen Shore's signature enemies (CanyonShore).
	KILN_BEETLE,
	CINDER_PRIEST,
	FROST_SPITTER,
	GLACIER_TURTLE,
	# ENEMIES.md R9, R10: the Starfall signatures (StarfallKinds): the Star Warper marks a star beside
	# the hero and blinks onto it; the Gravity Node, stationary and floating, bends every projectile near it.
	STAR_WARPER,
	GRAVITY_NODE,
	# Wispwood, Silent Belfry and Hanging Market. Existing actor numbers are part of saved runs.
	ACORN_BEETLE,
	BRASS_TICK,
	CLAY_SCARAB,
	BRIAR_CHARGER,
	ECHO_WARDEN,
	SLING_NEEDLE,
	ROOTBINDER,
	THORNBACK,
	BELL_KEEPER,
	CHAIN_WRAITH,
	CARPET_RIDER,
	GLASSBLOWER,
	GRAFTHEART,
	TOLLMASTER,
	SILK_LEVIATHAN,
	VOID_STALKER,
	VOID_SENTRY,
	VOID_KNIGHT,
	VOID_MOTE,
	FAULT_REGENT,
	VOID_RAY,
	VOID_BLOOM,
	VOID_WEAVER,
	HEART_OF_THE_ABYSS,
	IRON_DUELIST,
	RAMPART,
	STANDARD_BEARER,
	HARPOONER,
	FORGOTTEN_SELF,
	FORGOTTEN_ECHO,
}

const TEAM_PLAYER := 0
const TEAM_ENEMY := 1
const INT_FIELDS: Array[StringName] = [
	&"ids",
	&"kinds",
	&"teams",
	&"hp",
	&"max_hp",
	&"invuln",
	&"dead",
	&"state",
	&"state_t",
	&"facing",
	&"lock_a",
	&"cd",
	&"fire_cd",
	&"burn_stacks",
	&"burn_t",
	&"burn_cd",
	&"burn_root",
	&"slow_t",
]
## Engine statuses, kept apart from INT_FIELDS so worlds without items hash as before: World hashes
## them (hash_statuses) only when its loadout has items.
const STATUS_FIELDS: Array[StringName] = [
	&"shock_stacks",
	&"shock_t",
	&"bleed_stacks",
	&"bleed_t",
	&"bleed_cd",
	&"frost_stacks",
	&"frost_t",
	&"frozen_t",
	&"freeze_immune",
]
## Enemy AI (v0.3.5 AI; EnemyAi), kept apart from INT_FIELDS so worlds without enemy tables (the kernel golden)
## hash as before: World hashes them (hash_ai) only when its loadout has enemies.
const AI_FIELDS: Array[StringName] = [&"windup", &"pick", &"plan_block", &"power"]
## Venom Core's poison (Venom), kept apart so worlds without it hash as before (hash_venom, only while
## the poison engine runs).
const VENOM_FIELDS: Array[StringName] = [&"poison_stacks", &"poison_t", &"poison_cd"]
## ElementLevels: the next Contagion jump, and the place of the last bleed tick (millimetres), hashed only
## while an element card runs at Lv 2 or more (hash_element).
const ELEMENT_FIELDS: Array[StringName] = [&"poison_jump_cd", &"bleed_x", &"bleed_y"]
## The staggered plan (v0.4.0 SC; EnemyAi.plan): the walk, refreshed every EnemyAi.PLAN_PERIOD ticks.
const AI_FLOAT_FIELDS: Array[StringName] = [&"plan_x", &"plan_y"]
const FLOAT_FIELDS: Array[StringName] = [
	&"pos_x", &"pos_y", &"radius", &"lock_x", &"lock_y", &"lock_len", &"jitter_x", &"jitter_y"
]
## Every int and every float column, in that order: add and remove_sorted walk them (concatenated once, not per call).
## ElementPairs: ticks until a Toxic Fumes cloud can poison this enemy again; hashed while a pair is on.
const PAIR_FIELDS: Array[StringName] = [&"gas_cd"]
## ElementStack: ticks this enemy stays charged by a hero Lightning hit (counts as carrying Lightning);
## hashed only while an enemy is charged (hash_stack).
const STACK_FIELDS: Array[StringName] = [&"charged_t"]
const ALL_INT_FIELDS := (
	INT_FIELDS
	+ STATUS_FIELDS
	+ AI_FIELDS
	+ VENOM_FIELDS
	+ ELEMENT_FIELDS
	+ PAIR_FIELDS
	+ STACK_FIELDS
)
const ALL_FLOAT_FIELDS := FLOAT_FIELDS + AI_FLOAT_FIELDS

var ids := PackedInt32Array()
var kinds := PackedInt32Array()
var teams := PackedInt32Array()
var pos_x := PackedFloat32Array()
var pos_y := PackedFloat32Array()
var radius := PackedFloat32Array()
var hp := PackedInt32Array()
var max_hp := PackedInt32Array()
## Ticks of invulnerability left (after a hit, a spawn-in, a blink).
var invuln := PackedInt32Array()
## 1 once a KILL was emitted; dead actors leave the store in tick phase 9 (the player stays, dead).
var dead := PackedInt32Array()
## Behaviour state machine (EnemyAi): the state, ticks spent in it, facing, a locked point and angle, a cooldown.
var state := PackedInt32Array()
var state_t := PackedInt32Array()
var facing := PackedInt32Array()
var lock_x := PackedFloat32Array()
var lock_y := PackedFloat32Array()
var lock_a := PackedInt32Array()
## A locked length (a charge's lane, a burst's line), cut short by walls.
var lock_len := PackedFloat32Array()
var cd := PackedInt32Array()
## Dummy AI: ticks until the next shot, and the target offset picked by the heavy pass.
var fire_cd := PackedInt32Array()
var jitter_x := PackedFloat32Array()
var jitter_y := PackedFloat32Array()
## Ember Edge burn (v0.2.0 items): stacks, ticks until it runs out, ticks to the next DoT tick, and the root that
## last added a stack (one stack per root chain).
var burn_stacks := PackedInt32Array()
var burn_t := PackedInt32Array()
var burn_cd := PackedInt32Array()
var burn_root := PackedInt32Array()
## Frost Core slow: ticks left (0 = not slowed). EnemyAi.move scales its speed while it runs.
var slow_t := PackedInt32Array()
## Engines (v0.3.0 G; Engines): shock stacks and ticks until they fade; bleed stacks, ticks until they fade and to
## the next DoT tick; frost stacks and ticks until they fade, ticks left frozen; 1 = never frozen (bosses: frost
## only slows them; set it when the actor is added).
var shock_stacks := PackedInt32Array()
var shock_t := PackedInt32Array()
var bleed_stacks := PackedInt32Array()
var bleed_t := PackedInt32Array()
var bleed_cd := PackedInt32Array()
var frost_stacks := PackedInt32Array()
var frost_t := PackedInt32Array()
var frozen_t := PackedInt32Array()
var freeze_immune := PackedInt32Array()
## Enemy AI: the current attack's windup in ticks (drawn per attack), and which attack an enemy with
## several (the Arc Caster) is winding up. a Mender's pick is the id it heals (0 = none), a Sniper's 1
## while it relocates.
var windup := PackedInt32Array()
var pick := PackedInt32Array()
## The staggered plan: 1 while the straight walk toward the player was blocked by a wall at the last
## check (follow the flow field), and the walk itself (direction × the share of full speed), per tick.
var plan_block := PackedInt32Array()
var plan_x := PackedFloat32Array()
var plan_y := PackedFloat32Array()
## An enemy's damage factor in per mille (World.add_enemy sets 1000; the spawn director the danger tier's).
var power := PackedInt32Array()
## Venom: poison stacks, ticks until they run out, ticks to the next DoT tick.
var poison_stacks := PackedInt32Array()
var poison_t := PackedInt32Array()
var poison_cd := PackedInt32Array()
## Contagion's ticks to the next jump, and the place of the last bleed tick (Open wounds), in millimetres.
var poison_jump_cd := PackedInt32Array()
var bleed_x := PackedInt32Array()
var bleed_y := PackedInt32Array()
var gas_cd := PackedInt32Array()
var charged_t := PackedInt32Array()  # v0.10.5 W3-P1b


func size() -> int:
	return ids.size()


func add(id: int, kind: int, team: int, p: Vector2, r: float, p_hp: int, p_fire_cd: int) -> int:
	# Packed arrays are values: get() returns a copy, so append to it and set it back.
	for f in ALL_INT_FIELDS:
		var ai: PackedInt32Array = get(f)
		ai.append(0)
		set(f, ai)
	for f in ALL_FLOAT_FIELDS:
		var af: PackedFloat32Array = get(f)
		af.append(0.0)
		set(f, af)
	var i := ids.size() - 1
	ids[i] = id
	kinds[i] = kind
	teams[i] = team
	pos_x[i] = p.x
	pos_y[i] = p.y
	radius[i] = r
	hp[i] = p_hp
	max_hp[i] = p_hp
	fire_cd[i] = p_fire_cd
	return i


func pos(i: int) -> Vector2:
	return Vector2(pos_x[i], pos_y[i])


func set_pos(i: int, p: Vector2) -> void:
	pos_x[i] = p.x
	pos_y[i] = p.y


## The entry for an actor id, or -1. Ids are ascending and never reused, so one binary search finds it.
func index_of(id: int) -> int:
	var k := ids.bsearch(id)
	return k if k < ids.size() and ids[k] == id else -1


## Removes the entries at the given ascending indices, keeping order.
func remove_sorted(indices: PackedInt32Array) -> void:
	if indices.is_empty():
		return
	# In place, last first, with the arrays' own remove_at (a native move, not a rebuild).
	for f in ALL_INT_FIELDS:
		var ai: PackedInt32Array = get(f)
		for k in range(indices.size() - 1, -1, -1):
			ai.remove_at(indices[k])
		set(f, ai)
	for f in ALL_FLOAT_FIELDS:
		var af: PackedFloat32Array = get(f)
		for k in range(indices.size() - 1, -1, -1):
			af.remove_at(indices[k])
		set(f, af)


func hash_into(h: StateHasher) -> void:
	for f in INT_FIELDS:
		h.add_ints(get(f))
	for f in FLOAT_FIELDS:
		h.add_f32s(get(f))


## The engine statuses, in STATUS_FIELDS order.
func hash_statuses(h: StateHasher) -> void:
	for f in STATUS_FIELDS:
		h.add_ints(get(f))


## The enemy AI fields, in AI_FIELDS order.
func hash_ai(h: StateHasher) -> void:
	for f in AI_FIELDS:
		h.add_ints(get(f))
	for f in AI_FLOAT_FIELDS:
		h.add_f32s(get(f))


## The poison columns (Venom), in VENOM_FIELDS order.
func hash_venom(h: StateHasher) -> void:
	for f in VENOM_FIELDS:
		h.add_ints(get(f))


## The pair columns (ElementPairs), in PAIR_FIELDS order.
func hash_pair(h: StateHasher) -> void:
	for f in PAIR_FIELDS:
		h.add_ints(get(f))


## The stacking columns (ElementStack), in STACK_FIELDS order.
func hash_stack(h: StateHasher) -> void:
	for f in STACK_FIELDS:
		h.add_ints(get(f))


## The element columns (ElementLevels), in ELEMENT_FIELDS order.
func hash_element(h: StateHasher) -> void:
	for f in ELEMENT_FIELDS:
		h.add_ints(get(f))
