extends "fusion_review.gd"
## Play all forged attacks at one simulation tick per frame. Use -- out=FOLDER
## only=normal|ice|low|night --film. Omit --film for a headless check of the same inputs.
## Actors, projectiles and the character are staged before play. The crossing
## beam, steering, release timing and Blade strikes use normal player controls.

const Reel := preload("review_sequence.gd")
const REQUIRED := {
	R.LIVE_RAIL: [&"rail", &"rail_arc"],
	R.HARVEST_MOON: [&"moon", &"moon_burst"],
	R.EVENT_HORIZON: [&"swallow", &"shard"],
	R.RETURN_STROKE: [&"spike", &"crest"],
	R.CALVING_TIDE: [&"fin", &"surge"],
	R.SEAL_OF_RUIN: [&"seal", &"rune_gather"],
	R.STORM_ROOST: [&"feather", &"fork"],
	R.FURNACE_CHOIR: [&"choir", &"ember_ball", &"choir_burst"],
	R.EARTHBREAKER: [&"crack", &"eruption"],
	R.ICE_MILL: [&"mill", &"ice_sparks", &"mill_return"],
	R.SUNWHEEL: [&"sunwheel"],
	R.BRIAR_TIDE: [&"briar_bud", &"briar_bloom"],
	R.THUNDERHEAD: [&"thunderhead", &"thunderbolt"],
	R.GLASS_LANCE: [&"glass_lance", &"splinter"],
}

var _film := Reel.new()
var _takes := 0
var _failed := false
var _seen := {}
var _w: World
var _angle := 0


func _render() -> void:
	TranslationServer.set_locale("en")
	InputDefaults.apply()
	ViewPrefs.reduced_motion = _only == "low"
	ViewPrefs.effects_density = "low" if _only == "low" else "high"
	_viewport.size = Vector2i(1600, 900)
	var biome := _film_biome()
	for weapon: StringName in [&"gun", &"blade"]:
		await _terrain(weapon, biome)
	_viewport.free()
	print("FUSION FILM ", _takes, " recipes")
	quit(1 if _failed or _takes != REQUIRED.size() else 0)


func _run(n: int, held := 0, move := Vector2i.ZERO, pressed := 0) -> void:
	for i in n:
		_w.step(W.frame(pressed if i == 0 else 0, held, _angle, move))
		for m in _w.forge.marks:
			if not _seen.has(m.kind):
				_seen[m.kind] = _w.tick
		if _film.recording:
			_view.sync()
			await RenderingServer.frame_post_draw
			_film.write(_viewport)


