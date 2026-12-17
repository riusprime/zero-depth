class_name ViewWarmup
extends RefCounted
## Reads the owner's models a floor will draw
## into their caches before its view is built, as a worker job of the view's ViewBuildQueue (WorldViewRoot.queue_setup),
## so the main thread never waits on a model file: the boss models (BossModels.preload_all, as the stage build always
## did), the kit's pieces, their decoration detail and the chest's two halves, the wall textures, and the shop
## stall's models, and the biome's boss door. Measured
## before N12, reading them cold held one frame of a run's first floor for 5-8 s (the boss models), 2-3 s (the shop
## stall) and 0.5 s (the kit's walls). Each cache is filled once per run of the game; later floors find them filled.
## Thread rule: the worker reads and fills these caches while the main thread builds nothing and draws only the
## loading cover (the queue runs no other job until it is done, the old floor's view is gone and the new one is not
## processing), so no frame reads a cache while it is filled.

## The load-frame fix: the textures warm() read (the biome's wall textures, Starfall's crack textures),
## kept until the next warm(): a read that nothing holds is let go at once and read again, from its file, on the main
## thread by the job that uses it.

static var _kept: Array = []
## warm_common()'s worker task while it runs (-1: none).
static var _common_task := -1


## `final`: the final boss's three models too (the final arena, the Playground). `kit`: the floor is dressed from
## the kit (a biome mood; with the biome's wall textures). `biome`: the floor's (StageView.prop_style).
## `shop`: the floor has the biome's shop stall.
static func warm(final: bool, kit: bool, biome: StringName, shop: bool) -> void:
	BossModels.preload_all(final)
	_warm_shared(kit, shop)
	BossDoorModels.get_model(biome)  # The biome's boss door
	if kit:
		var keep: Array = StageView.wall_textures(biome).values()
		for path: String in [StarglowViews.STARS_TEX, StarglowViews.CRACKS_TEX]:
			if biome == &"starfall" and ResourceLoader.exists(path):
				keep.append(load(path))
		_kept = keep
		VfxCore.warm()  # the effects layer's sheets and floor marks (a floor with a mood has the layer)
	if shop:
		ShopModels.get_model(ShopModels.vendor_id(biome))


## The part of warm() no floor's choice changes (the bosses but the final three, the enemies, the devices, the kit's
## pieces and the shop stall's tent and wares): the game reads it on one worker from its start (BootWarm,
## start_common), so a run's first floor finds these caches filled. Same thread rule as warm(): nothing reads these
## caches meanwhile. On a first launch the title holds the menu until it is done; on a later one the menu is up while
## it runs, so whatever reads these caches first (the hub, a floor's load, the Playground) waits for common_done().
static func warm_common() -> void:
	BossModels.preload_all(false)
	_warm_shared(true, true)


## Starts warm_common() on one high-priority worker (main thread only; once).
static func start_common() -> void:
	if _common_task < 0:
		_common_task = WorkerThreadPool.add_task(ViewWarmup.warm_common, true, "boot_models")


## True once warm_common()'s worker is over or none runs (main thread only: it lets the finished task go).
static func common_done() -> bool:
	if _common_task >= 0 and WorkerThreadPool.is_task_completed(_common_task):
		finish_common()
	return _common_task < 0


## Waits for warm_common()'s worker, if one runs (main thread only; a task is waited for once).
static func finish_common() -> void:
	if _common_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_common_task)
		_common_task = -1


static func _warm_shared(kit: bool, shop: bool) -> void:
	# The owner's enemy models (read here, so a Mender's first spawn never reads a file mid-fight) and the
	# two devices' models (the Loop device's pad, the Ascension portal).
	for id: StringName in EnemyModels.SPECS:
		EnemyModels.get_model(id)
	LoopDevice.warm_model()
	AscensionPortal.warm_model()
	if kit:
		for id: StringName in KitModels.SPECS:
			var piece := KitModels.get_piece(id)
			if not piece.is_empty() and KitModels.SPECS[id]["role"] == &"decor":
				KitModels.decor_mesh(piece["mesh"])
		KitModels.split(&"chest", KitModels.CHEST_LID_CUT)
	if shop:
		for id: StringName in [&"shop_tent", &"shop_wares"]:
			ShopModels.get_model(id)
