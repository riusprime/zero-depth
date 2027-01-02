extends RefCounted

var prism_live := false
var _last_active := {}
var _echo_t := {}  # Per Clockwork Judge, the echo tick whose ghost strikes last sounded (each strikes once).
var _shade_dark := false  # The Lantern Shade's room as last heard: dark, and each lantern lit.
var _shade_lit: Array[bool] = []


## The Clockwork Judge's echo: a ghost strike landing this tick chimes where it lands.
func echo_strikes(reader: WorldReader, i: int, id: int, out: Array) -> void:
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
func shade_light(reader: WorldReader, out: Array) -> void:
	var l := reader.boss_light()
	if l.is_empty():
		return
	var dark := bool(l["dark"])
	var lamps: Array = l["lamps"]
	if dark and not _shade_dark:
		out.append([&"boss_shade_snuff", null, 1.0])
	elif _shade_dark and not dark and bool(l.get("exposed", false)):
		out.append([&"boss_shade_relight", null, 0.9])  # One chord for the completed circuit.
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


## The actor scan runs each tick. Multi-hit attacks can land many times without changing state.
func add(reader: WorldReader, i: int, id: int, kind: int, entering: bool, out: Array) -> void:
	var move := reader.boss_move(i)
	if kind == WorldReader.KIND_PRISM and reader.prism_beaming(i):
		prism_live = true
	var st := reader.actor_state_ticks(i)
	if not entering and _last_active.get(id, -1) == st:
		return
	_last_active[id] = st
	if (
		move
		in [WorldReader.MOVE_SWORD_COMBO, WorldReader.MOVE_MIMIC_COMBO, WorldReader.MOVE_CARD_CAST]
	):
		_combo(reader, i, move, out)
		return
	if move == WorldReader.MOVE_CROWN_RECALL and reader.crown_turns_now(i):
		out.append([&"fallen_turn", reader.actor_pos(i), 1.0])
		return
	if reader.boss_strike_index(i) < 0:
		return
	if move == WorldReader.MOVE_BURROW and reader.boss_hidden(i):
		return  # The track and lock stages each reset to tick zero underground.
	var cue := _material(reader, i, kind, move)
	if cue == &"":
		cue = attack_cue(move)
	if cue == &"":
		return
	var at := reader.actor_pos(i)
	if move in [WorldReader.MOVE_MARKS, WorldReader.MOVE_GRID]:
		at = _marker(reader.telegraph(i), at, reader.player_pos())
	elif move == WorldReader.MOVE_VERDICT:
		at = reader.boss_echo(i).get("verdict", {}).get("center", at)
	out.append([cue, at, 1.0])


## The same hit edges and positions used by the sword and card effects.
## A mixed card gets one release. Its ground burst takes precedence.
static func _combo(reader: WorldReader, i: int, move: int, out: Array) -> void:
	var tg := reader.telegraph(i)
	if not tg.get("striking", false):
		return
	var at := reader.actor_pos(i)
	var cue := &"twin_cut" if move == WorldReader.MOVE_SWORD_COMBO else &"fallen_cut"
	if move == WorldReader.MOVE_CARD_CAST:
		cue = &"boss_laser"
		for item: Dictionary in tg.get("strike_items", []):
			if item.shape == &"disc":
				cue = &"fallen_return"
				at = item.center
				break
			if item.shape == &"arc":
				cue = &"fallen_cut"
	out.append([cue, at, 1.0])


## A grid makes a single sound on a volley, from the closest impact.
static func _marker(tg: Dictionary, fallback: Vector2, hero: Vector2) -> Vector2:
	var nearest := INF
	for mark: Dictionary in tg.get("items", []):
		if mark.get("progress", 0) < 1000 or not mark.has("center"):
			continue
		var d := hero.distance_squared_to(mark.center)
		if d < nearest:
			nearest = d
			fallback = mark.center
	return fallback


