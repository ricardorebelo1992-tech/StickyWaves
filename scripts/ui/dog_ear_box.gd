class_name DogEarBox
extends StyleBox
## The notebook screen's paper: like GameUI.paper_box(), but its top-right corner is folded
## away (cut along the diagonal), so the PageCloser flap reads as the page's own corner bent
## down rather than a square sitting on top of it.

const FOLD := 62.0 ## Matches PageCloser's flap.

var bg := Color.WHITE
var border := Color.BLACK


static func make() -> DogEarBox:
	var sb := DogEarBox.new()
	sb.bg = Ink.PAPER # opaque: the paper is drawn over the edge colour (see _draw)
	sb.border = Ink.PLAYER
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		sb.set_content_margin(side, 28)
	return sb


func _draw(to_canvas_item: RID, rect: Rect2) -> void:
	var p := rect.position
	var e := rect.end
	var pts := PackedVector2Array([p, Vector2(e.x - FOLD, p.y), Vector2(e.x, p.y + FOLD), e, Vector2(p.x, e.y)])
	var shadow := PackedVector2Array()
	for v in pts:
		shadow.append(v + Vector2(3, 4))
	RenderingServer.canvas_item_add_polygon(to_canvas_item, shadow, PackedColorArray([Color(0, 0, 0, 0.15)]))
	# The 3 px edge as filled shapes (outline, then the paper inset by 3 px with mitred corners),
	# so every corner, the cut included, meets cleanly with no line caps sticking out.
	RenderingServer.canvas_item_add_polygon(to_canvas_item, pts, PackedColorArray([border]))
	var inner := Geometry2D.offset_polygon(pts, -3.0, Geometry2D.JOIN_MITER)
	if not inner.is_empty():
		RenderingServer.canvas_item_add_polygon(to_canvas_item, inner[0], PackedColorArray([bg]))
