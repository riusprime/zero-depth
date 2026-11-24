class_name CornerStack
extends RefCounted
## The bottom-right HUD rows in one column, from the bottom up: the stat cards, the buff and combo rows, the carried
## items, then the ability squares and the spell squares over them. Each row sits above the one under it by its real
## height (a hidden or empty row takes no room), so a row that grows never covers another. Reads sizes only (EI-07).

## The free space between two rows (px).
const GAP := 12.0
## The right edge's margin shared by the rows (px).
const MARGIN_RIGHT := 28.0


## Places `rows` bottom-up starting `bottom` px above the screen's edge. A row is a bottom-right anchored container,
## or a corner-drawing control with `bottom_lift` (the ability and spell squares, `height` tall). Returns the top edge's
## distance from the screen's bottom (px).
static func place(rows: Array, bottom: float) -> float:
	var lift := bottom
	for row: Control in rows:
		var h := height_of(row)
		if not row.visible or h <= 0.0:
			continue
		if "bottom_lift" in row:
			row.set_bottom_lift(lift)
		else:
			row.offset_top = -lift
			row.offset_bottom = -lift
		lift += h + GAP
	return lift - GAP


## A row's height: the squares' side, else what its children need.
static func height_of(row: Control) -> float:
	if "bottom_lift" in row:
		return row.row_height()
	return row.get_combined_minimum_size().y