func _play(w: World, c: Vector2, recipe: int) -> void:
	_w = w
	_seen = {}
	_angle = 0
	var title := String(FusionRecipes.id(recipe))
	# A snapshot reuses actor IDs. Remount between takes so the previous
	# cast's frozen silhouettes and retiring projectiles cannot enter this one.
	if _film.recording and recipe not in [R.LIVE_RAIL, R.EARTHBREAKER]:
		_mount(w, _film_biome())
	_view.rig.view_size = 16.8
	_view.rig.camera.size = 16.8
	_view.rig.snap_to(SimPlane.to_3d(c, 0.41))
	var start := c - Vector2(3.88, 0)
	match recipe:
		R.SUNWHEEL, R.BRIAR_TIDE:
			start = c - Vector2(2.1, 0)
		R.GLASS_LANCE:
			_foe(w, c - Vector2(0.8, 0))
			for side: int in [-1, 1]:
				_foe(w, c + Vector2(2.0, 1.14 * side), ActorStore.Kind.NEEDLE)
		R.ICE_MILL, R.EARTHBREAKER, R.THUNDERHEAD:
			start = c - Vector2(1.7, 0)
			for side: int in [-1, 1]:
				var id := _foe(w, start + Vector2(2.0, 1.4 * side))
				if recipe == R.ICE_MILL:
					w.actors.frozen_t[w.actors.index_of(id)] = 185
		R.STORM_ROOST:
			start = c - Vector2(2.1, 0)
			for side: int in [-1, 0, 1]:
				var id := _foe(w, start + Vector2(3.15, 1.72 * side), ActorStore.Kind.NEEDLE)
				w.actors.frozen_t[w.actors.index_of(id)] = 150
		R.RETURN_STROKE:
			# Send the spear across the view. A foreground arch obscures the old
			# landing point on the south-east side of the practice room.
			start = c - Vector2(3.84, 3.84)
			var victim := _foe(w, c + Vector2(1.57, 1.57), ActorStore.Kind.BREAKER)
			w.actors.frozen_t[w.actors.index_of(victim)] = 148
		R.FURNACE_CHOIR:
			start = c - Vector2(1.93, 0)
			var victim := _foe(w, c + Vector2(2.4, 0), ActorStore.Kind.CHARGER)
			w.actors.frozen_t[w.actors.index_of(victim)] = 86
		R.SEAL_OF_RUIN:
			start = c
		R.LIVE_RAIL:
			_foe(w, c + Vector2(1.7, 0.84))
			_foe(w, c + Vector2(-1.3, -1.32), ActorStore.Kind.NEEDLE)
	w.actors.set_pos(0, start)
	_film.begin(_out, title)
	if _film.recording:
		_view.sync()
		for i in 12:
			await RenderingServer.frame_post_draw
	await _run(9)
	await _fire(recipe, c)
	await _run(67)
	_film.finish()
	print("CAST ", title, " ", _w.tick, " ", _seen, " ", _w.state_hash())
	for kind: StringName in REQUIRED[recipe]:
		if not _seen.has(kind):
			push_error("Missing %s in %s" % [kind, title])
			_failed = true
	_takes += 1


func _fire(recipe: int, c: Vector2) -> void:
	match recipe:
		R.LIVE_RAIL:
			await _run(1, W.S)
			await _run(41, 0, Vector2i(106, -69))
			_angle = 1024
			await _run(66)
			await _run(1, W.S)
		R.SUNWHEEL:
			await _run(1, W.S)
			await _run(49)
			await _run(33, 0, Vector2i(105, 50))
		R.BRIAR_TIDE:
			await _run(1, W.S)
			await _run(62)
		R.THUNDERHEAD:
			await _run(39, W.P, Vector2i.ZERO, W.P)
			await _run(44, 0, Vector2i(-127, 0))
		R.GLASS_LANCE:
			await _run(38, W.P, Vector2i.ZERO, W.P)
		R.HARVEST_MOON:
			await _run(1, W.S)
			await _run(56)
		R.EVENT_HORIZON:
			await _run(1, W.S)
			await _run(13)
			var owner := _foe(_w, c + Vector2(3.6, 2.7), ActorStore.Kind.NEEDLE)
			for k in 5:
				var p := c + Vector2(-0.88, (k - 2) * 0.29)
				_w.queue_projectile(owner, ActorStore.TEAM_ENEMY, p, (c - p) * 0.12, 4, 0.13, 70, 2)
			await _run(67)
		R.RETURN_STROKE:
			_angle = 512
			await _run(76, W.S)
			await _run(26, 0, Vector2i(36, 119))
			await _run(55)
		R.CALVING_TIDE:
			await _run(1, W.S)
			await _run(89)
			await _run(1, W.S)
		R.SEAL_OF_RUIN:
			await _run(1, W.S)
			await _run(76)
			await _run(1, W.S)
		R.STORM_ROOST:
			await _run(1, W.S)
			await _run(33)
			await _run(1, W.S)
		R.FURNACE_CHOIR:
			await _run(FurnaceChoir.gap(_w, Modifiers.bolt(_w)) * 3, W.S)
			await _run(47)
		R.ICE_MILL:
			await _run(35, W.P, Vector2i.ZERO, W.P)
			_angle = 2048
			await _run(1, W.P, Vector2i.ZERO, W.P)
		R.EARTHBREAKER:
			for i in 22:
				_angle = 384 if i < 4 else 3712 if i < 9 else 0
				await _run(5, W.P, Vector2i.ZERO, W.P)
