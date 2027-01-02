# gdlint: disable=max-file-lines
class_name Attacks
extends RefCounted
## docs/design/MODIFIER_ENGINE.md §7; SIM_CONTRACTS §5b: the one entry point that runs an attack from
## its compiled spec. The weapon drivers keep their timing (PlayerKit: the combo's ticks, the shot period; PlayerSkill:
## the lunge), compute the damage with the runtime factors (the build's per mille, Overcharge, Momentum, the
## gamble shrine) and call launch(spec, ctx) at the moment the attack happens. The shape tests here are the ones the
## views' forecasts read too (EI-07).
##
## Forms with a runner in MX1: ARC (the Blade's steps, Lunge Cleave), BOLT (the Gun's shots, queued for phase 9),
## BURST (Overcharge's shockwave), BEAM (a seeking jump: Static Chain; a fan of rays: Scatter Blast). v0.6.0 MX2 adds
## the rest: LOB (a bomb in flight, landing life_ticks later as a blast of radius_m: Bomb Lobber), ZONE (a patch of
## radius_m for life_ticks that hits an enemy in it once every period_ticks, at most `count` a tick when count > 1:
## Arc Field, Flame Trail), RING (a ring growing to radius_m over life_ticks, hitting each enemy as its edge passes:
## Frost Nova) and ORBITER (blades circling the origin at reach_m: Orbit Blades drives its own each tick; a launched
## one sweeps once). Every player projectile carries its spec (ProjectileStore.spec_key: its hits, its statuses and
## its hooks are its own spec's, and ON_END runs where it ends); a bomb, a patch and a ring do too. The area stat
## scales the lingering forms' radii (LOB, ZONE, RING) when they launch.
##
## Hooks (AttackHook) recurse with the guard of the design's §2: a hook's child launches one level deeper, at most
## MAX_HOOK_DEPTH, with half its parent's proc coefficient (HIT.proc_pct 100 → 50 → 25); a hook never runs inside a
## chain it opened (ancestry, World.hook_chain); and at most MAX_LAUNCHES_PER_TICK launches run in one tick (then one
## LIMIT event, and the rest of the tick's launches are dropped). The engines' own guards (ProcLedger, Engines.begin)
## still hold for every status and payoff a hook's hits set off.
## The deepest level is a read of the loop (hook_depth): MAX_HOOK_DEPTH (2) in
## loop 1, 3 at loop 2, 4 from loop 3; the proc keeps halving (100 → 50 → 25 → 12 → 6). The launch cap and ShotCap
## stay as they are.

## Loop 1's deepest hook level (hook_depth reads the loop's).
const MAX_HOOK_DEPTH := 2
## The deepest level from loop 3 on.
const MAX_HOOK_DEPTH_LOOPS := 4
const MAX_LAUNCHES_PER_TICK := 256
const EFFECT_LAUNCH_CAP := &"attack_launch_cap"
## The player's projectiles alive at once, at most
## (SimTuning.player_shots_max, data/tuning/sim.tres; this is its shipped value). A bolt past it is not launched, and
## the tick's first such bolt leaves one LIMIT event (EFFECT_SHOT_CAP). Starting value from the probe
## (docs/roadmap/v0.8.0/evidence/PERF.md): a level-5 Spread + Split build kept up to 264 alive, with Twin 874.
const MAX_PLAYER_SHOTS := 256
const EFFECT_SHOT_CAP := &"player_shot_cap"
## A bolt attack with AttackSpec.alive_max keeps at
## most that many of its projectiles alive (Blade Storm's blades: 36, data/modifiers/blade_storm.tres). A launch it
## cuts short throws the bolts that fit (in pattern order) and leaves one LIMIT event (this effect id, amount: the cap).
const EFFECT_ALIVE_CAP := &"attack_alive_cap"
## The tag of Fire's burning patch (data/modifiers/ember_core.tres; _feed).
const TAG_GROUND := &"ground"
## ProcLedger codes for a hook attack's own status feeds (Engines' codes end at 40; appended, never renumbered).
const CODE_HOOK_FEED := 48
## The ledger code of each status a hook attack feeds: CODE_HOOK_FEED + its index here.
const FEED_ORDER: Array[StringName] = [&"burn", &"shock", &"bleed", &"frost", &"slow", &"poison"]
## A bolt leaves the muzzle this far past the player's and its own edge.
const MUZZLE_GAP_M := 0.05
## The wand's numbers in a world without World.wand_table (a lab): WandTable's defaults (they mirror
## data/wand/wand.tres).
static var _wand_defaults := WandTable.new()


## Runs `spec` with `ctx`. Returns true if it landed a hit (a bolt: true once queued; its hits come in phase 9).
## A WEAPON child launches the weapon's last attack; an EVERY_NTH hook's Nth launch is its child
## instead; a root weapon or Skill attack takes Ascension's charge; a seeking arc snaps to the nearest enemy; then the
## form runs, its ON_LAUNCH hooks fire from the origin, a root attack fires back (Rearguard) and repeats (Twin Cast;
## the Blade's combo steps repeat through their Twin Arc echo, ItemEffects).
## World.strike_spec names the spec while it runs (Matchups reads its form and elements).
static func launch(w: World, spec: AttackSpec, ctx: AttackContext) -> bool:
	var before := w.strike_spec
	w.strike_spec = spec
	var landed := _launch(w, spec, ctx)
	w.strike_spec = before
	return landed


static func _launch(w: World, spec: AttackSpec, ctx: AttackContext) -> bool:
	if not _count(w):
		return false
	if spec.form == AttackSpec.Form.WEAPON:
		return _weapon_copy(w, spec, ctx)
	if not spec.hooks.is_empty() and _replaced(w, spec, ctx):
		return true
	if ctx.depth == 0 and not ctx.repeat and not ctx.back:
		ModifierRuntime.on_root_launch(w, spec, ctx)
		Remnants.imprint(w, spec, ctx)  # Dodge Imprint, from where the dash began
	if spec.homing > 0 and spec.form == AttackSpec.Form.ARC:
		ctx.angle = ProjectileMoves.snap_angle(w, ctx.origin, ctx.angle, arc_reach_m(w, spec) + 2.0)
	var landed := KeeperVolley.fire(w, spec, ctx) if ctx.keeper else _shared_form(w, spec, ctx)
	if landed and not w.fusions.is_empty():
		RangedFusions.cast(w, spec, ctx)
	Breakables.on_attack(w, spec, ctx)  # A container or an explosive barrel it reaches
	if not spec.hooks.is_empty():
		_run(w, spec, AttackSpec.Trigger.ON_LAUNCH, ctx, ctx.origin, -1, 0)
	if ctx.keeper:
		return landed
	if ctx.depth == 0 and not ctx.back and spec.back_permille > 0:
		_back(w, spec, ctx)
	if (
		ctx.depth == 0
		and (not ctx.repeat or ctx.wisp)
		and ctx.step < 0
		and spec.repeat_delay_ticks > 0
	):
		ModifierRuntime.queue_repeat(w, spec, ctx)  # A wisp's shot echoes like an orb
	if (
		ctx.depth == 0
		and not ctx.repeat
		and not ctx.back
		and not w.starbound.is_empty()
		and spec.has_tag(&"weapon")
	):
		Starbound.echo_cast(w, spec, ctx)  # Echo Cast, the Gun's shot and the Blade's steps
	return landed


## The form runs with each of its
## projectiles (or hits) at the spec's share_permille of the launch's damage and base damage (its hooks' shares are
## of that; v0.8.0 RM lead fix: rounded half up, at least 1); the launch's moments after it (ON_LAUNCH, the back copy,
## a repeat) keep the whole.
static func _shared_form(w: World, spec: AttackSpec, ctx: AttackContext) -> bool:
	if Laser.held(spec):  # The Laser's tick shares its damage per beam itself (dithered)
		return Laser.fire(w, spec, ctx)
	if RuneExplosion.is_rune(spec):  # The bursts take the whole shot; Twin's share is theirs
		return RuneExplosion.fire(w, spec, ctx)
	var share := spec.share_permille
	if share <= 0:
		return _form(w, spec, ctx)
	var d0 := ctx.damage
	var b0 := ctx.base_damage
	if spec.seekers <= 0:  # A Seekers dart takes its share in thousandths (SeekerMods.milli_of, _bolts)
		ctx.damage = share_of(d0, share)
	ctx.base_damage = share_of(b0, share)
	var landed := true
	if spec.twin > 3 and spec.form == AttackSpec.Form.BOLT and spec.seekers == 0:
		_bolts(w, spec, ctx, d0 * share)
	else:
		landed = _form(w, spec, ctx)
	ctx.damage = d0
	ctx.base_damage = b0
	return landed


