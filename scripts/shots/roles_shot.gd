extends SceneTree
## The card roles as built (CardRoles, RoleMark): the run's real 3-card pick at an altar, the offer forced to a set of
## cards so each role shows. A tool, not a test. Needs a renderer (off screen):
##   godot --path . --position -10000,-10000 --resolution 1920x1080 -s scripts/shots/roles_shot.gd -- lang=en cards=1
## `cards=1` offers a Form, a Trait and a Boost; `cards=2` a Volley, an Element (fire) and a Boost.
## Writes build/shots/v0125_roles/pick_<lang>_<cards>.png.

const OUT := "res://build/shots/v0125_roles/"
const LAND_MAX := 1200
## Frames from E to the shot (the deal and the flip done, the first card focused).
const PICK_WAIT := 320
## Each offer: [kind ("item" or "stat"), id, (stat) rarity].
const CARD_SETS := {
	"1": [["item", &"gun_laser"], ["item", &"gun_homing"], ["stat", &"attack_speed", 1]],
	"2": [["item", &"gun_twin"], ["item", &"ember_core"], ["stat", &"damage", 0]],
}

var main: Main
var _lang := "en"
var _set := "1"
var _step := 0
var _frames := 0
var _altar := -1


func _initialize() -> void:
	var args := ScriptArgs.parse()
	_lang = args.get("lang", _lang)
	_set = String(args.get("cards", _set))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var profile := ProfileStore.new("")
	profile.section("settings")["language"] = _lang
	SwordLock.grant(profile)
	profile.section("loadout")["build"] = "gun"
	ProfileStore.use_shared(profile)
	main = (load("res://src/app/main.tscn") as PackedScene).instantiate()
	root.add_child(main)


func _process(_delta: float) -> bool:
	_frames += 1
	if main.driver != null:
		main.driver.world.actors.invuln[0] = 1 << 24  # shot setup: the hero can't be hurt
		_quiet()
	match _step:
		0:
			if _frames == 3:
				main.start_stage()
				_next()
		1:
			if main.driver != null and not main.driver.reader.arriving() and _frames > 30:
				_next()
			elif _frames > LAND_MAX:
				push_error("roles_shot: no landing")
				quit(1)
		2:
			if _frames == 200:
				_offer()
			elif _frames == 206:
				_open()
			elif _frames == 206 + PICK_WAIT:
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


## The altar opened as the interact press would (Rewards.interact), posed: floor 1's opening lockdown keeps its
## altars shut, and this shot only needs the pick on screen.
func _open() -> void:
	var w := main.driver.world
	w.choosing = w.rewards.ids[_altar]
	if Rewards.deals(w, _altar):
		Rewards.deal(w, _altar)


func _shot() -> void:
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	var path := ProjectSettings.globalize_path(OUT + "pick_%s_%s.png" % [_lang, _set])
	img.save_png(path)
	print("roles_shot: shot ", path)


## Floor 1's one-off banners hidden, so the shot shows the screen being judged.
func _quiet() -> void:
	main.toast.visible = false
	main.hints.visible = false
	(main.get_node("UI/Hud") as Hud).lockdown_hud.modulate.a = 0.0
