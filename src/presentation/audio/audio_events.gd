class_name AudioEvents
extends RefCounted
## Which sounds one tick asks for (PLAN v0.3.0 L27). It reads the sim only through WorldReader (EI-07): the event
## log for hits, kills, pickups and the run flow, and edges in read state for what has no event (a swing starting,
## a dash, a blink, a telegraph, a stagger, a reward opening, low HP). Nothing here changes an outcome.
## Requests carry [cue id, position or null, pitch factor, optional gain in dB, optional bus].

## Below this share of max HP (per mille) the heartbeat plays (L24's 30 %).
const LOW_HP_PERMILLE := 300
## Ticks between heartbeats while HP is low (starting value).
const HEARTBEAT_TICKS := 54
## Boss hits and deaths are pitched down a little.
const BOSS_PITCH := 0.8
## A Tidecaller wave's whoosh is the tide cue at this pitch.
const WAVE_PITCH := 1.35
## A crit's hit is pitched up, so it rings sharper.
const CRIT_PITCH := 1.13
const CRIT_DB := 3.5
## The impact's 308 ms attack at 1.035x reaches its peak 298 ms later, on the camera shake.
const DOOR_IMPACT_LEAD_TICKS := 18
## The impact is the last tower cue. Crossing the threshold seals it silently.
## Rune and timed doors keep their spatial cues.
const DOOR_OPEN := [&"boss_door_opening", null, 1.06, 12.0, &"BossDoor"]
const DOOR_IMPACT := [&"boss_door_impact", null, 1.035, 16.0, &"BossDoor"]
## A horde surge's cue is the ambush sound at this pitch (lower, so it reads as a different call).
const SURGE_PITCH := 0.75

const BOSS_FLAVOUR := {
	WorldReader.KIND_GATEKEEPER: &"boss_telegraph_gatekeeper",
	WorldReader.KIND_BROOD_MOTHER: &"boss_telegraph_brood_mother",
	WorldReader.KIND_SIEGE_ENGINE: &"boss_telegraph_siege_engine",
	WorldReader.KIND_WARLORD: &"boss_telegraph_warlord",
	WorldReader.KIND_HIVE_LENS: &"boss_telegraph_hive_lens",
	WorldReader.KIND_FOUNDRY: &"boss_telegraph_foundry",
	WorldReader.KIND_COLOSSUS: &"boss_telegraph_colossus",
	WorldReader.KIND_PRISM: &"boss_telegraph_prism",
	WorldReader.KIND_NEMESIS: &"boss_telegraph_nemesis",
	WorldReader.KIND_TIDECALLER: &"boss_telegraph_tidecaller",  # Its bell tolls
	WorldReader.KIND_TWIN_WARDEN: &"boss_telegraph_twin_wardens",  # Their chain rattles
	WorldReader.KIND_TWIN_WARDEN_VIOLET: &"boss_telegraph_twin_wardens",
	WorldReader.KIND_CLOCKWORK_JUDGE: &"boss_telegraph_clockwork_judge",  # Its clock ticks
	WorldReader.KIND_LANTERN_SHADE: &"boss_telegraph_lantern_shade",  # Its lantern flares
}
## Preserve the double-call interval across the roster. Pitch it lower
## for heavier bodies, higher for light, airborne and crystalline casts.
const BRASS_PITCH := {
	WorldReader.KIND_GATEKEEPER: 0.944,
	WorldReader.KIND_BROOD_MOTHER: 1.122,
	WorldReader.KIND_SIEGE_ENGINE: 0.891,
	WorldReader.KIND_WARLORD: 1.0,
	WorldReader.KIND_HIVE_LENS: 1.189,
	WorldReader.KIND_FOUNDRY: 0.841,
	WorldReader.KIND_COLOSSUS: 0.794,
	WorldReader.KIND_PRISM: 1.189,
	WorldReader.KIND_NEMESIS: 0.891,
	WorldReader.KIND_TIDECALLER: 0.944,
	WorldReader.KIND_TWIN_WARDEN: 0.944,
	WorldReader.KIND_TWIN_WARDEN_VIOLET: 1.059,
	WorldReader.KIND_CLOCKWORK_JUDGE: 1.059,
	WorldReader.KIND_LANTERN_SHADE: 0.891,
	WorldReader.KIND_GRAFTHEART: 1.059,
	WorldReader.KIND_TOLLMASTER: 0.841,
	WorldReader.KIND_SILK_LEVIATHAN: 1.122,
}
const CombatCues := preload("res://src/presentation/audio/combat_cues.gd")
const DEATHS := CombatCues.DEATHS

## The element abilities' hits (and their combos') by effect: their own sound.
const ELEMENT_CUES := {
	&"arc_field": &"arc_field",
	&"frost_nova": &"frost_nova",
	&"flame_trail": &"flame_trail",
}

