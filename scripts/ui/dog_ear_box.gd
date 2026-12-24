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
	sb.bg = Color(Ink.PAPER, 0.96)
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
	RenderingServer.canvas_item_add_polygon(to_canvas_item, pts, PackedColorArray([bg]))
	# The pencil edge sits just inside the paper, like StyleBoxFlat's 3 px border.
	var i := 1.5
	var d := i * 1.4142
	# The diagonal itself is left to PageCloser (one smooth antialiased line on top of its flap):
	# a second, pixel-stepped copy underneath made it look jagged.
	var line := PackedVector2Array([Vector2(e.x - i, p.y + FOLD + d - i), e - Vector2(i, i), Vector2(p.x + i, e.y - i),
		p + Vector2(i, i), Vector2(e.x - FOLD - d + i, p.y + i)])
	RenderingServer.canvas_item_add_polyline(to_canvas_item, line, PackedColorArray([border]), 3.0, false)
	# On a screen without the closer, still close the outline (smoothly).
	RenderingServer.canvas_item_add_line(to_canvas_item, line[4], line[0], border, 3.0, true)
