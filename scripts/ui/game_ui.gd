class_name GameUI
extends Control
## All interface on top of the page: the HUD, the bottom tabs, and the
## notebook screens (Margin, Pencil Case, Sketchbook). The fight keeps running
## behind every screen, since The Last Doodle is an idle game.

const NAV_HEIGHT := 156.0
## Tab name, icon, sticky-note color.
const TABS := [
	["Margin", "sword", Color("#ffd1dc")],
	["Pencil Case", "pencil", Color("#c9f0d2")],
	["Sketchbook", "book", Color("#cfe3ff")],
	["Field Guide", "lens", Color("#e6d4ff")],
	["Bookshop", "bag", Color("#ffe0b8")],
	["Hall of Fame", "trophy", Color("#fff3a6")],
]
const TILTS := [-0.03, 0.025, -0.015, 0.03, -0.025, 0.02, -0.02]

var hud: Hud
var _screens: Dictionary = {}
var _tab_buttons: Dictionary = {}
var _current_tab := "Page"
## What the running page turn does while it covers the screen instead of a New Edition. A turn asked
## for while one is already sweeping adds to the list (a Book change, an erase and a Daily start can
## overlap): none of them is dropped.
var _turn_only: Array[Callable] = []
var _page_flip: PageFlip
var _gear: SettingsGear
var _hint: HintNote
var coach: Coach
var notes_strip: NotesStrip
var notes_panel: NotesPanel
var daily_card: DailyCard
var rush_card: RushCard
## A pretend notch and gesture bar (top, bottom inset in UI units) for tests and captures on
## a desktop; negative = use the real device's.
static var fake_insets := Vector2(-1, -1)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_keep_clear_of_notch()
	get_viewport().size_changed.connect(_keep_clear_of_notch)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = _build_theme()

	hud = Hud.new()
	hud.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	hud.custom_minimum_size = Vector2(0, Hud.HEIGHT)
	add_child(hud)

	_screens["Margin"] = _add_screen(MarginScreen.new())
	_screens["Pencil Case"] = _add_screen(PencilCaseScreen.new())
	var sketchbook := SketchbookScreen.new()
	sketchbook.new_page_requested.connect(_flip_page)
	_screens["Sketchbook"] = _add_screen(sketchbook)
	_screens["Field Guide"] = _add_screen(FieldGuideScreen.new())
	var shop := BookshopScreen.new()
	shop.studio_requested.connect(open_studio)
	_screens["Bookshop"] = _add_screen(shop)
	_screens["Hall of Fame"] = _add_screen(HallOfFameScreen.new())
	_screens["Settings"] = _add_screen(SettingsScreen.new())
	_screens["Bookshelf"] = _add_screen(BookshelfScreen.new())
	# The page itself (the fight) is what's showing when no screen is open.
	for key: String in _screens:
		(_screens[key] as NotebookScreen).close_requested.connect(_show_screen.bind("Page"))

	_build_nav()
	# Picture announcements fly into the tab where the new thing lives.
	hud.tab_center = func(tab: String) -> Vector2:
		return (_tab_buttons[tab] as Control).get_global_rect().get_center() if _tab_buttons.has(tab) else Vector2.INF
	_build_gear()
	# Tapping the "Book 2 · Page 4" heading opens the Bookshelf.
	var heading_tap := Control.new()
	heading_tap.position = Vector2(80, 8)
	heading_tap.size = Vector2(380, 100)
	heading_tap.mouse_filter = Control.MOUSE_FILTER_STOP
	heading_tap.tooltip_text = "Open the Bookshelf"
	heading_tap.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			Audio.play("page")
			_show_screen("Bookshelf")
			heading_tap.accept_event())
	add_child(heading_tap)
	_hint = HintNote.new()
	add_child(_hint)
	# The powers picked this Edition, under the top bar; tap for the big cards.
	notes_strip = NotesStrip.new()
	notes_strip.position = Vector2(18, Hud.HEIGHT + 4)
	add_child(notes_strip)
	notes_panel = NotesPanel.new()
	add_child(notes_panel)
	notes_strip.tapped.connect(notes_panel.open)
	# Daily Doodles: a little sticky note under the gear; tap for today's three goals.
	var goals_card := GoalsCard.new()
	var goals_button := GoalsButton.new()
	goals_button.position = Vector2(2, 80)
	goals_button.size = Vector2(76, 76)
	goals_button.tapped.connect(goals_card.open)
	add_child(goals_button)
	add_child(goals_card)
	# The Daily Page: a calendar sheet under it (after Book 1); the card shows today's twist.
	daily_card = DailyCard.new()
	var daily_button := DailyButton.new()
	daily_button.position = DailyBar.FLAG.position
	daily_button.size = DailyBar.FLAG.size
	daily_button.tapped.connect(daily_card.open_intro)
	add_child(daily_button)
	var daily_bar := DailyBar.new()
	daily_bar.give_up.connect(func() -> void: Daily.end_run())
	add_child(daily_bar)
	add_child(daily_card)
	daily_card.play_requested.connect(func() -> void:
		_show_screen("Page")
		turn_page(Daily.start))
	daily_card.done.connect(func(again: bool) -> void:
		turn_page(func() -> void:
			Daily.restore()
			if again:
				Daily.start()))
	Daily.run_ended.connect(daily_card.open_result)
	# The Boss Rush (after the last Book's boss): a skull-and-crown book under the calendar.
	rush_card = RushCard.new()
	var rush_button := RushButton.new()
	rush_button.position = DailyBar.FLAG.position + Vector2(0, DailyBar.FLAG.size.y + 4)
	rush_button.size = DailyBar.FLAG.size
	rush_button.tapped.connect(rush_card.open_intro)
	add_child(rush_button)
	add_child(rush_card)
	rush_card.play_requested.connect(func() -> void:
		_show_screen("Page")
		turn_page(BossRush.start))
	rush_card.done.connect(func(again: bool) -> void:
		turn_page(func() -> void:
			Daily.restore()
			if again:
				BossRush.start()))
	BossRush.run_ended.connect(rush_card.open_result)
	GameState.hint_requested.connect(func(id: String, text: String) -> void: _hint.show_hint(text, id))
	# First-time hints without words (a ghost finger, a glowing tab); the ghost stick under the
	# Doodle replaces the old "move" note.
	coach = Coach.new()
	coach.name = "Coach"
	coach.ui = self
	coach.busy = _coach_busy
	add_child(coach)
	Settings.changed.connect(func() -> void: theme = _build_theme())
	# Shavings earned while away: shown on a "Welcome back!" note (with the optional ad).
	if SaveGame.offline_amount > 0:
		show_welcome_back(SaveGame.offline_amount)
	SaveGame.offline_paid.connect(show_welcome_back)
	_page_flip = PageFlip.new()
	add_child(_page_flip)
	move_child(coach, _page_flip.get_index()) # Over the tabs and screens, under the page turn.
	_page_flip.covered.connect(_on_page_covered)
	GameState.loot_changed.connect(_update_badges)
	GameState.loadout_changed.connect(_update_badges)
	Sketchbook.met_changed.connect(_update_badges)
	Sketchbook.achievements_changed.connect(_update_badges)
	_update_badges()


