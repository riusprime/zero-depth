extends SceneTree
## The Gun's attack forms (and the Blade, for reference) measured side by side: damage a second, time to kill and the
## share of the damage that lands, over the same builds, headless at 60 Hz through the sim only. Prints a summary and
## writes build/attack_forms_dps.txt (the summary) and build/attack_forms_dps_raw.txt (one line a fight); paste into
## evidence by hand; this tool never writes outside build/.
##   godot --headless --path . -s scripts/sims/attack_forms_dps.gd -- seeds=20
## Args: seeds=N (default 20), forms=a,b (FORMS names; default all), powers=0,3,6 (Damage stat cards held, Rare: +15 %
## each, additive), loops=1,2, boss=<boss id> (default gatekeeper), floor=F (the floor within the loop whose enemy and
## boss numbers are used; default 2), level=L (the form card's level; default 1), seconds=S (each fight's cap, default
## 30), tweak=card:field:value[;card:field:value] (a dry run: the compiled card's op on `field` set to `value` in
## memory, data/ untouched; `field` is the compiled op's name and unit, e.g. life_ticks and void_tick_ticks, not the
## .tres life_seconds; a name that matches nothing changes nothing), tag=<suffix> (appended to the output file names).
##
## Each fight is a World built like the Playground's (PlaygroundScenario: one walled room, every wand slot, the heat),
## with the seed varied, the hero unhurtable (PlaygroundApi.god), and the enemy and boss tables scaled for `floor` of
## loop 1 or 2 (RunState.scale_enemies / scale_bosses: the run's per-floor and per-loop factors; the danger tier and
## the hidden catch-up are left out, they scale every form alike). Three fights a case:
## - IDEAL: one standing dummy of huge HP, 3 m out, heat off: the form's paper output on one target (nothing missed,
##   nothing wasted). The reference the other two are read against.
## - BOSS: the real boss (its AI: it moves, attacks, has its phases), heat on; damage to it and to anything it brings.
## - PACK: a real mixed pack (PACK: critters, chasers, a shield, ranged), placed in a seeded scatter 5-9 m out, heat
##   on; the time to clear it and the damage a second until then.
## The hero's input: aim at the nearest live enemy (no lead); keep the form's range (walk in past it, back off when
## much closer); SHOOT held (the Lance: held until the charge is full, then let go one tick; the Blade: Primary every
## tick and walk in). No dash, no vent, no Skill, so only the form differs.
## Landed = DAMAGE events' amount_applied (the HP really taken); raw = their amount (overkill = raw - landed).
## Effective = landed DPS in the fight / IDEAL DPS at the same power: misses, range, heat stalls and overkill together.
## Representation counts (the view's rules: DamageNumbers and HitFeel show a number and a flash for every DAMAGE event
## of the player's with amount > 0 that is not TAG_DOT): hits a second, the share that get no number, the mean number.

## [name, weapon, form card (&"": the weapon's own), range kept (m)].
const FORMS: Array = [
	["orbs", &"gun", &"", 4.5],
	["laser", &"gun", &"gun_laser", 5.0],
	["void", &"gun", &"gun_void", 3.5],
	["lance", &"gun", &"gun_lance", 4.5],
	["rune", &"gun", &"gun_rune_explosion", 2.0],
	["glaive", &"gun", &"gun_glaive", 4.5],
	["seekers", &"gun", &"gun_seekers", 4.5],
	["wave", &"gun", &"gun_wave", 3.5],
	["wisps", &"gun", &"gun_wisps", 4.5],
	["blade", &"blade", &"", 1.0],
]
## The pack: [kind, count]. No Shield Bearer: the hero aims at the nearest enemy and never walks round a shield, so its
## front stalled the frontal forms (a bot artefact, not the form).

