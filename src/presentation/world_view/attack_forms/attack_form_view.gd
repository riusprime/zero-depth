class_name AttackFormView
extends AttackFormCanvas
## docs/design/MODIFIER_ENGINE.md §4: the eight attack forms drawn from their final specs, in MultiMesh
## pools per form layer and per particle kind, under one per-frame budget. Presentation only (EI-07): it reads the
## sim through WorldReader and never writes; an effect's timing is sim ticks (its start tick and life), drawn at the
## frame's tick plus the physics interpolation fraction, so no Timer or tween decides anything.
##
## What draws what (AttackFormLooks composes the look; this lays it out):
## - ARC: a crescent of segments swept across the arc at body height, its core in the element colour and its outer
##   edge in the heat edge (the laser blade itself stays KitView's);
## - BOLT: a dart per shot on the pattern, with a tail of segments along its own path (so a homing shot leaves a
##   curved trail, a piercing one a long streak), a tether back to the hero for a returning one;
## - RING: an expanding circle, its flat fill ground-safe, its raised front in the heat edge; count = staggered rings;
## - BEAM: a core line with a wider edge glow, from the origin to its end (a chain jump: to the enemy hit);
## - ZONE: a lingering patch (bright rim, soft centre) with its rim ring, held for its life;
## - ORBITER: `count` bodies evenly round the hero, turning, each with a short arc trail;
## - LOB: a lit bomb arcing to its target over its ground circle (filling as it falls), then a landing flash;
## - BURST: an instant disc flash with a rim and a raised front.
## Particles (per element): sparks, crackle, shards, drip, smear, emitted from the form's points. A crit adds a
## white-hot flash; a bounce a flash at the bounce.
##
## Budget (PRESENTATION §7): every layer pool and particle pool has a fixed size; at most mesh_cap() form meshes and
## particle_cap() particles are drawn a frame, the live attacks first, then the newest effects (the oldest drop).
## The Options "Effects density" (ViewPrefs.effects_density: low / medium / high) scales the particles and the caps;
## a pattern's own copies (a halo's 12 darts) are never thinned below the cap.
##
## Live wiring (what the sim emits, read each sync; AttackFormCanvas draws): the Blade's arc when its step spec has
## an element or a weight; each player bolt in its own spec's look (MX2: ProjectileStore.spec_key; element rim,
## particles and cues, a flash at each bounce); Overcharge's burst; a seeking beam's jump (Static Chain); crits; and
## MX2's runners: the RING form's rings at the sim's radius now, the spec patches (ZONE), the bombs (LOB) on their arc
## over their ground circle and their landings, the orbit blades' element glow (ORBITER). ElementVisuals and
## AbilityVisuals leave those to this view (forms_drawn) and keep drawing what has no spec (Napalm Drone's patches,
## the steel of the orbit blades, the drones).

## The order rule's lightning (_sync_ring_arcs): at most this many arcs and strikes a frame, and a thrown
## ring's strike from the hero lasts this long (ticks).
const RING_ARCS_MAX := 12
const RING_THROW_TICKS := 6.0

## A muzzle spark's and a Halo ring's life (ticks), and the Seekers' fan between darts (radians).
const MUZZLE_TICKS := 6.0
const HALO_TICKS := 8.0
const SEEKER_FAN := 0.55
## A muzzle spark this far out along the aim (m); a Halo volley's ground ring this wide (radius, m).
const MUZZLE_M := 0.55
const HALO_RING_M := 0.8
## At most PATCH_MAX of
## the hero's spec patches (fire, bleed ...) draw at once, the newest; past the newest PATCH_FULL the older ones fade to
## PATCH_DIM (VfxLayer draws a faded patch smaller and dimmer). Scaled by the Effects density (PATCH_DENSITY), never
## below one. The sim's patches (their radius, damage, life) are unchanged.
const PATCH_FULL := 5
const PATCH_MAX := 8
const PATCH_DIM := 0.4
const PATCH_DENSITY := {"low": 0.5, "medium": 0.75, "high": 1.0}
const EmberBed := preload("ember_bed.gd")

## At most this many Detonation bursts
## and Arc Jump lines are drawn a frame; a line lasts StarboundFx.JUMP_TICKS (0.15 s). The rest deal their damage
## undrawn.
const SB_BURSTS_MAX := 8
const SB_JUMPS_MAX := 16

