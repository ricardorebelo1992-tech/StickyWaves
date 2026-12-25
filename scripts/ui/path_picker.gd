class_name PathPicker
extends MarginNotesPicker
## The path fork: "Which way?" Before Page 7 of each Book, pick how that page goes (a
## Treasure, Challenge or Rest Page). Same sticky-note cards as the Margin Notes; it waits
## for those to be picked first. If nobody taps, the first path is taken.

var _notes: MarginNotesPicker


func _connect() -> void:
	GameState.paths_offered.connect(_on_offered)
	_notes = get_parent().get_node_or_null("MarginNotesPicker")


func _waits_for() -> bool:
	return _notes != null and _notes.showing()


func _auto_seconds() -> float:
	return float(Balance.section("page_paths").get("auto_pick_seconds", 8.0))


func _take(id: String) -> void:
	GameState.take_path(id)


func _auto(choices: Array) -> String:
	return String(choices[0])


func _heading() -> PackedStringArray:
	return PackedStringArray(["Which way?", ""])


func _card_color(i: int, id: String) -> Color:
	return Color(String(GameState.path_def(id).get("color", COLORS[i % COLORS.size()].to_html())))


func _card_text(id: String) -> PackedStringArray:
	var def := GameState.path_def(id)
	return PackedStringArray([String(def.get("name", id)), String(def.get("desc", ""))])


func _card_chips(id: String) -> Array:
	return StatChips.for_path(id)


## Each path as a picture: a chest spilling open, a red "!" under a crown, a beating heart.
func _card_icon(id: String, at: Vector2, _a: float) -> bool:
	path_picture(self, id, at, 44.0, _t)
	return true


static func path_picture(ci: CanvasItem, id: String, at: Vector2, r: float, t: float) -> void:
	match id:
		"treasure":
			Pics.chest(ci, at + Vector2(0, r * 0.2), r * 1.1, 0.5 + 0.5 * sin(t * 3.0), 61)
		"challenge":
			HintPics._bang(ci, at + Vector2(0, r * 0.25), r * (0.62 + 0.05 * sin(t * 6.0)))
			Pics.crown(ci, at + Vector2(0, -r * 0.6), r * 0.9, 62)
		"rest":
			NoteIcon._heart(ci, at, r * (0.75 + 0.06 * sin(t * 6.0)), NoteIcon.HEART, 63)
			HintPics._up_arrow(ci, at + Vector2(r * 0.7, -r * 0.5), r * 0.45, Pics.GREEN, 1.0)
		_:
			HintPics._bang(ci, at, r * 0.6)
