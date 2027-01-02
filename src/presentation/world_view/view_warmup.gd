class_name ViewWarmup
extends RefCounted
## Reads the owner's models a floor will draw
## into their caches before its view is built, as a worker job of the view's ViewBuildQueue (WorldViewRoot.queue_setup),
## so the main thread never waits for encounter models, kit pieces, decoration, chest halves, wall textures or shop
## stall's models, and the biome's boss door. Measured
## before N12, reading them cold held one frame of a run's first floor for 5-8 s (the boss models), 2-3 s (the shop
## stall) and 0.5 s (the kit's walls). Each cache is filled once per run of the game; later floors find them filled.
## Thread rule: the worker reads and fills these caches while the main thread builds nothing and draws only the
## loading cover (the queue runs no other job until it is done, the old floor's view is gone and the new one is not
## processing), so no frame reads a cache while it is filled.

const AssetJob := preload("../asset_job.gd")

## The load-frame fix: the textures warm() read (the biome's wall textures, Starfall's crack textures),
## kept until the next warm(): a read that nothing holds is let go at once and read again, from its file, on the main
## thread by the job that uses it.

static var _kept: Array = []
static var _common_task := AssetJob.new()
static var _after_models := Callable()
static var _kit_pending := false
static var _stop_models := Semaphore.new()


## `all_bosses` loads every model for the Playground. `kit` means the floor is dressed from
## the kit (a biome mood; with the biome's wall textures). `biome`: the floor's (StageView.prop_style).
## `shop`: the floor has the biome's shop stall.
static func warm(
	all_bosses: bool,
	kit: bool,
	biome: StringName,
	shop: bool,
	curse_altar := false,
	device_ids: Array[StringName] = []
) -> void:
	# The arena's echo pool reads only the five ghosts used by FallenLooks.
	# Its three real bodies use the normal encounter warm-up before first sync.
	if all_bosses:
		BossModels.preload_all(true)
	_warm_shared(kit, shop)
	BossDoorModels.get_model(biome)  # The biome's boss door
	if kit:
		_kept = StageView.wall_textures(biome).values()
		_kept.append_array(StageView.District.surface_textures(biome))
		# The first camera queues hundreds of pipelines. Request the programs
		# needed at mount before a late shader load can wait behind them.
		ContactShadows.program().get_rid()
		BossStrikeLooks.mark_shader().get_rid()
		FxTextures.shader(preload("damage_digits.gd").CODE).get_rid()
		FxTextures.shader(preload("biome_foes/cast_ink.gd").SHADER).get_rid()
		for code: String in [
			TelegraphViews.CRACK_SHADER, RuinsRocksViews.WIRE, HeroCastFx.SPARK, HeroCastFx.SWIRL
		]:
			FxTextures.shader(code).get_rid()
		StageView.District.warm_shaders(biome)
		VfxCore.warm()  # the effects layer's sheets and floor marks (a floor with a mood has the layer)
	if shop:
		ShopModels.get_model(ShopModels.vendor_id(biome))
	# ModelLibrary reads the GLB surface back once. Keep that read on the
	# same serialized model worker as the other shop assets, before setup.
	if curse_altar:
		ShopModels.get_model(EventPedestalViews.CURSE_MODEL_ID)
	warm_devices(device_ids)


## A Warden can scatter these even without a dungeon floor. Read both on
## the model worker before the first hit that sheds rubble.
static func warm_arena_effects() -> void:
	VfxCore.warm()
	VariantLooks.Crust.stone()
	KitModels.get_piece(VariantViews.CHIP_MODEL)


## Use the same serialized worker as the other shop reads, including split doors and barrels.
static func warm_devices(ids: Array[StringName]) -> void:
	for id in ids:
		if id in [TimedDoorView.MODEL_DOOR, BreakablesView.MODELS[WorldReader.BREAKABLE_EXPLOSIVE]]:
			ShopModels.parts(id)
		else:
			ShopModels.get_model(id)


