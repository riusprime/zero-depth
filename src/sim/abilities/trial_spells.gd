# gdlint: disable=max-public-methods
class_name TrialSpells
extends RefCounted
## Run-local spell behaviour for The Trials. Only an arena World holds one of these.
## Positions are in simulation metres. Durations, pulses and delayed copies all use World.tick.

const CINDER_WHEEL := TrialSpellBook.CINDER_WHEEL
const FURNACE_WALL := TrialSpellBook.FURNACE_WALL
const HAIL_VOLLEY := TrialSpellBook.HAIL_VOLLEY
const GLACIER_GATE := TrialSpellBook.GLACIER_GATE
const ARC_LASH := TrialSpellBook.ARC_LASH
const THUNDERSTEP := TrialSpellBook.THUNDERSTEP
const ACID_FAN := TrialSpellBook.ACID_FAN
const BLIGHT_BLOOM := TrialSpellBook.BLIGHT_BLOOM
const CRESCENT_BLADES := TrialSpellBook.CRESCENT_BLADES
const RED_THREAD := TrialSpellBook.RED_THREAD
const SECOND := SimTick.TICKS_PER_SECOND
const THREAD_LIFE := 2 * SECOND
const THREAD_POWER := 75
const IMAGE_LIFE := 3 * SECOND
const ECHO_DELAY := 21
const CAST_GAP := 36
const SLOT_DELAY := 90
const RETURN_DELAY := 36
const CONDUIT_HITS := 6
const FENCE_LIFE := 3 * SECOND
const TRAIL_LIFE := 90
const TRAIL_PERIOD := 24
const TOUCH_M := 0.9
const WIRE_HALF_M := 0.43
const BRIDGE_HALF_M := 0.68
const TRAIL_HALF_M := 0.58
const PULL_TICKS := 12
const CARDS := (
	[
		&"first_light",
		&"pilgrims_thread",
		&"fork",
		&"afterburn",
		&"still_image",
		&"ice_bridge",
		&"slingshot",
		&"live_wire",
		&"bait",
		&"second_sky",
		&"rapid_conduit",
		&"storm_chain",
		&"heartbloom",
		&"thorn_fence",
		&"crosscut",
		&"ice_return",
		&"corrosive_pull",
		&"toxic_burst",
		&"static_tide",
		&"chain_field",
		&"storm_eye",
		&"deep_freeze",
	]
	+ TrialSpellBook.MUTATIONS
)

var forms := TrialSpellForms.new()
var shots := TrialSpellShots.new()
var ports := TrialSpellPorts.new()
var extra_shots: PackedInt32Array = PackedInt32Array()
var orb_rim_m: float
var cooldown_multiplier := 1.0
var damage_multiplier := 1.0
var mastered := PackedInt32Array()
var ranks: Dictionary[int, int] = {}
var frenzied_until := 0
var paused := true
## Read-only feedback for the spell row. These ticks never affect combat.
var last_trigger: Dictionary[StringName, int] = {}
var conduit_charge: int:
	get:
		return _conduit
var sky_jumps: int:
	get:
		return 2 if _cards.has(&"storm_chain") else 1
var _cards: Array[StringName] = []
var _echo_ready := false
var _next_natural := 0
var _conduit := 0
var _instant := -1
var _echoes: Array[Vector3i] = []  # due tick, slot, original cast
var _last_pos := Vector2.ZERO
var _was_dashing := false
var _origin := Vector2.ZERO
var _end := Vector2.ZERO
var _thread_end := 0
var _thread_refund := false
var _image_end := 0
var _image_cast := -1
var _echo_origin := Vector2.ZERO
var _forked: Dictionary[int, bool] = {}
var _trails: Dictionary[int, Trail] = {}
var _returning: Dictionary[int, IceShard] = {}
## A group is one natural cast, including its echoes, pulse hits and forked balls.
var _group: Dictionary[int, int] = {}
var _hits: Dictionary[int, PackedInt32Array] = {}
var _projectile_hits: Dictionary[int, PackedInt32Array] = {}
var _feats := 0
var _prune_at := 0


class Trail:
	var start: Vector2
	var tip: Vector2
	var until: int
	var next: int
	var level: int


class IceShard:
	var at: Vector2
	var due: int
	var damage: int


func _init(arena_radius: float) -> void:
	orb_rim_m = arena_radius - 0.5


func install_tables(w: World) -> void:
	TrialSpellBook.install(w)


## The build and its multipliers survive the pause. Nothing still on the floor crosses it.
func begin_wave(w: World, owned: Array) -> void:
	clear_phase(w)
	# Changing to the blade regenerates ItemMods, including the element limits.
	# Apply the court's defaults after the weapon and abilities have been chosen.
	if Spells.table(w, CINDER_WHEEL) != null:
		TrialSpellBook.enable_statuses(w)
	paused = false
	_cards.clear()
	for card: StringName in CARDS:
		if owned.has(card):
			_cards.append(card)
	_echo_ready = _cards.has(&"first_light")
	# A winning blow can trigger Frenzy. Its remaining combat ticks survive the draft.
	if frenzied_until <= w.tick:
		frenzied_until = 0
	for s in w.spell_slots.size():
		w.spell_cd[s] = 1 + s * 60 if frenzied_until > w.tick else 18 + s * SLOT_DELAY


