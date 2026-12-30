class_name CornerStack
extends RefCounted
## Combat controls stay in one bottom-right column, regardless of inventory size.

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
