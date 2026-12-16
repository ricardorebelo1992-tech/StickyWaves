class_name SketchbookScreen
extends NotebookScreen
## The Sketchbook: spend Ink on permanent upgrades, and flip to a New Page.

signal new_page_requested

const CATEGORIES := ["Combat", "Survival", "Economy", "Luck", "Meta"]

var _confirming := false


func _init() -> void:
	super("The Sketchbook")
	Sketchbook.ink_changed.connect(func(_i: int) -> void: mark_dirty())
	Sketchbook.ranks_changed.connect(mark_dirty)
	GameState.line_changed.connect(func(_l: int) -> void: mark_dirty())
	GameState.page_started.connect(mark_dirty)


func rebuild() -> void:
	add_note("You have %d Ink. Beat Eraser Spawn (every 10 Lines) or flip to a New Page for more.\nUpgrades last forever, across every page." % Sketchbook.ink, 1.0)

	add_section("New Page")
	var payout := GameState.new_page_ink()
	var min_line := int(Balance.section("new_page")["min_line"])
	add_note("This is page %d. Furthest on this page: Line %d (best ever: Line %d).\nFlipping back to Line 1 resets shavings and weapons, but keeps your Ink and upgrades. %s" % [
		Sketchbook.pages, GameState.page_best, Sketchbook.best_line_ever,
		"The further this page gets, the more Ink the flip pays." if payout > 0 else "Reach Line %d on this page and flipping pays Ink." % min_line])
	var label := "Flip to a New Page" + (": +%d Ink" % payout if payout > 0 else "")
	var flip := make_button("Tap again to flip the page" if _confirming else label, _on_flip)
	if _confirming:
		flip.add_theme_color_override("font_color", Ink.HIT)
	body.add_child(flip)

	for cat: String in CATEGORIES:
		add_section(cat)
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 10)
		grid.add_theme_constant_override("v_separation", 10)
		body.add_child(grid)
		for e: Dictionary in Sketchbook.entries():
			if e["category"] == cat:
				var card := SketchCard.new(e["id"])
				card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				grid.add_child(card)


func _on_flip() -> void:
	if not _confirming:
		_confirming = true
		mark_dirty()
		get_tree().create_timer(3.0).timeout.connect(func() -> void:
			if _confirming:
				_confirming = false
				mark_dirty())
		return
	_confirming = false
	mark_dirty()
	new_page_requested.emit()