## Altars never inherit a projectile, delayed hit, damaging surface or particle cue.
## Pause the runner too, in case the Keeper can still move between waves.
func clear_phase(w: World) -> void:
	paused = true
	forms.clear()
	shots.clear()
	ports.clear()
	last_trigger.clear()
	_echo_ready = false
	_next_natural = w.tick
	_conduit = 0
	_instant = -1
	_echoes.clear()
	_forked.clear()
	_trails.clear()
	_returning.clear()
	_group.clear()
	_hits.clear()
	_projectile_hits.clear()
	_feats = 0
	_prune_at = w.tick + SECOND
	_was_dashing = false
	_last_pos = w.player_pos()
	_origin = _last_pos
	_end = _last_pos
	_thread_end = 0
	_thread_refund = false
	_image_end = 0
	_image_cast = -1
	_echo_origin = Vector2.ZERO
	_clear_effects(w)
	Spells.pad(w)
	w.spell_cd.fill(0)
	w.spell_cast_tick.fill(-1)


func _clear_effects(w: World) -> void:
	w.spell_ball_pos.clear()
	w.spell_ball_to.clear()
	w.spell_ball_spell.clear()
	w.spell_ball_level.clear()
	w.spell_ball_root.clear()
	w.spell_push_id.clear()
	w.spell_push_dir.clear()
	w.spell_push_step.clear()
	w.spell_push_left.clear()
	w.spell_hold_id.clear()
	w.spell_hold_t.clear()
	w.spell_hold_permille.clear()
	w.spell_fx_kind.clear()
	w.spell_fx_tick.clear()
	w.spell_fx_from.clear()
	w.spell_fx_to.clear()
	w.spell_fx_size.clear()
	w.spell_fx_spell.clear()
	while not w.spell_zone_kind.is_empty():
		SpellZones._remove(w, w.spell_zone_kind.size() - 1)


func cooldown(t: SpellTable) -> int:
	return cooldown_at(t, cooldown_multiplier)


static func cooldown_at(t: SpellTable, multiplier: float) -> int:
	# Keep the longer windup for Meteor. The ordinary spell tables stay read-only.
	return maxi(3 * SECOND, roundi(t.cooldown_ticks * 0.55 * multiplier))


## Time a dash to power a pending impact or an already active spell zone.
func thread_multiplier(tick: int) -> float:
	return 1.0 + THREAD_POWER / 100.0 if tick >= 0 and tick < _thread_end else 1.0


## Apply the bonuses at impact. Copies and pulses inherit the same power
## without compounding it when the initial spell creates the effect.
func damage(spell: int, base: int, tick := -1) -> int:
	var rank := maxi(0, ranks.get(spell, 0))
	var mastery := 1.4 if mastered.has(spell) else 1.0
	var power := damage_multiplier * thread_multiplier(tick)
	return roundi(base * power * mastery * (1.0 + 0.25 * rank))


func frenzy(w: World) -> void:
	frenzied_until = w.tick + 6 * SECOND
	for s in w.spell_cd.size():
		w.spell_cd[s] = mini(w.spell_cd[s], 1 + s * SECOND)


## First Light and a Dusk Mirror dodge share one place. Frenzy can still add a second copy.
func queue_echo() -> void:
	if not paused:
		_echo_ready = true


## In this mode only the Pulse Gun's side shots carry both flags.
func is_side_bolt(p: ProjectileStore, i: int) -> bool:
	return (
		not extra_shots.is_empty()
		and p.team[i] == ActorStore.TEAM_PLAYER
		and p.second_of(i) == (ProjectileStore.SECONDARY | ProjectileStore.REPEAT)
	)


## Keep a piercing wave from cutting a moving body twice. The bonus bolts
## of a gun volley also share a root, independent from the full-power centre.
func already_hit(root: int, target: int) -> bool:
	if not _projectile_hits.has(root):
		_projectile_hits[root] = PackedInt32Array()
	var targets := _projectile_hits[root]
	if targets.has(target):
		return true
	targets.append(target)
	return false


## A Scatter Blast can serve as the finisher for a gun build. All pellets
## share one root, so a single blast can flare each burning patch only once.
func skill_hit(w: World, event: SimEvent) -> void:
	if not paused and event.tags & SimEvent.TAG_PROJECTILE:
		forms.finish(w, event.target_id)
		ports.flare(w, event.root_id)


