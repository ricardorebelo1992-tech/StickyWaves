class_name NotesPanel
extends Control
## The powers picked this Edition as big sticky notes: each with its picture, a short name and
## its number ("+15%"), "×2" when stacked. Opened by tapping NotesStrip; tap anywhere to close.
## The fight pauses while it's open.

const CARD := Vector2(300, 220)
const COLORS := [Color("fff3a6"), Color("ffd6e0"), Color("cdeccf"), Color("d6e6ff")]

var _t := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func open() -> void:
	_t = 0.0
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_set_paused(true)
	Audio.play("panel_open")


func close() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_set_paused(false)


func _set_paused(on: bool) -> void:
	if DisplayServer.get_name() == "headless":
		return
	get_tree().paused = on


func _gui_input(event: InputEvent) -> void:
	var tap: bool = (event is InputEventMouseButton and event.pressed) or (event is InputEventScreenTouch and event.pressed)
	if tap and _t > 0.25:
		Audio.play("page")
		close()
		accept_event()


func _process(delta: float) -> void:
	if visible:
		_t += delta
		queue_redraw()


## The note's headline number, e.g. "+15%" (the first effect, as a percent where it is one).
static func headline(id: String) -> String:
	var desc := String(GameState.note_def(id).get("desc", ""))
	var m := RegEx.create_from_string("[+-]?\\d+%")
	var found := m.search(desc)
	if found:
		return found.get_string()
	return ""


func _draw() -> void:
	var view := size
	var a := clampf(_t / 0.2, 0.0, 1.0)
	draw_rect(Rect2(Vector2.ZERO, view), Color(0, 0, 0, 0.55 * a))
	var ids: Array[String] = []
	for id in GameState.notes:
		if not String(id) in ids:
			ids.append(String(id))
	var cols := 2
	var gap := 24.0
	var rows := ceili(ids.size() / float(cols))
	var total := Vector2(cols * CARD.x + (cols - 1) * gap, rows * CARD.y + (rows - 1) * gap)
	var origin := (view - total) * 0.5 + Vector2(0, 30)
	for i in ids.size():
		var id := ids[i]
		var col := i % cols
		var row := i / cols
		var drop := clampf((_t - i * 0.05) / 0.25, 0.0, 1.0)
		var c := origin + Vector2(col * (CARD.x + gap), row * (CARD.y + gap)) + CARD * 0.5 + Vector2(0, (1.0 - drop) * -50.0)
		draw_set_transform(c, ((i * 7) % 5 - 2) * 0.012, Vector2.ONE)
		var local := Rect2(-CARD * 0.5, CARD)
		draw_rect(Rect2(local.position + Vector2(5, 6), local.size), Color(0, 0, 0, 0.2 * drop))
		draw_rect(local, Color(COLORS[i % COLORS.size()], drop))
		draw_rect(Rect2(Vector2(-36, local.position.y - 10), Vector2(72, 22)), Color(1, 1, 1, 0.55 * drop)) # tape
		NoteIcon.draw(self, id, Vector2(0, -34), 52.0, 21 + i)
		var big := headline(id)
		var name := String(GameState.note_def(id).get("name", id))
		if big != "":
			Ink.text(self, Vector2(0, 62), big, 40, Color(Ink.DARK_INK, drop))
			Ink.text(self, Vector2(0, 96), name, 22, Color(Ink.DARK_INK, 0.7 * drop))
		else:
			Ink.text(self, Vector2(0, 74), name, 28, Color(Ink.DARK_INK, drop))
		var count := GameState.notes.count(id)
		if count > 1:
			var t := "×%d" % count
			draw_string_outline(Ink.FONT, Vector2(local.end.x - 64, local.position.y + 44), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 36, 6, Color.WHITE)
			draw_string(Ink.FONT, Vector2(local.end.x - 64, local.position.y + 44), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 36, Ink.HIT)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
