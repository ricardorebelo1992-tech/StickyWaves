extends Node
## Builds the game: the paper page, the battlefield on top of it, and the UI.

var paper: Paper
var battlefield: Battlefield
var ui: GameUI


func _ready() -> void:
	randomize()
	paper = Paper.new()
	add_child(paper)
	battlefield = Battlefield.new()
	battlefield.name = "Battlefield"
	add_child(battlefield)
	var layer := CanvasLayer.new()
	add_child(layer)
	ui = GameUI.new()
	layer.add_child(ui)
	ui.coach.battlefield = battlefield
	battlefield.enemies_left_changed.connect(ui.hud.set_enemies_left)
	battlefield.page_event_changed.connect(ui.hud.set_page_event)
	battlefield.page_turn_needed.connect(func() -> void: ui.turn_page(func() -> void:
		battlefield.clear_stains()
		battlefield.recenter()))
	GameState.line_changed.connect(_on_line_changed)
	_on_line_changed.call_deferred(GameState.line)
	# Big finds (Legendary, Mythic, a first Epic) get their own moment over everything.
	var reveal_layer := CanvasLayer.new()
	reveal_layer.layer = 9
	add_child(reveal_layer)
	var reveal := RareReveal.new()
	reveal.name = "RareReveal"
	reveal_layer.add_child(reveal)
	var story := StoryPage.new()
	story.name = "StoryPage"
	reveal_layer.add_child(story)
	var found := FoundColourFx.new() # Volume 2: a boss's colour drips onto the palette
	found.name = "FoundColourFx"
	reveal_layer.add_child(found)
	var strip := StoryStrip.new()
	strip.name = "StoryStrip"
	reveal_layer.add_child(strip)
	var notes_picker := MarginNotesPicker.new()
	notes_picker.name = "MarginNotesPicker"
	reveal_layer.add_child(notes_picker)
	var boon_picker := BoonPicker.new() # the Boss Rush's breather
	boon_picker.name = "BoonPicker"
	reveal_layer.add_child(boon_picker)
	var path_picker := PathPicker.new()
	path_picker.name = "PathPicker"
	reveal_layer.add_child(path_picker)
	# The test-mode stand-in for a rewarded ad (only ever opened by the player's choice).
	var ad_card := AdCard.new()
	ad_card.name = "AdCard"
	reveal_layer.add_child(ad_card)
	Ads.card = ad_card
	# The animated launch card sits above everything and fades out on its own.
	var top := CanvasLayer.new()
	top.layer = 10
	top.process_mode = Node.PROCESS_MODE_ALWAYS # the cover and loading card run while the fight waits
	add_child(top)
	# The cover with the Play button: the first thing you see each time the app opens.
	if TitleScreen.wanted():
		var title := TitleScreen.new()
		title.name = "TitleScreen"
		title.theme = ui.theme # same notebook look as the game's screens
		_follow_theme(title)
		top.add_child(title)
	var loading := LoadingScreen.new()
	loading.name = "LoadingScreen"
	top.add_child(loading)
	GameState.offer_volume_choice.call_deferred() # beaten the Kraken before Volume 2 existed
	get_viewport().size_changed.connect(_layout)
	_layout()


## Keeps `c` in the UI's notebook look while it's up. Disconnected when it leaves: a lambda holding
## a freed node logs "Lambda capture at index 0 was freed" on every Settings.changed after (and each
## Book's paper change emits one).
func _follow_theme(c: Control) -> void:
	var retheme := func() -> void: c.theme = ui.theme
	Settings.changed.connect(retheme)
	c.tree_exiting.connect(func() -> void: Settings.changed.disconnect(retheme), CONNECT_ONE_SHOT)


## Centers the Doodle in the space between the HUD and the bottom tabs.
func _layout() -> void:
	var view := get_viewport().get_visible_rect().size
	var top := Hud.HEIGHT + ui.offset_top # under a phone's notch, the UI moves down
	var bottom := view.y - GameUI.NAV_HEIGHT + ui.offset_bottom
	var center := Vector2(view.x * 0.5, (top + bottom) * 0.5 + 30.0)
	battlefield.base_position = center
	battlefield.position = center
	battlefield.set_page_rect(Rect2(Vector2(0, top) - center, Vector2(view.x, bottom - top)))


var _world := -1

## Moving into a new notebook world turns the page to its paper and tells its story once.
var _book := -1

## Puts the page in this Book's theme; a theme with its own ink restyles the UI too.
func _set_theme(id: String) -> void:
	paper.set_theme(id)
	if Ink.apply_theme(BookTheme.get_theme(id)):
		Settings.changed.emit()

func _on_line_changed(at_line: int) -> void:
	if _book < 0 and maxi(Sketchbook.best_line_ever, GameState.best_line) > 1:
		GameState.show_note_once("books_and_pages", "Lines are now Pages: 10 Pages make a Book, with a boss on the last one. New Page is now New Edition.")
	var book := GameState.book_of(at_line)
	var new_book := _book >= 0 and book > _book
	_book = book
	var idx := GameState.world_index(at_line)
	if idx == _world:
		# Past the last world built so far, its paper carries on, but it's still a new Book.
		if new_book and battlefield.combat_active() and not Daily.active:
			GameState.announce("Book %d: %s, continued" % [book, String(GameState.world(at_line).get("name", ""))],
				{"kind": "book", "book": book, "world": String(GameState.world(at_line).get("id", "")), "continued": true})
		return
	var forward := _world >= 0 and idx > _world
	_world = idx
	var w := GameState.world(at_line)
	if w.is_empty():
		return
	if forward and battlefield.combat_active() and not Daily.swapping:
		ui.turn_page(func() -> void:
			# The paper of wherever the page is when the sheet covers it, not where it was when the
			# turn began: an erase setback or another Line change can land in between.
			_set_theme(String(GameState.world().get("theme", "notebook")))
			battlefield.clear_stains()
			battlefield.recenter())
		GameState.announce("Book %d: %s" % [GameState.book_of(GameState.line), w["name"]],
			{"kind": "book", "book": GameState.book_of(GameState.line), "world": String(w.get("id", ""))})
	else:
		_set_theme(String(w.get("theme", "notebook")))
	if int(w.get("volume", 1)) == 2:
		# Volume 2 opens with its own strip first: ink soaks through, the Doodle wakes on the back.
		GameState.show_strip_once("story_volume_2", {"kind": "volume", "world": String(w["id"])})
	GameState.show_strip_once("story_" + String(w["id"]), {"kind": "open", "world": String(w["id"])})
