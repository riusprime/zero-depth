extends SceneTree
## The element pairs' medallion (PairMedallion) in the game: a Gun run holding Fire (ember_core) and Lightning
## (storm_core), so the Ignition Arc pair is on and its badge sits in the HUD's corner stack; an altar's real 3-card
## pick offers Frost (would turn on Thermal Shock) and Venom (Toxic Fumes) next to a card that makes no pair (Homing).
## Writes the whole screen and a close-up of the pick's cards and the badge. A tool, not a test; needs a renderer (off
## screen):
##   godot --path . --position -10000,-10000 --resolution 1920x1080 -s scripts/shots/pair_cards.gd
## Writes build/shots/<config/version>/pair_cards/.

const LAND_MAX := 1200
## Frames from E to the shot (the deal and the flip done, the first card focused).
const PICK_WAIT := 320
const HELD: Array[StringName] = [&"ember_core", &"storm_core"]
const OFFER: Array[StringName] = [&"frost_core", &"gun_homing", &"venom_core"]

var main: Main
var _out := ""
var _step := 0
var _frames := 0
var _altar := -1


func _initialize() -> void:
	var args := ScriptArgs.parse()
	_out = (
		"res://build/shots/%s/pair_cards/"
		% ProjectSettings.get_setting("application/config/version")
	)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out))
	var profile := ProfileStore.new("")
	profile.section("settings")["language"] = String(args.get("lang", "en"))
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
				main.start_stage()  # the profile's loadout: the Gun
				_next()
		1:
			if main.driver != null and not main.driver.reader.arriving() and _frames > 30:
				_next()
			elif _frames > LAND_MAX:
				push_error("pair_cards: no landing")
				quit(1)
		2:
			if _frames == 2:
				_hold()
			elif _frames == 200:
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
		print("pair_cards: take ", id, " ", BuildSlots.take(w, _code(id)))


## The altar's offer set to the pair cards and the plain one, the hero placed by it.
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
	_save(img, "pair_cards.png")
	var hud: Hud = main.get_node("UI/Hud")
	var panel := hud.pick_panel()
	var cards := Rect2()
	for k in panel.card_count():
		var r := panel.slot(k).card.get_global_rect()
		cards = r if k == 0 else cards.merge(r)
	_crop(img, cards.grow(12), 1.0, "pair_cards_pick_zoom.png")
	var first := panel.slot(0).card.get_global_rect()
	_crop(img, Rect2(first.position, first.size * 0.4).grow(8), 3.0, "pair_cards_corner_zoom.png")
	for c in hud.find_children("PairBadge*", "", true, false):
		_crop(img, (c as Control).get_global_rect().grow(24), 4.0, "pair_cards_badge_zoom.png")
		break


## The part of `img` in `rect` (clamped to the screen), scaled by `k`.
func _crop(img: Image, rect: Rect2, k: float, file: String) -> void:
	var r := Rect2i(rect).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	if r.size.x <= 0 or r.size.y <= 0:
		push_error("pair_cards: nothing to crop for %s" % file)
		return
	var part := img.get_region(r)
	part.resize(int(r.size.x * k), int(r.size.y * k), Image.INTERPOLATE_LANCZOS)
	_save(part, file)


func _save(img: Image, file: String) -> void:
	var path := ProjectSettings.globalize_path(_out + file)
	img.save_png(path)
	print("pair_cards: shot ", path)


## Floor 1's one-off banners (the achievement toast, the first-run tips, the opening lockdown's counter) hidden, so
## the shot shows the screen being judged.
func _quiet() -> void:
	main.toast.visible = false
	main.hints.visible = false
	(main.get_node("UI/Hud") as Hud).lockdown_hud.modulate.a = 0.0
