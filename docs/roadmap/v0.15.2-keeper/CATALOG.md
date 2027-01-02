# Which cards can actually fill the Keeper’s wand?

0.15.2 · Keeper playtest · [Review the 15 choices](WANDS.md)

**A Keeper who picks up Void first can fill six of eight sockets using new, compatible offers.** Orbs reaches seven. Eight other forms reach eight, but they all need both available Free modifiers to get there. Upgrading a card takes no additional space. A spell or a power can win the fight and leave the same socket empty.

## A repeatable check at loop 2, floor 2

I tested all ten current forms in a clean, fully unlocked Keeper loadout with the real item and slot tables. Each run started with the named form, no other modifiers, no challenge, fusion, constellation or prior form. I enumerated eligible cards with `ItemPool.usable`, took each fitting pick with `BuildSlots.take` and stopped before the first replacement in each category. These are attainable capacities. Drop rates, prices and the order in a real run still matter.

The wand grows through 4, 5, 6, 7 and 8 sockets, then stays at eight. One Form, one Pattern, two Secondaries and two Elements fit. Free cards each take a socket without a category limit. The five Elements available to every Keeper form are Fire, Lightning, Frost, Venom and Bleed. Prism can extend the Element limit. A different pick order can retain older cards. A fusion folds two cards into one.

| Keeper form | Pattern picks | Secondary picks | Free picks | Slots filled |
| --- | --- | --- | --- | --- |
| Orbs | Backfire, Halo, Twin | Big Shot, Echo, Homing, Mine, Orbit, Pierce, Rapid Fire, Split, Swirl, Threadline | Chain Blast, Stress Mark | 7/8 |
| Laser | Backfire, Halo, Twin | Big Shot, Echo, Homing, Rapid Fire, Ricochet, Split | Chain Blast, Stress Mark | 8/8 |
| Void | Twin | Big Shot, Mine, Split | — | 6/8 |
| Lance | Backfire, Halo, Twin | Big Shot, Echo, Homing, Rapid Fire, Ricochet, Split | Chain Blast, Stress Mark | 8/8 |
| Rune Explosion | Twin | Big Shot, Echo, Homing, Mine, Rapid Fire, Ricochet, Split | Chain Blast, Stress Mark | 8/8 |
| Glaive | Backfire, Halo, Twin | Big Shot, Echo, Homing, Mine, Orbit, Rapid Fire, Ricochet, Split, Swirl | Chain Blast, Stress Mark | 8/8 |
| Seekers | Halo, Twin | Big Shot, Echo, Mine, Orbit, Pierce, Rapid Fire, Ricochet, Split | Chain Blast, Stress Mark | 8/8 |
| Wave | Backfire, Twin | Big Shot, Echo, Homing, Mine, Rapid Fire, Ricochet, Split | Chain Blast, Stress Mark | 8/8 |
| Wisps | Halo, Twin | Big Shot, Echo, Homing, Mine, Orbit, Pierce, Rapid Fire, Ricochet, Split | Chain Blast, Stress Mark | 8/8 |
| Ring | Backfire, Halo, Twin | Big Shot, Echo, Mine, Rapid Fire, Split, Swirl | Chain Blast, Stress Mark | 8/8 |

**A real six-card example** uses Void, Twin, Split, Big Shot, Frost and Fire. Mine would swap a Secondary. A new pattern swaps Twin. Two distinct compatible Free picks could fill the remaining sockets without changing Twin or Split. The Orbs default attack consumes no Form socket, so keeping Orbs leaves one fewer card to take.

**What this establishes** is a structural limit on these particular pick orders. It cannot reconstruct the exact five-card run from the recording. No offer weights, caps or cards have been changed for this research.

## Changing form after taking a card

An item can compile when already equipped even if the new form skips it in shops and offers. By contrast, the right column lists items whose effect is turned off with that form. The table excludes retired migration placeholders and includes Spiral only to explain old saves. Spiral is withheld from fresh ordinary offers by a separate check.