const BossImpacts := preload("boss_impacts.gd")
const SHARD_NOTES := [1.0, 1.12246, 1.25992, 1.33484, 1.49831, 1.25992]
var impacts := BossImpacts.new()
var _last_seq := 0
var _kinds := {}
## Stored actor kind -> _kind_info_of's answer (the kinds' bodies and bosses never change).
var _kind_info := {}
var _states := {}
var _phases := {}
var _last_brass := -120
## Per Clockwork Judge, the echo tick whose ghost strikes last sounded (each strikes once).
var _echo_t := {}
## The Lantern Shade's room as last heard: dark, and each lantern lit.
var _shade_dark := false
var _shade_lit: Array[bool] = []
var _projectiles := {}
## Owners whose attack already supplied a release on this simulation tick.
var _voiced_shooters := {}
var _hazards := CombatCues.new()
## The set before last, cleared and refilled as the next tick's (a busy fight's shots make no new set each tick).
var _projectiles_spare := {}
## The rune bursts heard so far (their uids).
var _rune_seen := {}
## Where each enemy's area spell (a rune, a bomb) is aimed, from its telegraph at the windup.
var _targets := {}
## Per Rock Lurker id, whether it rumbled at the last scan.
var _rumbles := {}
## Each mine's last fuse (-1 idle), so arming and blowing play once.
var _mines := {}
var _dashing := false
var _swing_t := 0
var _echo_tick := -1
var _last_shard := -100
var _shard_note := 0
var _blink_tick := -1
var _choosing := false
var _denied_tick := -1
## The gamble shrine's last win tick heard.
var _gamble_win_tick := -1
var _shop_open := false
var _shop_denied := -1
var _heartbeat_left := 0
## Overclock heat edges: the last threshold-cross, overheat and vent ticks seen.
var _heat_ticks := [-1, -1, -1, 0]
## The event panel open, and the last curse and payout ticks seen.
var _event_open := false
var _curse_tick := -1
var _done_tick := -1
## The Overrun room's last state (inside, cleared).
var _overrun := [false, false]
## The sealed arena's last state (sealed room, arenas cleared).
var _arena := [-1, 0]
## The boss door's last opening progress (-1 when it isn't opening), for the impact cue's edge.
var _door_progress := -1.0
## The arrival's last progress (-1 when none plays), for the altar cue's edge.
var _arrive_progress := -1.0
## The final approach's last lit pylons (bits) and buildup progress.
var _pylons := 0
var _buildup := -1.0
## The timed door's last state, beeps heard and switches on (bits), for their cues' edges.
var _timed := -1
var _timed_beeps := 0
var _timed_switches := 0
## The rune pillars' last press ticks and whether the puzzle was solved, for their cues' edges.
var _rune_presses := PackedInt32Array()
var _rune_solved := false
## The cracked wall's last hit and break, and each prop's broken / fuse marks, for their cues' edges.
var _crack_hit := -1
var _crack_broken := false
var _props := PackedInt32Array()
## Whether the purple runes were awake, for their cue's edge.
var _purple_lit := false
## The Lockdown sealed and the count opened, and the last strike's landing tick, for their cues' edges.
var _lock := [-1, 0, -1]
var _devices := preload("res://src/presentation/audio/room_device_cues.gd").new()
var _regional := preload("regional_boss_cues.gd").new()
## Charge just before release, and the Laser's cooldown edge during hit-stop.
var _lance_charge := 0.0
var _laser_shot := false
## v0.9.0 SH, HF: the shrine's use tick and the fountain's heal tick, for their cues' edges.
var _shrine := [-1, -1]
## The last elite arrival's tick, for its cue's edge.
var _elite_arrive := -1
## The Tidecaller waves heard so far (formed tick x 4 + wall), each whooshing once as it leaves its wall.
var _waves_heard := {}


## Starts from the reader's current state, so attaching mid-run plays nothing for what already happened.
func prime(reader: WorldReader) -> void:
	_last_seq = reader.last_event_seq()
	_dashing = reader.is_dashing()
	_swing_t = reader.swing_tick()
	_echo_tick = reader.echo_tick()
	_blink_tick = reader.blink_tick()
	impacts = BossImpacts.new()
	_hazards = CombatCues.new()
	_last_shard = -100
	_shard_note = 0
	_choosing = reader.choosing()
	_denied_tick = reader.reward_denied_tick()
	_gamble_win_tick = reader.gamble_tick()
	_shop_open = reader.shop_open()
	_shop_denied = reader.shop_denied_tick()
	_heartbeat_left = 0
	_heat_ticks = _heat_edges(reader.heat_state())
	var o := reader.overrun()
	_overrun = [o["inside"], o["cleared"]]
	var a := reader.arenas()
	_arena = [int(a["sealed"]), (a["cleared"] as PackedInt32Array).size()]
	_door_progress = reader.boss_door_progress()
	_arrive_progress = reader.arrival_progress()
	_pylons = pylon_mask(reader)
	_buildup = reader.approach_buildup_progress()
	_timed = reader.timed_door_state()
	_timed_beeps = TimedDoorView.beeps_now(reader)
	_timed_switches = switch_mask(reader)
	_rune_presses = rune_presses(reader)
	_rune_solved = reader.rune_solved()
	_crack_hit = reader.crack_hit_tick()
	_crack_broken = reader.crack_broken()
	_props = prop_marks(reader)
	_purple_lit = reader.purple_lit()
	_lock = lockdown_marks(reader)
	_devices.prime(reader)
	_regional.prime(reader)
	_lance_charge = reader.lance_charge()
	_laser_shot = reader.shot_fired() and reader.beam_firing()
	_shrine = shrine_marks(reader)
	_elite_arrive = elite_arrive_tick(reader)
	_waves_heard.clear()
	_waves(reader, [])
	_kinds.clear()
	_states.clear()
	_phases.clear()
	_last_brass = -120
	_projectiles.clear()
	_targets.clear()
	_mines.clear()
	_scan_mines(reader, [])
	_scan_actors(reader, [])
	_scan_projectiles(reader, [])


## The sounds this tick asks for.
func collect(reader: WorldReader) -> Array:
	var out: Array = []
	_scan_actors(reader, out)
	_scan_mines(reader, out)
	_events(reader, out)
	_player(reader, out)
	_scan_projectiles(reader, out)
	_rewards(reader, out)
	_low_hp(reader, out)
	_heat(reader, out)
	_event_rooms(reader, out)  # v0.5.0 EV
	_overrun_edges(reader, out)
	_door_impact(reader, out)
	_arrival(reader, out)
	_final_approach(reader, out)
	_timed_door(reader, out)
	_rune_puzzle(reader, out)
	_waves(reader, out)  # v0.9.5 BH4
	_purple_runes(reader, out)  # v0.9.0 DP
	_breakables(reader, out)
	_lockdown(reader, out)  # v0.9.0 LK
	_devices.collect(reader, out)
	_shrines(reader, out)  # v0.9.0 SH, HF
	_elite_arrival(reader, out)  # v0.9.0 EL
	return out


## v0.9.0 SH, HF: Blood taking its price (`shrine_blood`) or Chaos waking its challenge (`shrine_chaos`), at the
## shrine; the fountain's heal (`fountain_heal`, at it).
func _shrines(reader: WorldReader, out: Array) -> void:
	var now := shrine_marks(reader)
	if now[0] >= 0 and now[0] != _shrine[0]:
		var d := reader.shrine()
		var cue := (
			&"shrine_blood" if int(d["kind"]) == WorldReader.SHRINE_BLOOD else &"shrine_chaos"
		)
		out.append([cue, d["pos"], 1.0])
	if now[1] >= 0 and now[1] != _shrine[1]:
		out.append([&"fountain_heal", reader.shrine()["fountain_pos"], 1.0])
	_shrine = now


