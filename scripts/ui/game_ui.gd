class_name GameUI
extends Control
## All interface on top of the page: the HUD, the bottom tabs, and the
## notebook screens (Margin, Pencil Case, Sketchbook). The fight keeps running
## behind every screen, since StickWaves is an idle game.

const NAV_HEIGHT := 110.0
const TABS := ["Page", "Margin", "Pencil Case", "Sketchbook"]

var hud: Hud
var _screens: Dictionary = {}
var _margin_list: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = _build_theme()

	hud = Hud.new()
	hud.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	hud.custom_minimum_size = Vector2(0, Hud.HEIGHT)
	add_child(hud)

	_screens["Margin"] = _make_screen("The Margin",
		"Your weapons live here. Equip and swap them in the six slots of your ring.")
	_margin_list = Label.new()
	_margin_list.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	(_screens["Margin"] as Control).get_node("Body").add_child(_margin_list)
	_screens["Pencil Case"] = _make_screen("The Pencil Case",
		"Spend shavings to buy new weapons, reroll boss loot and upgrade rarity.\n\nComing in Phase 2.")
	_screens["Sketchbook"] = _make_screen("The Sketchbook",
		"Spend Ink on permanent upgrades that carry over to every New Page.\n\nComing in Phase 3.")

	_build_nav()
	GameState.loadout_changed.connect(_refresh_margin)
	_refresh_margin()


func _make_screen(title: String, intro: String) -> Control:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _paper_box())
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.offset_top = Hud.HEIGHT
	panel.offset_bottom = -NAV_HEIGHT
	panel.offset_left = 80
	panel.offset_right = -20
	panel.visible = false
	var body := VBoxContainer.new()
	body.name = "Body"
	body.add_theme_constant_override("separation", 18)
	panel.add_child(body)
	var heading := Label.new()
	heading.text = title
	heading.add_theme_font_size_override("font_size", 46)
	body.add_child(heading)
	var text := Label.new()
	text.text = intro
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(text)
	add_child(panel)
	return panel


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


func _show_screen(tab: String) -> void:
	for key: String in _screens:
		(_screens[key] as Control).visible = key == tab


func _refresh_margin() -> void:
	var lines: Array[String] = ["Equipped:"]
	for i in GameState.equipped.size():
		var w: Dictionary = GameState.equipped[i]
		if w.is_empty():
			lines.append("  %d. (empty slot)" % (i + 1))
		else:
			lines.append("  %d. %s %s" % [i + 1, Balance.rarity(w["rarity"])["name"], String(w["type"]).capitalize()])
	_margin_list.text = "\n".join(lines)


func _paper_box() -> StyleBoxFlat:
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
	var normal := _paper_box()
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
	t.set_font_size("font_size", "Button", 26)
	return t