| Form | Compiles if already held, unavailable as a fresh modifier | Incompatible |
| --- | --- | --- |
| Orbs | Ricochet, Spiral | — |
| Laser | Spiral | Mine, Orbit, Pierce, Swirl, Threadline |
| Void | Backfire, Chain Blast, Echo, Homing, Orbit, Rapid Fire, Ricochet, Stress Mark | Halo, Pierce, Spiral, Swirl, Threadline |
| Lance | — | Mine, Orbit, Pierce, Spiral, Swirl, Threadline |
| Rune Explosion | — | Backfire, Halo, Orbit, Pierce, Spiral, Swirl, Threadline |
| Glaive | — | Pierce, Spiral, Threadline |
| Seekers | — | Backfire, Homing, Spiral, Swirl, Threadline |
| Wave | Spiral | Halo, Orbit, Pierce, Swirl, Threadline |
| Wisps | Spiral | Backfire, Swirl, Threadline |
| Ring | — | Homing, Orbit, Pierce, Ricochet, Spiral, Threadline |

For example, picking Rapid Fire on Orbs before changing to Void enables the fast version in the stress test. Taking Void first removes Rapid Fire from the new-offer pool.

## Keeper and shared modifiers

| Modifier | Type | Role |
| --- | --- | --- |
| Orbs | Default | Basic shot. Does not use a socket. |
| Glaive | Form | A spinning disc that flies out and back. |
| Lance | Form | Hold to charge, release a piercing energy ball. |
| Laser | Form | Hold, fires a lance every 3 s through every enemy. |
| Ring | Form | Fire a piercing ring with +30 % damage and your elements. |
| Rune Explosion | Form | A violet rune shield bursts out of you. |
| Seekers | Form | Darts that curve to the nearest foes. |
| Void | Form | Throw black holes that tug at foes. |
| Wave | Form | A wide slow wave that rolls through everything. |
| Wisps | Form | Keep aimed Orbs and gain three circling wisps that fire at nearby foes. |
| Backfire | Pattern | Also fire behind you. |
| Halo | Pattern | Fire in a full ring. |
| Twin | Pattern | Each level adds another shot. |
| Big Shot | Secondary | Bigger, stronger, slower shots. |
| Echo | Secondary | Fire again a moment later. |
| Homing | Secondary | Shots track enemies. One level. |
| Mine | Secondary | Your shots stop and wait as mines. |
| Orbit | Secondary | Your shots circle you before flying out. |
| Pierce | Secondary | Your shots pass through enemies. |
| Rapid Fire | Secondary | Smaller, weaker shots that fire faster the longer you hold. |
| Ricochet | Secondary | Your shots bounce off walls. |
| Spiral | Secondary | Legacy corkscrew motion. Excluded by the current item pool. |
| Split | Secondary | Your shots split on hit. |
| Swirl | Secondary | Your shots swirl at random. |
| Threadline | Secondary | Shots fired close together are linked by a cutting thread. |
| Bleed | Element | Bleed. Lv2, hurts more on the move. Lv3, bursts. |
| Fire | Element | Burns. Lv2, wider fire. Lv3, burning foes take more. |
| Frost | Element | Freezes. Lv2, frozen take more. Lv3, shatters. |
| Lightning | Element | Chains. Lv2, +1 jump. Lv3, every 6th hit, a strike. |
| Venom | Element | Poison. Lv2, it spreads. Lv3, it stacks. |
| Chain Blast | Free | Your attack and its splits all explode. |
| Stress Mark | Free | Nearby enemies show a weak side. Hit it for double damage. |

These are 24 Keeper definitions and seven shared definitions. Returning, repeated, splitting and orbiting attacks change by form. The short descriptions here give the card’s core role. The actual cells above govern compatibility.

## Automatic spells