static func _form(w: World, spec: AttackSpec, ctx: AttackContext) -> bool:
	match spec.form:
		AttackSpec.Form.ARC:
			return _arc(w, spec, ctx)
		AttackSpec.Form.BOLT:
			_bolts(w, spec, ctx)
			return true
		AttackSpec.Form.BURST:
			return _burst(w, spec, ctx)
		AttackSpec.Form.BEAM:
			return _seek(w, spec, ctx) if spec.seek else _rays(w, spec, ctx)
		AttackSpec.Form.LOB:  # v0.6.0 MX2
			_lob(w, spec, ctx)
			return true
		AttackSpec.Form.ZONE:
			_zone(w, spec, ctx)
			return true
		AttackSpec.Form.RING:
			_ring(w, spec, ctx)
			return true
		AttackSpec.Form.ORBITER:
			return _orbiter(w, spec, ctx)
	return false


## The weapon's last attack (the Blade's current combo step, or the Gun's shot) launched with `ctx`; a
## spec with directions = circle sends it all round (Meltdown Edge: an arc as a full circle, a shot as `count` bolts).
static func _weapon_copy(w: World, spec: AttackSpec, ctx: AttackContext) -> bool:
	var root := Modifiers.weapon_attack(w)
	if root == null:
		return false
	var s := root
	if spec.directions == AttackSpec.DIR_CIRCLE:
		s = root.copy()
		s.key = root.key
		s.directions = AttackSpec.DIR_CIRCLE
		s.count = maxi(root.count, spec.count)
		SpecForms.settle(s)
	ctx.step = -1
	ctx.tags = tags_of(root)
	return launch(w, s, ctx)


## An EVERY_NTH hook counts the spec's launches (ModifierRuntime.count); on its Nth the child launches
## instead (Bomb Rounds: every 5th shot is a bomb). True when it replaced this launch.
static func _replaced(w: World, spec: AttackSpec, ctx: AttackContext) -> bool:
	for k in spec.hooks:
		if k.trigger != AttackSpec.Trigger.EVERY_NTH or k.every <= 0:
			continue
		var key := spec.key if spec.key != "" else String(spec.id)
		var n := ModifierRuntime.count(w, key + "#nth")
		if n % k.every != 0:
			return false
		run_hook(w, k, ctx, ctx.origin, -1)
		return true
	return false


## Rearguard: the same attack straight back at back_permille of its damage (an arc, a shot, a beam or
## a bomb; the round forms have no back).
static func _back(w: World, spec: AttackSpec, ctx: AttackContext) -> void:
	match spec.form:
		AttackSpec.Form.ARC, AttackSpec.Form.BOLT, AttackSpec.Form.BEAM, AttackSpec.Form.LOB:
			pass
		_:
			return
	var dmg := maxi(1, ctx.damage * spec.back_permille / 1000)
	var ang := (ctx.angle + SimTick.ANGLE_UNITS / 2) & 4095
	var c := AttackContext.make(ctx.origin, ang, dmg, ctx.root, ctx.tags, ctx.effect_id)
	c.base_damage = maxi(1, ctx.base_damage * spec.back_permille / 1000)
	c.step = ctx.step
	c.muzzle_m = ctx.muzzle_m
	c.back = true
	c.repeat = true
	if ctx.has_target:
		c.target = ctx.origin * 2.0 - ctx.target
		c.has_target = true
	launch(w, spec, c)


## The per-tick launch cap. Over it: one LIMIT event (amount = the cap), then nothing more this tick.
static func _count(w: World) -> bool:
	if w.launch_tick != w.tick:
		w.launch_tick = w.tick
		w.launch_count = 0
	w.launch_count += 1
	if w.launch_count <= MAX_LAUNCHES_PER_TICK:
		return true
	if w.launch_count == MAX_LAUNCHES_PER_TICK + 1:
		var pid := w.actors.ids[0]
		var lim := w.emit_event(SimEvent.Kind.LIMIT, pid, pid, pid, w.player_pos())
		lim.effect_id = EFFECT_LAUNCH_CAP
		lim.amount = MAX_LAUNCHES_PER_TICK
		lim.ancestry = w.hook_chain.duplicate()
	return false


# --- Shapes (the hit and the views' forecasts) ------------------------------------------------------------
## An arc's reach: a weapon step's with its reach bonus (Long Edge), Combo Sword's level, the area stat and Hot's
## reach, in that order (v0.5's ItemEffects.swing_reach_m); a Skill's with the area stat only.
static func arc_reach_m(w: World, spec: AttackSpec) -> float:
	if not spec.has_tag(&"weapon"):
		return Stats.area(w, spec.reach_m)
	var reach := spec.reach_m * (1000 + spec.reach_bonus_permille) / 1000.0
	reach = Stats.area(w, reach * Abilities.reach_permille(w) / 1000.0)
	var hot := Heat.reach_permille(w)
	return reach if hot == 1000 else reach * hot / 1000.0


## True if a circle (p, r) touches `spec`'s arc from `center` facing `angle` (the player's own radius as its edge).
static func arc_touches(
	w: World, spec: AttackSpec, center: Vector2, angle: int, p: Vector2, r: float
) -> bool:
	return AttackShapes.arc_touches(
		center, w.player.radius_m, angle, spec.half_arc, arc_reach_m(w, spec), p, r
	)


## Where along ray `ang` from `center` (starting at the player's edge, reach_m long, radius_m wide) it first touches
## a circle (p, r): 0..1, or -1.
static func ray_touches(
	w: World, spec: AttackSpec, center: Vector2, ang: int, p: Vector2, r: float
) -> float:
	var dir := Kin.dir(ang)
	var from := center + dir * w.player.radius_m
	return Collide.sweep_vs_circle(from, from + dir * spec.reach_m, spec.radius_m, p, r)


## A shot's bolt offsets (1/4096 turns): [0], or `count` bolts over the full fan `spread` centred on the aim;
## With directions = circle, `count` bolts evenly all round; every offset turned by aim_offset.
static func shot_offsets(spec: AttackSpec) -> PackedInt32Array:
	var n := maxi(1, spec.count)
	var out := PackedInt32Array()
	if spec.directions == AttackSpec.DIR_CIRCLE:
		for k in n:
			out.append(spec.aim_offset + k * SimTick.ANGLE_UNITS / n)
		return out
	if n == 1:
		out.append(spec.aim_offset)
		return out
	var half := spec.spread / 2
	for k in n:
		out.append(spec.aim_offset - half + 2 * half * k / (n - 1))
	return out


## `d` at a spec's share_permille `share` (rounded half up, at least 1; its own function, so
## WandForecast reads the same number).
static func share_of(d: int, share: int) -> int:
	return maxi(1, (d * share + 500) / 1000)


## ShotCap: each of `fit` shots that fire out of `want` carries the damage of the copies it took in.
static func merged_damage(d: int, want: int, fit: int) -> int:
	return d if fit >= want else maxi(1, (d * want + fit / 2) / fit)


## Each bolt's base damage: the spec's, or its damage_permille share when the shot splits (rounded half up, v0.8.0 RM
## lead fix; at least 1).
static func bolt_base_damage(spec: AttackSpec) -> int:
	if spec.count <= 1:
		return spec.damage
	return maxi(1, (spec.damage * spec.damage_permille + 500) / 1000)


