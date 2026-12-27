class_name ItemVisuals
extends Node3D
## How items change the look (PLAN v0.2.0 "Items": "as we gather more items there should be modification on how
## the character attack and its own visuals"). Reads the sim through WorldReader only:
## - the laser blade's colour, width and trail (Ember Edge orange, Twin Arc a longer trail, Overcharge a wider,
##   brighter blade on the charged swing; Long Edge needs nothing here: the blade already matches the hit reach);
## - bolts (Splinter Shot small and green-tinged, Rapid Coil long, Ricochet Core white and brighter);
## - Twin Arc's echo flash, Overcharge's shockwave ring, Kinetic Dash's cyan afterimages (drawn over the white
##   trail every dash leaves, DashTrail);
## - burning enemies take a light orange tint, frozen ones a light icy one, capped so the model reads under it
##   (StatusVisuals and the effects layer draw the flames, the ice and the other status effects);
## - v0.3.0 G: Glacial Edge, Serrated Edge and Conductor tint the blade; Cinder Shot and Barbed Bolts the bolts.
## The blade's and the bolts' looks come from the final attack specs (AttackView), not from the items
## held: the same looks, read from what the attacks are.

const FX_FRAMES := 14
## The most a status glow (burn, frozen) writes into a boss's emission: a faint rim so the owner's model keeps its own
## colours (a burning Foundry stays readable instead of orange all over).
const BOSS_TINT_ENERGY := 0.12
## A burning or frozen enemy's glow stays a light tint over its own colours, so its model still reads under it (the
## owner: the fire "turns them red, and then you cannot see the model anymore"): the burn's grows a little a stack up
## to BURN_TINT_MAX however many stacks it holds; the frozen one's is FROZEN_TINT. The flames and the ice on the body
## (StatusVisuals, VfxLayer) carry the rest of the read. Starting values; a hit's flash is 1.6.
const BURN_TINT_BASE := 0.15
const BURN_TINT_PER_STACK := 0.03
const BURN_TINT_MAX := 0.3
const FROZEN_TINT := 0.35

## False hides the burn/frozen tint (frame_probe --ab=no_burn_fx measures its cost).
static var burn_tint := true
var kit: KitView
var actors: ActorViews
## Kept for the view's life so item effects (echo, ring, afterimages) compile their shader once, not on the first
## effect after a quiet spell (the v0.2.0 H rule).
var _fx_template := HeatVisuals._make_fx_template()
var _sig := ""
var _last_echo := -1
var _last_shock := -1
var _fx: Array = []
var _dash_arc := DashTrail.slip_mesh()
var _last_pos := Vector2.ZERO
var _burning := {}


func _init(p_kit: KitView, p_actors: ActorViews) -> void:
	kit = p_kit
	actors = p_actors


func sync(reader: WorldReader) -> void:
	_sync_looks(reader)
	if reader.echo_tick() != _last_echo:
		_last_echo = reader.echo_tick()
		if _last_echo >= 0:
			_flash_arc(
				reader,
				reader.echo_angle(),
				reader.echo_step(),
				ItemLooks.color(WorldReader.ITEM_TWIN_ARC)
			)
	if reader.overcharge_tick() != _last_shock:
		_last_shock = reader.overcharge_tick()
		if _last_shock >= 0:
			_ring(
				reader.player_pos(),
				reader.shockwave_radius_m(),
				ItemLooks.color(WorldReader.ITEM_OVERCHARGE)
			)
	var dashing := reader.is_dashing()
	if dashing and reader.has_item_kind(WorldReader.ITEM_KINETIC_DASH):
		_afterimage(reader.player_pos(), ItemLooks.color(WorldReader.ITEM_KINETIC_DASH))
	_last_pos = reader.player_pos()
	_sync_burns(reader)


## The bolt look ActorViews applies to new player bolts: the bolt spec's (AttackView).
static func bolt_look(reader: WorldReader) -> Dictionary:
	return AttackView.bolt_look_of(reader)


## The blade's and the bolts' looks, from the current step's and the bolt's specs (AttackView), rebuilt when the
## build's specs, the step or the charge change.
func _sync_looks(reader: WorldReader) -> void:
	var sig := (
		"%s|%s|%s|%s"
		% [
			reader.attack_digest(),
			reader.step_attack_id(),
			reader.swing_overcharged(),
			ElementLooks.energy_style,  # The robe's energy (The Fallen's violet)
		]
	)
	if sig == _sig:
		return
	_sig = sig
	var blade := AttackView.blade_look_of(reader)
	kit.set_look(blade["color"], 1.0, blade["width"], blade["trail"])
	actors.bolt_look = bolt_look(reader)