func _add_screen(screen: Control) -> Control:
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.offset_top = Hud.HEIGHT
	screen.offset_bottom = -NAV_HEIGHT
	screen.offset_left = 80
	screen.offset_right = -20
	screen.visible = false
	add_child(screen)
	return screen


## The bottom strip: sticky notes stuck along the page's edge. The fight is always the
## default view: there's no tab for it; a screen closes back to it (its tab again, or the
## dog-ear in its corner). The strip scrolls sideways if more tabs are added.
func _build_nav() -> void:
	var edge := ColorRect.new()
	edge.color = Color(Ink.PAPER, 0.94)
	edge.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	edge.offset_top = -NAV_HEIGHT
	edge.mouse_filter = Control.MOUSE_FILTER_STOP # Taps on the bar never reach the page.
	add_child(edge)
	Settings.changed.connect(func() -> void: edge.color = Color(Ink.PAPER, 0.94))
	var line := ColorRect.new()
	line.color = Color(Ink.PLAYER, 0.45)
	line.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	line.offset_top = -NAV_HEIGHT
	line.offset_bottom = -NAV_HEIGHT + 2
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(line)
	Settings.changed.connect(func() -> void: line.color = Color(Ink.PLAYER, 0.45))

	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	scroll.offset_top = -NAV_HEIGHT - StickyTab.LIFT + 4
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.scroll_deadzone = 12
	add_child(scroll)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	scroll.add_child(row)
	for i in TABS.size():
		var tab: Array = TABS[i]
		var note := StickyTab.new(tab[0], tab[1], tab[2], TILTS[i % TILTS.size()])
		note.tapped.connect(_show_screen.bind(tab[0]))
		note.active = false
		row.add_child(note)
		_tab_buttons[tab[0]] = note


