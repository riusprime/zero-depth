extends RefCounted
## Read-only sampling for late_build_replay. Keep projected attacks separate
## from cues carried by an avatar. Count the ID of every hostile projectile
## routed to either the plain mesh or the fireball batch at the last sync.
const Battle := preload("late_build_battle.gd")

var battle: Battle
var view: WorldViewRoot
var shots := {
	"actions": 0,
	"direct_contacts": 0,
	"damaging_roots": 0,
	"direct_dealt": 0,
	"beam_lanes": 0,
	"wanted": 0,
	"emitted": 0,
	"combined_attack": 0,
	"combined_window": 0,
	"lost_primary": 0,
	"peak_60_ticks": 0,
	"tick_cap_excess": 0,
	"limit_signals": 0,
}
var checks := {
	"syncs": 0,
	"cue_samples": 0,
	"ground_samples": 0,
	"hostile_samples": 0,
	"hostile_edge_samples": 0,
	"hostile_edge_missing": 0,
	"ground_missing": 0,
	"hostile_missing": 0,
	"threat_mismatch": 0,
	"hero_missing": 0,
	"cloth_visible": 0,
	"cloth_masked": 0,
	"cloth_yielded": 0,
	"dart_samples": 0,
	"dart_javelins": 0,
	"dart_needles": 0,
	"dart_ids": 0,
	"dart_missing": 0,
	"lanes_seen": 0,
	"damage_mismatch": 0,
	"max_temporary_fx": 0,
	"fx_full_ticks": 0,
	"fx_early_removals": 0,
	"avatar_samples": 0,
	"avatar_missing": 0,
	"began_windup": 0,
	"unseen_strikes": 0,
	"cancelled_unseen": 0,
	"overlap_syncs": 0,
	"beam_lanes_missing": 0,
	"cap_violations": 0,
}
var powers := {}
var fusions := {}
var hashes := {}
var errors: Array[String] = []
var sync_counts := Vector3i.ZERO
var _rolling := PackedInt32Array()
var _windup := {}
var _expiry := {}
var _seen_darts := {}
var _seen_lanes := {}
var _hit_roots := {}
var _dealt := 0
var _taken := 0
var _volley := 0
var _kills := 0
var _event_cursor := 0


func setup(fight: Battle, root_view: WorldViewRoot) -> void:
	battle = fight
	view = root_view
	_rolling.resize(ShotCap.WINDOW)
	_event_cursor = fight.w.last_event_seq()
	_dealt = fight.w.damage_dealt
	_taken = fight.w.damage_taken
	hashes["0"] = fight.w.state_hash()


func _missing(key: String, id: int) -> void:
	checks[key] += 1
	if errors.size() < 10:
		errors.append("%s at tick %d id %d" % [key, battle.clock, id])


func _volley_tick() -> void:
	var w := battle.w
	# A held cooldown can look freshly fired through several freeze ticks.
	# Count the actual simulation tick stamps instead.
	var stamp := w.tick - 1
	if battle.recipe == Battle.RAIL:
		if w.mx.lz_shot_tick == stamp:
			var lanes := {}
			for part in battle.reader.beams():
				if part.kind == LaserMods.K_MAIN:
					lanes[part.lane] = true
			shots.actions += 1
			shots.beam_lanes += lanes.size()
			if lanes.size() != battle.copies:
				_missing("beam_lanes_missing", lanes.size())
		return
	# These Seekers have no echo, trigger, split or repeat. ShotCap spends
	# exactly one entry per extra bolt in this tick. World.shot_count also
	# includes earlier live bolts, so use it only to detect overflows.
	var fired := w.shot_tick == stamp
	var used := 0
	if fired:
		shots.actions += 1
		shots.tick_cap_excess += maxi(0, w.shot_count - w.tuning.player_shots_max)
		if w.shot_count <= w.tuning.player_shots_max:
			used = 1 + w.shot_window[stamp % ShotCap.WINDOW]
	shots.emitted += used
	var i := battle.clock % ShotCap.WINDOW
	_volley += used - _rolling[i]
	_rolling[i] = used
	shots.peak_60_ticks = maxi(shots.peak_60_ticks, _volley)
	if used > ShotCap.per_attack(w) or _volley > w.slot_table.shots_per_second_max:
		_missing("cap_violations", used)
	if not fired:
		if used != 0:
			_missing("cap_violations", used)
		return
	shots.wanted += battle.copies
	if used == 0:
		shots.lost_primary += 1
		return
	var per_attack := mini(battle.copies, ShotCap.per_attack(w))
	shots.combined_attack += battle.copies - per_attack
	shots.combined_window += per_attack - used


