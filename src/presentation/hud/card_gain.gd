class_name CardGain
extends RefCounted
## v0.8.0 N8 (owner O62: "below, what gets better, with the old value and the new one … the upgrade numbers count up
## from the old value"): the line under a reward card's icon. Its numbers are the sim's own forecast
## (WorldReader.card_forecast: the same steps the take runs), so the card says what you get:
## - a stat card: "100% → 112%" (per mille as percent), max HP "100 → 110 HP";
## - an ability or a wand card: "Level 2 → 3", or "New · Level 1" for one not held;
## - an attack-speed card past the rate curve's top (loop 2 on; its rate gain is 0): the damage it gives instead,
##   "+5% damage (attack speed past its top)" (v0.10.5 W3-P10n; the forecast's dmg_old, dmg_new);
## - any other card: no line.
## While a card is hovered or focused its new number counts up from the old one (value_at; COUNT_S); under reduced
## motion it shows the new number at once. Presentation only (EI-07).

const COUNT_S := 0.45


## The gain has a line to show.
static func shows(gain: Dictionary) -> bool:
	return int(gain.get("kind", WorldReader.GAIN_NONE)) != WorldReader.GAIN_NONE


## The new number `t` (0..1) of the way through the count-up: the old value at 0, the forecast's new value at 1
## (eased, rounded toward the old one so it never overshoots).
static func value_at(gain: Dictionary, t: float) -> int:
	var a := int(gain.get("old", 0))
	var b := int(gain.get("new", 0))
	if t >= 1.0:
		return b
	var e := 1.0 - pow(1.0 - clampf(t, 0.0, 1.0), 2.0)
	return a + int((b - a) * e)


## The line, translated through `ci`, with the new number at `value` (value_at).
static func text(ci: Object, gain: Dictionary, value: int) -> String:
	var old := int(gain.get("old", 0))
	if gain.has("per_event"):
		return ci.tr("STARBOUND_CAP") % [percent(ci, old), percent(ci, value)]
	if int(gain.get("starbound", -1)) == WorldReader.STARBOUND_ARC_JUMP:
		return ci.tr("STARBOUND_JUMPS") % [old, value]
	match int(gain.get("kind", WorldReader.GAIN_NONE)):
		WorldReader.GAIN_LEVEL:
			if old <= 0:
				return ci.tr("UI_GAIN_LEVEL_NEW") % maxi(value, 1)
			return ci.tr("UI_GAIN_LEVEL") % [old, value]
		WorldReader.GAIN_HP:
			return ci.tr("UI_GAIN_HP") % [old, value]
		WorldReader.GAIN_PERMILLE:
			if gives_damage(gain):
				return ci.tr("UI_GAIN_HASTE_DAMAGE") % local_percent(damage_gain(gain))
			return ci.tr("UI_GAIN_ARROW") % [percent(ci, old), percent(ci, value)]
	return ""


## The full line (the forecast's new value).
static func final_text(ci: Object, gain: Dictionary) -> String:
	return text(ci, gain, int(gain.get("new", 0)))


static func percent(ci: Object, permille: int) -> String:
	return ci.tr("UI_GAIN_PERCENT") % local_percent(permille)


static func local_percent(permille: int) -> String:
	var p := GambleIcons.percent(permille)
	return p.replace(".", ",") if TranslationServer.get_locale().begins_with("es") else p


## An attack-speed card whose rate no longer rises (past the curve's top) but whose damage does.
static func gives_damage(gain: Dictionary) -> bool:
	return (
		gain.has("dmg_new")
		and int(gain.get("new", 0)) <= int(gain.get("old", 0))
		and int(gain["dmg_new"]) > int(gain.get("dmg_old", 0))
	)


## The damage that card gives, per mille (the bucket's new - old).
static func damage_gain(gain: Dictionary) -> int:
	return int(gain.get("dmg_new", 0)) - int(gain.get("dmg_old", 0))


## Use the same split on cards, the pause summary and the Build page. A chance of 150%
## means all direct hits crit and half of those hits deal the double multiplier.
static func critical(ci: Object, stats: Dictionary, compact := false) -> String:
	var first: String = (
		ci.tr("UI_COMBAT_CRIT") % [percent(ci, int(stats["hits"])), multiplier(int(stats["mult"]))]
	)
	var second: String = (
		ci.tr("UI_COMBAT_DOUBLE")
		% [percent(ci, int(stats["double"])), multiplier(int(stats["double_mult"]))]
	)
	return first + ("\n" if compact else "   ·   ") + second


static func seconds(ticks: int) -> String:
	var time := String.num(ticks / 60.0, 2)
	return time.replace(".", ",") if TranslationServer.get_locale().begins_with("es") else time


static func ability_face(ci: Object, face: Dictionary) -> void:
	var gain: Dictionary = face["gain"]
	if not gain.has("detail"):
		return
	var args: Array = gain["args"].duplicate()
	if gain.has("cooldown"):
		args.append(seconds(int(gain["cooldown"])))
	face["form_line"] = ci.tr(gain["detail"]) % args
	face["form_color"] = AstralCardArt.ACCENT


static func multiplier(permille: int) -> String:
	var factor := String.num(permille / 1000.0, 3)
	return (
		"×"
		+ (factor.replace(".", ",") if TranslationServer.get_locale().begins_with("es") else factor)
	)


static func combat(ci: Object, stats: Dictionary) -> String:
	return (
		critical(ci, stats) + "   ·   " + ci.tr("UI_COMBAT_RATE") % multiplier(int(stats["rate"]))
	)


static func wand_face(ci: Object, face: Dictionary) -> void:
	var gain: Dictionary = face["gain"]
	if not gain.has("detail"):
		return
	var args := []
	if gain.has("shot_limit"):
		args.append(int(gain["shot_limit"]))
	if gain.has("count"):
		args.append(int(gain["count"]))
	for bp: int in gain.get("percent_bp", []):
		var number := str(bp / 100) if bp % 100 == 0 else String.num(bp / 100.0, 2)
		if TranslationServer.get_locale().begins_with("es"):
			number = number.replace(".", ",")
		# Keep the Spanish percent sign with its number when a line wraps.
		var size: String = ci.tr("UI_GAIN_PERCENT") % number
		args.append(size.replace(" ", "\u00a0"))
	if gain.has("share"):
		args.append(percent(ci, int(gain["share"])))
	for factor: int in gain.get("factors", []):
		args.append(multiplier(factor))
	var line: String = ci.tr(gain["detail"]) % args
	if gain.has("extra"):
		var bonus: Variant = gain.get("bonus", 0)
		if gain.has("recovery"):
			bonus = seconds(int(gain["recovery"]))
		if gain.has("bonus_pct"):
			bonus = percent(ci, int(gain["bonus_pct"]))
		line += "\n" + ci.tr(gain["extra"]) % bonus
	face["form_line"] = line
	if not face.has("form_color"):
		face["form_color"] = AstralCardArt.ACCENT


static func stat_face(ci: Object, face: Dictionary) -> void:
	var gain: Dictionary = face["gain"]
	if gain.has("crit"):
		face["form_line"] = critical(ci, gain["crit"], true)
	elif gain.has("heal"):
		face["form_line"] = ci.tr("UI_GAIN_HEAL") % int(gain["heal"])
	elif gives_damage(gain):
		face["sentence"] = ci.tr("UI_GAIN_CONVERSION")
	elif damage_gain(gain) > 0:
		face["form_line"] = ci.tr("UI_GAIN_HASTE_DAMAGE") % GambleIcons.percent(damage_gain(gain))
	else:
		return
	face["form_color"] = AstralCardArt.ACCENT
