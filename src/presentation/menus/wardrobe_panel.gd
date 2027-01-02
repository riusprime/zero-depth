class_name WardrobePanel
extends MenuPanel
## The hub Wardrobe's panel, a character select. Two choices, picked apart: the robe and the rune affinity, each a
## cycler (left / right; keyboard, mouse and pad through the focus, as every menu), a line on the affinity's gain and
## its trade-off, and Back. Beside the list the hero stands large (RobePreview), wearing the robe the player has moved
## to: moving through the robes only previews them; pressing the robe (Enter, pad A, a click on its middle) equips the
## one shown, and the hub's hero wears it at once (HubSession). Every robe previews; only an owned one equips (the
## application decides: Wardrobe.showcase). A robe not owned shows a padlock under the hero and its shop note; an epic
## one not owned yet is listed as "???" (Wardrobe.HIDDEN_NAME) and previews as a black silhouette. The affinity is
## free, changes any time here and is worn at once; the run locks it when it starts.

signal picked(robe: StringName, affinity: StringName)
signal back_pressed

## Where the stage sits: right of the list, centred on the screen's height.
const STAGE := Rect2(-20, -430, 600, 800)

var robe_cycler: LockCycler
var equip_button: Button
var affinity_cycler: OptionCycler
var preview: RobePreview
var desc: Label
var lock_note: Label
## The robe worn (an owned one) and the affinity picked.
var worn_robe := &""
var affinity := &""
## The hero's look for a robe id and an affinity id (a Wardrobe.look; HubSession sets it). Unset: the preview keeps
## Cream.
var look_of: Callable
var _robes: Array = []
var _shows: Array = []
var _affinities: Array = []


## `shows` holds a Wardrobe.showcase for each robe of `robes` (same order).
func _init(
	robes: Array, shows: Array, current_robe: StringName, affinities: Array, current_aff: StringName
) -> void:
	super()
	name = "WardrobePanel"
	_robes = robes
	_shows = shows
	_affinities = affinities
	worn_robe = current_robe
	affinity = current_aff
	add_backdrop()
	preview = RobePreview.new()
	preview.set_anchors_preset(Control.PRESET_CENTER)
	preview.offset_left = STAGE.position.x
	preview.offset_top = STAGE.position.y
	preview.offset_right = STAGE.end.x
	preview.offset_bottom = STAGE.end.y
	add_child(preview)
	add_title("HUB_WARDROBE").name = "Title"
	var ids: Array = []
	var keys: Array = []
	var equip: Array[bool] = []
	for i in robes.size():
		var r: RobeDefinition = robes[i]
		var s: Dictionary = _show_of(i)
		ids.append(String(r.id))
		keys.append(String(s["name"]))
		equip.append(bool(s["equip"]))
	robe_cycler = LockCycler.new(ids, keys, String(current_robe), equip)
	robe_cycler.name = "Robe"
	robe_cycler.astral = true  # Astral's chevrons and hairline (OptionCycler)
	robe_cycler.custom_minimum_size = Vector2(300, 40)
	robe_cycler.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	robe_cycler.changed.connect(_on_robe)
	robe_cycler.confirmed.connect(equip_focused)
	_row("WARDROBE_ROBE", robe_cycler)
	lock_note = Label.new()
	lock_note.name = "LockNote"
	lock_note.text = "WARDROBE_LOCKED_NOTE"
	AstralMenu.body(lock_note, AstralMenu.NOTE_SIZE, AstralCardArt.DIM)
	lock_note.visible = false
	box.add_child(lock_note)
	var aids: Array = []
	var akeys: Array = []
	for a: AffinityDefinition in affinities:
		aids.append(String(a.id))
		akeys.append(String(a.name_key))
	affinity_cycler = OptionCycler.new(aids, akeys, String(current_aff))
	affinity_cycler.name = "Affinity"
	affinity_cycler.astral = true  # Astral's chevrons and hairline (OptionCycler), as in Options
	affinity_cycler.custom_minimum_size = Vector2(300, 40)
	affinity_cycler.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	affinity_cycler.changed.connect(_on_affinity)
	_row("WARDROBE_AFFINITY", affinity_cycler)
	desc = Label.new()
	desc.name = "Desc"
	desc.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size = Vector2(AstralMenu.LIST_W + 120, 96)
	AstralMenu.body(desc, AstralMenu.BODY_SIZE, AstralCardArt.TEXT)
	box.add_child(desc)
	equip_button = add_button("WARDROBE_EQUIP", equip_focused)
	equip_button.name = "Equip"
	add_button("UI_BACK", func() -> void: back_pressed.emit()).name = "Back"
	add_hint("UI_MENU_HINT")
	_show_desc()


