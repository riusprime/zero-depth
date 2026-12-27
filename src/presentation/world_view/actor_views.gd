class_name ActorViews
extends Node3D
## One node per live actor and projectile, keyed by entity id. Transforms are written right after each sim
## tick, and Godot's physics interpolation smooths them between ticks (PRESENTATION_CONTRACTS §2). The horde
## critters are CritterCrowd's, and the enemies of EnemyBatch.KINDS the batch's: their roots stay outside the tree.
const Heroes := preload("heroes/rigs.gd")
const Field := preload("actor_light.gd")
const BiomeFoes := preload("biome_foes/avatar.gd")
## A constant dark contact disc keeps pale biome outlines off the ground.
const CONTACT_COLOR := Color("#1A1A22")
const CUBE := 0.7
const BAR_W := 0.55
## Projectile nodes kept for reuse per look, at most this many idle (hordes fire hundreds a second).
const PROJECTILE_POOL_MAX := ShotViews.POOL_MAX
## Fallback cull radius for views built without a camera.
const ANIMATE_RADIUS_M := 24.0
## Radians of tilt at full Void pull speed.
const LEAN_RAD := 0.35
## Body colours under this saturation count as grey (stone, metal, bone) for the biome's enemy cast.
const GREY_SATURATION := 0.3
## The meta tint_greys leaves on a grey material it pulled toward a cast (role_glow skips it).
const CAST_GREY := &"cast_grey"
## A body material's rest emission without a role glow: [colour, energy] (flashable's dark white).
const NO_GLOW := [Color.WHITE, 0.0]
## Saturated enemy plates emit a fraction of their albedo so warm lighting
## does not erase role colours. Flashes and status tints take priority.
## See docs/roadmap/v0.8.0/evidence/N1_FIXES.md for the measured line-up.
const ROLE_GLOW := 0.45
## Extra albedo for the darker imported plates, preserving painted highlights.
const MODEL_LIFT := {
	WorldReader.KIND_SCRAP_HOUND: 1.45,
	WorldReader.KIND_ROCK_LURKER: 1.3,
	WorldReader.KIND_STONE_THROWER: 1.2,
	WorldReader.KIND_KILN_BEETLE: 1.15,
	WorldReader.KIND_CINDER_PRIEST: 1.6,
	WorldReader.KIND_WIRE_WEAVER: 1.2,
	WorldReader.KIND_GRAVITY_NODE: 1.2,
}

## The role glow's energy the views build with (ROLE_GLOW; the line-up shot script sweeps it, 0 = none).
static var role_glow_energy := ROLE_GLOW
## Whether the EnemyBatch.KINDS enemies are batched (no node of theirs in the tree); off, each has its node tree in
## the tree as before (the frame probe's before/after switch, --ab=no_batch).
static var batch_enemies := true

## The floor's lighting mood; with one, the hero carries a small warm light (StageKit.hero_light).
var hero_mood: BiomeMood
## The stage's world-space light projection, shared by the hero and the crowds.
var biome_style := &""
## One instance material per armor finish per floor, including merged rigs.
var _lit_plates := {}
## How many frames a hit flashes the actor white (PRESENTATION §6, starting value).
var flash_frames := 3
var outline_color := Color("#1A1A22")
## The look of new player bolts (ItemVisuals sets it from the items owned).
var bolt_look := {}
## The heat tier (HeatLooks.TIER_*) read each sync; a new player bolt takes its colour
## (HeatLooks.attack_color: the bolt's own below Hot, orange at Hot, red at Overclock) and keeps it while it flies.
var heat_tier := HeatLooks.TIER_COOL
## The floor's raised tops (floor 1's arrival altar, the final approach's, the Foundry's slabs); an actor over one
## is drawn on its top (RaisedGround.height_at), not sunk into it.
var grounds: Array[RaisedGround] = []
## Visual offsets for enemies held by a crane, keyed by actor ID.
var hoisted := {}
## The biome's cast on enemies (BiomeLook.enemy_tint): their grey and bone parts pulled toward its colour
## by its alpha (0: none). Red parts (the role-coloured parts, EnemyPalettes, all at or over
## GREY_SATURATION), rings and bars keep their colours, so identity never changes (PRESENTATION §3).
var enemy_tint := Color(0, 0, 0, 0)
## The damage chunks on the bars over enemies and the hero (one MultiMesh for all).
var bar_chunks: BarChunks
## The hero's robe and rune (a Wardrobe.look dictionary; {}: Cream, no rune), set before the hero shows.
var hero_look := {}
var hero_rig: GDScript = Heroes.Keeper
## Updated by WorldViewRoot each tick.
var cull: ScreenCull
## The enemy VAT pilot: the crowd drawing the VatCrowd.KINDS enemies while ViewPrefs.enemy_vat is on
## (null until the first).
var vat_crowd: VatCrowd
## The EnemyBatch.KINDS enemies the VAT crowd draws, with no node of theirs in the tree: their discs, rings, dazed
## rings, bars and blobs as instances written once a frame (null until the first).
var batch: EnemyBatch
## This view's own batching switch (null: the shared batch_enemies; the probe's twin sets false).
var batching: Variant = null
## The plain shots (ShotViews: their nodes hang under this view).
var shots := ShotViews.new(self)
## CritterCrowd batches without nodes. Flash, hold_flash and set_tint address critters by id.
var critters: CritterCrowd
## The disc, rings and bar every actor wears, shared per size and colour (a spawn builds none of them).
var elites := preload("res://src/presentation/world_view/elite_reserve.gd").new()
var bosses := BossAvatars.new()
var shared_parts := ActorParts.new()
var _actors := {}
var _flash := {}
## Frame seconds an actor's flash is held lit and uncounted, by id.
var _flash_hold := {}
## A steady glow per actor id (e.g. burning), shown when not flashing: [color, energy].
var _tint := {}
## The red rim every enemy wears for a moment when the danger tier rises (the hero never does).
var _rise := TierRiseFlash.new()
## The glow state last written to each actor's body materials, by id ([true] lit, [false] rest, or
## [false, colour, energy] a tint), so an unchanged one is not written again every tick (a burning horde's ~10
## materials each, every tick).
var _shown := {}
## Whether each enemy model was animating at the last sync (the hysteresis's state), by id.
var _anim_on := {}
## Each actor node's parts, read once from its metas (get_meta every sync was most of actors.update), by
## id: [facing, bar (null for a batched enemy), elite bar or null, dazed or null, hero avatar or null, enemy avatar or
## null, is a boss, the yaw last written (INF: write it), the blob shadow or null, batched (EnemyBatch draws it)].
var _parts := {}
## The switches' values the actors were built with (a flip rebuilds them).
var _vat_on := ViewPrefs.enemy_vat
var _batch_on := batch_enemies
## The Siege Engine's ammo cart's actor id (-1 none): a warden body in the sim, drawn as a cart by SiegeCartViews.
var _cart_id := -1