## Only the weapon handler calls this. The strike carries TAG_ABILITY, never a weapon tag.
func weapon_hit(w: World, id: int, event: SimEvent = null) -> void:
	if paused:
		return
	var finishing := (
		event != null
		and event.tags & SimEvent.TAG_MELEE
		and event.root_id == w.swing_root
		and PlayerKit.is_finisher(w, w.combo_step)
	)
	forms.weapon_hit(w, event)
	if finishing:
		forms.finish(w, id)
		ports.flare(w, event.root_id)
	if event != null and event.tags & SimEvent.TAG_CRIT:
		ports.mark_critical(w, id)
	if event != null and (finishing or event.tags & SimEvent.TAG_PROJECTILE):
		shots.splashback(w, id, event.pos)
	if not _cards.has(&"rapid_conduit") or not Spells.held(w, Spells.SKY_STRIKE):
		return
	_conduit += 1
	if _conduit < CONDUIT_HITS:
		return
	_conduit = 0
	var t := Spells.table(w, Spells.SKY_STRIKE)
	var i := w.actors.index_of(id)
	if not Spells.target(w, i):
		i = Spells.nearest(w, w.player_pos(), t.reach_m, PackedInt32Array())
	if i < 0:
		return
	last_trigger[&"rapid_conduit"] = w.tick
	var jumps := sky_jumps if _cards.has(&"storm_chain") else 0
	Spells.sky_bolt(w, t, Spells.level(w, t.spell), i, jumps)


func take_feats() -> int:
	var count := _feats
	_feats = 0
	return count


func register_hit(source: int, id: int) -> void:
	var cast_id: int = _group.get(source, _instant)
	if _instant >= 0:
		_activate(cast_id)
	if not _hits.has(cast_id):
		return
	var targets := _hits[cast_id]
	if targets.size() == 3 or targets.has(id):
		return
	targets.append(id)
	if targets.size() == 3:
		_feats += 1


func _activate(cast_id: int) -> void:
	if not _hits.has(cast_id):
		_hits[cast_id] = PackedInt32Array()


## A shared cooldown reset can leave every slot ready at once. Start just after
## the last natural cast, skipping spells without targets. Use the existing
## hashed timestamps so repeats and weapon procs cannot steal a turn.
func first_slot(w: World) -> int:
	if w.tick < _next_natural:
		return 0
	var latest := -1
	var first := 0
	for slot in w.spell_cast_tick.size():
		if w.spell_cast_tick[slot] > latest:
			latest = w.spell_cast_tick[slot]
			first = slot + 1
	return first if first < w.spell_slots.size() else 0


## Only the successful natural cast advances the slot, spends First Light or schedules copies.
func cast(w: World, slot: int, t: SpellTable, parent := -1) -> bool:
	if paused or (parent < 0 and w.tick < _next_natural):
		return false
	var balls := w.spell_ball_root.size()
	var zones := w.spell_zone_root.size()
	# The cast gap permits only one natural cast per tick, independent of slot count.
	var cast_id := w.tick if parent < 0 else parent
	var image := _image_end > w.tick if parent < 0 else _image_cast == cast_id
	if t.spell >= CINDER_WHEEL:
		var projectile := t.spell in [HAIL_VOLLEY, ACID_FAN, CRESCENT_BLADES]
		var started := (
			shots.cast(w, t, cast_id, parent < 0) if projectile else forms.cast(w, t, cast_id)
		)
		if not started:
			return false
	elif t.spell == Spells.FROST_NOVA and (_cards.has(&"ice_bridge") or image):
		if not _nova(w, t, w.spell_levels[slot], cast_id, image):
			return false
	elif (
		t.spell == Spells.BLOOD_THORNS and (_cards.has(&"heartbloom") or _cards.has(&"thorn_fence"))
	):
		if not _thorns(w, t, w.spell_levels[slot], cast_id):
			return false
	else:
		# Lances and sky bolts land synchronously. Attribute the original and the
		# new branch hits to this same cast while the normal spell runner resolves.
		if (
			(t.spell == Spells.SKY_STRIKE and _cards.has(&"storm_chain"))
			or (
				t.spell == Spells.ICE_LANCES
				and (_cards.has(&"crosscut") or _cards.has(&"ice_return"))
			)
		):
			_instant = cast_id
		if t.spell == Spells.LEECH:
			ports.prime_leech(w, t, w.spell_levels[slot])
		var fired := Spells.cast(w, slot, t)
		_instant = -1
		if not fired:
			return false
		if parent < 0 and not extra_shots.is_empty():
			shots.extras(w, t, w.spell_levels[slot], balls, cast_id)
	for b in range(balls, w.spell_ball_root.size()):
		_group[w.spell_ball_root[b]] = cast_id
	for k in range(zones, w.spell_zone_root.size()):
		_group[w.spell_zone_root[k]] = cast_id
		ports.started(w, k, parent < 0)
	if (
		(t.spell == Spells.FIREBALL and _cards.has(&"afterburn"))
		or (t.spell == Spells.METEOR and _cards.has(&"second_sky"))
		or (t.spell == Spells.BALL_LIGHTNING and _cards.has(&"live_wire"))
		or (t.spell == Spells.BLIZZARD and (_cards.has(&"storm_eye") or _cards.has(&"deep_freeze")))
		or (
			t.spell == Spells.STATIC_FIELD
			and (_cards.has(&"static_tide") or _cards.has(&"chain_field"))
		)
		or (t.spell == Spells.VENOM_ORB and _cards.has(&"corrosive_pull"))
		or (
			t.spell
			in [
				Spells.BURNING_GROUND,
				Spells.TOXIC_CLOUD,
				Spells.SPITTER_VINE,
				Spells.LEECH,
				Spells.HEMORRHAGE
			]
		)
	):
		_activate(cast_id)
	if parent < 0:
		var copies := int(_echo_ready) + int(w.tick < frenzied_until)
		_echo_ready = false
		_next_natural = w.tick + maxi(CAST_GAP, ECHO_DELAY * copies + 12)
		for i in copies:
			_echoes.append(Vector3i(w.tick + (i + 1) * ECHO_DELAY, slot, cast_id))
	return true


