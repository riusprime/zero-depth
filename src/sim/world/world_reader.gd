# gdlint: disable=max-public-methods, max-file-lines
class_name WorldReader
extends RefCounted
## The read-only face of World for presentation (EI-07). Presentation may name WorldReader, never World.
## It is a wide facade on purpose: one read method per thing a view needs.

const PILLAR_RADIUS := VoidPillars.RADIUS
const KIND_PLAYER := ActorStore.Kind.PLAYER
## The objective markers' reasons (objectives(); ObjectiveMarkers), for the view's lines.
const OBJECTIVE_GATEKEEPER_PILLAR := ObjectiveMarkers.GATEKEEPER_PILLAR
const OBJECTIVE_SHADE_LANTERN := ObjectiveMarkers.SHADE_LANTERN
const OBJECTIVE_TWINS_WARD := ObjectiveMarkers.TWINS_WARD
## The final approach's states (approach_state).
const APPROACH_WALK := FinalApproach.State.WALK
const APPROACH_BUILDUP := FinalApproach.State.BUILDUP
const APPROACH_FIGHT := FinalApproach.State.FIGHT
## The destructible props' kinds (breakable_kind).
const BREAKABLE_CRATE := Breakables.Kind.CRATE
const BREAKABLE_URN := Breakables.Kind.URN
const BREAKABLE_BARREL := Breakables.Kind.BARREL
## v0.11.0 O1 (owner Q7: "drawn fast (~0.15 s), glow fading ~0.5 s"): how long beams() keeps the last lance for the
## view (presentation timing: the lance hit on its firing tick).
const LANCE_GLOW_TICKS := 30
const RUNE_BURSTS_MAX := RuneExplosion.LIVE_MAX
const BREAKABLE_EXPLOSIVE := Breakables.Kind.EXPLOSIVE
## The timed door's states (timed_door_state).
const TIMED_SHUT := TimedDoor.State.SHUT
const TIMED_OPEN := TimedDoor.State.OPEN
const TIMED_HELD := TimedDoor.State.HELD
## The Lockdown kinds (lockdown()["kinds"], ["kind"]).
const LOCKDOWN_NORMAL := LockdownTable.Kind.NORMAL
const LOCKDOWN_HAZARD := LockdownTable.Kind.HAZARD
## v0.9.0 SH, HF: the shrine kinds (shrine_kind).
const SHRINE_BLOOD := ShrineTable.Kind.BLOOD
## The remnant kinds, activations and Thermal Break's effect id, for the views (the layer rule).
const REMNANT_SEGMENT := RemnantRule.Kind.SEGMENT
const REMNANT_ANCHOR := RemnantRule.Kind.ANCHOR
const REMNANT_FRAGMENT := RemnantRule.Kind.FRAGMENT
const REMNANT_ATTACK_CROSS := RemnantRule.Activate.ATTACK_CROSS
const REMNANT_DELAY := RemnantRule.Activate.DELAY
const EFFECT_THERMAL_BREAK := Engines.EFFECT_THERMAL_BREAK
const KIND_CHARGER := ActorStore.Kind.CHARGER
const KIND_WARDEN := ActorStore.Kind.WARDEN
const KIND_NEEDLE := ActorStore.Kind.NEEDLE
## Bosses and the Brood Mother's hatchlings.
const KIND_HATCHLING := ActorStore.Kind.HATCHLING
const KIND_GATEKEEPER := ActorStore.Kind.GATEKEEPER
const KIND_BROOD_MOTHER := ActorStore.Kind.BROOD_MOTHER
const KIND_SIEGE_ENGINE := ActorStore.Kind.SIEGE_ENGINE
## The Arc Caster and the Bomb Drone.
const KIND_ARC_CASTER := ActorStore.Kind.ARC_CASTER
const KIND_BOMB_DRONE := ActorStore.Kind.BOMB_DRONE
## The horde kinds (a Splitter splits into Splitlings).
const KIND_SWARMER := ActorStore.Kind.SWARMER
const KIND_SPLITTER := ActorStore.Kind.SPLITTER
const KIND_SPLITLING := ActorStore.Kind.SPLITLING
const KIND_SHIELD_BEARER := ActorStore.Kind.SHIELD_BEARER
const KIND_MENDER := ActorStore.Kind.MENDER
const KIND_MINE_LAYER := ActorStore.Kind.MINE_LAYER
const KIND_SNIPER := ActorStore.Kind.SNIPER
## The second boss of each pool, and the Hive Lens's drones.
const KIND_WARLORD := ActorStore.Kind.WARLORD
const KIND_HIVE_LENS := ActorStore.Kind.HIVE_LENS
const KIND_FOUNDRY := ActorStore.Kind.FOUNDRY
const KIND_LENS_DRONE := ActorStore.Kind.LENS_DRONE
## The final boss's bodies.
const KIND_COLOSSUS := ActorStore.Kind.COLOSSUS
const KIND_PRISM := ActorStore.Kind.PRISM
const KIND_NEMESIS := ActorStore.Kind.NEMESIS
## Floor 4's first new boss.
const KIND_TIDECALLER := ActorStore.Kind.TIDECALLER
## The elite archetypes, and their two attacks (elite_attack).
const KIND_BREAKER := ActorStore.Kind.BREAKER
const KIND_RIFT_HUNTER := ActorStore.Kind.RIFT_HUNTER
const KIND_CONDUIT := ActorStore.Kind.CONDUIT
const KIND_IRON_DUELIST := ActorStore.Kind.IRON_DUELIST
const KIND_RAMPART := ActorStore.Kind.RAMPART
const KIND_STANDARD_BEARER := ActorStore.Kind.STANDARD_BEARER
const KIND_HARPOONER := ActorStore.Kind.HARPOONER
const FORGOTTEN_PHASE := ForgottenState.Phase
const FORGOTTEN_MOVE := ForgottenState.Move
const FORGOTTEN_INTRO := ForgottenState.INTRO_TICKS
const SOUL_RISE := ForgottenState.RISE
const SOUL_IGNITE := ForgottenState.IGNITE
const SOUL_REVEAL := ForgottenState.REVEAL_TICKS
const SOUL_BANNER := ForgottenState.BANNER_TICKS
const DOUBLE_TELL := ForgottenDuel.TELL
const DOUBLE_CUT_SWING := ForgottenDuel.CUT_SWING
const DOUBLE_CUT_BACK := ForgottenDuel.CUT_BACK
const DOUBLE_CUT_ARC := ForgottenDuel.CUT_ARC
const DOUBLE_CUT_REACH := ForgottenDuel.CUT_REACH
const DOUBLE_LANE := ForgottenDuel.LANE_WIDTH
const DOUBLE_MINE := ForgottenDuel.MINE_FIRE
const DOUBLE_CONE := ForgottenDuel.TURRET_CONE
const DOUBLE_BEAM := ForgottenDuel.BEAM_SWEEP
const DOUBLE_BEAM_WIDTH := ForgottenDuel.BEAM_WIDTH
const DOUBLE_ECHO_WIDTH := ForgottenDuel.ECHO_WIDTH
const KIND_FORGOTTEN := ActorStore.Kind.FORGOTTEN_SELF
const KIND_FORGOTTEN_ECHO := ActorStore.Kind.FORGOTTEN_ECHO
const KIND_FAULT_REGENT := ActorStore.Kind.FAULT_REGENT
const ELITE_BASIC := EliteAi.Attack.BASIC
const ELITE_ABILITY := EliteAi.Attack.ABILITY
const DUEL_SWEEP_TURN := ElitePatterns.SWEEP_TURN
const DUEL_SWEEP_HALF := ElitePatterns.SWEEP_HALF
## Floor 4's Twin Wardens, the amber body (the boss) and the violet one (its twin).
const KIND_TWIN_WARDEN := ActorStore.Kind.TWIN_WARDEN
const KIND_TWIN_WARDEN_VIOLET := ActorStore.Kind.TWIN_WARDEN_VIOLET
## Floor 5's Clockwork Judge, and boss_echo's "phase" (no echo, the path showing, the ghosts striking).
const KIND_CLOCKWORK_JUDGE := ActorStore.Kind.CLOCKWORK_JUDGE
## Floor 5's Lantern Shade (its light: boss_light).
const KIND_LANTERN_SHADE := ActorStore.Kind.LANTERN_SHADE
## The five horde critters, one per biome (EnemyAi.is_critter).
const KIND_DUST_MITE := ActorStore.Kind.DUST_MITE
const KIND_CAVE_BAT := ActorStore.Kind.CAVE_BAT
const KIND_EMBER_FLEA := ActorStore.Kind.EMBER_FLEA
const KIND_ICE_CRAB := ActorStore.Kind.ICE_CRAB
const KIND_STAR_MOTE := ActorStore.Kind.STAR_MOTE
const KIND_VOID_STALKER := ActorStore.Kind.VOID_STALKER
const KIND_VOID_SENTRY := ActorStore.Kind.VOID_SENTRY
const KIND_VOID_KNIGHT := ActorStore.Kind.VOID_KNIGHT
const KIND_VOID_MOTE := ActorStore.Kind.VOID_MOTE
const KIND_VOID_RAY := ActorStore.Kind.VOID_RAY
const KIND_VOID_BLOOM := ActorStore.Kind.VOID_BLOOM
const KIND_VOID_WEAVER := ActorStore.Kind.VOID_WEAVER
const KIND_HEART_OF_THE_ABYSS := ActorStore.Kind.HEART_OF_THE_ABYSS
const ABYSS_DEFENSE_TICKS := AbyssWaves.DURATION
## The biome variants (each drawn as its base's body in its biome's accent: body_kind, VariantLooks).
const KIND_RUBBLE_WARDEN := ActorStore.Kind.RUBBLE_WARDEN
const KIND_DIM_NEEDLE := ActorStore.Kind.DIM_NEEDLE
const KIND_EMBER_CHARGER := ActorStore.Kind.EMBER_CHARGER
const KIND_FROST_CHARGER := ActorStore.Kind.FROST_CHARGER
const KIND_SPLIT_SNIPER := ActorStore.Kind.SPLIT_SNIPER
## The Starfall signatures (StarfallKinds; their bodies: StarWarperAvatar, GravityNodeAvatar).
const KIND_STAR_WARPER := ActorStore.Kind.STAR_WARPER
const KIND_GRAVITY_NODE := ActorStore.Kind.GRAVITY_NODE
const KIND_ACORN_BEETLE := ActorStore.Kind.ACORN_BEETLE
const KIND_BRASS_TICK := ActorStore.Kind.BRASS_TICK
const KIND_CLAY_SCARAB := ActorStore.Kind.CLAY_SCARAB
const KIND_BRIAR_CHARGER := ActorStore.Kind.BRIAR_CHARGER
const KIND_ECHO_WARDEN := ActorStore.Kind.ECHO_WARDEN
const KIND_SLING_NEEDLE := ActorStore.Kind.SLING_NEEDLE
const KIND_ROOTBINDER := ActorStore.Kind.ROOTBINDER
const KIND_THORNBACK := ActorStore.Kind.THORNBACK
const KIND_BELL_KEEPER := ActorStore.Kind.BELL_KEEPER
const KIND_CHAIN_WRAITH := ActorStore.Kind.CHAIN_WRAITH
const KIND_CARPET_RIDER := ActorStore.Kind.CARPET_RIDER
const KIND_GLASSBLOWER := ActorStore.Kind.GLASSBLOWER
const KIND_GRAFTHEART := ActorStore.Kind.GRAFTHEART
const KIND_TOLLMASTER := ActorStore.Kind.TOLLMASTER
const KIND_SILK_LEVIATHAN := ActorStore.Kind.SILK_LEVIATHAN
const TRAIL_FIRE := Variants.TRAIL_FIRE
const TRAIL_SLICK := Variants.TRAIL_SLICK
const TRAIL_RUBBLE := Variants.TRAIL_RUBBLE
const DIM_LOOK := Variants.DIM_LOOK
## The Ruins and Night Rocks signatures (RuinsRocks) and the Wire Weaver's post.
const KIND_WIRE_WEAVER := ActorStore.Kind.WIRE_WEAVER
const KIND_WIRE_POST := ActorStore.Kind.WIRE_POST
const KIND_SCRAP_HOUND := ActorStore.Kind.SCRAP_HOUND
const KIND_ROCK_LURKER := ActorStore.Kind.ROCK_LURKER
const KIND_STONE_THROWER := ActorStore.Kind.STONE_THROWER
## The Red Canyon's and the Frozen Shore's signature enemies (CanyonShore; drawn by their own avatars).
const KIND_KILN_BEETLE := ActorStore.Kind.KILN_BEETLE
const KIND_CINDER_PRIEST := ActorStore.Kind.CINDER_PRIEST
const KIND_FROST_SPITTER := ActorStore.Kind.FROST_SPITTER
const KIND_GLACIER_TURTLE := ActorStore.Kind.GLACIER_TURTLE
const ICE_CHUNK_RADIUS_M := CanyonShore.CHUNK_RADIUS_M
const ECHO_NONE := BossJudge.NONE
const ECHO_SHOW := BossJudge.SHOW
const ECHO_REPLAY := BossJudge.REPLAY
## A Warden turning angry (STATUS_APPLY's effect) and the chain's burn (its DAMAGE's effect).
const EFFECT_TWIN_ANGER := BossTwin.EFFECT_ANGER
## The Fallen's mimic window states (final_pace "window", fallen_window), for the presentation.
const FALLEN_OFF := FinalPace.Mimic.OFF
const FALLEN_WARN := FinalPace.Mimic.WARN
const FALLEN_ON := FinalPace.Mimic.ON
## How a melee combo step moves the blade (SwingStep.Motion; swing_motion()).
const MOTION_SLASH_RIGHT_TO_LEFT := SwingStep.Motion.SLASH_RIGHT_TO_LEFT
const MOTION_SLASH_LEFT_TO_RIGHT := SwingStep.Motion.SLASH_LEFT_TO_RIGHT
const MOTION_THRUST := SwingStep.Motion.THRUST
const MOTION_SPIN := SwingStep.Motion.SPIN
## The Blade pool's view marks (blade_forms()["fx"][k]["kind"]; BladeForms.FX_*).
const BLADE_FX_ARC := BladeForms.FX_ARC
const BLADE_FX_ARC_MIRROR := BladeForms.FX_ARC_MIRROR
const BLADE_FX_LINE := BladeForms.FX_LINE
const BLADE_FX_PARRY := BladeForms.FX_PARRY
const BLADE_FX_BURST := BladeForms.FX_BURST
const BLADE_FX_COUNTER := BladeForms.FX_COUNTER
## Attack spec forms (attack_spec()["form"]) and the weapon attacks' ids.
const FORM_ARC := AttackSpec.Form.ARC
const FORM_BOLT := AttackSpec.Form.BOLT
const FORM_RING := AttackSpec.Form.RING
const FORM_BEAM := AttackSpec.Form.BEAM
const FORM_ZONE := AttackSpec.Form.ZONE
const FORM_ORBITER := AttackSpec.Form.ORBITER
const FORM_LOB := AttackSpec.Form.LOB
const FORM_BURST := AttackSpec.Form.BURST
const ATTACK_BOLT := Modifiers.GUN_BOLT
## Item kinds, for views (presentation may not name ItemTable).
const ITEM_LONG_EDGE := ItemTable.Kind.LONG_EDGE
const ITEM_TWIN_ARC := ItemTable.Kind.TWIN_ARC
const ITEM_EMBER_EDGE := ItemTable.Kind.EMBER_EDGE
const ITEM_SPLINTER_SHOT := ItemTable.Kind.SPLINTER_SHOT
const ITEM_RAPID_COIL := ItemTable.Kind.RAPID_COIL
const ITEM_RICOCHET_CORE := ItemTable.Kind.RICOCHET_CORE
const ITEM_KINETIC_DASH := ItemTable.Kind.KINETIC_DASH
const ITEM_OVERCHARGE := ItemTable.Kind.OVERCHARGE
const ITEM_VAMPIRIC_CORE := ItemTable.Kind.VAMPIRIC_CORE
const ITEM_MOMENTUM := ItemTable.Kind.MOMENTUM
const ITEM_FROST_CORE := ItemTable.Kind.FROST_CORE
const ITEM_THORN_MANTLE := ItemTable.Kind.THORN_MANTLE
const ITEM_EXECUTIONER := ItemTable.Kind.EXECUTIONER
const ITEM_SWIFT_FEET := ItemTable.Kind.SWIFT_FEET
const ITEM_PHASE_STRIKE := ItemTable.Kind.PHASE_STRIKE
const ITEM_CINDER_SHOT := ItemTable.Kind.CINDER_SHOT
const ITEM_WILDFIRE := ItemTable.Kind.WILDFIRE
const ITEM_CONDUCTOR := ItemTable.Kind.CONDUCTOR
const ITEM_SERRATED_EDGE := ItemTable.Kind.SERRATED_EDGE
const ITEM_BARBED_BOLTS := ItemTable.Kind.BARBED_BOLTS
const ITEM_GLACIAL_EDGE := ItemTable.Kind.GLACIAL_EDGE
const ITEM_COLD_SNAP := ItemTable.Kind.COLD_SNAP
const ITEM_BULWARK := ItemTable.Kind.BULWARK
## Enemy AI states, for actor_state() (presentation animates from them; EnemyAi.State is the source).
const STATE_SPAWN := EnemyAi.State.SPAWN
const STATE_MOVE := EnemyAi.State.MOVE
const STATE_WINDUP := EnemyAi.State.WINDUP
const STATE_ACTIVE := EnemyAi.State.ACTIVE
const STATE_RECOVER := EnemyAi.State.RECOVER
## The Arc Caster's spells (v0.3.5 AI; EnemyAi.Spell), for actor_spell().
const SPELL_RUNE := EnemyAi.Spell.RUNE
## A boss knocked off balance by a full stagger meter (BossAi).
const STATE_STAGGERED := BossAi.STAGGERED
## A boss in its phase gate (BossGates; boss_gate_permille), for its roar.
const STATE_GATE := BossAi.GATE
## The hostile team (a ricochet's sparks are drawn for its shots).
const TEAM_ENEMY := ActorStore.TEAM_ENEMY
## How far from a gated boss its adds rise (m).
const GATE_ADD_RING_M := BossGates.ADD_RING_M
## Boss moves, for telegraph()["move"] and boss_move() (views pick an animation from them).
const MOVE_SLAM_RING := BossAttackTable.Move.SLAM_RING
const MOVE_LANES := BossAttackTable.Move.LANES
const MOVE_SWEEP := BossAttackTable.Move.SWEEP
const MOVE_CHARGE := BossAttackTable.Move.CHARGE
const MOVE_LEAP := BossAttackTable.Move.LEAP
const MOVE_BURROW := BossAttackTable.Move.BURROW
const MOVE_BROOD := BossAttackTable.Move.BROOD
const MOVE_BARRAGE := BossAttackTable.Move.BARRAGE
const MOVE_RAIL := BossAttackTable.Move.RAIL
const MOVE_BOLT_FAN := BossAttackTable.Move.BOLT_FAN
const MOVE_DEPLOY := BossAttackTable.Move.DEPLOY
## Boss challenge: the vortex that drags you in, then slams.
const MOVE_PULL := BossAttackTable.Move.PULL
## Parallel lanes that stand while active (spears, molten floor).
const MOVE_FLOOD := BossAttackTable.Move.FLOOD
## A bullet pattern, tracked ground circles, tracked row-and-column lanes.
const MOVE_PATTERN := BossAttackTable.Move.PATTERN
const MOVE_MARKS := BossAttackTable.Move.MARKS
const MOVE_ROW_LANES := BossAttackTable.Move.ROW_LANES
const MOVE_GRID := BossAttackTable.Move.GRID  # v0.7.5 BF3
const MOVE_ROW_FLOOD := BossAttackTable.Move.ROW_FLOOD
const MOVE_GAZE := BossAttackTable.Move.GAZE  # v0.8.0 BS2
const MOVE_MELT := BossAttackTable.Move.MELT  # v0.8.0 BS2
const MOVE_COMBO := BossAttackTable.Move.COMBO  # v0.8.0 FB1 (the Colossus)
const MOVE_SPIKE_CHASE := BossAttackTable.Move.SPIKE_CHASE
const MOVE_SPIKE_BURST := BossAttackTable.Move.SPIKE_BURST
const MOVE_CROSS := BossAttackTable.Move.CROSS  # v0.8.0 FB2 (the Prism)
const MOVE_LANCES := BossAttackTable.Move.LANCES  # v0.10.5 O3 (the Prism's last phase)
const MOVE_KNEEL := BossAttackTable.Move.KNEEL
const MOVE_GREAT_JAVELIN := BossAttackTable.Move.GREAT_JAVELIN  # v0.11.0 F9 (the Warlord)
const GREAT_JAVELIN_THROW := BossGreatJavelin.THROW  # boss_great_javelin()["phase"]
const GREAT_JAVELIN_EMBEDDED := BossGreatJavelin.EMBEDDED
const GREAT_JAVELIN_RETURN := BossGreatJavelin.RETURN
const LANCE_TRACKING := BossPrismLast.TRACKING  # boss_lances: a lance's phase
const LANCE_LOCKED := BossPrismLast.LOCKED
const LANCE_STRIKING := BossPrismLast.STRIKING
const MOVE_MIMIC_COMBO := BossAttackTable.Move.MIMIC_COMBO  # v0.8.0 FB3 (the Nemesis)
const MOVE_MIMIC_SHOTS := BossAttackTable.Move.MIMIC_SHOTS
const MOVE_SHADOW_CROSS := BossAttackTable.Move.SHADOW_CROSS
const MOVE_SHADOW_RETURN := BossAttackTable.Move.SHADOW_RETURN
const MOVE_CROWN_RECALL := BossAttackTable.Move.CROWN_RECALL
const MOVE_CARD_CAST := BossAttackTable.Move.CARD_CAST
const MOVE_TIDE := BossAttackTable.Move.TIDE  # v0.9.0 NB1 (the Tidecaller's Pull)
const MOVE_WAVE := BossAttackTable.Move.WAVE  # The Tidecaller's crossing wave
const MOVE_CROSSFIRE := BossAttackTable.Move.CROSSFIRE  # v0.9.0 NB2 (the Twin Wardens)
const MOVE_CHAIN_SWEEP := BossAttackTable.Move.CHAIN_SWEEP
const MOVE_ECHO := BossAttackTable.Move.ECHO  # v0.9.0 NB3 (the Clockwork Judge)
const MOVE_VERDICT := BossAttackTable.Move.VERDICT
const MOVE_TIME_WAVE := BossAttackTable.Move.TIME_WAVE
const MOVE_SWORD_COMBO := BossAttackTable.Move.SWORD_COMBO
const MOVE_MIRROR_WARD := BossAttackTable.Move.MIRROR_WARD
const MOVE_SHADOW_SWORDS := BossAttackTable.Move.SHADOW_SWORDS
## boss_tide's "phase".
const TIDE_NONE := BossTide.NONE
const TIDE_PULL := BossTide.PULL
const TIDE_PUSH := BossTide.PUSH
const TIDE_MAX_MPS := BossTide.MAX_MPS
## The effect id of the Nemesis's dash.
const EFFECT_NEMESIS_DASH := BossNemesis.EFFECT_DASH
## A final boss's body shattering (FinalBoss.SHATTER).
const STATE_SHATTER := FinalBoss.SHATTER
## The Fallen's remembered mechanics (BossRemembered): the kinds (boss_fallen's "running", "pool"), the source boss of
## each (a boss id of content) and their events.
const FALLEN_NONE := BossRemembered.NONE
const FALLEN_TIME := BossRemembered.TIME
const FALLEN_RIPTIDE := BossRemembered.RIPTIDE
const FALLEN_QUAKE := BossRemembered.QUAKE
const FALLEN_WARD := BossRemembered.WARD
const FALLEN_SOURCES := BossRemembered.SOURCES
const EFFECT_FALLEN_CAST := BossRemembered.CAST
const EFFECT_FALLEN_BEGIN := BossRemembered.BEGIN
const EFFECT_FALLEN_END := BossRemembered.END
## The Fallen's theft's events (FallenTheft): its cast, a card taken, a hit on its marked back, a card returned.
const EFFECT_FALLEN_THEFT_CAST := FallenTheft.CAST
const EFFECT_FALLEN_CARD_TAKEN := FallenTheft.TAKEN
const EFFECT_FALLEN_MARK_HIT := FallenTheft.MARK_HIT
const EFFECT_FALLEN_CARD_RETURNED := FallenTheft.RETURNED
const EFFECT_FALLEN_WARD_UP := FallenWard.UP
const EFFECT_FALLEN_WARD_DOWN := FallenWard.DOWN
const EFFECT_FALLEN_WARD_BREAK := FallenWard.BREAK
const EFFECT_FALLEN_SHADE_CHARGE := FallenWard.CHARGE
const EFFECT_FALLEN_SHADE_HIT := FallenWard.HIT
## Rewards: reward kinds and item rarities, for views.
const REWARD_ALTAR := RewardStore.Kind.ALTAR
const REWARD_CHEST := RewardStore.Kind.CHEST
## card_forecast's kinds: no number, a level, a value per mille, max HP. Literals equal to CardForecast's
## KIND_* (a const naming CardForecast here would close a load cycle; test_reward_cards.gd checks they match).
const GAIN_NONE := 0
const GAIN_LEVEL := 1
const GAIN_PERMILLE := 2
const GAIN_HP := 3
const REWARD_LEGENDARY := RewardStore.Kind.LEGENDARY  # v0.5.5 AR
const REWARD_DROP := RewardStore.Kind.DROP  # A free one-card drop (a stolen core, Marked's card)
## A drop's kind (CoreState.Drop).
const DROP_CORE := CoreState.Drop.CORE
const DROP_BOSS_CORE := CoreState.Drop.BOSS_CORE
const DROP_ELITE_CARD := CoreState.Drop.ELITE_CARD
const RARITY_LEGENDARY := Offers.LEGENDARY
## The routes (Routes.Route).
const ROUTE_NORMAL := Routes.Route.NORMAL
const ROUTE_DEEP := Routes.Route.DEEP
## The device taken on the Ascension floor (ascension_choice); the Ascension portal or
## the Loop device (no picks: walking in is the choice).
const ASCEND_NONE := Ascension.Choice.NONE
const ASCEND_PORTAL := Ascension.Choice.ASCENSION
const ASCEND_LOOP := Ascension.Choice.LOOP
const REVEAL_REWARD := Ascension.REWARD_BEAT
const REVEAL_PORTAL := Ascension.PORTAL_AT
const REVEAL_LOOP := Ascension.LOOP_AT
const REVEAL_RETURN := Ascension.RETURN
const REVEAL_SKIP := Ascension.SKIP_AFTER
## Kit: the build skills.
const SKILL_LUNGE_CLEAVE := SkillTable.Kind.LUNGE_CLEAVE
const SKILL_SCATTER_BLAST := SkillTable.Kind.SCATTER_BLAST
## Build: card types, ability kinds, slots and levels.
const CARD_MOD := Offers.MOD
const CARD_ABILITY := Offers.ABILITY
const CARD_STAT := Offers.STAT
const CARD_CURSE := Offers.CURSE  # A trade-off curse card
const CARD_STARBOUND := Offers.STARBOUND  # A Starbound card (loop 2+)
const CARD_POWER := Offers.POWER
const PRESSURE_HALF_TURN := PowerCombat.STEAM_HALF_TURN
const CARD_SPELL := Offers.SPELL  # Elemental or neutral automatic spell
## The spells, their elements and the view's log kinds (spell_fx).
const SPELL_FROST_NOVA := Spells.FROST_NOVA
const SPELL_FIREBALL := Spells.FIREBALL
const SPELL_SKY_STRIKE := Spells.SKY_STRIKE
const SPELL_BLIZZARD := Spells.BLIZZARD  # The rest of the roster
const SPELL_ICE_LANCES := Spells.ICE_LANCES
const SPELL_BURNING_GROUND := Spells.BURNING_GROUND
const SPELL_METEOR := Spells.METEOR
const SPELL_BALL_LIGHTNING := Spells.BALL_LIGHTNING
const SPELL_STATIC_FIELD := Spells.STATIC_FIELD
const SPELL_VENOM_ORB := Spells.VENOM_ORB
const SPELL_TOXIC_CLOUD := Spells.TOXIC_CLOUD
const SPELL_SPITTER_VINE := Spells.SPITTER_VINE
## These bonus detonations share FX_DISCHARGE with lightning.
const VENOM_DISCHARGES := [Spells.VENOM_ORB, TrialSpellBook.ACID_FAN, TrialSpellBook.BLIGHT_BLOOM]
const SPELL_BLOOD_THORNS := Spells.BLOOD_THORNS
const SPELL_HEMORRHAGE := Spells.HEMORRHAGE
const SPELL_LEECH := Spells.LEECH
const SPELL_ELEMENT_FROST := Spells.ELEMENT_FROST
const SPELL_ELEMENT_FIRE := Spells.ELEMENT_FIRE
const SPELL_ELEMENT_LIGHTNING := Spells.ELEMENT_LIGHTNING
const SPELL_ELEMENT_VENOM := Spells.ELEMENT_VENOM
const SPELL_ELEMENT_BLEED := Spells.ELEMENT_BLEED
const SPELL_ELEMENT_NEUTRAL := Spells.ELEMENT_NEUTRAL
const SPELL_FX_NOVA := Spells.FX_NOVA
const SPELL_FX_BURST := Spells.FX_BURST
const SPELL_FX_BOLT := Spells.FX_BOLT
const SPELL_FX_JUMP := Spells.FX_JUMP
## The new casts in the log and the lasting kinds (spell_zones).
const SPELL_FX_LANCE := Spells.FX_LANCE
const SPELL_FX_SHATTER := Spells.FX_SHATTER
const SPELL_FX_THORNS := Spells.FX_THORNS
const SPELL_FX_SPIT := Spells.FX_SPIT
const SPELL_FX_ZAP := Spells.FX_ZAP
const SPELL_FX_STRIKE := Spells.FX_STRIKE
const SPELL_FX_DISCHARGE := Spells.FX_DISCHARGE
const SPELL_FX_HEMO := Spells.FX_HEMO
const SPELL_FX_DRAIN := Spells.FX_DRAIN
const SPELL_ZONE_BLIZZARD := SpellZones.BLIZZARD
const SPELL_ZONE_FIRE := SpellZones.FIRE
const SPELL_ZONE_METEOR_MARK := SpellZones.METEOR_MARK
const SPELL_ZONE_ORB := SpellZones.ORB
const SPELL_ZONE_STATIC := SpellZones.STATIC
const SPELL_ZONE_POOL := SpellZones.POOL
const SPELL_ZONE_PUFF := SpellZones.PUFF
const SPELL_ZONE_VINE := SpellZones.VINE
const SPELL_ZONE_THORN_WALL := SpellZones.THORN_WALL
const SPELL_ZONE_HEMO := SpellZones.HEMO
const SPELL_ZONE_LEECH := SpellZones.LEECH
## The Starbound cards (starbound()'s order) and the view's log kinds (starbound_fx).
const STARBOUND_ARC_JUMP := Starbound.ARC_JUMP
const STARBOUND_RISING_EDGE := Starbound.RISING_EDGE
const STARBOUND_ECHO_CAST := Starbound.ECHO_CAST
const STARBOUND_FERVOUR := Starbound.FERVOUR
const STARBOUND_DETONATION := Starbound.DETONATION
const STARBOUND_FX_BURST := Starbound.FX_BURST
const STARBOUND_FX_JUMP := Starbound.FX_JUMP
## The SHARDS event's effect id when a lying drop is picked up (views tell it from an instant payout).
const SHARD_PICKUP_EFFECT := ShardDrops.EFFECT
## The shop's last action (ShopState.Action; selling and the curse lift are gone).
const SHOP_BUY := ShopState.Action.BUY
const SHOP_HEAL := ShopState.Action.HEAL
const SHOP_REROLL := ShopState.Action.REROLL
const ABILITY_COMBO_SWORD := AbilityTable.Kind.COMBO_SWORD
const ABILITY_PULSE_GUN := AbilityTable.Kind.PULSE_GUN
const ABILITY_BLINK := AbilityTable.Kind.BLINK
const ABILITY_AEGIS := AbilityTable.Kind.AEGIS
## BuildSlots: the modifier slots, and the swap answers' pick values. the most slots the
## wand ever has (it grows 4 → 6 → 8; build()["max"] is the count now), and the reorder's pick values
## (PICK_WAND_MOVE_BASE + from × WAND_MOVE_STRIDE + to).
const MOD_SLOTS := Wand.MAX_SLOTS
## A card's slot tag (card_info()["slot"], wand()["cards"][n]["slot"]; NONE
## for a card without one on this run) and each tag's translation key; the forms' name keys (wand()["form"]).
const SLOT_NONE := AttackSlots.FREE
const SLOT_FORM := AttackSlots.FORM
const SLOT_PATTERN := AttackSlots.PATTERN
const SLOT_SECONDARY := AttackSlots.SECONDARY
const SLOT_ELEMENT := AttackSlots.ELEMENT
const SLOT_TAG_KEYS := AttackSlots.TAG_KEYS
const PICK_WAND_MOVE_BASE := InputFrame.PICK_WAND_MOVE_BASE
const WAND_MOVE_STRIDE := InputFrame.WAND_MOVE_STRIDE
## The triggers a wand card cuts on (wand()["cards"][n]["trigger"]; -1 for a card of rewrites).
const WAND_ON_HIT := AttackSpec.Trigger.ON_HIT
const WAND_ON_KILL := AttackSpec.Trigger.ON_KILL
const WAND_ON_END := AttackSpec.Trigger.ON_END
const WAND_ON_FINISHER := AttackSpec.Trigger.ON_FINISHER
const WAND_ON_CRIT := AttackSpec.Trigger.ON_CRIT
## What a wand card does to the cards to its left (wand()["cards"][n]["order"]; Wand.order_of).
const WAND_ORDER_SHAPE := ModifierTable.OrderKind.SHAPE
const WAND_ORDER_COUNT := ModifierTable.OrderKind.COUNT
const WAND_ORDER_MOTION := ModifierTable.OrderKind.MOTION
const PICK_SWAP_SKIP := InputFrame.PICK_SWAP_SKIP
## Event pedestals, costs, rewards and refusals (Events).
const EVENT_READY := Events.State.READY
const EVENT_ACTIVE := Events.State.ACTIVE
const EVENT_DONE := Events.State.DONE
const EVENT_COST_HP := Events.Cost.HP
const EVENT_COST_MAX_HP := Events.Cost.MAX_HP
const EVENT_COST_SHARDS := Events.Cost.SHARDS
const EVENT_COST_OVERHEAT := Events.Cost.OVERHEAT
const EVENT_COST_FIGHT := Events.Cost.FIGHT
const EVENT_COST_DEFEND := Events.Cost.DEFEND
const EVENT_REWARD_OVERCLOCK := Events.Reward.OVERCLOCK
const EVENT_REWARD_SHARDS := Events.Reward.SHARDS
const EVENT_REWARD_CHEST := Events.Reward.CHEST
const EVENT_REWARD_CLEANSE := Events.Reward.CLEANSE
const EVENT_REWARD_PACT := Events.Reward.PACT
const EVENT_REWARD_POWER := Events.Reward.POWER
const EVENT_BLOCK_OK := Events.OK
const EVENT_BLOCK_SHARDS := Events.NEED_SHARDS
const EVENT_BLOCK_NOTHING := Events.NEED_NOTHING_TO_GAIN
const EVENT_BLOCK_BUSY := Events.NEED_BUSY
## Arc Field's shock field, and any other spec's patch (a hook's zone).
const FIRE_FIELD := ElementAbilities.FIRE_FIELD
const FIRE_ZONE := ElementAbilities.FIRE_ZONE