func _init() -> void:
	add_child(elites)


## Only build the model here. The first sync supplies position and animation.
func prepare_hero(reader: WorldReader) -> void:
	if reader.actor_count() == 0 or reader.actor_kind(0) != WorldReader.KIND_PLAYER:
		return
	var id := reader.actor_id(0)
	if _actors.has(id):
		return
	var reed := DuelistAvatar.wears(reader, hero_look)
	var hero := _make_actor(WorldReader.KIND_PLAYER, true, reader.actor_radius(0), id, reed)
	_actors[id] = hero
	add_child(hero)


func sync(reader: WorldReader) -> void:
	heat_tier = reader.heat_tier()
	if _rise.note(reader.tier()):
		_refresh_rise()
	var batch_now := batch_enemies if batching == null else bool(batching)
	if _vat_on != ViewPrefs.enemy_vat or _batch_on != batch_now:  # A dev or probe switch flipped
		_vat_on = ViewPrefs.enemy_vat  # (those kinds are built again)
		_batch_on = batch_now
		_rebuild_vat_kinds()
	if bar_chunks == null:
		bar_chunks = BarChunks.new(BAR_W)
		add_child(bar_chunks)
	var alive := {}
	var hero := reader.player_pos()
	var leans := reader.void_leans()  # Empty unless a Void shot pulls someone
	var latched := reader as LatchedReader  # v0.10.5 W3-Q8
	var multi := latched != null and latched.has_previous_tick()
	var crowd := _critters()
	crowd.hoisted = hoisted
	var flat := not grounds.any(func(g: RaisedGround) -> bool: return g.has_surface())
	var prepared := PackedInt32Array()
	var batch_was := batch
	_cart_id = int(reader.boss_siege().get("cart", {}).get("id", -1)) if reader.any_boss() else -1
	# The same read-only columns the critter and enemy batches use.
	var ids := reader.actor_ids_column()
	var kinds := reader.actor_kinds_column()
	var xs := reader.actor_pos_x_column()
	var ys := reader.actor_pos_y_column()
	var cols := [
		reader.actor_facing_column(),
		reader.actor_state_column(),
		reader.actor_hp_column(),
		reader.actor_max_hp_column(),
		reader.any_egg(),
		reader.tick(),
	]
	if batch != null and batch.can_prepare_rows(cols[4]):
		var struck: Dictionary = latched._struck if latched != null else {}
		prepared = batch.avatars.prepare_rows(
			batch, [ids, xs, ys, cols[1], cols[2], cols[3], struck], cols[5], leans
		)
	for i in ids.size():
		var id := ids[i]
		alive[id] = true
		if CritterCrowd.takes(kinds[i]):  # The crowd draws it (below)
			continue
		var node: Node3D = _actors.get(id)
		var fresh := node == null
		var at := Vector2(xs[i], ys[i])
		var pos := Vector3(at.x, 0, -at.y) if flat else _grounded(at)
		if not hoisted.is_empty():
			pos.y += hoisted.get(id, 0.0)
		if fresh:
			var t_sp := PerfMarks.start()
			var is_hero := reader.actor_team(i) == 0
			var duelist := is_hero and DuelistAvatar.wears(reader, hero_look)
			node = _make_actor(kinds[i], is_hero, reader.actor_radius(i), id, duelist)
			_actors[id] = node
			if node.has_meta(&"batched"):  # No node of it in the tree: the batch draws it
				var heights := Vector2(node.get_meta(&"bar_y"), node.get_meta(&"dazed_y", -1.0))
				var blob := ViewPrefs.enemy_shadows == "blob"
				var av: AvatarBase = node.get_meta(&"enemy_avatar")
				_batch().add(id, node, av, pos, reader.actor_radius(i), heights, blob)
			else:
				add_child(node)
			if node.has_meta(&"elite"):  # Its own framed bar with its name (EliteBar)
				elites.add_bar(node, tr(reader.elite_name_key(i)))
			if reader.actor_team(i) != 0 and not BiomeFoes.MODELS.has(kinds[i]):  # Baked colours
				tint_greys(node, VariantLooks.cast(kinds[i], enemy_tint))  # A variant's own
				lift_model(node, WorldReader.body_kind(kinds[i]))  # v0.11.0 F2
				role_glow(node, WorldReader.body_kind(kinds[i]), role_glow_energy)  # v0.8.0 N1
			if PerfMarks.on:
				PerfMarks.add(StringName("actors.spawn.kind_%d" % kinds[i]), t_sp)
			PerfMarks.add(&"actors.spawn", t_sp)  # Building new actors' nodes (a horde's top-up)
		var parts := _parts_of(node, id)
		var t_up := PerfMarks.start()
		if parts[9]:
			var slot := -1 if prepared.is_empty() else prepared[i]
			if slot >= 0:
				batch._y0[slot] = batch._y1[slot]
				batch._y1[slot] = pos.y
			if not fresh and (slot < 0 or batch.has_anchor(id)):
				var b: Variant = (
					latched.actor_pos_before(i) if multi and batch.has_anchor(id) else null
				)
				batch.place(id, pos, null if b == null else _grounded(b), slot >= 0)
			if node.position != pos:
				node.position = pos
			batch.update(id, reader, i, parts, cols, at, slot)
		else:
			if multi and not fresh and node.is_physics_interpolated_and_enabled():
				var t_tb := PerfMarks.start()
				_start_from_tick_before(node, latched.actor_pos_before(i))
				PerfMarks.add(&"actors.tick_before", t_tb)
			if node.position != pos:
				node.position = pos
			_update_actor(node, reader, i, parts)
			VariantLooks.show_crust(node, reader, i)  # v0.11.0 O13a
		PerfMarks.add(&"actors.update", t_up)
		if not leans.is_empty() and leans.has(id):
			_lean(node, leans[id])
			parts[7] = INF  # the lean turned the facing's basis: the yaw is written again next sync
			if parts[9]:  # (the batch reads the leaned facing whole from now on)
				batch.facing_leaned(id)
		if parts[5] != null:  # Off-screen crowds don't animate
			var t_an := PerfMarks.start()
			_animate_if_seen(node, id, at, hero, parts[9], parts[5])
			PerfMarks.add(&"actors.animate", t_an)
		if fresh and not parts[9]:
			node.reset_physics_interpolation()
	if batch != null:  # The batched avatars' syncs, applied in one call
		batch.flush_avatars()
	if batch != null and batch != batch_was:  # Made this sync: it first runs next frame, so draw this one now
		batch.write_furniture()
	# Equal counts after adding all live actors mean there were no removals.
	var t_cc := PerfMarks.start()
	crowd.grounds = grounds
	var critters_gone := crowd.sync(reader, latched)
	PerfMarks.add(&"actors.critters", t_cc)
	if critters_gone > 0 or _actors.size() + crowd.count() != alive.size():
		var t_dr := PerfMarks.start()
		_drop_missing(_actors, alive)
		PerfMarks.add(&"actors.drop", t_dr)
		bar_chunks.keep_only(alive)
		# A removed actor's flash and glow go with it (bounded).
		for d: Dictionary in [_flash, _flash_hold, _shown, _anim_on, _parts]:
			for id in d.keys():
				if not alive.has(id):
					d.erase(id)
	elif bar_chunks.trail_count() > alive.size():
		bar_chunks.keep_only(alive)
	for id in _tint.keys():  # (set_tint may name an id with no node: walked whenever a glow is held)
		if not alive.has(id):
			_tint.erase(id)
	shots.sync(reader)