These occupy their own four slots. The 18 definitions have five authored levels, with the initial loop capped at three. The rows below describe starting effects and base cooldowns.

| Spell | Base interval | Effect |
| --- | --- | --- |
| Ball Lightning | 12s | A slow orb rolls out ahead of you for 4 s, zapping the nearest enemy within 2.5 m every 0.3 s. |
| Blizzard | 12s | A 4 m storm settles on the densest pack for 4 s, hitting every 0.5 s and chilling everything inside. |
| Blood Thorns | 12s | Thorns burst out of the ground in a ring from 2 m to 4 m around you. Every enemy hit bleeds. |
| Burning Ground | 10s | A 3 m fire patch burns under you for 5 s. Enemies standing in it burn. |
| Fault Line | 10s | A crack seeks the densest pack, follows edges around cover and erupts. |
| Fireball | 12s | A slow fireball flies at the densest pack and bursts 3 m, setting everything on fire. |
| Frost Nova | 12s | Every enemy within 3.5 m freezes for 1 s and is pushed 1 m away. |
| Hemorrhage | 12s | Marks the enemy with the most HP within 10 m. After 3 s, all its bleed deals its damage at once and spreads to enemies within 3 m. |
| Ice Lances | 12s | 3 ice shards fly at the 3 nearest enemies, each passing through up to 2 more. |
| Leech | 12s | For 4 s, every bleeding enemy within 6 m is drained. You heal 1 HP for each 25 damage it deals, at most 10 HP a cast. |
| Meteor | 16s | A mark appears on the densest pack. 1.2 s later a huge strike hits 5 m and knocks enemies down for 0.5 s. Enemies can walk out of the mark. |
| Rune Beetle | 12s | A stone beetle rolls into enemies. The first element you apply coats its shell. |
| Second Hand | 14s | Record 3 s of weapon hits. A ghostly hand strikes the marks in reverse. Close hits merge. |
| Sky Strike | 12s | 3 bolts strike random enemies within 10 m, each jumping to 1 more. |
| Spitter Vine | 12s | A vine grows where you stand for 8 s and spits venom at enemies within 7 m, one shot every 0.6 s. |
| Static Field | 12s | A 2.5 m ring around you for 4 s. Every enemy touching it is shocked every 0.5 s. |
| Toxic Cloud | 12s | A cloud trails behind you for 6 s, a 2 m puff every 0.5 s that lasts 2 s. Enemies chasing you walk through it. |
| Venom Orb | 12s | An orb lobbed at the densest pack lands as a 3 m pool for 5 s. Each enemy in it gains a venom stack every 0.5 s. |

## Passives and powers

Twelve passive item definitions change the character without filling a weapon socket. Some need a specific utility, weapon or heat.

| Name | Effect |
| --- | --- |
| Cold Snap | Dashing chills enemies. Frozen ones take more. |
| Executioner | Deal more damage to weak enemies. |
| Heat Sink | Your vents hit harder and farther. |
| Kinetic Dash | Dash through enemies to hurt them. |
| Meltdown | Overheating explodes instead of stalling you. |
| Momentum | Attack right after a dash to hit harder. |
| Phase Strike | Blinking, or your bubble taking a hit, hurts nearby foes. |
| Swift Feet | Run faster and dash more often. |
| Thermal Edge | You run Hot sooner. |
| Thorn Mantle | Getting hit fires bolts all around you. |
| Vampiric Core | 5–6.5% chance per kill to heal 3 HP, based on rank. |
| Wildfire | Kills spread the fire. |

### Power rewards

