class_name UtilityView
extends Node3D
## The utility's looks. Aegis, the bubble: while it is up, a sphere of light round the hero (PD-13: the pack's
## `aegis_bubble`, fire_forcefield_03 recoloured to the hero's cyan, its glow dimming as the bubble's capacity runs
## down); a white-blue crack spark on its skin each time it absorbs a hit (`aegis_crack`, vfx_hit_04); and as it ends
## the pulse ring bursting out to the pulse's radius (`aegis_pulse`, pulse_area_vfx_02). Without the pack a plain
## translucent sphere draws instead, and the pulse is not drawn. Blink (a teleport, PLAN v0.2.0 L12): a blue flash of
## light (BlinkFlash: a column, sparks and a light) where the wanderer vanished and where it appeared. Dash: a white
## motion trail (DashTrail) on every dash. Reads only (EI-07).

const BUBBLE_ID := &"aegis_bubble"
const CRACK_ID := &"aegis_crack"
const PULSE_ID := &"aegis_pulse"
## The bubble's radius past the hero's body, and the height of its centre.
const BUBBLE_PAD_M := 0.55
const BUBBLE_Y := 0.45
## The pack's area scenes' scale per metre of radius (their quads are 4 m across at 1; RelicPulseView.AREA_PER_M).
const AREA_PER_M := 0.5
const CORE := Color(0.55, 0.9, 1.0, 0.85)
const EDGE := Color(0.25, 0.7, 1.0, 1.0)
const GLOW := Color(0.85, 0.97, 1.0, 1.0)

var pack_fx: PackFx
var dash_trail := DashTrail.new()
var vanish := BlinkFlash.new()
var appear := BlinkFlash.new()
## What the last sync drew (tests): the bubble's look ("pack", "plain" or ""), and the cracks and pulses played.
var bubble_look := ""
var cracks := 0
var pulses := 0
var _hold := PackHold.new()
var _plain := MeshInstance3D.new()
var _last_blink := -1
var _seen_hit := -1
var _seen_pulse := -1


func _ready() -> void:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(ThemePalette.color(&"player_core"), 0.3)
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	_plain.mesh = sphere
	_plain.material_override = m
	_plain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_plain.visible = false
	add_child(_plain)
	add_child(dash_trail)
	add_child(vanish)
	add_child(appear)


func sync(reader: WorldReader) -> void:
	_sync_bubble(reader)
	if reader.blink_tick() != _last_blink and reader.blink_tick() >= 0:
		_last_blink = reader.blink_tick()
		vanish.play(SimPlane.to_3d(reader.blink_from()))
		appear.play(SimPlane.to_3d(reader.player_pos()))
	dash_trail.sync(reader)


func _sync_bubble(reader: WorldReader) -> void:
	bubble_look = ""
	if not reader.has_bubble():
		_plain.visible = false
		return
	var b := reader.bubble()
	var r := reader.player_radius() + BUBBLE_PAD_M
	var at := SimPlane.to_3d(reader.player_pos(), BUBBLE_Y)
	_hold.fx = pack_fx
	_hold.begin()
	var shown := false
	if b["up"]:
		var n := _hold.touch(1, BUBBLE_ID, &"area", at, r, {}, _own_tint)
		if n != null:
			_fade(n, float(b["hp"]) / float(maxi(1, int(b["max"]))))
			bubble_look = "pack"
		else:
			shown = true
			bubble_look = "plain"
	_hold.end()
	var was := _plain.visible
	_plain.visible = shown
	if shown:
		_plain.position = at
		_plain.scale = Vector3.ONE * r
		if not was:
			_plain.reset_physics_interpolation()
	var hit: int = b["hit_tick"]
	if hit != _seen_hit:
		_seen_hit = hit
		if hit >= 0 and b["up"]:
			cracks += 1
			if pack_fx != null:
				pack_fx.spawn(CRACK_ID, at + Vector3(0, 0.2, 0))
	var pulse: int = b["pulse_tick"]
	if pulse != _seen_pulse:
		_seen_pulse = pulse
		if pulse >= 0:
			pulses += 1
			if pack_fx != null:
				var p := SimPlane.to_3d(b["pulse_pos"], 0.05)
				pack_fx.spawn(PULSE_ID, p, float(b["pulse_r"]) * AREA_PER_M)


## A fresh bubble's sphere takes its own copy of the field's material, in the hero's cyan (the scene's material is
## shared by every instance of it).
static func _own_tint(n: Node3D) -> void:
	for mi: Node in n.find_children("*", "MeshInstance3D", true, false):
		var inst := mi as MeshInstance3D
		var m: Material = inst.material_override
		if m == null and inst.mesh is PrimitiveMesh:
			m = (inst.mesh as PrimitiveMesh).material
		if m is ShaderMaterial:
			var own := (m as ShaderMaterial).duplicate() as ShaderMaterial
			own.set_shader_parameter(&"main_color", CORE)
			own.set_shader_parameter(&"edge_color", EDGE)
			own.set_shader_parameter(&"glow_color", GLOW)
			inst.material_override = own


## The bubble's glow dims with what it still holds (`left`, 0..1), never below a third.
static func _fade(n: Node3D, left: float) -> void:
	var k := lerpf(0.35, 1.0, clampf(left, 0.0, 1.0))
	for mi: Node in n.find_children("*", "MeshInstance3D", true, false):
		var m := (mi as MeshInstance3D).material_override as ShaderMaterial
		if m != null:
			m.set_shader_parameter(&"main_color", Color(CORE, CORE.a * k))