# --- Runners ------------------------------------------------------------------------------------------------
static func _arc(w: World, spec: AttackSpec, ctx: AttackContext) -> bool:
	var a := w.actors
	var landed := false
	var hits := 0
	# Measured once (audit G-2): a hit that tips Hot mid-loop must not stretch this swing for the actors after it.
	var reach := arc_reach_m(w, spec)
	var edge := w.player.radius_m
	for i in range(1, a.size()):
		if a.teams[i] == ActorStore.TEAM_PLAYER or a.dead[i] == 1:
			continue
		if not AttackShapes.arc_touches(
			ctx.origin, edge, ctx.angle, spec.half_arc, reach, a.pos(i), a.radius[i]
		):
			continue
		var before := w.hit_spec
		if spec.depth > 0:  # A child slash feeds its own statuses (_feed), not the combo step's
			w.hit_spec = spec
		var got := _hit(w, i, ctx, ctx.origin, a.pos(i))
		w.hit_spec = before
		if got > 0:
			landed = true
			hits += 1
			_landed(w, spec, ctx, i, a.pos(i), hits)
			BladeForms.on_arc_hit(w, spec, ctx, i)  # Heavy's push
			BladeForms.hit_push_arc(w, spec, ctx, i)  # The swing's own small push
	BladeForms.on_arc(w, spec, ctx)  # Parry Edge, the view's ghost slashes
	if not w.mx.rem_uid.is_empty() or not spec.hooks.is_empty():  # Cracks it crosses, its path
		Remnants.on_arc(w, spec, ctx, reach)
	if not spec.hooks.is_empty():
		var tip := ctx.origin + Kin.dir(ctx.angle) * (w.player.radius_m + arc_reach_m(w, spec))
		_run(w, spec, AttackSpec.Trigger.ON_END, ctx, tip, -1, 0)
	return landed


## One bolt after any form-specific adjustments. Shared by launch and the read-only preview.
static func form_damage(
	w: World, spec: AttackSpec, amount: int, lm: int, gm: int, wvm: int, full: bool
) -> int:
	if spec.void_mm > 0 and not spec.modifier_ids.is_empty():
		amount = VoidMods.share(amount, VoidMods.damage_permille(w, VoidMods.mask(spec)))
	if lm != 0:
		var factor := LanceMods.damage_permille(w, lm, full)
		if full and lm & LanceMods.HALO:
			factor = spec.fan_value(factor)
		amount = LanceMods.share(amount, factor)
	if gm != 0:
		var factor := GlaiveMods.damage_permille(w, gm)
		if gm & GlaiveMods.HALO:
			factor = spec.fan_value(factor)
		amount = GlaiveMods.share(amount, factor)
	if wvm != 0:
		amount = WaveMods.share(amount, WaveMods.damage_permille(w, wvm))
	return amount


## Keep the fractional total of small bolts once Twin overlevels. Rounding each
## 2.4-point lane independently can otherwise make six lanes weaker than five.
static func twin_total(milli: int, want: int, fit: int) -> int:
	return maxi(fit, (milli * want + 500) / 1000)


