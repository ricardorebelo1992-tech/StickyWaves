class_name PageFlip
extends Control
## Full-screen page turn: a fresh sheet sweeps in from the right with a curled
## edge, the game resets underneath while it covers the screen, then it fades.

signal covered

const DURATION := 1.4

var _t := -1.0
var _covered_sent := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func play() -> void:
	Audio.play("page", 0.0)
	_t = 0.0
	_covered_sent = false
	mouse_filter = Control.MOUSE_FILTER_STOP


## The sheet is sweeping across right now.
func playing() -> bool:
	return _t >= 0.0


func _process(delta: float) -> void:
	if _t < 0.0:
		return
	_t += delta / DURATION
	if _t >= 0.5 and not _covered_sent:
		_covered_sent = true
		covered.emit()
	if _t >= 1.0:
		_t = -1.0
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	queue_redraw()


func _draw() -> void:
	if _t < 0.0:
		return
	var w := size.x
	var h := size.y
	var sweep := clampf(_t / 0.5, 0.0, 1.0)
	sweep = 1.0 - pow(1.0 - sweep, 3.0)
	var alpha := 1.0 - clampf((_t - 0.6) / 0.4, 0.0, 1.0)
	var edge := w * (1.0 - sweep)
	# The new sheet, with its ruled lines and margin.
	draw_rect(Rect2(edge, 0, w - edge + 2, h), Color(Ink.PAPER, alpha))
	var y := 110.0
	while y < h:
		draw_line(Vector2(edge, y), Vector2(w, y), Color(Ink.RULE, Ink.RULE.a * alpha), 2.0)
		y += 44.0
	if edge < 64.0:
		draw_line(Vector2(64, 0), Vector2(64, h), Color(Ink.MARGIN, Ink.MARGIN.a * alpha), 2.0)
	# The curled leading edge: a shadow and a bright fold.
	if sweep < 1.0:
		var curl := 26.0 + 40.0 * sin(sweep * PI)
		for i in 6:
			draw_rect(Rect2(edge - curl - 6.0 * (i + 1), 0, 6, h), Color(0, 0, 0, 0.05 * (6 - i) / 6.0))
		var fold := PackedVector2Array([Vector2(edge, 0), Vector2(edge - curl, h * 0.08),
			Vector2(edge - curl, h * 0.92), Vector2(edge, h)])
		draw_colored_polygon(fold, Color("fffdf6"))
		Ink.line(self, fold, Color(Ink.PLAYER, 0.35), 2.0)
	if _t > 0.35 and _t < 0.85:
		var a := 1.0 - absf(_t - 0.6) / 0.25
		Ink.text(self, Vector2(w * 0.5, h * 0.45), GameState.edition_name(Sketchbook.pages), 72, Color(Ink.PLAYER, clampf(a, 0.0, 1.0)))
