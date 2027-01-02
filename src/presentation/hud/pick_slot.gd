class_name PickSlot
extends VBoxContainer
## One card of the 3-card pick and of the shop's stock (a carved stone tablet, StoneCard, in
## place of v0.5.5 A4's crystal frames). The card wears its family's colour (CardFrames; a cursed offer the curse
## violet, an epic card the epic gold) on its title and inlay groove, its element's colour on the icon's inlay ring,
## the rarity on the carved gem and the rarity words. A cursed offer shows its drawback beside the benefit.
## The rarity also reads as the ember glow under the tablet (and a gold rim on epic and legendary). The
## focused card lifts, its glow grows and its lower edge lights up. A mouse click or hover reports itself; the panel
## decides what happens.
## v0.9.0 AS; AS2 (G2 AS = B, "ribbon + pips"): a Form, Pattern, Secondary or Element card names its
## slot in its rarity line ("Pattern · Modifier · Rare", PickPanel.slot_face) and, when that slot is full, wears a
## ribbon across it (StoneCard.show_ribbon): "Replaces Twin", which burns away when this card is picked
## (burn_replaced, the pick panel's outro), or "Choose one to replace" (a full Secondary or Element slot: the Swap).
## The card is an Astral card (StoneCard.astral: the owner's carved frame and painted icon).

signal clicked(slot: int)
signal hovered(slot: int)

const COMMON := Color("#9AA4B2")
## Rare is blue (was the amber #F0B840, too close to the
## legendary gold); the tier's word is always on the card too, so no tier reads by colour alone.
const RARE := Color("#4AA8F0")
## An epic stat card, and an ability card (the hero's cyan).
const EPIC := Color("#C77DFF")
const ABILITY := Color("#2BC4E2")
## A legendary card (the boss's tier): bright gold.
const LEGENDARY := Color("#FFD84A")
## The mark's colour by tier: common, rare, epic, ability, legendary (CardFrames.LEGENDARY_TIER).
const TIERS: Array[Color] = [COMMON, RARE, EPIC, ABILITY, LEGENDARY]
## Frame pixels → screen pixels in the 3-card pick (1080p layout); the shop passes its own.
const PICK_SCALE := 1.2

var index := 0
var card: StoneCard
var focused := false
var rare := false
## 0 common, 1 rare, 2 epic, 3 an ability card, 4 a legendary card (TIERS).
var tier := 0
var _face := {}
## The ribbon's burn (the replaced card burning).
var _old_burn: ShaderMaterial


func _init(p_index: int, p_scale: float = PICK_SCALE) -> void:
	index = p_index
	name = "PickSlot%d" % (p_index + 1)
	mouse_filter = Control.MOUSE_FILTER_STOP
	card = StoneCard.new(p_scale, true)  # The Astral card (the owner's frame and icon)
	add_child(card)
	gui_input.connect(_on_gui_input)
	mouse_entered.connect(func() -> void: hovered.emit(index))
	_apply()


## Shows item `id` (already-translated title and sentence) with its rarity (a mod card; shot scripts).
func show_item(
	id: StringName, title: String, sentence: String, c: Color, p_rare: bool, rarity_text: String
) -> void:
	show_card(
		{
			"id": id,
			"title": title,
			"sentence": sentence,
			"color": c,
			"tier": 1 if p_rare else 0,
			"tier_text": rarity_text,
		}
	)


## Shows any card's face (PickPanel.card_face: id, title, sentence, color, tier, tier_text, and since
## v0.5.5 type).
func show_card(face: Dictionary) -> void:
	_face = face
	tier = int(face["tier"])
	rare = tier == 1
	_render()


func curse_text() -> String:
	return card.curse_text()


## The card's family (CardFrames.family) and its colour id (CardFrames.frame_of).
func family() -> StringName:
	return card.family


func colour_id() -> StringName:
	return card.colour_id


## The shown card's type (WorldReader.CARD_*; -1 for a face without one).
func face_type() -> int:
	return int(_face.get("type", -1))


func set_focused(on: bool) -> void:
	focused = on
	_apply()


## The rarity's colour: the gem's colour and the rarity words'.
func rarity_color() -> Color:
	return TIERS[clampi(tier, 0, TIERS.size() - 1)]


## The card's stone tablet (StoneBox).
func panel_box() -> StoneBox:
	return card.panel_box()


func _render() -> void:
	var id: StringName = _face.get("id", &"")
	var curse: String = _face.get("curse_line", "")
	var fam := CardFrames.family(id, int(_face.get("type", -1)), tier, not curse.is_empty())
	card.show_face(
		id,
		_face.get("title", ""),
		_face.get("sentence", ""),
		fam,
		tier,
		rarity_color(),
		_face.get("tier_text", ""),
		_face.get("level_text", ""),  # The level badge
		_face.get("color", Color(0, 0, 0, 0))  # The element's colour on the inlay ring
	)
	card.show_role(_face.get("role_text", ""), _face.get("role_color", Color(0, 0, 0, 0)))
	card.show_pair(_face.get("pair_ids", []))  # The pair it would make, as its corner mark
	card.show_gain(_face.get("gain", {}))  # What gets better, old → new
	card.show_form_line(_face.get("form_line", ""), _face.get("form_color", Color.WHITE))  # v0.9.5 TX
	card.show_curse_line(curse)
	_show_slot_line()
	_apply()


## G2 AS = B: the ribbon from the face (PickPanel.slot_face): "Replaces Twin" or "Choose one to replace"
## across the card, none when the card's slot has room (its tag is in the rarity line).
func _show_slot_line() -> void:
	card.show_ribbon(_face.get("replaces_text", ""))
	burn_replaced(0.0)


## The card's slot tag ("" when none; AS2: shown in the rarity line) and the ribbon's words ("" when the
## slot has room).
func slot_text() -> String:
	return _face.get("slot_text", "") if int(_face.get("slot", 0)) != WorldReader.SLOT_NONE else ""


func replaces_text() -> String:
	return card.ribbon.text if card.ribbon.visible else ""


## 0..1 of the replaced card's burn (0: whole; 1: gone), N8's dissolve (CardFx); AS2: the
## ribbon naming it burns.
func burn_replaced(t: float) -> void:
	var r := card.ribbon
	if t <= 0.0:
		r.material = null
		_old_burn = null
		r.self_modulate.a = 1.0
		return
	if HudStyle.reduced_motion:
		r.self_modulate.a = 1.0 - t
		return
	if _old_burn == null:
		_old_burn = CardFx.burn_material()
	r.use_parent_material = false
	r.material = _old_burn
	_old_burn.set_shader_parameter("burn", t)
	_old_burn.set_shader_parameter("edge_color", AstralCardArt.GLARE)  # The glare edge
	_old_burn.set_shader_parameter("rect_pos", r.get_global_transform().origin)
	_old_burn.set_shader_parameter("rect_size", r.get_global_rect().size.max(Vector2.ONE))


## The replaced card's ribbon is burning now (tests).
func replaced_burning() -> bool:
	return _old_burn != null


func _apply() -> void:
	card.set_focused(focused)


func _on_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		clicked.emit(index)