## [the shrine's use tick, the fountain's heal tick] (-1: none yet, or no shrine state on the floor).
static func shrine_marks(reader: WorldReader) -> Array:
	if not reader.has_shrines():
		return [-1, -1]
	var d := reader.shrine()
	return [int(d["used_tick"]), int(d["fountain_tick"])]


## The bars dropping (`lockdown_close`), grinding up on the open
## (`lockdown_open`), and a hazard strike landing (`container_break`, at it).
func _lockdown(reader: WorldReader, out: Array) -> void:
	var now := lockdown_marks(reader)
	if now[0] >= 0 and now[0] != _lock[0]:
		out.append([&"lockdown_close", null, 1.0])
	if now[1] > _lock[1]:
		out.append([&"lockdown_open", null, 1.0])
	if now[2] >= 0 and now[2] != _lock[2]:
		out.append([&"container_break", reader.lockdown()["landed_pos"], 1.0])
	_lock = now


## [the Lockdown sealed now (-1 none), how many opened, the last strike's landing tick].
static func lockdown_marks(reader: WorldReader) -> Array:
	if not reader.has_lockdowns():
		return [-1, 0, -1]
	var d := reader.lockdown()
	return [int(d["sealed"]), (d["cleared"] as PackedInt32Array).size(), int(d["landed_tick"])]


## A Skill hit on the cracked wall (`rock_hit`, at it) and its break
## (`wall_break`); a container breaking (`container_break`); a barrel's fuse lit (`barrel_fuse`) and its blast
## (`barrel_blast`).
func _breakables(reader: WorldReader, out: Array) -> void:
	if reader.has_cracked_wall():
		var at := reader.crack_door_center()
		if reader.crack_broken() and not _crack_broken:
			out.append([&"wall_break", at, 1.0])
		elif reader.crack_hit_tick() != _crack_hit:
			out.append([&"rock_hit", at, 1.0])
		_crack_hit = reader.crack_hit_tick()
		_crack_broken = reader.crack_broken()
	var marks := prop_marks(reader)
	for i in marks.size():
		var was := _props[i] if i < _props.size() else 0
		if marks[i] == was:
			continue
		var at := reader.breakable_pos(i)
		var barrel := reader.breakable_kind(i) == WorldReader.BREAKABLE_EXPLOSIVE
		if marks[i] == 2:
			out.append([&"barrel_blast" if barrel else &"container_break", at, 1.0])
		elif marks[i] == 1:
			out.append([&"barrel_fuse", at, 1.0])
	_props = marks


## Each prop's mark: 0 whole, 1 its fuse burning, 2 broken (or blown).
static func prop_marks(reader: WorldReader) -> PackedInt32Array:
	var out := PackedInt32Array()
	for i in reader.breakable_count():
		out.append(2 if reader.breakable_broken(i) else (1 if reader.breakable_fusing(i) else 0))
	return out


## A pillar turning a quarter (`pillar_turn`, at it), and the
## slab sinking once all three match (the boss door's `boss_door_opening`, at the doorway).
func _rune_puzzle(reader: WorldReader, out: Array) -> void:
	if not reader.has_rune_puzzle():
		return
	var presses := rune_presses(reader)
	for k in presses.size():
		if k < _rune_presses.size() and presses[k] != _rune_presses[k]:
			out.append([&"pillar_turn", reader.interactable_pos(reader.rune_pillar_entry(k)), 1.0])
	_rune_presses = presses
	if reader.rune_solved() and not _rune_solved:
		out.append([&"boss_door_opening", reader.rune_door_center(), 1.0])
	_rune_solved = reader.rune_solved()


## The purple runes awakening (`purple_runes`, at the dais), once.
func _purple_runes(reader: WorldReader, out: Array) -> void:
	if reader.purple_lit() and not _purple_lit:
		out.append([&"purple_runes", reader.purple_dais_pos(), 1.0])
	_purple_lit = reader.purple_lit()


## Each rune pillar's last press tick (pillar k at k).
static func rune_presses(reader: WorldReader) -> PackedInt32Array:
	var out := PackedInt32Array()
	for k in reader.rune_pillar_count():
		out.append(reader.interactable_press_tick(reader.rune_pillar_entry(k)))
	return out


## A
## switch locking in (the pylons' lock-in), the door opening (`boss_door_opening`), each beep of the timer, faster as
## it runs out (TimedDoorView.beep_ticks; `timer_beep`, captioned), and the slab's heavy shut (`boss_door_impact`).
func _timed_door(reader: WorldReader, out: Array) -> void:
	if not reader.has_timed_door():
		return
	var mask := switch_mask(reader)
	for k in reader.timed_switch_count():
		if (mask & (1 << k)) != 0 and (_timed_switches & (1 << k)) == 0:
			out.append([&"pylon_lock", reader.interactable_pos(reader.timed_switch_entry(k)), 1.0])
	_timed_switches = mask
	var st := reader.timed_door_state()
	var at := reader.timed_door_center()
	if st == WorldReader.TIMED_OPEN and _timed == WorldReader.TIMED_SHUT:
		out.append([&"boss_door_opening", at, 1.0])
	elif st == WorldReader.TIMED_SHUT and _timed >= 0 and _timed != WorldReader.TIMED_SHUT:
		out.append([&"boss_door_impact", at, 1.0])
	var beeps := TimedDoorView.beeps_now(reader)
	if st == WorldReader.TIMED_OPEN and beeps > _timed_beeps:
		out.append([&"timer_beep", at, 1.0])
	_timed_beeps = beeps
	_timed = st


## The timed door's switches that are on, as bits (switch k: 1 << k).
static func switch_mask(reader: WorldReader) -> int:
	var m := 0
	for k in reader.timed_switch_count():
		if reader.interactable_state(reader.timed_switch_entry(k)) == 1:
			m |= 1 << k
	return m