static func _material(reader: WorldReader, i: int, kind: int, move: int) -> StringName:
	var cue := &""
	match kind:
		WorldReader.KIND_GATEKEEPER:
			cue = (
				&"stone_spikes"
				if move in [WorldReader.MOVE_PATTERN, WorldReader.MOVE_ROW_LANES]
				else &"gate_slam"
			)
		WorldReader.KIND_LANTERN_SHADE:
			cue = &"shade_wisps" if move == WorldReader.MOVE_PATTERN else &"shade_reap"
		WorldReader.KIND_BROOD_MOTHER:
			match move:
				WorldReader.MOVE_BROOD, WorldReader.MOVE_MARKS:
					cue = &"brood_egg"
				WorldReader.MOVE_LEAP, WorldReader.MOVE_BURROW:
					cue = &"brood_impact"
				WorldReader.MOVE_PATTERN:
					cue = &"brood_spit"
		WorldReader.KIND_WARLORD:
			cue = &"warlord_lance"
			if move in [WorldReader.MOVE_SWEEP, WorldReader.MOVE_CHARGE]:
				cue = &"warlord_bash"
			elif reader.boss_attack_id(i) in [&"shield_wall", &"shield_wall_cross"]:
				cue = &"warlord_bash"
		WorldReader.KIND_HIVE_LENS:
			if move in [WorldReader.MOVE_PATTERN, WorldReader.MOVE_DEPLOY]:
				cue = &"hive_volley"
			elif move in [WorldReader.MOVE_LEAP, WorldReader.MOVE_SLAM_RING]:
				cue = &"prism_break"
		WorldReader.KIND_FOUNDRY:
			if move == WorldReader.MOVE_SLAM_RING:
				cue = &"boss_floor_burst"
		WorldReader.KIND_TIDECALLER:
			if move in [WorldReader.MOVE_SLAM_RING, WorldReader.MOVE_MARKS]:
				cue = &"tide_break"
			elif move == WorldReader.MOVE_PATTERN:
				cue = &"boss_tide_pull"
		WorldReader.KIND_CLOCKWORK_JUDGE:
			if move in [WorldReader.MOVE_VERDICT, WorldReader.MOVE_SLAM_RING]:
				cue = &"judge_gavel"
			elif move == WorldReader.MOVE_PATTERN:
				cue = &"boss_judge_echo"
		WorldReader.KIND_TWIN_WARDEN, WorldReader.KIND_TWIN_WARDEN_VIOLET:
			match move:
				WorldReader.MOVE_SWEEP:
					cue = &"twin_cut"
				WorldReader.MOVE_CHARGE:
					cue = &"warlord_bash"
				WorldReader.MOVE_LEAP, WorldReader.MOVE_SLAM_RING:
					cue = &"prism_break"
				WorldReader.MOVE_CROSSFIRE, WorldReader.MOVE_PATTERN:
					cue = &"hive_volley"
		WorldReader.KIND_SIEGE_ENGINE:
			if move in [WorldReader.MOVE_GRID, WorldReader.MOVE_MARKS, WorldReader.MOVE_SLAM_RING]:
				cue = &"siege_explosion"
			elif move in [WorldReader.MOVE_PATTERN, WorldReader.MOVE_LANES]:
				cue = &"siege_cannon"
		WorldReader.KIND_COLOSSUS:
			cue = &"colossus_slam"
			if move in [WorldReader.MOVE_SPIKE_CHASE, WorldReader.MOVE_SPIKE_BURST]:
				cue = &"stone_spikes"
			elif move == WorldReader.MOVE_COMBO and not reader.boss_combo_final(i):
				cue = &"colossus_fist"
		WorldReader.KIND_PRISM:
			if move == WorldReader.MOVE_KNEEL:
				cue = &"prism_break"
			elif (
				move
				in [
					WorldReader.MOVE_CROSS,
					WorldReader.MOVE_LANCES,
					WorldReader.MOVE_PATTERN,
					WorldReader.MOVE_BOLT_FAN
				]
			):
				cue = &"prism_lance"
		WorldReader.KIND_NEMESIS:
			match reader.boss_attack_id(i):
				&"fallen_recall":
					cue = (
						&"fallen_scatter" if reader.actor_state_ticks(i) == 0 else &"fallen_recall"
					)
				&"fallen_severance":
					cue = &"fallen_sever"
				&"fallen_return":
					cue = &"fallen_return"
			if move == WorldReader.MOVE_MIMIC_SHOTS:
				cue = &"boss_laser"
	return cue


## The sound of a boss attack's active phase, by its move.
static func attack_cue(move: int) -> StringName:
	match move:
		WorldReader.MOVE_SLAM_RING, WorldReader.MOVE_LEAP, WorldReader.MOVE_BURROW, WorldReader.MOVE_CHARGE:
			return &"boss_slam"
		WorldReader.MOVE_SWEEP, WorldReader.MOVE_RAIL, WorldReader.MOVE_LANES:
			return &"boss_laser"
		WorldReader.MOVE_BARRAGE, WorldReader.MOVE_BOLT_FAN, WorldReader.MOVE_DEPLOY, WorldReader.MOVE_BROOD:
			return &"boss_mortar"
		WorldReader.MOVE_FLOOD:  # Spears or molten floor bursting up along the lanes.
			return &"boss_floor_burst"
		WorldReader.MOVE_MARKS:  # The tracked circle strikes; the lanes crack; the pattern fires
			return &"boss_slam"
		WorldReader.MOVE_ROW_LANES:
			return &"boss_laser"
		WorldReader.MOVE_PATTERN:
			return &"boss_mortar"
		WorldReader.MOVE_GRID:  # The board's shells land; the molten rows burst up
			return &"boss_mortar"
		WorldReader.MOVE_ROW_FLOOD:
			return &"boss_floor_burst"
		WorldReader.MOVE_GAZE:  # The beam opens; the ring melts
			return &"boss_laser"
		WorldReader.MOVE_MELT:
			return &"boss_floor_burst"
		WorldReader.MOVE_CROSS:  # The Prism's Cross opens
			return &"boss_laser"
		WorldReader.MOVE_TIDE:  # The Tidecaller's Pull surges in
			return &"boss_tide_pull"
		WorldReader.MOVE_CROSSFIRE:  # The Wardens' fans
			return &"boss_mortar"
		WorldReader.MOVE_CHAIN_SWEEP:  # the chain lashes
			return &"boss_twin_chain"
		WorldReader.MOVE_ECHO:  # The Judge's echo begins to replay
			return &"boss_judge_echo"
		WorldReader.MOVE_LANCES:  # The Prism's lances fly; she falls to her knees
			return &"boss_laser"
		WorldReader.MOVE_KNEEL:
			return &"boss_slam"
		WorldReader.MOVE_VERDICT:  # its pendulum drops
			return &"boss_slam"
	return &""
