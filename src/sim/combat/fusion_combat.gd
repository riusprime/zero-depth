class_name FusionCombat
extends RefCounted
## Mark lifetimes follow gameplay, not the clock that advances while choices are open.
## Iterate only the pre-existing marks. Newly spawned cues always have their full lifetime.

const R := FusionRecipes.Recipe
const AFTERSHOCK := 8
const ERUPTION := 20


static func advance(w: World) -> void:
	var marks := w.forge.marks
	for k in range(marks.size() - 1, -1, -1):
		var m := marks[k]
		m.left -= 1
		if RangedFusions.ours(m.recipe) and m.kind != &"flight":
			RangedFusions.advance(w, m)
			if m.left <= 0:
				marks.remove_at(k)
			continue
		if int(m.recipe) >= R.IRON_WAKE and int(m.recipe) <= R.BLADE_STITCH:
			BladeFusions.advance(w, m)
		match m.kind:
			&"flight", &"well", &"ember_ball":
				FusionFlight.step(w, m)
			&"moon":
				FusionFlight.armed(w, m)
			&"moon_link":
				FusionFlight.explode(w, m)
			&"spike":
				FusionFlight.recall(w, m)
			&"choir":
				if FurnaceChoir.slot(w) < 0:
					m.left = 0
			&"mill":
				FusionArsenal.grind(w, m)
			&"mill_lift":
				FusionArsenal.lift(w, m)
			&"feather", &"feather_call":
				FusionArsenal.feather(w, m)
			&"sunwheel":
				FusionWeave.orbit(w, m)
			&"briar_bud":
				FusionWeave.flower(w, m)
			&"thunderhead":
				FusionWeave.discharge(w, m)
			&"glass_lance":
				FusionWeave.shatter(w, m)
			&"crest", &"inward", &"shard", &"mill_return", &"splinter":
				FusionStrike.glide(w, m)
			&"surge":
				FusionFields.surge(w, m)
			&"seal":
				FusionFields.seal(w, m)
			&"eruption":
				if int(m.n) == 1 and int(m.left) == ERUPTION - AFTERSHOCK:
					m.n = 0
					m.left = ERUPTION
					FusionStrike.strip(w, m, m.a, m.b)
		if m.left <= 0:
			marks.remove_at(k)


## Only the actual swing carves a crack. Echoes and secondary slashes never double the combo.
static func swing(w: World, ctx: AttackContext) -> void:
	BladeFusions.swing(w, ctx)
	var at := Fusions.active(w, R.EARTHBREAKER)
	if at >= 0:
		_earthbreaker(w, ctx, at)
	if Fusions.active(w, R.ICE_MILL) >= 0:
		FusionArsenal.recall(w, ctx.origin)
	var cloud := Fusions.active(w, R.THUNDERHEAD)
	if cloud >= 0:
		FusionWeave.charge(w, ctx, cloud)
	var lance := Fusions.active(w, R.GLASS_LANCE)
	if lance >= 0:
		FusionWeave.thrust(w, ctx, lance)


## Use Fissure's original length and damage progression. Width is the new upgrade.
static func _earthbreaker(w: World, ctx: AttackContext, at: int) -> void:
	var n := w.fusions[at + Fusions.SECONDARY_LEVEL] - 1
	var radius := 0.6 + w.fusions[at + Fusions.UPGRADES] * 0.1
	var dmg := maxi(1, ctx.damage * (700 + 100 * n) / 1000)
	var a := ctx.origin
	var b := FusionStrike.clip(w, a, a + Kin.dir(ctx.angle) * (4.0 + n * 0.5))
	if Kin.length(a - b) >= 0.1:
		w.forge.add(R.EARTHBREAKER, &"crack", a, b, 300, dmg, radius)
	if not PlayerKit.is_finisher(w, ctx.step):
		return
	# Only cracks still present on the finishing swing can cross and discharge twice.
	var cracks: Array[Dictionary] = []
	for m in w.forge.marks:
		if m.kind == &"crack":
			for other in cracks:
				if FusionStrike.crosses(other.a, other.b, m.a, m.b):
					m.n = 1
					other.n = 1
			cracks.append(m)
	for m in w.forge.marks:
		if m.kind == &"crack":
			m.kind = &"eruption"
			m.span = ERUPTION
			m.left = ERUPTION
			FusionStrike.strip(w, m, m.a, m.b)