## The shock arcs and storm strikes laid since the view began, one per arc per sync (for the tests).
var ring_arcs_drawn := 0
## The Starbound bursts and lines drawn since the view began (the tests).
var sb_bursts_drawn := 0
var sb_jumps_drawn := 0
## The volley cues (muzzle sparks, Halo rings) started since the view began (the tests).
var volley_cues := 0
## The hook blasts' size by their damage and their per-second budget (BlastLook).
var blasts := BlastLook.new()
var power_fx := preload("power_fx.gd").new()
## v0.9.0 VX V48: the Gun shot's look, read once per build.
var _form := FormLook.new()
var _sb_tick := -1
var _sb_n := 0
var _sb_pool: StarboundFx
var _fusion_fx := preload("fusion_fx.gd").new()
var _fusion_marks: Array[Dictionary] = []
var _spell_pool: SpellFx  # The spells' looks (SpellFx), made once a spell is held
var _ember_pool := EmberBed.make_pool(PATCH_MAX)


func _init() -> void:
	super()
	# PulseViews chooses the shot body first. Its first frame must never draw both bodies.
	process_priority = 1
	pools[&"ember_bed"] = _ember_pool
	add_child(_ember_pool)


# --- Live wiring ----------------------------------------------------------------------------------------------
## W3-S4: [full, max] patches drawn at the Effects density `density`.
static func patch_caps(density: String) -> Array:
	var k: float = PATCH_DENSITY.get(density, 1.0)
	return [maxi(1, roundi(PATCH_FULL * k)), maxi(1, roundi(PATCH_MAX * k))]


func sync(reader: WorldReader) -> void:
	_tick = reader.tick()
	if reader.fusion_count() > 0:
		_fusion_fx.prepare(self, reader)
	_fusion_marks = _fusion_fx.aligned(reader)
	power_fx.sync(self, reader)
	_tier = reader.heat_tier()
	_looks_checked = false
	_player = reader.player_pos()
	set_density(ViewPrefs.effects_density)
	_sync_swing(reader)
	_sync_bolts(reader)
	_sync_charge(reader)  # G13 Charge's orb
	_sync_burst(reader)
	_sync_chain(reader)
	_sync_crits(reader)
	_sync_mx2_forms(reader)
	_sync_casts(reader)  # The wand's small spells where they are cast
	_sync_volley(reader)  # v0.9.0 VX V3, V27, V33, V35
	_sync_starbound(reader)  # Detonation's bursts and Arc Jump's lines (V1-V3)
	if _sb_pool != null:
		_sb_pool.sync(_tick)
	if _spell_pool != null or reader.spell_count() > 0:
		_spell_fx().sync(reader, budget)


func _draw_build_attacks(now: float) -> void:
	if not _fusion_marks.is_empty():
		_fusion_fx.draw(self, _fusion_marks)
	power_fx.draw(self, clampf(now - _tick, 0.0, 1.0))


func clear() -> void:
	super.clear()
	_fusion_marks = []
	power_fx.clear()


## A look adds something over the v0.5 blade or dart only with an element, a cue or a damage weight.
static func adds_layer(look: Dictionary) -> bool:
	return (
		not (look["particles"] as Array).is_empty()
		or not (look["cues"] as Array).is_empty()
		or absf(float(look["width"]) - 1.0) > 0.001
		or look["core"] != ElementLooks.player_energy()
	)


func _sync_swing(reader: WorldReader) -> void:
	var t := reader.swing_tick()
	if t <= 0 or reader.player_dead():
		_last_swing = 0
		return
	var fresh := _last_swing == 0 or t < _last_swing
	_last_swing = t
	if not fresh:
		return
	var spec := reader.attack_spec(reader.step_attack_id())
	if spec.is_empty():
		return
	var look := AttackFormLooks.compose(spec, _tier)
	if not adds_layer(look):
		return
	var shape := reader.swing_shape()
	spawn(
		spec,
		_player,
		SimPlane.yaw_of(reader.swing_angle()),
		{
			"start": float(_tick - (t - 1)),
			"life": float(maxi(reader.swing_ticks(), 4)),
			"half_angle": TAU * float(shape[0]) / 4096.0,
			"blade_trail": ArtLayers.has(ArtLayers.EFFECTS),
			"reach": float(shape[1]),
			"own": float(shape[2]),
		}
	)


## The look of the spec a key names, cached per build digest and heat tier ({} for "" or an unknown key).
## The cache is keyed by the spec key alone and emptied when the digest or the tier changes (checked once a
## sync), so a crowd of bolts costs a lookup each, not a formatted string each.
func _look_of(reader: WorldReader, key: String) -> Dictionary:
	if key == "":
		return {}
	if not _looks_checked:
		_looks_checked = true
		var sig := "%s|%d" % [reader.attack_digest() + String(ElementLooks.energy_style), _tier]
		if sig != _looks_sig:
			_looks_sig = sig
			_looks.clear()
	if not _looks.has(key):
		if _looks.size() > 64:
			_looks.clear()
		var spec := reader.attack_spec_at(key)
		_looks[key] = AttackFormLooks.compose(spec, _tier) if not spec.is_empty() else {}
	return _looks[key]