## The hero and the enemies judder under 60 fps: the views sync once a frame, so on a frame that
## ran two ticks or more the physics interpolation's previous place was the last sync's, two ticks or more back: the
## node was drawn a tick or more behind, then caught up on the next frame. Its previous place is set to the tick
## before the latest (`before`, LatchedReader.actor_pos_before), so it is drawn between the last two ticks as on a
## one-tick frame. Nothing when `before` is null (a one-tick frame: the last sync's place is that tick's) or is where
## the node already stands (the ticks already made that its previous place: a still actor costs nothing).
func _start_from_tick_before(node: Node3D, before: Variant) -> void:
	if before == null:
		return
	var b := _grounded(before as Vector2)
	if node.position.is_equal_approx(b):
		return
	node.position = b
	node.reset_physics_interpolation()


## A sim place in the view, on an altar's stone where one is under it.
func _grounded(at: Vector2) -> Vector3:
	var p := SimPlane.to_3d(at)
	for g in grounds:
		p.y = maxf(p.y, g.height_at(p))
	return p


## ScreenCull applies the same hysteresis to animation and interpolation.
## When an enemy returns, catch up the pose and reset interpolation to avoid
## a slide from its last visible position. EnemyBatch handles its own rows.
func _animate_if_seen(
	node: Node3D, id: int, pos: Vector2, hero: Vector2, batched: bool = false, avatar: Node = null
) -> void:
	if avatar == null:  # (the caller passes the one its parts hold)
		avatar = node.get_meta(&"enemy_avatar") as Node
	var was: bool = _anim_on.get(id, false)
	var on := false
	if cull != null and cull.active:
		on = cull.keeps(SimPlane.to_3d(pos), ScreenCull.AVATAR_RADIUS_M, was)
	else:
		on = (pos - hero).length() <= ANIMATE_RADIUS_M
	var first := not _anim_on.has(id)
	if not first and was == on:
		return
	_anim_on[id] = on
	if batched:  # (the batch steps it: its own switch and the native rows')
		batch.set_processing(id, on)
		batch.set_interpolated(id, on)
	else:  # Physics interpolation only where it could show
		if avatar is EliteAvatar:
			elites.animate(avatar, on)
		else:
			avatar.set_process(on)
		node.physics_interpolation_mode = (
			Node.PHYSICS_INTERPOLATION_MODE_INHERIT if on else Node.PHYSICS_INTERPOLATION_MODE_OFF
		)
		if on:
			node.reset_physics_interpolation()
	if on and not was and batched:
		batch.warm(id)
	elif on and not was and avatar.has_method(&"advance"):
		for k in 4:
			avatar.call(&"advance", 0.05)


## Tilts the body (its facing node, turned this frame by _update_actor) toward the Void's pull `step` (m a
## tick): LEAN_RAD at the top speed (1 m/s), less as it weakens.
func _lean(node: Node3D, step: Vector2) -> void:
	var d3 := SimPlane.to_3d(step)
	var axis := Vector3.UP.cross(d3)
	if axis.length_squared() <= 0.0:
		return
	var facing: Node3D = node.get_meta(&"facing")
	var amt := clampf(step.length() * SimTick.TICKS_PER_SECOND, 0.0, 1.0) * LEAN_RAD
	facing.basis = Basis(axis.normalized(), amt) * facing.basis


## Re-applies the mood to the hero's carried light (the dev panel's lighting page).
func retune_hero_light(mood: BiomeMood) -> void:
	hero_mood = mood
	for n in find_children("HeroLight", "OmniLight3D", true, false):
		var fresh := StageKit.hero_light(mood)
		if fresh == null:
			(n as OmniLight3D).light_energy = 0.0
			continue
		var l := n as OmniLight3D
		l.light_color = fresh.light_color
		l.light_energy = fresh.light_energy
		l.omni_range = fresh.omni_range
		fresh.free()


## Actor `id`'s root: its node in the tree, or for a batched enemy (EnemyBatch) its root outside the tree, which
## still holds its facing, avatar and metas (HitFeel, HitStop and the tests read them).
func actor_node(id: int) -> Node3D:
	return _actors.get(id)


## A node in the tree at actor `id`'s place for what hangs from it (status marks): its own root, or a batched enemy's
## anchor (EnemyBatch.anchor, made the first time).
func anchor_node(id: int) -> Node3D:
	if batch != null and batch.has(id):
		return batch.anchor(id)
	return _actors.get(id)


## The actors drawn as their own node (the hero, the bosses, the enemies the batch does not draw; the perf log's count).
func node_count() -> int:
	return _actors.size()


