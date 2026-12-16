class_name HallOfFameScreen
extends NotebookScreen
## Hall of Fame: the furthest pages players have reached. For now it shows your own
## records; other players' best runs need online saves, which aren't decided yet.

func _init() -> void:
	super("Hall of Fame")
	GameState.line_changed.connect(func(_l: int) -> void: mark_dirty())


func rebuild() -> void:
	add_section("Your best")
	var best := maxi(Sketchbook.best_line_ever, GameState.best_line)
	var rows := [
		["Furthest page", "%s (page %d)" % [GameState.page_words(best), best]],
		["Now", "%s · %s" % [GameState.edition_name(Sketchbook.pages), GameState.page_words(GameState.line)]],
		["Editions finished", str(Sketchbook.pages - 1)],
		["Scribbles erased", str(Sketchbook.stat_value("kills"))],
	]
	for r in rows:
		var row := HBoxContainer.new()
		var name_l := Label.new()
		name_l.text = String(r[0])
		name_l.add_theme_font_size_override("font_size", 28)
		name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_l)
		var value := Label.new()
		value.text = String(r[1])
		value.add_theme_font_size_override("font_size", 28)
		row.add_child(value)
		body.add_child(row)
	add_section("Other Doodlers")
	add_note("Soon you'll see how far other players' Doodles got, and where you rank.", 0.7)
