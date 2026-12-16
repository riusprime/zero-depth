extends SceneTree
## Headless comparison of dart lifetimes and caps. Use --headless --fixed-fps 60
## -s scripts/checks/seeker_probe.gd. Matches frame_probe's 3 + 10 second fixed run.
const Build := preload("res://scripts/checks/probe_build.gd")
const Spans := preload("res://scripts/checks/frame_spans.gd")


class FlightLog:
	var world: World
	var after_sweep := PackedInt32Array()
	var born := {}
	var ages := PackedInt32Array()
	var direct := 0
	var cursor := -1
	var total := 0
	var peak := 0
	var steering_us := 0
	var started := 0

	func begin(key: StringName) -> void:
		if key == &"proj.steer":
			started = Time.get_ticks_usec()

	func end(key: StringName) -> void:
		if key == &"proj.steer":
			steering_us += Time.get_ticks_usec() - started
		elif key == &"proj":
			after_sweep.clear()
			for i in SeekerMods._live(world):
				after_sweep.append(world.projectiles.ids[i])

	## These builds have no room-edge or post-sweep removals except the dart cap.
	## Ignore rejected spawns that never appeared in a rendered frame.
	func sample(measured: bool) -> void:
		var p := world.projectiles
		var live := SeekerMods._live(world)
		for i in live:
			if not born.has(p.ids[i]):
				born[p.ids[i]] = world.tick
		for id in after_sweep:
			if born.has(id) and not p.ids.has(id):
				ages.append(world.tick - int(born[id]))
		for e in world.events_since(cursor):
			cursor = e.seq
			if (
				e.kind == SimEvent.Kind.DAMAGE
				and born.has(e.source_id)
				and not (e.tags & SimEvent.TAG_DOT)
			):
				direct += 1
		if measured:
			total += live.size()
			peak = maxi(peak, live.size())

	func report() -> void:
		ages.sort()
		var median := ages[ages.size() / 2] if not ages.is_empty() else 0
		print(
			(
				"hits=%d midair_removed=%d median_age_ticks=%d mean_live=%.2f peak=%d steer_us=%.1f hash=%s"
				% [
					direct,
					ages.size(),
					median,
					total / 600.0,
					peak,
					steering_us / 780.0,
					world.state_hash()
				]
			)
		)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var repo := ContentRepository.load_all()
	for cards in ["gun_seekers:1", Build.LOADOUTS[2]]:
		for cap in [24, 32, 40, 48]:
			if cards == "gun_seekers:1" and cap != 48:
				continue
			var w := PlaygroundScenario.build(repo, &"gun", repo.get_def(&"biomes", &"starfall"))
			var api := PlaygroundApi.new(w)
			var driver := SimDriver.new()
			driver.setup(w)
			driver.playground = api
			var clock := Spans.new()
			clock.fixed_run = true
			clock.bind_input(driver)
			for i in 10:
				driver.step_once()
			api.god = true
			var build := Build.new()
			build.parse("cards=" + cards)
			var errors := build.grant(api)
			if not errors.is_empty():
				push_error(", ".join(errors))
				driver.free()
				quit(2)
				return
			w.slot_table.params[&"seekers"]["live_max"] = cap
			if cap < 48:
				w.slot_table.params[&"seekers"]["split_live_max"] = cap
			Build.top_up(api, 60)
			clock.fire(driver, true)
			var logbook := FlightLog.new()
			logbook.world = w
			w.phase_probe = logbook
			for i in 780:
				driver.step_once()
				logbook.sample(i >= 180)
				var t := i / 60.0
				clock.drive_fixed(t, int(t / 2) % 4, false)
				if clock.refill_due(t):
					Build.top_up(api, 60)
			print(cards, " cap=", cap, " flight_ticks=", Modifiers.bolt(w).life_ticks)
			logbook.report()
			w.phase_probe = null
			driver.free()
	quit()