## Kind masks (kind -> 1) for any_boss / any_elite, built once.
static var _boss_mask := PackedByteArray()
static var _elite_mask := PackedByteArray()

var _w: World
## Keep a separate packed snapshot. The store can edit kinds in place,
## even at the same tick with no change in actor count.
var _indexed_kinds := PackedInt32Array()
var _boss_rows := PackedInt32Array()
var _elite_rows := PackedInt32Array()
## piece_key -> wall index of the floor's interior pieces (built on the first layout_prop ask).
var _layout_wall_index := {}


func _init(world: World) -> void:
	_w = world


func tick() -> int:
	return _w.tick


func seed_value() -> int:
	return _w.seed_value


func player_pos() -> Vector2:
	return _w.player_pos()


func aim_angle() -> int:
	return _w.aim_angle


## The player's walk intent this tick (InputFrame.move; zero when standing).
func move_intent() -> Vector2i:
	return _w.move_intent


func is_dashing() -> bool:
	return _w.is_dashing()


func actor_count() -> int:
	return _w.actors.size()


func actor_pos(i: int) -> Vector2:
	return _w.actors.pos(i)


func actor_id(i: int) -> int:
	return _w.actors.ids[i]


func actor_team(i: int) -> int:
	return _w.actors.teams[i]


func actor_radius(i: int) -> float:
	return _w.actors.radius[i]


func actor_kind(i: int) -> int:
	return _w.actors.kinds[i]


func actor_hp(i: int) -> int:
	return _w.actors.hp[i]


func actor_max_hp(i: int) -> int:
	return _w.actors.max_hp[i]


func actor_dead(i: int) -> bool:
	return _w.actors.dead[i] == 1


func actor_facing(i: int) -> int:
	return _w.actors.facing[i]


func actor_invulnerable(i: int) -> bool:
	return _w.actors.invuln[i] > 0


func player_dead() -> bool:
	return _w.player_dead()


func swing_tick() -> int:
	return _w.swing_t


func swing_angle() -> int:
	return _w.swing_angle


func combo_step() -> int:
	return _w.combo_step


## The arc of combo step `step` (-1 = the current swing's), for drawing: [half_arc, reach_m, own_radius_m]. Same
## numbers PlayerKit hits with (EI-07).
func swing_shape(step: int = -1) -> Array:
	var s := _step_index(step)
	return [Modifiers.step(_w, s).half_arc, swing_reach_m(s), _w.player.radius_m]


## The current swing's length in ticks (its step's).
func swing_ticks() -> int:
	return PlayerKit.current_step(_w).ticks


## The current swing's step: how the blade moves (SwingStep.Motion), how long it takes to cross the arc, the tick
## it hits on.
func swing_step() -> SwingStep:
	return PlayerKit.current_step(_w)


func swing_motion() -> int:
	return PlayerKit.current_step(_w).motion


func swing_sweep_ticks() -> int:
	return PlayerKit.current_step(_w).sweep_ticks


func swing_active_tick() -> int:
	return PlayerKit.current_step(_w).active_tick


## Whether step `step` (-1 = the current swing's) is the melee combo's finisher.
func is_finisher(step: int = -1) -> bool:
	return PlayerKit.is_finisher(_w, _step_index(step))


func _step_index(step: int) -> int:
	return step if step >= 0 else _w.combo_step


func shooting() -> bool:
	return PlayerKit.shooting(_w)


## The Laser's paths. Q7: instant, drawn fast, a glow fading: the paths of the last
## lance, as the sim planned and hit them on its firing tick (LaserMods.record, EI-07), for LANCE_GLOW_TICKS after it;
## empty after that or when the Gun's shot is no Laser. Each {from, to, kind, lane, wmul, impact, end, wall, hits
## (empty: the shot's hits are its DAMAGE events), age (ticks since the shot), glow (LANCE_GLOW_TICKS), r (the
## beam radius in metres before LaserMods adds the actor aim margin)}; a Ring also {circle}.
func beams() -> Array[Dictionary]:
	var s := _w.mx
	var out: Array[Dictionary] = []
	if s.lz_shot_tick < 0 or not Laser.active(_w):
		return out
	var age := _w.tick - s.lz_shot_tick
	if age >= LANCE_GLOW_TICKS:
		return out
	var ring := LaserMods.mm(LaserMods.param(_w, "ring_mm"))
	var half := LaserMods.spec_radius(_w)  # Base beam radius before the card width multiplier
	for k in s.lz_shot_from.size():
		var kind: StringName = LaserMods.KINDS[clampi(
			s.lz_shot_row[k * 4], 0, LaserMods.KINDS.size() - 1
		)]
		var f := s.lz_shot_row[k * 4 + 3]
		var b := {
			"from": s.lz_shot_from[k],
			"to": s.lz_shot_to[k],
			"kind": kind,
			"lane": s.lz_shot_row[k * 4 + 1],
			"wmul": s.lz_shot_row[k * 4 + 2],
			"impact": f & LaserMods.F_IMPACT != 0,
			"end": f & LaserMods.F_END != 0,
			"wall": f & LaserMods.F_WALL != 0,
			"front": f & LaserMods.F_FRONT != 0,
			"returning": f & LaserMods.F_RETURN != 0,
			"hits": PackedInt32Array(),
			"age": age,
			"glow": LANCE_GLOW_TICKS,
			"r": half * s.lz_shot_row[k * 4 + 2] / 1000.0,
		}
		if kind == LaserMods.K_RING:
			b["circle"] = ring
		out.append(b)
	return out


## Echo's strikes still to come, for the view's pale ghost beams: {from, to, left (ticks), total}.
func laser_ghosts() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var s := _w.mx
	var total := LaserMods.ticks(LaserMods.param(_w, "echo_delay_ms"))
	for k in s.lz_echo_due.size():
		(
			out
			. append(
				{
					"from": s.lz_echo_from[k],
					"to": s.lz_echo_to[k],
					"left": maxi(0, s.lz_echo_due[k] - _w.tick),
					"total": total,
				}
			)
		)
	return out


## The Laser's mines alive: {pos, age (ticks)}.
func laser_mines() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var s := _w.mx
	for k in s.lz_mine_at.size():
		out.append({"pos": s.lz_mine_at[k], "age": _w.tick - s.lz_mine_born[k]})
	return out


## The Bomb cards' rows for the view: {kind (&"burst", &"drop", &"mine" or
## &"ring"), pos, r (m, a ring's largest), age, left (ticks), span (ticks, born to due), secondary}.
func bomb_rows() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var s := _w.mx
	for k in s.bm_kind.size():
		(
			out
			. append(
				{
					"kind": BombMods.KIND_NAMES[s.bm_kind[k] & BombMods.KIND_MASK],
					"pos": s.bm_at[k],
					"r": s.bm_r[k] / 1000.0,
					"age": _w.tick - s.bm_born[k],
					"left": maxi(0, s.bm_due[k] - _w.tick),
					"span": maxi(1, s.bm_due[k] - s.bm_born[k]),
					"secondary": (s.bm_kind[k] & BombMods.SEC) != 0,
				}
			)
		)
	return out


## The Void's lightning rings growing (VoidMods.read_rings): {pos, r (m, the largest), age, span (ticks)}.
func void_rings() -> Array[Dictionary]:
	return VoidMods.read_rings(_w)


## The Lance's lightning rings growing (LanceMods.read_rings): {pos, r (m, the largest), age, span (ticks)}.
func lance_rings() -> Array[Dictionary]:
	return LanceMods.read_rings(_w)


## The lightning rings round the Glaive's discs (GlaiveMods.read_rings): {pos, r (m)}.
func glaive_rings() -> Array[Dictionary]:
	return GlaiveMods.read_rings(_w)


## The lightning rings Ring makes where a Seekers dart hit (SeekerMods.read_rings): {pos, r (m)}.
func seeker_rings() -> Array[Dictionary]:
	return SeekerMods.read_rings(_w)


## The Lance's split shards in view (LanceMods.read_shards): {from, to, age, span (ticks)}.
func lance_shards() -> Array[Dictionary]:
	return LanceMods.read_shards(_w)


## Player projectile `i` is a bomb (the Bomb form's shot; BombView draws it, not the pulses).
func projectile_is_bomb(i: int) -> bool:
	return Bomb.touches(_w, i)


## The run's Gun shot is the Bomb (its throw's sound).
func bomb_active() -> bool:
	return Bomb.active(_w)


## The run's Gun shot is the Lance; how far it has charged (0..1). and the
## charging ball in front of the hero (Lance.orb: {pos, radius}, the ball a release now would launch: EI-07), empty
## while it isn't charging.
func lance_active() -> bool:
	return Lance.active(_w)


func lance_charge() -> float:
	return Lance.charge(_w)


func lance_orb() -> Dictionary:
	return Lance.orb(_w)


## Player projectile `i` is a Scatter pellet (ScatterView draws it, not the pulses), and the
## run's Gun shot is the Scatter (its blast's sound).
func projectile_is_pellet(i: int) -> bool:
	return Scatter.is_pellet(_w, i)


func scatter_active() -> bool:
	return Scatter.active(_w)


## Player projectile `i` is a Glaive disc (GlaiveView draws it, not the pulses), it is on
## its way back, and the run's Gun shot is the Glaive (its throw's sound).
func projectile_is_disc(i: int) -> bool:
	return Glaive.is_disc(_w, i)


func disc_coming_back(i: int) -> bool:
	return Glaive.coming_back(_w, i)


func glaive_active() -> bool:
	return Glaive.active(_w)


## Player projectile `i` is a Seekers dart (SeekersView draws it, not the pulses), and the
## run's Gun shot is the Seekers (its volley's sound).
func projectile_is_dart(i: int) -> bool:
	return Seekers.is_dart(_w, i)


func seekers_active() -> bool:
	return Seekers.active(_w)


## Player projectile `i` is a Void shot (VoidView draws it, not the pulses), and the run's Gun shot is the
## Void (its hum).
func projectile_is_void(i: int) -> bool:
	return VoidShots.is_void_projectile(_w, i)


func void_active() -> bool:
	return VoidShots.active(_w)


## Read-only flight values for an approved wand pattern. Unmodified shots have no lane.
func keeper_lane(i: int) -> Dictionary:
	return KeeperVolley.lane(_w, i)


## Player projectile `i` is a Wave shot (WaveView draws it, not the pulses) or the Blade finisher's slash wave
## (BladeFormView draws its crescent); the Wave
## shots in flight (WaveShots.read: id, pos, dir, half width, depth); the run's Gun shot is the Wave; the wisps round
## the hero (Wisps.read: pos, angle, wait, period; empty without the Wisps card).
func projectile_is_wave(i: int) -> bool:
	return WaveShots.is_wave_projectile(_w, i) or BladeWave.is_wave(_w, i)


func wave_shots() -> Array[Dictionary]:
	return WaveShots.read(_w)


func wave_active() -> bool:
	return WaveShots.active(_w)


func wisps() -> Array[Dictionary]:
	return Wisps.read(_w)


## The lightning rings the wisps' shots left (WispMods.read_rings): {pos, r (m, the largest), age, span}.
func wisp_rings() -> Array[Dictionary]:
	return WispMods.read_rings(_w)


## The Rune Explosion's bursts now (RuneExplosion.read: uid, pos, radius, edge, age, grow, fade,
## the actors hit), and whether the run's Gun shot is the Rune Explosion.
func rune_bursts() -> Array[Dictionary]:
	return RuneExplosion.read(_w)


func rune_active() -> bool:
	return RuneExplosion.active(_w)


## What the Rune Explosion cards leave on the floor (RuneMods.read: holds, shrinks, mines, shards, glyphs).
func rune_effects() -> Dictionary:
	return RuneMods.read(_w)


## Player projectile `i` is a wisp's orb (its own chirp).
func projectile_is_wisp(i: int) -> bool:
	return Wisps.is_wisp_shot(_w, i)


## The Laser fires now (its hum, the view).
func beam_firing() -> bool:
	return Laser.firing(_w)


## The Laser's elements (the Gun shot's, in the order the cards added them; empty: the default energy).
func beam_elements() -> PackedStringArray:
	return Modifiers.bolt(_w).elements.duplicate() if Laser.active(_w) else PackedStringArray()


## Whether the Gun fired a shot in the last tick (the cooldown was just set to the full
## period: PlayerKit and GunForms set it on every shot, and it only counts down after). The hero's cast flourish.
func shot_fired() -> bool:
	return _w.shot_cd > 0 and _w.shot_cd == ItemEffects.last_shot_cd(_w)  # v0.10.5 W3-P9


## The Laser's cooldown, [left, total]: the ticks until it can fire again (the Gun's shot_cd) and the cooldown its
## last shot set; empty when the Gun's shot is no Laser. The HUD's attack square and the hero's ready flash read it.
func laser_cooldown() -> Array[int]:
	if not Laser.active(_w):
		return []
	return [_w.shot_cd, maxi(1, ItemEffects.last_shot_cd(_w))]


func projectile_team(i: int) -> int:
	return _w.projectiles.team[i]


## The forced loadout's utility, or an owned Blink / Aegis ability (Abilities.utility).
func utility() -> int:
	return Abilities.utility(_w)


func has_bubble() -> bool:
	return Abilities.utility(_w) == PlayerTable.Utility.BUBBLE


func has_blink() -> bool:
	return Abilities.utility(_w) == PlayerTable.Utility.BLINK


## Aegis, the bubble: up, what it still absorbs and held when raised, its start and end ticks, the last absorbed
## hit's tick, the last pulse (tick, pos, radius) and the cooldown left and total (Aegis.read).
func bubble() -> Dictionary:
	return Aegis.read(_w)


func blink_cooldown() -> int:
	return _w.blink_cd


func blink_cooldown_total() -> int:
	return Abilities.blink_cooldown(_w)


func blink_tick() -> int:
	return _w.blink_tick


func blink_from() -> Vector2:
	return _w.blink_from


func dash_cooldown() -> int:
	return _w.dash_cooldown_left


## The dash cooldown's full length (Swift Feet applied: the same number the dash uses).
func dash_cooldown_total() -> int:
	return ItemProcs.dash_cooldown_ticks(_w)


func player_radius() -> float:
	return _w.player.radius_m


func actor_state(i: int) -> int:
	var state := _w.actors.state[i]
	if state >= AbyssSiege.ARRIVE and _w.actors.kinds[i] == ActorStore.Kind.VOID_STALKER:
		return AbyssSiege.vat_state(state)
	return state


## True while the enemy is spawning in, dazed or recovering (presentation cues).
func actor_spawning(i: int) -> bool:
	return EnemyAi.is_enemy_kind(_w.actors.kinds[i]) and _w.actors.state[i] == EnemyAi.State.SPAWN


func actor_recovering(i: int) -> bool:
	return EnemyAi.is_enemy_kind(_w.actors.kinds[i]) and _w.actors.state[i] == EnemyAi.State.RECOVER


## The Arc Caster's EnemyAi.Spell, or the Bell Keeper's and Echo Warden's current beat (0 then 1).
func actor_spell(i: int) -> int:
	return _w.actors.pick[i]


## Animation, audio and ground markers never read the hidden lane geometry of a body cue.
## Keep full telegraph() reads separate, even when both are requested on the same tick.
func telegraph_cue(i: int) -> Dictionary:
	var a := _w.actors
	if a.state[i] == EnemyAi.State.WINDUP:
		var kind := EnemyAi.behaviour_of(a.kinds[i])
		if kind == ActorStore.Kind.NEEDLE or kind == ActorStore.Kind.SNIPER:
			return _regional_cue(i, EnemyAi.telegraph(_w, i, false))
	return telegraph(i)


## The enemy's telegraph, from the same function that resolves the attack (EI-07). {} when none.
func telegraph(i: int) -> Dictionary:
	var a := _w.actors  # Every telegraph needs a windup, an active attack or a Mine Layer
	var st := a.state[i]
	if (
		st != EnemyAi.State.WINDUP
		and st != EnemyAi.State.ACTIVE
		and a.kinds[i] != ActorStore.Kind.MINE_LAYER
	):
		return {}
	return _regional_cue(i, EnemyAi.telegraph(_w, i))


## Empty on a historical floor, the final arena and standalone fights.
func regional_biome() -> StringName:
	return RegionalAttacks.biome(_w)


## Exclusive defeat motion, from loss of the deciding pillar to the horizon.
func heart_fall() -> float:
	var z := _w.boss_fight.abyss
	if z != null and z.trial == AbyssState.Trial.COLLAPSE:
		return minf(1.0, float(z.age) / AbyssSiege.SWALLOW)
	return 0.0


## Active, waiting and cleared Heart arenas share one authoritative read.
func abyss() -> Dictionary:
	return AbyssReader.read(_w)


func abyss_sound() -> Dictionary:
	return AbyssReader.sound(_w)


## Only shared ordinary families have a regional attack. Read by actor index.
func regional_motion(i: int) -> StringName:
	var t := _w.enemy_table(_w.actors.kinds[i])
	return t.regional_motion if t != null else &""


func _regional_cue(i: int, cue: Dictionary) -> Dictionary:
	if not cue.is_empty():
		var motion := regional_motion(i)
		if motion != &"":
			cue[&"regional_motion"] = motion
	return cue


# --- Horde kinds --------------------------------------------------------------------------------------
## The id of the ally a Mender is healing (its beam's far end), or -1.
func actor_heal_target(i: int) -> int:
	if _w.actors.kinds[i] != ActorStore.Kind.MENDER or _w.actors.pick[i] <= 0:
		return -1
	return _w.actors.pick[i]


## The actor index of an id, or -1 (a Mender's beam finds its patient with it).
func actor_index(id: int) -> int:
	return _w.actors.index_of(id)


## True for a priority target (the Mender): the view marks it.
func actor_priority(i: int) -> bool:
	return EnemyAi.is_priority(_w.actors.kinds[i])


## The lanes Sniper i's shot hits (one line; a Split Sniper's line and its three branches).
func sniper_lines(i: int) -> Array[Obb]:
	return EnemyAi.snipe_lanes(_w, i)


func mine_count() -> int:
	return _w.mines.size()


func mine_id(k: int) -> int:
	return _w.mines.ids[k]


func mine_pos(k: int) -> Vector2:
	return _w.mines.pos(k)


func mine_radius(k: int) -> float:
	return _w.mines.radius[k]


## An armed mine's fuse, 0..1000 (the blast at 1000), or -1 while it lies idle.
func mine_fuse(k: int) -> int:
	var m := _w.mines
	return -1 if m.fuse[k] < 0 else clampi(m.fuse[k] * 1000 / maxi(1, m.fuse_total[k]), 0, 1000)


## 0 while fighting, 1 when the last wave is cleared (or the run's last portal taken), 2 when the player is dead, 3 when
## the portal of a floor before the last was taken (the app loads the next floor). the Ascension portal
##  goes on to the final arena (3) when the run has a final boss; the final arena's outcome is 1 once its last body
## fell.
func outcome() -> int:
	if _w.final_fight != null and _w.final_fight.won and _w.boss_flow != null:
		return 1
	if _w.boss_flow != null and _w.boss_flow.exited():
		if _w.boss_flow.ascension:  # The Loop device or the final boss go on; no final boss: won
			return 3 if Ascension.looped(_w) or _w.boss_flow.final_next else 1
		return 1 if _w.floor_index >= _w.floor_count else 3
	if _w.player_dead():
		return 2
	return 1 if _w.cleared else 0


## The portal on this floor leads to another floor the app loads (outcome() turns 3 once the hero
## is through it), not to the run's end: the loading cover closes only then.
func portal_loads() -> bool:
	if _w.boss_flow == null:
		return false
	if _w.boss_flow.ascension:
		return Ascension.looped(_w) or _w.boss_flow.final_next
	return _w.floor_index < _w.floor_count


func wave_number() -> int:
	return _w.wave_index + 1


func wave_count() -> int:
	return _w.encounter.waves.size() if _w.encounter != null else 0


func enemies_alive() -> int:
	return WaveDirector.enemies_alive(_w)


## The kind that killed the player (-1 if unknown) and the hit's SimEvent tags.
func killer_kind() -> int:
	return _w.killer_kind


func killer_tags() -> int:
	return _w.killer_tags


func player_hp() -> int:
	return _w.actors.hp[0]


func player_max_hp() -> int:
	return _w.actors.max_hp[0]


func freeze_ticks() -> int:
	return _w.freeze_ticks


