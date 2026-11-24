class_name BossDoom
extends RefCounted
## The Siege Engine's Doom Shell (BossSiegeTable.doom_*, cart_*; BossFightStore.sg_doom_*, sg_cart_*): an ammo cart
## rolls across the room to the boss. Run by BossSiege, beside the boss's attacks.
## - From doom_phase, carts_in(phase) carts a phase, each one a big beat sent by BossSiegeBeats
##   (send), so never with a lock or a Shockwave.
## - The cart sets off from the room's wall farthest from the boss (the next farthest when a wall other than a
##   boulder stands in its way; none: it tries again a second later) and rolls straight to the boss's edge. It starts
##   slowly, so the hero sees that something is coming and has time to go for it: cart_slow per mille of its full
##   speed for cart_slow_ticks, then a ramp up to its full speed (BossSiegeTable.cart_roll); it arrives
##   cart_arrive_ticks after it set off. It is an actor of cart_kind in the CART state (a script row; its HP cart_hp
##   per mille of the boss's max HP, its radius cart_radius_m), hittable at once; it moves only along its line, and
##   shatters every boulder it touches on the way, so it cannot be blocked.
## - It arrives: it is gone (no kill), the boss rages (BossSiegeRage) and doom_ticks later the Doom Shell fires:
##   doom_hit per mille of max HP to a hero the boss can see; a hero in cover takes nothing and the boulders on the
##   line shatter (BossSiege.take_cover).
## - Destroyed first (a kill like any), it is the hero's reward: its blast costs the boss cart_break per mille of his
##   max HP wherever he stands (Damage.share, as the hero's: his bar, his phase gate and his death follow as from any
##   hit) and never hurts the hero; a boss within cart_blast_m of it also takes strip_taken per mille for strip_ticks
##   (BossSiege.taken_permille).
## Pure: no stream is drawn.

## The cart's own actor state (EnemyAi.State, BossAi's and the eggs' come first).
const CART := 10
## STATUS_APPLY effects (source the boss). SENT: a cart sets off (pos = where, amount = its roll's ticks). CART_UP: the
## cart's body arrived in the world (target the cart). DESTROYED: it was destroyed and blew (pos = where, amount = the
## HP it cost the boss, amount_applied = 1 when it stripped the boss's armour). ARRIVED: it reached the boss (amount =
## ticks to the Doom Shell). DOOM: the Doom Shell fired (amount = the HP it cost, amount_applied = the boulders it
## shattered, -1 when the hero stood in the open). STRIPPED: the boss's armour is off (amount = its ticks).
const SENT := &"siege_cart"
const CART_UP := &"siege_cart_up"
const DESTROYED := &"siege_cart_destroyed"
const ARRIVED := &"siege_cart_arrived"
const DOOM := &"siege_doom_shell"
const STRIPPED := &"siege_armour_stripped"
## The damage's effect ids of the Doom Shell and the cart's blast (on the boss).
const DOOM_EFFECT := &"boss_doom_shell"
const BLAST_EFFECT := &"boss_cart_blast"
## The cart stops this far from the boss's edge, and sets off this far inside the wall.
const ARRIVE_GAP_M := 0.1
const EDGE_M := 0.5
## The markers point at the boulders while a cart has this little of its roll left (and while the shell is due).
const WARN_TICKS := 120


## BossSiege.advance: boss i's carts in `phase`.
static func advance(w: World, i: int, st: BossSiegeTable, phase: int) -> void:
	var fs := w.boss_fight
	if phase >= st.doom_phase and fs.sg_doom_phase != phase:
		fs.sg_doom_phase = phase
		fs.sg_doom_n = 0
	if fs.sg_doom_at >= 0:
		if w.tick >= fs.sg_doom_at:
			_fire(w, i, st)
		return
	if fs.sg_cart_from >= 0:
		_roll(w, i, st)


## True while a cart is out or a Doom Shell is due.
static func busy(w: World) -> bool:
	return w.boss_fight.sg_cart_from >= 0 or w.boss_fight.sg_doom_at >= 0


## True while a Doom Shell comes: its cart has WARN_TICKS of its roll left or less, or it is due.
static func coming(w: World, st: BossSiegeTable) -> bool:
	var bs := w.boss_fight
	if bs.sg_doom_at >= 0:
		return true
	return bs.sg_cart_from >= 0 and w.tick - bs.sg_cart_from >= st.cart_arrive_ticks() - WARN_TICKS


