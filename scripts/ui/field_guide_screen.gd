class_name FieldGuideScreen
extends NotebookScreen
## The Field Guide: one entry per Scribble type. An entry fills in the first time you
## meet that Scribble (kept across every New Page) and counts how many you've beaten.
## A switch at the top shows Achievements instead.

var _page := "Scribbles"


func _init() -> void:
	super("Field Guide")
	Sketchbook.met_changed.connect(mark_dirty)
	Sketchbook.achievements_changed.connect(mark_dirty)


func rebuild() -> void:
	var switch := HBoxContainer.new()
	switch.add_theme_constant_override("separation", 10)
	body.add_child(switch)
	for page: String in ["Scribbles", "Achievements"]:
		var b := make_button(page, func() -> void:
			_page = page
			mark_dirty())
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.toggle_mode = true
		b.button_pressed = page == _page
		switch.add_child(b)
	if _page == "Achievements":
		_achievements()
	else:
		_scribbles()


func _achievements() -> void:
	var list: Array = Balance.data.get("achievements", [])
	add_note("%d of %d earned. Each pays a little Ink." % [Sketchbook.achieved.size(), list.size()], 1.0)
	for a: Dictionary in list:
		var done: bool = a["id"] in Sketchbook.achieved
		var row := VBoxContainer.new()
		row.add_theme_constant_override("separation", 0)
		var title := _line(("✓ " if done else "") + String(a["name"]) + "  ·  +%d Ink" % int(a["ink"]), 28, 1.0 if done else 0.75)
		row.add_child(title)
		var have := mini(Sketchbook.stat_value(a["stat"]), int(a["goal"]))
		row.add_child(_line("%s  (%d / %d)" % [a["desc"], have, int(a["goal"])], 21, 0.65))
		var bar := ProgressBar.new()
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(0, 8)
		bar.max_value = float(a["goal"])
		bar.value = float(have)
		row.add_child(bar)
		body.add_child(row)


func _scribbles() -> void:
	var ids: Array = []
	for id: String in Balance.data["enemies"]:
		if Balance.enemy(id).has("guide_order"):
			ids.append(id)
	ids.sort_custom(func(a: String, b: String) -> bool:
		return int(Balance.enemy(a)["guide_order"]) < int(Balance.enemy(b)["guide_order"]))
	var found := ids.filter(func(id: String) -> bool: return Sketchbook.met.has(id)).size()
	add_note("%d of %d Scribbles met. Entries stay across every page." % [found, ids.size()], 1.0)
	for id: String in ids:
		body.add_child(_entry(id))


func _entry(id: String) -> Control:
	var def := Balance.enemy(id)
	var known := Sketchbook.met.has(id)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)

	var frame := Control.new()
	frame.custom_minimum_size = Vector2(130, 160)
	frame.clip_contents = true
	row.add_child(frame)
	var fig := Enemy.new()
	fig.setup(id, 1)
	fig.portrait = true
	# Small Scribbles drawn bigger, the boss shrunk to fit the frame.
	var zoom := clampf(120.0 / fig.height, 0.75, 1.7)
	fig.scale = Vector2.ONE * zoom
	fig.position = Vector2(65, 150)
	fig.move_speed = fig.speed * 0.6 if known else 0.0
	if not known:
		fig.ink_color = Color(Ink.PLAYER, 0.18) # A faint silhouette until you meet it.
	frame.add_child(fig)

	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_theme_constant_override("separation", 2)
	row.add_child(text)
	var name_label := Label.new()
	name_label.text = String(def.get("name", id)) if known else "???"
	name_label.add_theme_font_size_override("font_size", 32)
	text.add_child(name_label)
	var first := int(def.get("guide_line", def.get("first_line", 1)))
	if known:
		text.add_child(_line(String(def.get("desc", "")), 22, 0.85))
		text.add_child(_line("Tip: " + String(def.get("tip", "")), 22, 0.85))
		text.add_child(_line("%d HP · hits for %s · from %s · beaten %d" % [int(def["hp"]),
			_num(float(def["damage"])), GameState.page_words(first), int(Sketchbook.met[id])], 20, 0.6))
	else:
		text.add_child(_line("Not met yet. Shows up around %s." % GameState.page_words(first), 22, 0.6))
	return row


func _line(t: String, size: int, alpha: float) -> Label:
	var l := Label.new()
	l.text = t
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", size)
	l.modulate.a = alpha
	return l


func _num(v: float) -> String:
	return str(int(v)) if is_equal_approx(v, round(v)) else "%.1f" % v
