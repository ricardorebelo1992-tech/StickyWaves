class_name StickerSheet
extends MarginContainer
## The loose stickers as a real sticker sheet (with a peeling corner: they come off and go on,
## and are gone with the page at a New Edition): each one a round sticker with "×2" when you have
## more. Press and hold one to lift it and carry it onto a weapon (KitDrag); or tap it to pick it
## up (it lifts and wiggles), then tap a weapon. The picked one shows what it does under the sheet:
## a tiny cartoon and its numbers. The first time, the Coach shows the carry with a ghost finger.

signal picked(kind: String)
signal held_down(kind: String, button: Control) ## A press began on a sticker (KitDrag may lift it).

const HINT := "margin_sticker" ## Sketchbook.hints_seen id: the ghost finger stops after the first sticker.
const SIZE := Vector2(112, 112)

var held := "" ## The peeled-up sticker kind, or "".
var room := true ## False: the picked-up weapon has no free sticker slot (the stickers fade, but can still be carried to another).
var lifted := "" ## The sticker being carried off the sheet right now (its spot shows empty).
var _first: PicButton


## `demo` is no longer used (the Coach shows the first carry); kept so callers needn't change.
func _init(sheet: Dictionary, held_kind := "", has_room := true, _demo := true) -> void:
	add_to_group("no_hold_info") # press-and-hold here lifts / moves (HoldInfo stays out)
	held = held_kind
	room = has_room
	for side: String in ["left", "right", "top", "bottom"]:
		add_theme_constant_override("margin_" + side, 14)
	draw.connect(_draw_sheet)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	add_child(col)
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 4)
	flow.add_theme_constant_override("v_separation", 4)
	col.add_child(flow)
	for kind: String in sheet:
		var d := GameState.sticker_def(kind)
		var b := PicButton.new(SIZE, _paint.bind(kind, int(sheet[kind])),
			"%s ×%d\n%s" % [d.get("name", kind), int(sheet[kind]), d.get("desc", "")])
		b.name = "Sticker_" + kind
		b.pressed.connect(func() -> void: picked.emit(kind))
		b.button_down.connect(func() -> void: held_down.emit(kind, b))
		flow.add_child(b)
		if _first == null:
			_first = b
	if held != "":
		var info := PicButton.new(Vector2(0, 150), func(c: Button, t: float) -> void:
			KitPics.info_card(c, {"sticker": held}, Rect2(Vector2(c.size.x * 0.5 - 150, 4), Vector2(300, c.size.y - 8)), t + 0.5))
		info.name = "StickerInfo"
		info.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(info)


## The first sticker's button (the Coach's ghost finger starts there), or null.
func first_button() -> Control:
	return _first


## True until the first sticker has been stuck on from the sheet.
static func show_finger() -> bool:
	return not HINT in Sketchbook.hints_seen


static func mark_used() -> void:
	if show_finger():
		Sketchbook.hints_seen.append(HINT)


func _draw_sheet() -> void:
	var r := Rect2(Vector2(4, 4), size - Vector2(8, 8))
	draw_rect(Rect2(r.position + Vector2(5, 6), r.size), Color(0, 0, 0, 0.15))
	Pics.paper(self, r, MarginPics.SHEET, Color(MarginPics.INK, 0.6), 91, 2.5)
	# The backing's die-cut grid, faint.
	for x in range(int(r.position.x + SIZE.x + 14), int(r.end.x), int(SIZE.x + 4)):
		draw_line(Vector2(x - 2, r.position.y + 10), Vector2(x - 2, minf(r.end.y, SIZE.y + 24) - 10), Color(0.45, 0.62, 0.85, 0.18), 1.5)
	KitPics.peel_corner(self, r, 30.0)


func _paint(b: Button, t: float, kind: String, count: int) -> void:
	var c := b.size * 0.5
	var lift := kind == held
	var alpha := 0.35 if not room and not lift else 1.0
	var left := count - (1 if kind == lifted else 0)
	if left <= 0:
		# The only one is being carried: its die-cut outline waits on the sheet.
		KitPics.dashed_circle(b, c, 38.0, Color(MarginPics.INK, 0.35), 2.0)
		return
	if lift:
		# Peeled up: it floats a bit higher, wiggling, over a pale outline of where it was.
		Ink.circle(b, c, 38.0, Color(MarginPics.INK, 0.25), 2.0, 5, 0.6)
		Ink.glow_dot(b, c + Vector2(0, -10), 40.0, Ink.HIGHLIGHT, 0.6 + 0.3 * sin(t * 6.0))
		b.draw_set_transform(c + Vector2(0, -12), sin(t * 7.0) * 0.12, Vector2.ONE * 1.12)
		MarginPics.sticker(b, kind, Vector2.ZERO, 40.0, 41)
		b.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		MarginPics.sticker(b, kind, c, 40.0, 41, alpha)
	if left > 1:
		var at := Vector2(b.size.x - 30, b.size.y - 8)
		b.draw_string_outline(Ink.FONT, at, "×%d" % left, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, 6, Color.WHITE)
		b.draw_string(Ink.FONT, at, "×%d" % left, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(MarginPics.INK, alpha))