## A live player projectile's look: its own spec (MX2: ProjectileStore.spec_key), else the Gun bolt's (a projectile
## from before MX2's keys).
func _projectile_look(reader: WorldReader, i: int) -> Dictionary:
	var look := _look_of(reader, reader.projectile_spec_key(i))
	return look if not look.is_empty() else _look_of(reader, String(WorldReader.ATTACK_BOLT))


## The look of live player projectile `i` (HeroPulseViews reads its elements for the pack's shot).
func look_of_projectile(reader: WorldReader, i: int) -> Dictionary:
	return _projectile_look(reader, i)


## HeroPulseViews syncs before this view. Both must identify the same live shots from
## the reader, even on a frame containing a birth or a death.
static func forged_shots(reader: WorldReader) -> PackedInt32Array:
	var ids := PackedInt32Array()
	for m in reader.fusion_effects():
		if m.kind == &"ember_ball" and m.left > 0:
			ids.append(m.target)
	return ids


func _sync_bolts(reader: WorldReader) -> void:
	_live.clear()
	var seen := {}
	var forged := forged_shots(reader)
	for i in LatchedReader.shots(reader, 0):
		if _live.size() >= live_bolts_cap():
			break  # The rest fly as their plain darts (draw_at's budget); their trails start when drawn
		var look := _projectile_look(reader, i)
		# A shot still flying when Ring is picked has a spec whose look is now a ring;
		# it keeps its plain dart (ActorViews) instead of a bolt layer it has no length for.
		if look.is_empty() or int(look["form"]) != AttackFormLooks.BOLT or not adds_layer(look):
			continue
		var id := reader.projectile_id(i)
		if not forged.is_empty() and forged.has(id):
			continue
		seen[id] = true
		var p := reader.projectile_pos(i)
		var trail: PackedVector2Array = _trails.get(id, PackedVector2Array())
		var lane := reader.keeper_lane(i)
		# Don't leave an outbound streak in front of a reversing shot.
		var velocity := reader.projectile_vel(i)
		if lane.get("returning", false) and trail.size() >= 2:
			if (trail[-1] - trail[-2]).dot(velocity) < 0.0:
				trail.clear()
		if trail.is_empty() or trail[trail.size() - 1] != p:
			trail.append(p)
		while trail.size() > STREAK_SEGMENTS + 1:
			trail.remove_at(0)
		_trails[id] = trail
		var b := {"id": id, "pos": p, "vel": velocity, "look": look, "trail": trail}
		var radius := reader.projectile_radius(i)
		var base := float(look.get("radius", 0.0))
		if not lane.is_empty() and base > 0.0:
			b["scale"] = radius / base  # Small growing pellets can be below the charge minimum.
		else:
			b["scale"] = live_scale(look, radius)
		_live.append(b)
		var bt := reader.projectile_bounce_tick(i)
		if bt >= 0 and _bounce_ticks.get(id, -1) != bt:
			var flash_size := 0.55 * float(lane.get("size", 1.0))
			flash(p, (look["edge"] as Color).lerp(Color.WHITE, 0.5), flash_size, -1.0, &"bounce")
		_bounce_ticks[id] = bt
	for d: Dictionary in [_trails, _bounce_ticks]:
		for id in d.keys():
			if not seen.has(id):
				d.erase(id)


## A live bolt drawn bigger than its spec's look by its own radius (a charged shot, G13), 0.5–4×.
static func live_scale(look: Dictionary, radius: float) -> float:
	var r := float(look.get("radius", 0.0))
	return clampf(radius / r, 0.5, 4.0) if r > 0.0 else 1.0


## G13 Charge, WAND.md "it swells in the barrel": while the Gun's shot charges, an orb at the muzzle
## grows from the bolt's size to its full charge (the sim's GunForms numbers, read; nothing decided here).
func _sync_charge(reader: WorldReader) -> void:
	var frac := reader.gun_charge()
	if frac <= 0.0 or reader.player_dead() or reader.lance_active():  # LanceView's glow
		return
	var spec := reader.attack_spec(WorldReader.ATTACK_BOLT)
	var look := _look_of(reader, String(WorldReader.ATTACK_BOLT))
	if look.is_empty():
		return
	var full := float(spec.get("hold_permille", 1000)) / 1000.0
	var dir := Kin.dir(reader.aim_angle())
	var at := _player + dir * 0.55
	var orb := {"id": -1, "pos": at, "vel": dir * 0.001, "look": look}
	orb["trail"] = PackedVector2Array([at])
	orb["scale"] = 1.0 + (full - 1.0) * frac
	_live.append(orb)