## Each pylon clicks once. The altar peaks as the walls rise, with no second hit over its tail.
func _final_approach(reader: WorldReader, out: Array) -> void:
	if not reader.final_approach():
		return
	var lit := pylon_mask(reader)
	for k in reader.approach_pylon_count():
		if (lit & (1 << k)) != 0 and (_pylons & (1 << k)) == 0:
			out.append([&"pylon_lock", reader.approach_pylon_pos(k), 1.0])
	_pylons = lit
	var b := reader.approach_buildup_progress()
	var at := final_cue_at(reader)
	if at >= 0.0 and b >= at and _buildup < at:
		out.append([AltarStage.final().cue, null, 1.0])
	_buildup = b


## The final approach's lit pylons as bits (pylon k: 1 << k).
static func pylon_mask(reader: WorldReader) -> int:
	var m := 0
	for k in reader.approach_pylon_count():
		if reader.approach_pylon_lit(k):
			m |= 1 << k
	return m


## The share of the final approach's buildup at which the altar's cue starts, so its peak lands on the buildup's end
## (-1: the buildup is shorter than the cue's lead).
static func final_cue_at(reader: WorldReader) -> float:
	var seconds := float(reader.approach_buildup_ticks()) / SimTick.TICKS_PER_SECOND
	var lead := AltarStage.final().cue_peak_s / maxf(seconds, 0.001)
	return 1.0 - lead if lead <= 1.0 else -1.0


## Floor 1's altar hum and pop
## start so the file's peak (AltarStage.Look.cue_peak_s in) lands on the altar's pop (C18: "synchronized with the main
## audio cue"). An arrival shorter than the hum (reduced motion's fade-in) plays none.
## The cue's start is worked out only while an arrival plays (progress 0 or more): it is never negative when it
## plays, so a progress below 0 never reaches it.
func _arrival(reader: WorldReader, out: Array) -> void:
	var p := reader.arrival_progress()
	if p >= 0.0 and reader.arrival_altar():
		var at := arrival_cue_at(reader)
		if at >= 0.0 and p >= at and _arrive_progress < at:
			out.append([AltarStage.arrival().cue, null, 1.0])
	_arrive_progress = p


## The share of the arrival at which the altar's cue starts (-1: the arrival is too short for it).
static func arrival_cue_at(reader: WorldReader) -> float:
	var l := AltarStage.arrival()
	var seconds := float(reader.arrival_ticks()) / SimTick.TICKS_PER_SECOND
	var lead := l.cue_peak_s / maxf(seconds, 0.001)
	return l.pop_at - lead if lead <= l.pop_at else -1.0


## Trigger once, even if a rendered frame skips over the impact threshold.
func _door_impact(reader: WorldReader, out: Array) -> void:
	var progress := reader.boss_door_progress()
	var at := door_impact_at(reader)
	if progress >= at and _door_progress >= 0.0 and _door_progress < at:
		out.append(DOOR_IMPACT)
	_door_progress = progress


## The share of the door's opening at which its impact cue starts.
static func door_impact_at(reader: WorldReader) -> float:
	var ticks := reader.boss_door_open_ticks()
	return float(ticks - DOOR_IMPACT_LEAD_TICKS) / float(ticks)


## Walking into the Overrun room sounds its alarm; clearing it, its fanfare.
func _overrun_edges(reader: WorldReader, out: Array) -> void:
	var o := reader.overrun()
	if o["inside"] and not _overrun[0]:
		out.append([&"overrun_enter", null, 1.0])
	if o["cleared"] and not _overrun[1]:
		out.append([&"overrun_clear", null, 1.0])
	_overrun = [o["inside"], o["cleared"]]
	# Only ordinary arenas play the lock sound. Overrun has its own alarm above.
	var a := reader.arenas()
	var sealed := int(a["sealed"])
	var cleared := (a["cleared"] as PackedInt32Array).size()
	if sealed >= 0 and sealed != _arena[0] and not a["overrun_sealed"]:
		out.append([&"boss_door_seal", null, 1.0])
	if cleared > _arena[1] and int(a["last_cleared"]) != int(a["overrun"]):
		out.append([&"overrun_clear", null, 1.0])
	_arena = [sealed, cleared]


