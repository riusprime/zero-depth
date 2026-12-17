extends SceneTree
## G2 mockups for the corner minimap (owner F24 "make the minimap icons more understandable", F25 "overlay it directly
## over the gameplay … explore making the minimap larger while keeping it unobtrusive"): a real run on floor 1 with the
## game's HUD, the corner map swapped for MockMapView below. One icon set in every variant (silhouettes: a chest with
## its lid, a shop's striped awning, a boss skull, a portal ring, an altar's crystal on its plinth, a die for the
## gamble shrine, a lantern for an event, an eye for the curse room, crossed blades for an arena), the same shapes and
## colours the door runes will wear. Three looks:
## - A: 380 x 380 px at 4.5 px/m, 10 px icons, room lines at 0.45 alpha, the room you're in brighter;
## - B: the same lines, 440 x 440 px, 12 px icons, the whole map at 60 % over the floor;
## - C: as A, and the map fades to 40 % while a fight is on (shot calm and in a fight).
## A tool, not a test, and mockup only: nothing here is in a game code path until the owner picks.
## Needs a renderer (off screen):
##   godot --path . --position -10000,-10000 --resolution 1920x1080 -s scripts/shots/mock_minimap.gd -- variant=A
## Writes build/shots/v0125_g2/minimap_<variant>[_fight].png (C writes both its calm and its fight frame).

const OUT := "res://build/shots/v0125_g2/"
const LAND_MAX := 1200
## Rooms within this distance of the hero (m) are posed as found, so the map shows a lived-in floor with stubs left.
const KNOWN_M := 75.0
## The variants: corner size (px), px per metre, icon half-size (px), map alpha calm, map alpha in a fight.
const VARIANTS := {
	"A": [380.0, 4.5, 10.0, 1.0, 1.0],
	"B": [440.0, 4.5, 12.0, 0.6, 0.6],
	"C": [380.0, 4.5, 10.0, 1.0, 0.4],
}
## The room lines: other rooms, the room you're in.
const ROOM_EDGE := Color("#C9CCE6", 0.45)
const ROOM_FILL := Color("#C9CCE6", 0.05)
const CURRENT_EDGE := Color("#EEF0FF", 1.0)
const CURRENT_FILL := Color("#B5BDF0", 0.12)
const CURSE := Color("#C44DFF")
const SKULL_EYES := Color("#120A0C")
## Frames the hero stands before the calm shot.
const CALM_AT := 360
const FIGHT_ENEMIES := 6


## The corner map with the mockup's size, scale, lines and icons (a MinimapView drawn directly, every frame).
class MockMapView:
	extends MinimapView
	var px_per_m := 4.5
	var icon := 10.0

	func _init() -> void:
		super(false)

	func setup(side: float, p_px: float, p_icon: float) -> void:
		px_per_m = p_px
		icon = p_icon
		custom_minimum_size = Vector2(side, side)
		size = Vector2(side, side)
		offset_left = -MinimapStyle.CORNER_RIGHT - side
		offset_right = -MinimapStyle.CORNER_RIGHT
		offset_top = MinimapStyle.CORNER_TOP
		offset_bottom = MinimapStyle.CORNER_TOP + side

	func refresh() -> void:
		if reader != null and state != null and is_visible_in_tree():
			queue_redraw()

	func _sync_layer() -> bool:
		_cached = false
		return false

	func _place() -> Rect2:
		_scale = px_per_m
		_centre = reader.player_pos()
		_origin = size * 0.5
		return Rect2(Vector2.ZERO, size)

	func _draw_rooms() -> void:
		for r in reader.floor_room_count():
			if not state.is_discovered(r) or r == state.current:
				continue
			_ci.draw_colored_polygon(_poly(reader.floor_room(r)), ROOM_FILL)
			_outline(r, ROOM_EDGE, MinimapStyle.LINE)
		if state.is_discovered(state.current):
			_ci.draw_colored_polygon(_poly(reader.floor_room(state.current)), CURRENT_FILL)
			_outline(state.current, CURRENT_EDGE, 2.2)

	func _draw_icons() -> void:
		super._draw_icons()
		var bd := reader.floor_boss_door()  # The boss skull just past the boss door, once the door is known
		if bd >= 0 and state.door_known(reader, bd):
			var d := reader.floor_door_rooms(bd)
			var far := d.y if state.is_discovered(d.x) else d.x
			var c := reader.floor_door_rect(bd).get_center()
			var into := (reader.floor_room(far).get_center() - c).normalized()
			draw_icon(&"boss", to_map(c + into * 6.0), 1.0)

	func _icon_scale() -> float:
		return 1.0

	func draw_icon(kind: StringName, p: Vector2, k: float = 1.0) -> void:
		if kind == &"event" and _is_curse(p):
			kind = &"curse"
		MockIcons.draw(_ci, kind, p, icon * k)

	## The curse altar is an event pedestal: it draws as the curse's eye.
	func _is_curse(p: Vector2) -> bool:
		var k := reader.event_curse_altar()
		return k >= 0 and to_map(reader.event_pos(k)).distance_to(p) < 0.5


