class_name FriendCard
extends Button
## A Doodle Friend in the Margin: its doodle (idling), name and level, or how to unlock it.

var friend_id := ""


func _init(id: String) -> void:
	friend_id = id
	toggle_mode = true
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = Vector2(176, 176)
	var def: Dictionary = Balance.data["friends"][id]
	var unlocked := Sketchbook.friends.has(id)
	disabled = not unlocked
	button_pressed = unlocked and Sketchbook.friend == id
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 0)
	add_child(box)
	var frame := Control.new()
	frame.custom_minimum_size = Vector2(0, 70)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(frame)
	var fig := DoodleFriend.new()
	fig.friend_id = id
	fig.portrait = true
	fig.scale = Vector2.ONE * 1.5
	fig.position = Vector2(80, 62)
	if not unlocked:
		fig.modulate = Color(1, 1, 1, 0.2)
	frame.add_child(fig)
	box.add_child(_label(def["name"] if unlocked else "???", 24))
	if unlocked:
		box.add_child(_label("Level %d" % int(Sketchbook.friends[id]) + (" · along" if Sketchbook.friend == id else ""), 19))
	else:
		box.add_child(_label(String(def["unlock_text"]), 18))


func _label(text: String, font_size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", font_size)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l
