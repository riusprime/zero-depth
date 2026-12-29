# Playtest the long run

## Try the release in five minutes

For your own campaign use **Play Zero Depth 0.15.0.cmd** at the workspace root. The **Play Preview.cmd** and **Play Safe.cmd** shortcuts under **Playtests/0.15.0** share the same personal progress on D:. Keep that folder and its backups across versions.

For a short test, open a numbered launcher in **Playtests/0.15.0/Encounters** and choose **Continue** on the title screen. Each launcher copies its starting save to a fresh session. Its unlocks and choices stay separate from your campaign.

**The public ZIP contains no saved games.** Opening its executable or portable safe launcher uses the player's normal Windows profile. See [local and public builds](../../boost/PLAYTESTS.md) for the distinction.

Start with **08** for the full boss entrance, **09** for the dash puzzle or **10** for a late beam and the payoff. To check the route, run **02** twice and take a different gate each time. For a ten-minute build check, add **01** and **07**.

| Save | Loop · Floor | HP | What to try |
|---|---|---|---|
| 01 · Fusion Shrine | 1 · 3 | 171/182 | In the Ruins, preview Wave and Frost. Back out once, then merge them into Calving Tide. Check the freed slot and both investments. |
| 02 · Choose a gate | 2 · 3 | 428/428 | In Silent Belfry, walk between the active gates. Check the blue swirl and the purple distortion. The normal route leads to Starfall. Purple leads to the Void. |
| 03 · The Void | 2 · 4 | 439/439 | Look for a Rift Ray. Step sideways after its lane locks. Cross into the Hollow Bloom's safe middle and watch the Gloam Weaver's two shots converge. |
| 04 · Starfall waves | 3 · 4 | 620/620 | Watch the pink and violet islands behind a busy fight. Check the nearest enemy's attack cue through the hero's own effects. |
| 05 · First final approach | 1 · 5 | 283/283 | Approach the final encounter. Check Loop access at the first living boss body, including a defeat. |
| 06 · Late final approach | 3 · 5 | 870/870 | Inspect the same destination with a mature build. Check the health bar, damage totals and route after the fight. |
| 07 · Ruins surge | 3 · 5 | 777/777 | Track your feet during a dense volley. Try reduced effects, turn through the nearest gap and watch the next local warning. |
| 08 · Heart of the Abyss | 1 · 4 | 239/239 | Before attacking, look under the Heart. The floor is already broken. Slabs should rise from different parts of the rim, curve inward and disappear. |
| 09 · Broken anchors | 1 · 4 | 239/239 | Dash into two different gold crystals. Let the last one fly in on its own. On another attempt free just one and wait for the timeout. The first penalty is smaller and progress remains. |
| 10 · Exposed Heart | 1 · 4 | 239/239 | Step outside the beam's sweep after it locks. Finish the fight, watch the last fragments fall in and watch for the automatic first-clear unlock. |

The three Heart saves share one encounter. The full fight uses one health bar. When it reaches 70% and 35%, try shooting the core. Shots should disappear into it. Dash through two crystals on the first break and three on the second. A gold burst confirms each success. Each rupture gives you five seconds of extra damage. File a timing issue if the final successful dash fails because the crystal is still in flight.

The Gun Void form unlock belongs to the profile that clears the fight. To keep it on a campaign, clear the Heart in that campaign. The ten practice sessions stay separate. With a fresh profile you may see introductory hints and achievement messages on a late floor. Leaving early and starting a new example creates a new copy. To check Continue across application restarts, use the regular Play Preview campaign.

## Try a complete run

Begin a fresh preview campaign. Play through the first ending and the next loop. Spend at least 80 minutes in active play. Compare the first room and a late crowded fight, including both the camera and how long it takes to regain control. Check a secret by firing at the crack, then dashing into it. Try Rising Edge or Fervour with its three-second trigger window. Let its stacks expire, rebuild them, and pause with the timer active. Check another timer after Continue.

Keep separate notes for the first offer you decline because it no longer improves the build, the worst missed attack warning, any wall or gate that appears late, and the final damage recap. Include the hero, input device, language, effects setting, floor, loop, seed and nearby ability choices. The [measured builds](PROGRESSION.md), [enemy families](REGIONS.md), [Heart mechanics](ABYSS.md) and [campaign evidence](ENDURANCE.md) give reproducible comparisons.

# Playtest the campaign director

Open `project.godot` with [Godot 4.8 stable and the matching debug extension](../../boost/GODOT_4_8.md). After importing, use F5 to start the game. For a Windows Boost test, re-export the current source and open `build/parallel/ZeroDepth.exe`. For a first impression, play through a few rises without opening any tools.

## Start with the same region twice

Try **14** and **108** with Blade. Both start in Night Rocks. One opens with a preference for separated firing angles and the other draws from the full local mix. They also draw different bosses. Look for an opportunity to break a firing lane through movement while still managing the nearest pursuer. Enemies can be killed, kited away or bypassed. A run can reach its boss without seeing any specific combination.

For an exact start, launch the source project from its directory with `godot --path . -- --seed=14`, substituting the Godot executable path if needed. Start a new run. The next restart increments the seed. Relaunch for an exact second start. Continue uses the saved seed. F5 and the 4.8 Boost player share the existing `Zero Depth 090 Boost` profile. To use disposable progress, this PowerShell example scopes both data paths to a child process. Replace the executable path and seed as needed.