const PACK: Array = [
	[ActorStore.Kind.DUST_MITE, 4],
	[ActorStore.Kind.SWARMER, 2],
	[ActorStore.Kind.CHARGER, 2],
	[ActorStore.Kind.NEEDLE, 1],
	[ActorStore.Kind.SNIPER, 1],
	[ActorStore.Kind.ARC_CASTER, 1],
]
const IDEAL_HP := 100000000
const IDEAL_SECONDS := 10.0
const IDEAL_AT_M := 3.0

var _repo: ContentRepository
var _biome: BiomeDefinition
var _tweaks: Array = []
var _raw := PackedStringArray()
var _sum := PackedStringArray()


func _initialize() -> void:
	var args := ScriptArgs.parse()
	_repo = ContentRepository.load_all()
	var run_def: RunDefinition = _repo.get_def(&"run", RunSaver.RUN_ID)
	_biome = _repo.get_def(&"biomes", run_def.biomes[0])
	for t in String(args.get("tweak", "")).split(";", false):
		var p := t.split(":")
		if p.size() == 3:
			_tweaks.append([StringName(p[0]), StringName(p[1]), float(p[2])])
	var seeds := int(args.get("seeds", 20))
	var cap := float(args.get("seconds", 30))
	var floor_f := int(args.get("floor", 2))
	var level := int(args.get("level", 1))
	var boss_id := StringName(args.get("boss", "gatekeeper"))
	var names := PackedStringArray(String(args.get("forms", "")).split(",", false))
	var powers := _ints(String(args.get("powers", "0,3,6")))
	var loops := _ints(String(args.get("loops", "1,2")))
	_line(
		(
			"attack_forms_dps: seeds %d, powers %s, loops %s, floor %d, form level %d, boss %s, cap %.0f s, tweaks %s"
			% [seeds, powers, loops, floor_f, level, boss_id, cap, _tweaks]
		)
	)
	_line(
		(
			"form | power | loop | ideal_dps | boss_dps p10/med/p90 | boss_ttk_s med (killed/n) | boss_eff | "
			+ "pack_dps p10/med/p90 | pack_clear_s med (cleared/n) | pack_eff | overkill% | stall% | "
			+ "hits/s | no_number% | mean_number"
		)
	)
	var t0 := Time.get_ticks_msec()
	var check := ""
	for f: Array in FORMS:
		if not names.is_empty() and not names.has(f[0]):
			continue
		for pw in powers:
			var ideal := _fight(f, pw, 1, floor_f, level, 1, &"", cap, 0)
			for lp in loops:
				var boss := []
				var pack := []
				for s in seeds:
					var seed_value := 1000 + 7919 * s
					boss.append(_fight(f, pw, lp, floor_f, level, seed_value, boss_id, cap, 1))
					pack.append(_fight(f, pw, lp, floor_f, level, seed_value, &"", cap, 2))
				if check == "":
					var again := _fight(f, pw, lp, floor_f, level, 1000, &"", cap, 2)
					check = "MATCH" if again["hash"] == pack[0]["hash"] else "MISMATCH"
				_summary(f[0], pw, lp, ideal, boss, pack)
	_line("determinism (first pack fight run twice, world hash): %s" % check)
	_line("wall time %.1f s" % ((Time.get_ticks_msec() - t0) / 1000.0))
	var tag := String(args.get("tag", ""))
	_write("res://build/attack_forms_dps%s.txt" % tag, _sum)
	_write("res://build/attack_forms_dps%s_raw.txt" % tag, _raw)
	quit(0)


