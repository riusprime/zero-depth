extends SceneTree
## The bottom-right HUD column of a full build: stat cards, items, abilities and a spell, one shot (hud.png).
## Needs a renderer (run off screen):
##   godot --path . --position -10000,-10000 --resolution 1600x900 -s scripts/shots/corner_stack.gd
## SHOT HELPER (labelled): the cards are added to the sim directly (earning them is the pick's subject).
## Writes hud.png and pause.png to build/shots/v0125_corner_stack/.

const OUT := "res://build/shots/v0125_corner_stack/"

var _main: Main
var _frame := 0
var _at := 0


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	Main.fixed_seed = Main.STAGE_SEED
	Main.quick_start = true  # the run starts from the build screen, as the e2e tests do
	ProfileStore.use_shared(ProfileStore.new(""))
	SwordLock.grant(ProfileStore.shared())
	RunSaveStore.use_shared(RunSaveStore.new(""))
	_main = (load("res://src/app/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame in [20, 60]:
		_key(KEY_ENTER, true)
	if _frame in [21, 61]:
		_key(KEY_ENTER, false)
	if _main.driver != null and _at == 0 and not _main.driver.reader.arriving():
		var w := _main.driver.world
		for s: int in [
			Stats.Stat.DAMAGE, Stats.Stat.DAMAGE, Stats.Stat.DAMAGE, Stats.Stat.CRIT_CHANCE
		]:
			Stats.add_card(w, s, 0)
		for s: int in [Stats.Stat.ATTACK_SPEED, Stats.Stat.MAX_HP, Stats.Stat.MOVE]:
			Stats.add_card(w, s, 1)
		for id: StringName in [
			&"frost_core",
			&"ember_core",
			&"storm_core",
			&"heat_sink",
			&"swift_feet",
			&"momentum",
			&"counter",
			&"flurry",
			&"whirl",
			&"wide_arc",
			&"thorn_mantle",
			&"vampiric_core"
		]:
			w.add_item(AttackScenario.item_index(w.item_tables, id))
		Offers.apply(w, Offers.spell_code(Spells.FROST_NOVA))
		for s: int in [Stats.Stat.AREA, Stats.Stat.REGEN, Stats.Stat.ARMOUR, Stats.Stat.COOLDOWNS]:
			Stats.add_card(w, s, 2)
		_at = _frame
	if _at > 0 and _frame == _at + 40:
		_grab("hud")
		quit(0)
	if _frame > 8000:
		quit(1)
	return false


func _grab(shot: String) -> void:
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	img.save_png(OUT + shot + ".png")
	print("stat_cards: ", OUT + shot + ".png")


func _key(code: Key, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = pressed
	Input.parse_input_event(ev)
