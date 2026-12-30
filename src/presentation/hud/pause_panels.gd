class_name PausePanels
extends RefCounted
## The pause actions live on the left. Keep the read-only panels to their right,
## including when the locale changes and the text grows while options are open.

const GAP := 24.0
const EDGE := 40.0


static func add_to(pause: Control, reader: WorldReader) -> void:
	var has_bonuses := reader.has_gamble()
	for k in reader.gamble_stat_count():
		if reader.gamble_stacks(k) > 0:
			has_bonuses = true
			break
	if has_bonuses:
		var stats := GambleStatsPanel.new()
		pause.add_child(stats)
		stats.sync(reader)
	if reader.has_power_cards():
		var powers := PowerPanel.new()
		pause.add_child(powers)
		powers.show_for(reader)
	if reader.threat_peak() > 0:
		var threat := ThreatPanel.new()
		pause.add_child(threat)
		threat.sync(reader)
	if reader.has_abilities() or not reader.stat_cards_taken().is_empty():
		var cards := StatCardsPanel.new()
		pause.add_child(cards)
		cards.sync(reader)
	var reposition := _arrange.bind(pause)
	pause.resized.connect(reposition, CONNECT_DEFERRED)
	for child in pause.get_children():
		if child is PanelContainer:
			child.minimum_size_changed.connect(reposition, CONNECT_DEFERRED)
	_arrange(pause)


static func _arrange(pause: Control) -> void:
	if not is_instance_valid(pause) or pause.is_queued_for_deletion() or pause.size.y <= 0.0:
		return
	var start := EDGE
	if pause is PauseMenu:
		var menu := pause as PauseMenu
		start = (
			AstralMenu.LEFT + maxf(AstralMenu.LIST_W, menu.slab.get_combined_minimum_size().x) + GAP
		)
	var cols := [["StatCards", "Threat"], ["PowerPanel", "GambleStats"]]
	var sizes: Array[Vector2] = []
	var extent := Vector2.ZERO
	for column: Array in cols:
		var span := Vector2.ZERO
		for key: String in column:
			var panel := pause.get_node_or_null(key) as PanelContainer
			if panel == null or not panel.visible:
				continue
			var dims := panel.get_combined_minimum_size()
			span.x = maxf(span.x, dims.x)
			span.y += dims.y + (GAP if span.y > 0.0 else 0.0)
		sizes.append(span)
		if span.x > 0.0:
			extent.x += span.x + (GAP if extent.x > 0.0 else 0.0)
			extent.y = maxf(extent.y, span.y)
	if extent.x <= 0.0 or extent.y <= 0.0:
		return
	var room := pause.size - Vector2(start + EDGE, EDGE * 2.0)
	var ratio := clampf(minf(room.x / extent.x, room.y / extent.y), 0.1, 1.0)
	var x := start + (room.x - extent.x * ratio) * 0.5
	for i in cols.size():
		if sizes[i].x <= 0.0:
			continue
		var y := (pause.size.y - extent.y * ratio) * 0.5
		for key: String in cols[i]:
			var panel := pause.get_node_or_null(key) as PanelContainer
			if panel == null or not panel.visible:
				continue
			panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
			panel.size = Vector2(sizes[i].x, panel.get_combined_minimum_size().y)
			panel.scale = Vector2.ONE * ratio
			panel.position = Vector2(x, y).round()
			y += (panel.size.y + GAP) * ratio
		x += (sizes[i].x + GAP) * ratio
