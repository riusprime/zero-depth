extends Main
## Direct campaign comparison, isolated from the main and roster playtests.
var _crane := false
var _wing := false


func _ready() -> void:
	_wing = "--engineer-drones" in OS.get_cmdline_user_args()
	_crane = "--engineer-crane" in OS.get_cmdline_user_args()
	var local := ProfileStore.new()
	local.data = ProfileStore.shared().data.duplicate(true)
	FloorPlan.Roster.grant(local, &"engineer")
	FloorPlan.Roster.remember(local, &"engineer")
	ProfileStore.use_shared(local)
	RunSaveStore.use_shared(RunSaveStore.new())
	super._ready()
	if profile == null:
		return
	get_window().title = "Zero Depth  /  Engineer  /  " + _kit_name()
	_stage_seed = _seeds.next()
	start_stage.call_deferred()


func _kit_name() -> String:
	if _wing:
		return "Flying Glyphs"
	return "Astral Tether" if _crane else "Rune Bomb"


func _floor_nodes(plan: FloorPlan, staged := false) -> Dictionary:
	if plan.run.build_id == &"engineer":
		var w := plan.world as FloorPlan.Roster.Hero
		w.machine.crane = _crane
		if _wing and w.floor_index == 1 and w.mod_slots.is_empty():
			for code in [17, 17, 18, 19]:
				BuildSlots.take(w, w.card_base + code)
			w.refresh_forms()
		print("Engineer playtest: ", _kit_name())
	return super._floor_nodes(plan, staged)