static func _bolts(w: World, spec: AttackSpec, ctx: AttackContext, lane_milli := 0) -> void:
	var t := w.player
	var offsets := shot_offsets(spec)
	if spec.has_tag(&"weapon"):
		offsets = Abilities.shot_offsets(w, offsets)  # Pulse Gun L5: twin bolts (the weapon's own shots)
	if spec.swirl > 0:
		offsets = WandRings.swirl_offsets(w, offsets)  # Swirl, each bolt at a random angle
	var lm := 0  # The Lance's cards (LanceMods), the player's own release only
	if spec.lance > 0 and ctx.depth == 0 and not ctx.repeat and not ctx.back:
		lm = LanceMods.mask(spec)
		var halo := LanceMods.halo_offsets(w, lm, ctx.lance_full, spec.fan_extra)
		if not halo.is_empty():
			offsets = halo
	# The Glaive's cards (GlaiveMods), the player's own throw only; Halo's four discs
	var gm := (
		GlaiveMods.mask(spec)
		if spec.glaive > 0 and ctx.depth == 0 and not ctx.repeat and not ctx.back
		else 0
	)
	if gm & GlaiveMods.HALO != 0:
		offsets = GlaiveMods.halo_offsets(w, gm, spec.fan_extra)
	# The Seekers' cards (SeekerMods), the player's own volley only; the darts' count and angles
	var sm := (
		SeekerMods.mask(spec)
		if spec.seekers > 0 and ctx.depth == 0 and not ctx.repeat and not ctx.back
		else 0
	)
	if sm != 0:
		offsets = SeekerMods.offsets(w, spec, sm)
	var r := spec.radius_m * ctx.size_permille / 1000.0  # A charged shot
	r = r * GlaiveMods.wide(w, gm) / 1000.0  # Big Shot x 1.5, Rapid Fire x 0.7
	if sm != 0:
		r = r * SeekerMods.wide(w, sm) / 1000.0  # Big Shot x 1.5, Rapid Fire x 0.7
	var gap := t.radius_m + r + MUZZLE_GAP_M if ctx.muzzle_m < 0.0 else ctx.muzzle_m
	var lanes := GunForms.lanes(spec, r)  # G3 Twin, side by side
	var turns := GunForms.lane_turns(spec)  # Three copies fan
	var lane_c := (lanes.size() - 1) / 2  # the primary lane: the first of two, the middle of three
	var room := _alive_room(w, spec)  # v0.8.0 PF2
	# O91; SecondaryProc: a secondary launch's bolts are all secondary (a repeat's carry that too); a
	# sharing spec's bolts past its primary one (the centre bolt's first lane; a circle's first) are secondary.
	var kind0 := ProjectileStore.SECONDARY if ctx.secondary else 0
	if ctx.repeat and not ctx.back:
		kind0 |= ProjectileStore.REPEAT
	var centre := 0 if spec.directions == AttackSpec.DIR_CIRCLE else (offsets.size() - 1) / 2
	var link := Remnants.link_of(spec) if not spec.hooks.is_empty() else null  # Threadline
	# At most so many shots a volley and a second on a Gun run; the rest merge into
	# the shots that fire (evenly picked, the centre first), each carrying the damage of the copies it took in.
	var want := offsets.size() * lanes.size()
	var fusion_slot := FusionFlight.slot(w, spec, ctx)
	# Pulse Gun L5 and fan copies feed a single aimed orb. Retain the damage of every
	# contribution, using the same merged_damage rule as an over-budget volley.
	var choir := fusion_slot >= 0 and spec.wisps > 0
	var fit := 1 if choir else want
	if ShotCap.per_attack(w) > 0:
		fit = mini(fit, ShotCap.per_attack(w))
	var root := ctx.depth == 0 and not ctx.repeat and not ctx.back  # the player's own shot (ShotCap)
	fit = ShotCap.room(w, fit, root)
	if fit <= 0:
		if ctx.echo_cast:  # An Echo Cast repeat's volley merges into the next own shot
			Starbound.carry_echo(w, ctx.damage * want)
		return
	var dmg := merged_damage(ctx.damage, want, fit)
	if fit < want and w.slot_table != null and not choir:
		r = r * ShotCap.grow_permille(want, fit, w.slot_table.merge_radius_max_permille) / 1000.0
	if root and spec.blast_mm > 0:  # The Bomb's Halo cross and Backfire drop wait
		BombMods.on_throw(w, spec, ctx.origin, ctx.angle, dmg)
	var speed := BombMods.speed(w, spec) if spec.blast_mm > 0 else spec.speed  # Big Shot's slower throw
	var life := spec.life_ticks
	var bounces := spec.bounces
	var own := root
	if spec.void_mm > 0 and not spec.modifier_ids.is_empty():  # The Void's cards (VoidMods)
		speed = VoidMods.speed(w, spec)
		life = VoidMods.life(w, spec)
		bounces = VoidMods.bounces(w, spec)
	if lm != 0:  # Big Shot, Rapid Fire, a full Halo's share, Ricochet's bounce
		bounces = LanceMods.bounces(w, lm, ctx.lance_full, bounces)
	if gm != 0:  # Halo's, Big Shot's and Rapid Fire's share, speed and lap
		speed = GlaiveMods.speed(w, spec, gm)
		life = GlaiveMods.life(w, spec, gm)
	if spec.glaive > 0:  # A disc bounces off walls by default; Ricochet adds its own
		bounces = GlaiveMods.bounces(w, gm, bounces)
	var wvm := WaveMods.mask(spec) if spec.wave_mm > 0 else 0  # The Wave's cards (WaveMods)
	if wvm != 0:  # Big Shot's and Rapid Fire's damage and speed; Ricochet's one bounce
		speed = WaveMods.speed(w, spec, wvm)
		bounces = WaveMods.bounces(w, wvm, bounces)
	dmg = form_damage(w, spec, dmg, lm, gm, wvm, ctx.lance_full)
	var volley := 0
	if lane_milli > 0:
		var total := twin_total(lane_milli, want, fit)
		volley = maxi(fit, form_damage(w, spec, total, lm, gm, wvm, ctx.lance_full))
	# Keep the entire Seekers volley in thousandths. Rounding the base of
	# each merged dart first can make two successive Twin levels identical.
	var dart_pool := 0
	if spec.seekers > 0:
		dart_pool = SeekerMods.dart_milli(w, spec, ctx.damage, sm) * want
	if sm != 0:  # Orbit's and Mine's wait; Ricochet's bounces (Twin, Big Shot, Rapid Fire: the milli)
		life = SeekerMods.life(w, spec, sm)
		bounces = SeekerMods.bounces(w, sm, bounces)
	if (
		(lm & LanceMods.RICOCHET and ctx.lance_full)
		or gm & GlaiveMods.RICOCHET
		or sm & SeekerMods.RICOCHET
		or wvm & WaveMods.RICOCHET
	):
		bounces += spec.ricochet_extra
	var extra_pierce := ctx.extra_pierce + SeekerMods.pierce(w, sm)
	if sm & SeekerMods.PIERCE:
		extra_pierce += spec.pierce_extra
	var q := -1
	var picked := 0
	for oi in offsets.size():
		var off := offsets[oi]
		for li in lanes.size():
			q += 1
			if fit < want and q != (2 * picked + 1) * want / (2 * fit):
				continue
			picked += 1
			var dir := Kin.dir(ctx.angle if choir else ctx.angle + off + turns[li])
			var side := 0.0 if choir else lanes[li]
			if room == 0:
				alive_capped(w, spec)
				return
			room -= 1
			if not _shot_room(w):
				return
			var muzzle := ctx.origin + dir * gap + Vector2(-dir.y, dir.x) * side
			var milli := 0
			var dart_dmg := dmg
			if spec.seekers > 0:
				milli = picked * dart_pool / fit - (picked - 1) * dart_pool / fit
				dart_dmg = SeekerMods.take(w, milli)
			if volley > 0:
				dart_dmg = picked * volley / fit - (picked - 1) * volley / fit
			if root and w.starbound_echo_carry > 0:  # The merged Echo Cast repeats
				dart_dmg = mini(dart_dmg + Starbound.take_echo(w), Starbound.ECHO_CARRY_MAX)
			w.queue_projectile(
				w.actors.ids[0],
				ActorStore.TEAM_PLAYER,
				muzzle,
				dir * speed,
				dart_dmg,
				r,
				maxi(1, life),
				ctx.tags,
				bounces,
				spec.key
			)
			if spec.seekers > 0:
				w.set_pending_milli(milli)  # For its Ring and Split shares
			if lm & LanceMods.ECHO != 0:  # Echo's ghost lance waits on this line
				LanceMods.add_echo(w, muzzle, (ctx.angle + off + turns[li]) & 4095, dmg, r, bounces)
			if gm & GlaiveMods.ECHO != 0:  # Echo's ghost disc waits on this line
				GlaiveMods.add_echo(
					w, muzzle, (ctx.angle + off + turns[li]) & 4095, dmg, r, bounces
				)
			if wvm & WaveMods.ECHO != 0 and ctx.depth == 0 and not ctx.repeat:
				# Echo's ghost wave waits on this line
				WaveMods.add_echo(w, muzzle, (ctx.angle + off + turns[li]) & 4095, dmg, r, bounces)
			if sm & SeekerMods.ECHO != 0:  # Echo's ghost dart waits on this line
				SeekerMods.add_echo(
					w, muzzle, (ctx.angle + off + turns[li]) & 4095, milli, r, bounces
				)
			if root:
				root = false  # the volley's first shot is the player's own; the rest are extras
			else:
				ShotCap.spend(w, 1)  # v0.9.0 AS
			var kind := kind0
			var primary := oi == centre and li == lane_c
			if fit < want:  # Even merged volleys can straddle the original primary.
				primary = picked == (fit + 1) / 2
			if spec.share_permille > 0 and not primary:
				kind |= ProjectileStore.SECONDARY
			if fusion_slot >= 0 and (primary or not RangedFusions.ours(w.fusions[fusion_slot])):
				w.set_pending_fusion(fusion_slot)
			if extra_pierce > 0:
				w.set_pending_pierce(extra_pierce)
			if kind != 0:
				w.set_pending_second(kind)
			if link != null:
				w.set_pending_link(link.child.key)
	if own and VoidMods.mask(spec) & VoidMods.BACKFIRE != 0 and _shot_room(w):
		ShotCap.spend(w, 1)  # Backfire's second void
		VoidMods.back_throw(w, spec, ctx, dmg, r, gap)
	# Backfire's lance behind (a full Halo already has one at 180 degrees)
	var halo_full := lm & LanceMods.HALO != 0 and ctx.lance_full
	if own and lm & LanceMods.BACKFIRE != 0 and not halo_full and _shot_room(w):
		ShotCap.spend(w, 1)
		LanceMods.back_throw(w, spec, ctx, dmg, r, gap, life, bounces)
	# Backfire's disc behind (a Halo already has one at 180 degrees)
	if own and gm & GlaiveMods.BACKFIRE != 0 and gm & GlaiveMods.HALO == 0 and _shot_room(w):
		ShotCap.spend(w, 1)
		GlaiveMods.back_throw(w, spec, ctx, dmg, r, gap, speed, life, bounces)


## How many more of `spec`'s bolts may launch now under its alive_max (-1: no cap of its own).
static func _alive_room(w: World, spec: AttackSpec) -> int:
	if spec.alive_max <= 0:
		return -1
	return maxi(0, spec.alive_max - w.player_projectiles_of(spec.id))


## A launch of `spec` cut short by its alive_max: one LIMIT event (EFFECT_ALIVE_CAP, amount = the cap).
## Also a patch of a capped zone not lit (ElementAbilities.add_zone).
static func alive_capped(w: World, spec: AttackSpec) -> void:
	var pid := w.actors.ids[0]
	var lim := w.emit_event(SimEvent.Kind.LIMIT, pid, pid, pid, w.player_pos())
	lim.effect_id = EFFECT_ALIVE_CAP
	lim.amount = spec.alive_max
	lim.ancestry = w.hook_chain.duplicate()


## Whether one more player bolt fits under SimTuning.player_shots_max this tick (counting it); the first
## that doesn't leaves a LIMIT event.
static func _shot_room(w: World) -> bool:
	if w.shot_tick != w.tick:
		w.shot_tick = w.tick
		w.shot_count = w.player_projectiles()
	var cap := w.tuning.player_shots_max
	if w.shot_count < cap:
		w.shot_count += 1
		return true
	if w.shot_count == cap:
		w.shot_count += 1
		var pid := w.actors.ids[0]
		var lim := w.emit_event(SimEvent.Kind.LIMIT, pid, pid, pid, w.player_pos())
		lim.effect_id = EFFECT_SHOT_CAP
		lim.amount = cap
		lim.ancestry = w.hook_chain.duplicate()
	return false


static func _burst(w: World, spec: AttackSpec, ctx: AttackContext) -> bool:
	if spec.line_m > 0.0:  # Fissure's line
		return BladeForms.line(w, spec, ctx)
	var a := w.actors
	var landed := false
	var hits := 0
	var r := ctx.radius_m if ctx.radius_m > 0.0 else spec.radius_m  # Vent's, an echo's
	BladeForms.on_burst(w, spec, ctx.origin, r)  # Finisher+'s shockwave, for the view
	for i in w.aoe_candidates(ctx.origin, r):  # A superset, ascending (was every actor)
		if a.teams[i] == ActorStore.TEAM_PLAYER or a.dead[i] == 1:
			continue
		if not AttackShapes.disc_touches(ctx.origin, r, a.pos(i), a.radius[i]):
			continue
		if ctx.wand.get("blast", false):
			ctx.damage = KeeperVolley.damage(w, ctx.wand, a.ids[i], ctx.wand.base)
		if _hit(w, i, ctx, ctx.origin, a.pos(i)) > 0:
			landed = true
			hits += 1
			_landed(w, spec, ctx, i, a.pos(i), hits)
	_run(w, spec, AttackSpec.Trigger.ON_END, ctx, ctx.origin, -1, 0)
	return landed


