extends Label
## A single Engineer cue near the hero's feet. An actionable tool takes
## priority over temporary machine feedback while its recast is available.

const REF_HEIGHT := 1080.0
const BELOW_FEET := 13.0
const FONT_SIZE := 17
const EDGE_PAD := 6.0
const WARM := Color("#FFE3B5")
const CELL := Color("#AEF0FF")

var _feet := Vector3.ZERO
var _recast := false


func _init() -> void:
	name = "EngineerPrompt"
	process_priority = 1  # Read the positions of the other prompts after their own process updates.
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	HudStyle.style_label(self, FONT_SIZE, true)
	add_theme_color_override("font_outline_color", Color("#111522"))
	hide()
	set_process(false)


func sync(reader: WorldReader, hero: Dictionary, binding: String) -> void:
	var key := _hint_key(hero)
	if key.is_empty() or reader.player_dead() or reader.choosing():
		hide()
		set_process(false)
		return
	var caption := tr(key)
	_recast = hero.tool_window > 0.0
	if _recast and not binding.is_empty():
		caption = "[%s] %s" % [binding, caption]
	if text != caption:
		text = caption
	var tint := CELL if key in [&"HERO_CELL_FOUND", &"HERO_CELL_ON"] else WARM
	if tint != get_theme_color("font_color"):
		add_theme_color_override("font_color", tint)
	_feet = SimPlane.to_3d(reader.player_pos())
	set_process(true)
	_place()


static func _hint_key(hero: Dictionary) -> StringName:
	if hero.get("id", &"") != &"engineer":
		return &""
	if hero.tool_window > 0.0:
		return &"HERO_CRANE_DROP" if hero.crane else &"HERO_BOMB_FIRE"
	if hero.feedback in ["HERO_RIG_HIT", "HERO_RIG_WEAR", "HERO_RIG_LOST"]:
		return StringName(hero.feedback)
	if hero.cell_hint:
		return &"HERO_CELL_FOUND"
	if hero.installed:
		return &"HERO_CELL_ON"
	if hero.miss:
		return &"HERO_CRANE_AIM"
	if hero.guide:
		return &"HERO_CRANE_GUIDE" if hero.crane else &"HERO_BOMB_GUIDE"
	return &""


func _process(_delta: float) -> void:
	_place()


func _place() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null or camera.is_position_behind(_feet):
		hide()
		return
	var screen := get_viewport_rect()
	var scale_px := screen.size.y / REF_HEIGHT
	var px := maxi(13, roundi(FONT_SIZE * scale_px))
	if get_theme_font_size("font_size") != px:
		add_theme_font_size_override("font_size", px)
	size = get_minimum_size()
	var point := camera.unproject_position(_feet)
	position = (
		Vector2(
			clampf(point.x - size.x * 0.5, EDGE_PAD, screen.end.x - EDGE_PAD - size.x),
			point.y + BELOW_FEET * scale_px
		)
		. round()
	)
	# World interactions use the same feet and can claim the same button.
	for other: InteractPrompt in get_tree().get_nodes_in_group(&"interact_prompt"):
		if other.get_viewport() != get_viewport() or not other.is_visible_in_tree():
			continue
		var bounds := other.get_global_rect()
		if not get_global_rect().grow(EDGE_PAD).intersects(bounds):
			continue
		if _recast and other.text() != "" and other.glyph().visible:
			hide()
			return
		position.y += bounds.end.y - global_position.y + EDGE_PAD
	visible = screen.has_point(point) and position.y + size.y <= screen.end.y - EDGE_PAD
