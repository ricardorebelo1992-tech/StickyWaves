class_name BoonPicker
extends MarginNotesPicker
## The Boss Rush's breather: three small boons (plain Margin Notes kept only for the rush) as
## sticky notes with their picture and stat chips, no words. Tap one; if nobody taps, the first
## is taken. The next boss's page follows the pick.


func _connect() -> void:
	BossRush.boons_offered.connect(_on_offered)


func _take(id: String) -> void:
	BossRush.take_boon(id)


## The breather's chime already rang (BossRush.boss_down); the cards just come up.
func _open_sound() -> String:
	return ""


func _pick_sound() -> String:
	return "boon_pick"


func _auto(choices: Array) -> String:
	return String(choices[0])


func _heading() -> PackedStringArray:
	return PackedStringArray(["", ""])


func _card_text(_id: String) -> PackedStringArray:
	return PackedStringArray(["", ""])


## The whole card is pictures: the boon's icon big on the left, its stat chips big beside it.
func _card_film(id: String, local: Rect2, a: float) -> bool:
	NoteIcon.draw(self, id, Vector2(local.position.x + 96.0, 0), 58.0, 31)
	StatChips.draw_row(self, StatChips.for_note(id), Vector2(60, 4), 76.0, _t, a, clampf((_t - 0.15) / 0.45, 0.0, 1.0), Ink.DARK_INK, 31)
	return true


func _process(delta: float) -> void:
	if showing() and (not BossRush.active or Daily.ended):
		# The rush ended or was dropped under the cards: put them away (the result card, if any,
		# keeps the fight paused).
		_choices = []
		visible = false
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		BossRush.picking = false
		if not Daily.ended:
			_set_paused(false)
		return
	super._process(delta)
