class_name MainMenu
extends MenuPanel
## v0.9.0 HB (owner Q27: "You will have a small menu, with options, continue and play, and the rest of the thing go
## into the hub"): Continue, Play, Options, Credits, Exit and the version label. Continue resumes the saved run (focused
## first while a run save exists; greyed out and skipped by the focus when there is none: HUB_MOCKUPS "Shared"); Play
## goes to the hub. the Credits are an item here again; the galleries moved to the master dev panel.
## The original portal and crest stay behind the Astral list. TitleArt lights the
## painting independently of the controls and uses a still frame for Reduced Motion.
signal continue_pressed
signal play_pressed
signal options_pressed
signal credits_pressed
signal quit_pressed

## The column's left edge (1920 x 1080 base; a row's marker sits inside the row).
const LEFT := 100.0
const LOGO := "res://assets/ui/menu/logo.png"
const LOGO_W := 448.0  # owner, 2026-10-26: "make it 30% smaller and move it up a bit" (640 -> 448)
const LOGO_LIFT := 24.0  # The square crest includes transparent padding below the lettering.
const BACKDROP := "res://assets/ui/menu/backdrop.png"
const TitleArt := preload("res://src/presentation/menus/title_art.gd")

var version_label := Label.new()
var backdrop: TitleArt
var _rows := 0


## `notice`: a string key said under the rows (a run save that was refused: RunSaver.REFUSED_*), "" for none.
func _init(version: String, show_continue: bool = false, notice: String = "") -> void:
	super()  # In Astral (MenuPanel)
	name = "MainMenu"
	slab.offset_left = LEFT
	box.custom_minimum_size = Vector2(LOGO_W, 0)
	_column.custom_minimum_size = box.custom_minimum_size
	var logo := _logo()
	box.add_child(logo)
	var lift := AstralMenu.LeftRule.new(LOGO_LIFT, 0.5)  # W3-O18: a fading hairline under the logo
	lift.name = "LogoLift"
	box.add_child(lift)
	var cont := add_button("UI_CONTINUE", func() -> void: continue_pressed.emit())
	cont.name = "Continue"
	cont.disabled = not show_continue
	if cont.disabled:
		cont.focus_mode = Control.FOCUS_NONE
		cont.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_button("UI_PLAY", func() -> void: play_pressed.emit()).name = "Play"
	add_button("UI_OPTIONS", func() -> void: options_pressed.emit()).name = "Options"
	add_button("MENU_CREDITS", func() -> void: credits_pressed.emit()).name = "Credits"  # v0.9.5 RS1
	add_button("UI_QUIT", func() -> void: quit_pressed.emit()).name = "Quit"
	if notice != "":
		box.add_child(_notice(notice))
	backdrop = TitleArt.new(load(BACKDROP) as Texture2D, logo)
	add_child(backdrop)
	move_child(backdrop, 0)
	add_hint("UI_MENU_HINT")
	version_label.text = version
	version_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	version_label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	version_label.position = Vector2(-140, -44)
	AstralMenu.body(version_label, AstralMenu.NOTE_SIZE, Color(AstralCardArt.DIM, 0.7))
	add_child(version_label)


## The rows are AstralButtons (drawn in code; v0.10.5 W3-O18, were StoneButtons), in the order they are added.
func add_button(key: String, on_press: Callable) -> Button:
	var b := AstralButton.new(AstralButton.Kind.ROW, AstralMenu.LIST_W - 40.0)
	_rows += 1
	b.text = key
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.pressed.connect(on_press)
	b.focus_entered.connect(_light_focus)
	box.add_child(b)
	return b


## The logo (the owner's transparent PNG, used as sent) over the column; its accessible name is the game's title.
func _logo() -> TextureRect:
	var l := TextureRect.new()
	l.name = "Logo"
	l.texture = load(LOGO) as Texture2D
	l.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	l.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	l.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	l.custom_minimum_size = Vector2(LOGO_W, LOGO_W * l.texture.get_height() / l.texture.get_width())
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.accessibility_name = tr("UI_TITLE")
	return l


## A line under the rows that says why Continue is greyed out (a run save this version refused).
func _notice(key: String) -> Label:
	var l := Label.new()
	l.name = "SaveNotice"
	l.text = key
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(LOGO_W, 0)
	AstralMenu.body(l, AstralMenu.NOTE_SIZE, Color(AstralCardArt.DIM, 0.9))
	return l


func _light_focus() -> void:
	if backdrop != null:
		backdrop.light_focus()


## The first row that can take focus (Continue only while a save exists).
func focus_first() -> void:
	for c in box.get_children():
		if c is Button and not (c as Button).disabled:
			(c as Button).grab_focus()
			return


func _process(delta: float) -> void:
	if is_visible_in_tree():
		backdrop.advance(delta)