## One fight. mode 0 IDEAL, 1 BOSS, 2 PACK (class doc). Returns its counts.
func _fight(
	f: Array,
	power: int,
	loop: int,
	floor_f: int,
	level: int,
	seed_value: int,
	boss_id: StringName,
	cap: float,
	mode: int
) -> Dictionary:
	var w := _world(f[1], seed_value, loop, floor_f, mode != 0)
	var api := PlaygroundApi.new(w)
	api.god = true
	var reader := WorldReader.new(w)
	if f[2] != &"":
		api.grant_now(_item(w, f[2]), level)
	for k in power:
		api.grant_now(Offers.stat_code(Stats.Stat.DAMAGE, 1))
	var hero := w.player_pos()
	var targets := {}
	var boss_actor := -1
	match mode:
		0:
			api.place_dummy_now(hero + Vector2(IDEAL_AT_M, 0.0), IDEAL_HP)
			targets[w.actors.ids[w.actors.size() - 1]] = true
		1:
			var bi := -1
			for k in w.boss_tables.size():
				if w.boss_tables[k].id == boss_id:
					bi = k
			if bi >= 0 and api.place_boss_now(bi, hero + Vector2(6.0, 0.0)):
				boss_actor = w.actors.ids[w.actors.size() - 1]
				targets[boss_actor] = true
		2:
			var rng := RngStream.derive(seed_value, "attack_forms_pack")
			for e: Array in PACK:
				for n in int(e[1]):
					for tries in 8:
						var ang := rng.range_int(-900, 900)
						var dist := 5.0 + rng.range_int(0, 400) / 100.0
						if api.place_enemy_now(e[0], hero + Kin.dir(ang) * dist):
							targets[w.actors.ids[w.actors.size() - 1]] = true
							break
	var pack_hp := 0
	for id: int in targets:
		pack_hp += w.actors.hp[reader.actor_index(id)]
	var c := {"landed": 0, "raw": 0, "hits": 0, "no_num": 0, "num_sum": 0, "stall": 0, "kills": 0}
	var total := int(round((IDEAL_SECONDS if mode == 0 else cap) * SimTick.TICKS_PER_SECOND))
	var pid := w.actors.ids[0]
	var last_seq := w.last_event_seq()
	var done := -1
	var range_m: float = f[3]
	for t in total:
		api.apply_pending()
		w.step(_input(w, reader, f, range_m))
		if Heat.stalled(w):
			c["stall"] += 1
		for e in w.events_since(last_seq):
			last_seq = e.seq
			if e.kind == SimEvent.Kind.KILL and targets.has(e.target_id):
				c["kills"] += 1
			if e.kind != SimEvent.Kind.DAMAGE or e.owner_id != pid or e.target_id == pid:
				continue
			c["landed"] += e.amount_applied
			c["raw"] += e.amount
			c["hits"] += 1
			if e.tags & SimEvent.TAG_DOT or e.amount <= 0:
				c["no_num"] += 1
			else:
				c["num_sum"] += e.amount
		if mode != 0 and _all_dead(reader, targets):
			done = t + 1
			break
	var ticks := maxi(1, done if done > 0 else total)
	c["ticks"] = ticks
	c["done"] = done
	c["hp"] = pack_hp
	c["dps"] = float(c["landed"]) * SimTick.TICKS_PER_SECOND / ticks
	c["hash"] = w.state_hash()
	var alive := PackedStringArray()
	for id: int in targets:
		var i := reader.actor_index(id)
		if i >= 0 and not reader.actor_dead(i):
			alive.append(
				"%d@%.1fm" % [w.actors.kinds[i], (reader.actor_pos(i) - w.player_pos()).length()]
			)
	(
		_raw
		. append(
			(
				"%s p%d L%d seed %d mode %d: landed %d raw %d hp %d ticks %d done %d hits %d no_num %d stall %d kills %d alive %s"
				% [
					f[0],
					power,
					loop,
					seed_value,
					mode,
					c["landed"],
					c["raw"],
					pack_hp,
					ticks,
					done,
					c["hits"],
					c["no_num"],
					c["stall"],
					c["kills"],
					",".join(alive)
				]
			)
		)
	)
	return c


