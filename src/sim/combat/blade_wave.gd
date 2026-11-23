class_name BladeWave
extends RefCounted
## The Blade's finisher (the combo's last step, the spin) also throws one slash wave the way the swing goes (the
## facing, as every Blade swing): a flying slash
## (a bolt with an arc's width, so the views draw it as the Blade's crescent) that flies the player table's
## finisher_wave_range_m, as wide as finisher_wave_width_m, through every enemy in its way, and ends on a wall. It
## deals finisher_wave_permille of the spin's hit and carries the spin's statuses, elements and hit hooks
## (Modifiers.inherit, as Finisher+'s shockwave does), one hook level down (half the proc coefficient). Its spec
## is compiled into the build's book with the combo (compile) and launched through the shared form path
## (Attacks.launch: the player projectile store and its sweep). No randomness, no trig.

const ID := &"finisher_wave"
## It goes through every enemy (more than any room holds).
const PIERCE_ALL := 999
## The crescent's half-width as the views draw it (1/4096 turns; ~35 degrees each side).
const HALF_ARC := 400


## The wave's spec as the player table has it, or null unless the build is the Blade alone (a lab world holding both
## weapons keeps its old combo).
static func base(w: World) -> AttackSpec:
	var t := w.player
	if (
		t.combo.is_empty()
		or t.weapons != PlayerTable.WEAPON_BLADE
		or t.finisher_wave_range_m <= 0.0
	):
		return null
	var s := AttackSpec.new()
	s.id = ID
	s.effect_id = ID
	s.form = AttackSpec.Form.BOLT
	s.tags = PackedStringArray([Modifiers.TAG_PROJECTILE, Modifiers.TAG_HOOK])
	s.depth = 1
	s.radius_m = t.finisher_wave_width_m * 0.5
	s.speed = t.finisher_wave_speed
	# It leaves from the muzzle, just past the hero's body, and its centre ends finisher_wave_range_m from the hero.
	var muzzle := t.radius_m + s.radius_m + Attacks.MUZZLE_GAP_M
	s.life_ticks = maxi(1, ceili((t.finisher_wave_range_m - muzzle) / maxf(0.001, s.speed)))
	s.half_arc = HALF_ARC
	s.pierce = PIERCE_ALL
	return s


## Compile time (Modifiers.compile_for, after the combo's steps): the wave takes the compiled finisher's payload.
static func compile(w: World, b: AttackBook, max_depth: int) -> void:
	var s := base(w)
	if s == null:
		return
	Modifiers.inherit(s, b.spec(Modifiers.step_id(w.player.combo.size() - 1)), false, max_depth)
	b.add(s)


## The finisher's swing resolved for `dmg` (PlayerKit._resolve_swing): the wave leaves the hero along the swing's angle.
static func throw(w: World, dmg: int) -> void:
	if not Modifiers.book(w).has(ID):
		return
	var spec := Modifiers.book(w).spec(ID)
	var share := maxi(1, (dmg * w.player.finisher_wave_permille + 500) / 1000)
	var root := AttackContext.make(w.player_pos(), w.swing_angle, dmg, w.swing_root, 0, &"")
	var ctx := root.child(w.player_pos(), share, Attacks.tags_of(spec), ID)
	Attacks.launch(w, spec, ctx)


## Projectile `pi` is a finisher wave (ProjectileMoves.pierce: a body it goes through spends its flight, so it still
## ends finisher_wave_range_m out).
static func is_wave(w: World, pi: int) -> bool:
	var p := w.projectiles
	if p.team[pi] != ActorStore.TEAM_PLAYER or pi >= p.spec_key.size() or p.spec_key[pi] == "":
		return false
	var s := Attacks.projectile_spec(w, pi)
	return s != null and s.id == ID
