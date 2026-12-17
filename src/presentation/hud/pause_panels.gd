class_name PausePanels
extends RefCounted
## The side panels the pause menu shows over its list: the stats won at the Fortune Shrine (top right), Threat and
## the curses held (top left), and the stat cards taken (bottom left). Each is added only when the run has
## something to say. Reads only (EI-07).


static func add_to(pause: Control, reader: WorldReader) -> void:
	if reader.has_gamble():
		var stats := GambleStatsPanel.new()
		pause.add_child(stats)
		stats.place_top_right(84)
		stats.sync(reader)
	if reader.threat_peak() > 0:
		var threat := ThreatPanel.new()
		pause.add_child(threat)
		threat.place_top_left(84)
		threat.sync(reader)
	if not reader.stat_cards_taken().is_empty():
		var cards := StatCardsPanel.new()
		pause.add_child(cards)
		cards.place_bottom_left(28)
		cards.sync(reader)
