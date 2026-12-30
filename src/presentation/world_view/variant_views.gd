class_name VariantViews
extends Node3D
## ENEMIES.md V1-V5: what the biome variants leave on the floor, read through WorldReader (EI-07), in the
## premade packs' effects (PD-13):
## - an Ember Charger's fire trail: the pack's enemy fire patch (VfxLayer.field &"fire", hostile: zone_fire_foe_a/b,
##   fire_area_06/07), dimmer until it burns (its arm time) and fading out over its last half second;
## - a Frost Charger's slick: the pack's ice patch (VfxLayer.field &"frost": zone_frost_a-d, ice_area_vfx_01-04),
##   fading out over its last second;
## - a Rubble Warden's articulated shell, released into the sim's slow zone.
##   Fallen plates and smaller chips sink in the last second of its duration.
## - a Split Sniper's split: the pack's hit spark (vx1_hit_storm, vfx_hit_01, in violet) at the split point the tick
##   its shot fires (its four tracer lines are HordeVisuals').
## The patches are drawn by draw_fx (a VfxCore drawer); the rocks and the sparks by sync. Nothing here decides.

## The Split Sniper, the one kind whose shot this view sparks.
const SPLITS := [WorldReader.KIND_SPLIT_SNIPER]
const Crust := preload("warden_crust.gd")
const CHIP_MODEL := &"rubble_small"
## Pieces over a rubble patch, a piece's side (m, min + noise x spread), its height (m) and the fraction of the radius
## they spread over.
const PATCH_PIECES := 16
const PIECE_SIDE_MIN := 0.4
const PIECE_SIDE_SPREAD := 0.5
const PIECE_HEIGHT := 0.3
const PATCH_FILL := 1.0
const RUBBLE_FADE_TICKS := 60.0
const SPARK_ID := &"vx1_hit_storm"
const SPARK_SCALE := 0.9
const SPARK_COLORS := {
	&"primary": Color(0.86, 0.7, 1.0),
	&"secondary": Color(0.6, 0.4, 1.0),
	&"tertiary": Color(0.3, 0.15, 0.6)
}
## Ticks a trail fades over before it goes (fire, slick), and the fire's look before it burns.
const FIRE_FADE_TICKS := 30.0
const SLICK_FADE_TICKS := 60.0
const UNLIT_FADE := 0.55

## The effects layer (WorldViewRoot sets it; null: no patches) and the pack (null: no spark).
var vfx: VfxCore = null
var pack_fx: PackFx = null
var actors: ActorViews
var _trails := {}
var _patches := {}  # seed -> Node3D (a rubble patch's pieces)
var _states := {}
var _tick := 0.0


func sync(reader: WorldReader) -> void:
	_tick = float(reader.tick())
	_trails = reader.variant_trails()
	_sync_rubble()
	if reader.any_kind(WorldReader.KIND_SPLIT_SNIPER):
		_sync_splits(reader)
	elif not _states.is_empty():
		_states.clear()


## Trails drawn this frame (tests).
func trail_count() -> int:
	var kinds: PackedInt32Array = _trails.get("kind", PackedInt32Array())
	return kinds.size()


## Rubble patches drawn this frame (tests).
func rock_count() -> int:
	return _patches.size()


## A VfxCore drawer: each trail as the pack's patch.
func draw_fx(layer: VfxCore) -> void:
	var vl := layer as VfxLayer
	if vl == null or _trails.is_empty():
		return
	var kinds: PackedInt32Array = _trails["kind"]
	for k in kinds.size():
		var c := SimPlane.to_3d(_trails["pos"][k], 0.0)
		var r: float = _trails["r"][k]
		var left := float(_trails["left"][k])
		var age := float(_trails["age"][k])
		var sd: int = _trails["seed"][k]
		if kinds[k] == WorldReader.TRAIL_RUBBLE:
			continue  # its pieces are nodes (sync)
		if kinds[k] == WorldReader.TRAIL_FIRE:
			var fade := clampf(left / FIRE_FADE_TICKS, 0.0, 1.0)
			if _trails["lit"][k] == 0:
				fade *= UNLIT_FADE
			vl.field(&"fire", c, r, fade, age, sd, true)
		else:
			vl.field(&"frost", c, r, clampf(left / SLICK_FADE_TICKS, 0.0, 1.0), age, sd)


