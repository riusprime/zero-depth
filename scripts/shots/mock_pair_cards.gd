extends SceneTree
## G2 mockups for the element-combination cards in the new look (owner Q10: "the cards showing the element combination
## still has the old icons. We need to find a way of showing this in the new visuals"). A Gun run holding Fire
## (ember_core) and Lightning (storm_core), so the Ignition Arc pair is on and its badge sits in the HUD's combo row;
## an altar's real 3-card pick offers Frost (would turn on Thermal Shock) and Venom (Toxic Fumes) next to a normal
## card (Homing, a Trait). The old look these replace: the pair badge (and the ticker line when a pair turns on) draw
## the two elements' old ItemIcons overlapped (ComboIconView). Three looks, each on the two combination cards' corner
## gem (the role mark, CardRoles variant B) and on the pair badge:
## - A: a split gem: the corner gem cut down the middle, half in each element's colour;
## - B: a split tint: the gem stays the card's own element, the card's edge line and a soft wash split between the two
##   elements (top-left the card's, bottom-right its partner's); the badge a tile split the same way;
## - C: one combined glyph: the two elements' new card icons (AstralCardArt) cut on the diagonal into one medallion,
##   ringed in the two colours, in the gem's place and on the badge.
## A tool, not a test, and mockup only: the marks are drawn here over the real cards and badge, so no game code path
## changes until the owner picks. Needs a renderer (off screen):
##   godot --path . --position -10000,-10000 --resolution 1920x1080 -s scripts/shots/mock_pair_cards.gd -- variant=A
## `compose=1` instead lays the three shots side by side. Writes build/shots/v0.12.5/g2_q10/.

const OUT := "res://build/shots/v0.12.5/g2_q10/"
const LAND_MAX := 1200
## Frames from E to the shot (the deal and the flip done, the first card focused).
const PICK_WAIT := 320
const HELD: Array[StringName] = [&"ember_core", &"storm_core"]
const OFFER: Array[StringName] = [&"frost_core", &"gun_homing", &"venom_core"]
const INK := Color("#0B0E18")