func advance(w: World) -> void:
	# Hit-stop can skip the exact deadline. Prune on the first resumed combat tick.
	if w.tick >= _prune_at:
		_forget_finished(w)
		_prune_at = w.tick + SECOND
	if w.is_dashing():
		if not _was_dashing:
			_origin = _last_pos
			_thread_refund = _cards.has(&"pilgrims_thread")
			if _cards.has(&"still_image"):
				_image_end = w.tick + w.dash_ticks_left - 1 + IMAGE_LIFE
		_end = w.player_pos()
		if _cards.has(&"pilgrims_thread"):
			_thread_end = w.tick + THREAD_LIFE
	forms.advance(w)
	shots.advance(w)
	ports.advance(w)
	_was_dashing = w.is_dashing()
	_last_pos = w.player_pos()
	_burn(w)
	if w.player_dead():
		return
	_recall(w)
	for i in range(_echoes.size() - 1, -1, -1):
		var copy := _echoes[i]
		if w.tick < copy.x:
			continue
		_echoes.remove_at(i)
		cast(w, copy.y, Spells.table(w, w.spell_slots[copy.y]), copy.z)


## A long champion fight only needs the attribution of live effects and queued copies.
func _forget_finished(w: World) -> void:
	for id: int in _projectile_hits.keys():
		if not w.projectiles.root_id.has(id):
			_projectile_hits.erase(id)
	var active := {}
	for root: int in _group.keys():
		if (
			_trails.has(root)
			or _returning.has(root)
			or w.spell_ball_root.has(root)
			or w.spell_zone_root.has(root)
			or forms.keeps(root)
			or shots.keeps(root)
			or ports.keeps(root)
		):
			active[_group[root]] = true
		else:
			_group.erase(root)
			_forked.erase(root)
	for copy in _echoes:
		active[copy.z] = true
	for cast_id: int in _hits.keys():
		if not active.has(cast_id):
			_hits.erase(cast_id)


func _touch(w: World, point: Vector2) -> bool:
	if w.is_dashing() and point.distance_squared_to(w.player_pos()) <= TOUCH_M * TOUCH_M:
		return true
	return w.tick < _thread_end and _on_line(point, _origin, _end, TOUCH_M)


static func _on_line(p: Vector2, a: Vector2, b: Vector2, width: float) -> bool:
	var d := b - a
	var u := clampf((p - a).dot(d) / maxf(0.00001, d.length_squared()), 0.0, 1.0)
	return p.distance_squared_to(a + u * d) <= width * width


## The cast's centre keeps its target. The two outer rays turn by about 25 degrees.
## All three travel the remaining distance, so a late fork concentrates the impact.
func fireball_step(w: World, b: int, t: SpellTable) -> float:
	var root := w.spell_ball_root[b]
	if shots.is_extra(root):
		return t.speed_m_tick * 0.72
	var at := w.spell_ball_pos[b]
	var to := w.spell_ball_to[b]
	var level := w.spell_ball_level[b]
	if _cards.has(&"fork") and not _forked.has(root) and _touch(w, at):
		last_trigger[&"fork"] = w.tick
		# Spend the refund once per dash, even when an echo crosses the same thread.
		if _thread_refund:
			_thread_refund = false
			w.dash_cooldown_left = maxi(0, w.dash_cooldown_left - w.player.dash_cooldown_ticks / 2)
		var cast_id: int = _group.get(root, root)
		_group[root] = cast_id
		_activate(cast_id)
		_forked[root] = true
		var d := to - at
		for side in [-1, 1]:
			var ray := d * 0.9063 + d.orthogonal() * (0.4226 * float(side))
			Spells.throw_ball(w, t, level, at, at + ray)
			var child := w.spell_ball_root[-1]
			_forked[child] = true
			_group[child] = cast_id
	if _cards.has(&"afterburn"):
		if not _trails.has(root):
			last_trigger[&"afterburn"] = w.tick
			var trail := Trail.new()
			trail.start = at
			trail.next = w.tick + 6
			trail.level = level
			_trails[root] = trail
		_trails[root].tip = at
		_trails[root].until = w.tick + TRAIL_LIFE
	# Give the Keeper time to see the glint and cross a short flight.
	return t.speed_m_tick * 0.72


