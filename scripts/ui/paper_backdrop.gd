class_name PaperBackdrop
extends Control
## The favourite paper (Bookshop → Paper, `Store.paper_style()`) behind a notebook screen.
## It lies over DogEarBox's plain paper and under everything else, filling the panel up to the
## inside of its 3 px edges; the dog-eared corner is cut along the fold's centre line, which
## PageCloser's antialiased fold line covers, so no pixel steps show on the diagonal. A light
## wash of the page colour keeps the screen's ink readable on busy or dark papers.
## Hidden when no paper is chosen (the plain page, as before).

## How far the panel's edge sits outside the content rect (DogEarBox's content margin).
const MARGIN := 28.0

var theme_dict: Dictionary = {}
var _fill: Control


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	_fill = Control.new()
	_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fill.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fill.draw.connect(_draw_fill)
	add_child(_fill)
	refresh()


## Spreads over the whole panel from inside a child that the panel fits to its content rect.
func spread() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	offset_left = -MARGIN
	offset_top = -MARGIN
	offset_right = MARGIN
	offset_bottom = MARGIN


func refresh() -> void:
	theme_dict = Store.paper_theme(Store.paper_style())
	visible = not theme_dict.is_empty()
	queue_redraw()
	_fill.queue_redraw()


## How strongly the page colour washes over the paper: a little on light papers, a lot when the
## paper and the screen's ink palette are of opposite lightness (a chalkboard under dark ink).
static func wash_of(theme: Dictionary) -> float:
	var base := BookTheme.color(theme, "base", Ink.PAPER)
	return 0.3 if absf(base.get_luminance() - Ink.PAPER.get_luminance()) < 0.35 else 0.72


## The colour the paper reads as once washed: DogEarBox fills with it, so any edge pixel the
## paper doesn't cover matches it.
static func tone_of(theme: Dictionary) -> Color:
	return BookTheme.color(theme, "base", Ink.PAPER).lerp(Ink.PAPER, wash_of(theme))


## The paper's outline in this control's rect: inside the 3 px edges, cut along the fold line.
static func outline(s: Vector2) -> PackedVector2Array:
	var t := DogEarBox.EDGE
	var cut := DogEarBox.FOLD + t * 0.5 * DogEarBox.R2 # (right - x) + y == cut on the fold's centre line
	return PackedVector2Array([Vector2(t, t), Vector2(s.x - cut + t, t), Vector2(s.x - t, cut - t),
		Vector2(s.x - t, s.y - t), Vector2(t, s.y - t)])


func _draw() -> void:
	if theme_dict.is_empty() or size.x < 2.0 * DogEarBox.FOLD:
		return
	draw_colored_polygon(outline(size), Color.WHITE) # the mask


func _draw_fill() -> void:
	if theme_dict.is_empty():
		return
	var r := Rect2(Vector2.ZERO, _fill.size)
	BookTheme.draw_page(_fill, r, theme_dict)
	_fill.draw_rect(r, Color(Ink.PAPER, wash_of(theme_dict)))
