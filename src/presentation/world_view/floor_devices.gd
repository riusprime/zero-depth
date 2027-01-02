class_name FloorDevices
extends RefCounted
## Builds a floor's fixed devices into a WorldViewRoot and hands each to the root's field of the same name: the
## portals and the Loop device, the boss door and its seal heal, the timed door, rune puzzles, shrines, breakables,
## the heart room, the door runes, the collectibles, the gamble shrine, the shop stall, the arrival (altar or
## portal) and the portal transit. Each is built only when the floor has it. The root keeps the fields (its sync
## reads them); this holds the one place that decides what a floor gets and how it is wired.


## Snapshot the required model names here so the worker never reads the live view.
static func model_ids(reader: WorldReader, stage: StageView) -> Array[StringName]:
	var ids: Array[StringName] = []
	var regional := stage.prop_style in InteractionLooks.REGIONS
	var shrine := reader.shrine()
	if not shrine.is_empty():
		if shrine["has_shrine"]:
			var blood := int(shrine["kind"]) == WorldReader.SHRINE_BLOOD
			ids.append(&"shrine_blood" if blood else &"shrine_chaos")
		if shrine["has_fountain"] and not regional:
			ids.append(&"healing_fountain")
	if reader.has_timed_door():
		ids.append(TimedDoorView.MODEL_DOOR)
		ids.append(TimedDoorView.MODEL_SWITCH)
	if reader.has_rune_puzzle():
		ids.append(RuneAlignmentView.MODEL_PILLAR)
		ids.append(RuneAlignmentView.MODEL_MURAL)
	if reader.has_lockdowns() or reader.overrun()["active"]:
		ids.append(LockdownView.MODEL_SEAL)
	if reader.has_purple_runes():
		ids.append(PurpleRuneView.MODEL_DAIS)
	if not regional:
		for i in reader.breakable_count():
			var id: StringName = BreakablesView.MODELS[reader.breakable_kind(i)]
			if not ids.has(id):
				ids.append(id)
	if stage.mood != null and reader.has_gamble():
		ids.append(GambleShrineView.FORTUNE_ID)
	return ids


static func enqueue(q: ViewBuildQueue, root: WorldViewRoot, palette: Dictionary) -> void:
	q.add_surface("device_portals", _portals.bind(root))
	q.add_surface("device_doors", _doors.bind(root, palette))
	q.add_surface("device_puzzles", _puzzles.bind(root, palette))
	q.add_surface("device_shrines", _shrines.bind(root, palette))
	q.add_surface("device_breakables", _breakables.bind(root, palette))
	q.add_surface("device_relics", _relics.bind(root))
	q.add_surface("device_vendors", _vendors.bind(root))
	q.add_surface("device_arrival", _arrival.bind(root))


static func _portals(root: WorldViewRoot) -> void:
	if root.reader.has_floor() and root.reader.ascension_floor():  # Its own look, the gate's place
		root.ascension = AscensionPortal.new()
		root.ascension.visible = false
		root.add_child(root.ascension)
		root.ascension.setup(root.reader.portal_pos(), root.reader.portal_angle())
		if root.reader.has_loop_device():  # The Loop device beside it
			root.loop_device = LoopDevice.new()
			root.loop_device.visible = false
			root.add_child(root.loop_device)
			root.loop_device.setup(
				root.reader.loop_device_pos(),
				root.reader.loop_device_angle(),
				root.reader.loop_device_radius()
			)
		root.ending = EndingReveal.new()
		root.add_child(root.ending)
		root.ending.setup(root.ascension, root.loop_device)
	elif root.reader.has_gate():  # Not in the Playground's room (a floor without a gate)
		root.gate = PortalGate.new()
		root.add_child(root.gate)
		root.gate.setup(root.reader.portal_pos(), root.reader.portal_angle())
	if root.reader.deep_portal_site():  # Also where the purple runes may still earn it (sealed: unseen)
		root.deep_gate = PortalGate.new()
		root.deep_gate.name = "DeepGate"
		root.add_child(root.deep_gate)
		root.deep_gate.setup(root.reader.deep_portal_pos(), root.reader.deep_portal_angle())
		root.deep_gate.set_deep()


static func _doors(root: WorldViewRoot, palette: Dictionary) -> void:
	if not root.reader.pillar_rooms().is_empty():
		root.void_barrier = preload("void_barrier.gd").new()
		root.add_child(root.void_barrier)
		root.void_barrier.setup(root.reader)
	elif root.reader.has_boss_room():
		root.boss_door = BossDoorView.new()
		root.add_child(root.boss_door)
		root.boss_door.setup(
			root.reader.boss_door_center(),
			root.reader.boss_door_angle(),
			root.reader.boss_door_width(),
			root.reader.boss_door_half_thickness(),
			palette["cover"],
			root.stage.prop_style  # The biome's own door
		)
	if root.reader.has_timed_door():
		root.timed_door = TimedDoorView.new()
		root.add_child(root.timed_door)
		root.timed_door.setup(root.reader, root.stage, palette["cover"])