## A pair's mark: `a` is the card's own element (its colour and icon id), `b` its partner's.
class PairLook:
	static func draw_split_gem(ci: CanvasItem, p: Vector2, r: float, a: Color, b: Color) -> void:
		ci.draw_circle(p + Vector2(-r * 0.4, 0), r * 1.4, Color(a, 0.16))
		ci.draw_circle(p + Vector2(r * 0.4, 0), r * 1.4, Color(b, 0.16))
		var top := p + Vector2(0, -r)
		var bot := p + Vector2(0, r)
		var dia := PackedVector2Array([top, p + Vector2(r, 0), bot, p + Vector2(-r, 0)])
		ci.draw_colored_polygon(_grow(dia, 2.5), Color(INK, 0.95))
		ci.draw_colored_polygon(PackedVector2Array([top, bot, p + Vector2(-r, 0)]), a.darkened(0.2))
		ci.draw_colored_polygon(PackedVector2Array([top, p + Vector2(r, 0), bot]), b.darkened(0.2))
		ci.draw_colored_polygon(
			PackedVector2Array([top, p + Vector2(0, -r * 0.1), p + Vector2(-r, 0)]), a
		)
		ci.draw_colored_polygon(
			PackedVector2Array([top, p + Vector2(r, 0), p + Vector2(0, -r * 0.1)]), b
		)
		ci.draw_line(top, bot, Color(INK, 0.9), maxf(1.0, r * 0.1), true)
		ci.draw_colored_polygon(
			PackedVector2Array(
				[
					p + Vector2(-r * 0.15, -r * 0.7),
					p + Vector2(r * 0.3, -r * 0.3),
					p + Vector2(-r * 0.1, -r * 0.25)
				]
			),
			Color(1, 1, 1, 0.55)
		)
		var ring := dia.duplicate()
		ring.append(dia[0])
		ci.draw_polyline(ring, Color(1, 1, 1, 0.35), 1.0, true)

	## The two icons in one medallion, cut on the diagonal (top-left the first), ringed in their two colours.
	static func draw_glyph(
		ci: CanvasItem, p: Vector2, r: float, ia: StringName, ib: StringName, a: Color, b: Color
	) -> void:
		ci.draw_circle(p, r * 1.35, Color(a.lerp(b, 0.5), 0.18))
		ci.draw_circle(p, r * 1.08, Color(INK, 0.96))
		var s := r * 1.5  # the icon square's half-side (the icons' art sits inside their canvas)
		var c0 := p + Vector2(-s, -s)
		var c1 := p + Vector2(s, -s)
		var c2 := p + Vector2(s, s)
		var c3 := p + Vector2(-s, s)
		var white := PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE])
		var ta := AstralCardArt.icon(ia)
		var tb := AstralCardArt.icon(ib)
		# Each icon shifted toward its own half, so each half shows its icon's heart.
		var sh := Vector2(r * 0.28, r * 0.28)
		ci.draw_polygon(
			PackedVector2Array([c0 - sh, c1 - sh, c3 - sh]),
			white,
			PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(0, 1)]),
			ta
		)
		ci.draw_polygon(
			PackedVector2Array([c1 + sh, c2 + sh, c3 + sh]),
			white,
			PackedVector2Array([Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]),
			tb
		)
		# The medallion's round edge: a dark ring hides the square's corners, then the two coloured half rings.
		ci.draw_arc(p, r * 1.55, 0.0, TAU, 48, INK, r * 0.95, true)
		ci.draw_line(
			p + Vector2(r * 0.76, -r * 0.76), p + Vector2(-r * 0.76, r * 0.76), INK, r * 0.12, true
		)
		ci.draw_arc(p, r * 1.1, PI * 0.75, PI * 1.75, 32, a, maxf(1.5, r * 0.16), true)
		ci.draw_arc(p, r * 1.1, -PI * 0.25, PI * 0.75, 32, b, maxf(1.5, r * 0.16), true)

	static func _grow(poly: PackedVector2Array, by: float) -> PackedVector2Array:
		var c := Vector2.ZERO
		for v in poly:
			c += v
		c /= poly.size()
		var out := PackedVector2Array()
		for v in poly:
			out.append(v + (v - c).normalized() * by)
		return out


## A combination card's role mark: the real RoleMark (its rarity line) with the corner gem in the variant's look.
class PairMark:
	extends RoleMark
	var variant := "A"
	var col_b := Color.WHITE
	var icon_a := &""
	var icon_b := &""

	func _process(_d: float) -> void:
		queue_redraw()

	func _draw_gem(p: Vector2, r: float) -> void:
		match variant:
			"A":
				PairLook.draw_split_gem(self, p, r * 1.1, color, col_b)
			"B":
				_draw_split_tint()
				super._draw_gem(p, r)
			"C":
				PairLook.draw_glyph(self, p + Vector2(2, 2), r * 1.15, icon_a, icon_b, color, col_b)

	## B: the face's edge line and a soft wash, top-left in the card's element, bottom-right in its partner's.
	func _draw_split_tint() -> void:
		var k := card.scale_factor
		var s := StoneCard.SIZE * k  # the face's size (the mark itself is laid out at zero size)
		var c := s.x * 0.118 + 1.6 * k
		var i := 4.0 * k
		var wash := 0.16
		draw_colored_polygon(
			PackedVector2Array([Vector2(c, i), Vector2(s.x * 0.55, i), Vector2(i, s.y * 0.42)]),
			Color(color, wash)
		)
		draw_colored_polygon(
			PackedVector2Array(
				[
					Vector2(s.x - i, s.y * 0.58),
					Vector2(s.x - i, s.y - c),
					Vector2(s.x * 0.45, s.y - i)
				]
			),
			Color(col_b, wash)
		)
		var first := PackedVector2Array(
			[Vector2(i, s.y - c), Vector2(i, c), Vector2(c, i), Vector2(s.x - c, i)]
		)
		var second := PackedVector2Array(
			[
				Vector2(s.x - c, i),
				Vector2(s.x - i, c),
				Vector2(s.x - i, s.y - c),
				Vector2(c, s.y - i)
			]
		)
		for side: Array in [[first, color], [second, col_b]]:
			draw_polyline(side[0], Color(side[1], 0.18), 7.0 * k, true)
			draw_polyline(side[0], Color(side[1], 0.9), 1.8 * k, true)


