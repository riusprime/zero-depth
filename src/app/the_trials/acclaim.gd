extends RefCounted
## Crowd reactions are outcomes of combat, never a resource the Keeper has to spend.
## One dodge per dash and one spell feat per cast, regardless of pellet or target count.

const STIR := 4
const FRENZY := 7
const QUIET := 120
const DECAY := 30
const CHAIN := 120

var points := 0
var peak := 0
var frenzies := 0
var stir_tick := -1
var frenzy_tick := -1
var dodge_tick := -1
var _decay_at := 0
var _kills := PackedInt32Array()
var _dash_scored := false
var _last_dodge := -100


func reset_chain() -> void:
	points = 0
	_kills.clear()
	_dash_scored = false


func advance(w: World, cursor: int, hit_elite: bool, dodged_seal: bool) -> void:
	var casts := w.trial_spells.take_feats()
	# The crowd cannot chain into another Frenzy here, but a well-timed
	# dash must still trigger Dusk Mirror during the existing one.
	var frenzied := w.tick < w.trial_spells.frenzied_until
	if points > 0 and w.tick >= _decay_at:
		points -= 1
		_decay_at += DECAY
	var gain := casts * 2 + (3 if hit_elite else 0)
	var pellets := 0
	if not w.is_dashing():
		_dash_scored = false
	var dodge := dodged_seal
	for event in w.events_since(cursor):
		if (
			event.kind == SimEvent.Kind.DAMAGE
			and event.owner_id == w.actors.ids[0]
			and event.tags & SimEvent.TAG_SKILL
		):
			pellets += 1
		if not frenzied and event.kind == SimEvent.Kind.KILL and event.target_id != w.actors.ids[0]:
			while not _kills.is_empty() and _kills[0] < w.tick - CHAIN:
				_kills.remove_at(0)
			_kills.append(w.tick)
			if _kills.size() >= 3:
				gain += 2
				_kills.clear()
			if w.tick - _last_dodge <= 60:
				gain += 2
				_last_dodge = -100
		if (
			event.kind == SimEvent.Kind.HIT
			and event.target_id == w.actors.ids[0]
			and event.amount > 0
			and w.dash_iframes_active()
		):
			dodge = true
	# A well-placed Scatter Blast counts once, even when all seven pellets land.
	if pellets >= 3:
		gain += 2
	if not _dash_scored and (dodge or _close_call(w)):
		gain += 2
		_dash_scored = true
		dodge_tick = w.tick
		if not frenzied:
			_last_dodge = w.tick
	if gain > 0:
		cheer(w, gain)


## A clean dodge can leave a shot just outside contact. Count a narrow pass through
## a live hostile projectile or charge even when the damage pipeline saw no hit.
func _close_call(w: World) -> bool:
	if not w.dash_iframes_active():
		return false
	var p := w.player_pos()
	var shots := w.projectiles
	var margin := w.actors.radius[0] + 0.6
	for i in shots.size():
		if shots.team[i] != ActorStore.TEAM_ENEMY or shots.damage[i] <= 0:
			continue
		var delta := Vector2(shots.pos_x[i], shots.pos_y[i]) - p
		if delta.length_squared() <= (shots.radius[i] + margin) * (shots.radius[i] + margin):
			return true
	var a := w.actors
	for i in range(1, a.size()):
		if a.state[i] == EnemyAi.State.ACTIVE and EnemyAi.flags_of(a.kinds[i]) & EnemyAi.F_CHARGES:
			if a.pos(i).distance_to(p) < a.radius[i] + margin:
				return true
	return false


func cheer(w: World, gain: int) -> void:
	if w.tick < w.trial_spells.frenzied_until:
		return
	var before := points
	points += gain
	peak = maxi(peak, points)
	_decay_at = w.tick + QUIET + DECAY
	if points >= FRENZY:
		reset_chain()
		frenzy_tick = w.tick
		frenzies += 1
		w.trial_spells.frenzy(w)
	elif before < STIR and points >= STIR:
		stir_tick = w.tick
