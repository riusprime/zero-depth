extends SceneTree
## G2 mockups for the card roles (owner DQ2, "Rename + role tint"): the run's real 3-card pick at an altar, each card
## wearing its role's name and colour, apart from its theme colour (the title and inlay stay CardFrames'). The roles:
## Form, Volley, Trait, Element, Passive, Ability, Spell and Boost; the word "Modifier" goes. Three looks:
## - A: a band in the role's colour along the card's top edge, the role's word carved on it;
## - B: a gem in the role's colour on the card's top-left corner, the role's word leading the rarity line in it;
## - C: a thin line in the role's colour round the whole card, a small role glyph and the word on the rarity line.
## A tool, not a test, and mockup only: the marks are drawn by RoleMark below over the real StoneCard, and the role
## words are added to the TranslationServer here (en and es), so no game code path changes until the owner picks.
## Needs a renderer (off screen):
##   godot --path . --position -10000,-10000 --resolution 1920x1080 -s scripts/shots/mock_card_roles.gd -- \
##     variant=A lang=en cards=1
## `cards=1` offers a Form, a Trait and a Boost; `cards=2` a Volley, an Element and a Boost.
## Writes build/shots/v0125_g2/cards_<variant>_<lang>_<cards>.png.

const OUT := "res://build/shots/v0125_g2/"
const LAND_MAX := 1200
## Frames from E to the shot (the deal and the flip done, the first card focused).
const PICK_WAIT := 320

## The roles' words (en, es): the names the owner chose (PLAN step 18).
const ROLE_WORDS := {
	&"form": ["Form", "Forma"],
	&"volley": ["Volley", "Ráfaga"],
	&"trait": ["Trait", "Rasgo"],
	&"element": ["Element", "Elemento"],
	&"passive": ["Passive", "Pasiva"],
	&"ability": ["Ability", "Habilidad"],
	&"spell": ["Spell", "Hechizo"],
	&"boost": ["Boost", "Mejora"],
}
## The roles' colours (an Element card wears its element's own hue instead).
const ROLE_COLOR := {
	&"form": Color("#F4E2A6"),
	&"volley": Color("#5AA9FF"),
	&"trait": Color("#62D98A"),
	&"element": Color("#FF8A3D"),
	&"passive": Color("#A9A398"),
	&"ability": Color("#B784FF"),
	&"spell": Color("#3FD8C6"),
	&"boost": Color("#FFA04A"),
}
## Each offer: [kind ("item" or "stat" with a rarity), id, role].
const CARD_SETS := {
	"1":
	[
		["item", &"gun_laser", &"form"],
		["item", &"gun_homing", &"trait"],
		["stat", &"attack_speed", 1, &"boost"],
	],
	"2":
	[
		["item", &"gun_twin", &"volley"],
		["item", &"ember_core", &"element"],
		["stat", &"damage", 0, &"boost"],
	],
}


