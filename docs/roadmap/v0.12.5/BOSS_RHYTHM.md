# Boss rhythm audit (v0.12.5 Step 30, G1)

The owner (2026-11-23): "mechanics need to be organized as mentioned with siege engine make sure every boss has a
clear and enjoyable rythm and not everything happening at the same time". On the Siege Engine (F15): "The player
should be able to dodge everything the boss does when playing correctly."

**Nothing in this audit is built before the owner answers row by row** (OWNER_GATES §2). The answers go in the
"Decisions" table at the bottom.

## 0. How it was measured

- **Build:** `af3e8995` (main after the Step 1 merge), the owner's PC, Godot 4.7.2 headless, native debug library.
- **Probe** (not committed; `build/rhythm/rhythm_probe.gd`): the "ignores" bot of `test_siege_bots.gd` (holds its
  weapon's distance and attacks, dodges nothing), refilled every tick so the fight runs to the end, the real compiled
  boss in JudgeLab's 24 m walled room (the Hollow Crown in the real final arena, `FinalLab.arena`). Every tick it
  lists what is running: the boss's attack (wind-up or strike), each set piece's stage, adds alive, arena hazards
  (warning or armed), the boss's shots in flight. It counts the ticks and the episodes (separate stretches) of each
  item and of each pair that runs together.
- **Fights:** Gun and Blade starting builds, seeds 5–9 (10 fights a boss), seeds 5–7 for the Hollow Crown (6 fights).
  The tables below give the counts summed over those fights. Commands:

```
godot --headless --fixed-fps 60 --path . -s build/rhythm/rhythm_probe.gd -- boss=<id> seeds=5,6,7,8,9 weapons=gun,blade
godot --headless --fixed-fps 60 --path . -s build/rhythm/rhythm_probe.gd -- boss=final seeds=5,6,7 weapons=gun,blade
```

- **What it cannot see:** the phase gate's adds (the lab world has no spawn mix, so the 2–4 adds of each kneel are
  missing everywhere; in the real game they come on top of every number below); a player who dodges (the bot never
  moves out of anything, so it never changes *when* things come, which is what this audit is about, but its damage
  numbers mean nothing here); timing of the probe itself (the PC was shared). The bots that "play" each mechanic
  live in the per-boss bot tests; they were not re-run for this audit (no code changed).