## The HUD's pair badge in the variant's look, over the hidden ComboIconView.
class BadgeMark:
	extends Control
	var variant := "A"
	var a := Color.WHITE
	var b := Color.WHITE
	var icon_a := &""
	var icon_b := &""

	func _init() -> void:
		name = "MockPairBadge"
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_preset(Control.PRESET_FULL_RECT)

	func _draw() -> void:
		var p := size * 0.5
		var r := minf(size.x, size.y) * 0.4
		match variant:
			"A":
				PairLook.draw_split_gem(self, p, r, a, b)
			"B":
				var rect := Rect2(Vector2.ZERO, size).grow(-size.x * 0.06)
				var tl := rect.position
				var br := rect.end
				var top_r := Vector2(br.x, tl.y)
				var bl := Vector2(tl.x, br.y)
				draw_colored_polygon(PackedVector2Array([tl, top_r, bl]), Color(a, 0.55))
				draw_colored_polygon(PackedVector2Array([top_r, br, bl]), Color(b, 0.55))
				draw_rect(rect, Color(INK, 0.6), false, 2.0)
				var half := rect.size * 0.5
				draw_texture_rect(AstralCardArt.icon(icon_a), Rect2(tl, half * 1.15), false)
				draw_texture_rect(
					AstralCardArt.icon(icon_b), Rect2(br - half * 1.15, half * 1.15), false
				)
			"C":
				PairLook.draw_glyph(self, p, r * 0.8, icon_a, icon_b, a, b)


var main: Main
var _variant := "A"
var _step := 0
var _frames := 0
var _altar := -1


func _initialize() -> void:
	var args := ScriptArgs.parse()
	_variant = String(args.get("variant", _variant)).to_upper()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	if String(args.get("compose", "0")) == "1":
		_compose()
		quit(0)
		return
	var profile := ProfileStore.new("")
	profile.section("settings")["language"] = String(args.get("lang", "en"))
	SwordLock.grant(profile)
	profile.section("loadout")["build"] = "gun"
	ProfileStore.use_shared(profile)
	main = (load("res://src/app/main.tscn") as PackedScene).instantiate()
	root.add_child(main)


func _process(_delta: float) -> bool:
	if main == null:  # compose=1: no game booted
		return true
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
				push_error("mock_pair_cards: no landing")
				quit(1)
		2:
			if _frames == 2:  # early, so the pair's ticker line is gone by the shot
				_hold()
			elif _frames == 200:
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


func _code(id: StringName) -> int:
	var w := main.driver.world
	for k in w.item_tables.size():
		if w.item_tables[k].id == id:
			return k
	return -1


## The held elements taken as a pick would take them (BuildSlots.take), so their pair turns on.
func _hold() -> void:
	var w := main.driver.world
	for id in HELD:
		print("mock_pair_cards: take ", id, " ", BuildSlots.take(w, _code(id)))


## The altar's offer forced to the combination cards and the normal one, the hero placed by it.
func _offer() -> void:
	var w := main.driver.world
	for i in w.rewards.size():
		if w.rewards.kind[i] == RewardStore.Kind.ALTAR:
			_altar = i
			break
	var codes := PackedInt32Array()
	for id in OFFER:
		codes.append(_code(id))
	w.rewards.set_offer(_altar, codes)
	w.rewards.rolled[_altar] = 1
	w.actors.set_pos(0, w.rewards.pos(_altar) + Vector2(0.8, 0))
	print("mock_pair_cards: pair mask ", w.pair_mask, " offer ", codes)