## The icon set, every icon a silhouette `s` px from its centre to its edge, over the map's dark halo.
class MockIcons:
	static func _halo(ci: CanvasItem, poly: PackedVector2Array) -> void:
		var ring := poly.duplicate()
		ring.append(poly[0])
		ci.draw_polyline(ring, MinimapStyle.SHADOW, 4.0, true)

	static func _shape(ci: CanvasItem, poly: PackedVector2Array, c: Color) -> void:
		_halo(ci, poly)
		ci.draw_colored_polygon(poly, c)

	static func _rect(p: Vector2, a: Vector2, b: Vector2) -> PackedVector2Array:
		return PackedVector2Array([p + a, p + Vector2(b.x, a.y), p + b, p + Vector2(a.x, b.y)])

	static func _circle(p: Vector2, r: float, n: int = 16) -> PackedVector2Array:
		var out := PackedVector2Array()
		for j in n:
			out.append(p + Vector2(cos(TAU * j / n), sin(TAU * j / n)) * r)
		return out

	static func _glow(ci: CanvasItem, p: Vector2, s: float, c: Color) -> void:
		ci.draw_circle(p, s * 1.45, Color(c, 0.13))

	static func draw(ci: CanvasItem, kind: StringName, p: Vector2, s: float) -> void:
		match kind:
			&"chest", &"chest_poor":  # A chest: a domed lid over the box, a lock between
				var c := MinimapStyle.CHEST if kind == &"chest" else MinimapStyle.CHEST_POOR
				if kind == &"chest":
					_glow(ci, p, s, c)
				var lid := PackedVector2Array()
				for j in 9:
					var a := PI + PI * j / 8.0
					lid.append(p + Vector2(cos(a) * s * 0.95, -s * 0.15 + sin(a) * s * 0.55))
				_shape(ci, lid, c)
				_shape(ci, _rect(p, Vector2(-s * 0.95, -s * 0.05), Vector2(s * 0.95, s * 0.75)), c)
				ci.draw_line(
					p + Vector2(-s * 0.95, -s * 0.1),
					p + Vector2(s * 0.95, -s * 0.1),
					Color(0, 0, 0, 0.75),
					maxf(1.5, s * 0.14)
				)
				ci.draw_rect(
					Rect2(p + Vector2(-s * 0.16, -s * 0.28), Vector2(s * 0.32, s * 0.4)),
					Color(0.1, 0.08, 0.05)
				)
			&"shop":  # A stall: a striped scalloped awning over a counter
				var c := MinimapStyle.SHOP
				_glow(ci, p, s, c)
				_shape(
					ci,
					_rect(p, Vector2(-s * 0.75, -s * 0.1), Vector2(s * 0.75, s * 0.85)),
					c.darkened(0.2)
				)
				var awn := PackedVector2Array(
					[
						p + Vector2(-s * 0.7, -s * 0.95),
						p + Vector2(s * 0.7, -s * 0.95),
						p + Vector2(s, -s * 0.2)
					]
				)
				for j in 5:  # the scallops, right to left
					var x := s - (j + 0.5) * s * 0.4
					awn.append(p + Vector2(x, -s * 0.02))
					awn.append(p + Vector2(x - s * 0.2, -s * 0.2))
				awn.append(p + Vector2(-s, -s * 0.2))
				_shape(ci, awn, c)
				for j in 2:  # its stripes
					var x := -s * 0.25 + j * s * 0.5
					ci.draw_line(
						p + Vector2(x * 0.75, -s * 0.9),
						p + Vector2(x, -s * 0.25),
						Color(1, 1, 1, 0.55),
						maxf(1.5, s * 0.16)
					)
				ci.draw_rect(
					Rect2(p + Vector2(-s * 0.22, s * 0.2), Vector2(s * 0.44, s * 0.65)),
					Color(0.08, 0.05, 0.14)
				)
			&"boss":  # A skull: the cranium, the jaw, two dark eyes
				var c := MinimapStyle.BOSS
				_glow(ci, p, s * 1.1, c)
				var head := _circle(p + Vector2(0, -s * 0.2), s * 0.85, 18)
				_shape(ci, head, c)
				_shape(ci, _rect(p, Vector2(-s * 0.48, s * 0.35), Vector2(s * 0.48, s * 0.95)), c)
				ci.draw_circle(p + Vector2(-s * 0.33, -s * 0.15), s * 0.24, SKULL_EYES)
				ci.draw_circle(p + Vector2(s * 0.33, -s * 0.15), s * 0.24, SKULL_EYES)
				for j in 2:
					var x := -s * 0.16 + j * s * 0.32
					ci.draw_line(
						p + Vector2(x, s * 0.5),
						p + Vector2(x, s * 0.95),
						SKULL_EYES,
						maxf(1.2, s * 0.1)
					)
			&"portal", &"portal_deep", &"portal_sealed":  # A standing ring, its core lit while open
				var c := MinimapStyle.PORTAL_OPEN
				var rim := MinimapStyle.PORTAL_OPEN
				if kind == &"portal_deep":
					c = MinimapStyle.PORTAL_DEEP
					rim = MinimapStyle.PORTAL_DEEP_RIM
				elif kind == &"portal_sealed":
					c = MinimapStyle.PORTAL_SEALED
					rim = MinimapStyle.PORTAL_SEALED
				if kind != &"portal_sealed":
					ci.draw_circle(p, s * 1.5, Color(c, 0.22))
					ci.draw_circle(p, s * 0.5, c)
				ci.draw_arc(p, s * 0.92, 0.0, TAU, 24, MinimapStyle.SHADOW, s * 0.32 + 3.0, true)
				ci.draw_arc(p, s * 0.92, 0.0, TAU, 24, rim, s * 0.32, true)
			&"altar":  # A crystal floating over its plinth
				var c := MinimapStyle.ALTAR
				_glow(ci, p, s, c)
				_shape(
					ci,
					PackedVector2Array(
						[
							p + Vector2(-s * 0.8, s * 0.95),
							p + Vector2(s * 0.8, s * 0.95),
							p + Vector2(s * 0.5, s * 0.5),
							p + Vector2(-s * 0.5, s * 0.5)
						]
					),
					c.darkened(0.15)
				)
				_shape(
					ci,
					PackedVector2Array(
						[
							p + Vector2(0, -s),
							p + Vector2(s * 0.5, -s * 0.25),
							p + Vector2(0, s * 0.3),
							p + Vector2(-s * 0.5, -s * 0.25)
						]
					),
					c
				)
				ci.draw_colored_polygon(
					PackedVector2Array(
						[
							p + Vector2(0, -s),
							p + Vector2(s * 0.5, -s * 0.25),
							p + Vector2(0, -s * 0.1)
						]
					),
					c.lightened(0.5)
				)
			&"shrine":  # The gamble shrine: a die showing three
				var c := MinimapStyle.SHRINE
				_glow(ci, p, s, c)
				var d := PackedVector2Array(
					[p + Vector2(0, -s), p + Vector2(s, 0), p + Vector2(0, s), p + Vector2(-s, 0)]
				)
				_shape(ci, d, c)
				for j in 3:
					ci.draw_circle(
						p + Vector2(-s * 0.36 + j * s * 0.36, 0), s * 0.15, Color(0.12, 0.03, 0.16)
					)
			&"event", &"event_spent":  # A lantern: its handle, its lit body, its foot
				var c := MinimapStyle.EVENT if kind == &"event" else Color(MinimapStyle.EVENT, 0.35)
				if kind == &"event":
					_glow(ci, p, s, c)
				ci.draw_arc(
					p + Vector2(0, -s * 0.7), s * 0.3, PI, TAU, 8, c, maxf(1.5, s * 0.14), true
				)
				_shape(
					ci,
					PackedVector2Array(
						[
							p + Vector2(-s * 0.35, -s * 0.65),
							p + Vector2(s * 0.35, -s * 0.65),
							p + Vector2(s * 0.65, -s * 0.1),
							p + Vector2(s * 0.5, s * 0.65),
							p + Vector2(-s * 0.5, s * 0.65),
							p + Vector2(-s * 0.65, -s * 0.1)
						]
					),
					c
				)
				ci.draw_rect(Rect2(p + Vector2(-s * 0.6, s * 0.7), Vector2(s * 1.2, s * 0.25)), c)
				ci.draw_circle(
					p + Vector2(0, 0),
					s * 0.22,
					Color(1, 1, 0.9, 0.9) if kind == &"event" else Color(0, 0, 0, 0.6)
				)
			&"curse":  # An eye: the almond, the slit pupil
				var c := CURSE
				_glow(ci, p, s, c)
				var eye := PackedVector2Array()
				for j in 10:
					var t := float(j) / 9.0
					eye.append(p + Vector2(lerpf(-s, s, t), -sin(t * PI) * s * 0.6))
				for j in range(1, 9):
					var t := 1.0 - float(j) / 9.0
					eye.append(p + Vector2(lerpf(-s, s, t), sin(t * PI) * s * 0.6))
				_shape(ci, eye, c)
				ci.draw_colored_polygon(
					PackedVector2Array(
						[
							p + Vector2(0, -s * 0.5),
							p + Vector2(s * 0.18, 0),
							p + Vector2(0, s * 0.5),
							p + Vector2(-s * 0.18, 0)
						]
					),
					Color(0.08, 0.02, 0.1)
				)
			&"arena", &"arena_cleared", &"overrun", &"overrun_cleared":  # Two crossed blades
				var c := MinimapStyle.ARENA
				if kind == &"overrun":
					c = MinimapStyle.OVERRUN
				elif kind.ends_with("cleared"):
					c = MinimapStyle.PORTAL_SEALED
				if not kind.ends_with("cleared"):
					_glow(ci, p, s, c)
				for sx: float in [-1.0, 1.0]:
					var a := p + Vector2(-s * 0.85 * sx, s * 0.85)
					var b := p + Vector2(s * 0.8 * sx, -s * 0.8)
					ci.draw_line(a, b, MinimapStyle.SHADOW, s * 0.3 + 3.0, true)
					ci.draw_line(a, b, c, s * 0.3, true)
					var g := p + Vector2(-s * 0.45 * sx, s * 0.45)
					var n := Vector2(s * 0.3, s * 0.3 * sx)
					ci.draw_line(g - n, g + n, c, s * 0.22, true)
			&"secret":
				var star := PackedVector2Array()
				for j in 8:
					var rr := s * (1.0 if j % 2 == 0 else 0.32)
					star.append(p + Vector2(cos(TAU * j / 8.0), sin(TAU * j / 8.0)) * rr)
				_shape(ci, star, MinimapView.SECRET)
			&"player":
				pass