## A stable seed for a live attack from where it is (presentation only).
static func _seed_at(p: Vector2, k: int) -> int:
	return int(p.x * 97.0) * 31 + int(p.y * 131.0) + k * 7919


## MX2's lingering forms, drawn each frame from the sim's own numbers: the RING form's rings at their radius now,
## the patches (ZONE) that name a spec, the bombs in flight (LOB) and their landings, the orbit blades (ORBITER).
func _sync_mx2_forms(reader: WorldReader) -> void:
	_live_forms.clear()
	var order_rings: Array[Dictionary] = []
	for r: Dictionary in reader.rings_live():
		var look := _look_of(reader, r["key"])
		if look.is_empty():
			look = AttackFormLooks.compose({"form": AttackFormLooks.RING}, _tier)
		var f := r.duplicate()
		f["kind"] = &"ring"
		f["look"] = look
		# Where it left and its heading: the rings of one launch that leave one point stay apart (FormRing.draw holds a
		# travelling ring's effects by this seed)
		f["seed"] = _seed_at(r["from"], int(r["start"])) + _seed_at(r["vel"] * 50.0, 0)
		if r.has("current_radius"):
			f.seed = r.root
			# Never mutate the shared look. Simultaneous beats have different sizes.
			f.look = look.duplicate()
			f.look.live_ring = true
			f.look.width = float(look.width) * float(r.size)
			if r.returning:
				f.look.edge = (look.edge as Color).lerp(Color.WHITE, 0.4)
		_live_forms.append(f)
		if int(look.get("ring_layout", 0)) > 0 and look["elements"].has("storm"):
			order_rings.append(f)
	_sync_ring_arcs(order_rings)
	var el := reader.element_fx()
	var fire_keys := reader.fire_spec_keys()
	var fire_pos: PackedVector2Array = el["fire_pos"]
	var fire_r: PackedFloat32Array = el["fire_r"]
	var fire_left: PackedInt32Array = el["fire_left"]
	var caps := patch_caps(ViewPrefs.effects_density)
	for k in fire_pos.size():
		var rank := fire_pos.size() - 1 - k  # W3-S4: 0 the newest (the sim appends its patches)
		if rank >= caps[1]:
			continue
		var look := _look_of(reader, fire_keys[k])
		if look.is_empty():
			continue  # Napalm Drone's patches have no spec: ElementVisuals draws them
		(
			_live_forms
			. append(
				{
					"kind": &"zone",
					"look": look,
					"pos": fire_pos[k],
					"radius": fire_r[k],
					"fade":
					# By place only: a patch's index in the sim's list shifts when an older one goes out, and an
					clampf(fire_left[k] / 150.0, 0.0, 1.0) * (1.0 if rank < caps[0] else PATCH_DIM),
					# index seed made every later patch's flames jump (owner, 2026-10-12: "it goes buggy all around").
					"seed": _seed_at(fire_pos[k], 0),
				}
			)
		)
	var ab := reader.ability_fx()
	var bomb_keys := reader.bomb_spec_keys()
	var bomb_pos: PackedVector2Array = ab["bomb_pos"]
	for k in bomb_pos.size():
		var look := _look_of(reader, bomb_keys[k])
		if look.is_empty():
			look = AttackFormLooks.compose({"form": AttackFormLooks.LOB}, _tier)
		var bomb_key := _pos_key(bomb_pos[k])
		_bomb_looks.erase(bomb_key)  # P-19a: re-inserted last, so the cache's order is newest last
		_bomb_looks[bomb_key] = look
		(
			_live_forms
			. append(
				{
					"kind": &"lob",
					"look": look,
					"pos": bomb_pos[k],
					"from": ab["bomb_from"][k],
					"throw": ab["bomb_throw"][k],
					"land": ab["bomb_land"][k],
					"radius": ab["bomb_r"][k],
					"seed": _seed_at(bomb_pos[k], int(ab["bomb_throw"][k])),
				}
			)
		)
	_sync_blasts(ab)