| Name | Effect |
| --- | --- |
| Bellringer | Rest your weapon for 1.5 s. Your next hit sends out shockwaves for 40% damage each. Charging counts. |
| Crossfire | Attack 8 times with gaps under 1 s to summon side barrels for 2 s. Each barrel fires from a different angle. |
| Wall of Needles | Missed shots lodge needles in walls. Your next hit calls them back through the target. Cover stops them. |
| Passing Sentence | Hit different foes within 2 s. A quarter of your direct damage also hits the previous foes. |
| Pressure Valve | Vent just before overheating. Your next attacks spend one blast each to push enemies with a wide jet of steam. |
| Field Hospital | Stand inside a healing orb’s sanctuary to block ordinary bullets. Taking the heal closes the shelter. |
| Draw Cut | Dodge a melee swing at the last moment. Slash within 1 s to pass the attacker and strike from behind. |
| Treasure Fleet | Opening a chest banks rockets for your next weapon hit. Unfired rockets travel with you. |
| Bad Luck Charm | Lose at the Fortune Shrine to bank dice. Your next hit on a boss or elite rolls each die for 1–6 strikes. |
| Flywheel | Every fifth attack spins a cutting wheel in front of you. |
| Blood Mirror | Store damage taken. Your next attack shatters the mirror around you. Stores up to 60 lost HP. |
| Last Light | After 8 s without losing HP, block one regular shot and hit its source for 36. Extra ranks charge faster. |

## Stat cards and equipment

| Role | Stat definitions |
| --- | --- |
| Offense | Power, Haste, Reach, Precision, Ferocity, Close Quarters, Glass Cannon, Onrush, Overkill, Third Strike |
| Survival | Armour, Heat Shield, Vitality, Mending, Vent Mend |
| Mobility and timing | Adrenaline, Swiftness, Focus, Fast Hands, Reflex |
| Economy | Hoarder, Magnet, Scavenger, Greed |
| Disabled, zero draw weight | Lifesprout |

### Weapon and utility abilities

| Name | Effect |
| --- | --- |
| Aegis | Press to raise a bubble that absorbs 30 damage (+10 per level) for 1.5 s. When it ends, it bursts and knocks nearby enemies back. |
| Blink | Teleport forward. |
| Combo Sword | Increase damage of your combo and Lunge Cleave. |
| Pulse Gun | Increase the damage of your weapon and Scatter Blast. |

The active weapon skills are Scatter Blast and Lunge Cleave. Dash, Vent and the utility button sit outside the wand. Blink and Bubble are also represented in the utility data. Aegis uses the protective bubble. Summoner and Engineer have their own command and deployment actions. The City’s Heart is a survival relic.

## Fusions

The recipe retains the first ingredient’s place and folds in the second. These 38 pairs already cover delayed beams, path replay, shot capture, successive seals, followers and much more.

