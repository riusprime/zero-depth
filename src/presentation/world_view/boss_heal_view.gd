class_name BossHealView
extends Node
## The boss room's seal heal, shown: when the boss door shuts behind the hero, a green ring spreads from their feet
## and a green lift rises round them (the pack's `bh_heal_ring`, pulse_area_vfx_03, and `bh_heal_lift`,
## lift_area_vfx_04, tinted heal green). Reads WorldReader only; the sound is the audio layer's.

const RING_ID := &"bh_heal_ring"
const LIFT_ID := &"bh_heal_lift"
## The pack's area scenes' scale per metre of radius (their quads are 4 m across at 1).
const AREA_PER_M := 0.5
const RING_RADIUS_M := 2.2

var pack_fx: PackFx
## The heals shown (tests read it).
var played := 0
var _sealed := false
var _reader: WorldReader


func setup(reader: WorldReader) -> void:
	name = "BossHeal"
	_sealed = reader.boss_door_sealed()  # a floor loaded already sealed shows nothing


func sync(reader: WorldReader) -> void:
	var sealed := reader.boss_door_sealed()
	if sealed == _sealed:
		return
	_sealed = sealed
	if not sealed:
		return
	played += 1
	if pack_fx == null:
		return
	var at := SimPlane.to_3d(reader.player_pos(), 0.05)
	pack_fx.spawn(RING_ID, at, RING_RADIUS_M * AREA_PER_M)
	pack_fx.spawn(LIFT_ID, at)


## A view under `parent` that watches `reader` on its own frames (the effect is cosmetic).
static func make(parent: Node, fx: PackFx, reader: WorldReader) -> BossHealView:
	var v := BossHealView.new()
	v.pack_fx = fx
	v._reader = reader
	parent.add_child(v)
	v.setup(reader)
	return v


func _process(_delta: float) -> void:
	if _reader != null:
		sync(_reader)
