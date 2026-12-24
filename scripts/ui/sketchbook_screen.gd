class_name SketchbookScreen
extends NotebookScreen
## The Sketchbook: spend Ink on permanent upgrades, and start a New Edition (the prestige reset).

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
	body.add_child(_ink_header())

	var flip := NewEditionButton.new()
	flip.payout = GameState.new_page_ink()
	flip.confirming = _confirming
	var min_line := int(Balance.section("new_page")["min_line"])
	flip.tooltip_text = "%s · %s (best ever: %s)\nStart again from Book 1, Page 1.\nResets shavings and weapons; keeps Ink and upgrades.%s" % [
		GameState.edition_name(Sketchbook.pages), GameState.page_words(GameState.page_best), GameState.page_words(Sketchbook.best_line_ever),
		"" if flip.payout > 0 else "\nPays Ink once this Edition reaches %s." % GameState.page_words(min_line)]
	flip.pressed.connect(_on_flip)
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


## Your Ink, as a big drop and a number.
func _ink_header() -> Control:
	var head := Control.new()
	head.custom_minimum_size = Vector2(0, 64)
	head.tooltip_text = "Ink: beat a boss or start a New Edition for more.\nUpgrades last forever."
	head.draw.connect(func() -> void:
		Pics.ink_drop(head, Vector2(26, 32), 52.0, 3)
		head.draw_string(Ink.FONT, Vector2(60, 52), Pics.group(Sketchbook.ink), HORIZONTAL_ALIGNMENT_LEFT, -1, 52, Ink.PLAYER))
	return head