| Fusion | Ingredients | Behavior |
| --- | --- | --- |
| Live Rail | Laser + Lightning | Fire a lighter beam every 1.8 s. Hit its rail within 2 s to shock nearby enemies. |
| Harvest Moon | Glaive + Mine | Plant mines on the outward flight. Steer the returning disc through them to set off a chain reaction. |
| Event Horizon | Void + Split | Swallow ordinary enemy shots. On collapse, the well fires shards and turns captured shots against enemies. |
| Earthbreaker | Heavy + Fissure | Heavy swings carve cracks. Your finisher erupts them all. Crossed cracks erupt twice. |
| Ice Mill | Blade Storm + Frost | Blades grind inside frozen enemies and chilled bosses. Swing again to recall them through the pack. |
| Return Stroke | Lance + Echo | A fully charged lance plants a spike. Move before it echoes back toward you to sweep a second path. |
| Calving Tide | Wave + Frost | Leave ice fins behind each wave. Send the next wave through them to carry a surge of ice. |
| Seal of Ruin | Rune Explosion + Mine | Leave seals at the blast edge. Enemies crossing them trigger inward bursts. Recast to gather unused seals. |
| Storm Roost | Seekers + Lightning | Lodge feathers in foes. Strike a marked enemy to send lightning between feathers, even on a lone boss. |
| Furnace Choir | Wisps + Big Shot | Hold fire to feed one growing orb with your wisps. Release to launch it or keep firing until it fills. |
| Sunwheel | Glaive + Fire | Catch a returning disc to set it ablaze. It circles you once, cutting through nearby enemies. |
| Briar Tide | Wave + Venom | Waves sow rows of thorns. Lure pursuers into the wake as the thorns erupt 0.4 s later. |
| Thunderhead | Whirl + Lightning | Spin to charge a storm. Leave it behind to call down lightning, or keep spinning until it strikes after 1.4 s. |
| Glass Lance | Thrust + Frost | Thrust to launch an ice lance. Its tip shatters on impact, spraying five shards through the back ranks. |
| Iron Wake | Heavy + Lunge Step | Heavy swings drive a broad steel wedge through the front ranks. |
| Counterweight | Heavy + Counter | Hang a weight above your target. Step away to drop it early. |
| Scissor Blades | Blade Storm + Chain Cut | Two blades cross ahead of you. Catch a target in the middle to hit twice. |
| Blade Halo | Blade Storm + Orbit Blades | Two blades circle you in opposite directions and cut once each. |
| Undertow | Whirl + Lunge Step | Draw nearby enemies into a second, tighter spin. |
| Outer Edge | Whirl + Heavy | A ring of steel cuts enemies beyond the reach of your spin. |
| Harpoon | Thrust + Chain Cut | Hook the first enemy in line and reel it into melee range. |
| Piston | Thrust + Wave | Repeat your thrust twice. The last strike reaches the back line. |
| Backswing | Wide Arc + Wave | Follow your wide slash with a half-turn that cuts behind you. |
| Fault Fan | Wide Arc + Fissure | Three rows of steel teeth tear outward along your sweep. |
| Crosscut | Double Slash + Heavy | Two staggered cuts draw an X. Both hit the center. |
| Blade Stitch | Double Slash + Flurry | Plant a blade with each swing. Your next swing cuts between the two blades. |
| Orrery | Ring + Echo | Two moons travel with the ring. Each orbit sweeps through enemies again. |
| Crownfall | Ring + Big Shot | Drop a heavy crown on an enemy ahead. The impact crushes a wide circle. |
| Starcrusher | Void + Big Shot | Void leaves collapsing stars in its wake. The last collapse hits twice as hard. |
| Prism Bloom | Laser + Split | Split the first laser hit into three piercing rays. Each enemy takes one extra hit. |
| Afterimage | Laser + Echo | A second beam flashes back along the first stretch of your laser after a brief delay. |
| Relay Sigil | Rune Explosion + Echo | Two smaller seals erupt in sequence beyond the rune burst, following your aim. |
| Murmuration | Seekers + Echo | Twin volleys sweep around the pack and converge on a target in front of you. |
| Comet Nest | Seekers + Big Shot | Seekers gather a comet above you, then send it crashing into a nearby target. |
| Twin Reap | Glaive + Split | Two extra blades scissor out and back. Each can hit again on its return. |
| Riptide | Wave + Echo | When a wave ends, a second crest tears back to its starting point. |
| Fault Star | Lance + Big Shot | The tip of your lance bursts into six jagged crystal spikes at the end of its path. |
| Fireflies | Wisps + Split | Wisp shots call a firefly that pierces the pack and leaps to another target. |

## Other interactions

### Element pairs and passive combinations

| Name | Effect |
| --- | --- |
| Thermal Shock | A foe burning and frozen bursts when hit (up to x3). |
| Toxic Fumes | A poisoned foe catching fire leaves a gas cloud. |
| Ignition Arc | Chain jumps set enemies on fire (more jumps per level). |
| Boiling Blood | Bleed ticks on burning enemies deal more (up to double). |
| Cold Circuit | Chains seek frozen foes and hit them harder (up to double). |
| Black Ice | Poisoned foes slow up to 20% more. Frozen, poison holds. |
| Brittle | A frozen foe shattered or dead bursts its bleed. |
| Neurotoxin | Chain jumps carry poison (more jumps per level). |
| Arterial Arc | Chain jumps make enemies bleed (more jumps per level). |
| Sepsis | 3+ poison and 3+ bleed stacks, up to +20% damage taken. |
| Blood Harvest | Executions burst in blood and heal you. |
| Shatter Dash | Dash through frozen enemies to shatter them. |
| Slipstream | Momentum hits recharge your dash. |
| Spiked Phase | Phase Strike also fires your thorns. |

