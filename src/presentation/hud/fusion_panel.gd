class_name FusionPanel
extends ModalPanel
## Local recipe browsing, two individually chosen cards and a final, explicit confirmation.
## No preview command ever reaches the simulation. Back removes one selection at a time.

const BOOK := preload("res://src/presentation/hud/fusion_book.gd")
const NONE := &""

var codex: CodexStore
var _book := BOOK.new()
var _rows: Array[Dictionary] = []
var _first := NONE
var _side := 0
var _confirm := false


func _init() -> void:
	name = "FusionPanel"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dim := ColorRect.new()
	_add_dim(dim, 0.8)
	dim.color = Color(AstralChrome.INK, 0.81)
	add_child(_book)
	_book.gui_input.connect(_mouse)
	visible = false


func sync(reader: WorldReader) -> void:
	if _closed(reader.fusion_open()) or _open:
		return
	_rows = reader.fusion_recipes()
	for row in _rows:
		if codex == null or not codex.knows_fusion(row.id):
			row.id = NONE
			row.name_key = &"FUSION_UNKNOWN"
			row.desc_key = &"FUSION_DISCOVERY"
			row.gain_key = NONE
	_open = true
	_sent = false
	visible = true
	_focus = 0
	_first = NONE
	_confirm = false
	_side = 0
	_book.load_book(_rows)
	_refresh()


func _refresh() -> void:
	_book.select(_focus, _side, _first, _confirm)


func _on_closed() -> void:
	_rows.clear()
	_book.close_book()


func _input(event: InputEvent) -> void:
	if not _open or not input_enabled or _sent:
		return
	var d := PanelInput.decode(event, 9, PanelInput.Echo.ARROWS)
	match d.kind:
		PanelInput.Kind.DIGIT:
			_focus_row(_book.first_row + d.digit, _side)
		PanelInput.Kind.CONFIRM:
			_take()
		PanelInput.Kind.CANCEL:
			_back()
		PanelInput.Kind.STEP:
			_navigate(d.step)
		PanelInput.Kind.SWALLOW:
			pass
		PanelInput.Kind.KEY:
			if d.code != KEY_0:
				return
			_focus_row(_book.first_row + 9, _side)
		_:
			return
	get_viewport().set_input_as_handled()


func _navigate(step: Vector2i) -> void:
	if _confirm:
		return
	if step.x != 0:
		if _first == NONE:
			_side = 1 if step.x > 0 else 0
			_refresh()
		return
	for n in range(1, _rows.size() + 1):
		var k := posmod(_focus + n * step.y, _rows.size())
		if _focus_row(k, _side):
			break


func _focus_row(k: int, side: int) -> bool:
	if _confirm or k < 0 or k >= _rows.size():
		return false
	var row := _rows[k]
	if _first != NONE:
		if row.primary.id != _first and row.secondary.id != _first:
			return false
		side = 1 if row.primary.id == _first else 0
	if _focus != k or _side != side:
		_focus = k
		_side = side
		_refresh()
	return true


func _take() -> void:
	if _rows.is_empty():
		return
	var row := _rows[_focus]
	if _confirm:
		_send(InputFrame.PICK_FUSION_BASE + int(row.recipe))
	elif _first == NONE:
		var card: Dictionary = row.primary if _side == 0 else row.secondary
		if not card.held:
			return
		_first = card.id
		_side = 1 - _side
		_refresh()
	elif row.reason == NONE:
		_confirm = true
		_refresh()


func _back() -> void:
	if _confirm:
		_confirm = false
	elif _first != NONE:
		_first = NONE
		_side = 1 - _side
	else:
		_send(InputFrame.PICK_CANCEL)
		return
	_refresh()


func _mouse(event: InputEvent) -> void:
	if not _open or not input_enabled or _sent:
		return
	var click: bool = event is InputEventMouseButton and event.pressed
	if not click and not event is InputEventMouseMotion:
		return
	var p: Vector2 = event.position
	if click and _button(event.button_index, p):
		return
	_book.hover(p)
	if _confirm or not BOOK.LIST.has_point(p):
		return
	var k := _book.first_row + int((p.y - BOOK.LIST.position.y) / BOOK.PITCH)
	var side := 0 if p.x < BOOK.LIST.get_center().x else 1
	if _focus_row(k, side) and click and side == _side:
		_take()


## Leave a left click on an ingredient for the same row focus path as a hover.
func _button(button: int, p: Vector2) -> bool:
	match button:
		MOUSE_BUTTON_RIGHT:
			_back()
		MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
			_navigate(Vector2i.UP if button == MOUSE_BUTTON_WHEEL_UP else Vector2i.DOWN)
		MOUSE_BUTTON_LEFT:
			if _book.back_rect().has_point(p):
				_back()
			elif BOOK.ACTION.has_point(p):
				_take()
			else:
				return false
	return true