func _sync_burns(reader: WorldReader) -> void:
	if not burn_tint:
		return
	var now := {}
	var bosses := {}
	var frozen := {}
	for i in reader.burn_or_frozen_indices():  # Only the burning and the frozen, not every actor
		if WorldReader.is_boss_kind(reader.actor_kind(i)):
			bosses[reader.actor_id(i)] = true
		if reader.actor_frozen(i):
			frozen[reader.actor_id(i)] = true
			now[reader.actor_id(i)] = 1
		elif reader.burn_stacks(i) > 0:
			now[reader.actor_id(i)] = reader.burn_stacks(i)
	for id in now:
		if frozen.has(id):
			actors.set_tint(
				id, ItemLooks.status_color(&"frozen"), boss_tint(FROZEN_TINT, bosses.has(id))
			)
		else:
			actors.set_tint(
				id,
				ItemLooks.color(WorldReader.ITEM_EMBER_EDGE),
				boss_tint(burn_tint_energy(now[id]), bosses.has(id))
			)
	for id in _burning:
		if not now.has(id):
			actors.set_tint(id, Color.BLACK, 0.0)
	_burning = now


## A burning enemy's glow at `stacks` burn stacks: a light tint, capped at BURN_TINT_MAX.
static func burn_tint_energy(stacks: int) -> float:
	return minf(BURN_TINT_BASE + BURN_TINT_PER_STACK * stacks, BURN_TINT_MAX)


## A status glow's energy: a boss's is held to BOSS_TINT_ENERGY.
static func boss_tint(energy: float, boss: bool) -> float:
	return minf(energy, BOSS_TINT_ENERGY) if boss else energy


func _unshaded(c: Color, a: float) -> StandardMaterial3D:
	var m := _fx_template.duplicate() as StandardMaterial3D
	m.albedo_color = Color(c, a)
	return m


func _add_fx(n: MeshInstance3D, mat: StandardMaterial3D, grow: float) -> void:
	n.material_override = mat
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(n)
	_fx.append([n, mat, FX_FRAMES, mat.albedo_color.a, grow])


## Twin Arc's echo: the echoed step's own arc (the shape it hit with).
func _flash_arc(reader: WorldReader, angle: int, step: int, c: Color) -> void:
	var shape := reader.swing_shape(step)
	var n := MeshInstance3D.new()
	n.mesh = KitView.fan_mesh(shape[0], shape[2] + 0.2, shape[1], ArtLayers.has(ArtLayers.EFFECTS))
	n.position = SimPlane.to_3d(reader.player_pos(), 0.45)
	n.rotation = Vector3(0, SimPlane.yaw_of(angle), 0)
	_add_fx(n, _unshaded(c, 0.45), 0.0)


func _ring(at: Vector2, radius: float, c: Color) -> void:
	var n := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = radius - 0.12
	torus.outer_radius = radius
	n.mesh = torus
	n.position = SimPlane.to_3d(at, 0.15)
	n.scale = Vector3(0.4, 0.08, 0.4)
	_add_fx(n, _unshaded(c, 0.9), 0.6)


func _afterimage(at: Vector2, c: Color) -> void:
	var n := MeshInstance3D.new()
	n.mesh = _dash_arc
	n.position = SimPlane.to_3d(at)
	n.rotation.y = (at - _last_pos).angle()
	# Over the white dash trail every dash leaves (DashTrail draws at priority -1), so the cyan stays readable.
	var m := _unshaded(c, 0.5)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.render_priority = 1
	_add_fx(n, m, 0.0)


func fx_count() -> int:
	return _fx.size()


func _process(_delta: float) -> void:
	for k in range(_fx.size() - 1, -1, -1):
		var fx: Array = _fx[k]
		fx[2] -= 1
		var t := float(fx[2]) / FX_FRAMES
		(fx[1] as StandardMaterial3D).albedo_color.a = fx[3] * t
		if fx[4] > 0.0:
			var s: float = 1.0 - (1.0 - fx[4]) * t
			(fx[0] as Node3D).scale = Vector3(s, 0.08, s)
		if fx[2] <= 0:
			(fx[0] as Node).queue_free()
			_fx.remove_at(k)