## The role's mark, drawn over the card's face (a child of it, so it deals, flips and tilts with it).
class RoleMark:
	extends Control
	var variant := "A"
	var role := &"form"
	var col := Color.WHITE
	var card: StoneCard
	var tier_label: Label
	var rarity := ""
	## A: the level badge's text, carried on the band's right end (the badge itself sits where the band is).
	var level_text := ""

	func _init() -> void:
		name = "MockRoleMark"
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _ready() -> void:
		size = StoneCard.SIZE * card.scale_factor

	func _process(_d: float) -> void:
		queue_redraw()

	## The carved frame's outline in face px: a rectangle with its four corners cut (the owner's slate frame).
	func _outline(inset: float) -> PackedVector2Array:
		var s := size
		var c := s.x * 0.118 + inset * 0.4
		var i := inset
		return PackedVector2Array(
			[
				Vector2(c, i),
				Vector2(s.x - c, i),
				Vector2(s.x - i, c),
				Vector2(s.x - i, s.y - c),
				Vector2(s.x - c, s.y - i),
				Vector2(c, s.y - i),
				Vector2(i, s.y - c),
				Vector2(i, c),
			]
		)

	func _draw() -> void:
		var k := card.scale_factor
		match variant:
			"A":
				_draw_band(k)
			"B":
				_draw_gem(Vector2(19, 19) * k, 13.0 * k)
				_draw_rarity_line(k, false)
			"C":
				_draw_frame_tint(k)
				_draw_rarity_line(k, true)

	## A: a band across the top edge between the cut corners, the role's word in it (dark on the colour).
	func _draw_band(k: float) -> void:
		var c := size.x * 0.118
		var top := 5.0 * k
		var h := 19.0 * k
		var band := PackedVector2Array(
			[
				Vector2(c + 2.0 * k, top),
				Vector2(size.x - c - 2.0 * k, top),
				Vector2(size.x - c - 2.0 * k - h * 0.6, top + h),
				Vector2(c + 2.0 * k + h * 0.6, top + h),
			]
		)
		var glow := Color(col, 0.22)
		draw_colored_polygon(_grow(band, 3.0 * k), glow)
		draw_colored_polygon(band, Color(col.darkened(0.15), 0.92))
		var hi := PackedVector2Array([band[0], band[1]])
		draw_polyline(hi, col.lightened(0.45), 1.2 * k, true)
		var lo := PackedVector2Array([band[3], band[2]])
		draw_polyline(lo, Color(0, 0, 0, 0.45), 1.0 * k, true)
		var font := AstralCardArt.serif(700, 3)
		var fs := int(round(11.5 * k))
		var word := tr(_key()).to_upper()
		var w := font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var base := top + h * 0.5 + font.get_ascent(fs) * 0.5 - 1.0 * k
		draw_string(
			font,
			Vector2((size.x - w) * 0.5, base),
			word,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			fs,
			Color("#121522")
		)
		if level_text != "":
			var lf := HudStyle.font(true)
			var ls := int(round(10.5 * k))
			var lw := lf.get_string_size(level_text, HORIZONTAL_ALIGNMENT_LEFT, -1, ls).x
			draw_string(
				lf,
				Vector2(band[1].x - h * 0.6 - lw - 4.0 * k, base),
				level_text,
				HORIZONTAL_ALIGNMENT_LEFT,
				-1,
				ls,
				Color("#121522", 0.85)
			)

	## B: a cut gem on the top-left corner, in the role's colour, with a dark rim and a bright facet.
	func _draw_gem(p: Vector2, r: float) -> void:
		draw_circle(p, r * 1.6, Color(col, 0.20))
		var dia := PackedVector2Array(
			[p + Vector2(0, -r), p + Vector2(r, 0), p + Vector2(0, r), p + Vector2(-r, 0)]
		)
		draw_colored_polygon(_grow(dia, 2.5), Color("#0B0E18", 0.95))
		draw_colored_polygon(dia, col.darkened(0.25))
		var top := PackedVector2Array(
			[p + Vector2(0, -r), p + Vector2(r, 0), p + Vector2(0, -r * 0.1), p + Vector2(-r, 0)]
		)
		draw_colored_polygon(top, col)
		var facet := PackedVector2Array(
			[
				p + Vector2(-r * 0.15, -r * 0.7),
				p + Vector2(r * 0.35, -r * 0.3),
				p + Vector2(-r * 0.1, -r * 0.25)
			]
		)
		draw_colored_polygon(facet, col.lightened(0.6))
		var ring := dia.duplicate()
		ring.append(dia[0])
		draw_polyline(ring, col.lightened(0.3), 1.0, true)

	## C: a thin line in the role's colour just inside the carved frame's edge, over a soft glow.
	func _draw_frame_tint(k: float) -> void:
		var line := _outline(4.0 * k)
		line.append(line[0])
		draw_polyline(line, Color(col, 0.16), 7.0 * k, true)
		draw_polyline(line, Color(col, 0.85), 1.6 * k, true)

	## The rarity line drawn here in two colours: the role's word in its colour, then " · Rare" in the rarity's; with
	## `glyph`, the role's glyph before the word.
	func _draw_rarity_line(k: float, glyph: bool) -> void:
		var font: Font = tier_label.get_theme_font("font")
		var fs := card.tier_fit_size
		var word := tr(_key())
		var rest := " · " + rarity
		var gw := 14.0 * k if glyph else 0.0
		var ww := font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var rw := font.get_string_size(rest, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var r := card.tier_rect()
		var x := r.position.x + (r.size.x - gw - ww - rw) * 0.5
		var base := r.position.y + (r.size.y + font.get_ascent(fs) - font.get_descent(fs)) * 0.5
		if glyph:
			draw_glyph(
				self, role, Vector2(x + 5.0 * k, base - font.get_ascent(fs) * 0.36), 5.2 * k, col
			)
			x += gw
		var rcol := tier_label.get_theme_color("font_color")
		for part: Array in [[word, col], [rest, rcol]]:
			draw_string_outline(
				font,
				Vector2(x, base),
				part[0],
				HORIZONTAL_ALIGNMENT_LEFT,
				-1,
				fs,
				3,
				Color(0.02, 0.03, 0.08, 0.7)
			)
			draw_string(font, Vector2(x, base), part[0], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, part[1])
			x += font.get_string_size(part[0], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x

	func _key() -> String:
		return "MOCK_ROLE_" + String(role).to_upper()

	static func _grow(poly: PackedVector2Array, by: float) -> PackedVector2Array:
		var c := Vector2.ZERO
		for v in poly:
			c += v
		c /= poly.size()
		var out := PackedVector2Array()
		for v in poly:
			out.append(v + (v - c).normalized() * by)
		return out

	## The role glyphs (C), one shape each so the role reads in grey too: Form a cut diamond, Volley three bolts in a
	## fan, Trait a ring with a dot, Element a flame drop, Passive a plain circle, Ability a four-point star, Spell a
	## crescent, Boost an up chevron.
	static func draw_glyph(
		ci: CanvasItem, kind: StringName, p: Vector2, s: float, c: Color
	) -> void:
		match kind:
			&"form":
				ci.draw_colored_polygon(
					PackedVector2Array(
						[
							p + Vector2(0, -s),
							p + Vector2(s * 0.8, 0),
							p + Vector2(0, s),
							p + Vector2(-s * 0.8, 0)
						]
					),
					c
				)
			&"volley":
				for a: float in [-0.5, 0.0, 0.5]:
					var d := Vector2(sin(a), -cos(a))
					ci.draw_line(p + d * s * 0.1, p + d * s * 1.1, c, s * 0.32, true)
			&"trait":
				ci.draw_arc(p, s * 0.85, 0.0, TAU, 16, c, s * 0.3, true)
				ci.draw_circle(p, s * 0.3, c)
			&"element":
				var drop := PackedVector2Array()
				drop.append(p + Vector2(0, -s * 1.1))
				for j in 9:
					var a := PI * 0.1 + PI * 0.8 * j / 8.0
					drop.append(
						(
							p
							+ Vector2(
								cos(a - PI * 0.5 + PI * 0.5) * s * 0.7, sin(a) * s * 0.7 + s * 0.2
							)
						)
					)
				ci.draw_colored_polygon(drop, c)
			&"passive":
				ci.draw_circle(p, s * 0.75, c)
			&"ability":
				var star := PackedVector2Array()
				for j in 8:
					var rr := s * (1.1 if j % 2 == 0 else 0.35)
					star.append(
						(
							p
							+ (
								Vector2(
									cos(TAU * j / 8.0 - PI * 0.5), sin(TAU * j / 8.0 - PI * 0.5)
								)
								* rr
							)
						)
					)
				ci.draw_colored_polygon(star, c)
			&"spell":
				ci.draw_arc(p, s * 0.8, PI * 0.35, PI * 1.65, 16, c, s * 0.38, true)
			&"boost":
				ci.draw_polyline(
					PackedVector2Array(
						[
							p + Vector2(-s * 0.85, s * 0.45),
							p + Vector2(0, -s * 0.5),
							p + Vector2(s * 0.85, s * 0.45)
						]
					),
					c,
					s * 0.38,
					true
				)


var main: Main
var _variant := "A"
var _lang := "en"
var _set := "1"
var _step := 0
var _frames := 0
var _landed_at := -1
var _altar := -1


func _initialize() -> void:
	var args := ScriptArgs.parse()
	_variant = String(args.get("variant", _variant)).to_upper()
	_lang = args.get("lang", _lang)
	_set = String(args.get("cards", _set))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	_add_words()
	var profile := ProfileStore.new("")
	profile.section("settings")["language"] = _lang
	SwordLock.grant(profile)
	profile.section("loadout")["build"] = "gun"
	ProfileStore.use_shared(profile)
	main = (load("res://src/app/main.tscn") as PackedScene).instantiate()
	root.add_child(main)


## The role words as translations (mockup only; the real build adds them to locale/strings.csv).
func _add_words() -> void:
	for li in 2:
		var t := Translation.new()
		t.locale = ["en", "es"][li]
		for role: StringName in ROLE_WORDS:
			t.add_message("MOCK_ROLE_" + String(role).to_upper(), ROLE_WORDS[role][li])
		TranslationServer.add_translation(t)


func _process(_delta: float) -> bool:
	_frames += 1
	if main.driver != null:
		main.driver.world.actors.invuln[0] = 1 << 24  # shot setup: the hero can't be hurt
		_quiet()
	match _step:
		0:
			if _frames == 3:
				main.start_stage()  # the profile's loadout: the Gun
				_next()
		1:
			if main.driver != null and not main.driver.reader.arriving() and _frames > 30:
				_next()
			elif _frames > LAND_MAX:
				push_error("mock_card_roles: no landing")
				quit(1)
		2:
			if _frames == 200:
				_offer()
			elif _frames == 206:
				_open()
			elif _frames == 206 + PICK_WAIT:
				_mark()
			elif _frames == 206 + PICK_WAIT + 4:
				_shot()
				quit(0)
	return false


func _next() -> void:
	_step += 1
	_frames = 0


## The altar's offer forced to the set's cards, the hero placed by it.
func _offer() -> void:
	var w := main.driver.world
	for i in w.rewards.size():
		if w.rewards.kind[i] == RewardStore.Kind.ALTAR:
			_altar = i
			break
	var codes := PackedInt32Array()
	for c: Array in CARD_SETS[_set]:
		if c[0] == "stat":
			for s in w.stat_tables.size():
				if w.stat_tables[s] != null and w.stat_tables[s].id == c[1]:
					codes.append(Offers.stat_code(s, c[2]))
		else:
			for k in w.item_tables.size():
				if w.item_tables[k].id == c[1]:
					codes.append(k)
	w.rewards.set_offer(_altar, codes)
	w.rewards.rolled[_altar] = 1
	w.actors.set_pos(0, w.rewards.pos(_altar) + Vector2(0.8, 0))
	print("mock_card_roles: offer ", codes)


## Each card's role mark, and its rarity line rewritten without "Modifier" and the old slot tag.
func _mark() -> void:
	var hud: Hud = main.get_node("UI/Hud")
	var panel := hud.pick_panel()
	var offer: Array = CARD_SETS[_set]
	for k in panel.card_count():
		var card := panel.slot(k).card
		var entry: Array = offer[k]
		var role: StringName = entry[entry.size() - 1]
		var tier_label := card.find_child("Tier", true, false) as Label
		var rarity := String(tier_label.text).get_slice(
			" · ", tier_label.text.get_slice_count(" · ") - 1
		)
		var word := tr("MOCK_ROLE_" + String(role).to_upper())
		var col: Color = ROLE_COLOR[role]
		if role == &"element":
			col = ElementLooks.CORE.get(StringName(String(entry[1]).trim_suffix("_core")), col)
		var mark := RoleMark.new()
		mark.variant = _variant
		mark.role = role
		mark.col = col
		mark.card = card
		mark.tier_label = tier_label
		mark.rarity = rarity
		match _variant:
			"A":
				tier_label.text = rarity
			"B":
				tier_label.text = "%s · %s" % [word, rarity]
				tier_label.self_modulate.a = 0.0
			"C":
				tier_label.text = "MM %s · %s" % [word, rarity]  # room for the glyph
				tier_label.self_modulate.a = 0.0
		card.call(&"_layout")
		var level := card.find_child("Level", true, false) as Label
		if _variant == "A" and level != null and level.visible:  # the badge's words move onto the band
			mark.level_text = level.text
			level.self_modulate.a = 0.0
		var face := card.find_child("Face", true, false) as Control
		face.add_child(mark)
		print("mock_card_roles: ", entry[1], " -> ", word)


func _tap(code: Key) -> void:
	for pressed in [true, false]:
		var ev := InputEventKey.new()
		ev.physical_keycode = code
		ev.keycode = code
		ev.pressed = pressed
		Input.parse_input_event(ev)
	Input.flush_buffered_events()


func _shot() -> void:
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	var path := ProjectSettings.globalize_path(OUT + "cards_%s_%s_%s.png" % [_variant, _lang, _set])
	img.save_png(path)
	print("mock_card_roles: shot ", path)


## The altar opened as the interact press would (Rewards.interact), posed: floor 1's opening lockdown keeps its
## altars shut, and these shots only need the pick on screen.
func _open() -> void:
	var w := main.driver.world
	w.choosing = w.rewards.ids[_altar]
	if Rewards.deals(w, _altar):
		Rewards.deal(w, _altar)


## Floor 1's one-off banners (the achievement toast, the first-run tips, the opening lockdown's counter) hidden, so
## the shot shows the screen being judged.
func _quiet() -> void:
	main.toast.visible = false
	main.hints.visible = false
	(main.get_node("UI/Hud") as Hud).lockdown_hud.modulate.a = 0.0