### Starbound cards

| Name | Effect |
| --- | --- |
| Arc Jump | Hits jump to a nearby enemy. +1 jump per stack. |
| Detonation | Kills burst for 20% of the victim’s max HP per stack. Half against elites and bosses. |
| Echo Cast | +25% repeat chance per stack. Every 100% guarantees a repeat. Max 3. |
| Fervour | +2% attack speed per kill for 3 s. Kills refresh it. Up to +60% per stack. |
| Rising Edge | +3% crit damage per crit for 3 s. Crits refresh it. Up to +45% per stack. |

### Constellations

| Name | Effect |
| --- | --- |
| Prism | One extra element slot. Duelist instead reduces element falloff. |
| Twin Star | Overlevels count double. |
| Glass Sky | Double damage, half max HP. |
| Starfall | Every 5th crit strikes another enemy. |
| Meteor | Every 5th attack calls a meteor. Starfall with Fire Lv 3. |
| Deep Wounds | Bleed, venom and burn stack higher and hurt more. |
| Supernova | Each Starbound card grants two stacks. Echo Cast still caps at 3 repeats. |
| Hunter's Sky | +50 % damage to elites and bosses. |

## Other heroes

The Duelist has 18 Blade-specific modifiers in addition to shared items. Its Pattern category is limited to one. The character-specific decks below are separate and do not silently inherit a new Keeper card.

| Blade modifier | Type | Role |
| --- | --- | --- |
| Orbit Blades | Free | Your slashes throw blades that circle you. |
| Blade Storm | Free | Your slashes throw blades that come back. |
| Chain Cut | Free | Your slash hits jump to the next enemy. |
| Counter | Free | Slash right after a dash to hit hard. |
| Double Slash | Pattern | Every slash repeats, mirrored. |
| Wave | Free | Your slashes fly as crescents. |
| Fracture Bank | Free | Combo hits lodge fragments. Your finisher rips them out. |
| Fissure | Free | Your slashes crack the ground and it erupts. |
| Flurry | Free | After a pause, a burst of fast swings. |
| Heavy | Free | Slower swings that hit much harder. |
| Dodge Imprint | Free | After a dash, your next attack comes from where it began. |
| Lunge Step | Free | Stronger lunges. Faster swings take shorter steps. |
| Parry Edge | Free | Destroy shots in your blade arc at the moment of impact. |
| Riposte Chain | Free | A slash kill strikes the next enemy. |
| Split Wave | Free | Flying slashes split. Without them, hits throw crescents. |
| Thrust | Pattern | Stab farther and harder, but narrower. |
| Whirl | Pattern | Every slash becomes a full spin. |
| Wide Arc | Pattern | Your slashes sweep wider and farther. |

### Summoner and Engineer