static func _puzzles(root: WorldViewRoot, palette: Dictionary) -> void:
	if root.reader.room_device_count() > 0:
		var props := preload("res://src/presentation/world_view/room_device_view.gd").new()
		root.add_child(props)
		props.setup(root.reader)
	if root.reader.has_rune_puzzle():
		root.rune_view = RuneAlignmentView.new()
		root.add_child(root.rune_view)
		root.rune_view.setup(root.reader, root.stage, palette["cover"])
	if root.reader.has_purple_runes():
		root.purple = PurpleRuneView.new()
		root.purple.biome = root.stage.prop_style  # The biome's look
		root.add_child(root.purple)
		root.purple.setup(root.reader, palette["cover"])
	if root.reader.has_lockdowns() or root.reader.overrun()["active"]:  # The Overrun's bars too
		root.lockdowns = LockdownView.new()
		root.add_child(root.lockdowns)
		root.lockdowns.setup(root.reader, root.stage.prop_style)


static func _shrines(root: WorldViewRoot, palette: Dictionary) -> void:
	if root.reader.has_shrines() or not root.reader.fusion_shrine().is_empty():
		root.shrines = ShrinesView.new()
		root.shrines.biome = root.stage.prop_style
		root.add_child(root.shrines)
		root.shrines.setup(root.reader, palette["cover"])


static func _breakables(root: WorldViewRoot, palette: Dictionary) -> void:
	if root.reader.has_cracked_wall() or root.reader.breakable_count() > 0:
		root.breakables = BreakablesView.new()
		root.add_child(root.breakables)
		root.breakables.setup(root.reader, root.stage, palette["cover"])
	if root.reader.heart_room():  # After the cracked wall (its view draws the wall)
		root.heart_room = HeartRoomView.new()
		root.heart_room.pack_fx = root.pack_fx
		root.add_child(root.heart_room)
		root.heart_room.setup(root.reader, root.heart_lines)


static func _relics(root: WorldViewRoot) -> void:
	root.relic_pulse = RelicPulseView.new()  # A held relic saves the hero on any floor
	root.relic_pulse.pack_fx = root.pack_fx
	root.add_child(root.relic_pulse)
	root.relic_pulse.setup(root.reader)
	root.door_runes = DoorRuneViews.attach(root, root.reader)
	BossHealView.make(root, root.pack_fx, root.reader)  # The boss room's seal heal
	if not root.reader.secret_doors().is_empty():  # Hidden rune markings
		root.markings = RuneMarkingsView.new()
		root.markings.biome = root.stage.prop_style
		root.add_child(root.markings)
		root.markings.setup(root.reader)
	if root.reader.has_collectibles():  # The pickups, as their sources give them
		root.collectibles = CollectibleView.new()
		root.add_child(root.collectibles)
		root.collectibles.setup(root.reader, CollectibleBook.colors())
	if root.reader.affinity_sense_m() > 0.0 and not root.reader.secret_spots().is_empty():  # A4 Astral
		root.astral = AstralSenseView.new()
		root.add_child(root.astral)
		root.astral.setup(
			root.reader, root.markings.spots if root.markings != null else PackedVector2Array()
		)


static func _vendors(root: WorldViewRoot) -> void:
	if root.reader.has_gamble():
		root.gamble_shrine = GambleShrineView.new()
		root.gamble_shrine.kit_model = root.stage.mood != null  # the owner's shrine with the new look
		root.gamble_shrine.biome = root.stage.prop_style
		root.add_child(root.gamble_shrine)
		root.gamble_shrine.setup(root.reader.gamble_pos())
		if root.attack_forms.vfx != null:  # Its smoke and gold ring ride the effects layer
			root.attack_forms.vfx.drawers.append(Callable(root.gamble_shrine, &"draw_fx"))
	if root.reader.shop_stall():  # The biome's tent stall and vendor
		root.shop_stall = ShopStallView.new()
		root.shop_stall.heal_glow.pack_fx = root.pack_fx  # (the heal's green glow on the hero)
		root.add_child(root.shop_stall)
		root.shop_stall.setup(root.reader, root.stage.prop_style)


static func _arrival(root: WorldViewRoot) -> void:
	# Every run floor (not the final arena or the Playground) has an arrival: floor 1 of a run lands on the altar;
	# a later floor's hero steps out of the portal taken (the Deep gate's violet on a Deep floor).
	var arrival_gate: PortalGate = null
	if root.reader.arrival_altar():  # Floor 1 of a run lands on the altar
		root.altar = AltarStage.new(AltarStage.arrival())
		root.add_child(root.altar)
		root.altar.setup(root.reader.floor_start_pos())
		root.actors.grounds.append(root.altar)  # The hero stands on it, not half inside it
		root.telegraphs.set_arrival_altar(root.altar)
	elif root.reader.floor_receiver():
		arrival_gate = PortalGate.new()
		arrival_gate.name = "ArrivalGate"
		if root.reader.floor_is_deep():
			arrival_gate.set_deep()
		arrival_gate.set_arrival()
		root.add_child(arrival_gate)
	root.add_child(root.transit)
	root.transit.setup(root.actors, root.gate)
	root.transit.receiver = root.receiver
	root.transit.arrival_gate = arrival_gate
	root.transit.altar = root.altar
	root.transit.rig = root.rig
	root.transit.deep_gate = root.deep_gate
	root.transit.ascension = root.ascension
	root.transit.loop_device = root.loop_device
	if root.reader.final_approach():
		root.approach_view = FinalApproachView.new()
		root.add_child(root.approach_view)
		root.approach_view.setup(root.reader, root.rig)
		root.actors.grounds.append(root.approach_view.altar)  # As floor 1's altar