func _events(reader: WorldReader, out: Array) -> void:
	var player_id := reader.actor_id(0)
	var form := &"unknown"
	for e in reader.events_since(_last_seq):
		_last_seq = e.seq
		match e.kind:
			SimEvent.Kind.DAMAGE:
				if e.tags & SimEvent.TAG_DOT:
					continue  # ticks are silent (SFX_NEEDS)
				if ELEMENT_CUES.has(e.effect_id):  # The element's own sound
					out.append([ELEMENT_CUES[e.effect_id], e.pos, 1.0])
					continue
				if e.target_id == player_id:
					out.append([&"hit_taken", null, 1.0])
				else:
					var p := BOSS_PITCH if _is_boss(e.target_id) else 1.0
					var proj := (e.tags & SimEvent.TAG_PROJECTILE) != 0
					var crit := (e.tags & SimEvent.TAG_CRIT) != 0
					if crit:
						p *= CRIT_PITCH
					var direct := proj and e.owner_id == player_id and e.effect_id == &""
					if direct and form == &"unknown":
						form = reader.attack_form_id()
					var shape := form if direct else &""
					var cut := (e.tags & SimEvent.TAG_MELEE) != 0 and e.owner_id == player_id
					if (
						e.effect_id == &"finisher_wave"
						or (cut and e.effect_id == &"" and reader.swing_tick() > 0)
					):
						shape = &"blade"
					var hit := CombatCues.impact(_kinds.get(e.target_id, -1), proj, shape)
					out.append([hit, e.pos, p, CRIT_DB if crit else 0.0])
			SimEvent.Kind.HIT:
				if e.tags & (SimEvent.TAG_GUARDED | SimEvent.TAG_BLOCKED):
					out.append([&"guard_block", e.pos, 1.0])
			SimEvent.Kind.KILL:
				if e.target_id == player_id:
					out.append([&"player_death", null, 1.0])
				elif DEATHS.has(_kinds.get(e.target_id, -1)):
					var dk: int = _kinds[e.target_id]
					out.append([DEATHS[dk], e.pos, 1.0])
			SimEvent.Kind.PICKUP:
				out.append([&"item_pickup", null, 1.0])
			SimEvent.Kind.COMBO_UNLOCKED, SimEvent.Kind.PAIR_ON:  # A pair shares the combo's chime
				out.append([&"combo_unlock", null, 1.0])
			SimEvent.Kind.BOSS_DEFEATED:
				out.append([&"boss_death", e.pos, 1.0])
			SimEvent.Kind.SHARDS:
				var gap := reader.tick() - _last_shard
				if gap >= 3:
					_shard_note = 0 if gap > 24 else (_shard_note + 1) % SHARD_NOTES.size()
					_last_shard = reader.tick()
					out.append([&"shard_collect", e.pos, SHARD_NOTES[_shard_note]])
			SimEvent.Kind.SURGE:  # The ambush horn, lower (no new file yet)
				out.append([&"ambush_start", null, SURGE_PITCH])
			SimEvent.Kind.BOSS_DOOR_OPENING:
				out.append(DOOR_OPEN)
			SimEvent.Kind.PORTAL_OPENED:
				out.append([&"portal_open", null, 1.0])
				if e.amount == 1:  # The Deep gate opened beside it
					out.append([&"deep_portal_open", e.pos, 1.0])
			SimEvent.Kind.FLOOR_EXIT:  # The hero goes into the portal (the blink's whoosh, lower)
				out.append([&"blink_out", null, 0.7])
			SimEvent.Kind.SKILL_USED:  # The build skill, by its kind
				out.append([skill_cue(e.amount), e.pos, 1.0])
			SimEvent.Kind.DASH_REFUND:  # A perfect Vent plays the original chime a third lower.
				out.append([&"dash_refund", null, 0.8])
			SimEvent.Kind.VENT_COLD:  # A refused Vent press is silent (it was a click under Hot)
				pass
			SimEvent.Kind.SHOP_BUY:  # A purchase, the heal or a reroll
				out.append([&"shop_buy", null, 1.0])
			SimEvent.Kind.GAMBLE_FAIL:  # The shrine's fizzle (Vent's cold click, lower)
				out.append([&"gamble_fail", e.pos, 1.0])  # Its own crack
			SimEvent.Kind.HEAL:  # A Mender's beam lands a heal on an ally
				if e.target_id != player_id:
					out.append([&"mender_heal", e.pos, 1.0])
				elif e.effect_id == &"boss_room_heal":  # The sealed boss room's heal, the fountain's cue
					out.append([&"fountain_heal", e.pos, 1.0])
			SimEvent.Kind.STATUS_APPLY:  # The Nemesis dashes with the hero's dash cue, lower
				if e.effect_id == WorldReader.EFFECT_NEMESIS_DASH:
					out.append([&"dash", e.pos, 0.8])
				elif e.effect_id == SimEvent.EFFECT_STORM_STRIKE:  # Overcharge's strike (the arc cue)
					out.append([&"arc_field", e.pos, 1.0])
				elif e.effect_id == SimEvent.EFFECT_FROST_SHATTER:  # Shatter (the frost nova's)
					out.append([&"frost_nova", e.pos, 1.0])
				elif e.effect_id == WorldReader.EFFECT_TWIN_ANGER:  # A Warden turns angry
					out.append([&"boss_twin_chain", e.pos, 0.75])
				elif not JudgeTimeCues.add(e, out) and not TideDanceCues.add(e, out):
					if not WardenCues.add(e, out) and not SiegeCues.add(e, out):
						if not ForgeCues.add(e, out) and not WarlordCues.add(e, out):
							if not LensCues.add(e, out):
								FallenCues.add(e, out)
			SimEvent.Kind.BOSS_PICKUP_TAKEN:  # An hour orb taken
				out.append([JudgeTimeCues.ORB_TAKEN, e.pos, JudgeTimeCues.ORB_PITCH])
			SimEvent.Kind.BLAST:  # A bomb bursts
				out.append([&"bomb_blast", e.pos, 1.0])
			SimEvent.Kind.LANCE:  # A Lance released, its whoosh
				var pitch := lerpf(1.19, 0.91, _lance_charge)
				out.append([&"lance_release", e.pos, pitch, lerpf(-5.0, 1.5, _lance_charge)])
			SimEvent.Kind.COLLECTIBLE:  # A collectible taken (the combo unlock's chime, a placeholder)
				out.append([&"combo_unlock", null, 1.0])
			SimEvent.Kind.STRESS_BREAK:  # A Stress Mark side broken, a metallic ting
				out.append([&"stress_break", e.pos, 1.0])


## Mines: a beep as one arms, the blast when an armed one goes off the floor.
func _scan_mines(reader: WorldReader, out: Array) -> void:
	var seen := {}
	for k in reader.mine_count():
		var id := reader.mine_id(k)
		var fuse := reader.mine_fuse(k)
		seen[id] = true
		if fuse >= 0 and int(_mines.get(id, [-1])[0]) < 0:
			out.append([&"mine_arm", reader.mine_pos(k), 1.0])
		_mines[id] = [fuse, reader.mine_pos(k)]
	for id in _mines.keys():
		if not seen.has(id):
			if int(_mines[id][0]) >= 0:
				out.append([&"mine_blast", _mines[id][1], 1.0])
			_mines.erase(id)


func _is_boss(actor_id: int) -> bool:
	return WorldReader.is_boss_kind(_kinds.get(actor_id, -1))


## A stored actor kind's body kind (a variant's base) times 2, plus 1 when that body is a boss's (kept in _kind_info).
func _kind_info_of(raw: int) -> int:
	var body := WorldReader.body_kind(raw)
	var info := body * 2 + (1 if WorldReader.is_boss_kind(body) else 0)
	_kind_info[raw] = info
	return info


