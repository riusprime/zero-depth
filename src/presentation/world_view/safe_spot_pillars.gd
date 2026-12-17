class_name SafeSpotPillars
extends Node3D
## The light pillar that rises from a boss's safe spot while its flood is cast (the Tidecaller's dry circle through a
## High Tide's cast, the Foundry's safe slabs through Overpressure's): the pack's light pillar (pillar_area_vfx_01,
## the scene bx_pillar_light plays) standing tall enough to reach the top of the screen at the game's camera, so the
## player sees where to go from anywhere on screen even when the spot itself is off it. Wordless; the hint arrows stay.
## The pack's own "main" animation fades the pillar out within a second and PackFx would loop it (a flicker), so each
## slot is its own instance of the scene held at its RESET pose (full strength), with its own materials, and faded in
## by the caller's `strength` (the sim's cast progress). Reduced motion stills the pillar's scrolling light.
## The caller passes every spot each frame (show_spots()); the slots it does not fill hide. Built hidden at the start
## and marked for the floor's shader warm-up. Nothing here decides an outcome (EI-07).

const SCENE := "res://assets/BinbunVFX/magic_areas/effects/pillar_area/pillar_area_vfx_01.tscn"
## The scene's column is 5 m tall at scale 1; the pillar stands HEIGHT_M tall whatever the spot's size (the game's
## camera sees about 17 m of floor top to bottom, so a spot at the screen's bottom edge still reaches its top).
const SCENE_H := 5.0
const HEIGHT_M := 50.0
## The column's width per metre of the spot's radius (its widest ring, 1.8 at scale 1, stays near the spot's edge).
const WIDTH_PER_M := 0.85
## The pillar fades in over this share of the cast (the sim's cast progress, so a longer wind-up fades in longer),
## from a faint first frame.
const FADE_IN := 0.15
const FIRST := 0.05
## Each part's strength at the scene's RESET pose (its glow is softer than its body).
const PARTS := {"Pillar_01": 1.0, "Pillar_02": 1.0, "Pillar_03": 1.0, "Ground": 1.0, "Glow": 0.6}

var _slots: Array[Node3D] = []
var _strength: Array[float] = []
var _still := false


## `colors`: "primary" (the bright edge), "secondary" (the body and the light); `slots`: how many spots at once.
func _init(colors: Dictionary, slots := 1) -> void:
	name = "SafeSpotPillars"
	var scene := load(SCENE) as PackedScene
	for k in slots:
		var p := scene.instantiate() as Node3D
		p.set("autoplay", false)  # its controller would loop "main", which fades it out and back each second
		_own_materials(p)
		p.set("primary_color", colors["primary"])
		p.set("secondary_color", colors["secondary"])
		p.set("light_color", colors["secondary"])
		p.visible = false
		add_child(p)
		_slots.append(p)
		_strength.append(-1.0)
	if not _slots.is_empty():
		_slots[0].set_meta(ShaderWarmup.WARM_META, true)


static func _own_materials(n: Node) -> void:
	if n is GeometryInstance3D:
		var g := n as GeometryInstance3D
		if g.material_override != null:
			g.material_override = g.material_override.duplicate()
	for c in n.get_children():
		_own_materials(c)


## This frame's spots: each {"centre" (sim plane), "radius" (m)}; `strength` 0..1 (the fade in). Slots past them hide.
func show_spots(spots: Array, strength: float) -> void:
	_set_still(ViewPrefs.reduced_motion)
	for k in _slots.size():
		var p := _slots[k]
		if k >= spots.size() or strength <= 0.0:
			p.visible = false
			continue
		var spot: Dictionary = spots[k]
		var r := float(spot["radius"])
		p.visible = true
		p.transform = Transform3D(
			Basis.from_scale(Vector3(r * WIDTH_PER_M, HEIGHT_M / SCENE_H, r * WIDTH_PER_M)),
			SimPlane.to_3d(spot["centre"], 0.06)
		)
		_fade(k, clampf(strength, 0.0, 1.0))


## The fade in at `cast` per mille through the cast (FIRST..1); 0 once the cast is over (-1).
static func strength_at(cast: int) -> float:
	if cast < 0:
		return 0.0
	return clampf(float(cast) / 1000.0 / FADE_IN, FIRST, 1.0)


func hide_all() -> void:
	for p in _slots:
		p.visible = false


func _fade(k: int, s: float) -> void:
	if is_equal_approx(_strength[k], s):
		return
	_strength[k] = s
	var p := _slots[k]
	for part: String in PARTS:
		var mi := p.get_node_or_null(part) as GeometryInstance3D
		if mi != null and mi.material_override is ShaderMaterial:
			(mi.material_override as ShaderMaterial).set_shader_parameter(
				"alpha_multiplier", float(PARTS[part]) * s
			)
	var light := p.get_node_or_null("Light")
	if light != null:
		light.set("light_multiplier", s)


## Reduced motion: the pillar's light stands still (its masks stop scrolling).
func _set_still(still: bool) -> void:
	if still == _still:
		return
	_still = still
	for p in _slots:
		p.set("speed_scale", 0.0 if still else 1.0)


## Tests and the shot scripts: the pillars drawn now, each {"centre" (sim plane), "radius", "height", "strength"}.
func shown() -> Array:
	var out := []
	for k in _slots.size():
		var p := _slots[k]
		if not p.visible:
			continue
		(
			out
			. append(
				{
					"centre": SimPlane.to_sim(p.position),
					"radius": p.scale.x / WIDTH_PER_M,
					"height": p.scale.y * SCENE_H,
					"strength": _strength[k],
				}
			)
		)
	return out


## Whether the scrolling light is stilled (reduced motion).
func still() -> bool:
	return _still