## The enemies drawn with no node in the tree (EnemyBatch; the probe's count).
func batched_count() -> int:
	return batch.ids().size() if batch != null else 0


## Whether actor `id` is drawn (its own node, or a critter in the crowd).
func draws(id: int) -> bool:
	return _actors.has(id) or _is_critter_id(id)


func _is_critter_id(id: int) -> bool:
	return critters != null and critters.has(id)


## The critter crowd (made with the first sync), on the floor's look.
func _critters() -> CritterCrowd:
	if critters == null:
		critters = CritterCrowd.new()
		critters.biome_style = biome_style
		add_child(critters)
	critters.enemy_tint = enemy_tint  # (a kind's look is set by its first critter)
	critters.role_glow = role_glow_energy
	critters.outline = outline_color
	return critters


func projectile_node(id: int) -> Node3D:
	return shots.node(id)


## Flashes an actor white for a few frames (`frames` > 0: that many instead, e.g. a longer flash on a finisher).
func flash(id: int, frames: int = 0) -> void:
	if _actors.has(id) or _is_critter_id(id):
		var lit := _flash.has(id)
		_flash[id] = maxi(frames if frames > 0 else flash_frames, _flash.get(id, 0))
		if not lit:  # Already flashing, only its frames grow (the materials are lit already)
			_set_flash(_actors.get(id), true, id)


func is_flashing(id: int) -> bool:
	return _flash.has(id)


## Holds actor `id`'s flash (lit, its frames not counted down) for `seconds` of frame time.
func hold_flash(id: int, seconds: float) -> void:
	if _flash.has(id):
		_flash_hold[id] = maxf(seconds, float(_flash_hold.get(id, 0.0)))


func flash_held(id: int) -> bool:
	return _flash_hold.has(id)


func _process(delta: float) -> void:
	elites.advance(delta)
	if _rise.advance(delta):
		_refresh_rise()
	for id in _flash.keys():
		if _flash_hold.has(id):
			_flash_hold[id] = float(_flash_hold[id]) - delta
			if float(_flash_hold[id]) > 0.0:
				continue
			_flash_hold.erase(id)
		_flash[id] -= 1
		if _flash[id] <= 0:
			_flash.erase(id)
			if _actors.has(id) or _is_critter_id(id):
				_set_flash(_actors.get(id), false, id)


## A steady glow on an actor (energy 0 clears it); a hit flash still wins while it lasts.
func set_tint(id: int, c: Color, energy: float) -> void:
	if energy <= 0.0:
		_tint.erase(id)
	else:
		var was: Array = _tint.get(id, [])
		if was.is_empty() or was[0] != c or was[1] != energy:  # Kept when unchanged
			_tint[id] = [c, energy]
	if (_actors.has(id) or _is_critter_id(id)) and not _flash.has(id):
		_set_flash(_actors.get(id), false, id)


## The glow actor `id` wears now: the tier rise's red on an enemy while it lasts, else its own (burning, frozen).
func _tint_of(id: int, node: Node3D) -> Array:
	if _rise.active() and not (node != null and node.has_meta(&"avatar")):
		return _rise.tint(ViewPrefs.reduced_motion)
	return _tint.get(id, [])


## Writes the rise's start or end to every enemy not mid-flash.
func _refresh_rise() -> void:
	var ids: Array = _actors.keys()
	if critters != null:
		ids.append_array(critters.ids())
	for id: int in ids:
		if not _flash.has(id):
			_set_flash(_actors.get(id), false, id)


## Only the emission colour and energy change here, never emission_enabled or another feature flag: those pick the
## material's shader, and switching it compiles a new shader variant (and frees it again when no material uses
## it), which stalled the frame on every hit (docs/roadmap/v0.2.0/evidence/DAMAGE_LAG.md). Flashable materials
## are built with emission on at energy 0 (flashable()).
## An actor's materials are written only when its glow state changes (_shown), whatever writes them.
func _set_flash(node: Node3D, on: bool, id: int = -1) -> void:
	var tint: Array = _tint_of(id, node)
	if id >= 0:
		var was: Array = _shown.get(id, [])
		if on:
			if was.size() == 1 and was[0]:
				return
			_shown[id] = [true]
		elif tint.is_empty():
			if was.size() == 1 and not was[0]:
				return
			_shown[id] = [false]
		else:
			if was.size() == 3 and was[1] == tint[0] and was[2] == tint[1]:
				return
			_shown[id] = [false, tint[0], tint[1]]
	if node == null:  # A critter (no node): its crowd instance takes the same hit look
		if critters != null:
			critters.set_hit(
				id,
				EnemyLooks.hit_value(
					on or not tint.is_empty(),
					Color.WHITE if on else (tint[0] if not tint.is_empty() else Color.WHITE),
					1.6 if on else (float(tint[1]) if not tint.is_empty() else 0.0)
				),
				on  # A hit also flinches it (a critter on the owner's model)
			)
		return
	for m: StandardMaterial3D in node.get_meta(&"mats", []):
		var rest: Array = tint if not tint.is_empty() else m.get_meta(&"rest", NO_GLOW)  # The role glow
		m.emission = Color.WHITE if on else rest[0]
		m.emission_energy_multiplier = 1.6 if on else rest[1]
	if node.has_meta(&"avatar"):
		var hero := node.get_meta(&"avatar") as PlayerAvatar
		if hero != null and hero.field != null:
			hero.field.set_hit(EnemyLooks.hit_value(
				on or not tint.is_empty(),
				Color.WHITE if on or tint.is_empty() else tint[0],
				1.6 if on or tint.is_empty() else float(tint[1])
			))
	if node.has_meta(&"hit_look"):  # An avatar on shared materials takes it per piece
		(node.get_meta(&"hit_look") as AvatarBase).show_hit(
			on or not tint.is_empty(),
			Color.WHITE if on else (tint[0] if not tint.is_empty() else Color.WHITE),
			1.6 if on else (float(tint[1]) if not tint.is_empty() else 0.0)
		)


## Actor `id`'s parts (_parts), read from its node's metas the first time.
func _parts_of(node: Node3D, id: int) -> Array:
	if _parts.has(id):
		return _parts[id]
	var parts := [
		node.get_meta(&"facing"),
		_meta_or_null(node, &"bar"),
		_meta_or_null(node, &"elite_bar"),
		_meta_or_null(node, &"dazed"),
		_meta_or_null(node, &"avatar"),
		_meta_or_null(node, &"enemy_avatar"),
		node.has_meta(&"boss"),
		INF,
		_meta_or_null(node, &"blob"),
		node.has_meta(&"batched"),
	]
	_parts[id] = parts
	return parts