## A jump from ctx.origin to the nearest living enemy other than ctx.exclude within reach_m (ties: the lower index).
## It sets the jump the view draws (World.chain_*) and the root it fired in (World.chain_root).
static func _seek(w: World, spec: AttackSpec, ctx: AttackContext) -> bool:
	var a := w.actors
	var best := -1
	var reach := ElementLevelsFsf.fork_reach(w, spec)  # Lightning Lv 2, Fork
	var best_d := reach
	var x := a.pos_x
	var y := a.pos_y
	for j in w.aoe_candidates(ctx.origin, reach):  # A superset, ascending
		if j == ctx.exclude or a.teams[j] == ActorStore.TEAM_PLAYER or a.dead[j] == 1:
			continue
		var delta := Vector2(x[j], y[j]) - ctx.origin
		var d := sqrt(float(delta.x) * delta.x + float(delta.y) * delta.y)
		if d <= best_d and (best < 0 or d < best_d):
			best = j
			best_d = d
	if best < 0:
		return false
	w.chain_root = ctx.root
	w.chain_tick = w.tick
	w.chain_from = ctx.origin
	w.chain_to = a.pos(best)
	var got := _hit(w, best, ctx, ctx.origin, a.pos(best))
	if got > 0:
		_landed(w, spec, ctx, best, a.pos(best), 1)
	if spec.chains > 0:  # Storm Core jumps on, each enemy once
		got += _chain(w, spec, ctx, best)
	return got > 0


## A seeking beam's further jumps from `first`, up to spec.chains, each to the nearest enemy not hit yet
## within reach_m of the last (ties: the lower index). Returns how many landed.
static func _chain(w: World, spec: AttackSpec, ctx: AttackContext, first: int) -> int:
	var a := w.actors
	var hit := PackedInt32Array([first])
	if ctx.exclude >= 0:
		hit.append(ctx.exclude)
	var from := a.pos(first)
	var landed := 0
	# Re-read after the first hit. Reach and jump count refer to the same Fork card.
	var fork := ElementLevelsFsf.fork_card(w, spec)
	var reach := spec.reach_m
	var jumps := spec.chains
	if fork != null:
		reach += fork.el_fork_range_m
		jumps += fork.el_fork_chains
	for n in jumps:
		var next := -1
		var nd := reach
		if w.pair_mask != 0:  # Cold Circuit jumps to a frozen enemy first
			next = ElementPairs.frozen_target(w, from, reach, hit)
		if next < 0:
			var x := a.pos_x
			var y := a.pos_y
			for j in w.enemies_near(from, reach):
				if hit.has(j):
					continue
				var delta := Vector2(x[j], y[j]) - from
				var d := sqrt(float(delta.x) * delta.x + float(delta.y) * delta.y)
				if d <= nd and (next < 0 or d < nd):
					next = j
					nd = d
		if next < 0:
			break
		hit.append(next)
		w.chain_from = from
		w.chain_to = a.pos(next)
		var dmg0 := ctx.damage
		if w.pair_mask != 0:
			ctx.damage = ElementPairs.jump_damage(w, next, dmg0)  # Cold Circuit's double
		var got := _hit(w, next, ctx, from, a.pos(next))
		ctx.damage = dmg0
		if got > 0:
			landed += 1
			_landed(w, spec, ctx, next, a.pos(next), n + 2)
			if w.pair_mask != 0:
				ElementPairs.on_jump(w, next, ctx.root, n)  # Ignition Arc, Neurotoxin, Arterial Arc
		from = a.pos(next)
	return landed


## A fan of `count` rays over `spread` toward ctx.angle, each stopping at the first wall or enemy within reach_m
## (Scatter Blast's pellets). ctx.on_ray gets each ray's end; a hit takes ctx.damage_fn's damage when set.
static func _rays(w: World, spec: AttackSpec, ctx: AttackContext) -> bool:
	var a := w.actors
	var origin := ctx.origin
	var landed := false
	var hits := 0
	for ang in AttackShapes.pellet_angles(ctx.angle, spec.spread / 2, spec.count):
		var dir := Kin.dir(ang)
		var from := origin + dir * w.player.radius_m
		var to := from + dir * spec.reach_m
		var best := 2.0
		var target := -1
		for k in w.walls_along(from, to, spec.radius_m):  # the grid's superset of the walls (audit G-10)
			var s := Collide.sweep_vs_obb(from, to, spec.radius_m, w.walls[k])
			if s >= 0.0 and s < best:
				best = s
		for i in range(1, a.size()):
			if a.teams[i] == ActorStore.TEAM_PLAYER or a.dead[i] == 1:
				continue
			var s := ray_touches(w, spec, origin, ang, a.pos(i), a.radius[i])
			if s >= 0.0 and s < best:
				best = s
				target = i
		var end := from + (to - from) * minf(best, 1.0)
		if ctx.on_ray.is_valid():
			ctx.on_ray.call(end)
		if target < 0:
			continue
		if ctx.damage_fn.is_valid():
			ctx.damage = ctx.damage_fn.call()
		var got := _hit(w, target, ctx, origin, end)
		if got > 0:
			landed = true
			hits += 1
			_landed(w, spec, ctx, target, end, hits)
			if a.dead[target] == 0 and ctx.on_landed.is_valid():
				ctx.on_landed.call(target)
	return landed


static func _hit(w: World, i: int, ctx: AttackContext, from: Vector2, at: Vector2) -> int:
	var pid := w.actors.ids[0]
	var pm0 := w.hit_proc_permille  # A secondary attack's hit feeds at its proc
	w.hit_proc_permille = SecondaryProc.of_ctx(w, ctx)
	Matchups.arm(w, i, w.hit_spec, w.strike_spec)  # The landing spec's and the launch's
	var got := Damage.hit(
		w,
		i,
		ctx.damage,
		pid,
		pid,
		ctx.root,
		ctx.tags,
		from,
		at,
		ctx.effect_id,
		ctx.proc_pct,
		ctx.sink_id
	)
	w.hit_proc_permille = pm0
	return got


## One hit of `spec` on actor `i` at `at` from `from` (an orbiter's touch, a patch's, a ring's, a bomb's
## blast): the hit under World.hit_spec (the engines read the spec's statuses), then what a landed hit sets off
## (statuses, ON_HIT / ON_KILL hooks). Returns the HP removed.
static func land(
	w: World, spec: AttackSpec, ctx: AttackContext, i: int, from: Vector2, at: Vector2
) -> int:
	var before := w.hit_spec
	var previous := w.wand_hit
	var credit := w.wand_credit
	w.wand_hit = ctx.wand
	w.wand_credit = 0
	w.hit_spec = spec
	var got := _hit(w, i, ctx, from, at)
	w.hit_spec = before
	if got > 0:
		_landed(w, spec, ctx, i, at, 1)
	w.wand_hit = previous
	w.wand_credit = credit
	return got


## The SimEvent tags a lingering spec's hits carry: area (an orbiter's: none, or melee for a hook's), plus
## TAG_ABILITY on an ability's (v0.5's ability hits: area | ability, the orbit blades' ability alone).
static func lingering_tags(spec: AttackSpec) -> int:
	var tags := SimEvent.TAG_AREA
	if spec.form == AttackSpec.Form.ORBITER:
		tags = 0 if spec.has_tag(&"ability") else SimEvent.TAG_MELEE
	return tags | (SimEvent.TAG_ABILITY if spec.has_tag(&"ability") else 0)


## The area stat on a lingering form's radius (a bomb, a patch, a ring), as v0.5's abilities had it.
static func area_radius(w: World, spec: AttackSpec) -> float:
	return Stats.area(w, spec.radius_m)


