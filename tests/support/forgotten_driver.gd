extends RefCounted
## Repeatable campaign input for timing, input coverage and the rendered review.
## Grant fixtures use compiled content. Fighting uses only ordinary InputFrames.

const Lab := preload("forgotten_lab.gd")
const LOADOUTS := {
	&"gun": [&"ember_core", &"gun_twin", &"split_shot"],
	&"blade": [&"ember_core", &"split_wave", &"storm_core"],
	&"summoner": [&"summoner_06", &"summoner_10", &"summoner_12"],
	&"engineer": [&"engineer_17", &"engineer_07", &"engineer_13"],
}
const EXTREME := [&"gun_void", &"gun_twin", &"split_shot", &"ember_core"]


static func equip(w: World, style: StringName) -> void:
	if style == &"base":
		return
	var z := w.forgotten
	var cards: Array = EXTREME if style == &"extreme" else LOADOUTS[z.hero]
	for idx in cards.size():
		if style == &"ordinary" and idx > 0:
			break
		var code := FusionRecipes.code(w, cards[idx])
		assert(code >= 0)
		w.add_item(code)
		if style in [&"strong", &"extreme"]:
			CardLevels.set_level(w, code, 5)
	if w.has_method("refresh_forms"):
		w.call("refresh_forms", true)


static func frame(w: World, time: int) -> InputFrame:
	var z := w.forgotten
	var i := w.actors.index_of(z.actor_id)
	if i < 1:
		return InputFrame.new()
	var p := w.player_pos()
	var delta := w.actors.pos(i) - p
	var aim := Kin.angle_of(delta)
	var reach := Kin.length(delta)
	var direct := Kin.dir(aim)
	var side := Vector2(-direct.y, direct.x)
	var wanted := 1.3 if z.hero == &"blade" else 3.35
	var radial := clampf((reach - wanted) * 1.55, -0.65, 1.0)
	var strafe := 0.3 if z.hero == &"blade" else 0.72
	if z.age >= ForgottenDuel.TELL - 17 and z.move != ForgottenState.Move.REST:
		strafe = 1.0
	var motion := direct * radial + side * strafe
	var edge := w.floor_layout.rooms[z.room].grow(-1.0)
	if not edge.has_point(p + motion):
		motion += (edge.get_center() - p).normalized() * 0.92
	var held := InputFrame.PRIMARY
	var pressed := InputFrame.PRIMARY if time % 6 == 0 else 0
	if z.hero == &"gun":
		held = InputFrame.SHOOT
		pressed = 0
	if z.hero == &"engineer":
		pressed = InputFrame.PRIMARY if time % 32 == 0 else 0
		held = pressed
	if z.hero == &"summoner" and time % 245 == 210:
		pressed |= InputFrame.INTERACT
	if time % 480 == 155:
		pressed |= InputFrame.SKILL
	return InputFrame.make(
		Vector2i((motion.limit_length() * 127).round()), aim, roundi(reach * 100), held, pressed
	)
