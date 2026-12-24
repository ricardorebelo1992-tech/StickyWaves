class_name DogEarBox
extends StyleBox
## The notebook screen's paper with its top-right corner folded in (PageCloser draws the
## folded-back flap on top). Built so every edge is the same 3 px and nothing pokes out:
## the straight edges are pixel-exact rectangles, and the slanted fold is ONE antialiased 3 px
## line whose ends sit inside the top and right edges (so its square ends never show).

const FOLD := 62.0 ## How far the fold cuts in along the top and the right edge.
const EDGE := 3.0
const R2 := 1.41421356

var bg := Color.WHITE
var border := Color.BLACK


static func make() -> DogEarBox:
	var sb := DogEarBox.new()
	sb.bg = Color(Ink.PAPER, 0.96)
	sb.border = Ink.PLAYER
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		sb.set_content_margin(side, 28)
	return sb


## Where the fold's centre line enters the top edge and leaves the right edge, for a panel
## whose top-right corner is `corner`.
static func fold_ends(corner: Vector2) -> PackedVector2Array:
	var h := EDGE * 0.5
	var k := h * R2 # the centre line runs EDGE/2 inside the slanted outer edge
	return PackedVector2Array([Vector2(corner.x - FOLD - k + h, corner.y + h), Vector2(corner.x - h, corner.y + FOLD + k - h)])


## The fold's inner side: where it meets the top edge's underside and the right edge's inside.
static func fold_inner(corner: Vector2) -> PackedVector2Array:
	var t := EDGE
	return PackedVector2Array([Vector2(corner.x - FOLD + t - t * R2, corner.y + t), Vector2(corner.x - t, corner.y + FOLD - t + t * R2)])


func _draw(to_canvas_item: RID, rect: Rect2) -> void:
	var rs := RenderingServer
	var ci := to_canvas_item
	var p := rect.position
	var e := rect.end
	var t := EDGE
	var k := t * 0.5 * R2
	# Shadow and paper; the paper's slant follows the fold's centre line, under the fold line.
	var paper := PackedVector2Array([p, Vector2(e.x - FOLD - k, p.y), Vector2(e.x, p.y + FOLD + k), e, Vector2(p.x, e.y)])
	var shadow := PackedVector2Array()
	for v in paper:
		shadow.append(v + Vector2(3, 4))
	rs.canvas_item_add_polygon(ci, shadow, PackedColorArray([Color(0, 0, 0, 0.15)]))
	rs.canvas_item_add_polygon(ci, paper, PackedColorArray([bg]))
	# The straight edges.
	rs.canvas_item_add_rect(ci, Rect2(p, Vector2(e.x - FOLD - p.x, t)), border)
	rs.canvas_item_add_rect(ci, Rect2(Vector2(e.x - t, p.y + FOLD), Vector2(t, e.y - p.y - FOLD)), border)
	rs.canvas_item_add_rect(ci, Rect2(p, Vector2(t, e.y - p.y)), border)
	rs.canvas_item_add_rect(ci, Rect2(Vector2(p.x, e.y - t), Vector2(e.x - p.x, t)), border)
	# The fold.
	var f := fold_ends(Vector2(e.x, p.y))
	rs.canvas_item_add_line(ci, f[0], f[1], border, t, true)