## Borrow for the duration of a view sync only. Never write these columns or carry them across a tick.
## The look column is sparse until the first fireball. A missing row means an ordinary shot.
func projectile_ids_column() -> PackedInt32Array:
	return _w.projectiles.ids


func projectile_bounce_column() -> PackedInt32Array:
	return _w.projectiles.bounce_tick


func projectile_team_column() -> PackedInt32Array:
	return _w.projectiles.team


func projectile_look_column() -> PackedStringArray:
	return _w.projectiles.look


func projectile_pos_x_column() -> PackedFloat32Array:
	return _w.projectiles.pos_x


func projectile_pos_y_column() -> PackedFloat32Array:
	return _w.projectiles.pos_y


func projectile_vel_x_column() -> PackedFloat32Array:
	return _w.projectiles.vel_x


func projectile_vel_y_column() -> PackedFloat32Array:
	return _w.projectiles.vel_y


func projectile_radius_column() -> PackedFloat32Array:
	return _w.projectiles.radius


func projectile_count() -> int:
	return _w.projectiles.size()


func projectile_pos(i: int) -> Vector2:
	return Vector2(_w.projectiles.pos_x[i], _w.projectiles.pos_y[i])


func projectile_vel(i: int) -> Vector2:
	return Vector2(_w.projectiles.vel_x[i], _w.projectiles.vel_y[i])


func projectile_owner_id(i: int) -> int:
	return _w.projectiles.owner[i]


func projectile_id(i: int) -> int:
	return _w.projectiles.ids[i]


## Projectile i's fireball look key (BulletPatterns; "" = a plain shot, drawn by ActorViews).
func projectile_look(i: int) -> String:
	return _w.projectiles.look_of(i)


func wall_count() -> int:
	return _w.walls.size()


func wall(i: int) -> Obb:
	return _w.walls[i]


func last_event_seq() -> int:
	return _w.last_event_seq()


func events_since(after_seq: int) -> Array[SimEvent]:
	return _w.events_since(after_seq)


func snapshot() -> Dictionary:
	return _w.snapshot()


func state_hash() -> String:
	return _w.state_hash()


## Active floor time. Unlike tick(), this waits while player choices pause gameplay.
func run_ticks() -> int:
	return _w.run_ticks


## Run time in seconds (counts while the player lives; 0 without a spawn director).
func run_seconds() -> float:
	return float(_w.run_ticks) / SimTick.TICKS_PER_SECOND


## The spawn director's danger tier (0 without one; the difficulty curve's when the floor has one).
func tier() -> int:
	return _w.spawner.danger_tier(_w.run_ticks) if _w.spawner != null else 0


## The floor's catch-up m on its enemies, per mille (1000 = ×1;
## also 1000 without the catch-up table). Read only; the HUD's depths tag and the pause line show it.
func catch_up_permille() -> int:
	return _w.catch_up.enemy if _w.catch_up_table != null else 1000


# --- The intensity director ---------------------------------------------------------------
## True when the floor's ordinary spawning has the intensity director. The player is never shown it (owner: "for now
## nothing, quietness, the enemies are the real indicator"); the dev panel (F10's Tools page) reads it.
func has_intensity() -> bool:
	return Intensity.table(_w) != null


## The hidden intensity, 0..1000 (0 without the director).
func intensity() -> int:
	return _w.intensity.level / 1000 if has_intensity() else 0


## The director's state (IntensityState.Mode: BUILD_UP 0, PEAK 1, PULL_BACK 2, QUIET 3; BUILD_UP without it).
func intensity_mode() -> int:
	return _w.intensity.mode if has_intensity() else IntensityState.Mode.BUILD_UP


## Ticks left in the PEAK, PULL_BACK or QUIET timer (0 in BUILD_UP or without the director).
func intensity_timer() -> int:
	return maxi(0, _w.intensity.timer) if has_intensity() else 0


## How the director reads the hero now (IntensityState.Standing; BETWEEN without it).
func intensity_standing() -> int:
	return _w.intensity.standing if has_intensity() else IntensityState.Standing.BETWEEN


## The optional regional preference for this cycle, before any individual pack roll.
func intensity_style() -> int:
	return _w.intensity.style if has_intensity() else RegionalPressure.Style.NONE


## Secondary intensity spent and the allowance for this rise, in whole points.
func intensity_extra() -> Vector2i:
	var t := Intensity.table(_w)
	if t == null:
		return Vector2i.ZERO
	return Vector2i(_w.intensity.secondary_gain / 1000, t.secondary_limit / 1000)


## Ticks of the crowded return left after Quiet.
func intensity_refill_ticks() -> int:
	return _w.intensity.refill_left if has_intensity() else 0


# --- Difficulty curve (v0.4.0 TU, owner D1–D3) ------------------------------------------------------------------
## True when the floor's spawning follows a difficulty curve.
func has_curve() -> bool:
	return _w.spawner != null and _w.spawner.curve != null


## The curve's phase now (0 = the calm minute; 0 without a curve).
func phase() -> int:
	return _w.spawner.curve.phase_at(_w.run_ticks) if has_curve() else 0


func phase_count() -> int:
	return _w.spawner.curve.phase_count() if has_curve() else 0


## The locale key naming the phase now (empty without a curve).
func phase_name_key() -> StringName:
	return _w.spawner.curve.name_keys[phase()] if has_curve() else &""


## Seconds until the next phase begins (0 at the peak or without a curve).
func phase_seconds_left() -> float:
	if not has_curve():
		return 0.0
	return float(_w.spawner.curve.ticks_to_next(_w.run_ticks)) / SimTick.TICKS_PER_SECOND


## Enemy kinds this floor shows for the first time in the run (ActorStore.Kind).
func new_kinds() -> PackedInt32Array:
	return _w.spawner.curve.new_kinds if has_curve() else PackedInt32Array()


## Where the heal orbs lie, in drop order, and their ids.
func heal_orbs() -> PackedVector2Array:
	var out := PackedVector2Array()
	for k in _w.orbs.size():
		out.append(_w.orbs.pos(k))
	return out


func heal_orb_ids() -> PackedInt32Array:
	return _w.orbs.ids


## Kill shards lying on the floor, in drop order: where, their sequence numbers
## (stable while a drop lies) and the shards each holds; and the hero's reach for them (pickup range included).
func shard_drops() -> PackedVector2Array:
	var out := PackedVector2Array()
	for k in _w.shard_drops.size():
		out.append(_w.shard_drops.pos(k))
	return out


## The objective markers (World.objectives), each {"reason": StringName, "pos": Vector2
## on the sim plane, "entity": the followed actor's id or -1}. A followed actor that is gone or dead is left out.
func objectives() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var o := _w.objectives
	for k in o.size():
		var id := o.entity[k]
		var at := o.pos(k)
		if id != ObjectiveMarkers.NO_ENTITY:
			var i := _w.actors.index_of(id)
			if i < 0 or _w.actors.hp[i] <= 0:
				continue
			at = _w.actors.pos(i)
		out.append({"reason": o.reason_at(k), "pos": at, "entity": id})
	return out


func shard_drop_seqs() -> PackedInt32Array:
	return _w.shard_drops.seqs


func shard_drop_amounts() -> PackedInt32Array:
	return _w.shard_drops.amounts


## True while a living enemy of `kind` is on the floor.
func kind_alive(kind: int) -> bool:
	var a := _w.actors
	for i in range(1, a.size()):
		if a.kinds[i] == kind and a.dead[i] == 0:
			return true
	return false


## The name keys of the enemy duos that appeared on this floor, in first-seen order.
func pairing_names() -> Array[StringName]:
	var out: Array[StringName] = []
	if _w.spawner == null or _w.spawner.pairings == null:
		return out
	for r in _w.pairs_seen:
		out.append(_w.spawner.pairings.name_keys[r])
	return out


## The enemy kinds (lead and partner) of the `i`-th duo of pairing_names().
func pairing_kinds(i: int) -> PackedInt32Array:
	if _w.spawner == null or _w.spawner.pairings == null or i >= _w.pairs_seen.size():
		return PackedInt32Array()
	var r := _w.pairs_seen[i]
	return PackedInt32Array([_w.spawner.pairings.lead[r], _w.spawner.pairings.partner[r]])


## Compiled contact radii, with the same float precision as the live actor column.
## Allows views to prepare shared ground rings before a new enemy size first spawns.
func enemy_contact_radii(kinds: Array[int]) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for kind in kinds:
		var table := _w.enemy_table(kind)
		if table != null and not out.has(table.radius_m):
			out.append(table.radius_m)
	return out


## The locale key of enemy kind `kind`'s name (empty when it has no table).
func enemy_name_key(kind: int) -> StringName:
	var t := _w.enemy_table(kind)
	return t.name_key if t != null else &""


## Enemies killed this run.
func kills() -> int:
	return _w.kills


# --- Items ---------------------------------------------------------------------------------------
## Owned items in pickup order, as indices into the item tables (item_kind / item_name_key read them).
func items_owned() -> PackedInt32Array:
	if _w.fusions.is_empty():
		return _w.items_owned
	var visible := PackedInt32Array()
	for code in _w.items_owned:
		if not Fusions.embedded(_w, code):
			visible.append(code)
	return visible


func item_count() -> int:
	return _w.items_owned.size() - _w.fusions.size() / Fusions.STRIDE


func has_item_kind(kind: int) -> bool:
	return _w.item_mods.has(kind)


func item_kind(item_index: int) -> int:
	return _w.item_tables[item_index].kind


func item_id(item_index: int) -> StringName:
	var at := Fusions.primary_at(_w, item_index)
	return FusionRecipes.id(_w.fusions[at]) if at >= 0 else _w.item_tables[item_index].id


## Locale keys (tr() them in the view).
func item_name_key(item_index: int) -> StringName:
	var at := Fusions.primary_at(_w, item_index)
	if at >= 0:
		return FusionRecipes.key(_w.fusions[at])
	return Offers.item_keys(_w, _w.item_tables[item_index])[0]  # T4's face per weapon


func pickup_count() -> int:
	return _w.pickups.size()


func pickup_pos(i: int) -> Vector2:
	return _w.pickups.pos(i)


## The item index a pickup holds.
func pickup_item(i: int) -> int:
	return _w.pickups.item[i]


func pickup_id(i: int) -> int:
	return _w.pickups.ids[i]


## Walking within this distance of a pickup takes it.
func pickup_radius_m() -> float:
	return _w.tuning.pickup_radius_m


## Ember Edge burn stacks on actor i (0 = not burning).
func burn_stacks(actor_i: int) -> int:
	return _w.actors.burn_stacks[actor_i]


## The reach of combo step `step` (-1 = the current one) with Long Edge applied: the same number PlayerKit hits
## with (EI-07).
func swing_reach_m(step: int = -1) -> float:
	return ItemEffects.swing_reach_m(_w, _step_index(step))


## Overcharge: a press now would start the charged swing (the finisher, with the four-slash combo).
func overcharge_ready() -> bool:
	return ItemEffects.overcharge_ready(_w)


## Overcharge: the current swing is the charged one.
func swing_overcharged() -> bool:
	return _w.swing_t > 0 and _w.swing_overcharged


## The tick the last Overcharge shockwave fired (-1 = never), and its radius.
func overcharge_tick() -> int:
	return _w.overcharge_tick


func shockwave_radius_m() -> float:
	return Modifiers.nth_burst_radius_m(_w)


## Twin Arc: an echo swing's angle and step, and the tick the last echo swung (-1 = never). The echo
## uses swing_shape(echo_step()) with this angle.
func echo_angle() -> int:
	return _w.echo_angle


func echo_step() -> int:
	return _w.echo_step


func echo_tick() -> int:
	return _w.echo_tick


## Kinetic Dash: the tick a dash last hit an enemy (-1 = never).
func dash_hit_tick() -> int:
	return _w.dash_hit_tick


## Ricochet Core: the tick of a projectile's last wall bounce (-1 = none).
func projectile_bounce_tick(i: int) -> int:
	return _w.projectiles.bounce_tick[i]


## The ids of the build's compiled attacks (the combo steps, the bolt, the Skill), and one attack's final
## spec as plain data (AttackSpec.read: form, tags, modifiers, sizes, damage, statuses, elements, behaviour, hooks
## with their children), {} for an unknown id. AttackView draws the weapon attacks from it.
func attack_ids() -> PackedStringArray:
	return Modifiers.book(_w).order.duplicate()


func attack_spec(id: StringName) -> Dictionary:
	var s := Modifiers.book(_w).spec(id)
	return s.read() if s != null else {}


## The spec id of combo step `step` (-1 = the current swing's).
func step_attack_id(step: int = -1) -> StringName:
	return Modifiers.step_id(_step_index(step))


## What the M-list's modifiers do that no attack spec shows (ModifierOverlays draws it): Aether Shell's
## barrier is up ("shell"; "shell_tick" the last hit it absorbed, -1 = none), Ascension's next attack is charged
## ("charged"), the dash is intangible now ("phase", Phase Dash), the poisoned enemies' positions ("poisoned"), and
## where a queued launch waits ("queued": Long Shadow's afterimage, Twin Cast's repeat).
func modifier_marks() -> Dictionary:
	var poisoned := PackedVector2Array()
	var a := _w.actors
	for i in range(1, a.size()):
		if a.dead[i] == 0 and i < a.poison_stacks.size() and a.poison_stacks[i] > 0:
			poisoned.append(a.pos(i))
	return {
		"shell": ModifierRuntime.shell_up(_w),
		"shell_tick": _w.mx.shell_tick,
		"charged": ModifierRuntime.charged(_w),
		"phase": _w.is_dashing() and ModifierRuntime.intangible(_w),
		"poisoned": poisoned,
		"queued": _w.mx.q_pos.duplicate(),
	}


## The Blade pool's marks for the views (BladeForms.read: ghost slashes, fissure cracks and eruptions,
## cut shots, a counter, the orbiting blades).
func blade_forms() -> Dictionary:
	return BladeForms.read(_w)


## The wand's small spells cast lately, oldest first (WandCasts.read: tick, key, pos, angle in 1/4096
## turns, cast: a trigger's child spell). AttackFormView draws each once.
func wand_casts() -> Array[Dictionary]:
	return WandCasts.read(_w)


## How the current swing's cards change the swing itself, for the blade and the hero's pose
## (BladeForms.swing_read: weight, rate, lunge, knockback, parry).
func blade_swing() -> Dictionary:
	return BladeForms.swing_read(_w)


## The compiled build's digest (Modifiers: hashed once the build has a modifier); views key caches on it.
func attack_digest() -> String:
	return Modifiers.book(_w).digest


## The final spec an AttackBook key names (a root's id, a hook child's "<parent key>/<n>"; MX2), as
## plain data ({} for "" or a key the current build doesn't have). AttackFormView draws the live attacks from it.
func attack_spec_at(key: String) -> Dictionary:
	if key == "":
		return {}
	var s := Modifiers.book(_w).find(key)
	return s.read() if s != null else {}


## The spec key player projectile i runs ("" = none: an enemy's, or one from before MX2).
func projectile_spec_key(i: int) -> String:
	var keys := _w.projectiles.spec_key
	return keys[i] if i < keys.size() else ""


## Projectile `i`'s radius (a charged shot is bigger than its spec, G13), and how far the Gun's shot in
## the barrel has charged (0..1; 0 when the Gun doesn't charge: GunForms).
func projectile_radius(i: int) -> float:
	return _w.projectiles.radius[i]


func gun_charge() -> float:
	return GunForms.charge_fraction(_w)


## The spec keys of the bombs in flight and of the patches, parallel to ability_fx()["bomb_pos"] and
## element_fx()["fire_pos"] ("" = one without a spec: Napalm Drone's patches).
func bomb_spec_keys() -> PackedStringArray:
	return _padded(_w.ab.bomb_spec, _w.ab.bomb_pos.size())


func fire_spec_keys() -> PackedStringArray:
	return _padded(_w.ab.fire_spec, _w.ab.fire_pos.size())


## The RING form's live rings: {key, pos, radius (full), start, end} (the radius now grows linearly from
## start to end, ModifierAbilities.ring_radius). a travelling ring (pulses > 0) also gives where it left
## (from), its velocity per tick, its orbit and orbit angle, and "pos" is its centre this tick; ring_place puts it at
## any moment between ticks.
func rings_live() -> Array[Dictionary]:
	var st := _w.ab
	var out: Array[Dictionary] = []
	for k in st.ring_pos.size():
		var moving := k < st.ring_pulse.size() and st.ring_pulse[k] > 0
		(
			out
			. append(
				{
					"key": st.ring_spec[k] if k < st.ring_spec.size() else "",
					"pos": ModifierAbilities.ring_centre(_w, k, _w.tick),
					"from": st.ring_pos[k],
					"radius": st.ring_r[k],
					"start": st.ring_start[k],
					"end": st.ring_end[k],
					"pulses": st.ring_pulse[k] if moving else 0,
					"vel": st.ring_vel[k] if moving else Vector2.ZERO,
					"orb": st.ring_orb[k] if moving else 0.0,
					"orb_a": st.ring_orb_a[k] if moving else 0,
					"curve": st.ring_curve[k] if k < st.ring_curve.size() else 0,
				}
			)
		)
		if moving and k < st.ring_root.size():
			var meta := KeeperRings.get_ring(_w, k)
			if not meta.is_empty():
				var row := out[-1]
				row.current_radius = ModifierAbilities.ring_radius(_w, k, _w.tick)
				row.root = st.ring_root[k]
				row.returning = meta.returning
				row.size = meta.size
	return out


## A travelling ring of rings_live() at moment `t` (ticks, fractional): [centre, radius], by the sim's own
## formulas (ModifierAbilities.travel_centre and travel_radius), so the ring drawn is the ring that hits.
static func ring_place(r: Dictionary, t: float) -> Array:
	if r.has("current_radius"):
		return [r.pos, r.current_radius]
	var age := t - float(r["start"])
	var life := int(r["end"]) - int(r["start"])
	return [
		ModifierAbilities.travel_centre(
			r["from"], r["vel"], float(r["orb"]), int(r["orb_a"]), age, int(r.get("curve", 0))
		),
		ModifierAbilities.travel_radius(float(r["radius"]), int(r["pulses"]), life, age),
	]


static func _padded(keys: PackedStringArray, n: int) -> PackedStringArray:
	var out := keys.duplicate()
	out.resize(n)
	return out


## Ticks between bolts while shooting (Rapid Coil applied).
func shot_period_ticks() -> int:
	return ItemEffects.shot_period_ticks(_w)


## The generated floor, for the stage and the gate (PLAN v0.2.0 F). False in the arena and kernel scenarios.
func has_floor() -> bool:
	return _w.floor_layout != null


## The floor has the run's gate (its boss flow; the Playground's room has a floor and no gate).
func has_gate() -> bool:
	return (
		_w.floor_layout != null
		and _w.boss_flow != null
		and _w.final_fight == null  # Not the arena
		and _w.approach == null
	)  # Nor its approach


func floor_bounds() -> Rect2:
	return _w.floor_layout.bounds if _w.floor_layout != null else Rect2()


## Room interiors of the generated floor (wall face to wall face), for the stage's ground.
func floor_room_count() -> int:
	return _w.floor_layout.rooms.size() if _w.floor_layout != null else 0


func floor_room(i: int) -> Rect2:
	return _w.floor_layout.rooms[i]


func portal_pos() -> Vector2:
	return _w.floor_layout.portal_pos if _w.floor_layout != null else Vector2.ZERO


func portal_angle() -> int:
	return _w.floor_layout.portal_angle if _w.floor_layout != null else 0


## True while the player stands in the clear square in front of the sealed gate.
func at_gate() -> bool:
	return _w.floor_layout != null and _w.floor_layout.portal_front().has_point(_w.player_pos())


## The kit piece a themed room's wall i is drawn with (&"" for any other wall). Presentation only.
func wall_piece(i: int) -> StringName:
	var f := _w.floor_layout
	if f == null or i < f.slab_first or i >= _w.walls.size():
		return &""
	return f.piece_tag(_w.walls[i])


## A designed room's blocker's drawn height (m; 0 = the kit's own), or -1.0 for any other wall (the biome's
## swap rules apply to a designed room's pieces). Presentation only.
func wall_layout_height(i: int) -> float:
	var f := _w.floor_layout
	if f == null or i < f.slab_first or i >= _w.walls.size():
		return -1.0
	return f.piece_height(_w.walls[i])


## The designed rooms' drawn-only pieces (presentation only).
func layout_prop_count() -> int:
	return _w.floor_layout.layout_props.size() if _w.floor_layout != null else 0


## Prop i: {"piece": StringName, "pos": Vector2, "angle": int (1/4096), "size": Vector2 (m), "height": float (m; 0 =
## the kit's own), "wall": the wall index it stands on (-1: decoration on open floor; -2: its blocker is gone, so it
## isn't drawn), "lift": its base height (m; v0.11.0 O15, a lintel; 0 on the ground), "legs": the wall indices of the
## legs it is drawn whole over (an arch, RoomPurposes; empty for any other prop; "wall" is the first)}.
func layout_prop(i: int) -> Dictionary:
	var f := _w.floor_layout
	var p: Array = f.layout_props[i]
	var wall := -1
	var legs := PackedInt32Array()
	var key: String = p[5]
	if not key.is_empty():
		if _layout_wall_index.is_empty():
			for k in range(f.slab_first, _w.walls.size()):
				_layout_wall_index[FloorLayout.piece_key(_w.walls[k])] = k
		var keys := key.split(RoomPurposes.LEG_SEP)
		for k in keys:
			var at := int(_layout_wall_index.get(k, -2))
			if wall == -1 or at == -2:  # The first leg's, or -2 when any of them is gone
				wall = at
			if keys.size() > 1:
				legs.append(at)
	var lift: float = p[6] if p.size() > 6 else 0.0  # A lintel's base height
	return {
		"piece": p[0],
		"pos": p[1],
		"angle": p[2],
		"size": p[3],
		"height": p[4],
		"wall": wall,
		"lift": lift,
		"legs": legs
	}


## The room's purpose (RoomPurposeTable id; &"" for none). Presentation only.
func floor_room_purpose(room: int) -> StringName:
	return _w.floor_layout.purpose_of(room) if _w.floor_layout != null else &""


## The purpose rooms' interiors (their palettes already name each biome's pieces, so the dresser draws
## them as named). Presentation only.
func floor_purpose_rects() -> Array:
	var out: Array = []
	var f := _w.floor_layout
	if f != null:
		for room in f.purpose_rooms():
			out.append(f.rooms[room])
	return out


## The room's designed layout id (&"" for a rule-built room). For tools and shots.
func floor_room_layout(room: int) -> StringName:
	return _w.floor_layout.layout_of(room) if _w.floor_layout != null else &""


## What a wall is, for drawing it: 0 a structural wall (the room edges and partitions), 1 a cover slab, 2 not drawn
## (the gate's footprint, which the gate itself shows). Without a floor: the first 4 walls are edges.
func wall_class(i: int) -> int:
	var f := _w.floor_layout
	if f == null:
		return 0 if i < 4 else 1
	if i < f.slab_first:
		return 0
	return 1 if i < f.walls.size() else 2


# --- Items, the second eight ---------------------------------------------------------------------
## Vampiric Core: the tick it last healed (-1 = never), and HP it can still heal in the current cap window.
func heal_tick() -> int:
	return _w.heal_tick


func heal_cap_left() -> int:
	return ItemProcs.heal_cap_left(_w)


## Static Chain: the tick of the last jump (-1 = never), its ends, and whether the next landed bolt chains.
func chain_tick() -> int:
	return _w.chain_tick


func chain_from() -> Vector2:
	return _w.chain_from


func chain_to() -> Vector2:
	return _w.chain_to


func chain_ready() -> bool:
	return ItemProcs.chain_ready(_w)


## Momentum: an empowered swing is waiting, and the current swing is empowered.
func momentum_ready() -> bool:
	return _w.momentum_t > 0


func swing_momentum() -> bool:
	return _w.swing_t > 0 and _w.swing_momentum


## Frost Core: actor i is slowed.
func actor_slowed(i: int) -> bool:
	return _w.actors.slow_t[i] > 0


## Thorn Mantle: the tick the last ring was released (-1 = never).
func thorn_tick() -> int:
	return _w.thorn_tick


## Executioner: actor i is below the threshold, so your hits on it deal extra (false without the item).
func in_execute_range(i: int) -> bool:
	return ItemProcs.in_execute_range(_w, i)


## Swift Feet: the player's top speed in metres per second.
func move_speed_mps() -> float:
	return ItemProcs.move_speed(_w) * SimTick.TICKS_PER_SECOND


## Phase Strike: the tick it last discharged (-1 = never), and its ring's radius.
func phase_tick() -> int:
	return _w.phase_tick


func phase_radius_m() -> float:
	return _w.item_mods.phase_radius_m


# --- Run flow -----------------------------------------------------------------------------------


## This floor's number in the run (1-based) and the run's floor count.
func floor_index() -> int:
	return _w.floor_index


func floor_count() -> int:
	return _w.floor_count


func challenge_id() -> StringName:
	return _w.challenge_id


func challenge_signs() -> Dictionary:
	return ChallengeCombat.read(_w)


func challenge_swap() -> bool:
	return _w.swap_code >= 0 and ChallengeRules.power_swap(_w, _w.swap_code)


func challenge_reserved_slot() -> int:
	return ChallengeRules.form_slot(_w) if _w.challenge_id == &"three_of_a_kind" else -1


func challenge_open() -> bool:
	return not _w.challenge_offer.is_empty() or challenge_swap()


func challenge_choices() -> PackedInt32Array:
	if not challenge_swap():
		return _w.challenge_offer.duplicate()
	var codes := PackedInt32Array()
	for k in ChallengeRules.powers(_w):
		codes.append(Offers.power_code(k))
	return codes