func _burn(w: World) -> void:
	if _trails.is_empty():
		return
	var t := Spells.table(w, Spells.FIREBALL)
	for root: int in _trails.keys():
		var trail := _trails[root]
		if w.tick >= trail.until:
			_trails.erase(root)
		elif w.tick >= trail.next:
			trail.next = w.tick + TRAIL_PERIOD
			var damage := maxi(1, roundi(SpellTable.at_i(t.damage, trail.level) * 0.2))
			_line_hit(w, t, root, damage, trail.start, trail.tip, TRAIL_HALF_M)


func _line_hit(
	w: World, t: SpellTable, source: int, damage: int, a: Vector2, b: Vector2, width: float
) -> void:
	var root := w.take_root()
	for i in range(1, w.actors.size()):
		if Spells.target(w, i) and _on_line(w.actors.pos(i), a, b, width + w.actors.radius[i]):
			Spells.hit(w, i, damage, root, a, t, &"", source)
			Spells.status(w, i, t, root)


func zone_step(w: World, k: int, t: SpellTable) -> void:
	if w.spell_zone_kind[k] == SpellZones.METEOR_MARK:
		_track_bait(w, k)
	elif w.tick < w.spell_zone_end[k]:
		match w.spell_zone_kind[k]:
			SpellZones.ORB:
				_move_orb(w, k, t)
			SpellZones.POOL:
				if t.spell == Spells.VENOM_ORB and w.spell_zone_aux[k] != 2:
					_pool(w, k, t)
			SpellZones.PUFF, SpellZones.VINE:
				ports.zone_step(w, k)
			SpellZones.BLIZZARD:
				_blizzard(w, k, t)
			SpellZones.STATIC:
				_field(w, k, t)


func _move_orb(w: World, k: int, t: SpellTable) -> void:
	var at := w.spell_zone_pos[k]
	var source := w.spell_zone_root[k]
	if _cards.has(&"slingshot") and w.spell_zone_aux[k] == 0 and _touch(w, at):
		last_trigger[&"slingshot"] = w.tick
		w.spell_zone_aux[k] = 1
		w.spell_zone_end[k] = w.tick + SpellTable.at_i(t.ticks, w.spell_zone_level[k], 240)
		var dir := w.dash_dir if w.is_dashing() else (_end - _origin).normalized()
		w.spell_zone_vel[k] = dir * (t.speed_m_tick * 2.5)
		if _group.has(source):
			_activate(_group[source])
		Spells.fx(w, Spells.FX_DISCHARGE, at, at, 1.0, t.spell)
	# A launched orb stays visible and useful even on a dash near the boundary.
	var centre := w.floor_layout.start_pos if w.floor_layout != null else Vector2.ZERO
	var d := at - centre
	if d.length_squared() > orb_rim_m * orb_rim_m:
		var normal := d.normalized()
		at = centre + normal * orb_rim_m
		w.spell_zone_pos[k] = at
		var velocity := w.spell_zone_vel[k]
		if velocity.dot(normal) > 0.0:
			w.spell_zone_vel[k] = velocity - 2.0 * velocity.dot(normal) * normal
	if _cards.has(&"live_wire") and w.spell_zone_next[k] <= w.tick:
		last_trigger[&"live_wire"] = w.tick
		_line_hit(w, t, source, w.spell_zone_dmg[k], w.player_pos(), at, WIRE_HALF_M)


## A dash-origin Nova can fire even if the Keeper already escaped the pack.
func _nova(w: World, t: SpellTable, lv: int, cast_id: int, image: bool) -> bool:
	var radius := SpellTable.at_f(t.radius_m, lv, 3.5)
	var at := w.player_pos()
	var near := Spells.enemies_within(w, at, radius)
	var origin := _echo_origin if _image_cast == cast_id else _origin
	var far := Spells.enemies_within(w, origin, radius) if image else PackedInt32Array()
	var bridge := _cards.has(&"ice_bridge")
	var reach := minf(t.reach_m, w.aim_dist_cm * 0.01) if w.aim_dist_cm > 0 else t.reach_m
	var aim := at + Kin.dir(w.aim_angle) * reach
	var waves: Dictionary[int, int] = {}
	if bridge:
		for i in range(1, w.actors.size()):
			if not Spells.target(w, i):
				continue
			var p := w.actors.pos(i)
			var width := BRIDGE_HALF_M + w.actors.radius[i]
			var n := int(_on_line(p, at, aim, width))
			if image and _on_line(p, origin, aim, width):
				n += 1
			if n > 0:
				waves[w.actors.ids[i]] = n
	if near.is_empty() and far.is_empty() and waves.is_empty():
		return false
	var root := w.take_root()
	_group[root] = cast_id
	_activate(cast_id)
	Spells.nova_ring(w, t, lv, at, near, root)
	if image:
		last_trigger[&"still_image"] = w.tick
		# Spend the image once. An echo can repeat that cast without stealing a later dash.
		if _image_cast != cast_id:
			_image_end = 0
			_image_cast = cast_id
			_echo_origin = origin
		Spells.nova_ring(w, t, lv, origin, far, root)
	if bridge:
		last_trigger[&"ice_bridge"] = w.tick
		Spells.fx(w, Spells.FX_LANCE, at, aim, 0.0, t.spell)
		if image:
			Spells.fx(w, Spells.FX_LANCE, origin, aim, 0.0, t.spell)
		_bridge(w, t, lv, root, waves)
	return true