# --- v0.6.0 MX2: the lingering forms ----------------------------------------------------------------------
## A bomb from ctx.origin to ctx.target (or reach_m along ctx.angle), landing life_ticks later (Abilities lands it in
## phase 6 through land_lob).
static func _lob(w: World, spec: AttackSpec, ctx: AttackContext) -> void:
	var flight := spec.life_ticks if spec.life_ticks > 0 else Modifiers.HOOK_LOB_TICKS
	var r := area_radius(w, spec)
	if ctx.has_target or spec.count <= 1:
		var to := ctx.target if ctx.has_target else ctx.origin + Kin.dir(ctx.angle) * spec.reach_m
		Abilities.drop_bomb(w, to, ctx.origin, r, ctx.damage, flight, spec.key, ctx)
		return
	for k in spec.count:  # `count` bombs evenly round (Cluster Payload's bomblets)
		var ang := (ctx.angle + k * SimTick.ANGLE_UNITS / spec.count) & 4095
		var to := ctx.origin + Kin.dir(ang) * spec.reach_m
		Abilities.drop_bomb(w, to, ctx.origin, r, ctx.damage, flight, spec.key, ctx)


## A bomb of `spec` landed at `at` (radius `r`, damage `dmg`, root `root`, hook level `depth` / `proc`): every enemy
## in the blast takes the hit (effect `effect`), then its ON_END hooks run from the blast.
static func land_lob(
	w: World,
	spec: AttackSpec,
	at: Vector2,
	r: float,
	dmg: int,
	root: int,
	depth: int,
	proc: int,
	effect: StringName
) -> void:
	var ctx := AttackContext.make(at, 0, dmg, root, lingering_tags(spec), effect)
	ctx.depth = depth
	ctx.proc_pct = proc
	for i in w.enemies_near(at, r):
		land(w, spec, ctx, i, at, w.actors.pos(i))
	_run(w, spec, AttackSpec.Trigger.ON_END, ctx, at, -1, 0)


## A patch at ctx.origin (ElementAbilities keeps it and burns what stands in it, phase 6).
static func _zone(w: World, spec: AttackSpec, ctx: AttackContext) -> void:
	var life := spec.life_ticks if spec.life_ticks > 0 else Modifiers.HOOK_ZONE_TICKS
	life += ElementLevelsFsf.patch_extra_ticks(w, spec)  # Fire Lv 2, Wildfire
	var r := ElementLevelsFsf.patch_radius(w, spec, area_radius(w, spec))
	ElementAbilities.add_zone(w, ctx.origin, r, life, spec, ctx)


## A ring from ctx.origin (ModifierAbilities grows it, phase 6). a ring a SHAPE card made lays its rings
## by the order rule (WandRings: several, pulsing, thrown).
static func _ring(w: World, spec: AttackSpec, ctx: AttackContext) -> void:
	if spec.ring_layout > 0:
		WandRings.launch(w, spec, ctx)
		return
	ModifierAbilities.add_ring(w, ctx.origin, area_radius(w, spec), spec, ctx)


## Blade k of an orbiter of `spec` around `center`, its first blade at angle `ang` (1/4096 turns), ring radius `r`.
static func orbiter_pos(spec: AttackSpec, center: Vector2, ang: int, r: float, k: int) -> Vector2:
	var n := maxi(1, spec.count)
	return center + Kin.dir((ang + k * SimTick.ANGLE_UNITS / n) & 4095) * r


## A launched orbiter (a hook's): one sweep of its blades around ctx.origin, each enemy hit once.
static func _orbiter(w: World, spec: AttackSpec, ctx: AttackContext) -> bool:
	if spec.orbit_ticks > 0:  # Orbit Blades' blade circles the player
		return BladeForms.orbit(w, spec, ctx)
	var a := w.actors
	var r := spec.reach_m if spec.reach_m > 0.0 else 1.5
	var br := spec.radius_m if spec.radius_m > 0.0 else Abilities.BLADE_R
	var landed := false
	for i in w.enemies_near(ctx.origin, r + br):
		for k in maxi(1, spec.count):
			var b := orbiter_pos(spec, ctx.origin, ctx.angle, r, k)
			if AttackShapes.disc_touches(b, br, a.pos(i), a.radius[i]):
				landed = land(w, spec, ctx, i, b, a.pos(i)) > 0 or landed
				break
	_run(w, spec, AttackSpec.Trigger.ON_END, ctx, ctx.origin, -1, 0)
	return landed


## A hit of `spec` landed on actor `i` at `at` (the `nth` landed hit of this launch): a weapon step's burn (Ember
## Edge, as before MX1), a hook attack's own statuses at its proc coefficient, then its ON_HIT and ON_KILL hooks.
static func _landed(
	w: World, spec: AttackSpec, ctx: AttackContext, i: int, at: Vector2, nth: int
) -> void:
	var crit := w.last_hit_crit  # This hit's (read before a status or a hook hits again)
	var arc := spec.depth == 0 and spec.form == AttackSpec.Form.ARC
	if arc and spec.has_status(&"burn") and spec.has_tag(&"weapon"):
		var burn := SecondaryProc.stacks(w, spec.stacks_of(&"burn"), SecondaryProc.of_ctx(w, ctx))
		if burn > 0:  # A Double Slash echo burns at the secondary proc
			ItemEffects.on_melee_hit(w, i, ctx.root, burn)
	var direct := (
		spec.form == AttackSpec.Form.ARC
		or spec.form == AttackSpec.Form.BOLT
		or spec.form == AttackSpec.Form.BEAM
	)
	if ctx.wand.is_empty() and not spec.status_ids.is_empty() and (ctx.depth > 0 or not direct):
		_feed(w, spec, ctx, i)  # An ability's own attack (not a projectile) feeds here; MX4: any
		# root attack in a lingering or round form too (Shock Circles' rings, Vent's blast)
	if spec.hooks.is_empty():
		return
	if ctx.wand.is_empty() or WandAllowance.hook(w, ctx.wand, w.actors.ids[i]):
		_run(w, spec, AttackSpec.Trigger.ON_HIT, ctx, at, i, nth)
	if w.actors.dead[i] == 1:
		_run(w, spec, AttackSpec.Trigger.ON_KILL, ctx, at, i, nth)
	if crit:
		for charge in WandAllowance.critical_count(w, ctx.wand, "crit_hook:"):
			_run(w, spec, AttackSpec.Trigger.ON_CRIT, ctx, at, i, nth)


## A hook attack's own statuses: stacks × its proc coefficient (rounded down; none at 0; a trigger's cast
## feeds them whole), once per root per target
## and status. Root attacks feed through their sources instead (Engines.on_hit, ItemEffects.on_melee_hit,
## ItemProcs.on_bolt_hit), as before MX1; so does every projectile (Engines reads World.hit_spec), while
## an ability's other attacks (a bomb, an orbiter, a patch, a ring) feed here, at proc 100 for the ability's own.
static func _feed(w: World, spec: AttackSpec, ctx: AttackContext, i: int) -> void:
	var a := w.actors
	var cast := spec.has_tag(WandCasts.TAG_CAST)  # A trigger's child spell is a spell of its own
	# Fire's burning ground (tag ground) burns whole too: it hits once a period, lit by a hit already halved
	cast = cast or spec.has_tag(TAG_GROUND)
	for k in spec.status_ids.size():
		# A trigger's cast feeds its cards' stacks whole (as a cast bolt does through Engines.on_hit): ON HIT · Fire
		# burns; its proc coefficient still halves what its hits set off (HIT.proc_pct).
		var n := spec.status_stacks[k] if cast else spec.status_stacks[k] * ctx.proc_pct / 100
		var st := StringName(spec.status_ids[k])
		var code := CODE_HOOK_FEED + FEED_ORDER.find(st)
		if n <= 0 or a.dead[i] == 1:
			continue
		var every := spec.status_every[k]
		if every > 0 and not ModifierRuntime.every_hit(w, spec, st, every):
			continue  # An inherited every-N status counts this form's own hits
		if not w.proc_ledger.try_mark(ctx.root, code, a.ids[i], w.tick):
			continue
		n = SecondaryProc.stacks(w, n, SecondaryProc.of_ctx(w, ctx))  # A secondary's
		match st:
			&"burn":
				Engines.add_burn(w, i, n, ctx.root, spec.id)
			&"shock":
				Engines.add_shock(w, i, n, ctx.root)
			&"bleed":
				Engines.add_bleed(w, i, n, ctx.root)
			&"frost":
				Engines.add_frost(w, i, n, ctx.root, spec.id)
			&"slow":
				if w.item_mods.slow_ticks > 0:
					a.slow_t[i] = maxi(a.slow_t[i], w.item_mods.slow_ticks)
			&"poison":  # v0.6.0 MX4
				Venom.add(w, i, n, ctx.root)