func challenge_draft(keep: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if _w.challenge_id != &"inheritance" or not _w.challenge_offer.has(keep):
		return out
	var counts := ChallengeLoadout.draft(_w, Offers.power_of(keep))
	for k in counts.size():
		if counts[k] > 0 and k != Offers.power_of(keep):
			out.append({"name": RunPowers.info(_w, k)["name_key"], "level": counts[k]})
	return out


func challenge_power_info(code: int) -> Dictionary:
	var k := Offers.power_of(code)
	var info := RunPowers.info(_w, k)
	var rank := (
		ChallengeRules.BORROWED_RANK
		if _w.challenge_id == &"borrowed_power"
		else RunPowers.copies(_w, k)
	)
	info.level = rank
	info.amount = RunPowers.UNIT[k] * rank
	return info


## The run's loop (1 until the first Ascend) and its floor counted across loops.
func loop() -> int:
	return _w.loop


## The loop rules on this floor (LoopRules.POOL ids, in the order drawn; none on loop 1).
func loop_rules() -> Array[StringName]:
	var out: Array[StringName] = []
	for k in _w.loop_rules:
		if k >= 0 and k < LoopRules.POOL.size():
			out.append(LoopRules.POOL[k])
	return out


## A loop's Constellation pick is open (the world waits for it), its ids, and the held ones in pick
## order (Constellations; their names: Constellations.name_key, desc_key; their art: card_id).
func constellation_open() -> bool:
	return Constellations.open(_w)


func constellation_offer() -> PackedInt32Array:
	return _w.constellation_offer.duplicate()


func constellations() -> PackedInt32Array:
	return _w.constellations.duplicate()


## Starfall's star is Meteor now (Starfall held, Fire at Lv 3; the Codex's Meteor entry).
func meteor_on() -> bool:
	return Starfall.meteor_on(_w)


static func constellation_name_key(id: int) -> String:
	return Constellations.name_key(id)


static func constellation_desc_key(id: int) -> String:
	return Constellations.desc_key(id)


static func constellation_card_id(id: int) -> StringName:
	return Constellations.card_id(id)


func run_floor() -> int:
	return _w.run_floor_index()


## This floor's gate is the Ascension portal (the loop's last floor of a run).
func ascension_floor() -> bool:
	return _w.boss_flow != null and _w.boss_flow.ascension


## The device taken: ASCEND_NONE, ASCEND_PORTAL or ASCEND_LOOP.
func ascension_choice() -> int:
	return _w.boss_flow.ascend_choice if _w.boss_flow != null else ASCEND_NONE


## The Loop device beside the Ascension portal (a loop's last floor): whether it stands, its
## centre, the way it faces and the radius that takes the hero (it opens with the portal: portal_active).
func has_loop_device() -> bool:
	return Ascension.can_loop(_w)


## A negative tick returns movement and camera control to the player.
func reveal_tick() -> int:
	return _w.boss_flow.reveal_tick if ascension_floor() else -1


func reveal_length() -> int:
	return Ascension.length_ticks(has_loop_device())


func loop_device_active() -> bool:
	return (
		has_loop_device()
		and _w.boss_flow.portal_active()
		and (reveal_tick() < 0 or reveal_tick() >= Ascension.LOOP_AT)
	)


func loop_device_pos() -> Vector2:
	return _w.floor_layout.loop_pos if _w.floor_layout != null else Vector2.ZERO


func loop_device_angle() -> int:
	return _w.floor_layout.loop_angle if _w.floor_layout != null else 0


func loop_device_radius() -> float:
	return Ascension.LOOP_RADIUS_M


## The Void shots in flight (VoidShots.read: id, pos, dir, aura, pull radius, root), and the
## enemies their pull leans now (VoidShots.leans: actor id -> the way it is drawn, m a tick).
func void_shots() -> Array[Dictionary]:
	return VoidShots.read(_w)


func void_leans() -> Dictionary:
	return VoidShots.leans(_w)


## The remnants alive and Dodge Imprint's standing point (Remnants.read: {remnants: [{uid,
## kind, card, activate, a, b, dir, age, life, count, target}], imprint, imprint_at}).
func remnants() -> Dictionary:
	return Remnants.read(_w)


## The radius (m) of the cast card `card`'s remnant releases (the view's flash; 0 without one).
func remnant_cast_radius(card: StringName) -> float:
	return Remnants.cast_radius(_w, card)


func has_boss_room() -> bool:
	return _w.floor_layout != null and _w.floor_layout.boss_room >= 0 and _w.boss_flow != null


func pillar_rooms() -> PackedInt32Array:
	return _w.floor_layout.pillar_rooms if has_boss_room() else PackedInt32Array()


func pillar_charge(i: int) -> float:
	return float(_w.boss_flow.pillar_ticks[i]) / VoidPillars.CHARGE_TICKS


func pillars_lit() -> int:
	return _w.boss_flow.pillar_ticks.count(VoidPillars.CHARGE_TICKS) if has_boss_room() else 0


func pillar_pan() -> bool:
	return has_boss_room() and _w.boss_flow.pillar_pan


func boss_room() -> int:
	return _w.floor_layout.boss_room if _w.floor_layout != null else -1


## The boss door: centre on the wall line, the direction into the boss room, the gap's width, and the half
## thickness of the wall it sits in.
func boss_door_center() -> Vector2:
	return _w.floor_layout.boss_door_center


func boss_door_angle() -> int:
	return _w.floor_layout.boss_door_angle


func boss_door_width() -> float:
	return _w.floor_layout.boss_door_width


func boss_door_half_thickness() -> float:
	var o := _w.floor_layout.boss_door_wall
	return minf(o.half.x, o.half.y) if o != null else 0.4


## The door has shut behind the player (the boss fight began).
func boss_door_sealed() -> bool:
	return _w.boss_flow != null and _w.boss_flow.door_sealed()


## The door's slide before the fight from the sim, 0 (shut).. 1 (open; BossFlow.door_progress),
## or -1 when the sim doesn't drive it (a floor before BD, or once the fight began).
func boss_door_progress() -> float:
	return _w.boss_flow.door_progress(_w.tick) if _w.boss_flow != null else -1.0


## A successful press starts the musical pause. This also covers a restored
## run with the slab already down, until the player commits to the room.
func awaiting_boss_entry() -> bool:
	var flow := _w.boss_flow
	return (
		flow != null
		and flow.state == BossFlow.State.WAITING
		and (flow.door == BossFlow.Door.OPENING or flow.door == BossFlow.Door.OPEN)
	)


## How long the boss door takes to open, in ticks (the impact cue leads the touchdown).
func boss_door_open_ticks() -> int:
	return VoidPillars.door_ticks(_w.boss_flow) if has_boss_room() else BossFlow.DOOR_OPEN_TICKS


## The interact press would open the boss door now (the prompt).
func boss_door_in_reach() -> bool:
	return (
		_w.boss_flow != null
		and not _w.player_dead()
		and _w.boss_flow.door_in_reach(_w.floor_layout, player_pos())
	)


## The gate's portal is active: the boss is dead, and walking in leaves the floor.
func portal_active() -> bool:
	return (
		_w.boss_flow != null
		and _w.boss_flow.portal_active()
		and (reveal_tick() < 0 or reveal_tick() >= Ascension.PORTAL_AT)
	)


## Portal transit: 0..1 through the hero's way into the portal and through the arrival on a new floor
## (-1 when that isn't playing), the portal's centre, and whether the world holds still (input is ignored).
func portal_enter_progress() -> float:
	return _w.boss_flow.enter_progress(_w.tick) if _w.boss_flow != null else -1.0


func arrival_progress() -> float:
	return _w.boss_flow.arrive_progress() if _w.boss_flow != null else -1.0


func transit_holds() -> bool:
	return _w.boss_flow != null and _w.boss_flow.holds_world()


## The floor has a receiver, the platform the hero arrives on in the middle of its first room
## (at floor_start_pos): every run floor, Deep floors too; not the final arena or the Playground (no gate there).
func floor_receiver() -> bool:
	return has_gate()


## The arrival playing now is floor 1 of a run's (the big landing; a later floor's is the step-out).
func arrival_first() -> bool:
	return _w.run_floor_index() == 1


## Floor 1 of a run arrives on the altar (AltarStage) instead of the receiver,
## at floor_start_pos; the start hall keeps its cover and spawn spots FloorParams.start_clear_radius (3.5 m) away,
## outside the altar's 3.3 m.
func arrival_altar() -> bool:
	return floor_receiver() and arrival_first()


## The arrival's whole length in ticks (0 when the floor opens without one).
func arrival_ticks() -> int:
	return _w.boss_flow.arrive_ticks if _w.boss_flow != null else 0


## The hero is still arriving (the world holds; nothing spawns, nothing acts, the hero isn't there yet).
func arriving() -> bool:
	return _w.boss_flow != null and _w.boss_flow.arrive_left > 0


# --- Routes ---------------------------------------------------------------------------------------
## This floor's boss room has the Deep gate (a run's floor before the last), where it stands and faces.
func has_deep_portal() -> bool:
	return _w.boss_flow != null and _w.boss_flow.routes


func deep_portal_pos() -> Vector2:
	return _w.floor_layout.deep_portal_pos if _w.floor_layout != null else Vector2.ZERO


func deep_portal_angle() -> int:
	return _w.floor_layout.deep_portal_angle if _w.floor_layout != null else 0


## Gate `route` (Routes.Route) is open: the boss is dead, and no route was taken or this one was.
func gate_open(route: int) -> bool:
	return portal_active() and _w.boss_flow.gate_open(route)


## 0..1 through gate `route`'s forming after the boss died (0 while it is closed: before
## the boss died, or once the other gate was taken); the hero can walk in once it is 1 (BossFlow.PORTAL_FORM_TICKS).
func portal_form_progress(route: int) -> float:
	if ascension_floor():
		if not gate_open(route):
			return 0.0
		return (
			1.0
			if reveal_tick() < 0
			else clampf(float(reveal_tick() - Ascension.PORTAL_AT) / Ascension.HOLD, 0.0, 1.0)
		)
	return _w.boss_flow.gate_progress(_w, route) if _w.boss_flow != null else 0.0


## The route walked into on this floor (Routes.Route; -1 = none yet).
func route_taken() -> int:
	return _w.boss_flow.route_taken if _w.boss_flow != null else -1


## This floor is a Deep floor (the Deep portal was taken on the floor before).
func floor_is_deep() -> bool:
	return Routes.is_deep(_w)


## Reward i is the Deep floor's epic altar.
func reward_is_epic(i: int) -> bool:
	return Routes.is_epic_altar(_w, i) or TimedDoor.is_epic(_w, i)  # The secret room's


## Reward i is the boss's legendary altar.
func reward_is_legendary(i: int) -> bool:
	return BossReward.is_legendary(_w, i) or reward_drop_kind(i) == DROP_BOSS_CORE  # v0.6.0 CU


## The picks the floor's boss altar still gives after the one open now (0 on loop 1).
func legendary_picks_left() -> int:
	return _w.legendary_picks


## Card k of the open choice is a jackpot card (it says "Jackpot"). Replaces
## v0.6.5 WN5b's legendary_card_level: the boss's altar no longer takes a wand card to level 5.
func choice_jackpot(k: int) -> bool:
	var i := choice_reward()
	if i < 0:
		return false
	var offer := _w.rewards.offer_of(i)
	return k >= 0 and k < offer.size() and LootPacing.is_jackpot(_w, _w.rewards.ids[i], offer[k])


## Reward i's drop kind (DROP_*), or -1 when it isn't a drop.
func reward_drop_kind(i: int) -> int:
	return CoreTheft.drop_kind(_w, _w.rewards.ids[i])


## The card a drop holds (an Offers code for card_info), or -1 when it holds none.
func reward_drop_card(i: int) -> int:
	var offer := _w.rewards.offer_of(i)
	return offer[0] if _w.rewards.kind[i] == REWARD_DROP and not offer.is_empty() else -1


## Reward i stands in an arena that isn't cleared (it can't be opened yet).
func reward_locked(i: int) -> bool:
	return Arenas.locked(_w, i)


## The sealed arenas (Arenas.read: active, rooms, overrun, cleared, sealed, overrun_sealed, wave, waves,
## alive, next_wave_tick, sealed_tick, clear_tick, last_cleared).
func arenas() -> Dictionary:
	return Arenas.read(_w)


## The barriers of the sealed arena now (centre and half extents, axis-aligned), for the door views.
func arena_barriers() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for o in _w.arenas.barriers:
		out.append(Rect2(o.center - o.half, o.half * 2.0))
	return out


## The gate the hero went into (the Deep gate once it was taken, else the gate): its centre and facing.
## The Loop device once it was taken.
func entered_portal_pos() -> Vector2:
	if ascension_choice() == ASCEND_LOOP:
		return loop_device_pos()
	return deep_portal_pos() if route_taken() == Routes.Route.DEEP else portal_pos()


func entered_portal_angle() -> int:
	if ascension_choice() == ASCEND_LOOP:
		return loop_device_angle()
	return deep_portal_angle() if route_taken() == Routes.Route.DEEP else portal_angle()


# --- Bosses --------------------------------------------------------------------------------------
static func is_boss_kind(kind: int) -> bool:
	return BossAi.is_boss_kind(kind)


func boss_alive() -> bool:
	return _w.boss_alive()


## The boss's actor id (0 = none, or dead; the boss contract's stand-in tracks it in World.boss_id).
func boss_id() -> int:
	return _w.boss_id


## How far p is past the boss door's line, into the boss room (negative on the host side).
func boss_door_depth(p: Vector2) -> float:
	return _w.floor_layout.boss_door_depth(p) if _w.floor_layout != null else 0.0


## Kind masks (kind -> 1), built once from the sim's own predicates, so a view asks "is any boss / elite
## here?" with one table lookup per actor instead of a chain of calls (read-only; no sim state).
static func _build_masks() -> void:
	var n: int = ActorStore.Kind.values().max() + 1
	_boss_mask.resize(n)
	_elite_mask.resize(n)
	for k in n:
		_boss_mask[k] = 1 if BossAi.is_boss_kind(k) else 0
		_elite_mask[k] = 1 if EliteAi.is_elite_kind(k) else 0


## Index by kind only. Health, death and phase can change without a roster change.
func _index_roles() -> void:
	var kinds := _w.actors.kinds
	if kinds == _indexed_kinds:
		return
	if _boss_mask.is_empty():
		_build_masks()
	_indexed_kinds = kinds.duplicate()
	_boss_rows = PackedInt32Array()
	_elite_rows = PackedInt32Array()
	for i in kinds.size():
		var kind := kinds[i]
		if _boss_mask[kind]:
			_boss_rows.append(i)
		if _elite_mask[kind]:
			_elite_rows.append(i)


## In actor order, including dying bodies. Each view filters its own states.
func boss_indices() -> PackedInt32Array:
	_index_roles()
	return _boss_rows.duplicate()


func elite_indices() -> PackedInt32Array:
	_index_roles()
	return _elite_rows.duplicate()


func any_boss() -> bool:
	_index_roles()
	return not _boss_rows.is_empty()


func any_elite() -> bool:
	_index_roles()
	return not _elite_rows.is_empty()


## True when any actor is of this kind (a native scan).
func any_kind(kind: int) -> bool:
	return _w.actors.kinds.has(kind)


## True when some actor is still an egg (a Brood Mother's, or one bursting).
func any_egg() -> bool:
	var s := _w.actors.state
	return s.has(BossSignatures.EGG) or s.has(BossSignatures.EGG_BURST)


## True when some actor could have a telegraph showing: one winding up or acting, or a Mine Layer (its mines).
func any_telegraph() -> bool:
	var a := _w.actors
	return (
		a.state.has(EnemyAi.State.WINDUP)
		or a.state.has(EnemyAi.State.ACTIVE)
		or a.kinds.has(ActorStore.Kind.MINE_LAYER)
	)


## The actors telegraph(i) can be non-empty for (winding up, acting, or a Mine Layer), ascending: every other
## actor's telegraph is {}. A view walks these instead of asking every actor; the search runs in the engine's array
## code, so a horde with few windups costs few steps.
func telegraph_indices() -> PackedInt32Array:
	var a := _w.actors
	var out := PackedInt32Array()
	_append_indices(a.state, EnemyAi.State.WINDUP, out)
	_append_indices(a.state, EnemyAi.State.ACTIVE, out)
	var i := a.kinds.find(ActorStore.Kind.MINE_LAYER)
	while i >= 0:
		if a.state[i] != EnemyAi.State.WINDUP and a.state[i] != EnemyAi.State.ACTIVE:
			out.append(i)
		i = a.kinds.find(ActorStore.Kind.MINE_LAYER, i + 1)
	out.sort()
	return out


## The actors in `state` (actor_state's raw value, not the latched one), ascending.
func indices_in_state(state: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	_append_indices(_w.actors.state, state, out)
	return out


## The actors other than the player (index 0) that carry a status any_status(i) is true for, ascending. A column
## with no stacks at all is skipped whole, so a fight without statuses costs one count per column.
func status_indices() -> PackedInt32Array:
	var a := _w.actors
	var n := a.size()
	var out := PackedInt32Array()
	var cols: Array[PackedInt32Array] = []
	for col: PackedInt32Array in [
		a.burn_stacks, a.shock_stacks, a.bleed_stacks, a.frost_stacks, a.poison_stacks, a.frozen_t
	]:
		if col.count(0) < col.size():
			cols.append(col)
	if cols.is_empty() or n < 2:
		return out
	var mark := PackedByteArray()
	mark.resize(n)
	for col in cols:
		for i in range(1, mini(n, col.size())):
			if col[i] > 0:
				mark[i] = 1
	var k := mark.find(1)
	while k >= 0:
		out.append(k)
		k = mark.find(1, k + 1)
	return out


## The actors other than the player that burn or are frozen (burn_stacks(i) > 0 or actor_frozen(i)), ascending.
func burn_or_frozen_indices() -> PackedInt32Array:
	var a := _w.actors
	var out := PackedInt32Array()
	var burn := a.burn_stacks.count(0) < a.burn_stacks.size()
	var frozen := a.frozen_t.count(0) < a.frozen_t.size()
	if not burn and not frozen:
		return out
	for i in range(1, a.size()):
		if (burn and a.burn_stacks[i] > 0) or (frozen and a.frozen_t[i] > 0):
			out.append(i)
	return out


## The actors other than the player whose kind is one of `kinds`, ascending (a view that draws a few kinds walks
## these instead of every actor).
func indices_of_kinds(kinds: Array) -> PackedInt32Array:
	var col := _w.actors.kinds
	var out := PackedInt32Array()
	for kind: int in kinds:
		var i := col.find(kind, 1)
		while i >= 0:
			out.append(i)
			i = col.find(kind, i + 1)
	if kinds.size() > 1:
		out.sort()
	return out


## The actors other than the player that carry a core (actor_core(i) is that core's card), ascending.
func core_indices() -> PackedInt32Array:
	var out := PackedInt32Array()
	for id in _w.cores.ids:
		var i := _w.actors.index_of(id)
		if i >= 1 and _w.actors.kinds[i] != KIND_HEART_OF_THE_ABYSS and not out.has(i):
			out.append(i)
	out.sort()
	return out


## Every actor's id, by index (a copy: the caller may keep it past the tick).
func actor_ids() -> PackedInt32Array:
	return _w.actors.ids.duplicate()


## Every actor's x and y on the plane, by index (copies; actor_pos(i) is Vector2(xs[i], ys[i])).
func actor_xs() -> PackedFloat32Array:
	return _w.actors.pos_x.duplicate()


func actor_ys() -> PackedFloat32Array:
	return _w.actors.pos_y.duplicate()


## Every projectile's id and place, by index (copies; projectile_pos(i) is Vector2(xs[i], ys[i])).
func projectile_ids() -> PackedInt32Array:
	return _w.projectiles.ids.duplicate()


func projectile_xs() -> PackedFloat32Array:
	return _w.projectiles.pos_x.duplicate()


func projectile_ys() -> PackedFloat32Array:
	return _w.projectiles.pos_y.duplicate()


static func _append_indices(col: PackedInt32Array, value: int, out: PackedInt32Array) -> void:
	var i := col.find(value)
	while i >= 0:
		out.append(i)
		i = col.find(value, i + 1)


## The actor index of the first live boss, or -1 (the boss bar shows it).
func boss_index() -> int:
	for i in boss_indices():
		if i > 0 and _w.actors.dead[i] == 0:
			return i
	return -1


## The boss kinds this floor's fights can bring in: the boss room's boss, the final fight's bodies (its approach's
## too) and the Twin Wardens' second body. The view draws each once behind the loading cover, so a boss's first
## frame compiles nothing.
func floor_boss_kinds() -> PackedInt32Array:
	var tables := PackedInt32Array()
	if _w.boss_flow != null:
		tables.append(_w.boss_flow.boss_index)
	if _w.final_fight != null:
		tables.append_array(_w.final_fight.tables)
	if _w.approach != null:
		tables.append_array(_w.approach.tables)
	var kinds := PackedInt32Array()
	for t in tables:
		if t >= 0 and t < _w.boss_tables.size() and not kinds.has(_w.boss_tables[t].kind):
			kinds.append(_w.boss_tables[t].kind)
	if kinds.has(KIND_TWIN_WARDEN) and not kinds.has(KIND_TWIN_WARDEN_VIOLET):
		kinds.append(KIND_TWIN_WARDEN_VIOLET)
	return kinds


## Locale key of boss i's name (tr() it in the view).
func boss_name_key(i: int) -> StringName:
	return BossAi.table_of(_w, i).name_key


## 0..1000, how far boss i's phase gate has run (0 when it isn't in one; BossGates).
func boss_gate_permille(i: int) -> int:
	return BossGates.progress(_w, i)


## The regional guardian's live counter and attack markers, empty for all other fights.
func regional_boss() -> Dictionary:
	return RegionalBoss.read(_w, boss_index())


## True while boss i is stunned by a mechanic and taking more damage.
func boss_stunned(i: int) -> bool:
	return BossQuake.stunned(_w, i) or RegionalBoss.stunned(_w, i) or BossShade.stunned(_w, i)


func boss_in_gate(i: int) -> bool:
	return _w.actors.state[i] == BossAi.GATE


## Boss i's phase (0 = the first).
func boss_phase(i: int) -> int:
	return _w.bosses.phase[BossAi.entry_of(_w, i)]


## HP thresholds (per mille of max) where boss i's later phases start, for marks on the bar.
func boss_phase_thresholds(i: int) -> PackedInt32Array:
	if _w.actors.kinds[i] == KIND_HEART_OF_THE_ABYSS:
		return PackedInt32Array()
	return BossAi.table_of(_w, i).phase_threshold


## The move of boss i's attack in progress (a MOVE_* constant), or -1.
func boss_move(i: int) -> int:
	var atk := BossAi.attack_of(_w, i)
	return atk.move if atk != null else -1


func boss_attack_id(i: int) -> StringName:
	var atk := BossAi.attack_of(_w, i)
	return atk.id if atk != null else &""


func prism_beaming(i: int) -> bool:
	return (
		actor_state(i) == STATE_ACTIVE
		and boss_move(i) == MOVE_CROSS
		and not BossPrism.in_window(_w, i)
	)


## Release/impact number on this tick of the active state, or -1 between impacts.
func boss_strike_index(i: int) -> int:
	var atk := BossAi.attack_of(_w, i)
	if atk == null or actor_state(i) != STATE_ACTIVE:
		return -1
	var st := actor_state_ticks(i)
	var gap := maxi(1, atk.mark_gap_ticks)
	var strike := 0 if st == 0 else -1
	match atk.move:
		MOVE_PATTERN:
			return maxi(
				BulletPatterns.wave_at(atk.pattern, st),
				BulletPatterns.cross_wave_at(atk.pattern, st)
			)
		MOVE_CROWN_RECALL:
			if st == CrownRecall.recall_tick(atk):
				strike = 1
		MOVE_LEAP:
			return 0 if st == atk.active_ticks - 1 else -1
		MOVE_LANCES:
			return _lance_striking(atk, st)
		MOVE_COMBO, MOVE_MARKS, MOVE_ROW_LANES, MOVE_GRID, MOVE_SPIKE_BURST, MOVE_SPIKE_CHASE:
			var strikes := atk.count
			if atk.move == MOVE_COMBO:
				strikes += 1
			elif atk.move == MOVE_GRID:
				strikes = atk.volleys
			elif atk.move == MOVE_SPIKE_BURST or atk.move == MOVE_SPIKE_CHASE:
				strikes = atk.steps
			return st / gap if st % gap == 0 and st / gap < strikes else -1
	return strike


## The turn is a warning between the two releases. It deals no damage.
func crown_turns_now(i: int) -> bool:
	var atk := BossAi.attack_of(_w, i)
	return (
		atk != null
		and atk.move == MOVE_CROWN_RECALL
		and actor_state(i) == STATE_ACTIVE
		and actor_state_ticks(i) == CrownRecall.recall_tick(atk) - atk.gap_ticks
	)


func _lance_striking(atk: BossAttackTable, st: int) -> int:
	for k in atk.count:
		if st == BossPrismLast.strike_tick(atk, k):
			return k
	return -1


func boss_combo_final(i: int) -> bool:
	var atk := BossAi.attack_of(_w, i)
	return (
		atk != null
		and atk.move == MOVE_COMBO
		and actor_state_ticks(i) == atk.count * atk.mark_gap_ticks
	)


## The timing of boss i's attack in progress, for its animation clip (the strike pose lands on the first
## active tick): Vector4i(windup ticks, active ticks, recover ticks, the ticks between strikes when it strikes more
## than once (a `marks` or `row_lanes` attack's later markers), else 0); Vector4i.ZERO with no attack.
func boss_attack_ticks(i: int) -> Vector4i:
	var atk := BossAi.attack_of(_w, i)
	if atk == null:
		return Vector4i.ZERO
	var gap := atk.mark_gap_ticks if atk.count > 1 and BossDodge.is_marker_move(atk.move) else 0
	if atk.move == MOVE_COMBO:  # A swing per gap, then the slam
		gap = atk.mark_gap_ticks
	return Vector4i(atk.windup_ticks, atk.active_ticks, atk.recover_ticks, gap)


## Ticks into boss i's current state, for its animation.
func actor_state_ticks(i: int) -> int:
	return _w.actors.state_t[i]


## Boss i is underground (a burrow): the view hides its body.
func boss_hidden(i: int) -> bool:
	return BossAi.hidden(_w, i)


## Boss i is mid-leap: [true, progress 0..1] while airborne, else [false, 0].
func boss_leap(i: int) -> Array:
	var atk := BossAi.attack_of(_w, i)
	if (
		atk == null
		or atk.move != BossAttackTable.Move.LEAP
		or _w.actors.state[i] != EnemyAi.State.ACTIVE
	):
		return [false, 0.0]
	return [true, clampf(float(_w.actors.state_t[i] + 1) / atk.active_ticks, 0.0, 1.0)]


## How far (m from where lane k starts at the boss's edge) boss i's shot down its lanes has run by this tick: the far
## end of the slice the hit is resolved from (BossAi.lane_slice), the whole lane once past its end; -1 while boss i
## is not striking down lanes. For the Siege Engine's rail streak, laid down behind the shot.
func boss_lane_front(i: int, k: int) -> float:
	var atk := BossAi.attack_of(_w, i)
	if atk == null or atk.move != MOVE_LANES or _w.actors.state[i] != EnemyAi.State.ACTIVE:
		return -1.0
	var whole := BossAi.lane_of(_w, i, k)
	var s := BossAi.lane_slice(_w, i, k, _w.actors.state_t[i])
	if s == null:
		return whole.half.x * 2.0
	var start := whole.center - whole.axis_u * whole.half.x
	return (s.center + s.axis_u * s.half.x - start).length()


## Boss i is shielded now (its signature pattern runs): the
## player's hits spark off it. For the shell view and the avatars' shield pose.
func boss_shielded(i: int) -> bool:
	return BossDodge.shielded(_w, i)


## v0.8.0 N4 (owner O56: "if your boss has a shield you have to break before you can hurt it again, make the bar say
## so"): no hit can hurt boss i now: its invulnerable ticks run (the rise, a phase gate, a leap or burrow, a mimic's
## dash), its signature pattern's shield is up (boss_shielded), or it stands in a gate or a final shatter (v0.11.0
## Never the Lantern Shade's dark, which only cuts the damage: boss_light_permille). The boss
## bar's invulnerable look. A read only (Damage decides; this mirrors its checks).
func boss_invulnerable(i: int) -> bool:
	if _w.actors.kinds[i] == KIND_HEART_OF_THE_ABYSS and _w.boss_fight.abyss != null:
		return _w.boss_fight.abyss.protected() or _w.actors.invuln[i] > 0
	var s := _w.actors.state[i]
	return (
		_w.actors.invuln[i] > 0
		or BossDodge.shielded(_w, i)
		or s == BossAi.GATE
		or s == FinalBoss.SHATTER
		or FallenWard.blocks(_w, i)
	)  # The Fallen under the ward it remembers


## The shields boss i still has to pass before it can fall, derived from sim state (no store counts
## shields): its phase gates still to come (each an invulnerable transition). 0 in its last phase. A final boss's
## body counts its own gates only (owner O59: nothing on the bar hints how many bodies remain).
func boss_shields_left(i: int) -> int:
	if _w.actors.kinds[i] == KIND_HEART_OF_THE_ABYSS:
		return 0
	var t := BossAi.table_of(_w, i)
	if t.rotation:
		return 0  # A spell-rotation body (the Prism) opens no gate (BossGates.begin): no phase is a shield
	return maxi(0, t.phase_threshold.size() - 1 - boss_phase(i))


## Boss i's HP within
## its current phase, 0..1000: full at the phase's start (its threshold of max HP), empty at the next phase's
## threshold (or 0 in the last phase). The boss bar shows one full bar per phase from it.
func boss_phase_permille(i: int) -> int:
	var t := BossAi.table_of(_w, i)
	var mx := _w.actors.max_hp[i]
	if _w.actors.kinds[i] == KIND_HEART_OF_THE_ABYSS:
		return clampi(_w.actors.hp[i] * 1000 / maxi(1, mx), 0, 1000)
	var p := boss_phase(i)
	var th := t.phase_threshold
	var hi := th[p] * mx / 1000 if p < th.size() else mx
	var lo := th[p + 1] * mx / 1000 if p + 1 < th.size() else 0
	return clampi((_w.actors.hp[i] - lo) * 1000 / maxi(1, hi - lo), 0, 1000)


## The bullet pattern boss i is winding up or firing: {} or {"id", "kind" (BulletPatternTable.Kind),
## "look", "shielded", "winding", "progress" 0..1000} (BossAi.pattern_state), for the avatars' poses.
func boss_pattern(i: int) -> Dictionary:
	return BossDodge.pattern_state(_w, i)


## The drops boss i's raining pattern (the Foundry's Slag Fountain) has in the air now, each [from, to
## (sim-plane points), progress 0..1, progress a tick]; they land as fireballs where `to` is (BossDodge.rain_drops).
func boss_rain(i: int) -> Array:
	return BossDodge.rain_drops(_w, i)


## The Gatekeeper's standing pillars (walls while they stand): [center, half side (m),
## the tick it rose, the tick it sinks] each, for StoneSpikeViews (not the quake pillars).
func boss_pillars() -> Array:
	var out := []
	var bs := _w.bosses
	for k in bs.pillar_x.size():
		if BossQuake.is_quake(bs, k):
			continue  # Those are boss_quake_pillars
		out.append(
			[
				Vector2(bs.pillar_x[k], bs.pillar_y[k]),
				bs.pillar_h[k],
				bs.pillar_from[k],
				bs.pillar_until[k]
			]
		)
	return out


## The Gatekeeper's standing quake pillars (walls too), each BossQuake.ring_state: its
## centre, half side, its ring's radius and growth before each pulse, its pulse clock (QuakePillarViews).
func boss_quake_pillars() -> Array:
	return BossQuake.view(_w)


## The javelins boss i has stuck in the floor: [at, angle out (1/4096 turns), the tick it stuck,
## the tick it flies back] each (BossSignatures.javelins_of).
func boss_javelins(i: int) -> Array:
	return BossSignatures.javelins_of(_w, i)


## Boss i's great javelin for its view, or {} (BossGreatJavelin.view).
func boss_great_javelin(i: int) -> Dictionary:
	return BossGreatJavelin.view(_w, i)


## The embedded great javelins' quake rings, for StoneSpikeViews (BossGreatJavelin.quake_rings).
func boss_javelin_quakes() -> Array:
	return BossGreatJavelin.quake_rings(_w)


## The recall line of boss i's great javelin, a telegraph for TelegraphViews, or {} (BossGreatJavelin).
func boss_javelin_recall_line(i: int) -> Dictionary:
	return BossGreatJavelin.recall_line(_w, i)


## Boss i's recall, for its pull: 0..1000 from its first javelin sticking to their flight back
## (1000 on that tick), or -1 with none stuck.
func boss_recall_permille(i: int) -> int:
	var from := 1 << 30
	var back := -1
	for j: Array in BossSignatures.javelins_of(_w, i):
		from = mini(from, int(j[2]))
		back = maxi(back, int(j[3]))
	if back < 0:
		return -1
	return clampi((_w.tick - from) * 1000 / maxi(1, back - from), 0, 1000)


## Actor i is a Brood Mother's egg: its time to hatch or burst 0..1000 (1000 bursting), else -1.
func actor_egg_permille(i: int) -> int:
	return BossSignatures.egg_permille(_w, i)


## Boss i's Gaze: {} or {"winding", "progress", "from", "to", "angle", "half_width",
## "way", "hit"} (BossGaze.state): the eye brightening and its thin aim line in the windup, then the beam.
func boss_gaze(i: int) -> Dictionary:
	return BossGaze.state(_w, i)


## BOSSES_4_5.md N1: boss i's tide: {} or {"phase" (TIDE_NONE while its bell rings in the windup,
## TIDE_PULL, TIDE_PUSH), "windup", "progress" (0..1000 of that part), "speed" (m/s), "centre"} (BossTide.state).
func boss_tide(i: int) -> Dictionary:
	return BossTide.state(_w, i)


## BOSSES_HARD.md T3: the Tidecaller's crossing waves on the floor, each {"boss", "wall" (0 north.. 3
## west), "dir", "start", "pos", "length", "thick", "telegraph" (0..1000 as a foam line, -1 once it moves),
## "progress" (0..1000 of its run), "hit", "formed"} (BossStream.state).
func boss_waves() -> Array[Dictionary]:
	return BossStream.state(_w)


## BOSSES_4_5.md N2: Warden body i's pair: {} for any other actor; else "lead" (the boss's body),
## "partner" (the other's index), "angry", "anger" (0..1000 left), "phase", "resting", "focus", "exposed" (the violet
## Warden stunned by her broken ward), "warded" (under her whole ward); in a Crossfire "safe", "gap" ([from, to]),
## "progress", "firing"; the boss's Sword Lane "sweep" {from, to, half_width, locked, progress, struck}
## (BossTwin.state). Nothing joins the two bodies.
func boss_twin(i: int) -> Dictionary:
	if i <= 0 or i >= _w.actors.size():
		return {}
	return BossTwin.state(_w, i)


## BOSSES_4_5.md N3: the Clockwork Judge i's echo: {} for any other actor; else "recording" (0..1000),
## "trail" (the points recorded), "phase" (ECHO_NONE, ECHO_SHOW, ECHO_REPLAY), and while an echo runs "progress",
## "t", "windup", "gap", "radius", "path" ([{pos, k, at, struck}]); a Verdict winding up "verdict" {center, half,
## locked, progress} (BossJudge.state).
func boss_echo(i: int) -> Dictionary:
	if i <= 0 or i >= _w.actors.size() or _w.actors.kinds[i] != KIND_CLOCKWORK_JUDGE:
		return {}
	return BossJudge.state(_w, i)


## BOSSES_4_5.md N4: the Lantern Shade's light: {} with no Shade; else "dark", "falling" (0..1000 to
## the next Lights Out's dark, -1 none), "dark_left" (NB4b: ticks until the dark lifts, -1 none), "light_m" (the
## player's circle), "lamp_m", "lamp_ticks", "lamps" ([{pos, lit, left, frac}]), "boss" (its actor index) and
## "boss_lit" (its damage taken not cut by the dark), v0.11.0 O4: "light_left" (ticks until the dark falls again, -1
## none) and "boss_mult" (BossShade.state).
func boss_light() -> Dictionary:
	return BossShade.state(_w)


## A hostile projectile's whole visual, including its trail and glow, waits for its centre
## to enter actual light. The shot itself keeps moving and colliding in the simulation.
func shade_dark() -> bool:
	return _w != null and BossShade.dark(_w)


func shade_lit(p: Vector2) -> bool:
	return BossShade.lit(_w, p)


## The per-mille of a hit boss i takes from the room's light now (the Lantern Shade: 400 in
## the dark, 1500 in a lit lantern's pool; 1000 otherwise and for every other boss). The boss bar's dim/bright tag; the
## same function Damage applies (BossShade.light_permille).
func boss_light_permille(i: int) -> int:
	if i < 0 or i >= _w.actors.size():
		return 1000
	return BossShade.light_permille(_w, i)


## FINAL_BOSS.md F5: boss i's Cross: {} or {"winding", "window", "progress", "arms" ([from, to, hit] per
## beam), "angle", "half_width", "way", "quarter", "speed", "bolt" ({} or {"from", "to", "angle", "progress",
## "shard"})} (BossPrism.state): the spin-up's aim lines, the turning beams, the window, the bolt's aim line.
## No "orb_shard" (a Cross fires no orbs).
func boss_cross(i: int) -> Dictionary:
	return BossPrism.state(_w, i)


## Boss i's orbiting shards' places now (empty for a body without shards).
func boss_shards(i: int) -> PackedVector2Array:
	if i < 0 or i >= _w.actors.size() or not BossAi.is_boss_kind(_w.actors.kinds[i]):
		return PackedVector2Array()
	if BossAi.entry_of(_w, i) < 0:
		return PackedVector2Array()
	return BossPrism.shards(_w, i)


## Boss i's Facet Lances: {} or {"winding", "progress", "half_width", "rims",
## "lances" ([{"k", "phase", "progress", "from", "to"}])} (BossPrismLast.state).
func boss_lances(i: int) -> Dictionary:
	if not _is_boss(i):
		return {}
	return BossPrismLast.state(_w, i)


## Boss i's Shattered Kneel: {} or {"stage", "progress", "crack", "burst_tick", "range"}
## (BossPrismLast.kneel_state).
func boss_kneel(i: int) -> Dictionary:
	if not _is_boss(i):
		return {}
	return BossPrismLast.kneel_state(_w, i)


func _is_boss(i: int) -> bool:
	return (
		i >= 0
		and i < _w.actors.size()
		and BossAi.is_boss_kind(_w.actors.kinds[i])
		and BossAi.entry_of(_w, i) >= 0
	)


## FINAL_BOSS.md F6, F7: the Nemesis (boss i, a mimic body) for the views: {} or {"weapon", "stance",
## "dashing", "dash_dir", "echo", "mirror", "hit", "hit_cap", "cards" (each {"code", "level", "card_id", "arc",
## "arc_half", "arc_reach_m", "arc_strikes", "volley", "shots", "circle", "back", "split", "look", "blast", "blast_m"}),
## "casting" (the card index it casts now, -1 none), "cast_progress"} (BossNemesis.state).
func nemesis(i: int) -> Dictionary:
	if i < 0 or i >= _w.actors.size() or not BossAi.is_boss_kind(_w.actors.kinds[i]):
		return {}
	if BossAi.entry_of(_w, i) < 0:
		return {}
	return BossNemesis.state(_w, i)


## The Foundry's molten floor down now: [rect (sim plane), the tick it was laid, the tick it cools]
## each.
func boss_lava() -> Array:
	var out := []
	var bs := _w.bosses
	for k in bs.lava_x.size():
		out.append([BossLava.lava_rect(bs, k), bs.lava_from[k], bs.lava_until[k]])
	return out


## The bosses' arena hazards, each {"id", "look" (lava, venom, rock), "centre",
## "radius", "armed", "warn" (0..1000 of its warning; 1000 armed), "armed_ticks" (how long armed), "left" (ticks to
## its end)}. The view reads only this (EI-07).
func boss_hazards() -> Array:
	return BossHazard.rows(_w)


## The attack speed a boss has taken from the hero's weapon, per mille (0 = none; BossSlow).
func boss_attack_slow() -> int:
	return BossSlow.cut(_w)


## The floor pickups a boss placed, oldest first, each {"id", "kind" (BossPickupTable.Kind), "amount", "centre",
## "radius", "age" (ticks since placed), "left" (ticks to its end; -1 = it stays)}.
func boss_pickups() -> Array:
	return BossPickups.rows(_w)


## The discs that slow the hero's shots, oldest first, each {"id", "centre", "radius", "speed" (the share of its
## speed a shot inside keeps, per mille), "age" (ticks since laid), "left" (ticks to its end; -1 = it stays)}.
func boss_shot_fields() -> Array:
	return BossShotFields.rows(_w)


## The Clockwork Judge's time mechanics: {} with no Judge running them; else "boss" (its actor index), "cut" (the
## attack speed taken, per mille), "wave" (0..1000 through the Time Wave's cast, -1 none), "wave_in" (ticks until the
## next cast may begin, -1 before its clock starts), "gears" ([{centre, half, angle, age, left}], walls while they
## stand), "returned" (the Judge went back to its own past), "rewind" (true while the Rewind is on) and then "copy"
## (where the pale copy stands: where the Bell throws the hero), "trail" (ticks it follows behind), "bell" (0..1000
## toward the toll pending, -1 none), "bell_left" (ticks to it), "tolls" (tolls after it), "bell_in" (ticks until the
## next cast), "bell_squares" (the Bell's Verdict squares, the locked one first: [{center, half, locked, left (ticks
## until it drops)}]). The orbs: boss_pickups ("left" counts a late orb down); the fields: boss_shot_fields.
## (BossTime.state)
func boss_time() -> Dictionary:
	return BossTime.state(_w)


## The Tidecaller's dance: {} with no boss running one; else "boss", "room", "along_x", "strips" (the four strips
## Riptide cuts the room into, Rect2), "riptide" ({} or the cast running: "cast", "casts", "safe", "struck", "warn"
## (0..1000, -1 once the wave runs), "warn_left", "wave" (0..1000, -1 before), "front" (metres from the room's low
## end), "hit"), "riptide_in", "high_tide" ({} or "centre", "radius", "cast" (0..1000, -1 once the water is up),
## "flood" (0..1000, -1 before), "left", "inside"), "high_tide_in", "maelstrom" ({} or "centre", "spin", "around",
## "inward" (m/s), "eye" (m from the boss's centre), "grace", "thrown"), "beats" (its rhythm: "running", "next",
## "in" (ticks until the next may begin), "held", "order"; BossTideBeats.state). Its tide pools: boss_hazards.
## (BossDance.state)
func boss_dance() -> Dictionary:
	var d := BossDance.state(_w)
	return d if not d.is_empty() else FallenRiptide.dance_state(_w)  # The Fallen's remembered Riptide


## The Siege Engine's siege: {} with no boss running one; else "boss", "room", "lock" ({} or "centre", "radius",
## "locked", "left" (ticks to the shell)), "lock_in", "boulders" ([{id, centre, half, size, left, crumbling}]),
## "cover_rule" (a Shockwave needs cover now), "covered" (the hero has cover now: BossSiege.covered),
## "cart" ({} or "id", "position", "from", "to", "hp", "max", "progress" (0..1000), "left", "state"),
## "cart_blast" (the cart's blast radius, m), "doom_in", "stripped"
## (ticks of armour stripped left), "beats" (the rhythm: BossSiegeBeats.state). The markers: objectives()
## (`siege_boulder`, `siege_cart`).
## (BossSiege.state)
func boss_siege() -> Dictionary:
	return BossSiege.state(_w)


## True while the Siege Engine's ammo cart rolls (a cheap read for the sounds).
func siege_cart_rolling() -> bool:
	return _w.boss_fight.sg_cart_from >= 0


## The Foundry's forge: {} with no boss running one; else "boss", "plate" ({"forging" (0..1000 through the forging
## cast, -1 none), "on", "exposed_left" (ticks), "taken" (per mille of the hero's damage it takes now), "next_in",
## "blast" (m from the boss's edge a drone's bomb may land and blow the plate off)}),
## "slabs" ([{"slab" (false: a pool still cooling), "id", "centre", "radius", "cooling" (0..1000; 1000 a slab),
## "left" (ticks until it crumbles, -1 cooling), "shattered", "safe" (Overpressure counts it)}]), "overpressure" ({}
## or "cast" (0..1000, -1 once the floor burns), "cast_left", "burn" (0..1000, -1 before), "burn_left", "on_slab"),
## "overpressure_in", "scald" ({} before its phase; else "gauge", "max", "burning", "draining"). The marker on the
## nearest safe slab: objectives() (`foundry_slab`). (BossForge.state)
func boss_forge() -> Dictionary:
	return BossForge.state(_w)


## The Hive Lens's lattice: {} with no boss running one; else "boss", "drones" ([{"id", "position"}]: those that feed
## it), "taken" (per mille of the hero's damage it takes now), "cut" (1000 - taken), "cuts" (drones its own beam has
## cut down), "resend_in" (ticks until its split is sent again, -1 none counting), "lattice" ({} or "casting" (0..1000,
## -1 once the web stands), "cast_left", "running", "left", "spin" (+1 or -1), "half_width", "strands" ([{"from",
## "to", "a", "b"}]: the actor ids at its ends), "drones"), "lattice_in" (-1 not in its phase), "gazing", "calm_left",
## "glass" ([{"from", "to", "half_width", "left", "progress"}]). (BossLens.state)
func boss_lens() -> Dictionary:
	return BossLens.state(_w)


## The meltdowns, each {"centre", "radius" (molten beyond it; INF while it only glows: the melt
## attack's windup), "next" (the radius it melts to next), "warn" (0..1000 while the next step glows, else -1),
## "bound" (the room, Rect2), "bridge" (bool), "exit" (the bridge's far end), "half" (its half width)}.
func boss_melts() -> Array:
	var out := []
	var shapes := BossLava.melt_shapes(_w)
	for k in shapes.size():
		var m: Array = shapes[k]
		var nx := BossLava.melt_warn(_w, k)
		(
			out
			. append(
				{
					"centre": m[BossLava.MELT_CENTRE],
					"radius": m[BossLava.MELT_R],
					"next": nx[0],
					"warn": nx[1],
					"bound": m[BossLava.MELT_BOUND],
					"bridge": m[BossLava.MELT_HAS_EXIT],
					"exit": m[BossLava.MELT_EXIT],
					"half": m[BossLava.MELT_HALF],
				}
			)
		)
	var i := boss_index()
	var atk := BossAi.attack_of(_w, i) if i >= 0 else null
	if atk != null and atk.move == MOVE_MELT and _w.actors.state[i] == EnemyAi.State.WINDUP:
		out.append(BossLava.melt_windup(_w, i, atk))
	return out


# --- The final boss (v0.8.0 FB1; FinalBoss) ---------------------------------------------------------------------
## The world holds the final boss's fight (the final arena, or the Playground's summon).
func final_fight() -> bool:
	return _w.final_fight != null


## The world is the final arena (the run's last world: the fight and its arrival; and its approach).
func final_arena() -> bool:
	return (_w.final_fight != null or _w.approach != null) and _w.boss_flow != null


## The fight's name key (the boss bar's title over its segments; RunTable.final_name_key), &"" without one.
func final_name_key() -> StringName:
	return _w.final_fight.name_key if _w.final_fight != null else &""


## The body fighting now (0 = the first), or -1 without a fight.
func final_phase() -> int:
	return _w.final_fight.phase if _w.final_fight != null else -1


## How many bodies the fight has (its boss bar's segments).
func final_phases() -> int:
	return _w.final_fight.tables.size() if _w.final_fight != null else 0


## Segment k's name key (its body's boss name).
func final_segment_name_key(k: int) -> StringName:
	var f := _w.final_fight
	if f == null or k < 0 or k >= f.tables.size():
		return &""
	return _w.boss_tables[f.tables[k]].name_key


## Segment k's fill, 0..1000 (FinalBoss.segment_permille).
func final_segment_permille(k: int) -> int:
	return FinalBoss.segment_permille(_w, k)


## 0..1000 through the shatter between two bodies (0 when none runs).
func final_shatter_permille() -> int:
	return FinalBoss.shatter_permille(_w)


func final_shattering() -> bool:
	return FinalBoss.shattering(_w)


## The same candidates used by the fight, available during the arena approach.
## Reading the pool never rolls a cast or advances the simulation.
func fallen_sources() -> Array[StringName]:
	var sources: Array[StringName] = []
	for kind: int in BossRemembered.pool(_w):
		sources.append(FALLEN_SOURCES[kind])
	return sources


## The Fallen's remembered mechanics: {} with no Fallen running them; else "boss" (its actor index), "running" (the
## mechanic cast or running: FALLEN_NONE, FALLEN_TIME, FALLEN_RIPTIDE, FALLEN_QUAKE, FALLEN_WARD), "source" (its boss
## id, &"" none), "stage" (0 none, 1 the cast, 2 it runs), "cast" (0..1000 through the cast, -1 none), "cast_left",
## "left" (ticks until it ends by its own time, -1 none or open-ended), "ended" (the last one's kind, FALLEN_NONE none
## yet), "count" (mechanics begun), "next_in" (ticks until the next may be cast, 0 due, -1 while one runs), "gate"
## (the next HP gate, per mille of max HP, -1 none), "pool" (the kinds it draws from), "room" (Rect2: the floor its
## mechanics cut), "ward" ({} or {"up", "stun_left", "left"}), "shade" ({} or the amber Warden's shade: "position",
## "radius", "stage" (1 winding up, 2 running, 3 waiting), "charge", "charges", "lane" (Obb, from where it stood),
## "locked", "progress" (0..1000 through its wind-up), "end" (where its run ends), "burst_radius", "breaks" (the
## ward is up and the lane would run through The Fallen)), "burst" ({} or
## {"centre", "radius", "left", "progress"}), "pillar_dash" ({} or {"from", "to", "through"}: the dash shown aimed
## at the hero, and whether it runs into a pillar). Each mechanic's own read reports it too: boss_attack_slow and
## boss_pickups (the Time Wave), boss_dance (Riptide), boss_quake_pillars. (BossRemembered.state)
## Its theft (FallenTheft.state): "taken" (the cards it holds, oldest first: {"slot", "card", "code", "hits_left",
## "hits"}), "mark" ({} with none held, else {"on", "dir" (unit vector from the body to its back), "half_arc",
## "hits_left", "hits"}), "theft_cast" (0..1000 through the cast, -1 none). wand()'s cards say "taken" too.
func boss_fallen() -> Dictionary:
	return BossRemembered.state(_w)


## The final fight's centre (where the first body rose; the Fallen slams back down here).
func final_home() -> Vector2:
	return _w.final_fight.home if _w.final_fight != null else Vector2.ZERO


## The last body fell (the fight is won).
func final_won() -> bool:
	return _w.final_fight != null and _w.final_fight.won


## The final arena's radius (m, the wall ring's inner face; 0 elsewhere).
func final_arena_radius() -> float:
	return FinalArena.radius_of(_w.floor_layout) if final_arena() else 0.0


# --- The final approach (v0.9.0 FA; FinalApproach) ---------------------------------------------------------------
## The world is the final approach (the stair causeway, the plateau, the pylons; the fight once the buildup ended).
func final_approach() -> bool:
	return _w.approach != null


## Its state (APPROACH_*; -1 without one).
func approach_state() -> int:
	return _w.approach.state if _w.approach != null else -1


func approach_pylon_count() -> int:
	return _w.floor_layout.pylons.size() if _w.approach != null else 0


func approach_pylon_pos(k: int) -> Vector2:
	return _w.floor_layout.pylons[k]


## Pylon k is switched on.
func approach_pylon_lit(k: int) -> bool:
	return _w.approach != null and _w.approach.lit[k] == 1


## How many pylons are on.
func approach_pylons_lit() -> int:
	return _w.approach.lit_count() if _w.approach != null else 0


## The unlit pylon the interact press would switch on now, or -1 (the HUD's prompt).
func approach_pylon_in_reach() -> int:
	if _w.approach == null or _w.player_dead():
		return -1
	return _w.approach.in_reach(_w)


## 0..1 through the buildup (after the second pylon), -1 outside it.
func approach_buildup_progress() -> float:
	return _w.approach.buildup_progress(_w.tick) if _w.approach != null else -1.0


## The buildup's length in ticks.
func approach_buildup_ticks() -> int:
	return _w.approach.buildup_ticks if _w.approach != null else 0


## The walls of light stand (the buildup ended and the fight began).
func approach_walls_up() -> bool:
	return _w.approach != null and _w.approach.state == FinalApproach.State.FIGHT


## The tick the walls rose and the fight began (-1 not yet).
func approach_fight_tick() -> int:
	return _w.approach.fight_tick if _w.approach != null else -1


func approach_light_wall_count() -> int:
	return _w.floor_layout.light_walls.size() if _w.approach != null else 0


func approach_light_wall(k: int) -> Obb:
	return _w.floor_layout.light_walls[k]


## The altar at the plateau's centre (where the boss rises), the causeway's foot and top.
func approach_altar_pos() -> Vector2:
	return _w.floor_layout.altar_pos if _w.approach != null else Vector2.ZERO


func approach_causeway_foot() -> Vector2:
	return _w.floor_layout.causeway_foot if _w.approach != null else Vector2.ZERO


func approach_causeway_top() -> Vector2:
	return _w.floor_layout.causeway_top if _w.approach != null else Vector2.ZERO


## Half the causeway's width (m, wall face to wall face).
func approach_causeway_half_width() -> float:
	return _w.floor_layout.causeway_half_w if _w.approach != null else 0.0


## The current body's pace and The Fallen's mimic window: {} outside a
## final fight, else {"paced" (its HP set from the meter), "dps" (the measured damage per second it was set from),
## "seconds" (how long it lasts at that rate), "budget" (the damage it may take now: the rate cap's bucket), "capped"
## (the bucket is empty: hits land for nothing until it refills), "window" (FinalPace.Mimic: OFF, WARN, ON),
## "window_left" and "window_len" (ticks of the window state now), "nerf" (your damage on it per mille, in a window),
## "copying" (the attack in progress copies your build)}.
func final_pace() -> Dictionary:
	if _w.final_fight == null:
		return {}
	var out := FinalPace.state(_w)
	if not out.is_empty():
		out["capped"] = FinalPace.table(_w).pace and _w.final_fight.pace_budget < 1000
	return out


## The Fallen's mimic window now (FinalPace.Mimic: 0 off, 1 the warning, 2 on).
func fallen_window() -> int:
	return FinalPace.window(_w) if _w.final_fight != null else FALLEN_OFF


## The death recap's cause key when a boss killed the player (its attack's line), else &"".
func killer_cause_key() -> StringName:
	return BossAi.cause_key(_w)


# --- Boss challenge ----------------------------------------------------------------------------------
## How far boss i has risen, 0..1000: state ticks over BossAi.INTRO_TICKS while it rises, then 1000 (L22: the boss
## bar fills over exactly this).
func boss_intro_permille(i: int) -> int:
	if _w.actors.state[i] != EnemyAi.State.SPAWN:
		return 1000
	return clampi(_w.actors.state_t[i] * 1000 / maxi(1, _w.tuning.boss_intro_ticks), 0, 1000)


## Boss i's weak point: how much of its open time is left, 0..1000 (0 = closed).
func boss_weak_point_permille(i: int) -> int:
	var b := BossAi.entry_of(_w, i)
	var t := BossAi.table_of(_w, i)
	if b < 0 or t.weak_ticks <= 0:
		return 0
	return clampi(_w.bosses.exposed_t[b] * 1000 / t.weak_ticks, 0, 1000)


## How close (from boss i's edge) a hit must land to strike its open weak point.
func boss_weak_range_m(i: int) -> float:
	return BossAi.table_of(_w, i).weak_range_m


## The closing arena's band (BossChallenge.band): {} or "arena", "depth", "next", "warn" (-1 or 0..1000).
func boss_arena_band() -> Dictionary:
	return BossChallenge.band(_w)


# --- Rewards -------------------------------------------------------------------------------------
func shards() -> int:
	return _w.shards


func has_soul() -> bool:
	return _w.soul != null


func bound_soul() -> Dictionary:
	return _w.soul.read(_w) if _w.soul != null else {}


func devour_quote(code: int, slot: int) -> Dictionary:
	return SoulDevour.quote(_w, code, slot)


func forgotten_cinematic() -> bool:
	return _w.forgotten != null and _w.forgotten.cinematic()


func forgotten_room() -> int:
	return _w.forgotten.room if _w.forgotten != null else -1


## HUD cues do not need to rebuild door geometry and attack warnings.
func forgotten_cue() -> Dictionary:
	var z := _w.forgotten
	if z == null or not z.sealed():
		return {}
	var a := _w.actors
	var i := a.index_of(z.actor_id) if z.phase == FORGOTTEN_PHASE.DUEL else -1
	return {
		"phase": z.phase,
		"elapsed": _w.tick - z.phase_tick,
		"move": z.move,
		"age": z.age,
		"hp": a.hp[i] if i > 0 else 0,
		"max_hp": a.max_hp[i] if i > 0 else 1,
	}


func forgotten() -> Dictionary:
	return ForgottenDuel.read(_w) if _w.forgotten != null else {}


## Keep the shoulder light on the same side of collision walls as its hero.
func follower_path(goal: Vector2) -> Vector2:
	var p := _w.player_pos()
	var hit := _w.wall_entry(p, goal, 0.18)
	return goal if hit < 0.0 else p.lerp(goal, maxf(0.0, hit - 0.06))


## Shards the portal left behind on the way to this floor.
func shards_left_behind() -> int:
	return _w.shards_left_behind


func reward_count() -> int:
	return _w.rewards.size()


func reward_id(i: int) -> int:
	return _w.rewards.ids[i]


func reward_pos(i: int) -> Vector2:
	return _w.rewards.pos(i)


## REWARD_ALTAR, REWARD_CHEST or REWARD_LEGENDARY.
func reward_kind(i: int) -> int:
	return _w.rewards.kind[i]


## Shards to open (0 for an altar), under the prices curse.
func reward_price(i: int) -> int:
	return Rewards.price_of(_w, i)


## You hold enough shards to open it (the same check the sim makes).
func reward_affordable(i: int) -> bool:
	return Rewards.can_afford(_w, i)


## The reward the interact button would open now (the sim's own choice), or -1.
func reward_in_reach() -> int:
	return Rewards.nearest(_w)


func interact_radius_m() -> float:
	return _w.reward_table.interact_radius_m


## True while a 3-card choice is open (the world waits for the pick).
func choosing() -> bool:
	return _w.choosing >= 0


## The open choice's reward index (-1 when none).
func choice_reward() -> int:
	return _w.rewards.index_of(_w.choosing) if _w.choosing >= 0 else -1


## The open choice's cards, as item indices in card order (empty when none).
func choice_items() -> PackedInt32Array:
	var i := choice_reward()
	return _w.rewards.offer_of(i) if i >= 0 else PackedInt32Array()


## What taking card `code` changes, old → new (CardForecast: the take's own steps; on the
## open choice's reward).
func card_forecast(code: int) -> Dictionary:
	return CardForecast.of(_w, code, choice_reward())


## The open choice is a chest's dealt card (no choice: any answer takes it).
func choice_dealt() -> bool:
	var i := choice_reward()
	return i >= 0 and _w.rewards.rolled[i] == RewardStore.DEALT


## The last refused open: the reward's id and the tick (-1 when none yet).
func reward_denied_id() -> int:
	return _w.reward_denied_id


func reward_denied_tick() -> int:
	return _w.reward_denied_tick


# --- Walls with thickness ------------------------------------------------------------------------


## The generated floor's footprint, for the stage's ground: each room's cells (its thick walls and doorways
## included) and the outer half of each outer wall. Empty without a floor.
func floor_ground() -> Array[Rect2]:
	var out: Array[Rect2] = []
	if _w.floor_layout != null:
		out.append_array(_w.floor_layout.ground)
	return out


# --- Ice (v0.7.5 NB1, Frozen Shore) ---------------------------------------------------------------------------
## The floor's ice patches (none on other biomes), for the stage, and whether the hero stands on one now.
func ice_patch_count() -> int:
	return _w.ice.rects.size() if _w.ice != null else 0


func ice_patch(i: int) -> Rect2:
	return _w.ice.rects[i]


func player_on_ice() -> bool:
	return IcePatches.on_ice(_w)


## Which surface the floor's patches are (&"ice", Starfall's &"starglow"; &"" for none): the stage draws
## each its own way. The patches themselves are ice_patch_count / ice_patch either way.
func surface_kind() -> StringName:
	return _w.ice.kind if _w.ice != null else &""


# --- The biome variants (v0.11.0 O13a; Variants) ----------------------------------------------------------------
## The body an actor kind is drawn with: a biome variant's base (the Rubble Warden a Warden's), else its own.
static func body_kind(kind: int) -> int:
	# Sentries share Needle's targeting rules but have a split crystal rig.
	if kind == KIND_VOID_SENTRY:
		return kind
	return EnemyAi.VARIANT_BASE.get(kind, kind)


## Whether projectile i is a Dim Needle's shot still dark (farther than its dark distance from the hero).
func projectile_dark(i: int) -> bool:
	return Variants.shot_dark(_w, i)


## Whether actor i is a Rubble Warden still in its crust.
func crust_on(i: int) -> bool:
	return Variants.crust_on(_w, i)


## The variants' trails now: {"kind": PackedInt32Array (TRAIL_FIRE / TRAIL_SLICK / TRAIL_RUBBLE), "pos":
## PackedVector2Array, "r":
## PackedFloat32Array, "age" and "left": PackedInt32Array (ticks since dropped, ticks until it goes), "lit":
## PackedByteArray (1: fire that burns now), "owner" and "seed": PackedInt32Array
## (the source actor id and its unique per-patch animation seed)}.
func variant_trails() -> Dictionary:
	var v := _w.variants
	var out := {
		"kind": PackedInt32Array(),
		"pos": PackedVector2Array(),
		"r": PackedFloat32Array(),
		"age": PackedInt32Array(),
		"left": PackedInt32Array(),
		"lit": PackedByteArray(),
		"owner": v.trail_owner,
		"seed": PackedInt32Array(),
	}
	for k in v.trail_count():
		out["kind"].append(v.trail_kind[k])
		out["pos"].append(v.trail_pos(k))
		out["r"].append(v.trail_r[k])
		out["age"].append(_w.tick - v.trail_born[k])
		out["left"].append(v.trail_until[k] - _w.tick)
		out["lit"].append(1 if Variants.burning(_w, k) else 0)
		out["seed"].append(v.trail_owner[k] * 4096 + v.trail_born[k] % 4096)
	return out


# --- The Ruins and Night Rocks signatures (v0.11.0 O13b; RuinsRocks) --------------------------------------------
## The Wire Weavers' live cables: [end a (Vector2), end b (Vector2), ticks live (int), the Weaver's id (int)] each.
func cables() -> Array:
	var s := _w.ruins_rocks
	var out := []
	for k in s.cable_count():
		var ends := RuinsRocks.cable_ends(_w, k)
		if not ends.is_empty():
			out.append([ends[0], ends[1], _w.tick - s.cable_born[k], s.cable_owner[k]])
	return out


## The Stone Throwers' rocks standing: [centre (Vector2), half side (float), ticks left (int)] each.
func thrown_rocks() -> Array:
	var s := _w.ruins_rocks
	var out := []
	for k in s.rock_count():
		out.append([Vector2(s.rock_x[k], s.rock_y[k]), s.rock_half[k], s.rock_until[k] - _w.tick])
	return out


## Whether actor i is a Rock Lurker still waiting as a boulder, and whether it hears the hero (its rumble).
func lurker_hidden(i: int) -> bool:
	return RuinsRocks.hidden(_w, i)


func lurker_rumbling(i: int) -> bool:
	return RuinsRocks.rumbling(_w, i)


## Whether actor i is a Scrap Hound stopped by a hit (its yelp).
func hound_yelped(i: int) -> bool:
	return RuinsRocks.yelped(_w, i)


## Stone Thrower i's rock in flight: 0..1000 of the way (-1: none in the air), from its hands to where it lands.
func thrower_flight(i: int) -> int:
	return RuinsRocks.flight_permille(_w, i)


func thrower_target(i: int) -> Vector2:
	return Vector2(_w.actors.lock_x[i], _w.actors.lock_y[i])


## Stone Thrower i's timing (ticks) for its animation: the lift (WINDUP), the throw (ACTIVE: the flight
## and its landing tick), the recovery.
func thrower_ticks(i: int) -> Vector3i:
	var t := _w.enemy_table(_w.actors.kinds[i])
	return Vector3i(t.windup_ticks, t.flight_ticks + 1, t.recover_ticks)


# --- The Red Canyon's and the Frozen Shore's signature enemies (v0.11.0 O13c; CanyonShore) --------------------
## Cinder Priest i's vent's pulse now (0..1000, CanyonShore.vent_pulse; 0: no vent, or outside its warning): its
## staff keeps time with it.
func priest_pulse(i: int) -> int:
	var k := _w.canyon_shore.vent_of(_w.actors.ids[i])
	return CanyonShore.vent_pulse(_w, k) if k >= 0 else 0


## Whether actor i is a Glacier Turtle whose shell still stands.
func shell_on(i: int) -> bool:
	return CanyonShore.shell_on(_w, i)


## Glacier Turtle i's shell HP left (0: broken, or not a turtle): its view braces as a hit on the shell takes some.
func shell_hp(i: int) -> int:
	var t := _w.enemy_table(_w.actors.kinds[i])
	if _w.actors.kinds[i] != KIND_GLACIER_TURTLE or t == null:
		return 0
	return maxi(0, _w.canyon_shore.shell_of(_w.actors.ids[i], t.shell_hp))


## The Kiln Beetles' bursts waiting: [centre (Vector2), radius (float), progress 0..1000 toward the blow, seed] each.
## The seed is stable for a burst's whole life: its birth tick * 64 + its ordinal among the bursts born that tick
## (one delay for the kind, so they blow together and removing earlier ones never shifts it; the array index would).
func kiln_bursts() -> Array:
	var s := _w.canyon_shore
	var out := []
	var ordinal := 0
	for k in s.burst_count():
		ordinal = ordinal + 1 if k > 0 and s.burst_born[k] == s.burst_born[k - 1] else 0
		var span := maxi(1, s.burst_due[k] - s.burst_born[k])
		out.append(
			[
				s.burst_pos(k),
				s.burst_r[k],
				clampi((_w.tick - s.burst_born[k]) * 1000 / span, 0, 1000),
				s.burst_born[k] * 64 + ordinal
			]
		)
	return out


## The lava vents: [centre (Vector2), radius (float), pulse 0..1000 (CanyonShore.vent_pulse; 0: none), ticks since its
## last eruption (-1: none yet), whether a living priest keeps it, its priest's id] each.
func lava_vents() -> Array:
	var s := _w.canyon_shore
	var out := []
	for k in s.vent_count():
		out.append(
			[
				s.vent_pos(k),
				s.vent_r[k],
				CanyonShore.vent_pulse(_w, k),
				_w.tick - s.vent_last[k] if s.vent_last[k] >= 0 else -1,
				s.vent_until[k] < 0,
				s.vent_owner[k]
			]
		)
	return out


## The Frost Spitters' blobs in the air: [from, to (Vector2), slick radius (float), progress 0..1000 of the flight,
## seed] each.
func ice_blobs() -> Array:
	var s := _w.canyon_shore
	var out := []
	for k in s.blob_count():
		var span := maxi(1, s.blob_land[k] - s.blob_born[k])
		out.append(
			[
				Vector2(s.blob_fx[k], s.blob_fy[k]),
				Vector2(s.blob_tx[k], s.blob_ty[k]),
				s.blob_r[k],
				clampi((_w.tick - s.blob_born[k]) * 1000 / span, 0, 1000),
				s.blob_born[k] * 64 + s.blob_owner[k] % 64
			]
		)
	return out


## The broken shells' ice chunks sliding: [centre (Vector2), serial] each.
func ice_chunks() -> Array:
	var s := _w.canyon_shore
	var out := []
	for k in s.chunk_count():
		out.append([s.chunk_pos(k), s.chunk_serial[k]])
	return out


# --- Engines and combos --------------------------------------------------------------------------
## Shock, bleed and frost stacks on actor i, and whether it is frozen.
func shock_stacks(actor_i: int) -> int:
	return _w.actors.shock_stacks[actor_i]


func bleed_stacks(actor_i: int) -> int:
	return _w.actors.bleed_stacks[actor_i]


func frost_stacks(actor_i: int) -> int:
	return _w.actors.frost_stacks[actor_i]


## Venom poison stacks on actor i (0 = not poisoned).
func poison_stacks(actor_i: int) -> int:
	var a := _w.actors
	return a.poison_stacks[actor_i] if actor_i < a.poison_stacks.size() else 0


func actor_frozen(actor_i: int) -> bool:
	return Engines.frozen(_w, actor_i)


## Actor i carries any status the status view draws (one call instead of six for the common none).
func any_status(actor_i: int) -> bool:
	var a := _w.actors
	return (
		a.burn_stacks[actor_i] > 0
		or a.shock_stacks[actor_i] > 0
		or a.bleed_stacks[actor_i] > 0
		or a.frost_stacks[actor_i] > 0
		or (actor_i < a.poison_stacks.size() and a.poison_stacks[actor_i] > 0)
		or Engines.frozen(_w, actor_i)
	)


## Fire's Heat sync (`fire`) or Frost's Shatter runs (the card is Lv 3): the status pip's "+" shows.
func element_plus(fire: bool) -> bool:
	return (
		ElementLevelsFsf.level(_w, ElementLevelsFsf.FIRE if fire else ElementLevelsFsf.FROST) >= 3
	)


## Stacks at which shock discharges and frost freezes (0 = that engine isn't owned).
func shock_threshold() -> int:
	return _w.item_mods.shock_threshold


func frost_threshold() -> int:
	return _w.item_mods.frost_threshold


## Owned combos in unlock order, as indices into the combo tables.
func combos_owned() -> PackedInt32Array:
	return _w.combos_owned


func combo_id(combo_index: int) -> StringName:
	return _w.combo_tables[combo_index].id


## Locale keys (tr() them in the view).
func combo_name_key(combo_index: int) -> StringName:
	return _w.combo_tables[combo_index].name_key


## The two item ids a combo needs.
func combo_item_ids(combo_index: int) -> Array[StringName]:
	var c := _w.combo_tables[combo_index]
	if c.item_a < 0:  # A retired combo's stub has no halves
		return []
	return [_w.item_tables[c.item_a].id, _w.item_tables[c.item_b].id]


## ElementPairs: a pair's id, text keys and its two element cards (the banner), the pairs on now (bit X
## each), and the Toxic Fumes clouds: their centres, the radius they share and the ticks each has left.
func pair_id(x: int) -> StringName:
	return ElementPairs.IDS[x]


func pair_name_key(x: int) -> StringName:
	return ElementPairs.name_key(x)


func pair_card_ids(x: int) -> Array[StringName]:
	return ElementPairs.card_ids(x)


func pair_mask() -> int:
	return _w.pair_mask


## How many element pairs there are.
func pair_count() -> int:
	return ElementPairs.COUNT


## Pair `x`'s level 1-3 now (0 while off).
func pair_level(x: int) -> int:
	return ElementPairs.level(_w, x)


## The pairs taking item `item_idx` would turn on or raise, flat [x, new_level,...].
func pair_preview(item_idx: int) -> PackedInt32Array:
	return ElementPairs.preview(_w, item_idx)


func pair_clouds() -> Dictionary:
	var pos := PackedVector2Array()
	var left := PackedInt32Array()
	var c := _w.pair_clouds
	for k in range(0, c.size(), 3):
		pos.append(Vector2(c[k] / 1000.0, c[k + 1] / 1000.0))
		left.append(c[k + 2])
	var r := _w.pair_table.cloud_radius_m if _w.pair_table != null else 0.0
	var life := _w.pair_table.cloud_ticks if _w.pair_table != null else 1
	return {"pos": pos, "left": left, "radius": r, "life": life}


## The last shock discharge: tick (-1 = never), where it went off, and where each jump landed.
func discharge_tick() -> int:
	return _w.discharge_tick


func discharge_from() -> Vector2:
	return _w.discharge_from


func discharge_to() -> PackedVector2Array:
	return _w.discharge_to


## The last payoff of each kind: [tick (-1 = never), where]. Kinds: &"shatter", &"burst", &"wildfire", &"harvest".
func payoff(kind: StringName) -> Array:
	match kind:
		&"shatter":
			return [_w.shatter_tick, _w.shatter_pos]
		&"burst":
			return [_w.burst_tick, _w.burst_pos]
		&"wildfire":
			return [_w.wildfire_tick, _w.wildfire_pos]
		&"harvest":
			return [_w.harvest_tick, _w.harvest_pos]
	return [-1, Vector2.ZERO]


## The tick of the last Spiked Phase ring and Slipstream refund (-1 = never).
func spiked_tick() -> int:
	return _w.spiked_tick


func slipstream_tick() -> int:
	return _w.slipstream_tick


## Projectile i is a shard (TAG_SHRAPNEL: the Lance's splinters and the like).
func projectile_is_shard(i: int) -> bool:
	return (_w.projectiles.tags[i] & SimEvent.TAG_SHRAPNEL) != 0


func player_build() -> Dictionary:  # PlayerBuild.read (has_blade, has_gun, facing, regenerating,...).
	return PlayerBuild.read(_w)


func heat_tier() -> int:  # heat_state()["tier"] (TIER_COOL without heat) without building the dictionary
	return Heat.tier_of(_w)


func heat_state() -> Dictionary:
	return Heat.read(_w)  # Overclock heat: the meter's values (Heat.read); {} without heat.


## The vent blast's radius now (m), before any vent: the Vent's spec with the build's bonuses; 0 without heat.
func vent_radius() -> float:
	return 0.0 if _w.heat == null else Heat.vent_radius_m(_w)


## A dash's invulnerable ticks are running: a hit on the hero now is let through (Damage).
func dash_iframes_active() -> bool:
	return _w.dash_iframes_active()


# --- Gamble shrine -----------------------------------------------------------------------------
## The floor has a gamble shrine.
func has_gamble() -> bool:
	return Gamble.present(_w)


func gamble_id() -> int:
	return _w.gamble_id


func gamble_pos() -> Vector2:
	return _w.gamble_pos


## Shards for the next use (the sim's own price).
func gamble_price() -> int:
	return Gamble.price(_w)


func gamble_affordable() -> bool:
	return Gamble.can_afford(_w)


## Every stat is at its cap.
func gamble_exhausted() -> bool:
	return Gamble.exhausted(_w)


## The interact button would use the shrine now: in its reach, and no altar or chest in reach (they go first).
func gamble_in_reach() -> bool:
	return Gamble.in_reach(_w) and Rewards.nearest(_w) < 0


## The last win: its tick (-1 = none yet on this floor) and its stat (an index below gamble_stat_count()).
func gamble_tick() -> int:
	return _w.gamble_tick


func gamble_last_stat() -> int:
	return _w.gamble_last_stat


## The last refused use (too poor, spent, or every stat capped): its tick, -1 when none.
func gamble_denied_tick() -> int:
	return _w.gamble_denied_tick


func gamble_uses() -> int:
	return _w.gamble_uses


## The shrine's wins on this floor and how many it grants (the sim's own numbers), whether it
## is spent (blocked), the chance a use fails (per mille) and the last failed use's tick (-1 = none).
func gamble_wins() -> int:
	return Gamble.wins(_w)


func gamble_max_wins() -> int:
	return Gamble.max_wins(_w)


func gamble_spent() -> bool:
	return Gamble.spent(_w)


func gamble_fail_tick() -> int:
	return _w.gamble_fail_tick


func gamble_stat_count() -> int:
	return GambleTable.STAT_COUNT


## The stat's data name (max_hp, melee_damage ...), for icons and text.
func gamble_stat_id(stat: int) -> StringName:
	return GambleTable.STAT_IDS[stat]


## Wins of `stat` this run, and its cap.
func gamble_stacks(stat: int) -> int:
	return Gamble.stacks(_w, stat)


func gamble_cap(stat: int) -> int:
	return _w.gamble_table.cap[stat]


## What one win of `stat` adds: HP for max_hp, per mille otherwise (regen: per mille of max HP per second).
func gamble_amount(stat: int) -> int:
	return _w.gamble_table.amount[stat]


## The flat gain for the most recent HP roll, including any scaling and rounding.
func gamble_receipt_hp() -> int:
	return _w.gamble_receipt_hp


## Use the campaign modifier's own units in the list. Older builds without
## stat cards still grant the shrine's flat amounts on every use.
func gamble_stat_card(stat: int) -> StringName:
	var card := Stats.from_gamble(_w, stat)
	if card < 0:
		return &""
	var t := Stats.table(_w, card)
	return t.id if t != null else &""


func gamble_stat_rate(stat: int) -> int:
	return Gamble.gamble_permille(_w, stat)


## Detached terms for the recap and the live panel, translated by their views.
func gamble_terms(stat: int) -> Dictionary:
	return {
		"id": gamble_stat_id(stat),
		"card": gamble_stat_card(stat),
		"amount": gamble_amount(stat),
		"rate": gamble_stat_rate(stat),
	}


## The nominal total before any card scaling, in the same unit.
func gamble_bonus(stat: int) -> int:
	return Gamble.bonus(_w, stat)


func tier_progress() -> float:  # 0.. <1 through the danger tier
	if _w.spawner == null:
		return 0.0
	var c := _w.spawner.curve
	if c != null:  # Through the overtime too (CurveTable.shown_permille_at), so the bar fills smoothly
		return float(c.shown_permille_at(_w.run_ticks) % 1000) / 1000.0
	return float(_w.spawner.danger_permille(_w.run_ticks) % 1000) / 1000.0  # The curve's


# --- Minimap ------------------------------------------------------------------------------------
## The room whose interior holds p (-1 inside a wall, a doorway, or without a floor).
func floor_room_of(p: Vector2) -> int:
	return _w.floor_layout.room_of(p) if _w.floor_layout != null else -1


## Direct map reads. A fade or icon refresh does not need the wave roster,
## barrier list, door geometry or count of every live fighter.
func minimap_flags() -> PackedInt64Array:
	return PackedInt64Array(
		[
			_w.arenas.room,
			_w.arenas.cleared.size(),
			int(Overrun.enabled(_w)),
			int(_w.overrun.cleared()),
			int(has_deep_portal()),
			int(gate_open(ROUTE_DEEP)),
			int(has_shrine_site())
		]
	)


func room_sealed(room: int) -> bool:
	return (
		room >= 0
		and (
			_w.arenas.room == room
			or (_w.lockdown != null and _w.lockdown.room == room)
			or (_w.forgotten != null and _w.forgotten.room == room and _w.forgotten.sealed())
		)
	)


func floor_start_room() -> int:
	return _w.floor_layout.start_room if _w.floor_layout != null else -1


## The room the portal gate stands in (-1 without a floor).
func floor_portal_room() -> int:
	return _w.floor_layout.portal_room if _w.floor_layout != null else -1


## Where the hero starts the floor (the player's position without a floor).
func floor_start_pos() -> Vector2:
	return _w.floor_layout.start_pos if _w.floor_layout != null else _w.player_pos()


## Every open spot enemies may spawn on (the floor's per-room spots and the world's list), so the
## dressing keeps off them. Read only, for presentation.
func spawn_spots() -> PackedVector2Array:
	var out := PackedVector2Array(_w.spawn_points)
	if _w.floor_layout != null:
		for pts in _w.floor_layout.spawn_points:
			out.append_array(pts)
	return out


## Doorways of the floor: door i joins rooms floor_door_rooms(i).x and .y; its passage through the wall; its index
## of the boss door (-1 when none).
func floor_door_count() -> int:
	return _w.floor_layout.door_rooms.size() if _w.floor_layout != null else 0


func floor_door_rooms(i: int) -> Vector2i:
	return _w.floor_layout.door_rooms[i]


func floor_door_rect(i: int) -> Rect2:
	return _w.floor_layout.door_rect(i)


## Direction from room .x to room .y through door i (1/4096 turns; a grid axis).
func floor_door_angle(i: int) -> int:
	return _w.floor_layout.door_angles[i]


func floor_boss_door() -> int:
	return _w.floor_layout.boss_door_index if _w.floor_layout != null else -1


# --- Kit: Vent and Skill ------------------------------------------------------------------------
## The build's skill for the views (PlayerSkill.read; {} without one): kind, cooldown and total, ready, running
## (its tick, 0 = none) and move_ticks, angle, start tick and point, the last cleave/blast (tick, where, pellet ends),
## and the shape numbers (half_arc, reach_m, half_cone, range_m, pellets, lunge_m).
func skill_state() -> Dictionary:
	return PlayerSkill.read(_w)


## True if the skill used from `center` toward `angle` would reach actor i: the forecast calls the hit's own shape
## function (PlayerSkill.would_hit, EI-07).
func skill_hits(i: int, center: Vector2, angle: int) -> bool:
	return PlayerSkill.would_hit(_w, i, center, angle)


## The skill's pellet angles for a blast toward `angle` (AttackShapes.pellet_angles, as the sim's).
func skill_pellet_angles(angle: int) -> PackedInt32Array:
	var t := _w.player.skill
	if t == null:
		return PackedInt32Array()
	return AttackShapes.pellet_angles(angle, t.half_cone, t.pellets)


## The last Vent press that found no heat to vent (the cold click), as a tick (-1 = never).
func vent_cold_tick() -> int:
	return _w.kit.cold_tick


# --- Build: the four ability slots, stat cards, crit and the card offers -----------------------------


## The owned abilities in slot order (Abilities.read: id, name_key, kind, auto, button, level, cooldown,
## cooldown_total, ready, charges).
func abilities() -> Array[Dictionary]:
	return Abilities.read(_w)


## What the ability views draw (Abilities.fx).
func ability_fx() -> Dictionary:
	return Abilities.fx(_w)


## Arc Field, Frost Nova, the fire patches and the ability combos' moments (ElementAbilities.fx).
## A fire patch's kind in element_fx()["fire_kind"]: ElementAbilities.FIRE_NAPALM is Napalm Drone's (else Flame
## Trail's).
func element_fx() -> Dictionary:
	return ElementAbilities.fx(_w)


## The Overrun room (Overrun.read: active, room, doors, inside, entered, kills, needed, cleared,
## clear_tick, bonus, reward_id, boosted).
func overrun() -> Dictionary:
	return Overrun.read(_w)


## The build (BuildSlots.read): the modifier slots in pick order (code, id, name_key, type, level), the
## slot count (max), and the pending swap's card (swap_code, -1 for none) and source.
func build() -> Dictionary:
	return BuildSlots.read(_w)


## Wand.read: the wand in slot order: the weapon (&"gun" / &"blade"), the slot count, each card (code,
## id, name_key, type, level, trigger: -1 or the AttackSpec.Trigger it cuts on) and the cuts (the trigger slots).
func wand() -> Dictionary:
	return Wand.read(_w)


## Wand.describe: the wand's plain-words read-back as translation keys and their arguments (the Build
## page renders it, WN2).
func wand_read_back() -> Array[Dictionary]:
	return Wand.describe(Wand.read(_w))


## A wand read (wand()) with the card in slot `from` moved to slot `to`: the rule the sim's reorder
## applies (Wand.moved_read), so the Build page's preview is the outcome it will get (EI-07).
static func wand_moved(wand_read: Dictionary, from: int, to: int) -> Dictionary:
	return Wand.moved_read(wand_read, from, to)


## The plain-words read-back of any wand read (Wand.describe), e.g. a preview from wand_moved.
static func wand_describe(wand_read: Dictionary) -> Array[Dictionary]:
	return Wand.describe(wand_read)


## Per card of a wand read, why it can't act where it sits (Wand.flags: a translation key, or
## &""): the tiles dim such a card and show the reason.
static func wand_flags(wand_read: Dictionary) -> Array[StringName]:
	return Wand.flags(wand_read)


## describe()'s lines in words (Wand.render; `translate` is the view's tr).
static func wand_render(lines: Array[Dictionary], translate: Callable) -> String:
	return Wand.render(lines, translate)


## The wand moves (pick values) that turn the card order `from` into `to` (Wand.plan_moves).
static func wand_plan_moves(from: PackedInt32Array, to: PackedInt32Array) -> PackedInt32Array:
	return Wand.plan_moves(from, to)


## A wand read with its incoming card swapped in for slot `leave` and moved to `at` (Wand.swapped_read:
## the rules the sim's swap answer and reorder apply), and the picks that do it (Wand.swap_picks).
static func wand_swapped(wand_read: Dictionary, leave: int, at: int) -> Dictionary:
	return Wand.swapped_read(wand_read, leave, at)


static func wand_swap_picks(leave: int, at: int) -> PackedInt32Array:
	return Wand.swap_picks(leave, at)


## WandForecast.of_read: the wand forecast of a wand read (wand(), or a preview from wand_moved /
## wand_swapped; {} = the held wand): "line" (the spell left to right) and "numbers_line" as translation keys and
## their arguments, and "numbers" (shots, damage, period_ticks, per_second_x10, area_mm). It compiles the wand with the
## sim's own compiler and writes nothing (EI-07).
func wand_forecast(wand_read: Dictionary = {}) -> Dictionary:
	var hero := hero_status()
	if not hero.is_empty():
		var label: StringName = hero.label
		for card: Dictionary in wand_read.get("cards", []):
			if card.category == AttackSlots.FORM:
				label = card.name_key
		return {
			"line": {"key": label, "args": []},
			"numbers_line": {"key": StringName(String(label) + "_DESC"), "args": []},
		}
	return WandForecast.of_read(_w, wand_read if not wand_read.is_empty() else Wand.read(_w))


## Only character runs have a status row. Practice supplies its own controls.
func hero_status() -> Dictionary:
	return _w.call("status") if _w.has_method("status") and _w.get("campaign") else {}


## A forecast's two lines in words (Wand.render; `translate` is the view's tr): [the spell, the numbers].
static func wand_forecast_text(forecast: Dictionary, translate: Callable) -> PackedStringArray:
	if forecast.is_empty():
		return PackedStringArray(["", ""])
	var line: Array[Dictionary] = [forecast["line"]]
	var nums: Array[Dictionary] = [forecast["numbers_line"]]
	return PackedStringArray([Wand.render(line, translate), Wand.render(nums, translate)])


## Whether a move from slot `from` to slot `to` changes a wand of `n` cards (Wand.can_move).
static func wand_can_move(n: int, from: int, to: int) -> bool:
	return Wand.can_move(n, from, to)


## A swap choice is open (a new modifier with the six slots full waits for its slot or a skip).
func swapping() -> bool:
	return BuildSlots.swapping(_w)


## The build's weapon (the starting weapon ability's id, &"" outside a build) and the utility pick's id.
func weapon_id() -> StringName:
	for idx in _w.ability_owned:
		if _w.ability_tables[idx].start_weapon != 0:
			return _w.ability_tables[idx].id
	return &""


## Whether the hero holds any ability (the weapon is one of them).
func has_abilities() -> bool:
	return not _w.ability_owned.is_empty()


## A cheap number that changes whenever the HUD's build pips would: the wand's cards and their levels, its
## size, the weapon form, and the abilities held. The HUD rewrites the pips only when it changes.
func pips_key() -> int:
	var levels := PackedInt32Array()
	for s in _w.mod_slots.size():
		levels.append(BuildSlots.level_at(_w, s))
	return hash(
		[
			_w.mod_slots,
			levels,
			Wand.slots(_w),
			PlayerBuild.has_gun(_w),
			PlayerBuild.has_blade(_w),
			_w.ability_owned
		]
	)


func utility_id() -> StringName:
	for idx in _w.ability_owned:
		if _w.ability_tables[idx].is_utility():
			return _w.ability_tables[idx].id
	return &""


## A card code's face (Offers.info: type CARD_*, id, kind, name_key, desc_key, rarity 0..2, level, amount).
func card_info(code: int) -> Dictionary:
	return Offers.info(_w, code)


## The stat cards taken this run, one entry per stat in the order first taken: {"id", "kind" (Stats.Stat), "name_key",
## "desc_key", "count" (cards of it), "amount" (their amounts added up, per mille) and "side" (a rule card's second
## number added up)}. Derived from the cards list and the stat tables, so it adds no sim state.
## Detail screens also receive the effective rate and crit split. The small
## in-play icon row only needs counts, so it skips the combat calculation.
func stat_cards_taken(details := true) -> Array[Dictionary]:
	var hp_pick := Vector2i.ZERO
	var out: Array[Dictionary] = []
	var at := {}
	for code in _w.stat_cards:
		var s := Offers.stat_of(code)
		if s >= _w.stat_tables.size():
			continue
		var t := _w.stat_tables[s]
		var r := clampi(Offers.rarity_of(code), 0, t.amounts.size() - 1)
		if not at.has(s):
			at[s] = out.size()
			(
				out
				. append(
					{
						"id": t.id,
						"kind": t.stat,
						"name_key": t.name_key,
						"desc_key": t.desc_key,
						"count": 0,
						"amount": 0,
						"side": 0,
					}
				)
			)
		var e: Dictionary = out[at[s]]
		e["count"] = int(e["count"]) + 1
		var amount := t.amounts[r]
		if s == Stats.Stat.MAX_HP:
			e["hp_max"] = _w.actors.max_hp[0]
			var track := int(r == Stats.Rarity.LEGENDARY)
			hp_pick[track] += 1
			amount = Stats.hp_reward(_w, amount, hp_pick[track], track == 1)
		e["amount"] = int(e["amount"]) + amount
		e["side"] = int(e["side"]) + (t.side[r] if r < t.side.size() else 0)
	if details:
		_attach_combat_totals(out, at)
	return out


func _attach_combat_totals(out: Array[Dictionary], at: Dictionary) -> void:
	var crit := Stats.Stat.CRIT_CHANCE
	var mult := Stats.Stat.CRIT_DAMAGE
	var speed := Stats.Stat.ATTACK_SPEED
	if at.has(crit) or at.has(mult):
		var split := CardForecast.critical(_w, Stats.crit_chance(_w), Stats.crit_mult(_w))
		for s in [crit, mult]:
			if at.has(s):
				out[at[s]]["crit"] = split.duplicate()
	if at.has(speed):
		var entry: Dictionary = out[at[speed]]
		entry["rate"] = AttackRate.weapon_rate(_w)
		entry["damage"] = Stats.haste_damage_at(_w, Stats.value(_w, speed))


## Snapshot copies of timed effects and persistent anchors for the active floor.
func power_effects() -> Array[Dictionary]:
	if _w.powers == null or _w.player_dead():
		return []
	return _w.powers.effects(_w)


## A reader remembers this monotone cursor when attaching or resuming mid-effect.
func power_serial() -> int:
	return _w.powers.next_uid - 1 if _w.powers != null else 0


## Copy only the fresh onsets. Reconstructing every shape and its packed coatings
## on each physics tick would redo the render snapshot during long volleys.
func power_onsets(after: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var s := _w.powers
	if s == null or _w.player_dead() or after >= s.next_uid - 1:
		return out
	for k in range(s.fx.size() - 1, -1, -1):
		var r := s.fx[k]
		if int(r.uid) <= after or s.clock - int(r.born) > 3:
			break
		out.append(
			{
				"id": r.id,
				"phase": r.phase,
				"start": r.start,
				"end": r.end,
				"index": r.index,
				"value": r.value
			}
		)
	if not s.beetle.is_empty() and int(s.beetle.uid) > after and s.clock - int(s.beetle.born) <= 3:
		out.append({"id": PowerMagic.BEETLE, "phase": &"ram", "start": s.beetle.start})
	# Repeated impacts at one spot can move old marks to the back of this list.
	for h in s.hands:
		if int(h.uid) > after and s.clock - int(h.born) <= 3:
			out.append({"id": PowerMagic.HAND, "phase": &"mark", "start": h.at})
			break
	return out


func banked_dice() -> int:
	return RunPowers.bank(_w, RunPowers.DIE_BANK)


func charm_copies() -> int:
	return RunPowers.copies(_w, RunPowers.Kind.CHARM)


func has_power_cards() -> bool:
	return not _w.power_counts.is_empty()


## A cheap change detector for the visual pools. Copies share a single batch.
func power_mask() -> int:
	var bits := 0
	for k in mini(_w.power_counts.size(), RunPowers.IDS.size()):
		if _w.power_counts[k] > 0:
			bits |= 1 << k
	for k in _w.spell_slots:
		if Spells.neutral(k):
			bits |= 1 << k
	return bits


## Only called when the hero acquires or replaces a passive or a spell.
func power_loadout() -> Array[StringName]:
	var ids: Array[StringName] = []
	ids.assign(power_cards_taken().keys())
	for k in _w.spell_slots:
		if Spells.neutral(k):
			var table := Spells.table(_w, k)
			if table != null:
				ids.append(table.id)
	return ids


static func power_window(id: StringName) -> int:
	match id:
		&"crossfire":
			return RunPowers.CROSS_TIME
		&"passing_sentence":
			return RunPowers.LINK_TIME
		&"draw_cut":
			return RunPowers.CUT_TIME
		&"field_hospital":
			return RunPowers.BLOCK_TIME
	return 1


func power_cards_taken() -> Dictionary:
	var out := {}
	for k in mini(_w.power_counts.size(), RunPowers.IDS.size()):
		var n := RunPowers.copies(_w, k)
		if n > 0:
			out[RunPowers.IDS[k]] = n
	return out


## Amount owned, independent of next-pick forecasts and of cooldowns.
static func power_gain(id: StringName, copies: int) -> int:
	var k := RunPowers.IDS.find(id)
	return copies * int(RunPowers.UNIT[k]) if k >= 0 else 0


func power_status() -> Dictionary:
	return RunPowers.status(_w)


## Held picks and effective stacks, including active crit and kill chains.
func starbound() -> Dictionary:
	return Starbound.read(_w)


## Starbound card k's numbers ({} for none): its id, reach (m), amount and cap.
## Rate and damage the live chain contributes to this weapon, with the
## same curse, form, loop allowance and rounding as the current shot.
func fervour_gain(raw: int) -> Vector2i:
	if raw <= 0:
		return Vector2i.ZERO
	var current := Stats.value(_w, Stats.Stat.ATTACK_SPEED)
	# Both forecasts add the current kill chain. Back it out once for the
	# comparison without changing the live counter or the player's stats.
	var rate := (
		AttackRate.weapon_rate_at(_w, current) - AttackRate.weapon_rate_at(_w, current - raw)
	)
	var damage := Stats.haste_damage_at(_w, current) - Stats.haste_damage_at(_w, current - raw)
	return Vector2i(rate, damage)


func starbound_table(k: int) -> Dictionary:
	var t := Starbound.table(_w, k)
	if t == null:
		return {}
	return {"id": t.id, "reach_m": t.reach_m, "amount": t.amount, "cap": t.cap}


## V1-V3: the recent Detonation bursts and Arc Jump jumps (kind Starbound.FX_*, start tick, from, to).
func starbound_fx() -> Dictionary:
	return {
		"kind": _w.starbound_fx_kind.duplicate(),
		"tick": _w.starbound_fx_tick.duplicate(),
		"from": _w.starbound_fx_from.duplicate(),
		"to": _w.starbound_fx_to.duplicate(),
	}


## The spells held (0: none).
func spell_count() -> int:
	return _w.spell_slots.size()


## The spell slots (Spells.read: the slot count, and each held slot's spell, id, name key, element,
## level, cooldown left and total in ticks, the tick it last cast) and the tick now.
func spells() -> Dictionary:
	return Spells.read(_w)


## The recent casts (kind Spells.FX_*, tick, from, to, radius m) and the Fireballs in flight (position,
## spell, level).
func spell_fx() -> Dictionary:
	return {
		"kind": _w.spell_fx_kind.duplicate(),
		"tick": _w.spell_fx_tick.duplicate(),
		"from": _w.spell_fx_from.duplicate(),
		"to": _w.spell_fx_to.duplicate(),
		"size": _w.spell_fx_size.duplicate(),
		"balls": _w.spell_ball_pos.duplicate(),
		"ball_to": _w.spell_ball_to.duplicate(),
		"ball_root": _w.spell_ball_root.duplicate(),
		"ball_spell": _w.spell_ball_spell.duplicate(),
		"spell": _w.spell_fx_spell.duplicate(),  # The spell each cast is (-1: none)
	}


## The lasting spells now (SpellZones.read: kind, spell, level, centre, radius, life left 0..1000).
func spell_zones() -> Dictionary:
	return SpellZones.read(_w)


## The Gun form fired now (the held Form card's row id: &"orbs", &"laser"...; &"" on a Blade run), for the
## form line a Gun card shows (FormCardText).
func campaign_damage_taken() -> int:
	return -1 if _w.partial_tally else _w.damage_taken


func attack_form_id() -> StringName:
	return AttackSlots.form_id(_w)


## Crit chance and multiplier now, per mille (Stats).
func combat_stats() -> Dictionary:
	var out := CardForecast.critical(_w, Stats.crit_chance(_w), Stats.crit_mult(_w))
	out["rate"] = AttackRate.weapon_rate(_w)
	return out


func crit_chance_permille() -> int:
	return Stats.crit_chance(_w)


func crit_mult_permille() -> int:
	return Stats.crit_mult(_w)


# --- v0.5.0 EV: event rooms, curses and threat T (Events, Curses) ----------------------------------------------


func event_count() -> int:
	return _w.ev.size()


func event_pos(k: int) -> Vector2:
	return _w.ev.pos(k)


func event_room(k: int) -> int:
	return _w.ev.room[k]


## The curse room's altar (a pedestal index), or -1 on a floor without a curse room.
func event_curse_altar() -> int:
	return _w.ev.curse_k


## The curse room (a room index), or -1.
func event_curse_room() -> int:
	return _w.ev.room[_w.ev.curse_k] if _w.ev.curse_k >= 0 else -1


## Whether the curse room is a room of its own (CurseRoom.furnish; false on a floor built under
## N17's rules, whose curse room kept its interior).
func curse_room_furnished() -> bool:
	return _w.floor_layout != null and _w.floor_layout.curse_room >= 0


## The curse room's crystal clusters as [centre: Vector2, half side (m)] (the altar's footprint left out).
func curse_room_crystals() -> Array:
	var out: Array = []
	if _w.floor_layout == null or _w.floor_layout.curse_room < 0:
		return out
	var solids := _w.floor_layout.curse_solids
	for i in range(1, solids.size()):
		out.append([solids[i].center, solids[i].half.x])
	return out


## EVENT_READY, EVENT_ACTIVE (a fight or a defence running) or EVENT_DONE.
func event_state(k: int) -> int:
	return _w.ev.state[k]


func event_name_key(k: int) -> StringName:
	return Events.table(_w, k).name_key


func event_desc_key(k: int) -> StringName:
	return Events.table(_w, k).desc_key


## The pedestal the interact button would open now (the sim's own choice), or -1.
func event_in_reach() -> int:
	return Events.nearest(_w) if not choosing() else -1


## True while an event panel is open (the world waits for the choice).
func event_open() -> bool:
	return _w.ev.open >= 0


func event_open_index() -> int:
	return _w.ev.open


func event_choice_count(k: int) -> int:
	return Events.table(_w, k).choice_count()


func event_choice_label(k: int, c: int) -> StringName:
	return Events.table(_w, k).labels[c]


## EVENT_COST_*.
func event_choice_cost(k: int, c: int) -> int:
	return Events.table(_w, k).cost[c]


## The cost's number as shown: percent of max HP (HP, MAX_HP), shards now (SHARDS), enemies (FIGHT), seconds
## (DEFEND); 0 otherwise.
func event_choice_cost_value(k: int, c: int) -> int:
	var t := Events.table(_w, k)
	match t.cost[c]:
		Events.Cost.HP, Events.Cost.MAX_HP:
			return t.cost_amount[c] / 10
		Events.Cost.SHARDS:
			return Events.shard_cost(_w, k, c)
		Events.Cost.DEFEND:
			return t.cost_amount[c] / SimTick.TICKS_PER_SECOND
	return t.cost_amount[c]


## Events.Reward: card rewards show their rolled card (event_choice_card); the rest are EVENT_REWARD_*.
func event_choice_reward(k: int, c: int) -> int:
	return Events.table(_w, k).reward[c]


## The reward's number as shown: percent of Overclock damage, or shards (x the floor).
func event_choice_reward_value(k: int, c: int) -> int:
	var t := Events.table(_w, k)
	if t.reward[c] == Events.Reward.OVERCLOCK:
		return t.reward_amount[c] / 10
	return t.reward_amount[c] * maxi(1, _w.floor_index)


## The card the choice gives (a card code for card_info), or -1 (not a card, or not rolled yet).
func event_choice_card(k: int, c: int) -> int:
	return _w.ev.roll_card[k * Events.MAX_CHOICES + c]


## The curse the choice carries (an index for curse_* reads), or -1.
func event_choice_curse(k: int, c: int) -> int:
	return _w.ev.roll_curse[k * Events.MAX_CHOICES + c]


## EVENT_BLOCK_OK, or why the sim would refuse the choice now.
func event_choice_block(k: int, c: int) -> int:
	return Events.block(_w, k, c)


## The tick a fight or defence last finished (-1 none).
func event_done_tick() -> int:
	return _w.ev.done_tick


## The Beacon has a dedicated receipt. Ignore only its own pickup in the generic ticker,
## even if an ordinary pickup of the same card arrived on that tick.
func is_beacon_pickup(e: SimEvent) -> bool:
	var k := _w.ev.done_pedestal
	return (
		k >= 0
		and e.tick == _w.ev.done_tick
		and e.source_id == _w.ev.ids[k]
		and event_choice_reward(k, 0) == EVENT_REWARD_POWER
	)


## This grant is provisional until the player accepts the Three of a Kind exchange.
func beacon_waiting() -> bool:
	var k := _w.ev.done_pedestal
	return (
		k >= 0
		and _w.swap_source == BuildSlots.Source.GRANT
		and challenge_swap()
		and event_choice_reward(k, 0) == EVENT_REWARD_POWER
		and event_choice_card(k, 0) == _w.swap_code
	)


## The charge that just completed. Its roll is the final grant, never a new draw.
func beacon_received(index: int = -1) -> int:
	var k := _w.ev.done_pedestal
	if k < 0 or (index >= 0 and index != k) or event_choice_reward(k, 0) != EVENT_REWARD_POWER:
		return -1
	var code := event_choice_card(k, 0)
	# Three of a Kind can defer the grant until the player accepts a swap.
	if code >= 0 and Offers.type_of(code) == Offers.POWER:
		if RunPowers.copies(_w, Offers.power_of(code)) == 0:
			return -1
	return code


## The pedestal being defended (-1 none), the share held (0..1) and the ring's radius.
func event_defend() -> int:
	return _w.ev.defend


func event_defend_progress() -> float:
	return float(_w.ev.defend_ticks) / maxf(1.0, _w.ev.defend_total)


func event_defend_radius_m() -> float:
	return _w.ev.rules.defend_radius_m


## Actor i is an elite (one of the three archetypes).
func actor_elite(i: int) -> bool:
	return EliteAi.is_elite_kind(_w.actors.kinds[i])


# --- v0.6.0 CU: core theft and the trade-off curses ---------------------------------------------------------------
## The card actor i's core holds (an Offers code for card_info), or -1 when it carries none.
func actor_core(i: int) -> int:
	# The Heart has anchors and no theft window. Preserve the seeded draw in CoreState.
	if _w.actors.kinds[i] == KIND_HEART_OF_THE_ABYSS:
		return -1
	var k := CoreTheft.entry_of(_w, _w.actors.ids[i])
	return _w.cores.card[k] if k >= 0 else -1


## Actor i carries a boss's (legendary) core.
func actor_core_boss(i: int) -> bool:
	if _w.actors.kinds[i] == KIND_HEART_OF_THE_ABYSS:
		return false
	var k := CoreTheft.entry_of(_w, _w.actors.ids[i])
	return k >= 0 and _w.cores.boss[k] == 1


## Actor i's steal window: ticks left (0 = shut), and its length.
func actor_steal_ticks(i: int) -> int:
	var k := CoreTheft.entry_of(_w, _w.actors.ids[i])
	return _w.cores.window_t[k] if k >= 0 else 0


func steal_window_ticks() -> int:
	return _w.ev.rules.core_window_ticks


## Elite actor i stands staggered (its own stagger; a boss's is boss_staggered).
func actor_core_staggered(i: int) -> bool:
	return CoreTheft.staggered(_w, i)


## The last steal (tick, card); -1 when none yet.
func steal_tick() -> int:
	return _w.cores.steal_tick


func steal_card() -> int:
	return _w.cores.steal_card


## Tunnel Vision: the minimap is off.
func minimap_blind() -> bool:
	return Curses.no_minimap(_w)


## Rooted's last dodge and Brittle's stun (ticks left; the tick it started); -1 when none yet.
func dodge_tick() -> int:
	return _w.cs.dodge_tick


func stun_ticks() -> int:
	return _w.cs.stun_t


func stun_tick() -> int:
	return _w.cs.stun_tick


## Curse c is a trade-off (it has an upside), and its upside's sentence key.
func curse_is_trade_off(c: int) -> bool:
	return c < _w.ev.curses.size() and _w.ev.curses[c].is_trade_off()


func curse_up_desc_key(c: int) -> StringName:
	return _w.ev.curses[c].up_desc_key if c < _w.ev.curses.size() else &""


## The numbers the curse sentences show (CurseLook): the drawback's and the upside's, as text (a percent, a count,
## or seconds for a stun).
func curse_value_text(c: int) -> String:
	if c >= _w.ev.curses.size():
		return ""
	var t := _w.ev.curses[c]
	return _effect_text(t.effect, t.amount)


func curse_up_value_text(c: int) -> String:
	if c >= _w.ev.curses.size() or not _w.ev.curses[c].is_trade_off():
		return ""
	var t := _w.ev.curses[c]
	return _effect_text(t.up_effect, t.up_amount)


static func _effect_text(effect: int, amount: int) -> String:
	match effect:
		Curses.Effect.NO_DASH, Curses.Effect.NO_MINIMAP:
			return str(amount)
		Curses.Effect.HIT_STUN:
			return str(snappedf(float(amount) / SimTick.TICKS_PER_SECOND, 0.01))
	return str(amount / 10)


## Threat T now (the curses held) and the run's peak so far (PD-05; M-THREAT).
func threat() -> int:
	return Curses.threat(_w)


func threat_peak() -> int:
	return maxi(_w.threat_peak, Curses.threat(_w))


## The curses held, in the order taken (curse indices).
func curses_owned() -> PackedInt32Array:
	return _w.curses_owned


func curse_id(c: int) -> StringName:
	return _w.ev.curses[c].id if c < _w.ev.curses.size() else &""


func curse_name_key(c: int) -> StringName:
	return _w.ev.curses[c].name_key if c < _w.ev.curses.size() else &""


func curse_desc_key(c: int) -> StringName:
	return _w.ev.curses[c].desc_key if c < _w.ev.curses.size() else &""


## The last curse taken (tick, curse) and lifted (tick, curse); -1 when none yet.
func curse_tick() -> int:
	return _w.ev.curse_tick


func curse_last() -> int:
	return _w.ev.curse_last


func cleanse_tick() -> int:
	return _w.ev.cleanse_tick


func cleanse_last() -> int:
	return _w.ev.cleanse_last


## The curse on card k of the open 3-card choice (a cursed chest card), or -1.
func choice_curse(k: int) -> int:
	return Curses.offer_curse(_w, _w.choosing, k) if choosing() else -1


# --- Shop (v0.5.0 SH; Shop) --------------------------------------------------------------------------------------
## The floor has a shop terminal.
func has_shop() -> bool:
	return Shop.present(_w)


func shop_pos() -> Vector2:
	return _w.shop.pos


func shop_room() -> int:
	return _w.shop.room


## The terminal's facing (1/4096 turns; toward its room's first doorway).
func shop_angle() -> int:
	return _w.floor_layout.shop_angle if _w.floor_layout != null else 0


## The shop stands in its biome's shop room, a tent stall (false: the terminal).
func shop_stall() -> bool:
	return _w.floor_layout != null and _w.floor_layout.shop_layout != &"" and Shop.present(_w)


## Where you stand to use the shop (ShopPlacement.front: in front of the terminal's screen or the stall's counter).
func shop_front() -> Vector2:
	return ShopPlacement.front(_w.floor_layout) if _w.floor_layout != null else _w.shop.pos


## The shop room's layout id (&"" for the terminal).
func shop_layout() -> StringName:
	return _w.floor_layout.shop_layout if _w.floor_layout != null else &""


## The shop room's own pieces (the stall, its goods, sacks and lanterns) for ShopStallView.
func shop_piece_count() -> int:
	return _w.floor_layout.shop_props.size() if shop_stall() else 0


## Piece i: {"piece": StringName, "pos": Vector2, "angle": int (1/4096), "size": Vector2 (m: x along the angle's
## direction, y across it), "height": float (m; 0 = its own), "solid": bool, "on": the piece a drawn one stands on
## (&"" for none), "on_height": that piece's height (m; 0 = the kit's own, -1 for none)}.
func shop_piece(i: int) -> Dictionary:
	var p: Array = _w.floor_layout.shop_props[i]
	return {
		"piece": p[0],
		"pos": p[1],
		"angle": p[2],
		"size": p[3],
		"height": p[4],
		"solid": p[5],
		"on": p[6],
		"on_height": p[7],
	}


func shop_in_reach() -> bool:
	return Shop.in_reach(_w)


## The shop's panel is open (the world waits on it).
func shop_open() -> bool:
	return _w.shop.open


## The last refused shop action's tick (-1 when none).
func shop_denied_tick() -> int:
	return _w.shop.denied_tick


## Everything the shop panel shows (Shop.read): stock (code, sold, price, can_apply, affordable), heal (price,
## amount, used), reroll (price, rerolls) and the last action / refusal.
func shop() -> Dictionary:
	return Shop.read(_w)


## The physical shrine, the recipe book and the live, world-space fusion effects.
func fusion_shrine() -> Dictionary:
	return FusionShrine.read(_w)


func fusion_open() -> bool:
	return _w.forge.open


func fusion_recipes() -> Array[Dictionary]:
	return FusionShrine.recipes(_w)


func fusion_count() -> int:
	return _w.fusions.size() / Fusions.STRIDE


func fusion_id(slot: int) -> StringName:
	return FusionRecipes.id(_w.fusions[slot * Fusions.STRIDE])


func fusion_effects() -> Array[Dictionary]:
	return _w.forge.marks


# --- The shared interactables (v0.9.0 IX; Interactables) ---------------------------------------------------
## The registry's entry the interact press would go to now, or -1: none in reach, the hero dead, a choice open, or a
## system earlier in World.step's order (a reward, an event, the shop, the shrine, the boss door) takes the press.
func interactable_in_reach() -> int:
	if _w.player_dead() or choosing() or fusion_open():
		return -1
	if reward_in_reach() >= 0 or event_in_reach() >= 0 or shop_in_reach() or gamble_in_reach():
		return -1
	if boss_door_in_reach():
		return -1
	return _w.interactables.in_reach(player_pos(), _w)


## The shared prompt's string key (&"" when the press would reach no interactable).
func interact_prompt_key() -> StringName:
	var i := interactable_in_reach()
	if i < 0:
		return &""
	return Interactables.prompt_key(_w, i)


## v0.9.0 SH, HF: the numbers formatted into the shared prompt (a shrine's cost, the fountain's heal); [] for none.
func interact_prompt_args() -> Array:
	var i := interactable_in_reach()
	if i < 0:
		return []
	return Interactables.prompt_args(_w, i)


func room_device_count() -> int:
	return _w.interactables.devices.size()


func room_device(k: int) -> Dictionary:
	var r := _w.interactables
	var site := r.devices[k]
	var slot: int = site.slot
	return {
		"slot": slot,
		"style": Interactables.PROMPT_KEYS[r.kind[slot]],
		"goal": site.goal,
		"pins": (site.pins as PackedVector2Array).duplicate(),
		"root_delay": RoomDevices.ROOT_DELAY,
		"bell_delay": RoomDevices.BELL_DELAY,
		"wave_speed": RoomDevices.WAVE_M / RoomDevices.WAVE_TICKS,
		"drum_speed": RoomDevices.DRUM_SPEED,
	}


func interactable_pos(i: int) -> Vector2:
	return _w.interactables.pos[i]


## Entry i's state (a switch: 0 off, 1 on).
func interactable_state(i: int) -> int:
	return _w.interactables.state[i]


func interactable_enabled(i: int) -> bool:
	return _w.interactables.enabled[i] == 1


## The tick entry i was last pressed (-1 never).
func interactable_press_tick(i: int) -> int:
	return _w.interactables.press_tick[i]


# --- The timed door (v0.9.0 TD; TimedDoor) -----------------------------------------------------------------
## The floor has a timed door to a secret room.
func has_timed_door() -> bool:
	return _w.timed != null


## Its state (TIMED_*; -1 without one).
func timed_door_state() -> int:
	return _w.timed.state if _w.timed != null else -1


## The doorway it shuts: its centre, the direction from the host into the secret room (1/4096 turns), its slab.
func timed_door_center() -> Vector2:
	return _w.floor_layout.door_centers[_w.floor_layout.timed_door]


func timed_door_angle() -> int:
	var f := _w.floor_layout
	var a := f.door_angles[f.timed_door]
	return a if f.door_rooms[f.timed_door].x == f.timed_host else (a + 2048) % 4096


func timed_door_width() -> float:
	return _w.floor_layout.door_widths[_w.floor_layout.timed_door]


func timed_door_depth() -> float:
	return _w.floor_layout.door_depths[_w.floor_layout.timed_door]


## The ticks the door opened and shut last (-1 not yet), its timer and the ticks left on it (0 unless open).
func timed_open_tick() -> int:
	return _w.timed.open_tick if _w.timed != null else -1


func timed_shut_tick() -> int:
	return _w.timed.shut_tick if _w.timed != null else -1


func timed_timer_ticks() -> int:
	return _w.timed.open_ticks if _w.timed != null else 0


## How many times the door has opened (0: never, the secret room still unseen).
func timed_opened() -> int:
	return _w.timed.opened if _w.timed != null else 0


## The door's switches: their count and each one's registry entry (interactable_pos, interactable_state).
func timed_switch_count() -> int:
	return _w.timed.switches.size() if _w.timed != null else 0


func timed_switch_entry(k: int) -> int:
	return _w.timed.switches[k]


## The lever inside the secret room (its registry entry, -1 without one).
func timed_lever_entry() -> int:
	return _w.timed.lever if _w.timed != null else -1


## The secret room and the room before it (the switches' room), -1 without a door.
func timed_room() -> int:
	return _w.floor_layout.timed_room if _w.timed != null else -1


func timed_host() -> int:
	return _w.floor_layout.timed_host if _w.timed != null else -1


## The room not drawn, lit or
## shown on the minimap yet (-1 none): the secret room until its door first opens.
func hidden_room() -> int:
	if _w.timed == null or _w.timed.opened > 0:
		return -1
	return _w.floor_layout.timed_room


## Q23; Secrets.hidden_rooms: every secret room not drawn, lit or shown on the minimap yet (the timed door's
## until it first opens, the rune puzzle's until it is solved), ascending by kind.
func hidden_rooms() -> PackedInt32Array:
	return Secrets.hidden_rooms(_w)


## Room `room`'s cells in metres, grid line to grid line (Rect2() for -1).
func room_cells_rect(room: int) -> Rect2:
	if room < 0:
		return Rect2()
	return _w.floor_layout.cell_rect(_w.floor_layout.room_cells[room])


## Reward i stands in a hidden room (not drawn yet).
func reward_hidden(i: int) -> bool:
	var rooms := hidden_rooms()
	return not rooms.is_empty() and rooms.has(_w.floor_layout.room_of(_w.rewards.pos(i)))


# --- The rune puzzle (v0.9.0 RA; RuneAlignment) ----------------------------------------------------------------
## The floor has a rune puzzle.
func has_rune_puzzle() -> bool:
	return _w.runes != null


## Its hidden room and the room before it (the pillars' room), -1 without one.
func rune_room() -> int:
	return _w.floor_layout.rune_room if _w.runes != null else -1


func rune_host() -> int:
	return _w.floor_layout.rune_host if _w.runes != null else -1


## The pillars: their count, each one's registry entry (interactable_pos, interactable_press_tick), the face it shows
## (0..3) and the face the carving asks of it.
func rune_pillar_count() -> int:
	return _w.runes.pillars.size() if _w.runes != null else 0


func rune_pillar_entry(k: int) -> int:
	return _w.runes.pillars[k]


func rune_face(k: int) -> int:
	return _w.interactables.state[_w.runes.pillars[k]]


func rune_target(k: int) -> int:
	return _w.runes.target[k]


## Solved (every pillar on its target), and the tick it was (-1 not yet).
func rune_solved() -> bool:
	return _w.runes != null and _w.runes.solved == 1


func rune_solve_tick() -> int:
	return _w.runes.solve_tick if _w.runes != null else -1


## The sealed doorway: its centre, the direction from the host into the hidden room (1/4096 turns), width, depth.
func rune_door_center() -> Vector2:
	return _w.floor_layout.door_centers[_w.floor_layout.rune_door]


func rune_door_angle() -> int:
	var f := _w.floor_layout
	var a := f.door_angles[f.rune_door]
	return a if f.door_rooms[f.rune_door].x == f.rune_host else (a + 2048) % 4096


func rune_door_width() -> float:
	return _w.floor_layout.door_widths[_w.floor_layout.rune_door]


# --- The purple runes (v0.9.0 DP; PurpleRunes) ----------------------------------------------------------------
## The floor has a purple-rune room: its room, its dais's spot and registry entry, whether awakened and when.
func has_purple_runes() -> bool:
	return _w.purple != null


func purple_room() -> int:
	return _w.floor_layout.purple_room if _w.purple != null else -1


func purple_dais_pos() -> Vector2:
	return _w.floor_layout.purple_pos if _w.purple != null else Vector2.ZERO


func purple_lit() -> bool:
	return _w.purple != null and _w.purple.lit == 1


func purple_lit_tick() -> int:
	return _w.purple.lit_tick if _w.purple != null else -1


## The boss room may show the Deep gate on this floor: it has it now (has_deep_portal), or its purple runes may still
## earn it (its spot is placed). The views build the gate up front; it stands sealed (unseen) until it opens.
func deep_portal_site() -> bool:
	if has_deep_portal():
		return true
	return _w.purple != null and _w.floor_layout != null and _w.floor_layout.has_deep_portal


# --- The heart room and the relics (v0.11.0 O14b; HeartRoom, Relics) ------------------------------------------------
## The final approach holds the hidden room under the throne.
func heart_room() -> bool:
	return _w.heart != null and _w.floor_layout != null and _w.floor_layout.heart_room >= 0


## Its interior, its walls (the pedestal and the slab are among them), the pedestal, the rune slab and the sealed door
## (its centre on the far wall and the way it faces into the room).
func heart_room_rect() -> Rect2:
	return _w.floor_layout.rooms[_w.floor_layout.heart_room] if heart_room() else Rect2()


func heart_walls() -> Array[Obb]:
	var out: Array[Obb] = []
	if heart_room():
		var f := _w.floor_layout
		for i in range(f.heart_wall_first, f.walls.size()):
			out.append(f.walls[i])
	return out


func heart_pedestal_pos() -> Vector2:
	return _w.floor_layout.heart_pedestal if heart_room() else Vector2.ZERO


func heart_slab_pos() -> Vector2:
	return _w.floor_layout.heart_slab if heart_room() else Vector2.ZERO


func heart_door_pos() -> Vector2:
	return _w.floor_layout.heart_door if heart_room() else Vector2.ZERO


func heart_door_angle() -> int:
	return _w.floor_layout.heart_door_angle if heart_room() else 0


## The room's wall thickness, the slab's half size (along the far wall, off it) and the pedestal's half side (m).
func heart_wall_thickness() -> float:
	return FinalArena.WALL_HALF * 2.0


func heart_slab_half() -> Vector2:
	return FinalArena.HEART_SLAB_HALF


func heart_pedestal_half() -> float:
	return FinalArena.HEART_PEDESTAL_HALF_M


## The relic still lies on the pedestal; the tick it was taken (-1 not here).
func heart_relic_here() -> bool:
	return heart_room() and _w.heart.relic_here(_w)


## The door is sealed (N2: the remembered Crown not yet built), and the hero stands within its reach.
func heart_door_sealed() -> bool:
	return heart_room() and _w.heart.door == HeartRoom.Door.SEALED


func heart_door_near() -> bool:
	return heart_room() and Kin.length(player_pos() - heart_door_pos()) <= HeartRoom.DOOR_REACH_M


## Relic `k` (Relics index) is held; its uses this run; the last saved blow's tick (-1 none), where it pulsed and the
## ring's radius.
func relic_held(k: int = Relics.CITY_HEART) -> bool:
	return Relics.held(_w, k)


func relic_pulse_tick() -> int:
	return _w.relic_pulse_tick


func relic_pulse_pos() -> Vector2:
	return _w.relic_pulse_pos


func relic_ring_radius(k: int = Relics.CITY_HEART) -> float:
	var t := Relics.table(_w, k)
	return t.ring_radius_m if t != null else 0.0


func relic_id(k: int) -> StringName:
	var t := Relics.table(_w, k)
	return t.id if t != null else &""


func relic_count() -> int:
	return _w.relics.size()


# --- The destructibles (v0.9.0 DX; Breakables) -----------------------------------------------------------------
## The floor has a cracked wall before a dead end.
func has_cracked_wall() -> bool:
	return _w.breakables != null and _w.breakables.has_crack()


## Its hidden room and the room before it (-1 without one).
func crack_room() -> int:
	return _w.floor_layout.crack_room if has_cracked_wall() else -1


func crack_host() -> int:
	return _w.floor_layout.crack_host if has_cracked_wall() else -1


## The doorway the wall fills: its centre, the direction from the host into the hidden room, width, depth.
func crack_door_center() -> Vector2:
	return _w.floor_layout.door_centers[_w.floor_layout.crack_door]


func crack_door_angle() -> int:
	var f := _w.floor_layout
	var a := f.door_angles[f.crack_door]
	return a if f.door_rooms[f.crack_door].x == f.crack_host else (a + 2048) % 4096


func crack_door_width() -> float:
	return _w.floor_layout.door_widths[_w.floor_layout.crack_door]


func crack_door_depth() -> float:
	return _w.floor_layout.door_depths[_w.floor_layout.crack_door]


## The clue only appears directly in front of the damaged stones. Props
## and the secret room never advertise it from behind an adjoining wall.
func crack_in_reach() -> bool:
	if not has_cracked_wall() or crack_broken() or arriving() or player_dead() or _w.is_dashing():
		return false
	var d := player_pos() - crack_door_center()
	if d.length_squared() > 9.0:
		return false
	var inward := Kin.dir(crack_door_angle())
	var distance := -d.dot(inward) - 0.5 * crack_door_depth()
	if distance < 0.0 or distance > 1.48:
		return false
	if absf(d.dot(Vector2(-inward.y, inward.x))) > crack_door_width() * 0.43:
		return false
	return _w.sees(player_pos(), player_pos() + inward * maxf(0.0, distance - 0.08))


## Integrity (including partially worn old saves), discovery and impact ticks.
func crack_hp() -> int:
	return _w.breakables.crack_hp if has_cracked_wall() else 0


func crack_max() -> int:
	return _w.breakables.crack_max if has_cracked_wall() else 0


func crack_broken() -> bool:
	return has_cracked_wall() and _w.breakables.crack_broken == 1


func crack_hit_tick() -> int:
	return _w.breakables.crack_hit_tick if has_cracked_wall() else -1


func crack_break_tick() -> int:
	return _w.breakables.crack_break_tick if has_cracked_wall() else -1


## The props (containers and explosive barrels): their count, where each stands, its kind (BREAKABLE_*), whether it
## broke (or blew) and when, and a barrel's fuse (lit tick, -1 not; burning now).
func breakable_count() -> int:
	return _w.breakables.pos.size() if _w.breakables != null else 0


func breakable_pos(i: int) -> Vector2:
	return _w.breakables.pos[i]


func breakable_kind(i: int) -> int:
	return _w.breakables.kind[i]


func breakable_broken(i: int) -> bool:
	return _w.breakables.broken[i] == 1


func breakable_fuse_tick(i: int) -> int:
	return _w.breakables.fuse_tick[i]


func breakable_fusing(i: int) -> bool:
	return _w.breakables.fusing(i)


## The barrels' fuse (ticks) and blast radius (m).
func barrel_fuse_ticks() -> int:
	return _w.breakables.fuse_ticks if _w.breakables != null else 0


func barrel_radius() -> float:
	return _w.breakables.radius_m if _w.breakables != null else 0.0


## Q29b, hidden rune markings: every secret's doorway (the timed door's, the rune puzzle's, the cracked
## wall's), each {center, angle (from the room before it into the secret room), width, depth}.
func secret_doors() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if has_timed_door():
		out.append(_door_of(_w.floor_layout.timed_door, timed_door_angle()))
	if has_rune_puzzle():
		out.append(_door_of(_w.floor_layout.rune_door, rune_door_angle()))
	if has_cracked_wall():
		out.append(_door_of(_w.floor_layout.crack_door, crack_door_angle()))
	return out


func _door_of(d: int, angle: int) -> Dictionary:
	var f := _w.floor_layout
	return {
		"center": f.door_centers[d],
		"angle": angle,
		"width": f.door_widths[d],
		"depth": f.door_depths[d]
	}


# --- The rune affinity (v0.9.0 RB; Affinities) ------------------------------------------------------------------
## The run's rune affinity's id (&"" for None).
func affinity_id() -> StringName:
	return _w.affinity.table.id if _w.affinity != null else &""


## A5 Guardian: the wards a floor starts with (0: the affinity has none), those still up, and the tick the last one
## broke (-1: none yet).
func affinity_ward_charges() -> int:
	return _w.affinity.table.ward_charges if _w.affinity != null else 0


func affinity_ward() -> int:
	return _w.affinity.ward if _w.affinity != null else 0


func affinity_ward_tick() -> int:
	return _w.affinity.ward_tick if _w.affinity != null else -1


## A4 Astral: how near (m) a secret pulses (0: off), and whether the minimap marks a secret's room once entered.
func affinity_sense_m() -> float:
	return _w.affinity.table.secret_sense_m if _w.affinity != null else 0.0


func cartographer() -> bool:
	return _w.soul != null and _w.soul.id == BoundSoul.CARTOGRAPHER


func affinity_maps_secrets() -> bool:
	return _w.affinity != null and _w.affinity.table.map_secrets


## A4 Astral: every secret on the floor as {pos (its doorway's centre), room (the room that holds its way in), found
## (opened, solved or broken)}: the timed door's, the rune puzzle's, the cracked wall's.
func secret_spots() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var f := _w.floor_layout
	if has_timed_door():
		out.append(
			{
				"pos": f.door_centers[f.timed_door],
				"room": timed_host(),
				"found": timed_opened() > 0 or timed_shut_tick() >= 0
			}
		)
	if has_rune_puzzle():
		out.append(
			{"pos": f.door_centers[f.rune_door], "room": rune_host(), "found": rune_solved()}
		)
	if has_cracked_wall():
		out.append(
			{"pos": f.door_centers[f.crack_door], "room": crack_host(), "found": crack_broken()}
		)
	return out


# --- The Lockdowns (v0.9.0 LK; Lockdowns) --------------------------------------------------------------------
## The floor has Lockdown rooms.
func has_lockdowns() -> bool:
	return _w.lockdown != null


# --- Shrines and the healing fountain (v0.9.0 SH, HF; Shrines) ------------------------------------------------
## The floor has a shrine of any kind (Fortune is the gamble shrine; Blood and Chaos stand on its site).
func has_shrine_site() -> bool:
	return _w.gamble_id >= 0


## The floor has a Blood or Chaos shrine or a healing fountain (World.shrine).
func has_shrines() -> bool:
	return _w.shrine != null


## The floor's shrine kind (ShrineTable.Kind: FORTUNE, BLOOD, CHAOS; Fortune also when there is none).
func shrine_kind() -> int:
	return Shrines.kind_of(_w)


## The Blood or Chaos shrine and the fountain now (Shrines.read); {} without either.
func shrine() -> Dictionary:
	return Shrines.read(_w) if _w.shrine != null else {}


## The Lockdowns now (Lockdowns.read: rooms, kinds, the sealed one, its formations, the strikes, those opened).
func lockdown() -> Dictionary:
	return Lockdowns.read(_w)


## Room `room`'s doorways (each {center, angle, width, depth}), for the bars.
func lockdown_doors(room: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if _w.floor_layout == null:
		return out
	for d in ArenaRooms.doors_of(_w.floor_layout, room):
		out.append(_door_of(d, _w.floor_layout.door_angles[d]))
	return out


## Puzzle calm: the hero stands in an unsolved puzzle's room (new packs at a quarter of the rate).
func puzzle_calm() -> bool:
	return Interactables.calm_now(_w)


# --- The elites (v0.9.0 EL; Elites, EliteAi) ----------------------------------------------------------------------
## Actor `kind` is an elite archetype (the Breaker, the Rift Hunter, the Conduit).
static func is_elite_kind(kind: int) -> bool:
	return EliteAi.is_elite_kind(kind)


## The elite actor i's name (a locale key: its bar's label), else &"".
func elite_name_key(i: int) -> StringName:
	var t := _w.enemy_table(_w.actors.kinds[i])
	return t.name_key if t != null and t.elite != null else &""


## Which attack elite actor i is making or last made: ELITE_ABILITY or ELITE_BASIC.
func elite_attack(i: int) -> int:
	return _w.actors.pick[i]


## The Rift Hunter i has vanished (no body until it reappears on its mark).
func elite_vanished(i: int) -> bool:
	return EliteAi.vanished(_w, i)


## Elite actor i is in its punish window (stuck, overloaded): its hits take more.
func elite_vulnerable(i: int) -> bool:
	return EliteAi.vulnerable(_w, i)


## Remaining banner integrity or tension of a hooked line, normalised.
func elite_special(i: int) -> float:
	var a := _w.actors
	if ElitePatterns.planted(a, i):
		return a.lock_len[i] / ElitePatterns.banner_hp(a, i)
	if a.kinds[i] == KIND_HARPOONER and a.state[i] == STATE_ACTIVE and a.lock_len[i] > 0:
		return clampf(float(a.state_t[i] + 1) / ElitePatterns.SLACK, 0, 1)
	return 0.0


func harpoon_tip(i: int, reel_to := Vector2.INF) -> Vector2:
	var a := _w.actors
	if a.state[i] == STATE_ACTIVE and a.lock_len[i] > 0:
		return player_pos()
	if a.lock_len[i] < 0 and a.state[i] == STATE_ACTIVE:
		return ElitePatterns.origin(a, i)  # Reeling starts on recovery, not at the slack age.
	if a.lock_len[i] < 0 and a.state[i] == STATE_RECOVER:
		var ratio := float(a.state_t[i]) / EliteAi.table_of(_w, i).recover_ticks
		return ElitePatterns.origin(a, i).lerp(
			a.pos(i) if reel_to == Vector2.INF else reel_to, ratio
		)
	return Vector2.INF


## Signed turn from the locked lunge to the follow-up. Read the same value
## during windup, contact and recovery so an offscreen approach cannot flip it.
func duel_sweep_turn(i: int) -> int:
	return ElitePatterns.sweep_turn(_w, i)


func duel_travel_ticks(i: int) -> int:
	var a := _w.actors
	var total := ceili(maxf(a.lock_len[i], 0) / ElitePatterns.LUNGE)
	if a.state[i] == STATE_ACTIVE:
		total -= a.state_t[i] + 1
	return maxi(0, total)


## A wide cut only hits on entry. Its original warning gives the contact
## shape even on Continue and if a renderer skipped that single active tick.
func elite_sweep(i: int) -> Dictionary:
	var a := _w.actors
	if a.kinds[i] != KIND_IRON_DUELIST and a.kinds[i] != KIND_STANDARD_BEARER:
		return {}
	if a.pick[i] != ELITE_BASIC:
		return {}
	var recovering := a.state[i] == STATE_RECOVER and a.state_t[i] < 3
	if a.state[i] != STATE_ACTIVE and not recovering:
		return {}
	return ElitePatterns.warning(_w, i, EliteAi.table_of(_w, i), {})


func guard_radius(i: int) -> float:
	return EliteAi.table_of(_w, i).range_m


## The Conduit i's beam while it fires (and a moment after), else null.
func elite_beam(i: int) -> Obb:
	return EliteAi.beam_now(_w, i)


func breaker_charging(i: int) -> bool:
	return Breaker.charging(_w.actors, i)


func breaker_connected(i: int) -> bool:
	return breaker_charging(i) and _w.actors.lock_len[i] < 0


func breaker_waves(i: int) -> Dictionary:
	return Breaker.read(_w, i)


## The floor's elites now: {"active": false} on a floor that never had one, else the elite rooms (and which arrived),
## the elites alive, the last arrival (tick, id, pos) and the last kill (tick, pos, whether its card dropped).
func elites() -> Dictionary:
	var s := _w.elites
	if s == null:
		return {"active": false}
	return {
		"active": true,
		"rooms": s.rooms.duplicate(),
		"spawned": s.room_spawned.duplicate(),
		"ids": s.ids.duplicate(),
		"alive": s.size(),
		"arrive_tick": s.arrive_tick,
		"arrive_id": s.arrive_id,
		"arrive_pos": s.arrive_pos,
		"kill_tick": s.kill_tick,
		"kill_pos": s.kill_pos,
		"kill_dropped": s.kill_dropped,
	}


## The floor holds collectibles (armed at setup; Collectibles).
func has_collectibles() -> bool:
	return _w.collect != null


## The floor's collectibles, one per entry: {id, source (Collectibles.Source), pos, shown_tick, taken_tick}
## (shown_tick -1: its source hasn't given it yet; taken_tick -1: not taken). Empty without any.
func collectibles() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var c := _w.collect
	if c == null:
		return out
	for k in c.size():
		(
			out
			. append(
				{
					"id": StringName(c.ids[k]),
					"source": c.source[k],
					"pos": c.pos[k],
					"shown_tick": c.shown_tick[k],
					"taken_tick": c.taken_tick[k],
				}
			)
		)
	return out


## The collectibles the hero took on this floor (their ids).
func collectibles_taken() -> PackedStringArray:
	return _w.collect.taken_ids() if _w.collect != null else PackedStringArray()


## Stress Mark: the sides marked on actor `i` (bits 0 up, 1 right, 2 down, 3 left on the screen).
func stress_mask(i: int) -> int:
	return StressMarks.mask_of(_w, i)


## The radius (m) within which marks are shown, 0 without the card.
func stress_radius_m() -> float:
	var idx := StressMarks.card(_w)
	return 0.0 if idx < 0 else _w.item_tables[idx].mark_radius_m


## The unit vector from an enemy out to screen side `side` (0 up, 1 right, 2 down, 3 left).
static func stress_side_dir(side: int) -> Vector2:
	return StressMarks.side_dir(side)


## The side's angle on the sim plane (1/4096 turn).
static func stress_side_angle(side: int) -> int:
	return StressMarks.SIDE_ANGLES[side]


# --- v0.11.0 O9: the horde critters and their surges (Surges) ------------------------------------------------------
## Surges begun on this floor (the HUD's line: one more each time a surge begins).
func surges_started() -> int:
	return Surges.started(_w)


## True while a surge's window is open.
func surge_running() -> bool:
	return Surges.running(_w)


## The floor's horde critter kind (-1: none).
func critter_kind() -> int:
	return _w.critter_kind


## A horde critter kind (contact damage only).
static func is_critter_kind(kind: int) -> bool:
	return EnemyAi.is_critter(kind)


# --- v0.11.0 O9c: the actor store's columns, whole (CritterCrowd reads a surge's rows straight from them: no call per
# actor per field). Packed arrays are copy-on-write: a view reading one never changes the world's (EI-07).
func actor_ids_column() -> PackedInt32Array:
	return _w.actors.ids


func actor_teams_column() -> PackedInt32Array:
	return _w.actors.teams


func actor_dead_column() -> PackedInt32Array:
	return _w.actors.dead


func actor_kinds_column() -> PackedInt32Array:
	return _w.actors.kinds


func actor_pos_x_column() -> PackedFloat32Array:
	return _w.actors.pos_x


func actor_pos_y_column() -> PackedFloat32Array:
	return _w.actors.pos_y


func actor_facing_column() -> PackedInt32Array:
	return _w.actors.facing


func actor_state_column() -> PackedInt32Array:
	var z := _w.boss_fight.abyss
	if z != null and z.trial == AbyssState.Trial.DEFENSE:
		var states := _w.actors.state.duplicate()
		for i in range(1, states.size()):
			if (
				states[i] >= AbyssSiege.ARRIVE
				and _w.actors.kinds[i] == ActorStore.Kind.VOID_STALKER
			):
				states[i] = AbyssSiege.vat_state(states[i])
		return states
	return _w.actors.state


func actor_hp_column() -> PackedInt32Array:
	return _w.actors.hp


func actor_max_hp_column() -> PackedInt32Array:
	return _w.actors.max_hp


# --- The Starfall signatures (v0.11.0 O13d; StarfallKinds) ----------------------------------------------------------
## Star Warper i's star while it winds up: [centre (Vector2), the strike's radius, the star's own radius, progress
## 0..1000]; [] when it has none (not winding up, or no Warper).
func warper_star(i: int) -> Array:
	if (
		not StarfallKinds.is_warper(_w.actors.kinds[i])
		or _w.actors.state[i] != EnemyAi.State.WINDUP
	):
		return []
	var sd := StarfallKinds.star_disc(_w, i)
	var t := _w.enemy_table(_w.actors.kinds[i])
	var progress := clampi(_w.actors.state_t[i] * 1000 / maxi(1, _w.actors.windup[i]), 0, 1000)
	return [sd[0], sd[1], t.mark_radius_m, progress]


## Whether Star Warper i is stunned (the hero stood on its star).
func warper_stunned(i: int) -> bool:
	return StarfallKinds.stunned(_w, i)


## 0..1: how strongly Gravity Node i draws the hero now (its pull's share of its centre's; 0 outside its reach).
func gravity_hero_pull(i: int) -> float:
	if not StarfallKinds.is_node(_w.actors.kinds[i]):
		return 0.0
	var t := _w.enemy_table(_w.actors.kinds[i])
	if t == null or t.hero_pull <= 0.0:
		return 0.0
	return StarfallKinds.hero_pull_of(_w, i) / t.hero_pull


## Gravity Node i's reach on the hero (m); 0 for any other actor.
func gravity_hero_reach(i: int) -> float:
	if not StarfallKinds.is_node(_w.actors.kinds[i]):
		return 0.0
	var t := _w.enemy_table(_w.actors.kinds[i])
	return t.hero_pull_radius_m if t != null else 0.0


## Gravity Node i's pull reach (m); 0 for any other actor.
func gravity_reach(i: int) -> float:
	if not StarfallKinds.is_node(_w.actors.kinds[i]):
		return 0.0
	var t := _w.enemy_table(_w.actors.kinds[i])
	return t.pull_radius_m if t != null else 0.0


## The Twin Wardens' own mechanics: {} with no pair running them; else "lead" and "violet" (actor indices), "ward"
## {who, kind (&"" none, &"mirror", &"full"), centre and half_arc (1/4096 turns), left (the Mirror Ward's ticks, -1
## otherwise), broken, stun_left, return_in}, "swords" ([{from, to, half_width, cut, cut_in}] while Shadow Swords
## runs), "rift" ({} or {stage, rifts [{centre, radius, entry, exit (true only once the exit is marked)}], inside,
## exit_in, and once marked lane [from, to] and burst_radius}), "dash" (ticks left of the amber Warden's side dash)
## and, while he winds a charge up, "charge" {lane (Obb), end, radius, locked, progress, breaks}. The swords' rifts on
## the floor: boss_hazards. (BossWardens.state)
func boss_wardens() -> Dictionary:
	return BossWardens.state(_w)


## The bursts armed where a boss's charge ended, oldest first, each {"boss" (its actor index), "centre", "radius",
## "left" (ticks until it bursts), "progress" (0..1000)}. During the charge's wind-up the circle is its telegraph's
## "burst" {center, radius}. (BossChargeBurst.rows)
func boss_charge_bursts() -> Array:
	return BossChargeBurst.rows(_w)


## The Warlord's banner and duel: {} with no Warlord running them (before its second phase); else "boss", "running"
## and "next" (BossWarlord.NONE, BANNER, DUEL), "next_in" (ticks until the next is due, 0 due and waiting for the
## Warlord to be free, -1 while one runs), "held" (it casts and starts nothing), "banner" ({} or "cast" (0..1000, -1
## once planted), "centre", "radius", "left", "boss_inside", "hero_inside", "cooldown", "damage" (per mille)) and
## "duel" ({} or "stage" (BossDuel.CAST, CAGE, RECALL), "cast" (0..1000, -1 after), "centre", "radius" (the fence
## now), "from_radius", "to_radius", "left", "progress", "zone" ({} or "centre", "radius", "warn" 0..1000),
## "shield_down", "touch_m", "touching", "in_zone"). A charge's end circle is its telegraph's "burst".
## (BossWarlord.state)
func boss_warlord() -> Dictionary:
	return BossWarlord.state(_w)
