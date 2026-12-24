class_name NotesStrip
extends Control
## The powers picked this Edition (Margin Notes), always in sight: a row of tiny sticky notes
## just under the top bar, each with its picture and "×2" when stacked. Tap the row to open
## NotesPanel with the big cards. Hidden while a notebook screen is open or nothing is picked.

signal tapped

const CHIP := 46.0
const GAP := 6.0
const COLORS := [Color("fff3a6"), Color("ffd6e0"), Color("cdeccf"), Color("d6e6ff")]

var _pop := {} ## Note id -> seconds since it was added (a new chip pops in).


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	GameState.notes_changed.connect(_on_notes_changed)
	Settings.changed.connect(queue_redraw) # night page: fresh colours
	_refresh()


func _on_notes_changed() -> void:
	for id in unique():
		if not _pop.has(id):
			_pop[id] = 0.0
			Audio.play("note_pop")
	_refresh()


func unique() -> Array[String]:
	var out: Array[String] = []
	for id in GameState.notes:
		if not String(id) in out:
			out.append(String(id))
	return out


func _refresh() -> void:
	var n := unique().size()
	size = Vector2(maxf(1.0, n * (CHIP + GAP)), CHIP + 8.0)
	custom_minimum_size = size
	queue_redraw()


## Redraws only while a new note is popping in (the chips themselves never move).
func _process(delta: float) -> void:
	var popping := false
	for id in _pop:
		if float(_pop[id]) < 0.5:
			popping = true
		_pop[id] = float(_pop[id]) + delta
	if popping and is_visible_in_tree():
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	# Mouse only: on phones a touch also arrives as a mouse click, so counting both fires twice.
	var tap: bool = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed
	if tap and not unique().is_empty():
		tapped.emit()
		accept_event()


func _draw() -> void:
	var ids := unique()
	for i in ids.size():
		var id := ids[i]
		var age := float(_pop.get(id, 9.0))
		var pop := 1.0 + 0.5 * sin(clampf(age / 0.4, 0.0, 1.0) * PI) if age < 0.4 else 1.0
		var c := Vector2(i * (CHIP + GAP) + CHIP * 0.5, CHIP * 0.5 + 4.0)
		draw_set_transform(c, (i % 3 - 1) * 0.06, Vector2.ONE * pop)
		var r := Rect2(Vector2(-CHIP * 0.5, -CHIP * 0.5), Vector2(CHIP, CHIP))
		draw_rect(Rect2(r.position + Vector2(2, 3), r.size), Color(0, 0, 0, 0.18))
		draw_rect(r, COLORS[i % COLORS.size()])
		NoteIcon.draw(self, id, Vector2.ZERO, CHIP * 0.32, 11 + i)
		var count := GameState.notes.count(id)
		if count > 1:
			var t := "×%d" % count
			var p := Vector2(CHIP * 0.5 - 4, CHIP * 0.5 - 2)
			draw_string_outline(Ink.FONT, p - Vector2(18, 0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, 5, Color.WHITE)
			draw_string(Ink.FONT, p - Vector2(18, 0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Ink.HIT)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