func _update_actor(node: Node3D, reader: WorldReader, i: int, parts: Array = []) -> void:
	if parts.is_empty():
		parts = _parts_of(node, reader.actor_id(i))
	var facing: Node3D = parts[0]
	var yaw := SimPlane.yaw_of(reader.actor_facing(i))
	if yaw != parts[7]:  # Write only what changed
		facing.rotation = Vector3(0, yaw, 0)
		parts[7] = yaw
	var spawning := reader.actor_spawning(i)
	var enemy_avatar: Object = parts[5]
	# Enemy models play their own rise-in while spawning; the others stay hidden until they arrive.
	var show_facing := not spawning or enemy_avatar != null
	if facing.visible != show_facing:  # Write only what changed
		facing.visible = show_facing
	if parts[6] and node.has_meta(&"burrow_rim"):
		var under := reader.boss_hidden(i)
		if under != bool(node.get_meta(&"submerged",false)):
			node.set_meta(&"submerged",under)
			var rim := node.get_meta(&"burrow_rim") as MeshInstance3D
			rim.set_instance_shader_parameter(&"submerged",1.0 if under else 0.0)
	# An enemy's bar shows once it is hurt (a crowd at full health draws none); the hero's always.
	var bar: Node3D = parts[1]
	var hp := reader.actor_hp(i)
	var max_hp := reader.actor_max_hp(i)
	var hero := reader.actor_team(i) == 0
	var show_bar: bool = (
		parts[2] == null and not spawning and not parts[6] and (hp < max_hp or hero)
	)
	if bar.visible != show_bar:
		bar.visible = show_bar
	if parts[2] != null:  # The elite's bar shows while it is out (gone while it has vanished)
		var eb := parts[2] as EliteBar
		var vanished := reader.elite_vanished(i)
		var feet := node.get_meta(&"elite_feet") as Node3D
		if feet.visible == vanished:
			feet.visible = not vanished
		var show_elite := not spawning and not vanished
		if eb.visible != show_elite:
			eb.visible = show_elite
		eb.set_fraction(float(hp) / maxf(1.0, max_hp))
	if bar.visible:  # Its chunk and refill (BarChunks scales the bar to the trail's fill)
		var frac := clampf(float(hp) / maxf(1.0, max_hp), 0.0, 1.0)
		bar_chunks.feed(reader.actor_id(i), bar, frac, hero)
	if parts[3] != null:
		var dz := parts[3] as Node3D
		var recovering := reader.actor_recovering(i)
		if dz.visible != recovering:
			dz.visible = recovering
	if reader.actor_egg_permille(i) >= 0 or reader.actor_id(i) == _cart_id:  # An egg, the cart: drawn elsewhere
		facing.visible = false
		bar.visible = false
	if parts[4] != null:
		var t_pa := PerfMarks.start()
		(parts[4] as PlayerAvatar).sync(reader)
		PerfMarks.add(&"actors.hero_sync", t_pa)
	# Enemy models: each kind's own node, animated in frame time from the sim state.
	if enemy_avatar != null:
		var t_en := PerfMarks.start()
		enemy_avatar.call(&"sync", reader, i)
		PerfMarks.add(&"actors.enemy_sync", t_en)
	if parts[8] != null:  # The blob goes with the body (an egg, a vanished elite)
		var blob := parts[8] as Node3D
		var shown := facing.visible and (enemy_avatar == null or (enemy_avatar as Node3D).visible)
		if blob.visible != shown:
			blob.visible = shown


## Drops every actor node of a VatCrowd kind (marked "vat_kind"), so the next sync builds each again
## with the switch's new value (in the same sync: they are missing from _actors).
func _rebuild_vat_kinds() -> void:
	for id: int in _actors.keys():
		var node: Node3D = _actors[id]
		if not node.has_meta(&"vat_kind"):
			continue
		_actors.erase(id)
		if batch != null:
			batch.release(id, false)
		EnemyBatch.let_go(node)  # (a batched root is in no tree: freed now, not left an orphan)
		for d: Dictionary in [_flash, _flash_hold, _shown, _anim_on, _parts]:
			d.erase(id)


## The VAT crowd (made with the first VAT enemy).
func _vat_crowd() -> VatCrowd:
	if vat_crowd == null:
		vat_crowd = VatCrowd.new()
		vat_crowd.biome_style = biome_style
		add_child(vat_crowd)
	vat_crowd.batch = batch
	return vat_crowd


## The enemy batch (made with the first batched enemy), after the bar chunks so it reads their fill this frame.
func _batch() -> EnemyBatch:
	if batch == null:
		batch = EnemyBatch.new()
		batch.views = self
		add_child(batch)
		bar_chunks.locate = batch.bar_point
		bar_chunks.fill_to = batch.set_fill
		if vat_crowd != null:
			vat_crowd.batch = batch
	return batch


## Whether a new actor of kind `p_kind` is batched: an enemy of EnemyBatch.KINDS whose body the VAT crowd draws (a
## biome variant's is its base's: the Rubble Warden's avatar is the Warden's), while batching is on.
func _batches(p_kind: int, is_player: bool) -> bool:
	var on := batch_enemies if batching == null else bool(batching)
	return (
		on
		and not is_player
		and ViewPrefs.enemy_vat
		and EnemyBatch.takes(p_kind)
		and VatCrowd.supports(WorldReader.body_kind(p_kind))
	)


## Idle projectile nodes waiting for reuse (tests).
func pooled_projectiles() -> int:
	return shots.pooled()


