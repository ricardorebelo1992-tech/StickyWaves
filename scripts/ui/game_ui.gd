class_name GameUI
extends Control
## All interface on top of the page: the HUD, the bottom tabs, and the
## notebook screens (Margin, Pencil Case, Sketchbook). The fight keeps running
## behind every screen, since The Last Doodle is an idle game.

const NAV_HEIGHT := 110.0
const TABS := ["Page", "Margin", "Pencil Case", "Sketchbook"]

var hud: Hud
var _screens: Dictionary = {}
var _tab_buttons: Dictionary = {}
var _current_tab := "Page"
var _turn_only := Callable()
var _page_flip: PageFlip


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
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

	_build_nav()
	_page_flip = PageFlip.new()
	add_child(_page_flip)
	_page_flip.covered.connect(_on_page_covered)
	GameState.loot_changed.connect(_update_badges)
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


func _build_nav() -> void:
	var bar := HBoxContainer.new()
	bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bar.offset_top = -NAV_HEIGHT + 14
	bar.offset_bottom = -14
	bar.offset_left = 14
	bar.offset_right = -14
	bar.add_theme_constant_override("separation", 10)
	add_child(bar)
	var group := ButtonGroup.new()
	group.allow_unpress = true # So tapping the open tab again can close it.
	for tab: String in TABS:
		var b := Button.new()
		b.text = tab
		b.toggle_mode = true
		b.button_group = group
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(_show_screen.bind(tab))
		b.button_pressed = tab == "Page"
		bar.add_child(b)
		_tab_buttons[tab] = b


## Tapping the tab that is already open closes it and goes back to the Page.
func _show_screen(tab: String) -> void:
	if tab == _current_tab and tab != "Page":
		tab = "Page"
	if tab == "Page" or not (_tab_buttons[tab] as Button).button_pressed:
		tab = "Page"
	_current_tab = tab
	(_tab_buttons[tab] as Button).set_pressed_no_signal(true)
	for key: String in _screens:
		(_screens[key] as Control).visible = key == tab


func _flip_page() -> void:
	_turn_only = Callable()
	_page_flip.play()


## Plays the page turn without starting a New Page; `on_covered` runs while
## the sheet hides the screen (used after the Doodle is redrawn).
func turn_page(on_covered: Callable) -> void:
	_turn_only = on_covered
	_page_flip.play()


## The sheet covers the screen: reset the run underneath and go back to the fight.
func _on_page_covered() -> void:
	if _turn_only.is_valid():
		_turn_only.call()
		_turn_only = Callable()
		return
	GameState.new_page()
	(_tab_buttons["Page"] as Button).button_pressed = true
	_show_screen("Page")
	GameState.announce("Page %d. Line 1" % Sketchbook.pages)


## Flags the Pencil Case tab while boss loot is waiting there.
func _update_badges() -> void:
	var b: Button = _tab_buttons["Pencil Case"]
	var waiting := not GameState.pending_loot.is_empty()
	b.text = "Pencil Case!" if waiting else "Pencil Case"
	b.add_theme_color_override("font_color", Ink.HIT if waiting else Ink.PLAYER)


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
	pressed.bg_color = Color("fff07a")
	pressed.set_border_width_all(4)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color("fbf6dc")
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