func _bridge(w: World, t: SpellTable, lv: int, root: int, waves: Dictionary[int, int]) -> void:
	var dmg := SpellTable.at_i(t.damage, lv)
	for id in waves:
		var i := w.actors.index_of(id)
		if not Spells.target(w, i):
			continue
		var at := w.actors.pos(i)
		if waves[id] == 2:
			w.actors.frozen_t[i] = 0
			Spells.fx(w, Spells.FX_SHATTER, at, at, 1.0, t.spell)
			Spells.hit(w, i, dmg * 2, root, at, t, Spells.EFFECT_SHATTER)
		else:
			Spells.hit(w, i, maxi(1, dmg / 2), root, at, t)
			Spells.freeze(w, i, SpellTable.at_i(t.ticks, lv, SECOND), root, t)


## Mark counters are private to the meteor kind. aux records entry/exit. aux2 marks a repeat.
func _track_bait(w: World, k: int) -> void:
	if not _cards.has(&"bait"):
		return
	var at := w.spell_zone_pos[k]
	var r := w.spell_zone_r[k]
	var inside := w.player_pos().distance_squared_to(at) <= r * r
	if inside and w.spell_zone_aux[k] == 0:
		w.spell_zone_aux[k] = 1
	elif not inside and w.spell_zone_aux[k] == 1:
		last_trigger[&"bait"] = w.tick
		w.spell_zone_aux[k] = 2
		var root := w.spell_zone_root[k]
		if _group.has(root):
			_activate(_group[root])
	# Hit-stop can skip the exact landing tick. Resolve an overdue mark with
	# the final pull, never with a zero divisor or a reversed direction.
	var left := maxi(0, w.spell_zone_end[k] - w.tick)
	if w.spell_zone_aux[k] != 2 or left >= PULL_TICKS:
		return
	for i in Spells.enemies_within(w, at, r + 2.5):
		if BossAi.is_boss_kind(w.actors.kinds[i]):
			continue
		if ElitePatterns.braced(w.actors, i):
			continue
		var p := w.actors.pos(i)
		var pull := 0.5 if EliteAi.is_elite_kind(w.actors.kinds[i]) else 0.86
		w.actors.set_pos(i, p + (at - p) * (pull / float(1 + left)))


func repeat_meteor(w: World, k: int, t: SpellTable) -> void:
	if not _cards.has(&"second_sky") or w.spell_zone_aux2[k] != 0:
		return
	var second := SpellZones.add(
		w,
		SpellZones.METEOR_MARK,
		t,
		w.spell_zone_level[k],
		w.player_pos(),
		w.spell_zone_r[k],
		t.delay_ticks,
		w.spell_zone_dmg[k],
		SpellZones.NEVER
	)
	if second >= 0:
		last_trigger[&"second_sky"] = w.tick
		w.spell_zone_aux2[second] = 1
		inherit_root(w.spell_zone_root[k], w.spell_zone_root[second])


func inherit_root(parent: int, child: int) -> void:
	if _group.has(parent):
		_group[child] = _group[parent]


func _thorns(w: World, t: SpellTable, lv: int, cast_id: int) -> bool:
	var at := w.player_pos()
	var r := SpellTable.at_f(t.radius_m, lv, 4.0)
	if Spells.enemies_within(w, at, r).is_empty():
		return false
	var root := w.take_root()
	_group[root] = cast_id
	_activate(cast_id)
	var heart := _cards.has(&"heartbloom")
	var inner := 0.0 if heart else t.inner_m
	Spells.fx(w, Spells.FX_THORNS, at, at, r, t.spell)
	var count := SpellZones.ring(w, t, at, inner, r, SpellTable.at_i(t.damage, lv), root)
	if heart and count > 0 and not w.player_dead():
		last_trigger[&"heartbloom"] = w.tick
		var a := w.actors
		var gain := mini(mini(3, count), a.max_hp[0] - a.hp[0])
		if gain > 0:
			a.hp[0] += gain
			var e := w.emit_event(SimEvent.Kind.HEAL, a.ids[0], a.ids[0], a.ids[0], at)
			e.root_id = root
			e.amount = gain
			e.amount_applied = gain
			e.effect_id = t.id
	if _cards.has(&"thorn_fence"):
		last_trigger[&"thorn_fence"] = w.tick
		SpellZones.add(
			w, SpellZones.THORN_WALL, t, lv, at, r, FENCE_LIFE, t.bonus_damage, t.period_ticks
		)
	return true