func _drop_missing(nodes: Dictionary, alive: Dictionary) -> void:
	for id in nodes.keys():
		if not alive.has(id):
			var node: Node3D = nodes[id]
			nodes.erase(id)
			if batch != null and batch.has(id):
				batch.drop(id, node)
				continue
			if node.has_meta(&"blob"):  # A falling body's blob goes at once
				(node.get_meta(&"blob") as Node3D).visible = false
			# A boss whose body falls when it dies keeps drawing its fall a moment, then goes.
			# (has_meta first: get_meta with a null default still reports a missing key, e.g. for a dummy)
			var boss: Variant = (
				node.get_meta(&"enemy_avatar") if node.has_meta(&"enemy_avatar") else null
			)
			if boss is BossAvatar and is_inside_tree() and (boss as BossAvatar).die():
				(boss as Node).set_process(true)
				get_tree().create_timer(BossAvatar.DEATH_SECONDS).timeout.connect(node.queue_free)
			elif boss is EliteAvatar and is_inside_tree() and (boss as EliteAvatar).die():
				elites.animate(boss, true)
				for m: StringName in [&"bar", &"elite_bar"]:
					if node.has_meta(m):
						(node.get_meta(m) as Node3D).visible = false
				get_tree().create_timer(EliteAvatar.DEATH_SECONDS).timeout.connect(
					elites.retire.bind(node, boss)
				)
			elif boss is RockLurkerAvatar and is_inside_tree() and (boss as RockLurkerAvatar).die():
				(boss as RockLurkerAvatar).fall(node)  # It collapses back into a rock
			elif boss is AvatarBase and boss.has_method(&"die") and is_inside_tree() and boss.die():
				# An owner's model falls a moment (any with a die()), its bar gone.
				(boss as Node).set_process(true)
				if node.has_meta(&"bar"):
					(node.get_meta(&"bar") as Node3D).visible = false
				get_tree().create_timer(boss.DEATH_SECONDS).timeout.connect(node.queue_free)
			else:
				node.queue_free()


## Pulls an actor's grey and bone body materials (saturation under GREY_SATURATION, untextured) toward
## `tint` by its alpha. Each avatar builds its own materials, so no other actor or biome is touched.
## A pulled grey is marked (CAST_GREY): a strong cast (a biome version's own colour) can leave it saturated enough to
## pass for a role plate, and role_glow would then light it all over in flat colour (a textured base's white
## multiplier glowed lavender on the Dim Needle's legs and underside).
static func tint_greys(node: Node3D, tint: Color) -> void:
	if tint.a <= 0.0:
		return
	for m: StandardMaterial3D in node.get_meta(&"mats", []):
		if m.albedo_texture != null and not m.has_meta(&"enemy_tex"):
			continue
		if m.albedo_color.s < GREY_SATURATION:
			m.set_meta(CAST_GREY, true)
		m.albedo_color = grey_tinted(m.albedo_color, tint)


## A body colour under the biome's cast (tint_greys' rule: a grey, under GREY_SATURATION, is pulled toward
## `tint` by its alpha; any other colour, or no cast, comes back as it was). HordeAvatar picks its shared materials
## with it.
static func grey_tinted(c: Color, tint: Color) -> Color:
	if tint.a <= 0.0 or c.s >= GREY_SATURATION:
		return c
	var cold := Color(tint.r, tint.g, tint.b) * maxf(c.get_luminance() * 1.6, 0.25)
	return Color(c.lerp(cold, tint.a), c.a)


## Whether a body colour takes the role glow (role_glow's rule: saturation at or over GREY_SATURATION).
static func role_glows(c: Color) -> bool:
	return c.s >= GREY_SATURATION


## The textured plates of a kind in MODEL_LIFT take its albedo multiplier.
static func lift_model(node: Node3D, kind: int) -> void:
	var k: float = MODEL_LIFT.get(kind, 1.0)
	if k == 1.0:
		return
	for m: StandardMaterial3D in node.get_meta(&"mats", []):
		if m.has_meta(&"enemy_tex"):
			m.albedo_color = Color(m.albedo_color * k, m.albedo_color.a)


## A normal kind's role-coloured materials glow `energy` of their own colour (ROLE_GLOW) at rest;
## the rest state is kept on the material (meta "rest") for the flash to come back to. Kinds outside EnemyPalettes
## (bosses, the hero) and grey or textured materials keep none.
static func role_glow(node: Node3D, kind: int, energy: float) -> void:
	if energy <= 0.0 or not EnemyPalettes.KIND_IDS.has(kind):
		return
	for m: StandardMaterial3D in node.get_meta(&"mats", []):
		if (
			(m.albedo_texture != null and not m.has_meta(&"enemy_tex"))
			or m.has_meta(CAST_GREY)
			or not role_glows(m.albedo_color)
		):
			continue
		var c := Color(m.albedo_color, 1.0)
		m.emission = c
		m.emission_energy_multiplier = energy
		m.set_meta(&"rest", [c, energy])


## Makes a body material ready for the hit flash and tints: emission on, dark (energy 0), so a flash changes
## only shader parameters and never the shader (see _set_flash).
static func flashable(m: StandardMaterial3D) -> StandardMaterial3D:
	m.emission_enabled = true
	m.emission = Color.WHITE
	m.emission_energy_multiplier = 0.0
	return m


