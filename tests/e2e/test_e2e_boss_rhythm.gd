extends GutTest
## The Gatekeeper's rhythm from the real game: main.tscn, the dev panel (God on) spawns it, and it is watched through
## the frames the game runs. Phase two opens with seven seconds of shielded Stone Spikes.
## The shield drops on release and the next quake waits for the lanes to end.

const S := EnemyAi.State
const M := BossAttackTable.Move
const BOSS := &"gatekeeper"
const BRACE_TICKS := 7 * SimTick.TICKS_PER_SECOND


## Boots, starts a run, God on, and spawns the boss through the dev panel. Returns [E2e, its id].
func _reach() -> Array:
	var e := E2e.new(self)
	var main: Main = await e.boot()
	await e.start_from_menu()
	await e.tap(KEY_QUOTELEFT)
	assert_true(main.is_dev_panel_open())
	await e.click_dev("God")
	var choice := main.get_node("UI/DevPanel").find_child("BossChoice", true, false) as Label
	var w := e.world()
	var name := tr(w.boss_tables[BossLab.table_index(w, BOSS)].name_key)
	for k in 8:
		if choice.text == name:
			break
		await e.click_dev("NextBoss")
		await e.frames(1)
	assert_eq(choice.text, name, "the panel names it")
	await e.click_dev("SpawnBoss")
	await e.frames(3)
	assert_true(w.boss_alive(), "the Gatekeeper came")
	await e.tap(KEY_QUOTELEFT)  # The panel closes, the game takes the stick
	return [e, w.actors.ids[main.driver.reader.boss_index()]]


## The big mechanics running now, as the boss's own modules tell them: "quake" while its quake beat runs,
## "shock_lanes" while a Shock Lanes strike is under way.
func _running(w: World, i: int) -> Array[String]:
	var out: Array[String] = []
	if BossQuake.beat_left(w, i) >= 0:
		out.append("quake")
	var s := w.actors.state[i]
	if w.bosses.attack[BossAi.entry_of(w, i)] >= 0 and (s == S.WINDUP or s == S.ACTIVE):
		if BossAi.attack_of(w, i).move == M.ROW_LANES:
			out.append("shock_lanes")
	return out


func test_seven_second_brace_releases_the_spikes_before_the_first_quake() -> void:
	var got: Array = await _reach()
	var e: E2e = got[0]
	var bid: int = got[1]
	var w := e.world()
	var i := w.actors.index_of(bid)
	assert_gte(i, 0)
	if i < 0:
		return
	# TEST HELPER: its HP is set just under the threshold of phase 1 (a real fight to it is minutes long); everything
	# after is the game: the kneel, the stand, the rhythm, real frames.
	var t := BossAi.table_of(w, i)
	w.actors.hp[i] = maxi(1, t.phase_threshold[1] * w.actors.max_hp[i] / 1000 - 1)
	var stood := -1
	var first_begin := -1
	var first_end := -1
	var second_begin := -1
	var first := ""
	var second := ""
	var brace_start := -1
	var release := -1
	var wrong_shield := 0
	var overlaps := 0
	var prior: Array[String] = []
	for k in 60 * 40:
		await e.frames(1)
		i = w.actors.index_of(bid)
		if i < 0:
			break
		w.actors.hp[0] = w.actors.max_hp[0]  # God is on, and the stick is untouched
		var b := BossAi.entry_of(w, i)
		if stood < 0:
			if w.bosses.phase[b] >= 1 and w.actors.state[i] != BossAi.GATE:
				stood = w.tick
			continue
		var on := _running(w, i)
		if on.has("shock_lanes") and BossAi.attack_of(w, i).id == &"shock_lanes_brace":
			var charging := w.actors.state[i] == S.WINDUP
			if charging and brace_start < 0:
				brace_start = w.tick - w.actors.state_t[i]
			if not charging and release < 0:
				release = w.tick - w.actors.state_t[i]
			if BossDodge.shielded(w, i) != charging:
				wrong_shield += 1
		if on.size() > 1:
			overlaps += 1
		for name in on:
			if not prior.has(name):  # It began on this tick
				if first_begin < 0:
					first_begin = w.tick
					first = name
				elif second_begin < 0 and first_end >= 0:
					second_begin = w.tick
					second = name
				elif second_begin < 0:
					second_begin = -2  # A second began before the first ended
		if first_begin >= 0 and first_end < 0 and not on.has(first):
			first_end = w.tick
		prior = on
		if second_begin != -1 and first_end >= 0:
			break
	assert_gte(stood, 0, "the boss stood in phase 1 after its kneel")
	assert_gte(first_begin, 0, "its first big beat began")
	assert_eq(first, "shock_lanes", "the first beat is the Stone Spikes warning")
	assert_gte(brace_start, 0, "observed the phase-two brace")
	assert_between(brace_start - stood, -1, 1, "the boss braces on standing")
	assert_eq(release - brace_start, BRACE_TICKS, "exactly seven seconds before spikes move")
	assert_eq(wrong_shield, 0, "the boss is protected only during the warning")
	assert_eq(second, "quake", "the quake still follows the Stone Spikes")
	assert_eq(overlaps, 0, "no two big beats at once")
	assert_gt(first_end, first_begin, "the first beat ended")
	assert_ne(second_begin, -2, "no second big beat began before the first one ended")
	assert_gte(second_begin, first_end, "the second beat began after the first ended")
	gut.p(
		(
			"gatekeeper rhythm: stood %d, first %s %d (+%d), ended %d, second %d"
			% [stood, first, first_begin, first_begin - stood, first_end, second_begin]
		)
	)