var main: Main
var _variant := "A"
var _step := 0
var _frames := 0
var _view: MockMapView
var _calm_done := false


func _initialize() -> void:
	_variant = String(ScriptArgs.parse().get("variant", _variant)).to_upper()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var profile := ProfileStore.new("")
	profile.section("settings")["language"] = "en"
	SwordLock.grant(profile)
	profile.section("loadout")["build"] = "gun"
	ProfileStore.use_shared(profile)
	main = (load("res://src/app/main.tscn") as PackedScene).instantiate()
	root.add_child(main)


func _process(_delta: float) -> bool:
	_frames += 1
	if main.driver != null:
		main.driver.world.actors.invuln[0] = 1 << 24  # shot setup: the hero can't be hurt
		_quiet()
	if _view != null:
		_view.refresh()
		var v: Array = VARIANTS[_variant]
		var fight := main.driver.reader.enemies_alive() >= FIGHT_ENEMIES
		_view.modulate.a = float(v[4]) if fight else float(v[3])
	match _step:
		0:
			if _frames == 3:
				main.start_stage()  # the profile's loadout: the Gun
				_next()
		1:
			if main.driver != null and not main.driver.reader.arriving() and _frames > 30:
				_swap_map()
				_next()
			elif _frames > LAND_MAX:
				push_error("mock_minimap: no landing")
				quit(1)
		2:
			if _frames == CALM_AT:
				print("mock_minimap: enemies ", main.driver.reader.enemies_alive())
				_shot("minimap_%s" % _variant)
				if _variant != "C":
					quit(0)
			elif _frames == CALM_AT + 1:
				_start_fight()
				_next()
		3:
			if _frames == 45:
				print("mock_minimap: enemies ", main.driver.reader.enemies_alive())
				_shot("minimap_%s_fight" % _variant)
				quit(0)
	return false


