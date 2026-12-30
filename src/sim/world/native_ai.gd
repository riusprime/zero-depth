class_name NativeAi
extends RefCounted
## The enemies' thinking (tick phase 3) and steering (phase 5), run by the native side (World.native): ZdWorld.think
## and ZdWorld.move (native/src/zd_ai.cpp), for every row whose kind the per-kind table runs (NativeKindTable: the
## NATIVE and HOOKED kinds, the horde, the critters and the biome variants). Inside: the walk plan on its staggered
## ticks (the neighbour push, the wall check, the flow field), the state machine, the aim and turning, the walk and
## the charge. Each call hands back intents, ascending by row and then by code, for what needs a random draw (every
## draw stays on the sim's named streams, here) or a GDScript rule; they are applied below in that order. The rows the
## table leaves to GDScript (bosses, elites, the Ruins and Night Rocks signatures, the Cinder Priest, eggs, dummies:
## ZdWorld.rows_for_script) think after the native call in phase 3 and steer before it in phase 5 (BossAi, EnemyAi,
## World.dummy_think / dummy_steer). The arithmetic is single precision and the same on every run and every platform
## (the fixtures in tests/golden/fixtures/native_*.txt); the native side keeps nothing between calls, so a snapshot
## restores exactly.
## No local here holds a store column across a native call: each read goes through the store again.

## The intents (zd_ai.h Intent), in the order a row's intents come.
enum Intent {
	THINK_TICK = 2,  # Variants.on_think (the Rubble Warden's crust)
	MOVE_TICK = 3,  # the Mender heals instead of attacking
	WINDUP_START = 4,  # an attack began: its length drawn, and the kind's extras (the spell, the star)
	WINDUP_END = 5,  # the Star Warper's windup ran out: the hero on the star cancels the blink
	RELOCATE = 6,  # a Sniper's recovery ended: its next spot is drawn
	CHARGE_STEP = 7,  # a charge with a trail stepped (Variants.on_charge_step)
}
const STRIDE := 4
## The hero as the kernels read it (zd_ai.h Hero): x, y, velocity x, y, radius, dead, dashing, the dash's landing x, y.
const HERO_SIZE := 9


## Makes the native side's caches current for world w (the walls, the per-kind table, the flow field). False (with an
## error) when it still refuses: the table rows then stand still this phase.
static func ready(w: World) -> bool:
	var m: Object = w.native
	NativeWorld.sync_walls(w)
	NativeWorld.sync_kinds(w)
	if w.nav.size != Vector2i.ZERO:
		NativeNav.sync(m, w.nav)  # The plans and a relocating Sniper's walk read the field the last flood left
	if not m.has_trig() or m.kind_count() != NativeKindTable.kind_count():
		push_error("NativeAi: the native side has no direction tables or no kind table")
		return false
	return true


static func hero_of(w: World) -> PackedFloat32Array:
	var p := w.player_pos()
	var land := BossChallenge.dash_landing(w) if w.is_dashing() else p
	return PackedFloat32Array(
		[
			p.x,
			p.y,
			w.vel.x,
			w.vel.y,
			w.player.radius_m,
			1.0 if w.player_dead() else 0.0,
			1.0 if w.is_dashing() else 0.0,
			land.x,
			land.y
		]
	)


# --- Phase 3 ---------------------------------------------------------------------------------------------------
## The enemies' thinking: the native rows, their intents, then the script rows.
static func think(w: World) -> void:
	if not ready(w):
		return
	var a := w.actors
	var held := PackedByteArray()  # A spell's stun, a byte a row (none while no spell holds anyone)
	if not w.spell_hold_id.is_empty():
		held.resize(a.size())
		for id in w.spell_hold_id:
			var i := a.index_of(id)
			if i >= 0 and Spells.held_still(w, i):
				held[i] = 1
	var m: Object = w.native
	var pp := w.phase_probe
	if pp != null:
		pp.begin(&"ai.native")
	var n: int = m.think(a, hero_of(w), w.tick, held, w.mines.owner)
	if pp != null:
		pp.end(&"ai.native")
	if n < 0:
		push_error("NativeAi: the native side refused think")
		return
	if n > 0:
		_apply_think(w, m.ai_intents_i())
	_script_think(w, m.rows_for_script(a))


