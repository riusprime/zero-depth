# After the five-loop playtest

This is a private follow-up to the preserved Windows candidate at `52af4cae8`. The two builds share a campaign only when launched for personal play. Automated checks always use a different user directory. The old ZIP, comparison build and private practice kit are independent.

## What to try

1. Hold Tab or controller Select during a long floor. The map stays visible alongside inventory, combos, passive powers, Starbound effects and attributes. Scroll using the mouse wheel, Page Up and Page Down or the right stick. Release to hide the panel. Time keeps moving. Abilities and spell timers keep the same positions and the short weapon-slot display stays by the health bar.
2. Experiment at a fusion shrine. The shrine considers the cards in your build and asks for confirmation before spending them. A completed fusion frees one slot and records the result in Codex → Cards. An unplayed recipe stays secret. [Design notes](../../design/FUSIONS.md) contain spoilers for all fourteen.
3. Vampiric Core now rolls once per kill credited to the player. A success restores up to 3 HP, sharing the existing 15 HP per five seconds limit with Blood Harvest. The chance progresses from 12% to 18%, 24% and 30%. After the first pick, upgrades can appear on floors 2 and 4 in later loops at a quarter of the ordinary weight, subject to the loop limit. Misses, full health and kills after death spend no healing budget.
4. After the Hollow Crown, visit the Challenges station. Existing victories count. Achievements remain available through the Codex. All four heroes can play. Each Challenge has one ending, no loop and a shared Challenge Continue slot separate from the campaign. First victory adds a robe and a power for subsequent regular runs.

| Challenge | Rule | First clear |
| --- | --- | --- |
| Overdrive | Convert bonus damage to attack speed. Keep base damage, criticals and elements. No diminishing returns. Attack timing still respects physics ticks, animation and cooldowns. | Flywheel releases a burst on every fifth attack. Slipstream robe. |
| Double Edge | Deal and take double damage. | Blood Mirror stores retaliation for your next attack. Garnet robe. |
| Last Breath | Play at one maximum HP. | Last Light recharges while avoiding damage and intercepts an eligible enemy shot. Vigil robe. |

The no-hit achievement tracks a complete campaign. Mastery records the attack equipped when the Hollow Crown's final body dies. There are 24 entries across the four heroes. The last one unlocks the animated Firmament robe. A modifier on the Blade does not count as a separate base attack.

## The new Heart

[Encounter guide](ABYSS.md) · [Simulation and Continue](ABYSS_SIM.md)

Enter a fresh Void floor. Dodge the opening sequence while the singularity consumes attacks. Four targeted rifts send attackers toward the obelisks. Separate hunters engage the hero. A second strike shatters an obelisk. After defense, dash through two intact cores the first time and three on later cycles. The Heart splits open, stops attacking and drops its pull. Deal damage while it is silent.

The opening lasts up to nine seconds. The first ends at 35% remaining health if reached early. Any later opening can finish the fight. If it survives, four new cores appear and the sequence repeats. Losing too many cores instead triggers gravitational collapse. A qualifying resurrection relic can save the hero. These are playtest tuning choices.

Continue from an older active Heart fight retains that fight's threshold rules. The original practice snapshots are historical and cannot demonstrate the new defense sequence. Unlocks, Deep rewards and the separate ending remain in place.

## Scope of verification

The 6,755 passing tests and eight pre-existing pending tests in [QA](QA.md) refer to the preserved candidate. The owner completed five loops manually and waived automated Windows endurance. The new gameplay has targeted tests and separate capture and packaging evidence. Do not apply the earlier campaign timing to this version.

The eight passing focused runs cover 575 distinct tests in 73 scripts. This count excludes repeated cases. They cover the four starter heroes, old and new Heart states, a fourth window, defeat, save isolation, mastery, reward eligibility, interruptions and both locales. A fresh visual review caught two problems that layout tests missed. Section headers now translate explicitly, and the ability row keeps its own drawing commands because its cached texture could be empty after several idle frames. Inspection with 36 items was captured again at 1600 × 900 in both languages. Unit layouts include 1280 × 720 and 1920 × 1080.

The preview retains all 887 previous portable shader groups and adds eleven from the new visuals. The unchanged primary bank has 596 groups. The supplemental archive has 302. These are engine programs only. The build contains 61 baked enemy pose tables and 874 content entries. The reference campaign snapshot and the original ten practice files remain outside the game.

The silent Heart demonstration starts at defense and stages the hero's position, attacks and anchor dashes. The second take deliberately lets attackers break the cores. It illustrates the encounter and does not establish a win rate. Both takes precede the final idle HUD fix. The refreshed gameplay stills show the current control row.