## A Playground-like World (class doc) with this seed and loop's numbers.
func _world(weapon: StringName, seed_value: int, loop: int, floor_f: int, heat: bool) -> World:
	var table := ContentCompiler.compile_player(_repo.get_def(&"player", &"runner"))
	ContentCompiler.apply_build(table, _repo.get_def(&"build", weapon))
	var map := RunContentCompiler.compile_map(_repo.get_def(&"map", &"floor"))
	var layout := FloorGenerator.one_room(PlaygroundScenario.SEED, PlaygroundScenario.CELLS, map)
	var w := World.new(seed_value, table, layout.start_pos)
	w.set_walls(layout.walls)
	w.floor_layout = layout
	var run := RunState.start(
		seed_value, ContentCompiler.compile_run(_repo.get_def(&"run", RunSaver.RUN_ID))
	)
	if loop > 1:
		run.loop = loop
		run.loop_floors = run.table.floors * (loop - 1)
	run.floor_index = floor_f
	var enemies := ContentCompiler.compile_enemies(_repo)
	run.scale_enemies(enemies)
	w.set_enemy_tables(enemies)
	var items := ContentCompiler.compile_items(_repo)
	_apply_tweaks(items)
	w.set_item_tables(items)
	w.set_combo_tables(ContentCompiler.compile_combos(_repo))
	var bosses := ContentCompiler.compile_bosses(_repo)
	run.scale_bosses(bosses)
	w.set_boss_tables(bosses)
	w.floor_index = floor_f
	w.loop = loop
	w.run_floor = PlaygroundScenario.WAND_FLOOR
	w.wand_table = WandCompiler.from_repo(_repo)
	w.blade_table = BladeCompiler.from_repo(_repo)
	w.slot_table = WandCompiler.slots(_repo, w.item_tables)
	w.pair_table = WandCompiler.pairs(_repo)
	w.ability_tables = ContentCompiler.compile_abilities(_repo)
	w.stat_tables = ContentCompiler.compile_stat_cards(_repo)
	w.dummy_speed = 0.0
	Abilities.grant_start(w)
	Abilities.start_floor(w)
	if heat:
		Heat.enable(w, ContentCompiler.compile_heat(_repo.get_def(&"heat", &"overclock")))
	w.tuning = RunContentCompiler.compile_sim_tuning(_repo.get_def(&"tuning", &"sim"))
	w.ice = null
	return w


## The dry run's in-memory edits (tweak=): the card's op on `field` takes `value`.
func _apply_tweaks(items: Array[ItemTable]) -> void:
	for tw: Array in _tweaks:
		for it in items:
			if it.id != tw[0]:
				continue
			for m in it.modifiers:
				for o in m.ops:
					if o.field == tw[1]:
						o.value = tw[2]


## The next tick's input (class doc).
static func _input(w: World, reader: WorldReader, f: Array, range_m: float) -> InputFrame:
	var hero := w.player_pos()
	var target := _nearest(reader, hero)
	var to := (target - hero) if target != Vector2.INF else Vector2.RIGHT
	var d := to.length()
	var dir := to / d if d > 0.0 else Vector2.RIGHT
	var aim := Kin.angle_of(to)
	var dist := int(clampf(d * 100.0, 0.0, SimTick.AIM_DIST_MAX_CM))
	var move := Vector2.ZERO
	if target != Vector2.INF:
		if d > range_m + 0.5:
			move = dir
		elif d < range_m - 1.5:
			move = -dir
	var mv := Vector2i(roundi(move.x * 127.0), roundi(move.y * 127.0))
	if f[1] == &"blade":
		return InputFrame.make(mv, aim, dist, 0, InputFrame.PRIMARY)
	var held := InputFrame.SHOOT
	if f[2] == &"gun_lance":
		var spec := Modifiers.bolt(w)
		if spec != null and w.mx.hold_t >= LanceMods.hold_ticks(w, spec):
			held = 0
	return InputFrame.make(mv, aim, dist, held, 0)


static func _nearest(reader: WorldReader, hero: Vector2) -> Vector2:
	var best := Vector2.INF
	var best_d := INF
	for i in range(1, reader.actor_count()):
		if reader.actor_dead(i) or reader.actor_team(i) == reader.actor_team(0):
			continue
		var d := (reader.actor_pos(i) - hero).length_squared()
		if d < best_d:
			best_d = d
			best = reader.actor_pos(i)
	return best