## The altar opened as the interact press would (Rewards.interact), posed: floor 1's opening lockdown keeps its
## altars shut, and these shots only need the pick on screen.
func _open() -> void:
	var w := main.driver.world
	w.choosing = w.rewards.ids[_altar]
	if Rewards.deals(w, _altar):
		Rewards.deal(w, _altar)


## Each combination card's gem, and the HUD's pair badges, in the variant's look.
func _mark() -> void:
	var reader := main.driver.reader
	var hud: Hud = main.get_node("UI/Hud")
	var panel := hud.pick_panel()
	for k in panel.card_count():
		var card := panel.slot(k).card
		var id: StringName = OFFER[k]
		var pv := reader.pair_preview(_code(id))
		if pv.size() < 2:
			continue
		var ids := reader.pair_card_ids(pv[0])
		var other: StringName = ids[1] if ids[0] == id else ids[0]
		var old := card.find_child("RoleMark", true, false) as RoleMark
		var mark := PairMark.new(card)
		mark.variant = _variant
		mark.col_b = CardRoles.color(CardRoles.ELEMENT, other)
		mark.icon_a = id
		mark.icon_b = other
		old.get_parent().add_child(mark)
		mark.position = old.position
		mark.size = old.size
		mark.show_role(old.word, old.color)
		old.visible = false
		print("mock_pair_cards: ", id, " + ", other, " -> ", reader.pair_id(pv[0]))
	for c in hud.find_children("PairBadge*", "", true, false):
		var x := String(c.name).trim_prefix("PairBadge").to_int()
		var ids := reader.pair_card_ids(x)
		var icon := c.find_children("*", "ComboIconView", true, false)[0] as ComboIconView
		icon.self_modulate.a = 0.0
		var bm := BadgeMark.new()
		bm.variant = _variant
		bm.a = CardRoles.color(CardRoles.ELEMENT, ids[0])
		bm.b = CardRoles.color(CardRoles.ELEMENT, ids[1])
		bm.icon_a = ids[0]
		bm.icon_b = ids[1]
		icon.add_child(bm)
		print("mock_pair_cards: badge ", reader.pair_id(x), " at ", icon.get_global_rect())


func _shot() -> void:
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	var path := ProjectSettings.globalize_path(OUT + "pair_cards_%s.png" % _variant)
	img.save_png(path)
	print("mock_pair_cards: shot ", path)


## Floor 1's one-off banners (the achievement toast, the first-run tips, the opening lockdown's counter, the ticker)
## hidden, so the shot shows the screen being judged.
## the shot shows the screen being judged.
func _quiet() -> void:
	main.toast.visible = false
	main.hints.visible = false
	(main.get_node("UI/Hud") as Hud).lockdown_hud.modulate.a = 0.0
	# The pair's ticker line (its old overlapped icons) lingers over the altar's title; the badge shows the look.
	(main.get_node("UI/Hud") as Hud).notices.visible = false


## The three shots side by side, each at a third of its size.
func _compose() -> void:
	var w := 640
	var h := 360
	var out := Image.create(w * 3 + 8, h, false, Image.FORMAT_RGB8)
	out.fill(Color(0.05, 0.05, 0.08))
	for k in 3:
		var v: String = ["A", "B", "C"][k]
		var img := Image.load_from_file(
			ProjectSettings.globalize_path(OUT + "pair_cards_%s.png" % v)
		)
		if img == null:
			push_error("mock_pair_cards: no shot %s" % v)
			continue
		img.resize(w, h, Image.INTERPOLATE_LANCZOS)
		img.convert(Image.FORMAT_RGB8)
		out.blit_rect(img, Rect2i(0, 0, w, h), Vector2i(k * (w + 4), 0))
	var path := ProjectSettings.globalize_path(OUT + "pair_cards_ABC.png")
	out.save_png(path)
	print("mock_pair_cards: ", path)
