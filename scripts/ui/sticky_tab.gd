class_name StickyTab
extends Control
## One tab of the bottom strip: a sticky note with a doodle icon and a label.
## The open tab sticks up higher; a red "!" badge flags something waiting.

signal tapped

const NOTE_SIZE := Vector2(112, 120) ## Six notes fit across a phone screen.
const LIFT := 18.0

var label := ""
var icon := "page"
var color := Color("#fff3a6")
var tilt := 0.0
var active := false:
	set(v):
		active = v
		queue_redraw()
var badge := false:
	set(v):
		badge = v
		queue_redraw()

var _press_pos := Vector2.ZERO
var _lift := 0.0


func _init(tab_label: String, tab_icon: String, tab_color: Color, tab_tilt: float) -> void:
	label = tab_label
	icon = tab_icon
	color = tab_color
	tilt = tab_tilt
	custom_minimum_size = NOTE_SIZE + Vector2(0, LIFT + 10)
	mouse_filter = Control.MOUSE_FILTER_PASS # Lets the strip scroll when dragged.


func _process(delta: float) -> void:
	var goal := LIFT if active else 0.0
	if not is_equal_approx(_lift, goal):
		_lift = move_toward(_lift, goal, delta * 160.0)
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	# A tap, not a drag: the press and release land close together.
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_press_pos = event.position
		elif event.position.distance_to(_press_pos) < 18.0:
			Audio.play("tap")
			tapped.emit()


func _draw() -> void:
	var center := Vector2(size.x * 0.5, LIFT + 10 + NOTE_SIZE.y * 0.5 - _lift)
	draw_set_transform(center, tilt, Vector2.ONE)
	var r := Rect2(-NOTE_SIZE * 0.5, NOTE_SIZE)
	draw_rect(Rect2(r.position + Vector2(4, 5), r.size), Color(0, 0, 0, 0.12))
	draw_rect(r, color if active else color.lerp(Color("f7f3e8"), 0.3))
	# Folded corner and a strip of tape.
	draw_colored_polygon(PackedVector2Array([r.end - Vector2(22, 0), r.end, r.end - Vector2(0, 22)]), color.darkened(0.12))
	draw_rect(Rect2(Vector2(-22, r.position.y - 8), Vector2(44, 16)), Color(1, 1, 1, 0.55))
	if active:
		Ink.stroke(self, PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position]),
			Color(Ink.DARK_INK, 0.7), 2.4, Ink.boil_seed(label.length()), 0.5)
	draw_icon(self, icon, Vector2(0, -20), 26.0, Ink.DARK_INK)
	Ink.text(self, Vector2(0, 44), label, 21 if label.length() <= 10 else 19, Ink.DARK_INK)
	if badge:
		draw_circle(Vector2(r.end.x - 12, r.position.y + 12), 13, Ink.HIT)
		Ink.text(self, Vector2(r.end.x - 12, r.position.y + 20), "!", 22, Color.WHITE)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Small doodle icons for the tabs, drawn in ink around `c` at scale `s`.
