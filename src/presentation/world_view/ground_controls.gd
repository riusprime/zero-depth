class_name GroundControls
extends Node3D
## A depth mask for the floor's own material. Only rebinding, switching input
## devices and changing language need a new mask. There is no separate geometry.

const TEX := Vector2i(1200, 540)
const WIDTH_M := 11.6
const HEIGHT_M := WIDTH_M * TEX.y / TEX.x * 1.38
const OFFSET_M := 4.65
const FRONT := Vector2(0.70710678, -0.70710678)
const RIGHT := Vector2(0.70710678, 0.70710678)
const MOVES: Array[StringName] = [&"move_up", &"move_left", &"move_down", &"move_right"]

var attack: StringName
var keys := PackedStringArray()
var _surface := SubViewport.new()
var _ink := Etching.new()
var _hints: OnboardingHints
var _floor: ShaderMaterial
var _map: Control


func _init(reader: WorldReader, hints: OnboardingHints, floor_mat: ShaderMaterial = null) -> void:
	name = "GroundControls"
	_hints = hints
	var primary := reader.weapon_id() == &"combo_sword" or not reader.hero_status().is_empty()
	attack = &"primary" if primary else &"shoot"
	_surface.size = TEX
	_surface.disable_3d = true
	_surface.transparent_bg = true
	_surface.gui_disable_input = true
	add_child(_surface)
	_surface.add_child(_ink)
	position = SimPlane.to_3d(reader.floor_start_pos() + FRONT * OFFSET_M)
	_floor = floor_mat
	if _floor != null:
		_floor.set_shader_parameter(&"cut_mask", _surface.get_texture())
		_floor.set_shader_parameter(&"cut_at", Vector2(position.x, position.z))
		_floor.set_shader_parameter(&"cut_size", Vector2(WIDTH_M, HEIGHT_M))
	hints.bindings_changed.connect(refresh)
	refresh()


## While Select is held, the lettering would show through the translucent map footer.
func follow_map(overlay: Control) -> void:
	_map = overlay
	_map.visibility_changed.connect(_show_carving)
	_show_carving()


func _show_carving() -> void:
	if _floor != null:
		var covered := is_instance_valid(_map) and _map.is_visible_in_tree()
		_floor.set_shader_parameter(&"carved", visible and not covered)


func refresh() -> void:
	visible = _hints.store.enabled()
	_show_carving()
	if not visible:
		return
	var pad := _hints.device == InputRebind.PAD
	var stick := pad
	keys.clear()
	for action in MOVES:
		keys.append(AbilitySquares.glyph_text(action, pad))
		if pad and InputRebind.binding(action, InputRebind.PAD) != InputDefaults.ACTIONS[action][1]:
			stick = false
	if stick:
		keys = PackedStringArray([tr("HINT_PAD_LEFT_STICK")])
	keys.append(AbilitySquares.glyph_text(&"dash", pad))
	keys.append(AbilitySquares.glyph_text(attack, pad))
	_ink.keys = keys
	_ink.shooting = attack == &"shoot"
	_ink.attack_word = tr("UI_ACTION_SHOOT") if attack == &"shoot" else tr("GROUND_ATTACK")
	_ink.queue_redraw()
	_surface.render_target_update_mode = SubViewport.UPDATE_ONCE


## Clear only cosmetic rubble over the three cuts, after generation, so placing
## the lesson cannot change a spawn, a collision or another room's dressing.
static func clear_decor(placements: Array, start: Vector2) -> Array:
	var kept := []
	for p: Dictionary in placements:
		if p.get("kind") == &"decor":
			var delta := SimPlane.to_sim((p["xform"] as Transform3D).origin) - start
			var x := absf(delta.dot(RIGHT))
			var y := delta.dot(FRONT)
			if x < 5.7 and y > 1.6 and y < (7.4 if x < 2.0 else 6.4):
				continue
		kept.append(p)
	return kept