## Runs `spec`'s hooks on `trigger` from `at` (`exclude`: the actor just hit; `nth`: which landed hit of the launch,
## for an `every`; 0 for the triggers that aren't hits).
static func _run(
	w: World,
	spec: AttackSpec,
	trigger: int,
	ctx: AttackContext,
	at: Vector2,
	exclude: int,
	nth: int
) -> void:
	if spec.hooks.is_empty():
		return
	for k in spec.hooks_on(trigger):
		if k.every > 0 and nth > 0 and nth % k.every != 0:
			continue
		run_hook(w, k, ctx, at, exclude)


## `spec`'s ON_END hooks from `at` (a ring that reached its radius).
static func run_on_end(w: World, spec: AttackSpec, ctx: AttackContext, at: Vector2) -> void:
	_run(w, spec, AttackSpec.Trigger.ON_END, ctx, at, -1, 0)


## A moment's hooks on `trigger` from `at` (the dash's start and end, a walk step, a blink).
static func fire(w: World, spec: AttackSpec, trigger: int, ctx: AttackContext, at: Vector2) -> void:
	if spec != null:
		_run(w, spec, trigger, ctx, at, -1, 0)


## World `w`'s deepest hook level: 2 in loop 1, one more a loop, at most
## MAX_HOOK_DEPTH_LOOPS (3 at loop 2, 4 from loop 3). The compile (WandCompile.max_depth, Modifiers.inherit) and the
## runtime guards (run_hook, Remnants) read it, so a loop-2 build compiles and launches one level deeper.
static func hook_depth(w: World) -> int:
	return clampi(MAX_HOOK_DEPTH + w.loop - 1, MAX_HOOK_DEPTH, MAX_HOOK_DEPTH_LOOPS)


## Launches hook `k`'s child from `at` under the guard (class doc). Returns true if it landed.
static func run_hook(
	w: World, k: AttackHook, parent: AttackContext, at: Vector2, exclude: int
) -> bool:
	if k.remnant != null:  # A remnant hook leaves (or activates) its remnant instead
		return Remnants.on_hook(w, k, parent, at, exclude)
	var deepest := hook_depth(w)  # The loop's
	if parent.depth + 1 > deepest or k.child.depth > deepest:
		return false
	if parent.repeat and not parent.back and k.child.recast != 0:
		return false  # A repeat never casts a trigger's later cast
	if w.hook_chain.has(String(k.id)):
		return false
	if k.when == AttackHook.WHEN_OVERCLOCK and not Heat.overclocked(w):
		return false  # Heat Sink Rounds
	if k.when == AttackHook.WHEN_COUNTER and not BladeForms.countering(w):
		return false  # Counter's wave
	if k.delay_ticks <= 0 and merged(w, k, at):
		return false  # Explosive's blasts past 8 a tick merge
	var dmg := k.damage_for(parent.base_damage)
	if k.child.form == AttackSpec.Form.WEAPON and k.damage <= 0:  # A share of the weapon's
		dmg = maxi(1, Modifiers.weapon_damage(w) * k.damage_permille / 1000)
	var c := parent.child(at, dmg, tags_of(k.child), k.child.effect_id)
	if not parent.wand.is_empty() and k.child.effect_id == &"gun_mine" and parent.wand.returning:
		return false  # A recovered, unspent mine does not explode at the muzzle.
	if not parent.wand.is_empty() and k.child.effect_id == &"chain_blast":
		if parent.wand.get("blast", false):
			return false
		var lane := parent.wand
		var excess := maxf(0.0, lane.size - 1.0)
		c.radius_m = k.child.radius_m * minf(1.5, 1.0 + excess * 0.5)
		if lane.shotgun:
			c.radius_m *= 0.75
		c.wand = lane.duplicate()
		c.wand.blast = true
		c.wand.share = int(lane.share) * k.damage_permille / 1000
	if parent.secondary:  # O91; SecondaryProc: a secondary's hook at its proc, its cast at its damage
		var pm := SecondaryProc.permille(w)
		c.proc_pct = maxi(1, c.proc_pct * pm / 1000)
		if k.child.has_tag(WandCasts.TAG_CAST):
			c.damage = maxi(1, c.damage * pm / 1000)
			c.base_damage = c.damage
	c.exclude = exclude
	if k.child.form == AttackSpec.Form.BOLT and exclude >= 0:  # From past the enemy it hit
		c.muzzle_m = w.actors.radius[exclude] + k.child.radius_m + MUZZLE_GAP_M
		# Measured from the enemy's centre (a projectile's hit point is its own centre at contact,
		# a bolt's radius short of the enemy's edge, so the child spawned inside the enemy and hit it again)
		c.origin = w.actors.pos(exclude)
	if k.delay_ticks > 0:  # Long Shadow's afterimage waits
		ModifierRuntime.queue_hook(w, k, c)
		return false
	WandCasts.note(w, k, at, c.angle)  # The views draw the small spell where it is cast
	w.hook_chain.append(String(k.id))
	var landed := false
	if not parent.wand.is_empty() and k.child.effect_id == &"split_shot":
		landed = KeeperPatterns.split(w, k, parent.wand, c)
	else:
		landed = launch(w, k.child, c)
	w.hook_chain.remove_at(w.hook_chain.size() - 1)
	ElementLevelsFsf.overcharge(w, k, parent, exclude)  # Lightning Lv 3, the strike
	return landed


## Hook `k` is a merge-tracked blast
## (WandTable.blast_merge_ids: Explosive's) about to go off at `at`. Past WandTable.blast_merge_after of them this tick,
## one within its radius of a blast already set off this tick merges into it: it doesn't go off (true; counted in
## World.blast_merged). A volley's blasts land together, so the 9th and later that overlap add nothing; one farther
## away still goes off. Below the count nothing changes.
static func merged(w: World, k: AttackHook, at: Vector2) -> bool:
	var t := w.wand_table if w.wand_table != null else _wand_defaults
	if not t.blast_merge_ids.has(k.id):
		return false
	return merged_at(w, at, k.child.radius_m)


## merged()'s budget for any blast of radius `r` at `at` (the Bomb's): past blast_merge_after blasts this
## tick, one within `r` of a blast already set off merges into it (true); else it is counted and goes off.
static func merged_at(w: World, at: Vector2, r: float) -> bool:
	var t := w.wand_table if w.wand_table != null else _wand_defaults
	if t.blast_merge_after <= 0:
		return false
	if w.blast_tick != w.tick:
		w.blast_tick = w.tick
		w.blast_pos = PackedVector2Array()
		w.blast_merged = 0
	if w.blast_pos.size() >= t.blast_merge_after:
		var r2 := r * r
		for p in w.blast_pos:
			if (p - at).length_squared() <= r2:
				w.blast_merged += 1
				return true
	w.blast_pos.append(at)
	return false


## The SimEvent tag bits a hook's child carries: a burst is area, a seeking beam a chain, an arc melee, a bolt or a
## ray a projectile.
static func tags_of(spec: AttackSpec) -> int:
	match spec.form:
		AttackSpec.Form.BURST:
			return SimEvent.TAG_AREA
		AttackSpec.Form.BEAM:
			return SimEvent.TAG_CHAIN if spec.seek else SimEvent.TAG_PROJECTILE
		AttackSpec.Form.ARC:
			return SimEvent.TAG_MELEE
	return SimEvent.TAG_PROJECTILE


