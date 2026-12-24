class_name FieldGuideScreen
extends NotebookScreen
## The Field Guide: one entry per Scribble type. An entry fills in the first time you
## meet that Scribble (kept across every New Page) and counts how many you've beaten.
## Each entry is a picture card (see GuideCard). A switch at the top shows Achievements instead.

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
	var ids := guide_ids()
	var found := ids.filter(func(id: String) -> bool: return Sketchbook.met.has(id)).size()
	var count := add_note("%d / %d met" % [found, ids.size()], 1.0)
	count.tooltip_text = "Scribbles met. Entries stay across every page."
	count.mouse_filter = Control.MOUSE_FILTER_PASS
	# Picture cards three to a row; each boss breaks the row with a wide card of its own.
	var grid: GridContainer = null
	for id: String in ids:
		var card := GuideCard.new(id)
		if card.boss:
			body.add_child(card)
			grid = null
			continue
		if grid == null:
			grid = add_grid()
		grid.add_child(card)


## Every Scribble with a Field Guide entry, in guide order.
static func guide_ids() -> Array:
	var ids: Array = []
	for id: String in Balance.data["enemies"]:
		if Balance.enemy(id).has("guide_order"):
			ids.append(id)
	ids.sort_custom(func(a: String, b: String) -> bool:
		return int(Balance.enemy(a)["guide_order"]) < int(Balance.enemy(b)["guide_order"]))
	return ids


func _line(t: String, size: int, alpha: float) -> Label:
	var l := Label.new()
	l.text = t
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", size)
	l.modulate.a = alpha
	return l