| Hero | Type | Name | Role |
| --- | --- | --- | --- |
| Engineer | Form | Pulse Sigil | Inscribe a sigil that damages nearby foes with each pulse. Roll a bomb over it to trample foes. |
| Engineer | Form | Astral Orb | Drag to draw a path or tap to place one. Ram the orb with your barrier to reverse it. |
| Engineer | Form | Prism | Tap to build. Hold to focus the beams. A passing bomb sprouts spinning rays. |
| Engineer | Form | Star Mortar | Stars strike after a delay. A passing bomb scatters smaller blasts on detonation. |
| Engineer | Form | Rune Mine | Nearby traps chain on contact. Roll a bomb across one to lay a mine trail. |
| Engineer | Form | Seeker Stone | Tap to summon a seeker. Hold to steer your stones. A passing bomb seeks enemies. |
| Engineer | Free | Gravity Well | Briefly draw foes toward the impact, orb path or beam. Pulls cannot stack. |
| Engineer | Free | Impact Rune | Crush the centre of each hit. Slows the attack cycle by 0.2 s. |
| Engineer | Free | Aftershock | Repeat the attack at its old position with earlier effects at half power. |
| Engineer | Free | Frost Rune | Chill targets for 2 s. Ordinary enemies also freeze briefly. |
| Engineer | Free | Shatter | Burst chilled foes for area damage. Powered hits also trigger bursts. |
| Engineer | Free | Rune Link | A powered machine zaps the line to its closest visible neighbour. |
| Engineer | Free | Surge | Dash near a machine to fire it and power it for 4 s. |
| Engineer | Free | Third Machine | Build three machines. Each attack is 20% narrower. |
| Engineer | Free | Salvage | Replacing a machine detonates the old one and transfers its cell. |
| Engineer | Free | Junction | Steer orbs at crossings. Route attacks through machines and shields. |
| Engineer | Free | Splitter | Leave a copy on the original path when turning. Other impacts fork. |
| Engineer | Free | Bolt Glyph | A flying glyph fires bursts. Hold attack to focus fire near your aim. |
| Engineer | Free | Mender Glyph | Dash within 5 m of a foe to heal 4 HP. Recharges in 6 s. |
| Engineer | Free | Blast Glyph | Lob bombs at nearby enemies. Hold attack to target foes near your aim. |
| Engineer | Default | Glyph Sentry | Two builds, 7s each. Dash near machines to repair. Mint cells add lightning. |
| Summoner | Form | Hunters | Click a target per spirit. Focus both or split the pack. |
| Summoner | Form | Stampede | Hold to send the pair through foes. Move to bend their return. |
| Summoner | Form | Moonwheel | Steer a pulsing orbit. Release to circle yourself. |
| Summoner | Form | Wardens | Click to post each guardian. Their expanding rings hit enemies as they pass. |
| Summoner | Form | Ambush | Hold to flank a spot, then release to close both spirits on the pack. |
| Summoner | Form | Procession | Walk to leave a spirit train. Hold to lash both followers toward your aim. |
| Summoner | Free | Soul thread | Bind a moon moth. A cutting thread links your two lead spirits. |
| Summoner | Free | Ghost trail | Summon a hunting wolf. Your spirits leave ghost fire for 1 s. |
| Summoner | Free | Echo pack | Call a shade. Echoes repeat your path and earlier effects after 0.4 s. |
| Summoner | Free | Reins | Raise a stone sentinel. Cutting tethers link your spirits to you. |
| Summoner | Free | Lanterns | Summon a charging ram. Flames orbit both lead spirits. |
| Summoner | Free | Wide formation | Call a prowling panther. Your spirits spread out to cover more ground. |
| Summoner | Free | Brood | Bind a spider. Its two young copy your formation and cut home on Recall. |
| Summoner | Free | Blood Scent | Bind a hound. Mark separate prey for your pack. Marks jump on a kill. |
| Summoner | Default | Spirit command | Hold to steer your spirits. |

## Local evidence

Review the [form table](../../../data/wand/attack_slots.tres), [wand progression](../../../data/wand/wand.tres), [offer filter](../../../src/sim/items/item_pool.gd), [slot rules](../../../src/sim/abilities/attack_slots.gd), [spell rules](../../../data/spells/spell_rules.tres), [fusion recipes](../../../src/sim/abilities/fusion_recipes.gd), [character decks](../../../src/app/character_trial/roster.gd) and [power list](../../../src/sim/abilities/run_powers.gd). Names and short descriptions come from the game’s [English text](../../../locale/strings.csv) and [content tables](../../../data/).