class Etching:
	extends Node2D
	var keys := PackedStringArray()
	var attack_word: String
	var shooting: bool

	func _draw() -> void:
		if keys.is_empty():
			return
		var left := Vector2(230, 126)
		var middle := Vector2(600, 272)
		var right := Vector2(970, 126)
		_traveller(left, 0)
		_traveller(middle, 1)
		_traveller(right, 2)
		_word(left + Vector2(0, 103), tr("GROUND_MOVE"))
		_word(middle + Vector2(0, 103), tr("UI_ACTION_DASH"))
		_word(right + Vector2(0, 103), attack_word)
		var row := Vector2(0, 165)
		if keys.size() == 3:
			_binding(left + row, keys[0])
		else:
			for i in 4:
				var p := Vector2.ZERO if i == 0 else Vector2((i - 2) * 74, 53)
				_binding(left + row + p, keys[i], 72)
		_binding(middle + row, keys[-2])
		_binding(right + row, keys[-1])

	## The same little hooded figure walks, lunges, then casts or strikes.
	func _traveller(c: Vector2, pose: int) -> void:
		draw_set_transform(c, 0.0, Vector2.ONE)
		if pose == 0:
			for side: int in [-1, 1]:
				_stroke([Vector2(56 * side, 0), Vector2(116 * side, 0)])
				_stroke([Vector2(92 * side, -23), Vector2(118 * side, 0), Vector2(94 * side, 24)])
		elif pose == 1:
			_stroke([Vector2(-126, -25), Vector2(-50, -25)])
			_stroke([Vector2(-155, 4), Vector2(-68, 4)])
			_stroke([Vector2(-118, 32), Vector2(-82, 32)])
			for x in [76, 110]:
				_stroke([Vector2(x, -31), Vector2(x + 32, 0), Vector2(x, 31)])
		else:
			_stroke([Vector2(3, 10), Vector2(50, -4)])
			if shooting:
				_stroke([Vector2(46, -22), Vector2(46, 9)])
				_stroke([Vector2(73, -6), Vector2(116, -6)])
				_stroke([Vector2(111, -21), Vector2(143, -6), Vector2(111, 9), Vector2(111, -21)])
			else:
				_stroke([Vector2(42, 4), Vector2(108, -64), Vector2(88, -27), Vector2(54, 2)])
				_stroke([Vector2(32, -19), Vector2(65, 14)])
		var lean := 38 if pose == 1 else 0
		draw_set_transform(c + Vector2(lean * 0.5, 0), 0.0, Vector2.ONE)
		_stroke(
			[
				Vector2(-26, -13),
				Vector2(-26, -40),
				Vector2(2, -69),
				Vector2(31, -42),
				Vector2(32, -14),
				Vector2(1, -6),
				Vector2(-26, -13)
			]
		)
		_stroke([Vector2(1, -34), Vector2(21, -34)])
		_stroke([Vector2(-14, -8), Vector2(-35 - lean, 35), Vector2(17, 26), Vector2(6, -7)])
		_stroke([Vector2(-13 - lean, 34), Vector2(-31 - lean, 58)])
		_stroke([Vector2(1, 31), Vector2(24, 55), Vector2(37, 55)])
		draw_set_transform(Vector2.ZERO)

	func _stroke(points: PackedVector2Array) -> void:
		draw_polyline(points, Color.WHITE, 11, true)

	func _word(c: Vector2, word: String) -> void:
		_letter(c, word.to_upper(), HudStyle.serif(750, 3), 40, 290)

	func _binding(c: Vector2, key: String, width := 280.0) -> void:
		_letter(c, key, HudStyle.serif(800, 3), 53, width)

	func _letter(c: Vector2, s: String, font: Font, px: int, width: float) -> void:
		var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		px = mini(px, floori(px * width / maxf(w, 1)))
		var at := c + Vector2(-width * 0.5, (font.get_ascent(px) - font.get_descent(px)) * 0.5)
		draw_string_outline(font, at, s, HORIZONTAL_ALIGNMENT_CENTER, width, px, 2, Color.WHITE)
		draw_string(font, at, s, HORIZONTAL_ALIGNMENT_CENTER, width, px, Color.WHITE)