## A visual reaching its documented end is normal. Count only live IDs missing
## before expiry. A full buffer can also discard a new ID within the same tick,
## so report every tick at capacity separately from known early removals.
func _power_marks(state: PowerState) -> void:
	var now := {}
	for mark in state.fx:
		now[mark.uid] = int(mark.born) + int(mark.duration)
	for id: int in _expiry:
		if state.clock < int(_expiry[id]) and not now.has(id):
			checks.fx_early_removals += 1
	_expiry = now
	checks.max_temporary_fx = maxi(checks.max_temporary_fx, now.size())
	if now.size() == PowerState.FX_LIMIT:
		checks.fx_full_ticks += 1


## Beam lanes share one root. Seekers can pierce, so distinguish damaging
## contacts from the unique roots that produced those contacts.
func _damage(ev: SimEvent, hero: int) -> void:
	if ev.amount_applied <= 0:
		return
	if ev.target_id == hero:
		_taken += ev.amount_applied
		return
	if ev.owner_id != hero:
		return
	_dealt += ev.amount_applied
	if ev.effect_id != &"" or not (ev.tags & SimEvent.TAG_PROJECTILE):
		return
	if ev.tags & (SimEvent.TAG_DOT | SimEvent.TAG_ABILITY | SimEvent.TAG_SKILL):
		return
	_hit_roots[ev.root_id] = true
	shots.damaging_roots = _hit_roots.size()
	shots.direct_contacts += 1
	shots.direct_dealt += ev.amount_applied


func tick(checkpoint: bool, detailed: bool) -> void:
	var w := battle.w
	_volley_tick()
	for ev in w.events_since(_event_cursor):
		if ev.kind == SimEvent.Kind.DAMAGE:
			_damage(ev, w.actors.ids[0])
		if ev.kind == SimEvent.Kind.KILL:
			_kills += 1
		if ev.kind == SimEvent.Kind.LIMIT:
			shots.limit_signals += 1
	_event_cursor = w.last_event_seq()
	if _dealt != w.damage_dealt or _taken != w.damage_taken:
		_missing("damage_mismatch", _event_cursor)
	if checkpoint:
		hashes[str(battle.clock)] = w.state_hash()
	if not detailed:
		return
	_power_marks(w.powers)
	# At 30 Hz some ticks are not presented. Check whether a complete
	# windup leading to a strike could disappear between rendered frames.
	var active := {}
	for i in battle.reader.telegraph_indices():
		if w.actors.state[i] != EnemyAi.State.WINDUP:
			continue
		var cue := battle.reader.telegraph_cue(i)
		if cue.is_empty():
			continue
		var id := w.actors.ids[i]
		active[id] = _windup.get(id, false)
		if not _windup.has(id):
			checks.began_windup += 1
	for id: int in _windup:
		if active.has(id) or _windup[id]:
			continue
		var idx := w.actors.index_of(id)
		if idx > 0 and not w.actors.dead[idx] and w.actors.state[idx] == EnemyAi.State.ACTIVE:
			_missing("unseen_strikes", id)
		else:
			checks.cancelled_unseen += 1
	_windup = active


## A batched actor keeps a detached root. Test the actual body position
## produced by the VAT batch instead of counting the retained root as shown.
func _visible_body(id: int) -> bool:
	var batch := view.actors.batch
	if batch != null and batch.has(id):
		return batch.is_visible_in_tree() and batch.body_at(id).is_finite()
	var crowd := view.actors.critters
	if crowd != null and crowd.has(id):
		return crowd.is_visible_in_tree()
	var model := view.actors.actor_node(id)
	if model == null or not model.is_visible_in_tree():
		return false
	if model.has_meta(&"avatar"):
		var player := model.get_meta(&"avatar") as PlayerAvatar
		var cloth := player.cloak if player.epic == null else player.epic.cape
		return player.hood.is_visible_in_tree() and cloth.is_visible_in_tree()
	var facing := model.get_meta(&"facing", model) as Node3D
	return facing != null and facing.is_visible_in_tree()


## SeekersView uses the content pack's held javelin, falling back to an
## individual needle when its family has no room. The hero pulse layer
## intentionally omits both paths.
func _visible_dart(darts: SeekersView, id: int) -> bool:
	var k := darts._dart_ids.find(id)
	if k < 0:
		return false
	var javelin := darts.hold.node(id)
	if is_instance_valid(javelin) and javelin.is_visible_in_tree():
		checks.dart_javelins += 1
		return true
	if darts._needles[k].is_visible_in_tree():
		checks.dart_needles += 1
		return true
	return false