func _body_material(c: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = c
	mat.roughness = 1.0
	return flashable(mat)


## A box body piece: size, centre offset from the actor's feet (in the facing frame).
func _piece(parent: Node3D, size: Vector3, at: Vector3, c: Color, _team_c: Color) -> void:
	var body := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	body.mesh = box
	body.material_override = _body_material(c)
	body.position = at
	parent.add_child(body)
	var root := parent.get_parent()
	var mats: Array = root.get_meta(&"mats", [])
	mats.append(body.material_override)
	root.set_meta(&"mats", mats)


## Actor `id`'s view (id >= 0 from the sync: a batched kind's is built for the batch, with no disc, ring, dazed ring,
## bar or blob node, its root never added to the tree).
func _make_actor(p_kind: int, is_player: bool, radius: float, id := -1, reed := false) -> Node3D:
	var kind := WorldReader.body_kind(p_kind)
	var batched := id >= 0 and _batches(p_kind, is_player)
	var root := Node3D.new()
	var body_color := ThemePalette.color(&"player_body" if is_player else &"enemy_body")
	var team_color := ThemePalette.color(&"player_core" if is_player else &"enemy_body")
	# Critters skip the contact disc and team ring to save two draws per body.
	if EliteAvatar.is_elite_kind(kind):
		var feet := Node3D.new()
		feet.name = "EliteFootprint"
		root.add_child(feet)
		root.set_meta(&"elite_feet",feet)
		shared_parts.add_rings(feet, radius, team_color, CONTACT_COLOR)
	elif not CritterBodies.is_critter(kind) and not batched:
		var rim := shared_parts.add_rings(root, radius, team_color, CONTACT_COLOR)
		if kind == WorldReader.KIND_BROOD_MOTHER and not shared_parts.footlight:
			root.set_meta(&"burrow_rim",rim)
	# The body turns with the actor's facing (+X is the front).
	var facing := Node3D.new()
	root.add_child(facing)
	root.set_meta(&"facing", facing)
	var height := CUBE
	match kind:
		_ when BiomeFoes.MODELS.has(kind):
			height = BiomeFoes.new().attach(self, root, facing, kind)
		WorldReader.KIND_CHARGER:
			var avatar := ChargerAvatar.new()
			avatar.enemy_tint = VariantLooks.cast(p_kind, enemy_tint)  # A variant: its own colours and cast
			avatar.look_kind = p_kind  # A biome variant wears its biome's colours (EnemyPalettes.VERSIONS)
			avatar.role_glow = role_glow_energy
			if VatCrowd.supports(p_kind):  # Drawn by the VAT crowd while the switch is on
				avatar.vat = ViewPrefs.enemy_vat
				root.set_meta(&"vat_kind", true)
			avatar.setup()
			root.set_meta(&"hit_look", avatar)
			facing.add_child(avatar)
			root.set_meta(&"enemy_avatar", avatar)
			root.set_meta(&"mats", avatar.body_materials.duplicate())
			height = ChargerAvatar.HEIGHT
			if batched:
				root.set_meta(&"dazed_y", height + 0.35)
			else:
				root.set_meta(&"dazed", shared_parts.add_dazed(root, height + 0.35))
		WorldReader.KIND_WARDEN:  # The owner's model, animated in code, on VAT
			height = WardenAvatar.attach(self, root, facing, p_kind)
		WorldReader.KIND_NEEDLE:  # The owner's model, animated in code, on VAT
			height = NeedleAvatar.attach(self, root, facing, p_kind)
		WorldReader.KIND_SNIPER:  # The owner's model, animated in code, on VAT
			height = SniperAvatar.attach(self, root, facing, p_kind)
		WorldReader.KIND_ARC_CASTER:  # The owner's model, animated in code, on VAT
			height = ArcCasterAvatar.attach(self, root, facing)
		WorldReader.KIND_BOMB_DRONE:  # The owner's model, hovering, animated in code, on VAT
			height = BombDroneAvatar.attach(self, root, facing, p_kind)
		WorldReader.KIND_LENS_DRONE:
			# The Hive Lens's drones: drawn hovering, their shadow where the sim has them.
			var lens := LensDroneAvatar.new()
			_solo_vat(root, lens, p_kind)  # v0.11.0 S4
			lens.setup()
			facing.add_child(lens)
			height = LensDroneAvatar.HEIGHT
			root.set_meta(&"enemy_avatar", lens)
			root.set_meta(&"mats", lens.body_materials.duplicate())
		WorldReader.KIND_SCRAP_HOUND:  # The owner's model, animated in code, on VAT
			height = ScrapHoundAvatar.attach(self, root, facing)
		WorldReader.KIND_ROCK_LURKER:  # The owner's model, animated (RockLurkerAvatar)
			height = RockLurkerAvatar.attach(root, facing, _solo_vat)
		WorldReader.KIND_STONE_THROWER:  # The owner's model, posed in code, on the VAT crowd
			height = StoneThrowerAvatar.attach(self, root, facing, p_kind)
		WorldReader.KIND_CINDER_PRIEST:  # The owner's model, animated in code
			height = CinderPriestAvatar.attach(self, root, facing, p_kind)
		WorldReader.KIND_KILN_BEETLE:  # The owner's model, animated in code, on VAT
			height = KilnBeetleAvatar.attach(self, root, facing)
		WorldReader.KIND_FROST_SPITTER:  # The owner's model, animated in code, on VAT
			height = FrostSpitterAvatar.attach(self, root, facing)
		WorldReader.KIND_WIRE_WEAVER:  # The owner's model, animated in code, on VAT
			height = WireWeaverAvatar.attach(self, root, facing)
		WorldReader.KIND_GLACIER_TURTLE:  # The owner's model, animated in code, on VAT
			height = GlacierTurtleAvatar.attach(self, root, facing)
		WorldReader.KIND_GRAVITY_NODE:  # The owner's model, animated in code, on VAT
			height = GravityNodeAvatar.attach(self, root, facing)
		WorldReader.KIND_HATCHLING:  # The Brood Mother's hatchling: the owner's model, on the Charger's state
			height = HatchlingAvatar.attach(self, root, facing)
		_ when WorldReader.is_boss_kind(kind):
			# The bosses: their own models; their HP shows in the HUD's boss bar, not over them.
			var boss := bosses.take(kind)
			if ArtLayers.has(ArtLayers.ACTORS):
				Field.apply(boss.glow_overlay, biome_style)
			facing.add_child(boss)
			height = 2.6 * BossModels.SIZE_SCALE
			root.set_meta(&"enemy_avatar", boss)
			root.set_meta(&"boss", true)
			root.set_meta(&"mats", boss.body_materials.duplicate())
		_ when EliteAvatar.is_elite_kind(kind):
			# The owner's elite models, posed in code; their own bar (EliteBar, added by sync()).
			var elite := elites.take(kind, enemy_tint, role_glow_energy)
			facing.add_child(elite)
			height = elite.height
			root.set_meta(&"enemy_avatar", elite)
			root.set_meta(&"mats", elite.body_materials.duplicate())
			root.set_meta(&"hit_look", elite)
			root.set_meta(&"elite", true)
		WorldReader.KIND_STAR_WARPER:  # The owner's model, floating, animated in code, on VAT
			height = StarWarperAvatar.attach(self, root, facing)
		_ when HordeAvatar.is_horde_kind(kind):
			# The horde kinds: one code-built model per kind.
			var horde := HordeAvatar.new()
			horde.enemy_tint = VariantLooks.cast(p_kind, enemy_tint)  # (tint_greys, role_glow); a variant: its own
			horde.look_kind = p_kind  # A biome variant wears its biome's colours (EnemyPalettes.VERSIONS)
			horde.role_glow = role_glow_energy
			if VatCrowd.supports(p_kind):  # Drawn by the VAT crowd while the switch is on
				horde.vat = ViewPrefs.enemy_vat
				root.set_meta(&"vat_kind", true)
			horde.setup(kind)
			facing.add_child(horde)
			height = horde.height
			root.set_meta(&"enemy_avatar", horde)
			root.set_meta(&"mats", horde.body_materials.duplicate())
			root.set_meta(&"hit_look", horde)  # The flash and tints (_set_flash)
		_ when RuinsRocksAvatar.draws(kind):  # The Ruins and Night Rocks signatures, the posts
			height = RuinsRocksAvatar.attach(root, facing, kind)
		_ when kind == WorldReader.KIND_PLAYER and is_player:
			# The taller folded hat needs clearance under the health bar.
			height = 1.38 if hero_rig != Heroes.Keeper else (1.1 if reed else 1.0)
			var avatar: PlayerAvatar = Heroes.Reed.new() if reed else hero_rig.new()
			avatar.setup()
			avatar.set_look(hero_look)  # The Wardrobe's robe and the run's rune
			avatar.light_from_stage(biome_style)
			if avatar.epic != null:
				height = maxf(height, 1.26 if avatar.epic.halo != null else 1.17)
			shared_parts.light_keeper(avatar)
			avatar.refresh_cape_overlay()
			root.add_child(avatar)
			root.set_meta(&"avatar", avatar)
			# The Wardrobe can replace the crown and mantle after spawn.
			root.set_meta(&"mats", avatar.body_materials)
			var glow := StageKit.hero_light(hero_mood)  # The hero's warm light
			if glow != null:
				root.add_child(glow)
		_:  # kept deliberately: the grey-cube fallback draws a kind without its own model (a new enemy kind; P-18)
			var size := CUBE if is_player else CUBE * 0.85
			height = size
			_piece(
				facing, Vector3(size, size, size), Vector3(0, size * 0.5, 0), body_color, team_color
			)
			if is_player:
				_add_core_panels(facing, size)
	if not is_player and root.has_meta(&"boss"):  # A boss's largest pieces cast its shadow
		ShadowTrim.trim(facing, ShadowTrim.BOSS_KEEP)
	elif not is_player and _vat_avatar(root) != null:
		# The crowd draws the body and its proxy shadow; a blob stays a node of the actor's.
		var vat_avatar := _vat_avatar(root)
		var blob := ViewPrefs.enemy_shadows == "blob"
		if blob and not batched:  # (a batched enemy's blob is an instance of the batch's)
			root.set_meta(
				&"blob", EnemyShadows.apply(root, facing, vat_avatar, kind, radius, "blob")
			)
		if batched:
			_batch()
		_vat_crowd().add(root, facing, vat_avatar, outline_color, not blob, id if batched else -1)
	elif not is_player:
		RigMerge.merge_actor(root, kind)  # The enemy's pieces become one skinned mesh
		# Its parts cast nothing; one stand-in shaped like it (or a blob) casts its shadow.
		var host: Node3D = facing
		if root.has_meta(&"enemy_avatar"):
			host = root.get_meta(&"enemy_avatar")
			if host is AvatarBase:
				EnemyLooks.light_armor(host, biome_style, _lit_plates)
		var stand_in := EnemyShadows.apply(
			root, facing, host, kind, radius, ViewPrefs.enemy_shadows
		)
		if stand_in != null and stand_in.name == EnemyShadows.BLOB_NAME:
			root.set_meta(&"blob", stand_in)
	VariantLooks.dress(root, facing, p_kind)  # The Rubble Warden's crust (after the merge: it falls)
	if batched:  # The batch draws its disc, ring, dazed ring and bar at these heights
		root.set_meta(&"batched", true)
		root.set_meta(&"bar_y", height + 0.55)
		return root
	# Floating health bar, as in the reference; it shrinks toward its centre as HP drops.
	var bar_c := ThemePalette.color(&"player_bar" if is_player else &"enemy_bar")
	var pivot := shared_parts.add_bar(root, height + 0.55, bar_c)
	root.set_meta(&"bar", pivot)
	return root


## The elite's framed bar and name (EliteBar), above its head on the actor's root (it never turns with
## the facing).
func _add_core_panels(root: Node3D, size: float) -> void:
	var core := StandardMaterial3D.new()
	core.albedo_color = ThemePalette.color(&"player_core")
	core.emission_enabled = true
	core.emission = ThemePalette.color(&"player_core")
	core.emission_energy_multiplier = 2.2
	var panel := BoxMesh.new()
	panel.size = Vector3(size * 0.5, size * 0.38, 0.02)
	for k in 4:
		var n := MeshInstance3D.new()
		n.mesh = panel
		n.material_override = core
		var yaw := k * PI * 0.5
		n.rotation = Vector3(0, yaw, 0)
		n.position = (
			Vector3(sin(yaw), 0, cos(yaw)) * (size * 0.5 + 0.045) + Vector3(0, size * 0.3, 0)
		)
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(n)


## The colour a player bolt fired now takes: the bolt look's own (ItemVisuals), or the heat tier's from Hot up.
func bolt_color() -> Color:
	return AttackView.edge_color(
		bolt_look.get("color", ThemePalette.color(&"player_core")), heat_tier
	)


## A Needle, Warden, Arc Caster, Bomb Drone or Lens Drone `avatar` (before its setup) drawn by the VAT
## crowd while the switch is on: it takes the floor's cast and role glow for its baked look (its own materials take
## them after it is built, tint_greys / role_glow, on the old path) and the flash and tints per instance (hit_look).
func _solo_vat(root: Node3D, avatar: AvatarBase, kind: int) -> void:
	if not VatCrowd.supports(kind):
		return
	root.set_meta(&"vat_kind", true)
	avatar.set(&"vat", ViewPrefs.enemy_vat)
	if ViewPrefs.enemy_vat:
		avatar.enemy_tint = VariantLooks.cast(kind, enemy_tint)
		avatar.role_glow = role_glow_energy
		root.set_meta(&"hit_look", avatar)


## The actor's avatar when a VAT crowd draws it, else null (any avatar with `vat` on).
static func _vat_avatar(root: Node3D) -> AvatarBase:
	var a := _meta_or_null(root, &"enemy_avatar") as AvatarBase
	return a if a != null and &"vat" in a and bool(a.get(&"vat")) else null


## A meta's value, or null when the node has none (get_meta with a null default still reports an error).
static func _meta_or_null(node: Node, key: StringName) -> Variant:
	return node.get_meta(key) if node.has_meta(key) else null
