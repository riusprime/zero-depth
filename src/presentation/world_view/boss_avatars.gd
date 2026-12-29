class_name BossAvatars
extends RefCounted
## Which avatar draws each boss kind: ActorViews builds a boss's body with it, and ShaderWarmup builds the floor's
## bosses once behind the loading cover with it, so the body the fight shows is the one whose shaders were compiled.

## One unused body per upcoming champion. The scene owns them, so an early
## exit releases the reserve along with the rest of the arena.
var _stock: Dictionary[int, BossAvatar] = {}


func keep(host: Node3D, kind: int, body: BossAvatar = null) -> void:
	if _stock.has(kind):
		if body != null:
			body.queue_free()
		return
	if body == null:
		body = take(kind)
	elif body.get_parent() != null:
		body.get_parent().remove_child(body)
	body.hide()
	body.process_mode = Node.PROCESS_MODE_DISABLED
	# The host owns the idle model, but live actor walks must never visit it, even
	# when the last hidden draw finishes partway through a sliced floor load.
	host.add_child(body, false, Node.INTERNAL_MODE_BACK)
	_stock[kind] = body


func take(kind: int) -> BossAvatar:
	if _stock.has(kind):
		var ready: BossAvatar = _stock[kind]
		_stock.erase(kind)
		ready.get_parent().remove_child(ready)
		ready.process_mode = Node.PROCESS_MODE_INHERIT
		ready.set_process(true)
		ready.show()
		return ready
	var fresh := of_kind(kind)
	fresh.setup()
	return fresh


## A new, not yet set up avatar for boss `kind` (a WorldReader boss kind).
static func of_kind(kind: int) -> BossAvatar:
	match kind:
		WorldReader.KIND_HEART_OF_THE_ABYSS:
			return preload("abyss/heart_avatar.gd").new()
		WorldReader.KIND_GRAFTHEART, WorldReader.KIND_TOLLMASTER, WorldReader.KIND_SILK_LEVIATHAN:
			return preload("regional_guardian_avatar.gd").new(kind)
		WorldReader.KIND_GATEKEEPER:
			return GatekeeperAvatar.new()
		WorldReader.KIND_BROOD_MOTHER:
			return BroodMotherAvatar.new()
		WorldReader.KIND_SIEGE_ENGINE:
			return SiegeEngineAvatar.new()
		WorldReader.KIND_WARLORD:
			return WarlordAvatar.new()
		WorldReader.KIND_HIVE_LENS:
			return HiveLensAvatar.new()
		WorldReader.KIND_FOUNDRY:
			return FoundryAvatar.new()
		WorldReader.KIND_COLOSSUS:  # The final boss's bodies
			return ColossusAvatar.new()
		WorldReader.KIND_PRISM:
			return PrismAvatar.new()
		WorldReader.KIND_NEMESIS:
			return NemesisAvatar.new()
		WorldReader.KIND_TIDECALLER:
			return TidecallerAvatar.new()
		WorldReader.KIND_TWIN_WARDEN:  # The amber body
			return TwinWardenAvatar.new()
		WorldReader.KIND_TWIN_WARDEN_VIOLET:  # its twin
			return TwinWardenVioletAvatar.new()
		WorldReader.KIND_CLOCKWORK_JUDGE:
			return ClockworkJudgeAvatar.new()
		WorldReader.KIND_LANTERN_SHADE:
			return LanternShadeAvatar.new()
	push_error("BossAvatars: no avatar for boss kind %d" % kind)
	return GatekeeperAvatar.new()