static func _all_dead(reader: WorldReader, targets: Dictionary) -> bool:
	if targets.is_empty():
		return false
	for id: int in targets:
		var i := reader.actor_index(id)
		if i >= 0 and not reader.actor_dead(i):
			return false
	return true


func _summary(
	name: String, power: int, loop: int, ideal: Dictionary, boss: Array, pack: Array
) -> void:
	var ib: float = ideal["dps"]
	var bd := _vals(boss, "dps")
	var pd := _vals(pack, "dps")
	var bk := _done(boss)
	var pk := _done(pack)
	var landed := 0
	var raw := 0
	var stall := 0
	var ticks := 0
	var hits := 0
	var no_num := 0
	var num_sum := 0
	for r: Dictionary in boss + pack:
		landed += r["landed"]
		raw += r["raw"]
		stall += r["stall"]
		ticks += r["ticks"]
	for r: Dictionary in pack:
		hits += r["hits"]
		no_num += r["no_num"]
		num_sum += r["num_sum"]
	var pack_ticks := 0
	for r: Dictionary in pack:
		pack_ticks += r["ticks"]
	_line(
		(
			(
				"%s | %d | %d | %.0f | %.0f/%.0f/%.0f | %s (%d/%d) | %.2f | %.0f/%.0f/%.0f | %s (%d/%d) | %.2f | "
				+ "%.1f | %.1f | %.1f | %.1f | %.1f"
			)
			% [
				name,
				power,
				loop,
				ib,
				_pct(bd, 10),
				_pct(bd, 50),
				_pct(bd, 90),
				_med_s(bk),
				bk.size(),
				boss.size(),
				_pct(bd, 50) / maxf(1.0, ib),
				_pct(pd, 10),
				_pct(pd, 50),
				_pct(pd, 90),
				_med_s(pk),
				pk.size(),
				pack.size(),
				_pct(pd, 50) / maxf(1.0, ib),
				100.0 * (raw - landed) / maxf(1.0, raw),
				100.0 * stall / maxf(1.0, ticks),
				hits * SimTick.TICKS_PER_SECOND / maxf(1.0, pack_ticks),
				100.0 * no_num / maxf(1.0, hits),
				float(num_sum) / maxf(1.0, hits - no_num),
			]
		)
	)


static func _vals(rows: Array, key: String) -> Array:
	var out := []
	for r: Dictionary in rows:
		out.append(float(r[key]))
	out.sort()
	return out


## The clear (or kill) times in ticks of the fights that finished, sorted.
static func _done(rows: Array) -> Array:
	var out := []
	for r: Dictionary in rows:
		if int(r["done"]) > 0:
			out.append(int(r["done"]))
	out.sort()
	return out


static func _pct(sorted: Array, p: int) -> float:
	if sorted.is_empty():
		return 0.0
	return float(sorted[clampi(int(round((sorted.size() - 1) * p / 100.0)), 0, sorted.size() - 1)])


static func _med_s(sorted: Array) -> String:
	return "—" if sorted.is_empty() else "%.1f" % (_pct(sorted, 50) / SimTick.TICKS_PER_SECOND)


static func _ints(s: String) -> PackedInt32Array:
	var out := PackedInt32Array()
	for v in s.split(",", false):
		out.append(int(v))
	return out


static func _item(w: World, id: StringName) -> int:
	for k in w.item_tables.size():
		if w.item_tables[k].id == id:
			return k
	return -1


func _line(s: String) -> void:
	print(s)
	_sum.append(s)


func _write(path: String, lines: PackedStringArray) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build"))
	var fa := FileAccess.open(path, FileAccess.WRITE)
	if fa != null:
		fa.store_string("\n".join(lines) + "\n")
