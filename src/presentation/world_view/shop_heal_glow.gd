class_name ShopHealGlow
extends Node
## Healing at the shop glows green on the hero: when the shop's last action (WorldReader.shop: last_tick,
## last_action) is a heal, a soft ring pulses out under the hero and a green lift rises round them for about a second,
## following them (PD-13: the pack's pulse_area_vfx_02 and lift_area_vfx_04, `shop_heal_ring` and `shop_heal_lift` in
## data/vfx/pack_fx_sh.tres, in a heal green apart from Venom's). Reads only.

const RING_ID := &"shop_heal_ring"
const LIFT_ID := &"shop_heal_lift"
## How long the lift is held round the hero (s); the ring plays its own length.
const HOLD_S := 1.0
## The heal greens (the table's rows carry them too): the lift's light core, green and deep edge, and the ring a
## step greener (its bright edge the green itself), so on any floor it reads green, not white.
const COLORS := {
	&"primary": Color("#C9FFD0"),
	&"secondary": Color("#7CFF8A"),
	&"tertiary": Color("#2FB85A"),
}
const RING_COLORS := {
	&"primary": Color("#7CFF8A"),
	&"secondary": Color("#2FB85A"),
	&"tertiary": Color("#2FB85A"),
}

var pack_fx: PackFx
## The heals shown (tests read it) and the last shop action tick seen.
var played := 0
var _seen := -1
var _lift: Node3D = null


func setup(reader: WorldReader) -> void:
	name = "ShopHealGlow"
	_seen = int(reader.shop()["last_tick"])


func sync(reader: WorldReader) -> void:
	var s := reader.shop()
	var t := int(s["last_tick"])
	if t != _seen:
		_seen = t
		if t >= 0 and int(s["last_action"]) == WorldReader.SHOP_HEAL:
			_play(reader.player_pos())
	if _lift != null:  # The lift follows the hero while it plays
		if pack_fx != null and pack_fx.is_live(_lift):
			_lift.global_position = SimPlane.to_3d(reader.player_pos(), 0.05)
		else:
			_lift = null


func _play(at: Vector2) -> void:
	played += 1
	if pack_fx == null:
		return
	var p := SimPlane.to_3d(at, 0.05)
	pack_fx.spawn(RING_ID, p, 1.0, RING_COLORS)
	_lift = pack_fx.spawn(LIFT_ID, p, 1.0, COLORS, HOLD_S)