func _next() -> void:
	_step += 1
	_frames = 0


## The HUD's corner map out, the mockup's in, over the same state; rooms near the hero posed as found.
func _swap_map() -> void:
	var hud: Hud = main.get_node("UI/Hud")
	var mm := hud.minimap
	mm.remove_child(mm.corner)
	_view = MockMapView.new()
	var v: Array = VARIANTS[_variant]
	_view.setup(v[0], v[1], v[2])
	_view.state = mm.state
	_view.reader = main.driver.reader
	mm.add_child(_view)
	var r := main.driver.reader
	mm.state.update(r)
	var at := _busiest_room(r)
	main.driver.world.actors.set_pos(0, at)
	for i in r.floor_room_count():
		if r.floor_room(i).get_center().distance_to(at) < KNOWN_M and not mm.state.hidden.has(i):
			mm.state.discovered[i] = 1
	mm.state.revision += 1


func _tap(code: Key) -> void:
	for pressed in [true, false]:
		var ev := InputEventKey.new()
		ev.physical_keycode = code
		ev.keycode = code
		ev.pressed = pressed
		Input.parse_input_event(ev)
	Input.flush_buffered_events()


func _shot(shot_name: String) -> void:
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	var path := ProjectSettings.globalize_path(OUT + shot_name + ".png")
	img.save_png(path)
	print("mock_minimap: shot ", path)