func sync(detailed: bool) -> void:
	var r := view.reader
	if not detailed:
		# Timed runs count the real groups without recreating the warning
		# shapes, actor lookups or homing paths a second time.
		var hostile := 0
		for team in r.projectile_team_column():
			if team == ActorStore.TEAM_ENEMY:
				hostile += 1
		sync_counts = Vector3i(view.telegraphs.threats, view.telegraphs.count(), hostile)
		checks.syncs += 1
		checks.cue_samples += sync_counts.x
		checks.ground_samples += sync_counts.y
		checks.hostile_samples += sync_counts.z
		var fx := view.attack_forms
		if (
			sync_counts.y > 0
			and not fx._fusion_marks.is_empty()
			and not fx.power_fx.marks.is_empty()
		):
			checks.overlap_syncs += 1
		return
	checks.syncs += 1
	if not _visible_body(r.actor_id(0)):
		_missing("hero_missing", r.actor_id(0))
	var cloth := view.actors.shared_parts.contrast
	if cloth._applied > 0.0:
		checks.cloth_visible += 1
		checks.cloth_masked += int(cloth._used > 0)
	elif cloth._weight > 0.0:
		checks.cloth_yielded += 1
	sync_counts = Vector3i.ZERO
	for i in r.telegraph_indices():
		var cue := r.telegraph_cue(i)
		if cue.is_empty():
			continue
		sync_counts.x += 1
		var id := r.actor_id(i)
		if not cue.has("shape") or not cue.get("ground", true):
			checks.avatar_samples += 1
			if not _visible_body(id):
				_missing("avatar_missing", id)
			elif _windup.has(id):
				_windup[id] = true
			continue
		sync_counts.y += 1
		var node: Node3D = view.telegraphs._nodes.get(id)
		# This Ruins room uses ordinary warning geometry, without a
		# projected altar. Require the actual node to be attached and visible.
		if node == null or not node.is_visible_in_tree() or node.get_meta(&"shape") != cue.shape:
			_missing("ground_missing", id)
		elif _windup.has(id):
			_windup[id] = true
	if view.telegraphs.threats != sync_counts.x:
		_missing("threat_mismatch", view.telegraphs.threats)
	for i in r.projectile_count():
		var id := r.projectile_id(i)
		if r.projectile_team(i) == ActorStore.TEAM_PLAYER:
			# This loadout has no summoned projectiles.
			if battle.recipe == Battle.ROOST:
				checks.dart_samples += 1
				if not _visible_dart(view.seekers, id):
					_missing("dart_missing", id)
				else:
					_seen_darts[id] = true
					checks.dart_ids = _seen_darts.size()
			continue
		sync_counts.z += 1
		var plain := view.actors.projectile_node(id)
		if plain != null and plain.is_visible_in_tree():
			continue
		if not view.fireballs._now.has(id) or not view.fireballs.is_visible_in_tree():
			_missing("hostile_missing", id)
	checks.cue_samples += sync_counts.x
	checks.ground_samples += sync_counts.y
	checks.hostile_samples += sync_counts.z
	var forms := view.attack_forms
	var marks := forms.power_fx.marks
	var forge := forms._fusion_marks
	if sync_counts.y > 0 and not forge.is_empty() and not marks.is_empty():
		checks.overlap_syncs += 1
	for m in marks:
		powers[str(m.id)] = 1 + int(powers.get(str(m.id), 0))
	for m in forge:
		fusions[str(m.kind)] = 1 + int(fusions.get(str(m.kind), 0))
	if battle.recipe == Battle.RAIL:
		var expected := {}
		var seen := {}
		for beam in r.beams():
			if beam.get("kind") == &"main":
				expected[beam.lane] = true
		for k in view.laser._beams.size():
			var beam := view.laser._beams[k]
			if beam.get("kind") == &"main" and view.laser.tubes[k].is_visible_in_tree():
				seen[beam.lane] = true
				_seen_lanes[Vector2i(battle.w.mx.lz_shot_tick, beam.lane)] = true
				checks.lanes_seen = _seen_lanes.size()
		for lane: int in expected:
			if not seen.has(lane):
				_missing("beam_lanes_missing", lane)


