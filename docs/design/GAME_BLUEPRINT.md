# Game blueprint

The game's design, organized so it can be built in the order of [`../roadmap/ROADMAP.md`](../roadmap/ROADMAP.md).
The design sources are:
- the owner's *Roguelike Gap Analysis & Initial Development Roadmap v0.1*
  ([`ROGUELIKE_GAP_ANALYSIS_v0.1.md`](ROGUELIKE_GAP_ANALYSIS_v0.1.md), "GA"; the report itself is pending);
- its audit framework, the five design pillars
  ([`ROGUELIKE_AUDIT_FRAMEWORK.md`](ROGUELIKE_AUDIT_FRAMEWORK.md)), committed verbatim.

- **This file reorganizes the GA; it doesn't restate its numbers.** It cites them as `GA §n`, or as `GA: <topic>`,
  which the GA file's citation map resolves to a section.
- **Numbers written out here** are either owner decisions recorded in
  [`../architecture/LOCKED_DECISIONS.md`](../architecture/LOCKED_DECISIONS.md) (PD-xx), or exit-gate targets from
  the roadmap.
- **Where a section says "from GA",** the version that builds it reads the GA in its Phase 0 and fills the table
  here, in the same commit as its PLAN.

This file shares rank 2 of the authority order with LOCKED_DECISIONS ([`../../CLAUDE.md`](../../CLAUDE.md)).
Changing a design rule here goes through the owner, like a PD flip.

---

## A. Definition

**Pitch.** A real-time action roguelike in low-poly isometric 3D. You move and aim freely, and fight with a
primary attack, one utility skill (guard or a mobile skill) and a dash. Items are **engines**: each is a trigger, a
condition and a payoff, and together they change *how you act* within a few rooms. Danger rises only when you
choose it.

**Pillars:**
1. **A run changes how you act.** By Room 4 your build has an identity you can name, and it changes what you do
   with your hands: where you stand, when you dash, what you hit first.
2. **Readable chaos.** Fights get busy, but every hit you take has a cause you could see coming: a telegraph, a
   projectile, a field or a status.
3. **Every archetype finishes the fight.** Each engine (bleed, guard, and the ones that follow) has a renewable,
   scaling payoff from its first item, and no engine is the only way to win.

**How the pillars cover the audit framework's five:**

| Framework pillar | Where this design answers it |
|---|---|
| 1. Engine building vs. flat stats | Pillar 1; §D (Trigger → Condition → Payoff, the plain-support limit, no flat per-hit reduction) |
| 2. Polar archetypes (aggro vs. control) | Pillar 3; §D (bleed vs. guard as the first two engines); scorecard M-GAP |
| 3. Compressed progression; build identity by Room 3–4; punish the generalist | Pillar 1; §B (reward schedule); scorecard M-DIVERGE, M-ENGINE, M-GENERALIST; run length 30–60 min |
| 4. Encounters as engine stress tests | Pillar 3; §E (stress matrix); scorecard §4. The framework's "false difficulty" examples are banned by PD-05 (no enrage timers) and pillar 2 (no unavoidable chip damage: M-CAUSE) |
| 5. Meaningful choice and non-dominance | §D (interaction matrix); scorecard M-PICK, M-DEAD; the G1 audits in [`../process/OWNER_GATES.md`](../process/OWNER_GATES.md) |

**Design filter:** *Does this create a more interesting decision in motion? If mostly no, remove it.* This is
adapted from Deathventory's rule that "the backpack question controls scope" (its hard lock 20). A feature that
only adds numbers, menus or breadth fails the filter.

## B. Core loop and run structure

- **Room loop:** enter → fight one or more waves → room clears → reward (when the schedule gives one) → choose a
  door.
- **Floor:** a room graph with a main path of **7–9 mandatory encounters**, **1–3 optional branches** and a
  **boss** (PD-03). Fork doors show their threat cost and their reward before you choose.
- **Run:** **3 floors**. Each run draws its biomes from the unlocked pool without repeats. Biome never sets
  difficulty; the floor index does (PD-04). Median run length is **35–45 minutes** (PD-03).
- **Reward schedule** (PD-07):
  - a starter after Room 1;
  - a guaranteed compatible payoff after Room 3;
  - a fallback offer in Room 4 if no engine has formed;
  - never more than 2 rooms in a row without a build-relevant offer.

  The exact pools and weights are from GA: rewards.
- **Threat T** (PD-05). T rises only when the player chooses it: an optional branch, a cursed reward, a threat
  door. There is no global clock and no enrage timer. What T changes is in §H. (A boss's short rage that answers a
  mechanic the player let through is no timer: the Siege Engine rages 10 s when its ammo cart reaches it, and a cart
  the player breaks costs it 30 % of its HP and the player nothing; LOCKED_DECISIONS, 2026-11-24.)