```powershell
$engine = (Resolve-Path 'C:\Tools\Godot\4.8\Godot_v4.8-stable_win64.exe').Path
$runSeed = 14
$profileRoot = Join-Path ([System.IO.Path]::GetTempPath()) "ZeroDepth-4.8-Director-$runSeed"
$start = [System.Diagnostics.ProcessStartInfo]::new()
$start.FileName = $engine
$start.WorkingDirectory = (Get-Location).Path
$start.Arguments = "--path . -- --seed=$runSeed"
$start.UseShellExecute = $false
$start.EnvironmentVariables['APPDATA'] = $profileRoot
$start.EnvironmentVariables['LOCALAPPDATA'] = $profileRoot
[System.Diagnostics.Process]::Start($start)
```

All nine examples below used a real new floor, Blade and no movement through the first pack. The preference appeared at tick 540. The first draw and the regional weights survived a live tuning reload. The notes describe a skill worth looking for when the right enemies appear. They give no orders to the AI. Enemy unlocks, cap space, room geometry and the pack's own draw still decide the result.

| Seed | Opening region | First preference | Floor boss | What to try |
| ---: | --- | --- | --- | --- |
| 14 | Night Rocks | Crossfire | Brood Mother | Move off one shooting line while a Stone Thrower or pursuer threatens a second angle. |
| 108 | Night Rocks | Mixed | Gatekeeper | Take the same route through a crowd and watch for different combinations. |
| 1 | Red Canyon | Swarm | Warlord | Pull light enemies together, then clear a way past a Kiln Beetle. |
| 8 | Frozen Shore | Unstable | Warlord | Pick a landing spot before a dash on the ice. Leave a second direction open. |
| 9 | Hanging Market | Hunt | Silk Leviathan | Change course after a pursuit starts. A committed turn should still work. |
| 10 | Ruins | Siege | Gatekeeper | Bait a Warden's commitment and move toward its exposed side. |
| 22 | Wispwood | Hunt | Graftheart | Turn a pursuit away from threatened ground before spending a dash. |
| 39 | Silent Belfry | Siege | Tollmaster | Pick a priority target while watching for a second threat. |
| 116 | Starfall | Crossfire | Warlord | Step between firing angles while keeping space for displacement. |

### Two fights to watch

In the five-minute campaign check, seed **14** with standard damage had the largest drop in HP loss, from 697 to 495. It also produced 27 more kills. Check whether a player can exploit one position indefinitely. Seed **11** with the high-damage profile moved the other way, from 564 to 727 HP lost and 12 fewer kills. Check for an unreadable overlap or a way out that becomes visible too late. The profiles are scripted damage multipliers with emergency heals. The seed reproduces the start, while movement and equipment change the fight.

## Look at a specific fight

In a run, **F10 → Tools** pauses the simulation. Scroll to the existing intensity readout. A second line appears once the cycle has a preference, whole extra points or an active refill.

- `mix CROSSFIRE` means this cycle can favor separated shooters. A non-Mixed preference influences about one pack in three when a compatible row is available. Mixed keeps local composition without a regional bonus.
- `extra 12/30` means this rise has used 12 whole points of the total secondary allowance. Hits, close kills and the first nearby enemy still contribute separately. Only HP loss and close enemies delay the ordinary drain.
- `refill 1.5 s` is the remaining taper after a crowded Quiet. More than two nearby survivors can start it. A clear ends it. A strong standing with a full kill window skips it. An active surge can still share a crowded Build-up.

## Acceptance checks

| Play | Expected behavior | Report if observed |
| --- | --- | --- |
| Clear early, then carry a strong build into later rises | Reinforcements arrive regularly as the cap opens. A fast clear can earn space and keep moving. | Long empty travel while Build-up has legal spots and cap space, or weaker enemies as the run ages. |
| Leave survivors alive through Quiet | They continue attacking. The next groups return over a short interval. A due surge can start once Build-up opens. | A stack of new announcements during recovery, a simultaneous dump of delayed packs or a running surge cut short by Quiet. |
| Get pressure from four or more sides | The next group favors a direction outside the largest gap when the sample permits it. The player still has to make the opening work. | Repeated surrounding spawns with no response time, or a permanently safe lane. Existing enemies can still pursue through a gap. |
| Kite through a doorway, then rush the boss | The fight follows naturally. No new objective, wave gate or room reset appears. | A forced sequence, newly blocked exit or a pack placed inside a reserved combat room. |
| Check a tight room and a broad room | Lines, wedges, files and loose groups start in legal space. A blocked pattern can scatter. Ordinary steering takes over at once. | Enemies arriving inside walls, within the safe distance or stacked directly on a partner. |
| Resume a run and check a busy late floor | Resume respects the saved fight. Check frame pacing during ranged pressure and an active horde. | A repeated cue, new regional preference on resume, stutter or other difference from the expected game feel. |

For a useful report, capture the run seed, floor, build, approximate time, what you were trying to do and the moment it became too easy, unfair or slow. The [automated checks](evidence/CAMPAIGN_CHECK.md) cover repeatability and population limits. Only play can settle the feel.