## Enemy windups, boss telegraphs, boss attacks landing, staggers and phase changes: edges in each actor's state.
## The ids and kinds are read as whole columns, and each stored kind's body and boss test once (_kind_info): a
## fight's every actor each tick then costs a few lookups, not a call per field.
func _scan_actors(reader: WorldReader, out: Array) -> void:
	impacts.prism_live = false
	_voiced_shooters.clear()
	var ids := reader.actor_ids_column()
	var raw_kinds := reader.actor_kinds_column()
	_hazards.scan_floor(reader, raw_kinds, out)
	for i in range(1, ids.size()):
		var id := ids[i]
		var info: int = _kind_info.get(raw_kinds[i], -1)
		if info < 0:
			info = _kind_info_of(raw_kinds[i])
		var kind := info >> 1  # Animation state follows the base. Material follows the variant.
		_kinds[id] = raw_kinds[i]
		if WorldReader.is_critter_kind(kind):
			continue  # A critter has no windup and no attack: no state cue (a surge skips the rest)
		if reader.actor_dead(i):
			continue
		var st := reader.actor_state(i)
		if kind == WorldReader.KIND_GRAVITY_NODE:
			_hazards.pull(reader, i, id, out)
		elif kind == WorldReader.KIND_BOMB_DRONE and st == WorldReader.STATE_ACTIVE:
			_hazards.lob(reader, i, id, _voiced_shooters, out)
		# A second windup follows the first directly. Keep that beat distinct
		# in the edge detector without a per-actor timer or another dictionary.
		var edge := st
		if (
			st == WorldReader.STATE_WINDUP
			and CombatCues.FIRST_BEAT.has(raw_kinds[i])
			and reader.actor_spell(i) == 1
		):
			edge = -st
		var was: int = _states.get(id, edge)
		_states[id] = edge
		var boss := (info & 1) == 1
		var phase := 0
		var was_phase := 0
		if boss:  # Only a boss has a phase: the others' would be 0 now and before
			phase = reader.boss_phase(i)
			was_phase = _phases.get(id, phase)
			_phases[id] = phase
		if kind == WorldReader.KIND_CLOCKWORK_JUDGE:  # Each ghost strike of its echo chimes
			_echo_strikes(reader, i, id, out)
		if kind == WorldReader.KIND_LANTERN_SHADE:  # The dark falling, a lantern out or relit
			_shade_light(reader, out)
		if kind == WorldReader.KIND_ROCK_LURKER:  # A waiting Lurker rumbles as you come near
			_lurker_rumble(reader, i, id, out)
		if boss and kind in _regional.IDS:
			_regional.scan(reader, i, id, _voiced_shooters, out)
		elif boss and st == WorldReader.STATE_ACTIVE:
			var before := out.size()
			impacts.add(reader, i, id, kind, st != was, out)
			# Only suppress a shot from this attacker, on this release tick.
			if out.size() > before:
				_voiced_shooters[id] = true
		if edge == was:
			if boss and phase > was_phase:
				out.append([&"boss_phase", null, 1.0])
			continue
		var at := reader.actor_pos(i)
		if not boss:
			if edge < 0:
				var beat: Array = CombatCues.FIRST_BEAT[raw_kinds[i]]
				out.append([beat[0], at, beat[1]])
			else:
				_enemy_cue(reader, i, kind, st, at, out)
			continue
		if st == WorldReader.STATE_WINDUP:
			# One shared call even if two bodies start on the same tick.
			# In quick chains, leave the foreground to the boss-specific cue.
			var since := reader.tick() - _last_brass
			if since > 0:
				var gain := lerpf(-6.0, 0.0, smoothstep(39.0, 117.0, since))
				out.append([&"boss_telegraph", null, BRASS_PITCH.get(kind, 1.0), gain])
				_last_brass = reader.tick()
			if BOSS_FLAVOUR.has(kind):
				out.append([BOSS_FLAVOUR[kind], at, 1.0])
		if phase > was_phase:
			out.append([&"boss_phase", null, 1.0])


## The Clockwork Judge's echo: a ghost strike landing this tick chimes where it lands.
func _echo_strikes(reader: WorldReader, i: int, id: int, out: Array) -> void:
	var e := reader.boss_echo(i)
	if int(e.get("phase", WorldReader.ECHO_NONE)) != WorldReader.ECHO_REPLAY:
		return
	var now := int(e["t"])
	if int(_echo_t.get(id, -1)) == now:
		return
	_echo_t[id] = now
	for p: Dictionary in e["path"]:
		if int(p["at"]) == now:
			out.append([&"boss_judge_echo", p["pos"], 0.8])


## The Lantern Shade's light: the room snuffed as the dark falls, a lantern going out (a Snuff, or burnt
## down) where it stands, a lantern relit where it stands.
func _shade_light(reader: WorldReader, out: Array) -> void:
	var l := reader.boss_light()
	if l.is_empty():
		return
	var dark := bool(l["dark"])
	var lamps: Array = l["lamps"]
	if dark and not _shade_dark:
		out.append([&"boss_shade_snuff", null, 1.0])
	elif dark:
		for k in mini(lamps.size(), _shade_lit.size()):
			var lit := bool(lamps[k]["lit"])
			if lit != _shade_lit[k]:
				out.append(
					[&"boss_shade_relight" if lit else &"boss_shade_snuff", lamps[k]["pos"], 0.8]
				)
	_shade_dark = dark
	_shade_lit.clear()
	for s: Dictionary in lamps:
		_shade_lit.append(bool(s["lit"]))


## An elite arriving (`elite_arrive`, at it: a short heavy burst, no fanfare).
func _elite_arrival(reader: WorldReader, out: Array) -> void:
	var now := elite_arrive_tick(reader)
	if now >= 0 and now != _elite_arrive:
		out.append([&"elite_arrive", reader.elites()["arrive_pos"], 1.0])
	_elite_arrive = now


## The last elite arrival's tick (-1: none, or no elite on the floor).
static func elite_arrive_tick(reader: WorldReader) -> int:
	var d := reader.elites()
	return int(d["arrive_tick"]) if bool(d.get("active", false)) else -1


## An elite's own sounds: each ability's tell and strike (the Breaker's raise is elite_raise, its slam
## `elite_slam`; the Rift Hunter's mark `elite_rift`, its slash `elite_slash`; the Conduit's charge `elite_charge`, its
## beam `elite_beam`), the punch (`shield_bash`) and the orb fan (`arc_bolt`).
static func elite_cue(kind: int, st: int, ability: bool) -> StringName:
	if st == WorldReader.STATE_WINDUP:
		if ability and kind == WorldReader.KIND_BREAKER:
			return &"elite_raise"
		if ability and kind == WorldReader.KIND_RIFT_HUNTER:
			return &"elite_rift"
		if ability and kind == WorldReader.KIND_CONDUIT:
			return &"elite_charge"
		return &"enemy_windup"
	if st != WorldReader.STATE_ACTIVE:
		return &""
	if not ability:
		return &"arc_bolt" if kind == WorldReader.KIND_CONDUIT else &"shield_bash"
	match kind:
		WorldReader.KIND_BREAKER:
			return &"elite_slam"
		WorldReader.KIND_RIFT_HUNTER:
			return &"elite_slash"
	return &"elite_beam"


