extends VBoxContainer
## One health plate for the campaign and the court. Both read the live weapon
## and the same damage and regeneration signals.

const BAR := Vector2(345, 12)
const HP_FONT := 16
const ASTRAL_BAR_FOOT := 40.0

var _hp_bar := HudBar.new()
var _hp_text := HudStyle.label(HP_FONT, true)
var _regen := RegenPulse.new()  # Green pulse on the HP bar while regenerating.
var _hp_medal := AstralHudParts.HpMedal.new()
var _weapon_name := Label.new()
var _hp_frame := HudFrame.new(Vector2(16, 10))
var _t := 0.0
var _weapon := &""
var _last_locale := ""
var _hp_key: Array = []


func _init() -> void:
	name = "HpCorner"
	set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	position = Vector2(20, -AbilitySquares.MARGIN_BOTTOM)
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	_hp_frame.name = "HpPlate"
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 7)
	_hp_frame.add_child(col)
	# The medallion at the bar's left end; the weapon's name and the HP over the bar
	var row := HBoxContainer.new()
	row.name = "HpRow"
	row.add_theme_constant_override("separation", 0)
	add_child(row)
	row.add_child(_hp_medal)
	row.add_child(_hp_frame)
	_hp_frame.size_flags_vertical = Control.SIZE_SHRINK_END
	AstralHudParts.set_margins(_hp_frame, 0, 26, 0, ASTRAL_BAR_FOOT - BAR.y * 0.5)
	_hp_medal.bar_y = ASTRAL_BAR_FOOT
	col.add_theme_constant_override("separation", 6)
	var top := HBoxContainer.new()
	top.name = "HpLine"
	col.add_child(top)
	_weapon_name.name = "WeaponName"
	_weapon_name.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_weapon_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_weapon_name.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_weapon_name.clip_text = true
	HudStyle.serif_label(_weapon_name, 15, 4, HudStyle.A_TEXT)
	top.add_child(_weapon_name)
	_hp_text.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	top.add_child(_hp_text)
	_hp_bar.name = "HpBar"
	_hp_bar.color = HudStyle.hp_color()
	_hp_bar.custom_minimum_size = BAR
	col.add_child(_hp_bar)
	_hp_bar.add_child(_regen)


func sync(reader: WorldReader, vignette: LowHpVignette) -> void:
	var hp := reader.player_hp()
	var mx := maxi(1, reader.player_max_hp())
	_hp_bar.set_fraction(float(hp) / mx)
	var low := HudStyle.low_hp(hp, mx)
	_hp_bar.warn = low
	vignette.active = low
	vignette.watch_hits(reader)  # Every hit on you flashes the red edge
	var hp_color := HudStyle.warn() if low else HudStyle.text_color()
	var locale := TranslationServer.get_locale()
	var key := [hp, mx, hp_color, locale]
	if key != _hp_key:
		_hp_key = key
		_hp_text.text = tr("HUD_HP") % [hp, mx]
		_hp_text.add_theme_color_override("font_color", hp_color)
	_regen.sync(reader, Vector2(_hp_bar.size.x * _hp_bar.shown_fraction(), _hp_bar.size.y))
	var weapon := reader.weapon_id()
	if weapon != _weapon or locale != _last_locale:
		_weapon = weapon
		_last_locale = locale
		_weapon_name.text = ""
		for a: Dictionary in reader.abilities():
			if a["id"] == weapon:
				_weapon_name.text = tr(a["name_key"])


func advance(delta: float) -> void:
	_t += delta
	_hp_medal.warn = HudStyle.pulse(_t) if _hp_bar.warn else 0.0