- **Optional routes** (v0.5.0 R5, step RT). After the bosses of floors 1 and 2 the boss room opens **two
  portals**: the normal one (the visor's light blue) and a **Deep** portal (violet with a red rim and frame). Walking
  into one chooses; the other closes. A Deep floor scales enemies and bosses ×1.25 on top of the floor and has one
  extra chest and a curse-free **epic altar** (epic stat cards or ability level-ups). The floor card and the HUD's
  floor label say "Deep"; the run recap lists the route per floor. Floor 3's boss still wins the run through one
  portal. (Threat T for Deep: with EV's T.)
- **Explore after the boss** (v0.5.0 PB, owner D10, 2026-10-08: "You can go as soon as you want to the boss and then
  explore back, so if you want to rush the boss no problem, you get the boss reward and then explore"). Floors have
  no minimum length. The boss door seals behind you only for the fight; the boss's death reopens it both ways (walk
  or blink through the doorway), its drops stay, and the portal(s) stay open until you walk into one. You may go
  back out, open the altars, chests, shop and events you left, take on the Overrun room and keep fighting: normal
  spawns resume whenever you are outside the boss room, at the difficulty curve's level for the floor time (the
  clock runs through the fight, so staying longer still pays more, D7), and none arrive inside it (a safe spot by
  the portal). Entering again never re-seals the door, so a boss room's heal on entry (D9) happens once. When you take
  the portal is the player's choice.
  door. There is no global clock and no enrage timer. What T changes is in §H. Since v0.5.0 (EV) T counts the
  **curses** held: each one came with a reward the player took knowing it and adds 1 to T; a cleanse lifts one.
- **Event rooms** (v0.5.0 EV): 1–2 side rooms per floor hold a lit pedestal; its panel offers 1–2 choices, each
  with a cost (HP, max HP, shards, an overheat, an elite fight, a defence, or a curse) and a reward shown before
  you take it, plus "Leave it". The eight events and six curses are listed in
  [`../roadmap/v0.5.0/PLAN.md`](../roadmap/v0.5.0/PLAN.md) (step EV).
- **The curse room** (v0.8.0 N17, owner O75): on about 40 % of floors (a starting value), at most one, a combat room
  away from the start hall, the boss, the shop, the arenas, the Overrun room and the shrine is dark and ringed by
  glowing glyphs, with the curse altar in its middle. The pacts whose price is a curse (Unstable Core, Echo Mirror)
  appear only there. No name floats over any pedestal: you read what it is when you open it. Cursed chests stay
  (D57).
  v0.8.0 N19 (owner O80, D57): the curse room is a **room type of its own, like the shop's**, the same in every
  biome: a small room (when one is free) with a fixed layout, the altar solid in its centre with a clear walk-up,
  crystal clusters round its walls, no enemy spawning inside, dark and mystical (a dark veil, a cold low light, the
  four purple ritual sigils). **Every Deep floor has one**, and Whispering Deep is offered at its altar (S5's Deep
  event now lives there). **Echo Mirror is not offered until you have raised a stat.**
- **Death** ends the run. A recap shows the killing cause, the build and the timeline (v0.3.0).

## C. Player kit

| Verb | What it is | Numbers |
|---|---|---|
| Move | Screen-relative, 8-way on keys and analog on a stick; the sim reads −127..127 per axis | GA §5 |
| Aim | Mouse ray to the ground plane, or the right stick. Aim assist on the pad only (about a 12° cone) | GA §5; GA: input |
| Primary | **Melee and shooting on separate buttons** (owner, 2026-10-07): melee = a four-slash combo (owner, 2026-10-07, v0.3.0 L11: a horizontal slash, a backhand, a narrow forward thrust, a heavy spinning finisher; replaced the 3-hit swing combo); shooting = hold for continuous low-damage bolts (replaced the 2026-10-06 charged shot) | v0.1.0 PLAN L9–L10; v0.3.0 PLAN L11 (starting values) |
| Utility (v0.4.0 BS, owner F11: none at the start; PD-01 flipped) | An ability card on the utility button: **Aegis** (the guard: hits from the front cut to 20 %, blocks store guard charges for the next swing) **or Blink** (a teleport the way you're moving, through walls by range, with a 2 m landing shock), never both | v0.1.0 PLAN; v0.4.0 PLAN (starting values) |
| The build (v0.6.0 MX2, owner B7; was v0.4.0's four ability slots, F8) | **The weapon, one utility pick and six modifier slots.** The weapon is the build's (Blade: Combo Sword = the combo + Lunge Cleave; Gun: Pulse Gun = the bolts + Scatter Blast), levels 1–5, outside the slots, with the dash and Vent. The utility (Blink or Aegis) is one pick outside the slots. **Six modifier slots**, filled in pick order (the layer order): the six old abilities as weapon modifiers (Bomb Lobber, Drone Buddy, Orbit Blades, Arc Field, Frost Nova, Flame Trail; each carries the weapon's elements and effects; taking one you hold levels it 1–5 without a slot) and the attack items (the 14 MX1 items and the four ability mods). With the six full, a new modifier offers **Swap**: pick the one it replaces, or skip. Stat cards are unlimited (no slot) | [`MODIFIER_ENGINE.md`](MODIFIER_ENGINE.md) "The build"; [`../architecture/SIM_CONTRACTS.md`](../architecture/SIM_CONTRACTS.md) §8c |
| Builds (v0.3.0 L15) | **Blade** (melee only) or **Gun** (shooting only), picked before the run. Blade hits ×1.15 (L16); the Gun hits ×1.00 since 2026-10-08 (owner: "do not make gun -15% it is actually unplayable with that debuff"; L16's ×0.85 is gone) | `data/builds/*.tres` `damage_permille` |
| Crit (v0.4.0 BS, owner F9) | Every direct hit: 5 % chance, ×1.5; stat cards raise both (75 %, ×4.0 caps; v0.8.0 SG: +3/5/8 points of chance, +10/20/35 of damage). A crit shows a big yellow number and rings sharper | v0.4.0 PLAN (starting values) |
| Dash | Short and fast, on a cooldown. Its distance, cooldown and any invulnerability window are from GA | GA §5 |

**Starting values in use.** These are tuning defaults that no source has given yet. Each one is replaced by the GA
value or by an owner decision, and the change is noted here.

| File | Field | Value | Status |
|---|---|---|---|
| `data/player/runner.tres` | `hp` | 100 | Starting value (v0.0.1); the owner tunes it |
| `data/player/runner.tres` | `radius_m` | 0.35 m | Starting value (v0.0.1) |
| `data/player/runner.tres` | `move_speed_mps` | 6.0 m/s | Starting value (v0.0.1); owner Windows check |
| `src/content/defs/dash_definition.gd` (defaults) | `distance_m` | 4.0 m | Starting value (v0.0.1); owner Windows check |
| same | `duration_seconds` | 0.15 s (9 ticks) | Starting value (v0.0.1) |
| same | `cooldown_seconds` | 1.4 s (84 ticks) | Owner F12 (v0.3.5 K; was 0.8 s, v0.0.1). The kernel goldens keep 0.8 s |
| same | `iframes_seconds` | 0.15 s (the whole dash) | Starting value (v0.1.0) |
| v0.1.0 primary, guard, blink, enemies | all fields | see [`../roadmap/v0.1.0/PLAN.md`](../roadmap/v0.1.0/PLAN.md) "Design" | Starting values (v0.1.0); the owner tunes them |

`PlayerTable.starting_values()` (the kernel tests' copy) must equal the compiled data; a content test checks this.

**Feel rules** (engineering, [`../architecture/SIM_CONTRACTS.md`](../architecture/SIM_CONTRACTS.md) §3):
- a tap shorter than one frame is never lost;
- presses buffer for 6 ticks;
- the aim reticle is drawn from the live cursor every frame.

## D. Items and engines

- **Every item is Trigger → Condition → Payoff**, except at most **4 plain-support items in a 24-item pool**
  (GA: items; enforced by the content validator).
- **An engine** is a set of items whose payoff is **renewable** (it comes back every fight or every few seconds)
  and **scales** (more stacks or more partners make it multiply, not just add). Every archetype gets one from its
  first item ([`../LESSONS.md`](../LESSONS.md) L6, L7).
- **The first two engines** (v0.2.0) are **bleed** (aggro) and **guard** (control), chosen to pull in opposite
  directions: bleed rewards pressure and repeated hits; guard rewards holding ground and answering attacks.
- **The slice: 12 item roles** (v0.3.0), from GA: items. The v0.2.0 lead fills this table in its PLAN commit:

  | # | Role | Engine | Trigger | Condition | Payoff | Scales by |
  |---|---|---|---|---|---|---|
  | 1–12 | from GA: items | | | | | |

- **Interaction matrix.** `docs/design/INTERACTIONS.md` (created in v0.2.0) is a table of item × item. Each cell
  says *synergy*, *anti-synergy* or *none*, with one line on why. A new item must add at least one synergy cell
  for its engine.
- **Rules on loops** (enforced in the sim; [`../architecture/SIM_CONTRACTS.md`](../architecture/SIM_CONTRACTS.md)
  §7–§8):
  - each item effect fires at most once per root chain;
  - an effect never re-triggers itself (ancestry);
  - internal cooldowns are in ticks;
  - children carry the parent's proc times their own;
  - damage-over-time never procs on-hit effects;
  - sustain (heal, barrier, refunds) is capped per window (GA: caps);
  - a watchdog stops any chain past its limits, and sims require 0 `LIMIT` events.
- **No flat per-hit damage reduction**, on either side. Reductions are per-mille multipliers or structural (block,
  guard arc, dodge).
- **Slot cap** (PD-08, flipped in v0.4.0 BS by owner F8; v0.6.0 MX2, owner B7): the build is the weapon, one utility
  pick and **six modifier slots** with a Swap when full (§C). The items that change attacks take a slot; the other
  items (engines, dash, guard, heat, sustain) and the stat cards take none.
- **Rewards (v0.4.0 BS, owner F9, F13).** Altars and chests offer pick 1 of 3 from three card types: **ability
  cards** (a free altar's first card is a new ability while a slot is free), **stat cards** (most cards: 12 stats ×
  common / rare / epic, stacking multiplicatively with caps; v0.8.0 SG, owner O91: damage, attack speed and Glass
  Cannon add instead, damage with Onrush and Hoarder in one bucket, attack speed through one curve with the wand's
  rate cards; chests roll more rare and epic) and the 27 items as
  rarer **mods** (mostly in chests). The gamble shrine's overlapping wins (max HP, damage, move speed, dash cooldown
  → cooldowns, regen, shard gain) raise the same stat values by its own amounts. **v0.8.0 N14 (owner O72):** the
  shrine is rarer: it stands on some floors only (starting value 40 %), in a combat room away from the start hall
  (never the boss room or an arena); each shrine grants at most 3 stats, then it is spent (blocked, drawn dim); every
  paid use has a 30 % chance to fail (paid, no stat), and the price still rises after a miss. **v0.8.0 N7 (owner O61, D48):** a
  chest gives **one random card** by the chest's odds, no choice: it is dealt as it opens and any press takes it (paid then); only
  altars (the floor's, the boss's, the epic altar) offer a pick of 3. A cursed chest still asks: its curse card or
  its one card (D49). v0.8.0 N8 (O62): the cards are dealt face down and flipped; an Epic or Legendary one waits for
  last (PRESENTATION_CONTRACTS, the reward cards).
- **Floor-paced loot (v0.8.0 FL, owner O91; WAND.md "Floor-paced loot", SIM_CONTRACTS §8m).** One pacing table
  (`data/rewards/pacing.tres`) for every card source: per stage it weighs each card category (form, element,
  advanced, trigger, mutation) and caps the level a held wand card is offered up to (floor 1 level 2, floor 2 level 3,
  floor 3 level 5; Deep floors and later loops level 5 with advanced and mutations more common). Floor 1 favours
  standalone forms and elements, and its first two altars each show a modifier compatible with the wand; advanced
  cards are possible at low weight and mutations only through a jackpot. Floor 2 raises advanced and trigger cards;
  floor 3 raises mutations and investment without guaranteeing a matching finisher. No source bypasses the ceiling
  (the shop, rerolls, events, stolen cores re-checked at their drop). A rare **jackpot** (starting value 1.5 % of
  altar and chest offers) lifts one held card one level past the ceiling or lets a mutation in, and says "Jackpot" on
  its card. The **boss's altar** offers an upgrade (a held card one level up, to the next floor's ceiling), an
  advanced or trigger card and a legendary stat card; the automatic level-5 grant is gone. Reward counts, prices and
  shards are unchanged. Every number is a starting value (dev panel, economy).
- **Element abilities and ability combos (v0.4.0 AB, owner F13).** Arc Field, Frost Nova and Flame Trail bring the
  shock, frost and burn engines to any build without an item (v0.6.0 MX2, as weapon modifiers: Arc Field's attacks
  leave a shock field, Frost Nova gives the weapon frost and rings on a kill streak, Flame Trail's dash and
  projectiles leave fire; Bomb Lobber lobs on every 4th attack; the drone fires a copy of your attack; the orbit
  blades are copies of your attack). Owning two paired abilities at level 3 evolves them into one of eight ability combos
  (Storm Bombs, Napalm Drone, Glacier Ring, Blink Charge, Blade Dance, Wingman, Superconductor, Ember Ward), each with
  a card, a badge and a look ([`INTERACTIONS.md`](INTERACTIONS.md) "Ability combos").
- **The card pool (v0.5.0 CP; ROADMAP v0.5.0: 40–50 candidate cards, moved from v0.6.0 by the owner).** A distinct
  card is an ability (new or levelled), a stat-card kind (its three rarities are one card) or a mod. A run's pool is
  what its build can ever be offered: Blade 50 (9 abilities with the three of step AB, 17 stat kinds, 24 mods), Gun
  48 (9, 17, 22). The five added stat kinds are **rule cards** that ask for a decision instead of a flat gain:
  Glass Cannon (+damage, −max HP to a floor), Onrush (+damage while moving), Overkill (a kill's excess damage
  splashes onto the nearest enemy), Hoarder (+damage per 100 shards held, +shard gain: spend at a chest or keep the
  power) and Fast Hands (auto abilities' cooldowns only). The four added mods are **ability mods**, offered only
  while you own their ability: Cluster Payload (Bomb Lobber), Overclocked Drone (Drone Buddy, with heat), Razor
  Orbit (Orbit Blades, bleed) and Afterimage (Blink). Stat cards are drawn by weight. Pairs:
  [`INTERACTIONS.md`](INTERACTIONS.md); evidence: `docs/roadmap/v0.5.0/evidence/CARD_POOL.md`.
  **v0.10.5 O9 (theory audit P2, owner 2026-11-01; starting values):** seven more rule cards (Trigger → Condition →
  Payoff) replace eight flat stats: Close Quarters (crit damage), Third Strike (area), Reflex (cooldowns), Adrenaline
  (move speed), Vent Mend (regen), Heat Shield (armour), Scavenger (pickup range); shard gain goes to Hoarder. Four
  plain stats stay as filler: damage, attack speed, max HP, crit chance. The retired cards keep their data at weight
  0 (never offered; an old save's cards still count). G1: `docs/roadmap/v0.10.5/O9_RULE_CARDS.md`.
- **Shops and salvage (v0.5.0 SH; ROADMAP v0.5.0 "Shops", "salvage").** One shop per floor, a terminal in a side
  room (never the start hall, the boss room or the room before the boss door; on the minimap once seen). Interact
  opens it and the world waits: **4 cards** from the chests' pools (slot rules hold; mods only with their ability)
  priced by rarity × floor (30 / 55 / 90 × 1, 1.5, 2), a **heal** (30 % max HP, once, 40 × floor) and a **reroll**
  (20, +50 % per use). A bought card applies exactly as a picked one. Starting values; evidence:
  `docs/roadmap/v0.5.0/evidence/SHOP.md`. v0.10.5 W3-O9 (owner, 2026-11-04: "it should only show the heal, reroll
  and the 4 cards, lifting the curse and selling is too broken"): **salvage** (selling a card back) and the paid
  curse lift are gone; the shop is the heal, the reroll and its 4 cards. The Cleansing Font event still lifts a curse.

- **Chests and free altars: +~12 % (v0.10.5 S7, owner 2026-11-01; starting value).** `extra_chest_permille` and `extra_altar_permille` (120 each, `data/rewards/floor.tres`) add whole extras plus a remainder chance after a floor's usual placement (`Rewards._place_extras`, loot stream); card rewards per chest/altar, shops, the boss altar and the epic altar are unchanged.

## E. Enemies and the stress matrix

**The six slice behaviours.** The names are fixed; each behaviour's spec is decided by the owner in the Phase 0 of
the version that builds it. `MIN_TELEGRAPH_TICKS = 24` (0.4 s; owner, 2026-10-06). Numbers: the v0.1.0 PLAN.

| Enemy | First in | Behaviour and attacks | Telegraph |
|---|---|---|---|
| Charger | v0.1.0 | Runs at you; locks a straight lane, charges along it, then is dazed (the punish window) | Lane, 0.6 s |
| Warden | v0.1.0 | Slow and tanky; armoured in front (−20 % damage) and soft behind (+10 %), so flanking pays; slams the ground around itself | Circle, 0.8 s |
| Needle | v0.1.0 | Keeps its distance; fires a 3-bolt burst down a locked aim line; backs off when you close in | Line, 0.5 s |
| Disruptor | v0.3.0 | from GA: enemies | ≥ `MIN_TELEGRAPH_TICKS` |
| Splitter | v0.3.0 | from GA: enemies | ≥ `MIN_TELEGRAPH_TICKS` |
| Anchor | v0.3.0 | from GA: enemies | ≥ `MIN_TELEGRAPH_TICKS` |

**Alpha adds 6 more behaviours** (12 in total, v0.4.0). They are named here as **roles only**. Each must:
- stress at least one archetype that the first six stress least;
- add a movement or spacing problem the first six don't pose.

Their names and specs are decided in v0.4.0 Phase 0.

**Enemies by floor (v0.4.0 TU; owner 2026-10-08: "let's distribute presenting them through the first 3 floors").**
A run meets its enemy kinds across the three floors, not all on floor 1. Each floor still opens calm with the basic
kinds, brings back the kinds of the floors before, then its own new kinds; each kind's first appearance in the run
is announced on the HUD ("New: Sniper"). Bosses' summons (Hatchlings, Lens Drones, the Foundry's Bomb Drones,
Splitlings) are exempt. The phases are in `data/curves/floor_N.tres` (§H).

| Floor | New in the run | Every floor's calm minute | Back from earlier floors |
|---|---|---|---|
| 1 | Charger, Needle, Swarmer (singles), Warden, Arc Caster, Splitter | Charger, Needle, Swarmer | — |
| 2 | Shield Bearer, Bomb Drone, Mine Layer | Charger, Needle, Swarmer | Warden, Arc Caster, Splitter |
| 3 | Mender, Sniper, Swarmer packs (of 8) | Charger, Needle, Swarmer | all of floors 1–2 |

**Stress matrix** (v0.10.5 O10, overnight pick, owner reviews; owner P3: "yes"). Rock-paper-scissors: every enemy
kind is weak to one form or element (×1.25) and resists another (×0.75), per-mille multipliers in each enemy's data.
Each of the seven ids is good against 2 kinds and bad against 2, so no build is best in every room (Schreiber,
intransitive and situational). The reasons, the rule and the room mixes:
[`../roadmap/v0.10.5/O10_STRESS_MATRIX.md`](../roadmap/v0.10.5/O10_STRESS_MATRIX.md). It replaces the engine table
(Bleed / Guard, S / D), whose cells were never filled (retired GA citations); `stress_tags` stay in the data. The
scorecard's rules are in [`../balance/SCORECARD.md`](../balance/SCORECARD.md) §4.

| Enemy | Weak to (×1.25) | Resists (×0.75) |
|---|---|---|
| Charger | Lance | Venom |
| Warden | Venom | Lightning |
| Needle | Glaive | Wave |
| Swarmer | Wave | Laser |
| Arc Caster | Lance | Lightning |
| Splitter | Venom | Glaive |
| Splitling | Wave | Lance |
| Hatchling | Fire | Lance |
| Shield Bearer | Laser | Glaive |
| Sniper | Laser | Wave |
| Mender | Lightning | Fire |
| Mine Layer | Glaive | Fire |
| Bomb Drone | Fire | Venom |
| Lens Drone | Lightning | Laser |

## F. Bosses

- **Boss 1** (v0.3.0) has three movements: **pursuit**, **lanes** and **recovery**. Recovery is the punish
  window.
  - **Stagger:** a meter fills from hits. When full, the boss is staggered for a fixed window and the meter resets.
    The meter size and decay are from GA: boss.
  - **Phases** start at HP thresholds (`BossDefinition.phases`).
  - Every boss attack is telegraphed like any other.
  - The boss must be beatable by both v0.2.0 engines within the scorecard bands.
- **Bosses 2–3** (v0.4.0): roles from GA: boss, decided in v0.4.0 Phase 0. Each tests a different engine harder
  than boss 1 does, without draining any.
- **Pools of two** (v0.4.0 BO, PLAN "Bosses (BO)"): each floor's pool gains a second boss, so a run meets one of
  two per floor. Same framework and BX anti-kite rules (ranged armour, a punish move, the closing band, a weak point
  up close), v0.3.5's tracking, dash reading and gap-closer; every number a starting value.
  - **The Warlord** (floor 1): a shielded knight. Its shield takes 35 % off hits from the front 140°; it bashes
    with it, plants three (later five) parallel spear lines that stand for a moment, dashes, and rains javelins on
    a kiter. Planting and dashing lift the shield: the weak point opens and the front armour is off.
  - **The Hive Lens** (floor 2): a floating eye that sweeps beams (rails), fires prism bolt fans, flares a glare
    ring up close and dives at a runaway. At 50 % it splits: three Lens Drones (Needle behaviour) break off its rim.
  - **The Foundry** (floor 3): a walking furnace that floods lanes with molten floor (lanes that burn for 2 s),
    lobs slag, blows a vent ring up close and launches Bomb Drones (at most 3, then 4 alive).
- **Phase gates (v0.5.5 D7, owner: "we have to make bosses harder not only matching in some way the HP to our
  damage").** Every boss has three phases, at 66 % and 33 % HP. A burst can't take the HP past the next gate; at the
  gate the boss stands invulnerable for about a second (a violet shell, PHASE SHIFT on the bar), adds of the floor's
  enemies rise around it (2-4, more on later floors), and the new phase opens with its entry attack. The second phase
  is v0.4.0's phase two (new attacks); the third adds the boss's punish move to its rotation and attacks 25 % more
  often. So a strong build still has to play the fight; only a build past the cap melts the HP between gates.

## G. Procedural floors

- **Room graph:** see §B. The generator is specified in
  [`../architecture/ARCHITECTURE.md`](../architecture/ARCHITECTURE.md) §9.
- **Room size budget:** 1–1.5 screens at the chosen camera framing. Rare set-piece rooms may be larger.
- **Templates:** authored as scenes with markers (entries, exits, spawn slots, cover slots), then baked
  ([`../architecture/CONTENT_SCHEMA.md`](../architecture/CONTENT_SCHEMA.md) §5).
  - Seeded variation picks the template, fills a subset of cover slots, and scatters props.
  - Spawns are at least 6 m from the entry.
  - Exits must be reachable at the player's radius.
- **Biome** = palette + prop set + a **mild** hazard flavour (an ice edge, a void edge). It never changes the
  difficulty tables (PD-04).
- **Biomes:**
  - v0.3.0: Ruins.
  - v0.4.0: Night Rocks and Red Canyon. Biome order is drawn per run.
  - v0.7.0: Frozen Shore (water edges and ice props), plus any others the owner picks.

## H. Scaling and threat

- **Floor index and the danger tier drive scaling** (owner F7, F10; v0.4.0 SC). Enemies grow per floor and every
  30 s of a floor (the danger tier), "just a bit below" the player's growth: HP × 1.9^(floor − 1) × 1.10^tier,
  damage × 1.4^(floor − 1) × 1.05^tier, from integer `‰` tables (flat after tier 20). Bosses keep their own per-floor
  scaling (+40 % HP, +20 % damage a floor). **Hordes:** at most 14 / 30 / 50 enemies alive at tier 0 of floors 1/2/3,
  +6 a tier up to 120; packs (2-3, 3-4, 3-5 strong) arrive every 2.5 s, 10 % faster each tier (at least 0.4 s
  apart), at the edges of the player's room and its neighbours, never within 8 m of the player and never in the
  boss room. All starting values; the expected-build bot's bands (v0.4.0 TU) tune them.
- **The difficulty curve (v0.4.0 TU; owner 2026-10-08 D1–D4: "difficulty should be "easy" the first minute so you
  can explore and gather some stuff and then it becomes harder and harder"; D7: "Peak ~1 min before boss").** SC's
  per-tier tables above are the scale the curve reads; each floor climbs through phases to its **peak**, placed about
  a minute before the measured median time the expected-build bot reaches the boss door (floor 1: door at 3:24 →
  peak 2:24; floors 2–3: doors at 1:17 / 1:35, but never inside the calm minute's ramp → peak 1:30), and then holds
  (`data/curves/floor_N.tres`; starting values tuned against the bot, evidence `v0.4.0/evidence/TUNING.md`):

  | Phase (HUD name) | Floor 1 / floors 2–3 start | Danger tier | Alive cap (of SC's at that tier) | Spawn interval | Enemy HP / damage (of SC's) | Largest pack |
  |---|---|---|---|---|---|---|
  | Calm | 0:00 / 0:00 (holds) | 0 | 35 % / 25 % / 18 % on floors 1/2/3 (5 / 7 / 9) | ×2.0 | 60 % / 40 % | 1 |
  | They stir | 1:00 / 1:00 | 0 → 1.5 | 40 % → | ×1.8 → | 70 % / 45 % → | 2 |
  | The hunt | 1:30 / 1:10 | 1.5 → 2.5 | 45 % → | ×1.6 → | 72.5 % / 47.5 % → | 3 |
  | The swarm | 2:00 / 1:20 | 2.5 → 3.5 | 50 % → | ×1.45 → | 75 % / 52.5 % → | 3 / 4 / 8 |
  | Full horde (peak, holds) | 2:24 / 1:30 | 3.5 | 55 % | ×1.3 | 77.5 % / 55 % | 3 / 4 / 8 |

  Every number ramps linearly from one phase start to the next ("→"). The peak is far below SC's tier 20 (the owner's
  D8: damage steady but survivable); staying longer still pays more shards, which follow the floor's plain 30 s tier.
  Each floor's new kinds arrive by The swarm (§E). Floors 2 and 3 start calm too, from their own higher base.
  Each phase start is announced on the HUD under the top plate.
- **Heal orbs (owner, v0.11.0 playtest §6, 2026-11-09: "controlled, consistent healing").** Kills earn a meter,
  weighted by the enemy's base HP; a full meter drops one green orb where the last kill fell. One orb at most lies on
  the floor. Walking over it (pickup range counts, only when hurt) heals 20 % of max HP and starts a 30 s cooldown,
  during which no orb appears and kills earn nothing: at most 40 % of max HP a minute. Starting values. Lifesprout is
  disabled for now. The limit covers the orbs only (owner, RQ4): healing cards keep their own limits.
- **Floor 1's boss (D9: "Ease floor 1 only").** Floor-1 bosses have −20 % HP and damage. **Every boss room heals 30 %**
  of max HP when its door seals, on every floor and loop, shown by a green glow and a sound (owner, 2026-11-23,
  v0.12.5 DQ4: "Every boss heals a share"; it replaces the full heal on floor 1 only, which read as inconsistent).
- **Early growth (D4).** One free altar always stands in a room next to the start hall (its first card is a new
  ability while a slot is free).
- **Enemies that join mid-fight** (Splitlings, boss summons) get the same tier scaling as the spawner's (TU).
- **T adds threat modifiers** (GA: threat), such as more elites, an extra wave or tougher enemies. Each one shows
  its cost and its reward on the door or card before you take it.
- **Curses are the first threat modifiers** (v0.5.0 EV): faster enemies, less regen, faster heat decay, one more
  enemy per spawn, higher shard prices, a chance of elites. Each is a fixed drawback for +1 T, shown on the cursed
  card or event choice, listed on the HUD's threat panel and in the pause menu, and counted in the run recap;
  M-THREAT reads T per floor and its peak.
- **The formula is locked by evidence** in v0.3.0 ([`../architecture/SIM_CONTRACTS.md`](../architecture/SIM_CONTRACTS.md)
  §11). After that, changing it needs a new sim result that keeps the scorecard bands.
- **The first T branch: Overrun (v0.4.0 AB).** One optional side room per floor behind a red-framed door, never on
  the way to the boss: inside it enemies have ×1.5 HP and damage and arrive 50 % more often and in larger numbers;
  12 Overrun kills clear it for an ability-card altar (level-ups of your abilities first) and the shards those kills
  paid, again (2×). The minimap marks it. Starting values in `data/overrun/overrun.tres`.
- **No Endless mode before balance alpha** (PD-12; [`../LESSONS.md`](../LESSONS.md) L8).

- **The design principle of difficulty (v0.5.5 D8, owner 2026-10-08: "The difficulty balancing does not have to be
  about making the game extremely difficult, its to be a good balance between the difficulty curve and the growing
  path").** The target: **a normal build feels strong but challenged; a lucky build past the cap feels like a god.**
  Difficulty answers growth; it never erases it.
- **Hidden catch-up (v0.5.5 D4, owner: "Yes, but hidden").** On top of the regular scaling, each floor reads your
  build's power from its cards and abilities alone (never from how well you play) and compares it with a normal
  build's: enemies get HP × m and damage × √m, m = √(your power ÷ expected), at least ×1, at most ×1.5 / ×2 / ×2.5 on
  floors 1/2/3 (+0.25 per threat T). m is fixed for the floor ~~and never shown~~. A build twice as strong as expected
  meets enemies ×1.41: still easier. A build ten times stronger hits the cap and deletes the floor: the lucky run.
- **The catch-up is shown (v0.10.5 O6; D4's "hidden" flipped).** Owner, theory audit P4 (2026-11-01): "let's try to
  show it, also modify the triangles at the top to be a line filling up as a danger hazard texture, small kinda shaped
  like hp but green to red blinking when full"; asked what the line shows: "Danger, plus a separate tag". So the floor's
  m shows as a small tag under the top plate, "The depths answer ×1.41" / "Las profundidades responden ×1.41", hidden
  at ×1, and the pause menu explains it in one sentence. The danger meter is a hazard-striped bar (green → yellow →
  red, full at tier 10, blinking slowly when full; steady red under reduced motion). The boss's paced HP (O2b) is not
  tagged. Overnight G2 pick C (`docs/roadmap/v0.10.5/evidence/O6_DANGER_BAR.md`); the owner reviews.
- **Bosses (D6, D7)** take their own m when they spawn, against the power expected at the floor's end, with a higher
  cap (×2 / ×3 / ×4, +0.25 per T), and gates HP can't skip (§F).
- **Boss fights of 1–2 minutes (v0.10.5 O2b, owner D38 (a); overnight pick, owner reviews).** A floor boss's HP no
  longer takes m: when its door starts to open it reads your power P and sets HP × pace(floor) × P ÷ E (pace ×3.09 /
  ×3.77 / ×4.45 on floors 1/2/3, later floors as floor 3; never under ×1; the same ±8 % spread), so the fight lasts
  about 90 s (band 60–120 s) whether the build is weak or strong. Past 3× the expected power the HP stops growing, so
  only a far stronger build is quicker (6× E: about 40–60 s) and deleting a phase stays very rare. Its damage keeps
  × √m, the gates (66 % / 33 %, invulnerable shifts) stay, and the final boss keeps its own pace (FinalPace). All
  numbers are starting values in `data/scaling/catch_up.tres`.
- **Deep floors bite (S5).** A Deep floor: a violet haze over the biome's light, an elite in every combat room,
  +1 T (which raises both caps), the epic altar by the boss door, and a Deep-only event (Whispering Deep; v0.8.0
  N19: at the floor's curse altar, so every Deep floor has a curse room).

## I. Meta-progression limits

- Meta unlocks add **alternatives** (new starters, a second kit), **information** (codex entries, enemy notes)
  and **cosmetics** (PD-06; GA: meta). **No permanent stat increases.**
- The journal and codex arrive in v0.8.0. Unlock tracking lives in the profile, never in the run save.
- Dev-panel runs (`dev_touched`) never count toward unlocks or records.

## J. UX, accessibility, onboarding

- **Readability contracts:** [`../architecture/PRESENTATION_CONTRACTS.md`](../architecture/PRESENTATION_CONTRACTS.md)
  §3–§5. No damage without a readable cause.
- **HUD and item cards:** through gate G2 in v0.3.0. A card shows the trigger, condition and payoff in that order,
  with live numbers from the sim.
- **Options** (v0.1.0): audio, display, remapping on both devices, shake, reduced motion, colour-blind modes,
  captions.
- **Onboarding** (v0.3.0): first-time hints for the basics only, shown once per profile and toggleable. Advanced
  systems are left to discover. Full onboarding comes in v0.8.0.
- **Death recap** (v0.3.0): the killing cause with its telegraph, the build, and a damage-by-effect breakdown.
- **Languages:** English and Spanish from v0.0.1.

## K. Audio direction

- Readability first: every hostile windup is audible, and a hit on the player is the clearest cue in the mix.
- Short, punchy, synthetic-leaning sounds that suit clean geometry. One file per cue, with variety from the mixer.
- The list and rules are in [`../audio/SFX_NEEDS.md`](../audio/SFX_NEEDS.md). Music is decided with the owner by
  v0.8.0.

## L. Kill and redesign criteria

- **v0.1.0, "fun without loot":** if the owner doesn't find one arena with three enemies fun with no items, the
  next version iterates on movement, attacks and enemies. Item work doesn't start.
- **v0.3.0, the production decision:** *if the 12-item slice doesn't deliver two opposing playstyles and a Room 4
  build identity, revise the core before expanding.* The evidence is:
  - a 10–15 minute floor;
  - distinct aggro and control wins (sims + owner);
  - ≥ 90% of seeds offering an engine by Room 4 (sims);
  - testers explaining their build after Room 4 (humans).

  The owner decides go, revise or stop. The decision and its evidence are recorded in v0.3.0's PROGRESS and in
  LOCKED_DECISIONS.
- **v0.6.0, balance alpha:** no archetype excluded, no universally dominant pickup, no dead starter. A miss means
  more balance work before content beta, never more content to cover it.