## A normal enemy's windup; the new kinds' own sounds: the Bomb Drone's lob and blast (at the circle),
## the Arc Caster's bolt and rune.
func _enemy_cue(reader: WorldReader, i: int, kind: int, st: int, at: Vector2, out: Array) -> void:
	if WorldReader.is_elite_kind(kind):  # v0.9.0 EL
		var cue := elite_cue(kind, st, reader.elite_attack(i) == WorldReader.ELITE_ABILITY)
		if cue != &"":
			out.append([cue, at, 1.0])
			if cue == &"arc_bolt":
				_voiced_shooters[reader.actor_id(i)] = true
		return
	# Keyed by kind, not by which avatar draws it: the Hound, Lurker, Thrower and Weaver moved to their own
	# avatars and must keep their cues.
	_ruins_rocks_cue(reader, i, kind, st, at, out)
	if st == WorldReader.STATE_WINDUP:
		out.append([CombatCues.windup(_kinds[reader.actor_id(i)]), at, 1.0])
		var tg := reader.telegraph_cue(i)
		if tg.has("center"):
			_targets[reader.actor_id(i)] = tg["center"]
	elif st == WorldReader.STATE_ACTIVE:
		var target: Vector2 = _targets.get(reader.actor_id(i), at)
		_targets.erase(reader.actor_id(i))
		var release: Array = CombatCues.STRIKES.get(_kinds[reader.actor_id(i)], [])
		if not release.is_empty():
			_voiced_shooters[reader.actor_id(i)] = true
			var source := target if kind == WorldReader.KIND_ROOTBINDER else at
			out.append([release[0], source, release[1]])
		elif kind == WorldReader.KIND_BOMB_DRONE:
			# The lob's landing is separate. A cancelled throw gets no blast.
			out.append([&"enemy_rush", at, 0.81])
		elif kind == WorldReader.KIND_ARC_CASTER:
			var rune := reader.actor_spell(i) == WorldReader.SPELL_RUNE
			if not rune:
				_voiced_shooters[reader.actor_id(i)] = true
			out.append([&"rune_erupt" if rune else &"arc_bolt", target if rune else at, 1.0])
		elif kind == WorldReader.KIND_SNIPER:  # v0.4.0 EN
			_voiced_shooters[reader.actor_id(i)] = true
			out.append([&"sniper_shot", at, 1.0])
		elif kind == WorldReader.KIND_SHIELD_BEARER:
			out.append([&"shield_bash", at, 1.0])


static func attack_cue(move: int) -> StringName:
	return BossImpacts.attack_cue(move)


## The blade (one cue per kind of swing), the dash and the blink.
func _player(reader: WorldReader, out: Array) -> void:
	var here := reader.player_pos()
	var t := reader.swing_tick()
	if t == 1 and _swing_t != 1:  # a swing's first tick (a hit-stop may hold it there; it plays once)
		out.append([swing_cue(reader.swing_motion(), reader.combo_step()), here, 1.0])
	_swing_t = t
	var et := reader.echo_tick()
	if et != _echo_tick and et >= 0:  # Twin Arc's echo swing: the third slash sound
		out.append([&"blade_slash_3", here, 1.0])
	_echo_tick = et
	var dashing := reader.is_dashing()
	if dashing and not _dashing:
		out.append([&"dash", here, 1.0])
	_dashing = dashing
	var bt := reader.blink_tick()
	if bt != _blink_tick and bt >= 0:
		out.append([&"blink_out", reader.blink_from(), 1.0])
		out.append([&"blink_in", here, 1.0])
	_blink_tick = bt
	_lance_charge = reader.lance_charge()
	var laser := reader.shot_fired() and reader.beam_firing()
	if laser and not _laser_shot:
		out.append([&"laser_fire", here, 1.0])
	_laser_shot = laser


## The sound of a build skill (SkillUsed's amount).
static func skill_cue(kind: int) -> StringName:
	return (
		&"skill_lunge_cleave" if kind == WorldReader.SKILL_LUNGE_CLEAVE else &"skill_scatter_blast"
	)


## The first two slashes have their own sounds (right-to-left, then the backhand); any later slash in the combo
## (and Twin Arc's echo, in _player) the third; the thrust and the spinning finisher theirs.
static func swing_cue(motion: int, step: int) -> StringName:
	match motion:
		WorldReader.MOTION_THRUST:
			return &"blade_thrust"
		WorldReader.MOTION_SPIN:
			return &"blade_spin"
	if step >= 2:
		return &"blade_slash_3"
	return (
		&"blade_slash_2" if motion == WorldReader.MOTION_SLASH_LEFT_TO_RIGHT else &"blade_slash_1"
	)


## A new projectile is a shot: the player's bolts and the enemies' shots, once per tick each.
func _scan_projectiles(reader: WorldReader, out: Array) -> void:
	var seen := _projectiles_spare
	seen.clear()
	var fired := false
	var nearest := INF
	var origin := Vector2.ZERO
	var hero := reader.player_pos()
	var wisp := Vector2.INF
	var blade_wave := false
	var ids := reader.projectile_ids_column()
	var teams := reader.projectile_team_column()
	for i in ids.size():
		var id := ids[i]
		seen[id] = true
		if _projectiles.has(id):
			continue
		if teams[i] == 0 and reader.projectile_is_wisp(i):
			wisp = reader.projectile_pos(i)
		elif teams[i] == 0:
			fired = fired or not reader.projectile_is_shard(i)
			blade_wave = blade_wave or reader.projectile_spec_key(i) == "finisher_wave"
		else:
			# A cannon salvo has its own sound. Other shooters in the room still get a voice.
			var owner := reader.projectile_owner_id(i)
			if _voiced_shooters.has(owner):
				continue
			var kind: int = _kinds.get(owner, -1)
			if CombatCues.EXTRA_SHOTS.has(kind):
				var shot: Array = CombatCues.EXTRA_SHOTS[kind]
				out.append([shot[0], reader.projectile_pos(i), shot[1], -3.0])
				_voiced_shooters[owner] = true
				continue
			# One release per tick, placed at the nearest new hostile projectile.
			var at := reader.projectile_pos(i)
			var d2 := at.distance_squared_to(hero)
			if d2 < nearest:
				nearest = d2
				origin = at
	_projectiles_spare = _projectiles
	_projectiles = seen
	if fired and not reader.lance_active():
		out.append([CombatCues.projectile_release(reader, blade_wave), hero, 1.0])
	if wisp != Vector2.INF:
		out.append([&"wisp_fire", wisp, 1.0])
	# Each new rune burst booms once (the burst's own uid, so Twin's later ones sound too).
	var bursts := {}
	var burst_new := false
	for b in reader.rune_bursts():
		bursts[b["uid"]] = true
		burst_new = burst_new or not _rune_seen.has(b["uid"])
	_rune_seen = bursts
	if burst_new:
		out.append([&"rune_eclipse", reader.player_pos(), 1.0])
	if nearest < INF:
		out.append([&"enemy_fire", origin, 1.0])