- **Fight lengths now** (ignores bot; the shortest phase is what Step 29's 12 % HP cut squeezes):

| Boss | Gun fight | Blade fight | Shortest Blade phase |
|---|---|---|---|
| Gatekeeper | 58–65 s | 40–43 s | 12 s (p1, p3) |
| Warlord | 108–152 s | 49–68 s | 11 s (p3) |
| Brood Mother | 74–99 s | 47–53 s | 14 s (p2) |
| Clockwork Judge | 268–271 s (the bot never takes an orb back) | 126–135 s | 22 s (p1) |
| Twin Wardens | 130–159 s; 3 of 5 never left p2 in 600 s (the Mirror Ward returns every shot) | 66–108 s | 15 s (p3) |
| Foundry | 142–192 s | 48–60 s | 14 s (p1, p3) |
| Hive Lens | 93–105 s | 50–63 s | 14 s (p1) |
| Siege Engine | 79–94 s | 48–53 s | 13 s (p1) |
| Tidecaller | 77–78 s | 58–64 s | 15 s (p2) |
| Hollow Crown | 375–389 s (Colossus 115 s, Prism 90–109 s, Fallen 161–168 s) | 343–347 s | Prism p2 41 s |

With 12 % less HP the shortest Blade phases fall to about **10–13 s**. A beat order must show a phase's first two big
beats inside that: so every proposal below opens a phase with its signature **3 s** after the kneel and runs the
phase's first round with the calm only (no extra gap). That is the Siege cart's lesson (SIEGE_BEATS.md §2: no cart
in 4 of 6 Blade fights).

## 1. The clocks, boss by boss

Phase numbers are 1-based. "cd" is the attack cooldown scale of the phase. Every boss does one attack at a time (the
probe never saw two attacks of one body together); the overlaps are between an attack and the clocks that run beside
attacks: set pieces, ambient pulses, adds, hazards, shots still flying.

- **Gatekeeper** (`data/bosses/gatekeeper.tres`, `boss_quake.gd`). Attacks: Rock Rings (pattern), Fist Slam (1/2/3
  marks), Shock Lanes (2.0 s telegraph, leaves 6 s pillars), Sweep; punish Shock Lanes. p2–p3 (cd ×0.65, ×0.49): 3
  quake pillars within 6 m of the boss pulse **every 3 s** with a 0.8 s growing ring, 7 m round each, for good
  (`boss_quake.gd:12`, `:172`); a lane through one stuns the boss 4 s (twice a phase). Nothing gates the pulses.
- **Warlord** (`boss_warlord.gd`, `boss_duel.gd`, `boss_great_javelin.gd`). Attacks: Shield Wall, Javelin Fan (its
  javelins recall), Spear Lines/Wall (floor lines), Lunge Dash, Shield Bash, Great Javelin (embeds 5 s pulsing every
  1.25 s, then a 1 s recall line and the flight back). p2: War Banner (first 8 s, 1 s cast, stands 20 s, gap 12 s;
  inside it the boss's cooldowns run at ×0.7). p3: Duel (first 8 s, 1.2 s cast, 12 s cage closing 9→5 m, fence,
  then the recall; gap 25 s). Banner and Duel already wait for the javelin and hold it back (one big mechanic at a
  time). The javelin itself runs beside every attack ("while it is out the boss attacks with its other moves").
- **Brood Mother** (`boss_signatures.gd` S3, `boss_hazard.gd`). Attacks: Egg Storm (3/5 eggs that hatch after 3 s,
  the first leaves a 15 s venom pool; from p3 eggs burst into an acid star), Web Spiral, Leap / Leap Chain ×3,
  Burrow (tracks 1.6 s), Brood (3/4 hatchlings, at most 6 alive); punish Pounce Chain, gap-closer Leap. No set
  piece: its pressure is bodies on the floor.
- **Clockwork Judge** (`boss_judge.gd`, `boss_time.gd`, `boss_rewind.gd`, `boss_gears.gd`). The Echo on the
  signature cadence (every 10 s start to start, first at 4 s), the Time Wave on its own (first 8 s, every 25 s;
  1.5 s cast, 3 orbs), Gear Spiral, Verdict (tracked square), Gavel Slam; punish and gap-closer Verdict. p2+: a slow
  field every 7 s (3 at most, 8 s), gears with each wave (12 s), **the Bell** (first 15 s into p2, every 20 s, 2 s
  cast, then the hero is thrown to the copy and a Bell's Verdict drops 0.45 s later), cast "beside whatever it is
  doing" (`boss_rewind.gd:7`). p3: two tolls 3 s apart, the Return once.
- **Twin Wardens** (`boss_twin.gd`, `boss_ward.gd`, `boss_rift.gd`, `boss_shadow_swords.gd`, `boss_warden_amber.gd`).
  p1 amber leads (Sword Combo, Sword Lane, Overhead, a charge on its own clock every 10–15 s); p2 violet leads
  (Crossfire, Orb Volley, Rune Ring, Blink, Mirror Ward, Shadow Swords whose cuts leave 8 s rift pools); the body
  standing back casts a bolt **every 4 s** whatever the leader does (`boss_twin.gd:319`). p3 both, taking turns (their
  attacks never overlap), the whole ward from 4 s, the ward-breaking charge every 10–12 s, Through the Rift once at
  half the last bar.
- **Foundry** (`boss_lava.gd`, `boss_forge.gd`, `boss_slag.gd`). Attacks: Slag Fountain, Furnace Waves, Molten Flood
  (lanes that stay molten), Vent Blast (shatters the slab under you), Bomb Launch (drones); punish Firestorm,
  gap-closer Molten Flood; lines and shots never share the floor (`lines_clear_shots`). p2: the Forged Plate (first
  8 s, cast 1.5 s, every 20 s after a blow; drones launched for it every 2 s while none lives). p3: Meltdown (entry;
  the edge melts 2 m every 8 s down to 7 m), slabs, the scald gauge, **Overpressure** (first 10 s, every 22 s; 3 s
  cast, 4 s burn off the slabs). Plate and Overpressure are "casts, not attacks: it goes on fighting"
  (`boss_forge.gd:3`); neither looks at the attack running (`boss_slag.gd:238`, `boss_forge.gd:91`).
- **Hive Lens** (`boss_lens.gd`, `boss_lattice.gd`, `boss_gaze.gd`, `boss_glass.gd`). Attacks: Prism Spiral, Petal
  Bloom, Gaze (12 s turning beam with orbs every 3 s), Focus Beam (1/3 lanes), Lens Flare, Dive; punish Focus Beam,
  gap-closer Dive. p2: drones (split, feeding), the Lattice (first 10 s, every 45 s, 2 s cast, 10 s web; Gaze and
  Lattice never overlap, 3 s calm between). During the web Petal Bloom, Lens Flare and the split may still start
  (`lattice_holds`). p3: burnt glass strips after each Focus Beam (6 s, 3 at most).
- **Hollow Crown** (`final_boss.gd`, `boss_colossus.gd`, `boss_prism.gd`, `boss_prism_last.gd`; HP from the
  measured DPS, FinalPace). Colossus: fast melee (Fist Combo, Leap Slam with ring waves, Spike Chase, Spike Burst,
  Boulder Throw; cooldowns 0.25–0.4 s), no set piece. Prism: a fixed rotation of spells, one at a time, a spell only
  once her last shot is gone (`boss_prism.gd` PR rule), the Facet Lances and the Shattered Kneel in p2.
- **The Fallen** (`boss_nemesis.gd`, `boss_remembered.gd`, `final_pace.gd`). Its attacks (your weapon's combo, shots,
  cards), the mimic window (every 20 s, 1.5 s warning, 5.6 s window, first at 12 s), and a remembered mechanic (one at
  each HP gate, 66 % and 33 %, else every 30 s from the last's end; 1.5 s cast; the body attacks not meanwhile).
  The code's rule is "never two at once" between a window and a mechanic (`boss_remembered.gd:11-15`).
- **Tidecaller** and **Siege Engine**: `boss_tide_beats.gd` and `boss_siege_beats.gd`, checked in §2.

## 2. Tidecaller and Siege Engine: do the beats still fit?

- **Tidecaller:** no two beats overlapped in 10 fights (Pull 15, Riptide 10, High Tide 10 episodes). One seam: a
  Riptide row ran on through the phase-3 kneel in 5 of 10 fights (348 ticks): the gate does not end a beat. Row 30.
- **Siege Engine:** no two beats overlapped and no mortar or barrage started inside a beat (as Step 1's test). But
  what a short fight shows: p2 played its Lock in 4 of 10 fights (the cart opens p2), p3 its cart in 3 of 10, and
  **the Shockwave in 0 of 10** (no boulder stood when it came due, so it was passed every time). The likely reason:
  the ignores bot fights next to the Engine, and a shell landing there leaves no boulder, because a boulder must keep
  the hero's width from the boss's body or it is not laid (`boss_siege.gd:13-17`). The "plays" bot, which stands off,
  met 1–2 Shockwaves a fight (SIEGE_BEATS.md §2). A Blade player fights at the Engine too. With 12 % less HP all of
  this gets rarer. Row 31.

## 3. The audit (G1): one row per proposed change

"Big beat": a set piece, or an attack that asks for a reposition across the room (lanes, a tracked area, a pulse
ring, a web). "Light": the boss's small attacks that may run during a beat. Unless the row says otherwise, every
beat order runs on the shared scheduler of §4: one big beat at a time, a calm of 3 s after each (a starting value),
the boss starts only its light attacks from the tick a beat is due to the end of its calm, the phase's first beat
3 s after the kneel, the first round with the calm only.

| # | Boss | Phase | What overlaps now (ticks, how often seen; 10 fights unless said) | Proposal | Effect on the fight |
|---|---|---|---|---|---|
| R1 | Gatekeeper | 2–3 | The quake pulses (every 3 s, ungated) run 25 % of p2 and 28 % of p3. A pulse came during Rock Rings 23 times (918 ticks) / 8 in p3, during Fist Slam 13 / 10, during Shock Lanes 10 (340 ticks) / **25 (973 ticks) in p3**. Rock Rings shots were still flying through 39 pulses in p2. | **The Quake becomes a beat:** the pillars pulse 2 times (6 s) as a beat, then rest; no pulse outside it. Light during the Quake: Rock Rings and Sweep. Order: Quake → calm → Shock Lanes (the pillar breaker) → calm → normal attacks (one Fist Slam) → repeat. The pillars still stand as walls all the time. | The pulse is a moment you see coming instead of a background tax; Shock Lanes always come after a Quake, so "break a pillar" is a clear answer to "the floor shakes". Pulse damage drops (fewer pulses), so Step 29's measures change. |
| R2 | Gatekeeper | 1 | Rock Rings shots still in flight during the next Fist Slam (7 episodes, 497 ticks) and Shock Lanes (6, 867 ticks). | **Keep.** A ring in flight while a slam marks is the boss's basic test; no set piece in p1. | — |
| R3 | Gatekeeper | 3 | Entry attack Shock Lanes ×2 plus the kneel's 2–4 adds (not measurable in the lab). | Shock Lanes ×2 stays the entry; the Quake beat starts 3 s after it ends. | The adds arrive with one big thing, not two. |
| R4 | Warlord | 1 | The Great Javelin's quake (5 s) runs 28 % of p1, beside every attack: Shield Wall 13 times (2,212 ticks), Javelin Fan 7 (1,447), Spear Lines 9 (1,185). Its recall line crossed a Javelin Fan's recall 9 times. | **The Great Javelin becomes p1's beat:** while it is out (throw, quake, recall) the Warlord starts only Shield Bash and Lunge Dash (light); no Spear Lines (floor lines over the quake ring), no Javelin Fan (two recalls on one floor). Order: Javelin → calm → normal attacks for 6 s → repeat. | One "the floor shakes, then the spear comes back" moment at a time; p1 a little less dense. |
| R5 | Warlord | 2 | The War Banner stands 46 % of p2; inside it the boss attacks at ×0.7 cooldowns: Spear Wall started 9 times (1,311 ticks), Javelin Fan 7, Shield Wall 8. The Great Javelin's quake met Spear Wall 2 times. | **Keep the Banner as p2's beat** (the faster fight inside it is the mechanic), but Spear Wall (5 floor lines) only outside the banner; first banner at 3 s (was 8 s). | The banner still asks "fight inside, faster"; the room-wide lines stay outside it. Shown in every short p2. |
| R6 | Warlord | 3 | The Duel's cage (with its own attacks, by design) ran 10 times; its recall came only **2 times of 10** (the phase ended first: shortest Blade p3 11 s). The javelin's quake met Shield Wall Cross 2 times. | **The Duel opens p3 at 3 s** (was 8 s) and its cage lasts 10 s (was 12 s), so the recall is seen; no Great Javelin in p3 outside the order (Javelin → calm → Duel). | The whole Duel, recall included, fits a fast kill. |
| R7 | Brood Mother | all | Adds alive 60 / 79 / 73 % of p1 / p2 / p3, **4 or more 23 / 53 / 53 %**. Egg Storm laid more with 4+ adds alive 9 / 19 / 16 times; Burrow tracked under 4+ adds 3 / 9 / 7 times; venom pools armed 54 % of p2. | **Beats: Egg Storm, Leap Chain, Brood (summon).** One at a time; light: Web Spiral, single Leap. No summon (Brood or Egg Storm) while 4 hatchlings and eggs are on the floor; the cap counts eggs (today Brood counts 6 alive and the eggs 8, apart). Order p2–p3: Egg Storm → calm → Leap Chain → calm → Burrow → calm → Brood. | The swarm stays a swarm you can read (at most about 4 bodies plus the kneel's adds); each egg wave is its own moment. |
| R8 | Brood Mother | 3 | Eggs burst into acid stars from p3 while Web Spiral or Burrow runs (bursts not split out by the probe; in p3 Web Spiral ran with 4+ adds 7 times, 958 ticks, and with earlier shots still flying 6 times, 1,010 ticks). | **No Web Spiral while eggs lie** (two bullet patterns from two places). | Acid stars read as the eggs' own threat. |
| R9 | Clockwork Judge | 2–3 | **The Bell runs beside everything:** of 37 / 38 Bells in p2 / p3, 16 / 26 came during an Echo (1,211 / 3,303 ticks), 8 / 10 during a Verdict, 5 / 12 during a Gavel Slam, 5 / 9 during a Time Wave cast, 8 / 24 during a Gear Spiral. The throw can land you in an Echo's ghost path or a Verdict square, then the Bell's Verdict drops. | **The Bell becomes a beat** (cast, tolls, the Bell's Verdict): light during it: Gear Spiral only. No Echo, Verdict, Gavel Slam or Time Wave from the tick it is due to the end of its calm. | The teleport is the only thing you track for those 3–6 s; you land somewhere you can see. |
| R10 | Clockwork Judge | all | Four clocks of their own: Echo (every 10 s, 29–31 % of the fight), Time Wave (every 25 s), Bell (every 20 s from p2), fields (every 7 s; one stands 91–98 % of p2–p3). | **One order:** p1 Echo → calm → Time Wave → calm → Echo …; p2 Time Wave → calm → Echo → calm → Bell → calm → Echo …; p3 Bell → calm → Echo → calm → Time Wave …. The Echo no longer has its own 10 s cadence. The slow fields stay ambient (they slow your shots, no damage). | About one big beat every 6–9 s instead of up to three clocks at once; the Echo comes a little less often. |
| R11 | Twin Wardens | 1–2 | The body standing back casts a bolt every 4 s whatever the leader does: in p1 its bolts flew during 20 Sword Combos (987 ticks), 24 Overheads (749) and 5 clock charges. | **The rest bolt waits** while the leader winds up or strikes its charge, Overhead or Sword Lane, and during a beat. | The big amber swings are read alone; the bolts fill the gaps. |
| R12 | Twin Wardens | 2 | Shadow Swords' rift pools (8 s) under Crossfire 7 times (1,222 ticks), Orb Volley 7, Rune Ring 6. Crossfire's safe gap can sit on a pool. | **Shadow Swords is a beat**; while its pools burn the violet Warden starts only Orb Volley and Blink (light); Crossfire waits until they are gone. Order p2: Mirror Ward → calm → Shadow Swords → calm → Crossfire … | Crossfire's "stand behind her" answer is never on burning floor. |
| R13 | Twin Wardens | 3 | Through the Rift opened during the whole ward's cast 5 of 7 times (177 ticks); the ward-breaking charge wound up over rift pools 6 times (1,011 ticks); the charge clock is random (10–12 s). | **p3 order:** Ward → calm → ward-breaking Charge → calm → normal turns …; Through the Rift is a beat of its own when its HP mark comes (it waits for the beat running, and holds the ward's cast and the charge). The charge leaves its random clock for the order. | The rift is its own moment; the ward-break loop is a fixed beat you can learn. |
| R14 | Twin Wardens | 2 | Not a rhythm overlap: with the Gun, the ignores bot never left p2 in 3 of 5 fights (600 s), because the Mirror Ward sends every shot back. | **No change here**; noted for the owner (a Gun player must shoot round the ward). Step 29 measures it. | — |
| R15 | Foundry | 3 | **Overpressure ignores the attack running:** of 18 burns, 8 came during a Molten Flood (1,393 ticks), 5 during a Slag Fountain, 2 during a Firestorm; of 20 casts, 7 during a Molten Flood, 7 during a Slag Fountain, 4 during Furnace Waves. A Vent Blast can shatter the very slab you hide on. | **Overpressure becomes a beat** (cast and burn): light during it: Bomb Launch only (no lines, no shots, no Vent Blast). p3 order: Overpressure → calm → Molten Flood → calm → Firestorm-free normal attacks → repeat. | "Get on a slab" is the only job for those 7 s; the slab is never under a flood lane or a fountain. |
| R16 | Foundry | 2–3 | The plate's forging (1.5 s) during Vent Blast 4 times, Slag Fountain 2, Furnace Waves 1. Drones alive 97–100 % of p2–p3, 4+ in 80 % of p3 (plate drones every 2 s plus Bomb Launch). | **The Plate becomes p2's beat** (forging and the first drone); no Bomb Launch while a plate drone lives (drones at most 3). | The plate and its answer (the drone) are read together, the floor holds fewer bombs. |
| R17 | Foundry | 3 | The Meltdown's edge steps (every 8 s) stand under everything (94 % of p3). | **Keep** (it is the arena's edge, as the lines-and-shots rule already says); no step begins during the Overpressure beat. | — |
| R18 | Hive Lens | 2–3 | During the Lattice's web (10 s): Petal Bloom 21 / 24 times (1,824 / 2,098 ticks), Lens Flare 15 / 16; in p3 burnt glass lay under the web 7 of 10 times. | **Light during the Lattice: Lens Flare only** (a ring at the boss); Petal Bloom waits. No Focus Beam in the 6 s before a Lattice is due (no glass under the web). | The web is the one moving thing; the strands are dodged, not strands plus petals plus glass. |
| R19 | Hive Lens | 2–3 | The Gaze is rare and missing late: 7 in p1, 3 in p2, **0 in p3** (the fast Gaze must fit before the next Lattice and its calm, `boss_lens.gd:251`, and p3 is short). | **The Gaze joins the order:** p2 Lattice → calm → Gaze → calm …; p3 Gaze → calm → Lattice …. The Lens's own Gaze/Lattice rule becomes the scheduler's. | Every phase shows its beam; p3's fast Gaze is seen. |
| R20 | Hive Lens | 2–3 | Drones alive 93–100 % of p2–p3 (by design: they feed the boss). | **Keep.** | — |
| R21 | Hollow Crown (Colossus) | 1–2 | One attack at a time, cooldowns 0.25–0.4 s; its shots fly only 2–4 % of the time. No set piece, no clock beside its attacks. | **Keep** (the owner's "fast moving pace fight"). It gets no beat order. | — |
| R22 | Hollow Crown (Prism) | 1–2 | Already a fixed rotation, one spell at a time, the next only once her shots are gone; shots 31–33 % of her time, all from the spell running. | **Keep**; it becomes the scheduler's simplest user (a rotation with no calm) only if that removes code, else stays. | — |
| R23 | The Fallen | — | **A mimic window and a remembered mechanic did run together**, against the code's own rule: a window open during a Time Wave 5 times (1,059 ticks), during a Riptide 4 (186); a window's warning during a Time Wave 5, a Riptide 6 (6 fights, 11–12 of each mechanic). Likely the HP-gate cast (66 %, 33 %), which comes "as soon as" the HP falls; to trace. | **Window and mechanic are two beats of one order** (Mechanic → calm → Window → calm …); the HP gate makes its mechanic the next beat instead of an immediate one. | Copying you and a boss mechanic never pile up; the rule the code states becomes true. |
| R24 | The Fallen | — | Its own attacks run inside a window (Combo 43, Volley 48 episodes): by design (it copies you then). | **Keep.** | — |
| R25 | Every boss | all | Phase gates bring 2–4 adds at each kneel; the lab has no spawn mix, so not measured. | **The adds come with the phase's first beat's calm**, not its strike: the first beat waits until they have risen (1 s spawn-in). | The kneel reads as "adds, then the signature", not both at once. |
| R26 | Every boss | all | Step 29 cuts boss HP 12 %; the shortest Blade phases become about 10–13 s. | **First beat 3 s after the kneel, first round with the calm only, signature first** (the §4 rule), for every boss with an order. | Every mechanic of a phase is seen even in a fast kill. |
| R27 | Siege Engine | 2 | p2 opens with the cart; its Lock came in 4 of 10 fights. | Keep the order (cart first) with R26's first beat at 3 s. | The Lock is seen more often. |
| R28 | Siege Engine | 2–3 | Turret Cross and Rail (the light attacks) ran inside the cart 12 / 15 times, inside the Lock 3–8 times: by Step 1's design. | **Keep.** | — |
| R29 | Every boss | all | Each beat module keeps its own copy of the rhythm (Tide: `dance_beat_*`, Siege: `sg_beat_*`, Warlord, Lens, Fallen: their own waits). | **One shared scheduler (§4)**; the Tide's and the Siege's beats move onto it, unchanged in behaviour (their tests are the proof). | No per-boss copy; one rule to tune. |
| R30 | Tidecaller | 2→3 | A Riptide row ran through the phase-3 kneel in 5 of 10 fights (348 ticks). | **A kneel ends the beat running** (as the hero's death does); the new phase's order starts after it. | The kneel is a real pause. |
| R31 | Siege Engine | 3 | **The Shockwave never came in 10 fights** (passed every time: no boulder standing, the shells landed too close to the Engine to leave one); the cart came in 3 of 10. | **A shell whose boulder does not fit where it lands leaves it at the nearest spot that fits** (within 3 m, a starting value), and the Shockwave waits for a boulder up to one Lock's length before it is passed. With R26. | The cover mechanic is seen in phase 3 by a player who fights up close. |

## 4. The shared scheduler

`BossSiegeBeats` generalized into one `BossBeats` (`src/sim/ai/boss_beats.gd`), used by every boss that has a beat
order in data. What it needs:

- **Data, not code, for the order.** A `beats` table on the boss (`data/bosses/*.tres`, compiled to a `BeatTable`):
  per phase the ordered list of beat kinds, `first_seconds` (3 s), `calm_seconds` (3 s), `gap_seconds` per phase
  (0 in the first round), and the `light` attacks (by id; today the Siege's LIGHT is a move list,
  `boss_siege_beats.gd:31`). The Tide's `dance` and the Siege's `siege` beat keys move into it.
- **Beat kinds behind one dispatcher** (`BossBeatKinds`: begin / running / may_begin / skip by kind id; a `match`, no
  lambda in a static table): the existing ones (SIEGE_LOCK, SIEGE_SHOCK, SIEGE_CART, TIDE_PULL, TIDE_RIPTIDE,
  TIDE_HIGH), the set pieces that become beats (QUAKE, GREAT_JAVELIN, BANNER, DUEL, BELL, TIME_WAVE, PLATE,
  OVERPRESSURE, LATTICE, RIFT, WARD_CHARGE, FALLEN_MECHANIC, FALLEN_WINDOW) and one generic **ATTACK beat**: "start
  attack `id` as a beat when the boss is between attacks", which covers Shock Lanes, the Echo, the Gaze, Egg Storm,
  Leap Chain, Brood, Shadow Swords and Mirror Ward with no new code.
- **One state for all:** `beat_boss, beat_phase, beat_k, beat_at, beat_run, beat_end` in `BossFightStore`, replacing
  `sg_beat_*` and `dance_beat_*` (a twin pair is one boss: the amber Warden's id). Hashed; the hash changes once, on
  purpose (golden list in PROGRESS).
- **One hold:** `BossBeats.holds(w, i, atk)` answers for BossAi's pick, punish and gap-closer (today split between
  `BossSiegeBeats.holds`, `BossTideBeats.pull_due`, `BossWarlord.due`, `BossLens.may_use`): from due to the end of
  the calm only `light` attacks start, for both bodies of a pair.
- **Ambient clocks ask it:** `BossBeats.quiet(w, boss_id)` for what runs beside attacks today (the twins' rest bolt,
  the quake pulses outside their beat, the meltdown's next step, the Tide's stream and waves as now).
- **The short-phase rule:** the first beat `first_seconds` after the first tick the boss stands in a phase, the
  first round with the calm only; a kneel ends the beat running (R30). A beat that cannot begin (a Shockwave with no
  boulder, an Overpressure with no safe slab, a Lattice with too few drones) waits up to its `wait_seconds`, then is
  passed.
- **Reader:** `BossBeats.state` keeps today's "beats" dictionary (running, next, in, held, order) for every boss, so
  the dev panel and the views read one shape.

## 5. The tests it needs

- **Per boss, 200 seeds** (`Seeds.count(1000)`): a bot fight (or the beat clock driven alone where a full fight is too
  slow), asserting: no two big beats run on one tick; no non-light attack starts from due to the end of a calm; for
  the Fallen, no window while a mechanic runs; for the Siege, no Shockwave with no boulder (Step 1's test, kept).
- **Every beat is seen in a fast kill:** the Blade bot with Step 29's HP shows every beat of each phase's order at
  least once in at least 9 of 10 seeds (the Siege cart and Shockwave, the Duel's recall, the fast Gaze).
- **Ignoring still costs:** per boss the "ignores" bot loses clearly more HP than the "plays" bot (the existing bot
  tests for Judge, Foundry, Lens, Twins, Warlord, Tide, Siege, Fallen; **new** bots for the Gatekeeper and the Brood
  Mother, which have none).
- **Move-only refactor proof:** the Tide's and the Siege's beat tests pass unchanged on the shared scheduler
  (`test_tide_beats*`, `test_siege_beats.gd`, `test_siege_bots.gd`).
- **Reachable:** an e2e per boss family that drives `main.tscn` into a boss room and reads the beat order from the
  reader (one batched e2e file).

## Decisions (owner, date)

| # | Answer | Built in |
|---|---|---|
| R1–R31 | NOT YET ANSWERED (`OWNER ONLY`) | — |