## Each piercing lance has exactly one endpoint. Its side shards and its returning blade
## are line hits, never new casts, so neither can produce extra lances of its own.
func ice_lance(
	w: World, t: SpellTable, root: int, from: Vector2, at: Vector2, damage_base: int
) -> void:
	if _instant < 0:
		return
	_group[root] = _instant
	var dmg := maxi(1, roundi(damage_base * 0.6))
	if _cards.has(&"crosscut"):
		last_trigger[&"crosscut"] = w.tick
		var d := at - from
		var axis := d.normalized() if d.length_squared() > 0.0 else Kin.dir(w.aim_angle)
		var side := axis.orthogonal() * 3.2
		Spells.fx(w, Spells.FX_LANCE, at, at + side, 0.0, t.spell)
		Spells.fx(w, Spells.FX_LANCE, at, at - side, 0.0, t.spell)
		_line_hit(w, t, root, dmg, at - side, at + side, Spells.LINE_HALF_M)
	if _cards.has(&"ice_return"):
		var shard := IceShard.new()
		shard.at = at
		shard.due = w.tick + RETURN_DELAY
		shard.damage = dmg
		_returning[root] = shard


func _recall(w: World) -> void:
	if _returning.is_empty():
		return
	var t := Spells.table(w, Spells.ICE_LANCES)
	for root: int in _returning.keys():
		var shard := _returning[root]
		if w.tick < shard.due:
			continue
		_returning.erase(root)
		last_trigger[&"ice_return"] = w.tick
		Spells.fx(w, Spells.FX_LANCE, shard.at, w.player_pos(), 0.0, t.spell)
		_line_hit(w, t, root, shard.damage, shard.at, w.player_pos(), Spells.LINE_HALF_M)


func _pool(w: World, k: int, t: SpellTable) -> void:
	var at := w.spell_zone_pos[k]
	var r := w.spell_zone_r[k]
	if _cards.has(&"corrosive_pull"):
		for i in Spells.enemies_within(w, at, r + 1.5):
			var kind := w.actors.kinds[i]
			if BossAi.is_boss_kind(kind):
				continue
			if ElitePatterns.braced(w.actors, i):
				continue
			last_trigger[&"corrosive_pull"] = w.tick
			var d := at - w.actors.pos(i)
			var speed := 0.018 if EliteAi.is_elite_kind(kind) else 0.036
			w.actors.set_pos(i, w.actors.pos(i) + d * (speed / maxf(speed, Kin.length(d))))
	if (
		not _cards.has(&"toxic_burst")
		or not w.is_dashing()
		or at.distance_squared_to(w.player_pos()) > r * r
	):
		return
	var root := w.spell_zone_root[k]
	if _group.has(root):
		_activate(_group[root])
	w.spell_zone_end[k] = w.tick
	last_trigger[&"toxic_burst"] = w.tick
	var blast := r * 1.6
	Spells.fx(w, Spells.FX_DISCHARGE, at, at, blast, t.spell)
	SpellZones._area(w, t, at, blast, w.spell_zone_dmg[k] * 6, w.take_root(), root)


func _field(w: World, k: int, t: SpellTable) -> void:
	var lv := w.spell_zone_level[k]
	var at := w.spell_zone_pos[k]
	if _cards.has(&"static_tide"):
		last_trigger[&"static_tide"] = w.tick
		var life := SpellTable.at_i(t.ticks, lv, 240)
		var left := float(w.spell_zone_end[k] - w.tick) / maxi(1, life)
		var scale := 2.0 - absf(2.0 * left - 1.0)
		w.spell_zone_r[k] = SpellTable.at_f(t.radius_m, lv, 2.5) * scale
	if not _cards.has(&"chain_field") or w.spell_zone_next[k] > w.tick:
		return
	var r := w.spell_zone_r[k]
	var skip := PackedInt32Array()
	for i in Spells.enemies_within(w, at, r):
		skip.append(w.actors.ids[i])
	var target := Spells.nearest(w, at, r + 3.5, skip)
	if target < 0:
		return
	var to := w.actors.pos(target)
	last_trigger[&"chain_field"] = w.tick
	var from := at + (to - at).normalized() * r
	var root := w.take_root()
	Spells.fx(w, Spells.FX_ZAP, from, to, 0.0, t.spell)
	Spells.hit(w, target, w.spell_zone_dmg[k], root, from, t, &"", w.spell_zone_root[k])
	Spells.status(w, target, t, root)