func _rewards(reader: WorldReader, out: Array) -> void:
	var choosing := reader.choosing()
	if choosing and not _choosing:
		var r := reader.choice_reward()
		var altar := (
			r >= 0 and reader.reward_kind(r) in [WorldReader.REWARD_ALTAR, WorldReader.REWARD_DROP]
		)
		out.append([&"altar_open" if altar else &"chest_open", null, 1.0])
	_choosing = choosing
	var denied := reader.reward_denied_tick()
	if denied != _denied_tick and denied >= 0:
		out.append([&"chest_refuse", null, 1.0])
	_denied_tick = denied
	if reader.gamble_tick() != _gamble_win_tick:  # The shrine pays out
		if reader.gamble_tick() >= 0:
			out.append([&"gamble_win", reader.gamble_pos(), 1.0])
		_gamble_win_tick = reader.gamble_tick()
	var shop := reader.shop_open()  # The terminal wakes; a refused action buzzes
	if shop and not _shop_open:
		out.append([&"shop_open", null, 1.0])
	_shop_open = shop
	if reader.shop_denied_tick() != _shop_denied and reader.shop_denied_tick() >= 0:
		out.append([&"chest_refuse", null, 1.0])
	_shop_denied = reader.shop_denied_tick()


func _low_hp(reader: WorldReader, out: Array) -> void:
	var low := (
		not reader.player_dead()
		and reader.player_hp() * 1000 < reader.player_max_hp() * LOW_HP_PERMILLE
	)
	if not low:
		_heartbeat_left = 0
		return
	_heartbeat_left -= 1
	if _heartbeat_left <= 0:
		out.append([&"low_hp_heartbeat", null, 1.0])
		_heartbeat_left = HEARTBEAT_TICKS


static func _heat_edges(h: Dictionary) -> Array:
	if h.is_empty():
		return [-1, -1, -1, 0]
	return [int(h["tier_tick"]), int(h["overheat_tick"]), int(h["vent_tick"]), int(h["tier"])]


func _heat(reader: WorldReader, out: Array) -> void:
	var now := _heat_edges(reader.heat_state())
	var cues := [&"heat_threshold", &"heat_overheat", &"heat_vent"]
	for k in 3:
		var rising: bool = k != 0 or now[3] > _heat_ticks[3]  # a threshold sounds only on the way up
		if now[k] != _heat_ticks[k] and now[k] >= 0 and rising:
			out.append([cues[k], null, 1.0])
	_heat_ticks = now


## A pedestal waking (its panel opening), an ambush starting, a curse taken, an event paying out.
func _event_rooms(reader: WorldReader, out: Array) -> void:
	var open := reader.event_open()
	if open and not _event_open:
		out.append([&"event_open", null, 1.0])
	_event_open = open
	if reader.curse_tick() != _curse_tick:
		if reader.curse_tick() >= 0:
			out.append([&"curse_gain", null, 1.0])
		_curse_tick = reader.curse_tick()
	if reader.event_done_tick() != _done_tick:
		if reader.event_done_tick() >= 0:
			out.append([&"event_done", null, 1.0])
		_done_tick = reader.event_done_tick()


## A Tidecaller wave leaving its wall whooshes once (the tide's cue, pitched up), where it leaves; the
## marks of
## waves that are gone are dropped.
func _waves(reader: WorldReader, out: Array) -> void:
	var live := {}
	for wv in reader.boss_waves():
		var key := int(wv["formed"]) * 4 + int(wv["wall"])
		live[key] = true
		if int(wv["telegraph"]) < 0 and not _waves_heard.has(key):
			_waves_heard[key] = true
			out.append([&"boss_tide_pull", wv["pos"], WAVE_PITCH])
	for key: int in _waves_heard.keys():
		if not live.has(key):
			_waves_heard.erase(key)


## v0.11.0 O13b (ENEMIES.md R1-R4), on a state edge: the Weaver's posts going in, the Hound's yelp,
## and the Thrower's rock landing on its ring. Lurkers use stone_grind and enemy_crush.
func _ruins_rocks_cue(
	reader: WorldReader, i: int, kind: int, st: int, at: Vector2, out: Array
) -> void:
	match kind:
		WorldReader.KIND_WIRE_WEAVER:
			if st == WorldReader.STATE_ACTIVE:
				out.append([&"pylon_lock", at, 1.0])
		WorldReader.KIND_SCRAP_HOUND:
			if st == WorldReader.STATE_RECOVER and reader.hound_yelped(i):
				out.append([&"enemy_hit", at, 1.4])
		WorldReader.KIND_STONE_THROWER:
			if st == WorldReader.STATE_RECOVER:
				out.append([&"rock_land", reader.thrower_target(i), 1.0])


## A waiting Rock Lurker's rumble starts as the hero comes within its rumble distance.
func _lurker_rumble(reader: WorldReader, i: int, id: int, out: Array) -> void:
	var now := reader.lurker_rumbling(i)
	if now and not _rumbles.get(id, false):
		out.append([&"rock_rumble", reader.actor_pos(i), 1.0])
	_rumbles[id] = now
