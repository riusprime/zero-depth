extends RefCounted
## An independent Continue slot for the Hall's Challenges. The campaign saver
## stays parked until we leave a challenge, including on death and restart.
const Book := preload("challenge_book.gd")
const Screen := preload("res://src/presentation/menus/challenge_menu.gd")

var active := &""
var _regular: RunSaver
var _challenge: RunSaver


func slot(campaign: RunSaver) -> RunSaver:
	if _challenge == null:
		var path := campaign.store.path
		if not path.is_empty():
			path = path.get_basename() + ".challenge.save"
		_challenge = RunSaver.new(RunSaveStore.new(path))
	return _challenge


func leave(main: Main) -> void:
	if _regular != null:
		main.saves = _regular
		_regular = null
	active = &""


func open(main: Main) -> void:
	var unlocked := Book.earned(main.profile)
	var done: Array[StringName] = []
	var saved := &""
	var floor_index := 0
	var notice := ""
	if unlocked:
		for id in Book.IDS:
			if Book.completed(main.profile, id):
				done.append(id)
		var payload := slot(main.saves).usable()
		if not payload.is_empty():
			saved = StringName(payload["run"].get("challenge_id", ""))
			floor_index = int(payload["run"]["floor_index"])
		notice = _challenge.take_refused()
	var menu := Screen.new(Book.IDS, unlocked, done, saved, floor_index, notice)
	menu.back_pressed.connect(main._close_station)
	menu.start_pressed.connect(_pick.bind(main))
	menu.resume_pressed.connect(_resume.bind(main))
	main._set_menu(menu)


func _pick(id: StringName, main: Main) -> void:
	if not Book.IDS.has(id) or not Book.earned(main.profile):
		return
	Main.CharacterFlow.pick(main, id)


func enter(id: StringName, main: Main) -> void:
	_regular = main.saves
	main.saves = slot(_regular)
	active = id


func _resume(id: StringName, main: Main) -> void:
	if main.loads.busy() or not Book.IDS.has(id) or not Book.earned(main.profile):
		return
	enter(id, main)
	main.loads.behind(main.get_tree(), main.ui, main._covered_continue, Main.FADE_SECONDS)


static func record(main: Main) -> void:
	if not Book.record_win(main.profile, main.run, main.driver.world):
		return
	var id := main.run.challenge_id
	if main.toast == null:
		return
	var completed := id != &""
	main.toast.push(
		{
			"id": id if completed else &"challenges",
			"glyph": &"ascend",
			"header_key": &"CHALLENGE_WON" if completed else &"UI_UNLOCK_TOAST",
			"name_key":
			StringName("CHALLENGE_" + String(id).to_upper()) if completed else &"CHALLENGE_TITLE",
			"desc_key":
			(
				StringName("CHALLENGE_REWARD_" + String(id).to_upper())
				if completed
				else &"CHALLENGE_AVAILABLE"
			)
		}
	)