## The order rule's rings
## (WandRings) get lightning between them, read from the sim's rings (their spec's look, their centres and start
## ticks; nothing decided here). The rings of one launch that started together (Ring · Spread's three) are joined by
## shock arcs round the group while they grow; a thrown ring (Swirl) gets a strike from the hero to where it lands as it
## starts. At most RING_ARCS_MAX a frame (the PF budget: each is a VfxLayer line).
func _sync_ring_arcs(rings: Array[Dictionary]) -> void:
	var groups := {}
	var arcs := 0
	for f in rings:
		var start := int(f["start"])
		var look: Dictionary = f["look"]
		var age := float(_tick - start)
		if age < 0.0:
			continue
		if (
			bool(look.get("thrown", false))
			and not f.get("returning", false)
			and age < RING_THROW_TICKS
			and arcs < RING_ARCS_MAX
		):
			arcs += 1
			ring_arcs_drawn += 1
			_live_forms.append(
				_ring_arc(
					f.from if f.has("current_radius") else _player,
					f["pos"],
					start,
					RING_THROW_TICKS,
					look,
					f["seed"]
				)
			)
		var gk := "%s@%d" % [f["key"], start]
		if not groups.has(gk):
			groups[gk] = []
		var g: Array = groups[gk]
		var p: Vector2 = f["pos"]
		if g.is_empty() or not (g[g.size() - 1]["pos"] as Vector2).is_equal_approx(p):
			g.append(f)
	for gk: String in groups:
		var g: Array = groups[gk]
		if g.size() < 2:
			continue
		var life := maxf(1.0, float(g[0]["end"]) - float(g[0]["start"]))
		for k in g.size():
			if arcs >= RING_ARCS_MAX:
				return
			var a: Dictionary = g[k]
			var b: Dictionary = g[(k + 1) % g.size()]
			if g.size() == 2 and k == 1:
				break  # two rings: one arc
			arcs += 1
			ring_arcs_drawn += 1
			_live_forms.append(
				_ring_arc(a["pos"], b["pos"], int(a["start"]), life, a["look"], int(a["seed"]) + k)
			)


## The arcs _sync_ring_arcs adds are drawn here; every other live form as the canvas draws it.
func _draw_live_form(f: Dictionary, now: float) -> void:
	if f["kind"] == &"zone" and f["look"]["elements"].has("ember"):
		_draw_ember_bed(f, now)
		return
	if f["kind"] != &"arc":
		super(f, now)
		return
	var t := (now - float(f["start"])) / maxf(1.0, float(f["end"]) - float(f["start"]))
	if t < 0.0 or t > 1.0:
		return
	var look: Dictionary = f["look"]
	var fade := 1.0 - t * t
	var a := SimPlane.to_3d(f["pos"], BODY_H)
	var b := SimPlane.to_3d(f["to"], BODY_H)
	if vfx != null:
		vfx.line(&"storm", a, b, fade, now - float(f["start"]), int(f["seed"]))
		return
	_put(&"beam_core", segment(a, b, 0.08), lit_color(look["core"], fade, look["energy"]))
	_put(&"beam_edge", segment(a, b, 0.22), lit_color(look["edge"], 0.45 * fade, look["energy"]))
	var pts: Array[Vector3] = [a.lerp(b, 0.5)]
	_emit(f, look, pts, now, fade)


## A half-sized, flat coal mark for the hero's on-kill patch. Enemy burn
## telegraphs keep their own silhouette and colour. All eight patches share one draw.
func _draw_ember_bed(f: Dictionary, now: float) -> void:
	var r := float(f["radius"]) * 0.5
	var fade := float(f["fade"])
	if fade <= 0.0 or _off_screen(f["pos"], r + CULL_PAD_M):
		return
	var c := SimPlane.to_3d(f["pos"], GROUND_H)
	if vfx != null and not vfx._claim(&"ember_bed", c, maxf(0.35, r * 0.55)):
		return
	if _ember_pool.used == 0:
		var mat := _ember_pool.material_override as ShaderMaterial
		mat.set_shader_parameter(&"ember_time", 0.0 if ViewPrefs.reduced_motion else now / 60.0)
	var xf := Transform3D(Basis.from_scale(Vector3(r, 1.0, r)), c)
	_put_in(_ember_pool, xf, Color(VfxLayer.FIRE_PATCH_TINT, fade * 0.68))


static func _ring_arc(
	from: Vector2, to: Vector2, start: int, life: float, look: Dictionary, sd: int
) -> Dictionary:
	return {
		"kind": &"arc",
		"look": look,
		"pos": from,
		"to": to,
		"start": start,
		"end": float(start) + life,
		"seed": sd,
	}