## Floor 1's one-off banners (the achievement toast, the first-run tips, the opening lockdown's counter) hidden, so
## the shot shows the screen being judged.
func _quiet() -> void:
	main.toast.visible = false
	main.hints.visible = false
	(main.get_node("UI/Hud") as Hud).lockdown_hud.modulate.a = 0.0


## The centre of the room (not the start hall) with the most rooms round it: a mid-floor spot where the map is full.
func _busiest_room(r: WorldReader) -> Vector2:
	var best := r.player_pos()
	var most := -1
	for i in r.floor_room_count():
		if (
			i in [r.floor_start_room(), r.shop_room(), r.floor_portal_room()]
			or r.floor_room(i).size.x > 40.0
		):
			continue
		var c := r.floor_room(i).get_center()
		var n := 0
		for j in r.floor_room_count():
			if r.floor_room(j).get_center().distance_to(c) < 45.0:
				n += 1
		if n > most:
			most = n
			best = c
	return best


## A fight posed round the hero (floor 1 at its start is calm): a ring of the first two plain enemy kinds.
func _start_fight() -> void:
	var w := main.driver.world
	var at := w.player_pos()
	var kinds: Array[int] = []
	for kind in 64:
		if w.enemy_table(kind) != null and w.enemy_table(kind).elite == null and kinds.size() < 2:
			kinds.append(kind)
	for k in FIGHT_ENEMIES + 2:
		var a := TAU * k / float(FIGHT_ENEMIES + 2)
		w.add_enemy(kinds[k % kinds.size()], at + Vector2(cos(a), sin(a)) * 5.5)