func _ready() -> void:
	refresh_preview()


func _row(label_key: String, c: Control) -> void:
	var row := AstralMenu.field_row(box, label_key, 170.0)
	row.add_child(c)
	AstralMenu.light(row, c)


func focus_first() -> void:
	robe_cycler.grab_focus()


## The focused robe's showcase (Wardrobe.showcase).
func focused_show() -> Dictionary:
	return _show_of(robe_cycler.index)


func _show_of(i: int) -> Dictionary:
	if i >= 0 and i < _shows.size():
		return _shows[i]
	return {"equip": true, "silhouette": false, "name": _robes[i].name_key}


## Moving through the robes previews the focused one; nothing is worn until it is confirmed.
func _on_robe(id: String) -> void:
	lock_note.visible = not robe_cycler.is_unlocked()
	lock_note.text = _note_for(id)
	refresh_preview()


## Equips the focused robe when it is owned; a robe not owned is only previewed (its padlock flashes).
func equip_focused() -> void:
	if not robe_cycler.is_unlocked():
		preview.deny()
		return
	worn_robe = StringName(robe_cycler.value())
	picked.emit(worn_robe, affinity)
	refresh_preview()


## The stage shows the focused robe with the picked affinity, dark for a locked epic robe, and its equip slot.
func refresh_preview() -> void:
	if preview == null or robe_cycler == null:
		return
	var id := StringName(robe_cycler.value())
	var look: Dictionary = look_of.call(id, affinity) if look_of.is_valid() else {}
	var s := focused_show()
	var slot := RobePreview.Slot.WORN
	if not bool(s["equip"]):
		slot = RobePreview.Slot.LOCKED
	elif id != worn_robe:
		slot = RobePreview.Slot.OPEN
	equip_button.text = "WARDROBE_EQUIPPED" if slot == RobePreview.Slot.WORN else "WARDROBE_EQUIP"
	equip_button.disabled = slot != RobePreview.Slot.OPEN
	if equip_button.disabled and equip_button.has_focus():
		robe_cycler.grab_focus()
	_show_desc()
	preview.show_robe(look, bool(s["silhouette"]), slot)


## The note under a locked robe: its own hint (the Runic robe is earned, not bought) or the shop's.
func _note_for(id: String) -> String:
	for r: RobeDefinition in _robes:
		if String(r.id) == id and not String(r.unlock_hint_key).is_empty():
			return String(r.unlock_hint_key)
	return "WARDROBE_LOCKED_NOTE"


func _on_affinity(id: String) -> void:
	affinity = StringName(id)
	_show_desc()
	picked.emit(worn_robe, affinity)
	refresh_preview()


func _show_desc() -> void:
	for a: AffinityDefinition in _affinities:
		if a.id == affinity:
			desc.text = "%s\n%s" % [tr(a.desc_key), tr(a.cost_key)]
			if robe_cycler.value() == "trinity" and robe_cycler.is_unlocked():
				desc.text += "\n" + tr("ROBE_TRINITY_POWER")
			return
	desc.text = ""


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and desc != null:
		_show_desc()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		back_pressed.emit()


## The robe cycler: an OptionCycler whose left / right only move the focus through the robes and whose press
## (Enter, pad A, a click on its middle; a click on either chevron's side steps) asks to equip the one shown. A robe
## not owned is drawn dimmed.
class LockCycler:
	extends OptionCycler

	signal confirmed

	var unlocked: Array[bool] = []

	func _init(p_values: Array, p_keys: Array, current: String, p_unlocked: Array[bool]) -> void:
		unlocked = p_unlocked
		super(p_values, p_keys, current)

	func is_unlocked() -> bool:
		return index >= unlocked.size() or unlocked[index]

	func _gui_input(event: InputEvent) -> void:
		if event.is_action_pressed(&"ui_accept"):
			confirmed.emit()
			accept_event()
			return
		var mb := event as InputEventMouseButton
		if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			var third := (size.x - VALUE_W) / 3.0
			if mb.position.x < third:
				step(-1)
			elif mb.position.x > third * 2.0:
				step(1)
			else:
				confirmed.emit()
			accept_event()
			return
		super(event)

	func _show() -> void:
		super()
		self_modulate.a = 1.0 if is_unlocked() else 0.55