func _sync_rubble() -> void:
	var live := {}
	var kinds: PackedInt32Array = _trails.get("kind", PackedInt32Array())
	for k in kinds.size():
		if kinds[k] != WorldReader.TRAIL_RUBBLE:
			continue
		var sd: int = _trails["seed"][k]
		live[sd] = true
		var left := float(_trails["left"][k])
		if not _patches.has(sd):
			var at := SimPlane.to_3d(_trails["pos"][k], 0.0)
			var sockets := _source(_trails["owner"][k], _trails["age"][k])
			_patches[sd] = _make_patch(at, _trails["r"][k], sd, sockets)
		var node: Node3D = _patches[sd]
		(node.get_child(0) as Crust).falling(_trails["age"][k])
		# the pieces sink into the floor over the last second
		node.position.y = -0.3 * (1.0 - clampf(left / RUBBLE_FADE_TICKS, 0.0, 1.0))
	for sd in _patches.keys():
		if not live.has(sd):
			(_patches[sd] as Node3D).queue_free()
			_patches.erase(sd)


## At the release tick, capture the same sockets the renderer just showed.
## If a saved game opens mid-patch, the fallen stones are already in place.
func _source(id: int, age: float) -> Array[Transform3D]:
	if actors != null and age <= 1.0 and not ViewPrefs.reduced_motion:
		var caster := actors.actor_node(id)
		if caster != null and caster.has_meta(&"crust"):
			var shell: Crust = caster.get_meta(&"crust")
			if is_instance_valid(shell):
				return shell.sockets()
	return []


## The plates and stone chips stay in two draws. Chips show the actual
## footprint at once, before the larger plates hit the floor and settle.
func _make_patch(at: Vector3, r: float, sd: int, source: Array[Transform3D]) -> Node3D:
	var root := Node3D.new()
	root.position = at
	add_child(root)
	var shell := Crust.new()
	shell.scatter(at, r, sd, source)
	root.add_child(shell)
	var piece := KitModels.get_piece(CHIP_MODEL)
	var chips := MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = Crust.stone() if piece.is_empty() else piece["mesh"]
	mm.instance_count = PATCH_PIECES - Crust.COUNT
	for j in mm.instance_count:
		var ang := TAU * (j + VfxCore.h(sd, j * 3) * 0.62) / mm.instance_count
		var dist := r * PATCH_FILL * (0.62 + 0.28 * VfxCore.h(sd, j * 3 + 1))
		var side := PIECE_SIDE_MIN + PIECE_SIDE_SPREAD * VfxCore.h(sd, j * 3 + 2)
		var pos := Vector3(cos(ang) * dist, 0.0, sin(ang) * dist)
		var rot := Basis(Vector3.UP, TAU * VfxCore.h(sd, j * 3 + 7))
		mm.set_instance_transform(
			j, Transform3D(rot.scaled(Vector3(side, PIECE_HEIGHT, side)), pos)
		)
	chips.multimesh = mm
	if not piece.is_empty():
		chips.material_override = piece["material"]
	root.add_child(chips)
	return root


func _sync_splits(reader: WorldReader) -> void:
	for i in reader.indices_of_kinds(SPLITS):  # Only the Split Snipers, not every actor
		var id := reader.actor_id(i)
		var st := reader.actor_state(i)
		if st == WorldReader.STATE_ACTIVE and _states.get(id, st) != st and pack_fx != null:
			var lanes := reader.sniper_lines(i)
			if lanes.size() > 1:
				var first: Obb = lanes[0]
				var mid := first.center + Kin.dir(first.angle) * first.half.x
				pack_fx.spawn(
					SPARK_ID,
					SimPlane.to_3d(mid, SniperAvatar.MUZZLE_AT.y),
					SPARK_SCALE,
					SPARK_COLORS
				)
		_states[id] = st
	for id in _states.keys():
		if reader.actor_index(id) < 0:
			_states.erase(id)