## Sends a cart along the farthest open way. False when no way is open (BossSiegeBeats tries again later).
static func send(w: World, i: int, st: BossSiegeTable) -> bool:
	var bs := w.boss_fight
	var way := way_of(w, i, st)
	if way.is_empty() or w.enemy_table(st.cart_kind) == null:
		return false
	bs.sg_doom_n += 1
	bs.sg_cart = -1
	bs.sg_cart_from = w.tick
	bs.sg_cart_ax = way[0].x
	bs.sg_cart_ay = way[0].y
	bs.sg_cart_bx = way[1].x
	bs.sg_cart_by = way[1].y
	w.queue_egg(st.cart_kind, way[0], [CART])
	var e := _event(w, i, SENT, way[0])
	e.amount = st.cart_arrive_ticks()
	return true


## [where the cart sets off, where it arrives] for boss i: from the middle of the room's walls, farthest first, the
## first whose straight way to the boss crosses no wall but the boulders; [] when none does.
static func way_of(w: World, i: int, st: BossSiegeTable) -> PackedVector2Array:
	var room := BossSiege.room_of(w, i)
	var e := w.actors.pos(i)
	var r := st.cart_radius_m
	var inner := room.grow(-(r + EDGE_M))
	if not inner.has_area():
		return PackedVector2Array()
	var starts := PackedVector2Array(
		[
			Vector2(inner.position.x, e.y),
			Vector2(inner.end.x, e.y),
			Vector2(e.x, inner.position.y),
			Vector2(e.x, inner.end.y),
		]
	)
	var order: Array[int] = [0, 1, 2, 3]
	for n in range(1, 4):  # Farthest first, ties in the written order
		var k := n
		while k > 0 and Kin.length(starts[order[k]] - e) > Kin.length(starts[order[k - 1]] - e):
			var s := order[k]
			order[k] = order[k - 1]
			order[k - 1] = s
			k -= 1
	var stop := w.actors.radius[i] + r + ARRIVE_GAP_M
	for k in order:
		var a := Vector2(clampf(starts[k].x, inner.position.x, inner.end.x), starts[k].y)
		a.y = clampf(a.y, inner.position.y, inner.end.y)
		var to := e - a
		var d := Kin.length(to)
		if d <= stop + r:
			continue
		var b := a + to / d * (d - stop)
		if _open(w, a, b, r):
			return PackedVector2Array([a, b])
	return PackedVector2Array()


## True when a circle of radius r goes from a to b touching no wall but a boulder.
static func _open(w: World, a: Vector2, b: Vector2, r: float) -> bool:
	var rocks := BossSiege.boulder_obbs(w)
	for k in w.walls_along(a, b, r):
		var wall: Obb = w.walls[k]
		var rock := false
		for o in rocks:
			rock = rock or (o.center == wall.center and o.half == wall.half)
		if not rock and Collide.sweep_vs_obb(a, b, r, wall) >= 0.0:
			return false
	return true


## BossSignatures.make_egg: actor i (just added) is the cart when `egg` says so ([CART]): its HP, its radius, hittable
## at once. Returns false for any other egg.
static func make_cart(w: World, i: int, egg: Array) -> bool:
	if egg.size() != 1 or int(egg[0]) != CART:
		return false
	var bs := w.boss_fight
	var a := w.actors
	var boss := a.index_of(bs.sg_boss) if bs.sg_boss >= 0 else -1
	if boss < 0 or bs.sg_cart_from < 0:
		leave(w, i)
		return true
	var st := BossAi.table_of(w, boss).siege
	a.hp[i] = maxi(1, a.max_hp[boss] * st.cart_hp / 1000)
	a.max_hp[i] = a.hp[i]
	a.radius[i] = st.cart_radius_m
	a.invuln[i] = 0
	a.facing[i] = Kin.angle_of(
		Vector2(bs.sg_cart_bx - bs.sg_cart_ax, bs.sg_cart_by - bs.sg_cart_ay)
	)
	EnemyAi.enter_state(a, i, CART)
	bs.sg_cart = a.ids[i]
	var e := _event(w, boss, CART_UP, a.pos(i))
	e.target_id = a.ids[i]
	e.amount = st.cart_arrive_ticks()
	return true


## Actor i goes without a kill (a cart that arrived or crumbled, a turret a shell destroyed).
static func leave(w: World, i: int) -> void:
	w.actors.dead[i] = 1
	w.actors.hp[i] = 0
	EnemyAi.enter_state(w.actors, i, BossSignatures.EGG_GONE)


## Where the cart stands `t` ticks into its roll (its slow start, then its full speed).
static func cart_at(w: World, st: BossSiegeTable, t: int) -> Vector2:
	var bs := w.boss_fight
	var a := Vector2(bs.sg_cart_ax, bs.sg_cart_ay)
	var b := Vector2(bs.sg_cart_bx, bs.sg_cart_by)
	var whole := st.cart_ticks * 1000
	return a + (b - a) * (mini(st.cart_roll(t), whole) / float(whole))


## How far along its way the cart is `t` ticks into its roll, 0..1000.
static func progress(st: BossSiegeTable, t: int) -> int:
	var whole := st.cart_ticks * 1000
	return mini(st.cart_roll(t), whole) * 1000 / whole