func _blizzard(w: World, k: int, t: SpellTable) -> void:
	var at := w.spell_zone_pos[k]
	if _cards.has(&"storm_eye"):
		last_trigger[&"storm_eye"] = w.tick
		var reach := minf(t.reach_m, w.aim_dist_cm * 0.01) if w.aim_dist_cm > 0 else t.reach_m
		var aim := w.player_pos() + Kin.dir(w.aim_angle) * reach
		var centre := w.floor_layout.start_pos if w.floor_layout != null else Vector2.ZERO
		var offset := aim - centre
		if offset.length_squared() > orb_rim_m * orb_rim_m:
			aim = centre + offset.normalized() * orb_rim_m
		var d := aim - at
		var speed := 4.5 / SECOND
		at += d * (speed / maxf(speed, Kin.length(d)))
		w.spell_zone_pos[k] = at
	if not _cards.has(&"deep_freeze") or w.spell_zone_next[k] > w.tick:
		return
	w.spell_zone_aux[k] += 1
	if w.spell_zone_aux[k] % 3 != 0:
		return
	last_trigger[&"deep_freeze"] = w.tick
	var root := w.spell_zone_root[k]
	var r := w.spell_zone_r[k]
	Spells.fx(w, Spells.FX_NOVA, at, at, r, t.spell)
	for i in Spells.enemies_within(w, at, r):
		Spells.freeze(w, i, 48, root, t)


## These fresh containers give the view just the geometry and timing it needs.
func read(w: World) -> Dictionary:
	var effects: Array[Array] = []
	forms.read(w, effects)
	shots.read(w, effects)
	ports.read(w, effects)
	var touch := PackedVector2Array()
	if _cards.has(&"fork"):
		for b in w.spell_ball_root.size():
			if w.spell_ball_spell[b] == Spells.FIREBALL and not _forked.has(w.spell_ball_root[b]):
				touch.append(w.spell_ball_pos[b])
	var trails: Array[Array] = []
	for line: Trail in _trails.values():
		trails.append([line.start, line.tip, float(line.until - w.tick) / TRAIL_LIFE])
	var needles := PackedVector2Array()
	for shard: IceShard in _returning.values():
		needles.append(shard.at)
	return {
		"paused": paused,
		"effects": effects,
		"needles": needles,
		"toxic_burst": _cards.has(&"toxic_burst"),
		"pull": _cards.has(&"corrosive_pull"),
		"heartbloom": _cards.has(&"heartbloom"),
		"player": w.player_pos(),
		"origin": _origin,
		"end": _end,
		"thread": maxf(0.0, float(_thread_end - w.tick) / THREAD_LIFE),
		"image": maxf(0.0, float(_image_end - w.tick) / IMAGE_LIFE),
		"touch": touch,
		"trails": trails,
		"slingshot": _cards.has(&"slingshot"),
		"wire": _cards.has(&"live_wire"),
		"bait": _cards.has(&"bait"),
	}


func hash_into(h: StateHasher) -> void:
	forms.hash_into(h)
	shots.hash_into(h)
	ports.hash_into(h)
	h.add_ints(extra_shots)
	h.add_f32(orb_rim_m)
	h.add_f32(cooldown_multiplier)
	h.add_f32(damage_multiplier)
	h.add_ints(mastered)
	var spells := ranks.keys()
	spells.sort()
	h.add_int(spells.size())
	for spell: int in spells:
		h.add_int(spell)
		h.add_int(ranks[spell])
	h.add_int(_cards.size())
	for card in _cards:
		h.add_string(card)
	h.add_int(int(paused))
	h.add_int(int(_echo_ready))
	h.add_int(_next_natural)
	h.add_int(_conduit)
	h.add_int(frenzied_until)
	h.add_int(_echoes.size())
	for copy in _echoes:
		h.add_int(copy.x)
		h.add_int(copy.y)
		h.add_int(copy.z)
	h.add_int(int(_was_dashing))
	for p: Vector2 in [_last_pos, _origin, _end, _echo_origin]:
		h.add_f32(p.x)
		h.add_f32(p.y)
	h.add_int(_thread_end)
	h.add_int(int(_thread_refund))
	h.add_int(_image_end)
	h.add_int(_image_cast)
	h.add_int(_returning.size())
	for root in _returning:
		var shard := _returning[root]
		h.add_int(root)
		h.add_f32(shard.at.x)
		h.add_f32(shard.at.y)
		h.add_int(shard.due)
		h.add_int(shard.damage)
	h.add_ints(PackedInt32Array(_forked.keys()))
	h.add_int(_trails.size())
	for root in _trails:
		var trail := _trails[root]
		h.add_int(root)
		h.add_f32(trail.start.x)
		h.add_f32(trail.start.y)
		h.add_f32(trail.tip.x)
		h.add_f32(trail.tip.y)
		h.add_int(trail.until)
		h.add_int(trail.next)
		h.add_int(trail.level)
	h.add_int(_group.size())
	for root in _group:
		h.add_int(root)
		h.add_int(_group[root])
	h.add_int(_hits.size())
	for cast_id in _hits:
		h.add_int(cast_id)
		h.add_ints(_hits[cast_id])
	h.add_int(_projectile_hits.size())
	for id in _projectile_hits:
		h.add_int(id)
		h.add_ints(_projectile_hits[id])
	h.add_int(_feats)
	h.add_int(_prune_at)