static func draw_icon(ci: CanvasItem, kind: String, c: Vector2, s: float, col: Color) -> void:
	var w := 3.0
	var seed_v := Ink.boil_seed(kind.length() * 13)
	match kind:
		"page":
			var r := PackedVector2Array([c + Vector2(-0.6, -0.8) * s, c + Vector2(0.4, -0.8) * s, c + Vector2(0.6, -0.6) * s, c + Vector2(0.6, 0.8) * s, c + Vector2(-0.6, 0.8) * s, c + Vector2(-0.6, -0.8) * s])
			Ink.stroke(ci, r, col, w, seed_v, 0.6)
			for k in 3:
				var y := -0.3 + k * 0.35
				Ink.stroke(ci, PackedVector2Array([c + Vector2(-0.4, y) * s, c + Vector2(0.4, y) * s]), Color(col, 0.6), 2.0, seed_v + k, 0.4)
		"sword":
			# Blade, crossguard and grip, in the note's ink.
			var d := Vector2.from_angle(-0.8)
			var n := Vector2(-d.y, d.x)
			var hilt := c - d * 0.35 * s
			Ink.stroke(ci, PackedVector2Array([hilt, c + d * 0.85 * s]), col, w, seed_v, 0.4)
			Ink.stroke(ci, PackedVector2Array([hilt - n * 0.3 * s, hilt + n * 0.3 * s]), col, w, seed_v + 1, 0.4)
			Ink.stroke(ci, PackedVector2Array([hilt, hilt - d * 0.4 * s]), col, w + 1.5, seed_v + 2, 0.4)
		"pencil":
			var a := c + Vector2(-0.7, 0.6) * s
			var b := c + Vector2(0.5, -0.6) * s
			Ink.stroke(ci, PackedVector2Array([a, b]), Color("#e8b33a"), 9.0, seed_v, 0.3)
			Ink.stroke(ci, PackedVector2Array([a + Vector2(-3, -3), b + Vector2(-3, -3)]), col, 2.0, seed_v + 1, 0.4)
			Ink.stroke(ci, PackedVector2Array([a + Vector2(3, 3), b + Vector2(3, 3)]), col, 2.0, seed_v + 2, 0.4)
			Ink.stroke(ci, PackedVector2Array([b + Vector2(-4, -4), c + Vector2(0.75, -0.85) * s, b + Vector2(4, 4)]), col, 2.4, seed_v + 3, 0.3)
		"book":
			Ink.stroke(ci, PackedVector2Array([c + Vector2(0, -0.6) * s, c + Vector2(-0.75, -0.8) * s, c + Vector2(-0.75, 0.65) * s, c + Vector2(0, 0.8) * s, c + Vector2(0.75, 0.65) * s, c + Vector2(0.75, -0.8) * s, c + Vector2(0, -0.6) * s, c + Vector2(0, 0.8) * s]), col, w, seed_v, 0.6)
		"bag":
			Ink.stroke(ci, PackedVector2Array([c + Vector2(-0.65, -0.3) * s, c + Vector2(0.65, -0.3) * s, c + Vector2(0.55, 0.8) * s, c + Vector2(-0.55, 0.8) * s, c + Vector2(-0.65, -0.3) * s]), col, w, seed_v, 0.6)
			var arc := PackedVector2Array()
			for k in 9:
				arc.append(c + Vector2(cos(PI + PI * k / 8.0) * 0.32, -0.3 + sin(PI + PI * k / 8.0) * 0.45) * s)
			Ink.stroke(ci, arc, col, w, seed_v + 4, 0.5)
		"hat":
			Ink.stroke(ci, PackedVector2Array([c + Vector2(-0.85, 0.5) * s, c + Vector2(0.85, 0.5) * s]), col, w + 1, seed_v, 0.5)
			Ink.stroke(ci, PackedVector2Array([c + Vector2(-0.45, 0.5) * s, c + Vector2(-0.4, -0.7) * s, c + Vector2(0.4, -0.7) * s, c + Vector2(0.45, 0.5) * s]), col, w, seed_v + 1, 0.5)
			Ink.stroke(ci, PackedVector2Array([c + Vector2(-0.43, 0.15) * s, c + Vector2(0.43, 0.15) * s]), Color("#d14b4b"), 5.0, seed_v + 2, 0.3)
		"cat":
			Ink.circle(ci, c + Vector2(0, 0.15) * s, 0.55 * s, col, w, seed_v, 0.8)
			Ink.stroke(ci, PackedVector2Array([c + Vector2(-0.5, -0.15) * s, c + Vector2(-0.45, -0.8) * s, c + Vector2(-0.1, -0.38) * s]), col, w, seed_v + 1, 0.4)
			Ink.stroke(ci, PackedVector2Array([c + Vector2(0.5, -0.15) * s, c + Vector2(0.45, -0.8) * s, c + Vector2(0.1, -0.38) * s]), col, w, seed_v + 2, 0.4)
			ci.draw_circle(c + Vector2(-0.2, 0.05) * s, 2.5, col)
			ci.draw_circle(c + Vector2(0.2, 0.05) * s, 2.5, col)
		"lens":
			Ink.circle(ci, c + Vector2(-0.15, -0.15) * s, 0.45 * s, col, w, seed_v, 0.6)
			Ink.stroke(ci, PackedVector2Array([c + Vector2(0.18, 0.18) * s, c + Vector2(0.7, 0.7) * s]), col, w + 2.0, seed_v + 1, 0.4)
		"trophy":
			# A cup on a little stand, with handles.
			Ink.stroke(ci, PackedVector2Array([c + Vector2(-0.5, -0.75) * s, c + Vector2(0.5, -0.75) * s, c + Vector2(0.4, -0.15) * s,
				c + Vector2(0.12, 0.15) * s, c + Vector2(-0.12, 0.15) * s, c + Vector2(-0.4, -0.15) * s, c + Vector2(-0.5, -0.75) * s]), col, w, seed_v, 0.5)
			Ink.stroke(ci, PackedVector2Array([c + Vector2(-0.5, -0.6) * s, c + Vector2(-0.8, -0.55) * s, c + Vector2(-0.65, -0.2) * s, c + Vector2(-0.42, -0.25) * s]), col, w - 0.5, seed_v + 1, 0.4)
			Ink.stroke(ci, PackedVector2Array([c + Vector2(0.5, -0.6) * s, c + Vector2(0.8, -0.55) * s, c + Vector2(0.65, -0.2) * s, c + Vector2(0.42, -0.25) * s]), col, w - 0.5, seed_v + 2, 0.4)
			Ink.stroke(ci, PackedVector2Array([c + Vector2(0, 0.15) * s, c + Vector2(0, 0.5) * s]), col, w, seed_v + 3, 0.3)
			Ink.stroke(ci, PackedVector2Array([c + Vector2(-0.4, 0.75) * s, c + Vector2(-0.3, 0.5) * s, c + Vector2(0.3, 0.5) * s, c + Vector2(0.4, 0.75) * s, c + Vector2(-0.4, 0.75) * s]), col, w, seed_v + 4, 0.4)
		"gear":
			Ink.circle(ci, c, 0.45 * s, col, w, seed_v, 0.5)
			Ink.circle(ci, c, 0.18 * s, col, w, seed_v + 1, 0.4)
			for k in 8:
				var d := Vector2.from_angle(TAU * k / 8.0)
				Ink.stroke(ci, PackedVector2Array([c + d * 0.45 * s, c + d * 0.72 * s]), col, w + 1.5, seed_v + k, 0.3)