static func _roll(w: World, i: int, st: BossSiegeTable) -> void:
	var bs := w.boss_fight
	var t := w.tick - bs.sg_cart_from
	if bs.sg_cart < 0:
		if t > 1:  # Its body never came (no room for it): no cart this time
			bs.sg_cart_from = -1
		return
	var ci := w.actors.index_of(bs.sg_cart)
	if ci < 0 or w.actors.dead[ci] == 1:
		_blast(w, i, st, cart_at(w, st, t - 1))
		return
	var at := cart_at(w, st, t)
	BossSiege.smash_at(w, at, st.cart_radius_m)
	w.actors.set_pos(ci, at)
	if t < st.cart_arrive_ticks():
		return
	leave(w, ci)
	bs.sg_cart = -1
	bs.sg_cart_from = -1
	bs.sg_doom_at = w.tick + st.doom_ticks
	var e := _event(w, i, ARRIVED, at)
	e.amount = st.doom_ticks
	BossSiegeRage.begin(w, i, st)


## The cart was destroyed at `at`: it blasts (the class comment's rule).
static func _blast(w: World, i: int, st: BossSiegeTable, at: Vector2) -> void:
	var bs := w.boss_fight
	bs.sg_cart = -1
	bs.sg_cart_from = -1
	var a := w.actors
	var cost := a.max_hp[i] * st.cart_break / 1000
	var got := Damage.share(w, i, cost, a.ids[0], a.pos(i), BLAST_EFFECT)
	var strip := AttackShapes.disc_touches(at, st.cart_blast_m, w.actors.pos(i), w.actors.radius[i])
	var e := _event(w, i, DESTROYED, at)
	e.amount = got
	e.amount_applied = 1 if strip else 0
	if strip:
		bs.sg_strip_until = w.tick + st.strip_ticks
		var s := _event(w, i, STRIPPED, w.actors.pos(i))
		s.amount = st.strip_ticks


## The Doom Shell fires (the class comment's rule).
static func _fire(w: World, i: int, st: BossSiegeTable) -> void:
	w.boss_fight.sg_doom_at = -1
	var got := 0
	var shattered := -1
	if not w.player_dead():
		shattered = BossSiege.take_cover(w, i)
		if shattered < 0:
			got = SafeArea.hurt(w, i, st.doom_hit, SafeArea.Mode.ONCE, st.shell_cause, DOOM_EFFECT)
	var e := _event(w, i, DOOM, w.actors.pos(i))
	e.target_id = w.actors.ids[0]
	e.amount = got
	e.amount_applied = shattered


## The hero is dead or outside the room, or the boss is gone: the cart crumbles (no blast) and a Doom Shell due goes.
static func cancel(w: World) -> void:
	var bs := w.boss_fight
	var ci := w.actors.index_of(bs.sg_cart) if bs.sg_cart >= 0 else -1
	if ci >= 0 and w.actors.dead[ci] == 0:
		leave(w, ci)
	bs.sg_cart = -1
	bs.sg_cart_from = -1
	bs.sg_doom_at = -1


static func _event(w: World, i: int, effect: StringName, at: Vector2) -> SimEvent:
	var id := w.actors.ids[i]
	var e := w.emit_event(SimEvent.Kind.STATUS_APPLY, id, id, id, at)
	e.effect_id = effect
	return e


## BossSiege.state's cart part: "cart" ({} or "id" (its actor id, -1 until its body arrives), "position", "from",
## "to", "hp", "max", "progress" (0..1000 along its way), "left" (ticks of its roll), "state" (&"rolling")), "doom"
## (ticks until the Doom Shell fires, -1 none due).
static func state(w: World, st: BossSiegeTable) -> Dictionary:
	var fs := w.boss_fight
	var cart := {}
	if fs.sg_cart_from >= 0:
		var t := w.tick - fs.sg_cart_from
		var ci := w.actors.index_of(fs.sg_cart) if fs.sg_cart >= 0 else -1
		cart = {
			"id": fs.sg_cart,
			"position": w.actors.pos(ci) if ci >= 0 else cart_at(w, st, t),
			"from": Vector2(fs.sg_cart_ax, fs.sg_cart_ay),
			"to": Vector2(fs.sg_cart_bx, fs.sg_cart_by),
			"hp": w.actors.hp[ci] if ci >= 0 else 0,
			"max": w.actors.max_hp[ci] if ci >= 0 else 0,
			"progress": progress(st, t),
			"left": maxi(0, st.cart_arrive_ticks() - t),
			"state": &"rolling",
		}
	return {
		"cart": cart,
		"cart_blast": st.cart_blast_m,
		"doom": maxi(0, fs.sg_doom_at - w.tick) if fs.sg_doom_at >= 0 else -1,
	}
