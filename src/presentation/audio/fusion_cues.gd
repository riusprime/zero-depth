extends RefCounted
## Positional accents for the forged actions. Releases and ordinary contacts retain their own
## form audio. Choose one onset per family, even when Twin lays several rows on the same tick.
## [bank id, pitch, gain in dB, minimum ticks between onsets]. No enemy warning groups.
const SOUNDS := {
	&"rail_pulse": [&"forge_rail", 1.0, 0.0, 9],
	&"moon": [&"guard_block", 1.42, -10.0, 7],
	&"moon_burst": [&"forge_moon", 1.0, 0.0, 4],
	&"swallow": [&"forge_horizon", 1.0, 0.0, 5],
	&"eclipse": [&"blade_wave", 0.66, -4.5, 9],
	&"crack": [&"stone_spikes", 0.83, -6.5, 12],
	&"eruption": [&"forge_earth", 1.0, 0.0, 8],
	&"mill": [&"forge_mill", 1.0, 0.0, 8],
	&"mill_lift": [&"glaive_throw", 1.37, -8.0, 8],
	&"spike": [&"shield_bash", 1.34, -8.0, 10],
	&"crest": [&"forge_stroke", 1.0, 0.0, 7],
	&"fin": [&"ice_hit", 1.37, -8.0, 9],
	&"surge": [&"forge_tide", 1.0, 0.0, 16],
	&"seal": [&"guard_block", 0.98, -6.5, 10],
	&"seal_break": [&"forge_seal", 1.0, 0.0, 6],
	&"rune_gather": [&"wisp_cast", 0.72, -7.0, 8],
	&"feather": [&"glaive_hit", 1.39, -8.0, 6],
	&"fork": [&"forge_roost", 0.87, 0.0, 5],
	&"offering": [&"wisp_fire", 0.74, -5.0, 4],
	&"sunwheel": [&"glaive_throw", 0.73, -4.0, 10],
	&"briar_bud": [&"wisp_fire", 0.61, -10.0, 13],
	&"briar_bloom": [&"stone_spikes", 1.41, -4.0, 11],
	&"thunderhead": [&"lance_charge", 0.69, -8.0, 15],
	&"thunderbolt": [&"forge_roost", 0.71, 0.0, 13],
	&"glass_lance": [&"forge_stroke", 1.39, -7.0, 11],
	&"splinter": [&"ice_hit", 1.08, -3.0, 10],
	&"choir_burst": [&"forge_choir", 1.0, 0.0, 10],
	&"iron_wake": [&"forge_earth", 1.21, -6.0, 15],
	&"counterweight": [&"shield_bash", 0.84, -8.0, 18],
	&"scissor_blades": [&"glaive_throw", 1.16, -9.0, 12],
	&"blade_halo": [&"forge_mill", 1.34, -8.0, 18],
	&"undertow": [&"forge_tide", 0.84, -7.0, 18],
	&"outer_edge": [&"forge_stroke", 0.83, -7.0, 14],
	&"harpoon": [&"glaive_throw", 0.79, -8.0, 14],
	&"piston": [&"forge_rail", 1.29, -7.0, 12],
	&"backswing": [&"blade_wave", 0.93, -6.0, 12],
	&"fault_fan": [&"stone_spikes", 1.18, -6.5, 18],
	&"crosscut": [&"forge_stroke", 1.13, -7.0, 14],
	&"blade_stitch": [&"forge_roost", 1.23, -8.0, 14],
	&"orrery": [&"forge_mill", 1.17, -8.5, 17],
	&"crownfall": [&"forge_seal", 0.74, -7.0, 18],
	&"starcrusher": [&"forge_horizon", 0.81, -7.0, 16],
	&"prism_bloom": [&"forge_rail", 1.32, -9.0, 15],
	&"afterimage": [&"forge_rail", 0.87, -7.0, 16],
	&"relay_sigil": [&"forge_seal", 1.18, -6.0, 18],
	&"murmuration": [&"forge_roost", 1.36, -7.0, 18],
	&"comet_nest": [&"forge_choir", 0.9, -6.0, 18],
	&"twin_reap": [&"glaive_throw", 1.23, -7.0, 14],
	&"riptide": [&"forge_tide", 0.89, -6.0, 18],
	&"fault_star": [&"forge_earth", 1.32, -7.0, 14],
	&"fireflies": [&"wisp_fire", 1.21, -8.0, 14],
}
## Inset the first card, inset the second and strike when the metal arms meet.
## The VAT's 1.38 s clip reaches peak light at 0.485 of the clip.
const FORGE := [
	[12, &"guard_block", 0.84, -5.5],
	[23, &"guard_block", 1.06, -6.0],
	[40, &"forge_strike", 1.0, 0.0],
	[44, &"shard_collect", 1.49, 2.0],
]

var _open := false
var _made := -1
var _step := 0
var _at := Vector2.ZERO
var _onsets := {}
var _spare := {}
var _last := {}


func prime(reader: WorldReader) -> void:
	_made = -1
	_open = reader.fusion_open()
	_onsets.clear()
	_last.clear()
	_marks(reader, [])  # Attaching mid-flight never replays an impact or a spent shrine.


func pickup(e: SimEvent, out: Array) -> void:
	if not String(e.effect_id).begins_with("fusion_"):
		out.append([&"item_pickup", null, 1.0])
		return
	_made = e.tick
	_at = e.pos
	_step = 0
	out.append([&"lance_charge", _at, 0.78, -4.0])


func collect(reader: WorldReader, out: Array) -> void:
	var opened := reader.fusion_open()
	if opened != _open:
		_open = opened
		if opened:
			out.append([&"ui_confirm", null, 0.84, -3.0])
		elif _made < 0:
			out.append([&"ui_back", null, 1.0, -3.0])
	while _made >= 0:
		var step: Array = FORGE[_step]
		if reader.tick() - _made < int(step[0]):
			break
		out.append([step[1], _at, step[2], step[3]])
		_step += 1
		if _step >= FORGE.size():
			_made = -1
	_marks(reader, out)


func _marks(reader: WorldReader, out: Array) -> void:
	var marks := reader.fusion_effects()
	if marks.is_empty():
		_onsets.clear()
		return
	var stages := 0
	var left := 2
	var now := reader.tick()
	_spare.clear()
	for m in marks:
		var kind: StringName = m.kind
		if kind == &"choir":
			stages = m.n
		if m.left != m.span or not SOUNDS.has(kind) or _spare.has(kind):
			continue
		_spare[kind] = true
		if left <= 0 or _onsets.has(kind):
			continue
		var cue: Array = SOUNDS[kind]
		if now - int(_last.get(kind, -100)) < int(cue[3]):
			continue
		var pitch: float = cue[1]
		if kind == &"fork":
			pitch += 0.105 * mini(5, m.n)
		elif kind == &"offering":
			pitch += 0.12 * mini(6, stages)
		out.append([cue[0], m.b if kind == &"fork" else m.a, pitch, cue[2]])
		_last[kind] = now
		left -= 1
	var old := _onsets
	_onsets = _spare
	_spare = old
