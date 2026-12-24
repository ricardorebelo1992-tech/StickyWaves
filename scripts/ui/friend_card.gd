class_name FriendCard
extends Button
## A Doodle Friend in the Margin: a tiny looping picture of what it does, its name and level,
## or how to unlock it.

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
	frame.custom_minimum_size = Vector2(0, FriendDemo.GROUND + 8)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(frame)
	# What it does, as a tiny looping picture (faded until it's unlocked).
	var demo := FriendDemo.new(id)
	if not unlocked:
		demo.modulate = Color(1, 1, 1, 0.3)
	frame.add_child(demo)
	frame.resized.connect(func() -> void: demo.position.x = (frame.size.x - FriendDemo.W) * 0.5)
	var title := String(def["name"]) if unlocked else "???"
	box.add_child(_label(title, 24 if title.length() <= 16 else 20)) # Long names stay on one line.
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