static func _pos_key(p: Vector2) -> String:
	return "%d,%d" % [roundi(p.x * 100.0), roundi(p.y * 100.0)]


## Each bomb that landed since the last sync flashes at its blast radius, in its bomb's look.
func _sync_blasts(ab: Dictionary) -> void:
	var bt: PackedInt32Array = ab["blast_tick"]
	var bp: PackedVector2Array = ab["blast_pos"]
	var br: PackedFloat32Array = ab["blast_r"]
	var newest := _last_blast
	for k in bt.size():
		if bt[k] <= _last_blast:
			continue
		newest = maxi(newest, bt[k])
		var look: Dictionary = _bomb_looks.get(_pos_key(bp[k]), {})
		if look.is_empty():
			look = AttackFormLooks.compose({"form": AttackFormLooks.LOB}, _tier)
		_push(
			{
				"kind": &"landing",
				"look": look,
				"origin": bp[k],
				"radius": br[k],
				"start": float(bt[k]),
				"life": float(LANDING_TICKS),
				"seed": _next_seed(),
			}
		)
	_last_blast = newest
	if _bomb_looks.size() > 64:  # P-19a: drop the oldest, never a bomb still in flight (a flush lost its look)
		var old := _bomb_looks.keys()
		for i in old.size() - 64:
			_bomb_looks.erase(old[i])


## Overcharge's shockwave: the charged step's ON_NTH burst, drawn at the sim's radius.
func _sync_burst(reader: WorldReader) -> void:
	var oc := reader.overcharge_tick()
	if oc == _last_burst:
		return
	_last_burst = oc
	if oc < 0:
		return
	var child := hook_child(
		reader.attack_spec(reader.step_attack_id()), TRIGGER_ON_NTH, WorldReader.FORM_BURST
	)
	if child.is_empty():
		child = {"form": WorldReader.FORM_BURST}
	spawn(child, _player, 0.0, {"start": float(oc), "radius": reader.shockwave_radius_m()})


## A seeking beam's jump (Static Chain): from where it fired to the enemy it hit.
func _sync_chain(reader: WorldReader) -> void:
	var ct := reader.chain_tick()
	if ct == _last_chain:
		return
	_last_chain = ct
	if ct < 0:
		return
	var child := hook_child(
		reader.attack_spec(WorldReader.ATTACK_BOLT), TRIGGER_ON_HIT, WorldReader.FORM_BEAM
	)
	if child.is_empty():
		child = {"form": WorldReader.FORM_BEAM}
	var from := reader.chain_from()
	var to := reader.chain_to()
	spawn(child, from, (to - from).angle(), {"start": float(ct), "to": to})


func _sync_crits(reader: WorldReader) -> void:
	var player_id := reader.actor_id(0)
	var n := 0
	for e in reader.events_since(_last_seq):
		_last_seq = e.seq
		if e.kind != SimEvent.Kind.DAMAGE or e.owner_id != player_id or e.target_id == player_id:
			continue
		if not e.tags & SimEvent.TAG_DOT:  # W3-S4: the hits a blast's weight is read from
			blasts.note(e.tick, e.amount, e.pos, (e.tags & SimEvent.TAG_AREA) != 0)
		if e.tags & SimEvent.TAG_DOT or (e.tags & SimEvent.TAG_CRIT) == 0 or n >= 8:
			continue
		n += 1
		flash(e.pos, AttackFormLooks.CRIT_FLASH, 0.8, -1.0, &"crit")


## The child spec of `spec`'s first hook on `trigger` whose child has `form` ({} if none).
static func hook_child(spec: Dictionary, trigger: int, form: int) -> Dictionary:
	for h: Dictionary in spec.get("hooks", []):
		var c: Dictionary = h.get("child", {})
		if int(h.get("trigger", -1)) == trigger and int(c.get("form", -1)) == form:
			return c
	return {}


