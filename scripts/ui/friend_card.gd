class_name FriendCard
extends Button
## A Doodle Friend in the Margin: a tiny looping picture of what it does, its name and level,
## or how to unlock it (a picture of the boss to beat and its Book, when it's a boss).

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
	if unlocked or not def.has("unlock_boss"): # A boss to beat is shown as its picture alone.
		box.add_child(_label(title, 24 if title.length() <= 16 else 20)) # Long names stay on one line.
	if unlocked:
		box.add_child(_label("Level %d" % int(Sketchbook.friends[id]) + (" · along" if Sketchbook.friend == id else ""), 19))
	elif def.has("unlock_boss"):
		box.add_child(UnlockPic.new(String(def["unlock_boss"]), floori((int(def["unlock_goal"]) - 2) / float(GameState.PAGES_PER_BOOK)) + 1))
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


## How to unlock a friend, as a picture: the boss to beat (a dark silhouette until you've met it)
## standing beside its Book, a little closed book with the Book's number on the cover.
class UnlockPic extends Control:
	var book := 1
	var _boss: Enemy

	func _init(boss_id: String, b: int) -> void:
		book = b
		custom_minimum_size = Vector2(0, 58)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_boss = Enemy.new()
		_boss.setup(boss_id, 1)
		_boss.portrait = true
		_boss.move_speed = 0.0
		if not Sketchbook.met.has(boss_id):
			var m := ShaderMaterial.new()
			m.shader = GuideCard.SILHOUETTE
			m.set_shader_parameter("tint", Color(0.25, 0.25, 0.27))
			_boss.material = m
		var wide := float(GuideCard.WIDE.get(String(Balance.enemy(boss_id).get("body", "")), 1.2))
		_boss.scale = Vector2.ONE * clampf(minf(52.0 / maxf(_boss.height, 1.0), 72.0 / (maxf(_boss.height, 1.0) * wide)), 0.05, 1.0)
		add_child(_boss)
		resized.connect(func() -> void: _boss.position = Vector2(size.x * 0.5 + 24.0, size.y - 4.0))

	func _draw() -> void:
		var s := Ink.boil_seed(31 + book)
		var ink := Ink.PLAYER
		var r := Rect2(size.x * 0.5 - 60.0, size.y - 48.0, 34.0, 44.0)
		var col := Color.from_hsv(fmod(book * 0.13, 1.0), 0.45, 0.85)
		draw_rect(r, col)
		Ink.stroke(self, PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position]), ink, 2.0, s, 0.4)
		Ink.stroke(self, PackedVector2Array([r.position + Vector2(5, 0), Vector2(r.position.x + 5, r.end.y)]), Color(ink, 0.5), 1.4, s + 1, 0.2)
		Ink.text(self, r.get_center() + Vector2(3, 9), str(book), 24, ink)