## The part of warm() no floor's choice changes (the enemies, the devices, the kit's
## pieces and the shop stall's tent and wares): the game reads it on one worker from its start (BootWarm,
## start_common), so a run's first floor finds these caches filled. Same thread rule as warm(): nothing reads these
## caches meanwhile. On a first launch the title holds the menu until it is done; on a later one the menu is up while
## it runs, so whatever reads these caches first (the hub, a floor's load, the Playground) waits for common_done().
static func warm_common() -> void:
	_warm_shared(true, false, true)
	_after_models = Callable()


## Background file reads can outlive the title. A surface compilation
## check must not wait for the remaining combat kit and effect files.
static func active_workers() -> int:
	return int(_common_task.occupies_pool()) + PackFx.background_workers()


## On window close, stop after the current independent file. The
## semaphore belongs only to the boot job. Floor warm-ups are unaffected.
static func stop_boot() -> void:
	if _common_task.active():
		_stop_models.post()


## Starts warm_common() on a dedicated loader (main thread only; once).
static func start_common(prefetch := Callable(), after_models := Callable()) -> void:
	if not _common_task.active():
		# GradientTexture2D enqueues a main-thread update at creation. Allocate
		# its RID here before a hall worker asks for the first material. The
		# deferred upload can then replace that RID's contents safely.
		FxTextures.soft_dot().get_rid()
		_stop_models = Semaphore.new()
		_after_models = after_models
		_kit_pending = true
		_common_task.start(_warm_hall.bind(prefetch), "boot_kit")


## The hall uses KitModels and ShopModels, never the combat caches. Finish this
## shorter pass first, then let the remaining models load while the hero walks.
static func hall_ready() -> bool:
	if _kit_pending and not _common_task.pending():
		_start_floor_models()
	return not _kit_pending


static func _start_floor_models() -> void:
	_common_task.finish()
	_kit_pending = false
	_common_task.start(warm_common, "boot_models")


## True once warm_common()'s worker is over or none runs (main thread only: it lets the finished task go).
static func common_done() -> bool:
	if not hall_ready():
		return false
	if _common_task.pending():
		return false
	_common_task.finish()
	return true


## Waits for warm_common()'s worker, if one runs (main thread only; a task is waited for once).
static func finish_common() -> void:
	if _kit_pending:
		_start_floor_models()
	_common_task.finish()


static func _warm_shared(kit: bool, shop: bool, boot := false) -> void:
	# The owner's enemy models (read here, so an enemy's first spawn never reads a file mid-fight) and the
	# two devices' models (the Loop device's pad, the Ascension portal).
	for id: StringName in EnemyModels.SPECS:
		if id == &"mender":  # ShaderWarmup builds its weighted GLB directly.
			continue
		if boot and _stop_models.try_wait():
			return
		EnemyModels.get_model(id)
	# A Mac launch can prepare the now immutable enemies alongside the
	# independent kit. Join before common_done publishes either cache.
	var extra: AssetJob
	if boot and _after_models.is_valid():
		if _stop_models.try_wait():
			return
		extra = AssetJob.new()
		extra.start(_after_models, "first_floor_assets")
	LoopDevice.warm_model()
	AscensionPortal.warm_model()
	_warm_kit(kit, shop, boot)
	if extra != null:
		extra.finish()


static func _warm_hall(prefetch: Callable) -> void:
	for id in KitModels.HALL_PIECES:
		KitModels.get_piece(id)
	_warm_kit(false, true)
	if prefetch.is_valid():
		prefetch.call()
		for id: StringName in ShopModels.SPECS:
			if String(id).begins_with("hub_"):
				ShopModels.get_model(id)


static func _warm_kit(kit: bool, shop: bool, boot := false) -> void:
	if kit:
		for id: StringName in KitModels.SPECS:
			if boot and _stop_models.try_wait():
				return
			var piece := KitModels.get_piece(id)
			if not piece.is_empty() and KitModels.SPECS[id]["role"] == &"decor":
				KitModels.decor_mesh(piece["mesh"])
		KitModels.split(&"chest", KitModels.CHEST_LID_CUT)
	if shop:
		for id: StringName in [&"shop_tent", &"shop_wares"]:
			ShopModels.get_model(id)