# --- v0.9.0 VX: the volley cues -------------------------------------------------------------------------------
## Each Gun volley (WorldReader.shot_fired: the sim fired one this tick) gets its launch cue, drawn by the effects
## layer (HeroFx), one per volley, never one per copy: a muzzle spark in the element's colours at the hero's aim (V3:
## the Orbs), fanned three ways for the Seekers' three darts, and at the back too when Backfire mirrors the shot
## a Halo volley (copies evenly all round) gets a quick ground ring instead, in a ground-safe colour.
## The other forms draw their own launch (the Lance's burst, the Scatter's cone, the Laser's muzzle, the Bomb, the Void,
## the Wave, the Glaive). None at Low (HeroFx.LOW).
func _sync_volley(reader: WorldReader) -> void:
	if vfx == null or not reader.shot_fired() or reader.player_dead():
		return
	if (
		reader.lance_active()
		or reader.scatter_active()
		or reader.rune_active()  # RuneExplosionView draws the burst
		or reader.glaive_active()
		or reader.bomb_active()
		or reader.void_active()
		or reader.wave_active()
		or reader.beam_firing()
	):
		return
	_form.refresh(reader)
	var aim := Kin.dir(LatchedReader.shot_heading(reader)).angle()
	var origin := LatchedReader.shot_origin(reader)
	if _form.directions == AttackFormLooks.DIR_CIRCLE:
		_push_cue(&"halo", aim, HALO_TICKS, origin)
		return
	if reader.seekers_active():
		for k in 3:
			_push_cue(&"muzzle", aim + SEEKER_FAN * (k - 1), MUZZLE_TICKS, origin)
		return
	_push_cue(&"muzzle", aim, MUZZLE_TICKS, origin)
	if _form.directions == AttackFormLooks.DIR_BACK:
		_push_cue(&"muzzle", aim + PI, MUZZLE_TICKS, origin)


## A volley cue `age` ticks in: the muzzle spark MUZZLE_M out along its aim, or the Halo ring at the hero's feet.
func _draw_cue(e: Dictionary, age: float) -> void:
	if vfx == null:
		return
	var u := clampf(age / maxf(float(e["life"]), 1.0), 0.0, 1.0)
	var o: Vector2 = e["origin"]
	if e["kind"] == &"halo":
		var g := AttackFormLooks.ground_safe(e["color"])
		HeroFx.ground_ring(vfx, SimPlane.to_3d(o, 0.0), HALO_RING_M, g, u, int(e["seed"]))
		return
	var d := _dir(float(e["angle"]))
	var p := SimPlane.to_3d(o + d * MUZZLE_M, BOLT_H)
	HeroFx.muzzle(vfx, p, SimPlane.to_3d(d, 0.0), e["hot"], e["color"], u, int(e["seed"]))


func _push_cue(kind: StringName, angle: float, life: float, origin: Vector2) -> void:
	volley_cues += 1
	_push(
		{
			"kind": kind,
			"origin": origin,
			"angle": angle,
			"start": float(_tick),
			"life": life,
			"seed": _next_seed(),
			"hot": _form.core,
			"color": _form.edge,
		}
	)


# --- v0.6.5 WN5a: the wand's casts ----------------------------------------------------------------------------
## Each small spell the sim cast since the last sync (WorldReader.wand_casts, WandCasts), drawn once from its own
## spec: a trigger's cast flashes a sigil (CAST_SIGIL) and a small ring where it fires, then the child spell itself
## when it is a slash or a blast (a cast bolt flies as a live projectile, drawn by _sync_bolts with its &"cast" cue);
## a shared card's blast (Fire's kill burst, Void's pull, Explosive's blast) draws as its burst in its element.
func _sync_casts(reader: WorldReader) -> void:
	var marks := reader.wand_casts()
	if not marks.is_empty() and int(marks[marks.size() - 1]["tick"]) < _cast_tick:
		_cast_tick = -1  # a new floor's world: its ticks start again
		_cast_n = 0
	var at_tick := 0
	var last := -1
	for m: Dictionary in marks:
		var t := int(m["tick"])
		at_tick = at_tick + 1 if t == last else 1
		last = t
		if t < _cast_tick or (t == _cast_tick and at_tick <= _cast_n):
			continue
		_draw_cast(reader, m)
	if last >= 0:
		_cast_tick = last
		_cast_n = at_tick


func _draw_cast(reader: WorldReader, m: Dictionary) -> void:
	# The spec's look from the per-key cache (_look_of), not composed again for every blast.
	var look := _look_of(reader, String(m["key"]))
	if look.is_empty():
		return
	var pos: Vector2 = m["pos"]
	var start := float(m["tick"])
	if bool(m["cast"]):
		casts_drawn += 1
		flash(pos, AttackFormLooks.CAST_SIGIL, 0.75, start, &"sigil")  # v0.10.0 VX2 R13: a holy circle
		spawn(
			{"form": AttackFormLooks.RING, "radius_m": CAST_RING_M, "elements": look["elements"]},
			pos,
			0.0,
			{"start": start, "life": float(CAST_RING_TICKS), "radius": CAST_RING_M}
		)
	var form := int(look["form"])
	if form == AttackFormLooks.BURST:
		look = _blast_look(look, pos, int(m["tick"]))
		if look.is_empty():
			return
	if form == AttackFormLooks.ARC or form == AttackFormLooks.BURST:
		var name: StringName = AttackFormLooks.FORM_NAMES[form]
		cast_forms[name] = int(cast_forms.get(name, 0)) + 1
		spawn(
			{},
			pos,
			SimPlane.yaw_of(int(m["angle"])),
			{"start": start, "own": CAST_OWN_M, "look": look}
		)


