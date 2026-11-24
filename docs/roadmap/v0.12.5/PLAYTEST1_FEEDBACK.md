# v0.12.5 — the owner's first playtest (2026-11-24)

The owner played one run of about an hour on their PC, on `claude/v0125` at `cf1aebda`. These are their notes.
They asked for "a structured plan document" with nothing left out, handed to a new session to build.

The owner's rule from the v0.12.0 round still holds. When they said what to do, the fix is applied directly. When
the change is open ("we need to find a way …"), it is talked over with them first, through the gates in
`docs/process/OWNER_GATES.md`.

Kind:
- **D**: direct fix.
- **Q**: open; discuss before building (each one's question is in §3).
- **M**: measure first, then bring the numbers to the owner.
- **+**: positive; nothing to do.

## 1. Every owner line

| Id | Area | The owner's line (condensed; the full words are in §4) | Kind | Step |
|---|---|---|---|---|
| P0 | Performance | Over the whole hour, frames stayed above the minimum, except "just a moment or two". "So pretty good with that." | + | — |
| P1 | VFX | When many effects stack up, they are "a bit overwhelming". Fire and frost are the strongest. Fire covers the whole enemy and turns it red, so "you cannot see the model anymore". | D | 31 |
| P2 | VFX | The trails of the regular Gun and of Wisps are too long, and they hide the enemies. | D | 31 |
| P3 | VFX, Siege Engine | The fireballs' long trails "occupy most of the field of view". | D | 31 |
| P4 | Boss rooms | "bosses should be always in empty rooms, because the obstacles make the some bosses mechanics pretty hard". | D (+Q4a) | 32 |
| P5 | Tidecaller | In the safe-spot mechanic, the room turns to water and the player walks to a circle. The player needs "a little bit of time extra" to get there. | D | 33 |
| P6 | Tidecaller, and every such mechanic | These mechanics need more signalling: "the arrow, it's very small and it's difficult to see". The player must notice that it is happening, find the circle and understand it. | Q6 | 33 |
| P7 | Clockwork Judge | Echo teleports the player, sometimes into his bullets, and the player is hit. "you cannot control it". Add a timer or something that helps the player understand, or rework the mechanic into something "more understandable and fair". | Q7 | 34 |
| P8 | Clockwork Judge, and every boss with arrows | The orbs of the slow-time cast sometimes appear too far away, and their arrows sit under the UI where they can't be seen. Bring the arrows closer to the middle of the screen and make them "a little bit more visual", for all bosses. | D | 35 |
| P9 | HUD | The new stats display overlaps other HUD elements. The new order, bottom corner upward from the biggest row to the smallest: the stats at the bottom, the build above them, the ability cooldowns on top. | D | 36 |
| P10 | HUD, cards | The cards that show an element combination still use the old icons. "We need to find a way of showing this in the new visuals." | Q10 | 37 |
| P11 | Balance, attack forms | After the rework, Wisp felt "way stronger" than Wave and Void. Void should be **tier S**, but its damage "didn't quite affect the enemies, or it wasn't well represented". That run may also have had fewer power cards. Run tests to find out whether Void really is weaker. Wave used to be very strong and isn't now. | M | 38 |
| P12 | HUD, threat | The threat window at the top left is "too visual". Remove the window: show the word "Threat" in red, perhaps with the curses, in little space. | D (+Q12a) | 39 |
| P13 | Map | Opening the full map with Select still draws the window behind it. Remove it, so the big map looks like the minimap made big. | D | 39 |
| P14 | Audio | The door sound is too low. Raise it to give the feeling "you are entering the boss dungeon right now". | D | 40 |
| P15 | HUD, icons | The ability cooldown icons should use the new icons, so they match the new visuals. | D | 36 |
| P16 | Heat | The circle around the hero is "not the thing that we actually want". Instead, light the hero itself near the top of the heat, "a little blink over the character", on the model, never a circle. The owner said "19%"; read as 90 %, the threshold set in this version (Q16a). | D (+Q16a) | 41 |
| P17 | Portals | The purple tint over the whole map when a portal takes the hero is too strong. Lower it by about 15–20 %, "and then we'll see how it fits". | D | 41 |
| P18 | Siege Engine, cart | When the cart appears, it should start slower, giving the player "a couple of seconds" to notice that a cart is moving and that they must go there. | D | 42 |
| P19 | Siege Engine, cart | Breaking the cart explodes and damages the player, but breaking it should be a reward. The new mechanic: a cart that reaches the boss enrages him for 10 s, so he goes faster and does more. A broken cart costs the boss 30 % of his HP. ("it happened twice, so 30% would be a good number"). The explosion no longer hurts the player. | D (+Q19a) | 42 |
| P20 | Siege Engine, cover | In phase 2, the ground slam hit the player while they were behind a rock. Check the cover again (it was fixed in step 1b). | D (bug) | 43 |
| P21 | Rune Ring, Wardrobe | Added the same day (2026-11-24). When choosing a robe, the player previews each one on the hero before equipping it, "like a character selection screen in videogames". The two expensive ones, The Fallen's Regalia and the Divine Hollow Crown, show blacked out, as locked characters, until they are unlocked. | D | 44 |
| P22 | Performance, start-up | Added the same day, "for the end of the plan". The game freezes a bit when it opens and takes a lot of resources. A friend's computer froze, and they lost their Discord connection to the spike. | M | 45 |
| P23 | Performance, boss entry | Entering some bosses gave a small freeze. | M | 45 |
| P24 | Options | Tweaking some options crashes the game. Add an Apply button, and make sure the options apply properly without a crash. | D (bug) | 46 |
| P25 | Map | Added the same day: "for the map remove the leyend that explains every Icon, we dont need that". The full map loses its icon legend. | D | 39b |
| P26 | Start-up | Added the same day, after step 45: "keep the 4 thread cap, but dont games have like a loading screen so the menu does not lag when opening it?". Then: "what we want is that menu loading + the game not making a huge spike so it is distributed evenly and not a spike load at al the same time during this load screen". The title splash stays while the menu's warm-up and the game's first loading run, paced evenly (a few compiles at once, a time budget per frame) so the CPU stays level instead of spiking; then it fades into a smooth menu. The thread cap stays 4. Proof: a CPU-over-time trace of a cold launch, before and after. After step 45b's numbers (the title held 21 s cold and 18 s warm) the owner chose "Hold only on first launch" (step 45c). | D | 45b, 45c |
| P27 | Laser | Added the same day, "one last change to this feedback": "for laser, we need a way to let the player know its cooldown and Laser hitbox should be bigger, easier to hit, just abit, cometimes it goes so near enemies it looks like it hits but it doesnt". A wordless cooldown cue, and a slightly wider hit (starting value +20 %) so a beam that looks like it touches an enemy hits it. | D | 47 |

The first notes asked for no performance work. P22 and P23, added later the same day, bring start-up and boss entry
into scope (step 45). The rest of performance stays out of scope for v0.12.5.

## 2. Steps

The step numbers continue from the PLAN. Each step is small and reports back. Every player-facing change is
reached from `main.tscn` by its e2e test, and every new string goes through `tr()` with `en` and `es`.

### 31. Effects never hide what they hit (presentation only): P1, P2, P3
- Burning and frozen enemies keep their model readable. The fire's red covers less of the body; the burn shows as
  flames on the body plus a light tint, not a solid red coat. Frost is toned down the same way. With many stacks,
  the strength is capped.
- Shorter trails on Gun shots, Wisps and the Siege Engine's fireballs, so they no longer cover the field.
- Effects come from the premade packs (PD-13); only their parameters change.
- Proof: before/after shots of one crowded fight, with fire, frost, Gun and Wisp, and of the Siege fireballs. Show
  them to the owner.

### 32. Every boss room is empty (sim map + tests): P4
- No obstacles in any boss room (rocks, pillars, props that block or cover), on every floor.
- Exceptions: a boss's own mechanic pieces stay, such as the Siege Engine's lock boulders (it has no fight without
  them) and the Gatekeeper's spikes (step 12). Ask the owner (Q4a).
- Test: every boss room on 200 seeds has no blocking obstacle apart from the listed mechanic pieces.

### 33. The Tidecaller's safe spot is found in time (sim + presentation): P5, P6
- D: a longer warning before the water hits. Starting value: +1.5 s on the safe-spot wind-up. Check that the
  rhythm still keeps beats apart (`BossBeats`).
- Q6: how to signal it. Bring the owner a G2 mockup of 2–3 options. Each option must be wordless (owner,
  2026-11-15: no text explaining a mechanic):
  - a bigger arrow at the screen edge, pulsing;
  - a light column or ring that rises from the circle;
  - the floor darkening toward the water, with the circle left bright.
- Whatever the owner picks also applies to the other "go to the safe spot" mechanics.

### 34. The Clockwork Judge's Echo is fair (sim + tests): P7
- Q7, the options to put to the owner:
  - **(a)** A visible countdown on the hero (a ring that closes) and a marker where the hero will land. The landing
    spot is chosen free of bullets for its first 0.5 s.
  - **(b)** The Echo marks the spot first, and the hero is pulled there only after a 1 s telegraph. Bullets near
    the spot vanish when it lands.
  - **(c)** Rework it, for example into an echo copy that fights the hero, with no teleport.
- The lead's default, if the owner agrees: (a). The bullet-free landing goes into the sim; the ring is presentation.
- Test: over 200 seeds, a teleport never lands the hero inside a live bullet's next 30 ticks.

### 35. Off-screen arrows are close to the middle and easy to see (presentation only): P8
- Every boss mechanic's off-screen arrow sits on an inner ring around the screen centre, never at the screen edge,
  and stays clear of every HUD panel. The arrow is larger and pulses. Bosses with arrows: the Judge's slow-time
  orbs, the Tidecaller's safe spot and the rest. Find them all with grep.
- Proof: a shot with the farthest orb placed under where the HUD would be.

### 36. The bottom-corner HUD stacks in order, with the new icons (presentation only): P9, P15
- Bottom corner upward, biggest row to smallest: stats, then build, then cooldowns. Nothing overlaps at 1080p or
  at the smallest supported window.
- The ability cooldown icons use the new icon set. Find out which set "new" means (the stat icons of steps 17–28,
  or the card-role icons). Icons the owner still owes go in `OWNER_TODO`, with placeholders meanwhile.
- Proof: one shot of a full build.

### 37. Element-combination cards in the new look (presentation): P10
- Q10: bring the owner a G2 mockup of 2–3 ways to show an element combination in the new card look (variant B, the
  role tint), for example two element icons merged, a split tint, or one combined glyph.

### 38. Attack forms measured, then tuned with the owner (sims + data): P11
- M: measure each attack form's damage per second over the same builds (equal power cards, on loops 1 and 2) with
  the balance bots (`docs/balance/SCORECARD.md`). Compare Gun, Wisp, Wave, Void and the rest, against single
  targets and against packs.
- Also check whether Void's damage is shown well: hit numbers, hit flashes, the kill feel. "it wasn't well
  represented" may be a reading problem, not a numbers problem.
- Report the table to the owner. Target, from the owner: Void is tier S; Wave is strong again; Wisp is not
  far above the others. Retune only with the owner's go on the numbers (no blind retune).

### 39. The threat and the big map stay out of the way (presentation only): P12, P13
- The threat window is gone. The top left shows "Threat" (via `tr()`) in red with its tier. Q12a: should the
  active curses show as a short line or as icons beside it?
- The full map (Select) has no background window. It looks like the minimap (variant C), only larger.
- Proof: one shot of each.

### 40. The boss door is heard (presentation only): P14
- The boss door's sound is louder (`boss_door_impact`, `audio_events.gd`), and it may get a low swell, so that
  entering the boss dungeon feels like an event. Check whether the owner meant only the boss door or every door;
  the default is the boss door.

### 41. The heat glows on the hero; portals tint less (presentation only): P16, P17
- Remove the heat circle. Above 90 % heat, the hero model itself lights up with a short blink every so often (an
  emissive pulse on the avatar). The subtle hiss stays.
- Q16a: confirm that the owner's "19%" means the 90 % threshold.
- The portal's purple screen tint is 15–20 % weaker. Starting value: 18 % lower.

### 42. The Siege cart is a reward to break (sim + tests + sims): P18, P19
- The cart starts slowly: about 2 s at low speed, then its normal speed.
- Breaking the cart no longer hurts the hero. Its explosion damages only the boss: 30 % of his max HP.
- A cart that reaches the boss enrages him for 10 s. Q19a: what "faster and does more things" means. The lead's
  default: +30 % move and wind-up speed, and his light attacks come with no gap. Big beats stay apart (step 30).
- Check `GAME_BLUEPRINT` and `LOCKED_DECISIONS` for the cart's old rule, and amend them the same day.
- Update the bots' fights and the Siege fight hashes; name the changed goldens in PROGRESS.

### 43. The Siege ground slam respects cover in phase 2 (sim + tests): P20
- Reproduce it with a phase-2 ground slam and the hero behind a lock boulder (step 1b's three sight lines and
  bracing). Find why the slam got through: it may not use the cover check, phase 2 may use another slam, or the
  boulder broke.
- Test: in phase 2 the slam never hits a hero behind an unbroken boulder.

### 44. The Wardrobe previews each robe like a character select (presentation + application): P21
- In the Wardrobe (the Rune Ring), moving through the robes shows the hero wearing the focused one, large, before
  the player equips it. The preview works for every robe, owned or not, except the two epic ones.
- The Fallen's Regalia and the Divine Hollow Crown show as a black silhouette with their name hidden ("???") until
  they are unlocked. Then they preview like any other robe.
- Choosing an owned robe equips it, as today. A robe that isn't owned can be previewed but not equipped. The
  lock's state shows wordlessly: a dimmed equip slot or a lock glyph, no explaining text.
- The lead's default: the Wardrobe only. The Progression Station, where robes are bought, may share the same preview
  if the owner asks.
- e2e: open the Wardrobe through `main.tscn`, cycle the robes, see the preview change, find an epic one dark, and
  equip an owned one.
- Proof: one shot with a normal robe in preview and one with an epic robe locked.

### 45. Start-up and boss entry don't freeze the machine (measure, then fix): P22, P23
- This reverses "performance stays out of scope" for these two moments only. It comes at the end of the plan, as the
  owner asked.
- The owner, the same day: the freezes happen only in the Windows export, never when the game runs from Godot.
  Measure the exported game. The owner's build is `C:\Users\extri\Desktop\game_windows_x86_64` (`game.exe`,
  `game.pck`, the release native library). Rebuild from the branch with `scripts/export_windows.ps1` to compare. The
  export differs from the editor in its release native library, its exported (not imported) shaders and resources,
  its threading settings and its boot splash.