## The Settings gear, top right just under the HUD.
func _build_gear() -> void:
	var gear := SettingsGear.new()
	# Top-left corner, in the page's margin left of the red line.
	gear.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	# An 80 px tap area: easy to hit with a thumb, even though the gear is drawn smaller.
	gear.offset_left = 0
	gear.offset_right = 80
	gear.offset_top = 0
	gear.offset_bottom = 80
	gear.tapped.connect(_show_screen.bind("Settings"))
	add_child(gear)
	_gear = gear


## The "Welcome back!" note for shavings earned while away (one at a time).
func show_welcome_back(amount: int) -> void:
	SaveGame.offline_amount = 0
	var old := get_node_or_null("WelcomeBack")
	if old:
		old.free()
	var note := WelcomeBack.new(amount)
	note.name = "WelcomeBack"
	add_child(note)
	if _page_flip:
		move_child(note, _page_flip.get_index()) # Under the page-turn sheet.


## The Doodle Studio covers the whole screen (tabs too) and pauses the fight while it's open.
func open_studio() -> void:
	if get_node_or_null("DoodleStudio"):
		return
	var studio := DoodleStudio.new()
	studio.name = "DoodleStudio"
	add_child(studio)


## The phone's camera notch / cutout at the top and gesture bar at the bottom, in this UI's
## units (the game runs full screen, so the system leaves them to us). Zero off phones.
func safe_insets() -> Vector2:
	if fake_insets.x >= 0.0:
		return fake_insets
	if not OS.has_feature("mobile"):
		return Vector2.ZERO
	var win := DisplayServer.window_get_size()
	var safe := DisplayServer.get_display_safe_area()
	if win.y <= 0 or safe.size.y <= 0:
		return Vector2.ZERO
	var k := get_viewport().get_visible_rect().size.y / float(win.y)
	return Vector2(clampf(safe.position.y * k, 0.0, 120.0), clampf((win.y - safe.end.y) * k, 0.0, 80.0))


## The whole UI (HUD, tabs, screens, cards) sits inside the safe area; the page shows under
## the notch.
func _keep_clear_of_notch() -> void:
	var s := safe_insets()
	offset_top = s.x
	offset_bottom = -s.y


## "Page" when the fight is showing, else the open screen's name.
func current_tab() -> String:
	return _current_tab


func tab_button(tab: String) -> Control:
	return _tab_buttons.get(tab) as Control


func screen(tab: String) -> Control:
	return _screens.get(tab) as Control


## Something else holds the stage: the Coach waits (a card, a story, a page turn, a hint note).
func _coach_busy() -> bool:
	if get_tree().paused or _hint.visible or _page_flip.playing():
		return true
	for n: String in ["WelcomeBack", "DoodleStudio"]:
		if get_node_or_null(n) != null:
			return true
	for c: Control in [notes_panel, daily_card]:
		if c.visible:
			return true
	var main := get_tree().root.get_node_or_null("Main")
	if main != null:
		for n: String in ["RareReveal", "StoryPage", "StoryStrip", "MarginNotesPicker", "PathPicker", "AdCard"]:
			var o := main.find_child(n, true, false) as CanvasItem
			if o != null and o.visible:
				return true
	return false