## A hook blast's look drawn at its damage's weight (its radius MIN_R..1 of the sim's, its
## light and pieces dimmed: "w"), a small pop past the second's budget, {} when the budget leaves it out (BlastLook).
func _blast_look(look: Dictionary, pos: Vector2, tick: int) -> Dictionary:
	var r: float = look["radius"]
	var a := blasts.admit(tick, pos, ViewPrefs.effects_density)
	if a == BlastLook.NONE:
		return {}
	var w := blasts.weight(tick, pos, r) if a == BlastLook.FULL else 0.0
	var out := look.duplicate()
	out["radius"] = r * BlastLook.radius_k(w)
	out["w"] = w
	return out


## V1-V3: the sim's new Detonation bursts, as the hook blast Chain Blast draws (its W3 size by the
## blast budget, BlastLook) tinted moon-blue, no particles, no flash, no shake: at most SB_BURSTS_MAX a frame; and its
## new Arc Jump jumps, each a thin moon-blue line for StarboundFx.JUMP_TICKS, at most SB_JUMPS_MAX a frame. Reads only.
func _sync_starbound(reader: WorldReader) -> void:
	var fx := reader.starbound_fx()
	var kinds: PackedInt32Array = fx["kind"]
	var ticks: PackedInt32Array = fx["tick"]
	if kinds.is_empty():
		return
	if ticks[ticks.size() - 1] < _sb_tick:
		_sb_tick = -1  # a new floor's world: its ticks start again
		_sb_n = 0
	var bursts := 0
	var jumps := 0
	var at_tick := 0
	var last := -1
	for k in kinds.size():
		var t := ticks[k]
		at_tick = at_tick + 1 if t == last else 1
		last = t
		if t < _sb_tick or (t == _sb_tick and at_tick <= _sb_n):
			continue
		var from: Vector2 = fx["from"][k]
		if kinds[k] == WorldReader.STARBOUND_FX_BURST and bursts < SB_BURSTS_MAX:
			bursts += _sb_burst(reader, from, t)
		elif kinds[k] == WorldReader.STARBOUND_FX_JUMP and jumps < SB_JUMPS_MAX:
			jumps += 1
			_sb_jump(from, fx["to"][k], t)
	_sb_tick = last
	_sb_n = at_tick


static func sb_look(form: int) -> Dictionary:
	var look := AttackFormLooks.compose({"form": form, "radius_m": 0.0})
	var blue := AstralCardArt.STARBOUND_BLUE
	for key: String in ["core", "rim", "edge"]:
		look[key] = blue
	look["ground"] = AttackFormLooks.ground_safe(blue)
	look["ground_edge"] = look["ground"]
	look["particles"] = []
	look["cues"] = []
	return look


func _sb_burst(reader: WorldReader, at: Vector2, tick: int) -> int:
	var t := reader.starbound_table(WorldReader.STARBOUND_DETONATION)
	_sb_fx().add_burst(at, tick, float(t.get("reach_m", 2.0)))
	sb_bursts_drawn += 1
	return 1


func _sb_jump(from: Vector2, to: Vector2, tick: int) -> void:
	sb_jumps_drawn += 1
	_sb_fx().add_jump(from, to, tick)


## W3-P10j: the Starbound ring and line pool (StarboundFx), made on first use.
func _sb_fx() -> StarboundFx:
	if _sb_pool == null:
		_sb_pool = StarboundFx.new()
		add_child(_sb_pool)
	return _sb_pool


## The spells' looks (SpellFx), made on first use.
func _spell_fx() -> SpellFx:
	if _spell_pool == null:
		_spell_pool = SpellFx.new()
		add_child(_spell_pool)
		if vfx != null and vfx.pack_fx != null:  # PD-13: the new spells draw as pack effects
			vfx.hero_drawers.append(_spell_pool.draw_fx)
			_spell_pool.vfx_on = true
	return _spell_pool


## The spell casts drawn so far by kind (tests; {} before any).
func spell_drawn() -> Dictionary:
	return _spell_pool.drawn if _spell_pool != null else {}


## The spells seen drawn so far (a cast or a lasting look; tests; {} before any).
func spell_seen() -> Dictionary:
	return _spell_pool.seen if _spell_pool != null else {}