- The owner also saw the Godot logo at the first launch. It isn't mandatory: Godot's MIT licence asks only for the
  licence notice in the credits, so `application/boot_splash` can show the game's own image or nothing. It is still
  shown today because `project.godot` sets no boot splash. Whether to replace it is the owner's call (Q45a; the lead's
  default is a plain dark splash in the game's colours).
- Measure first, on the owner's PC, with the tools in `docs/process/PERF_TOOLS.md`: the time from launch to the first
  menu frame, peak CPU (every thread), RAM and VRAM through start-up, and the longest frame on entering each boss
  room. Timing runs start only on the owner's go, with the machine quiet.
- Likely causes to check: shader or pipeline compilation at start-up, every content `.tres` or model loaded at once,
  thread pools that take every core (a friend's whole machine froze and Discord dropped), and boss assets or shaders
  loaded on the door instead of ahead of it.
- Fix what the numbers show. For example, cap the worker threads below the core count, spread the start-up loading
  across frames behind the menu, and warm boss assets while the hero walks the floor. Each fix gets a before/after
  number.
- Report the table to the owner. No target is widened.

### 46. Options apply with an Apply button and never crash (bug + presentation): P24
- First find which options crash, by changing every option in the Options menu one at a time and in quick bursts.
  Fix each crash at its cause.
- Changes wait until Apply, which applies them all in one place. Leaving the menu with changes still waiting asks
  to keep or discard them; the prompt goes through `tr()` with en and es.
- Tests: an e2e through `main.tscn` that changes every option, applies them, reopens the menu and sees the values
  kept, with no error in the log; and the same options flipped quickly.

## 3. Questions for the owner

| # | Question | Lead's default |
|---|---|---|
| Q4a | Empty boss rooms: do the Siege Engine's lock boulders and the Gatekeeper's spikes stay? Both are part of the boss's mechanic. | Both stay |
| Q6 | How should the Tidecaller's safe spot (and similar mechanics) be signalled? | G2 mockup of 2–3 wordless options |
| Q7 | The Judge's Echo: a countdown plus a bullet-free landing (a), a telegraphed pull (b), or a rework (c)? | (a) |
| Q10 | Element-combination cards in the new look | G2 mockup |
| Q12a | The threat line: show the curses as text or as icons? | Small icons after the red "Threat" |
| Q16a | The heat glow: does "19%" mean the 90 % threshold? | 90 % |
| Q19a | The Siege rage: what does "faster and does more things" mean in numbers? | +30 % speed, light attacks with no gap, big beats still apart |
| Q45a | The Godot logo at start-up: keep it, show the game's own splash, or none? | A plain dark splash in the game's colours. **Settled 2026-11-24:** the owner asked whether the splash usually shows who made the game and thought of making a studio name and logo; the lead suggested the game's title now and a studio card later, which the owner took. The splash is a plain dark screen with the "Zero Depth" title; a studio card comes when the owner has one. |
| — | P11 tuning: the measured table goes to the owner before any change | — |

### The owner's answers (2026-11-24)
- **Q4a:** both stay. Every other obstacle leaves the boss rooms; the Siege Engine's lock boulders and the
  Gatekeeper's spikes stay.
- **Q7:** (a). A closing ring on the hero counts down to the Echo, a marker shows where the hero will land, and the
  landing spot is free of bullets for its first 0.5 s.
- **Q12a:** small icons. The red "Threat" and its tier, then one small icon per active curse.
- **Q16a:** 90 %. The blink on the hero model starts above 90 % heat.
- **Q19a:** the rage is haste, not movement. The owner: "haste speed i didnt mean movement speed just in case, yes 30%
  no gaps". For 10 s the boss's wind-ups and attacks run 30 % faster and his light attacks come with no gap. His
  movement speed does not change, and big beats stay apart.
- **D71 (the Siege cart's old pieces):** the owner chose "Rage replaces Doom Shell". A cart that reaches the Engine only
  enrages him; the Doom Shell no longer fires after it. Breaking the cart within 6 m of him still strips his armour for
  8 s. Built as step 42b.
- **Q6:** B, the light pillar. The pack's light pillar rises from the safe circle, seen from anywhere on screen and shown
  every time; the arrow stays. It also marks the other safe spots: the Foundry's slab (Overpressure). Built as step 33b.
- **Q10:** the owner looked at the mockups and said of C: "The combined medallion doesnt clearly show the elements there
  is a gap between them right?". It did: a black band hid both icons. The owner: "redo C without the gap". C is
  redone (two whole icons meeting on a thin seam, larger) and shown again before step 37 is built. The owner then
  picked C2: the two elements' whole new icons side by side in one ring split in their colours, no seam, on the card's
  corner (1.4 times the old gem) and on the combo badge. Built as step 37.
- **P11 (step 38's table, `evidence/ATTACK_FORMS_DPS.md`):** Void already measured tier S; Wave measured C (its wave  flies 5.4 m). The owner took V1 for Void: hits twice as big, half as often (damage 2000 to 4000, its tick 0.2 to  0.4 s). For Wave: "We could do longer reach but less damage boost so it is still behind void but we don't only boost  reach". Wave's reach doubles (life 0.9 to 1.8 s) with a damage rise smaller than W2's, tuned so Wave stays behind  Void in every column. Built as step 38b.

## 4. The owner's words

> Okay, here goes some feedback. From the game I just played a very long run, 1 hour run. The performance is above
> minimum. What I mean by this is that the frames never drop below where they should. There was just a moment or two
> where that happened. So pretty good with that. I have some concerns about that some visual effects, when a lot
> stack up, are a bit overwhelming. Mostly the fire and the frost elements make very strong effects. The fire covers
> the whole enemies and turns them red, and then you cannot see the model anymore. And same when you're shooting
> regular gun or wisps. The trail is too long, and same happens with the engine boss, that the fireballs that he
> should have a very long trail, and they occupy most of the field of view, so you're not allowed to see it. So
> that's it from bosses. I have more feedback. I have bosses should be always in empty rooms, because the obstacles
> make the some bosses mechanics pretty hard. Then we go with the tide color, the save spot mechanic, where all the
> room turns into water and you have to walk to a circle. That one, we need a little bit of time extra for the player
> to get there, and these kind of mechanics we need to signal or show them a little bit more. The arrow, it's very
> small and it's difficult to see, so we need to find a way that the player can notice that this is happening, then
> be able to locate the circle and know what's happening. From Clockwork, I have some feedback as well. The echo
> mechanic, where it teleports you, sometimes does, where there are already bullets from him and you get hit. So,
> but you cannot control it. So I think there should be a timer or something like that that maybe helps the player
> understand, or we should rework this mechanic into something more understandable and fair to the player, because
> right now he cannot do anything about it. He just gets hit when teleported. Then also some of the slow time
> thingies, when he casts and puts orbs that you can have to pick up, sometimes they appear too far and the arrows
> are under the UI or whatever, and you are not able to see them. So maybe we can take these arrows closer to the
> middle of the screen so the players can see them easily. And same for all bosses that have arrows, right? They pop
> closer to the middle of the screen and a little bit more visual, so you can, it's easier to know. I also, with the
> new thingy that's showing on the screen, the stats and the build stacks over some other UIs elements. So what we're
> gonna do is we're gonna have the stats at the bottom corner, since they're the biggest, and then the build over it,
> and then on top of that we're gonna have the ability cooldowns, so you can see them from bigger to smaller rows, and
> the cards showing the element combination still has the old icons. We need to find a way of showing this in the
> new visuals. And there are some problems with some of the attack forms after the rework. I feel, for example, Wisp
> was way stronger than Wave and Void, and Void is supposed to be one of the strongest, but the damage didn't quite
> affect the enemies, or it wasn't well represented. I don't know if it was because the damage of it is off, or
> because at that point in the run I didn't have as many power cards as I had in other moments, and the build
> overall, not just the Void, was weaker and dealing less damage, so we could run some tests to find out if it is
> actually weaker than other builds. But Void should be tier S. Wave, for example, was very strong, and it's not
> right now. Threat window that appears at the top left is too visual. Maybe we could just like remove the window and
> put the text threat in red, and maybe write curses or something like that, something that doesn't take much space.
> From the minimap, we removed it, but when you press select and the map menu opens the actual map, we still have the
> window at the background, and I also wanted that removed, so it looks more like the minimap when you open it big.
> And the sound from the door is too low. Can we bring it up so it's like, oh, you are entering the boss dungeon right
> now, and it's like, you know, giving a little bit of feeling. And we should update also the UI icons, the
> cooldowns, with the new ones, the new icons, so look, it matches the visuals. The heat mechanic that we added, so
> the player notices like that circle that appears around, it's not the thing that we actually want. Maybe we want
> the player to be lit a little bit when reaching 19%, you know, like a little blink over the character or something
> that lets you know easier over the model itself, not like a circle around it. And then the purple portals, when
> they take you, the purple tint over the whole map is just a bit too strong. We could tune it down a little bit so
> it's not like full purple, just like I like it 20%, 15% lower, and then we'll see how it fits. And then I have some
> more feedback about the engine boss that I didn't tell. When the card appears, it should move slower at the
> beginning so the player can notice what's happening and has a couple of seconds of, oh, something is happening, I
> have to go there, and a card is moving. And the explosion is so big that deals you damage when you're trying to
> break it, and it should be a reward. So we're going to change that mechanic. If the card gets to the boss, he
> enrages and for 10 seconds and goes faster and does more things. But if you break it, he takes a 30% HP hit, or 35,
> something that's OP. It happened twice, so 30% would be a good number. And that's it. In phase 2 happen again, he
> did the ground slam and I was covering behind a rock and I still got hit, so we should check that again. And that's
> basically it for now.

("card" in the Siege lines is the cart; "tide color" is the Tidecaller.)

Added later the same day (P21):

> Also for this feedback wave, let's add something to the rune ring, when chosing a robe, you should be able to
> previsualize them before equiping them like a character selection screen in videogames, unless the two expensive
> ones, the fallen's regalia and divine hollow crown that appear  blacked out as locked characters until unlocked

Added later the same day (P22–P24):

> And a bit of performance feedback for the end of the plan, the game freezes a bit when opening and takes a lot of
> resources, my friends computer froze, and we lost discord connection due to this resource spike, when entering some
> bosses also a small freeze happened, and the game crashes when tweaking some options, we could do a apply button and
> make sure they apply properly without a crash