## Back (Android) and Esc (computer): close the info window, then the open page, never the game.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		go_back()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and go_back():
		get_viewport().set_input_as_handled()


func go_back() -> bool:
	if HoldInfo.go_back():
		return true
	var scr: NotebookScreen = _screens.get(_current_tab) as NotebookScreen
	if scr == null or not scr.visible:
		return false
	if not scr.go_back():
		_show_screen("Page")
	return true


## Tapping the tab that is already open closes it and goes back to the Page.
func _show_screen(tab: String) -> void:
	if tab == _current_tab:
		tab = "Page"
	_current_tab = tab
	for key: String in _tab_buttons:
		(_tab_buttons[key] as StickyTab).active = key == tab
	_gear.active = tab == "Settings"
	for key: String in _screens:
		(_screens[key] as Control).visible = key == tab
	notes_strip.visible = tab == "Page"
	if tab == "Field Guide" and Sketchbook.unread_guide:
		Sketchbook.unread_guide = false
		_update_badges()


func _flip_page() -> void:
	if Daily.active:
		return # No New Edition from inside the Daily Page or a Boss Rush.
	_turn_only.clear()
	_page_flip.play()


## Plays the page turn without starting a New Page; `on_covered` runs while
## the sheet hides the screen (used after the Doodle is erased).
func turn_page(on_covered: Callable) -> void:
	_turn_only.append(on_covered)
	_page_flip.play()


## The sheet covers the screen: reset the run underneath and go back to the fight.
func _on_page_covered() -> void:
	if not _turn_only.is_empty():
		var calls := _turn_only.duplicate()
		_turn_only.clear()
		for c: Callable in calls:
			if c.is_valid():
				c.call()
		return
	GameState.new_page()
	_current_tab = ""
	_show_screen("Page")
	GameState.announce("%s · Book 1, Page 1" % GameState.edition_name(Sketchbook.pages),
		{"kind": "edition", "name": GameState.edition_name(Sketchbook.pages).get_slice(" ", 0)})


## Flags the Pencil Case tab while a weapon could be merged up a rarity.
func _update_badges() -> void:
	(_tab_buttons["Pencil Case"] as StickyTab).badge = not GameState.any_mergeable().is_empty()
	if _current_tab == "Field Guide":
		Sketchbook.unread_guide = false # Already looking at it.
	(_tab_buttons["Field Guide"] as StickyTab).badge = Sketchbook.unread_guide


static func paper_box() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(Ink.PAPER, 0.96)
	sb.border_color = Ink.PLAYER
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(28)
	sb.shadow_color = Color(0, 0, 0, 0.15)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(3, 4)
	return sb


func _build_theme() -> Theme:
	var t := Theme.new()
	t.default_font = Ink.FONT
	t.default_font_size = 30
	t.set_color("font_color", "Label", Ink.PLAYER)
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		t.set_color(state, "Button", Ink.PLAYER)
	var normal := paper_box()
	normal.set_content_margin_all(8)
	normal.shadow_size = 0
	normal.bg_color = Ink.PAPER
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color("fff07a") if not Ink.night else Color("6b5f1e")
	pressed.set_border_width_all(4)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Ink.PAPER.lerp(Color.WHITE, 0.25) if not Ink.night else Ink.PAPER.lightened(0.08)
	t.set_stylebox("normal", "Button", normal)
	t.set_stylebox("hover", "Button", hover)
	t.set_stylebox("pressed", "Button", pressed)
	t.set_stylebox("hover_pressed", "Button", pressed)
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	var disabled := normal.duplicate() as StyleBoxFlat
	disabled.border_color = Color(Ink.PLAYER, 0.3)
	t.set_stylebox("disabled", "Button", disabled)
	t.set_color("font_disabled_color", "Button", Color(Ink.PLAYER, 0.35))
	t.set_font_size("font_size", "Button", 26)
	return t