static func _apply_think(w: World, ii: PackedInt32Array) -> void:
	var a := w.actors
	for k in range(0, ii.size(), STRIDE):
		var i := ii[k + 1]
		match ii[k]:
			Intent.THINK_TICK:
				Variants.on_think(w, i)
			Intent.MOVE_TICK:
				EnemyAi._mend(w, i)
			Intent.WINDUP_START:
				_windup_start(w, i)
			Intent.WINDUP_END:
				if StarfallKinds.is_warper(a.kinds[i]):
					if StarfallKinds.cancel(w, i):
						continue
				elif not RegionalAttacks.release(w, i):
					continue
				EnemyAi.enter_state(a, i, EnemyAi.State.ACTIVE)
				a.fire_cd[i] = 0
			Intent.RELOCATE:
				EnemyAi._plan_relocation(w, i)


## An attack's start, after the native side set its state, lock and minimum windup: the windup's length drawn on
## ai:enemy, and the kind's extras (the Arc Caster's spell, its rune's windup and lock on the hero, or its aim; the
## Star Warper's star).
static func _windup_start(w: World, i: int) -> void:
	var a := w.actors
	var t := w.enemy_table(a.kinds[i])
	if t.windup_max_ticks > t.windup_ticks:
		a.windup[i] = w.rng_enemy.range_int(t.windup_ticks, t.windup_max_ticks)
	match EnemyAi.behaviour_of(a.kinds[i]):
		ActorStore.Kind.VOID_RAY, ActorStore.Kind.VOID_BLOOM, ActorStore.Kind.VOID_WEAVER:
			VoidStrikes.lock_crossing(w, i, t)
		ActorStore.Kind.VOID_STALKER, ActorStore.Kind.VOID_KNIGHT:
			VoidStrikes.lock(w, i, t)
		ActorStore.Kind.STAR_WARPER:
			var star := StarfallKinds.mark_spot(w, i)
			a.lock_x[i] = star.x
			a.lock_y[i] = star.y
		ActorStore.Kind.ARC_CASTER:
			a.pick[i] = maxi(0, w.rng_enemy.pick_weighted(t.spell_weights))
			if a.pick[i] == EnemyAi.Spell.RUNE:
				a.windup[i] = t.rune_windup_ticks
				a.lock_x[i] = w.player_pos().x
				a.lock_y[i] = w.player_pos().y
			else:
				EnemyAi._aim(w, i)
	if t.regional_motion != &"":
		RegionalAttacks.windup(w, i, t)


## The rows GDScript runs, ascending: bosses (BossAi), the other enemies (EnemyAi: elites, signatures, the priest,
## eggs, a critter's egg too), dummies.
static func _script_think(w: World, rows: PackedInt32Array) -> void:
	var a := w.actors
	var target := w.player_pos()
	for i in rows:
		match EnemyAi.role_of(a.kinds[i]):
			EnemyAi.Role.BOSS:
				BossAi.think(w, i)
			EnemyAi.Role.ENEMY, EnemyAi.Role.CRITTER:
				EnemyAi.think(w, i)
			_:
				if a.kinds[i] == ActorStore.Kind.DUMMY:
					w.dummy_think(i, target)


# --- Phase 5 ---------------------------------------------------------------------------------------------------
## The enemies' steering, after the hero's step and before the collision passes: the script rows in GDScript, then
## the native rows and their intents.
static func move(w: World) -> void:
	if not ready(w):
		return
	var a := w.actors
	var m: Object = w.native
	var target := w.player_pos()
	for i in m.rows_for_script(a):
		match EnemyAi.role_of(a.kinds[i]):
			EnemyAi.Role.BOSS:
				BossAi.move(w, i)
			EnemyAi.Role.ENEMY, EnemyAi.Role.CRITTER:
				EnemyAi.move(w, i)
			_:
				w.dummy_steer(i, target)
	# ItemProcs.slow_factor as a column, only while a pair or a spell could change it (else the native side reads
	# the freeze and the slow itself)
	var slow := PackedFloat32Array()
	if w.pair_mask != 0 or not w.spell_hold_id.is_empty():
		slow.resize(a.size())
		for i in a.size():
			slow[i] = ItemProcs.slow_factor(w, i)
	var n: int = m.move(a, hero_of(w), slow, float(w.item_mods.slow_permille))
	if n < 0:
		push_error("NativeAi: the native side refused move")
		return
	if n == 0:
		return
	var ii: PackedInt32Array = m.ai_intents_i()
	for k in range(0, ii.size(), STRIDE):
		var i := ii[k + 1]
		if ii[k] == Intent.CHARGE_STEP:
			if a.kinds[i] == ActorStore.Kind.VOID_RAY:
				VoidStrikes.dive_step(w, i)
			else:
				Variants.on_charge_step(w, i, w.enemy_table(a.kinds[i]))
