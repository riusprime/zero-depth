class_name BossAvatars
extends RefCounted
## Which avatar draws each boss kind: ActorViews builds a boss's body with it, and ShaderWarmup builds the floor's
## bosses once behind the loading cover with it, so the body the fight shows is the one whose shaders were compiled.


## A new, not yet set up avatar for boss `kind` (a WorldReader boss kind).
static func of_kind(kind: int) -> BossAvatar:
	match kind:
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