# --- Moments the drivers report -----------------------------------------------------------------------------
## Combo step `step` (spec `spec`) resolved with base damage `base` and it is an Nth step: its ON_NTH hooks fire from
## the player (Overcharge's shockwave). Returns the first hook's damage (Resonance's share), 0 if none ran.
static func on_nth(w: World, spec: AttackSpec, base: int, root: int) -> int:
	var first := 0
	var ctx := AttackContext.make(
		w.player_pos(), w.swing_angle, base, root, SimEvent.TAG_MELEE, &""
	)
	for k in spec.hooks_on(AttackSpec.Trigger.ON_NTH):
		if first == 0:
			first = k.damage_for(base)
		run_hook(w, k, ctx, w.player_pos(), -1)
	return first


## The spec player projectile `pi` runs (its own, ProjectileStore.spec_key); a projectile without one (a
## Wingman volley, a Thorn Mantle bolt, a spec gone with a build change) reads the Gun bolt's, v0.5's rule. Null for
## an enemy's.
static func projectile_spec(w: World, pi: int) -> AttackSpec:
	var p := w.projectiles
	if p.team[pi] != ActorStore.TEAM_PLAYER:
		return null
	var key := p.spec_key[pi]
	if key != "":
		var s := Modifiers.book(w).find(key)
		if s != null:
			return s
	return Modifiers.bolt(w)


## The effect id a projectile's hit carries: ItemProcs.bolt_effect (a drone's, a thorn's, a plain shot's
## none), or a hook's projectile's own (Echo Slash's crescent, Split Shot's splits, Shatter's shards).
static func projectile_effect(spec: AttackSpec, tags: int) -> StringName:
	var fx := ItemProcs.bolt_effect(tags)
	if fx == &"" and spec != null and spec.depth > 0:
		return spec.effect_id
	return fx


## The proc coefficient a projectile's hit carries (HIT.proc_pct): 100 at depth 0, halving per hook
## level of its spec (a trigger's child spell, a split: 50, then 25), as a launched hook attack's hits do.
static func projectile_proc(spec: AttackSpec) -> int:
	return 100 if spec == null else maxi(1, 100 >> spec.depth)


## A player projectile landed on actor `i` at `at` (World phase 9, ItemProcs.on_bolt_hit): its spec's ON_HIT hooks
## (the projectile's own spec, and its ON_KILL hooks on a kill; MX1 read the Gun bolt's for every player
## projectile, v0.5's rule, which stays for a projectile without a spec). A hook with an `every` fires on every Nth
## landed bolt, counted once per landed bolt on World.chain_count, at most once per root (World.chain_root, set when
## it fires). A projectile's hook child launches one level below the projectile's spec.
static func on_projectile_hit(w: World, i: int, pi: int, at: Vector2) -> void:
	var spec := projectile_spec(w, pi)
	if spec == null:
		return
	var hooks := _landed_hooks(w, i, spec)
	if hooks.is_empty():
		return
	var root := w.projectiles.root_id[pi]
	var p := w.projectiles
	var ang := Kin.angle_of(Vector2(p.vel_x[pi], p.vel_y[pi]))  # A hook's slash, split, way
	var ctx := AttackContext.make(at, ang, p.damage[pi], root, p.tags[pi], &"")
	ctx.depth = spec.depth
	ctx.proc_pct = maxi(1, 100 >> spec.depth)
	_second_of(w, pi, ctx)  # v0.8.0 MR
	ctx.wand = KeeperVolley.lane(w, pi)
	if not ctx.wand.is_empty() and not WandAllowance.hook(w, ctx.wand, w.actors.ids[i]):
		hooks = hooks.filter(
			func(k: AttackHook) -> bool:
				return k.child != null and k.child.effect_id == &"split_shot"
		)
	_run_contact_hooks(w, i, hooks, at, ctx)


## A spirit or machine makes contact directly. Keep the bolt's status, slow,
## crit, kill and every-N hooks without simulating a second projectile.
static func weapon_contact(
	w: World, i: int, origin: Vector2, damage: int, root: int, tags: int, secondary := false
) -> int:
	var spec := Modifiers.bolt(w)
	var at := w.actors.pos(i)
	var dir := Kin.angle_of(at - origin) if at != origin else w.aim_angle
	var ctx := AttackContext.make(at, dir, damage, root, tags, &"")
	if secondary:
		ctx.secondary = true
		ctx.proc_pct = 50
		ctx.repeat = true
	var previous := w.hit_spec
	w.hit_spec = spec
	var got := _hit(w, i, ctx, origin, at)
	w.hit_spec = previous
	if got > 0:
		ItemProcs.apply_bolt_slow(w, i, spec, root)
		_run_contact_hooks(w, i, _landed_hooks(w, i, spec), at, ctx)
	return got


static func _landed_hooks(w: World, i: int, spec: AttackSpec) -> Array[AttackHook]:
	var hooks := spec.hooks_on(AttackSpec.Trigger.ON_HIT)
	if w.actors.dead[i] == 1:
		hooks.append_array(spec.hooks_on(AttackSpec.Trigger.ON_KILL))
	if w.last_hit_crit:  # The wand's On Crit (Damage.hit set it for this projectile's hit)
		hooks.append_array(spec.hooks_on(AttackSpec.Trigger.ON_CRIT))
	return hooks


static func _run_contact_hooks(
	w: World, i: int, hooks: Array[AttackHook], at: Vector2, ctx: AttackContext
) -> void:
	var root := ctx.root
	for k in hooks:
		if k.every > 0:
			w.chain_count += 1  # once per landed bolt, however many counted hooks
			break
	for k in hooks:
		if k.every > 0 and (w.chain_count % k.every != 0 or w.chain_root == root):
			continue
		run_hook(w, k, ctx, at, i)


## Player projectile `pi` ended at `at` (a hit that stopped it, a wall, its life): its spec's ON_END hooks
## from there, then what an ending projectile leaves (Flame Trail's fire).
static func on_projectile_end(w: World, pi: int, at: Vector2) -> void:
	if w.projectiles.team[pi] != ActorStore.TEAM_PLAYER:
		return
	if not w.forge.marks.is_empty():
		FusionFlight.finish(w, pi, at)
	var spec := projectile_spec(w, pi)
	if Bomb.is_bomb(spec) and Bomb.touches(w, pi):
		Bomb.blast(w, spec, pi, at)  # The bomb bursts where it ends
	if spec != null and spec.void_mm > 0:
		VoidMods.on_end(w, spec, pi, at)  # Ring, Echo and Split queue
	if spec != null and spec.lance > 0:
		LanceMods.on_end(w, spec, pi, at)  # Ring
	if spec != null and spec.wave_mm > 0:
		WaveMods.on_end(w, spec, pi, at)  # Split's two waves
	if spec != null and not spec.hooks.is_empty():
		var p := w.projectiles
		var ang := Kin.angle_of(Vector2(p.vel_x[pi], p.vel_y[pi]))
		var ctx := AttackContext.make(at, ang, p.damage[pi], p.root_id[pi], p.tags[pi], &"")
		ctx.depth = spec.depth
		ctx.proc_pct = maxi(1, 100 >> spec.depth)
		_second_of(w, pi, ctx)  # v0.8.0 MR
		ctx.wand = KeeperVolley.lane(w, pi)
		_run(w, spec, AttackSpec.Trigger.ON_END, ctx, at, -1, 0)
		Remnants.on_bolt_end(w, spec, pi, at)  # Double Exposure's path


## Projectile `pi`'s hit or end carries what the bolt was: secondary, a repeat's (ProjectileStore).
static func _second_of(w: World, pi: int, ctx: AttackContext) -> void:
	var kind := w.projectiles.second_of(pi)
	ctx.secondary = (kind & ProjectileStore.SECONDARY) != 0
	ctx.repeat = (kind & ProjectileStore.REPEAT) != 0


## The next landed bolt fires the bolt's first every-N ON_HIT hook (Static Chain's "ready" mark).
static func bolt_hook_ready(w: World) -> bool:
	for k in Modifiers.bolt(w).hooks_on(AttackSpec.Trigger.ON_HIT):
		if k.every > 0:
			return (w.chain_count + 1) % k.every == 0
	return false