## A registered fireball can be routed to a packed or native shader later
## in the frame. Every one still needs its readable outer edge at draw time.
func after_draw(fire: FireballViews) -> void:
	var expected := fire.count() + fire.lob_count() + fire.rain_count()
	if expected == 0:
		return
	var actual := 0
	for key: StringName in fire._drawn:
		var n := fire.ball_count(key)
		if n == 0 or not fire._sets.has(key):
			continue
		var rim: MultiMeshInstance3D = fire._sets[key].edge
		if rim.is_visible_in_tree() and rim.multimesh != null:
			actual += mini(n, rim.multimesh.visible_instance_count)
	checks.hostile_edge_samples += actual
	if actual < expected:
		_missing("hostile_edge_missing", expected - actual)


func budgets() -> Dictionary:
	var forms := view.attack_forms
	return {
		"mesh": forms.mesh_cap(),
		"particles": forms.particle_cap(),
		"live_bolts": forms.live_bolts_cap(),
		"needles": SeekersView.DARTS_MAX,
		"cached_effects": AttackFormCanvas.MAX_EFFECTS,
		"fusion_share": forms.mesh_cap() * 2 / 3,
		"bolt_reserve": forms.mesh_cap() / 4,
		"hero_sprites": HeroFxBudget.sprites_for(forms.density),
		"all_sprites": VfxCore.MAX_SPRITES,
		"lights": VfxCore.LIGHTS,
		"decals": VfxCore.DECALS,
		"power_effects": PowerState.FX_LIMIT,
	}


func sample() -> Dictionary:
	var forms := view.attack_forms
	var fx := forms.vfx
	var sprites := 0
	for pool: StringName in fx.pools:
		sprites += fx.used(pool)
	var used := forms.meshes_drawn()
	var sparks := forms.particles_drawn()
	var lights := fx.lights_on()
	if (
		used > forms.mesh_cap()
		or sparks > forms.particle_cap()
		or sprites > VfxCore.MAX_SPRITES
		or lights > VfxCore.LIGHTS
		or forms.budget.used > forms.budget.cap
	):
		_missing("cap_violations", used)
	var vat := view.actors.vat_crowd
	var impacts := forms.power_fx.impacts
	var sharing := forms.power_fx._present.y > 0
	var fused := 0
	if not forms._fusion_marks.is_empty():
		fused = forms.mesh_cap() * 2 / 3 - forms._fusion_fx._left
	return {
		"enemies": battle.reader.enemies_alive(),
		"vat_instances": vat.count() if vat != null else 0,
		"cues": sync_counts.x,
		"ground": sync_counts.y,
		"hostile_shots": sync_counts.z,
		"tubes": view.laser.shown,
		"darts": view.seekers.darts,
		"tubes_joined": maxi(0, view.laser.points_shown - 2 * view.laser.shown),
		"power_marks": forms.power_fx.marks.size(),
		"fusion_marks": forms._fusion_marks.size(),
		"fusion_meshes": fused,
		"meshes": used,
		"particles": sparks,
		"links_joined": impacts.links_combined if sharing else 0,
		"links_omitted": impacts.links_thinned if sharing else 0,
		"live_bolts": forms.live_count(),
		"effects": forms.effect_count(),
		"cloth_weight": view.actors.shared_parts.contrast._applied,
		"hero_alpha": forms.budget.alpha,
		"hero_sprites": forms.budget.used,
		"hero_dimmed": forms.budget.dimmed,
		"hero_skipped": forms.budget.skipped,
		"sprites": sprites,
		"sprites_asked": fx.sprites_asked,
		"bursts_asked": fx.bursts_asked,
		"bursts_kept": fx.bursts_drawn,
		"bursts_merged": fx.bursts_merged,
		"bursts_skipped": fx.bursts_skipped,
		"lights_asked": fx.lights_asked(),
		"lights": lights,
		"lights_merged": fx.lights_merged,
		"status_lights_dropped": fx.status_lights_dropped,
		"pieces_thinned": fx.pieces_thinned,
		"decals": fx.marks(),
	}


func result() -> Dictionary:
	var w := battle.w
	return {
		"hashes": hashes,
		"damage_dealt": str(w.damage_dealt),
		"damage_taken": str(w.damage_taken),
		"kills": _kills,
		"shots": shots,
		"config": battle.config,
		"checks": checks,
		"errors": errors,
		"budgets": budgets(),
		"bursts_merged_total": view.attack_forms.bursts_merged,
		"bursts_dropped_total": view.attack_forms.bursts_dropped,
		"armour_weak_sparks_merged": view.hit_feel.merged_sparks,
		"impact_rows_added": view.hit_feel.impacts.added,
		"impact_rows_merged": view.hit_feel.impacts.merged,
		"impact_rows_dropped": view.hit_feel.impacts.dropped,
		"power_sync_samples": powers,
		"fusion_sync_samples": fusions,
	}
