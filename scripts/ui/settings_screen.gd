class_name SettingsScreen
extends NotebookScreen
## Settings, opened from the gear: page theme, effects, sound, saving.

var _code := "" ## The save code last copied, shown so it can also be selected by hand.
var _paste: TextEdit
var _confirm_load := false
var _load_msg := ""
var _confirm_delete := false
var _confirm_reset := false


func _init() -> void:
	super("Settings")
	Settings.changed.connect(mark_dirty)
	CloudSave.status_changed.connect(mark_dirty)


func rebuild() -> void:
	add_section("Page")
	_toggle("Night page", "night_page", "Dark-blue paper with chalky ink, easier on the eyes at night.")
	add_section("Effects")
	_toggle("Screen shake", "screen_shake", "The page shakes on big hits and erases.")
	_toggle("Damage numbers", "damage_numbers", "Little numbers pop up when a weapon hits.")
	add_section("Sound")
	_toggle("Music", "music", "A calm doodling-in-class loop, and a tenser one on boss pages.")
	_slider("music_volume", Settings.music)
	_toggle("Sound effects", "sounds", "Pencil swipes, paper thwips, ink splats and page turns.")
	_slider("sounds_volume", Settings.sounds)
	add_section("Saving")
	add_note("Your game saves on this device every few seconds and when you leave.")
	_cloud()
	_save_code()
	_start_over()


## Wipe everything and start a brand-new notebook (two taps, so it can't happen by accident).
func _start_over() -> void:
	add_section("Start over")
	add_note("Erase this notebook and begin again from Book 1, Page 1. Your settings and anything bought in the Bookshop stay.", 0.6)
	body.add_child(make_button("Tap again: erase everything" if _confirm_reset else "Start over from zero", _on_start_over))


func _on_start_over() -> void:
	if not _confirm_reset:
		_confirm_reset = true
		mark_dirty()
		return
	_confirm_reset = false
	SaveGame.start_over()


## Cloud save: the status, "Back up now" and deleting the cloud copy (only once it's set up).
func _cloud() -> void:
	if not CloudSave.is_configured():
		add_note("Cloud save is coming. Until then, a save code moves your notebook to another device or browser.", 0.6)
		return
	add_note("Cloud save: " + (CloudSave.status if CloudSave.status != "" else "off"), 0.8)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var up := make_button("Back up now", func() -> void: CloudSave.backup(), CloudSave.state == CloudSave.State.READY)
	up.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(up)
	var del := make_button("Tap again to delete" if _confirm_delete else "Delete cloud save", _on_delete_cloud, CloudSave.state == CloudSave.State.READY)
	del.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(del)
	body.add_child(row)
	_toggle("Show me in the Hall of Fame", "hall_of_fame",
		"Other players see your furthest page under a made-up name (%s). Nothing else about you is shared." % CloudSave.guest_name(CloudSave.uid)
		if CloudSave.uid != "" else "Other players see your furthest page under a made-up name. Nothing else about you is shared.")


func _on_delete_cloud() -> void:
	if not _confirm_delete:
		_confirm_delete = true
		mark_dirty()
		return
	_confirm_delete = false
	CloudSave.delete_account()


## Save codes: copy the whole notebook as text, or paste one in to load it.
func _save_code() -> void:
	add_section("Save code")
	add_note("Copy your save code, then paste it into the game on another device to carry on there.", 0.6)
	body.add_child(make_button("Copy save code", _on_copy_code))
	if _code != "":
		add_note("Copied! If it didn't reach your clipboard, select it below and copy it yourself.", 0.7)
		var shown := _code_box(120)
		shown.text = _code
		shown.editable = false
		body.add_child(shown)
	add_note("Load a save code (this replaces the notebook on this device):", 0.6)
	var keep := _paste.text if _paste else ""
	_paste = _code_box(100)
	_paste.placeholder_text = "Paste a code that starts with LD1…"
	_paste.text = keep
	_paste.text_changed.connect(func() -> void: _confirm_load = false)
	body.add_child(_paste)
	body.add_child(make_button("Tap again: replace my notebook" if _confirm_load else "Load this code", _on_load_code))
	if _load_msg != "":
		add_note(_load_msg, 0.9)


## A box of code text on a lighter scrap of paper, in the page's ink.
func _code_box(height: float) -> TextEdit:
	var t := TextEdit.new()
	t.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	t.custom_minimum_size = Vector2(0, height)
	t.add_theme_font_size_override("font_size", 16)
	var box := StyleBoxFlat.new()
	box.bg_color = Ink.PAPER.lerp(Color.WHITE, 0.5) if not Ink.night else Ink.PAPER.lightened(0.08)
	box.border_color = Ink.PENCIL
	box.set_border_width_all(2)
	box.set_corner_radius_all(6)
	box.set_content_margin_all(10)
	for style in ["normal", "focus", "read_only"]:
		t.add_theme_stylebox_override(style, box)
	for col in ["font_color", "font_readonly_color"]:
		t.add_theme_color_override(col, Ink.PLAYER)
	t.add_theme_color_override("font_placeholder_color", Color(Ink.PLAYER, 0.45))
	t.add_theme_color_override("caret_color", Ink.PLAYER)
	t.add_theme_color_override("selection_color", Ink.HIGHLIGHT)
	return t


func _on_copy_code() -> void:
	_code = SaveGame.export_code()
	DisplayServer.clipboard_set(_code)
	mark_dirty()


func _on_load_code() -> void:
	var code := _paste.text.strip_edges()
	if SaveGame.decode(code).is_empty():
		_load_msg = "That code didn't work. Copy the whole code, from LD1 to the end, and try again."
		_confirm_load = false
		mark_dirty()
		return
	if not _confirm_load:
		_confirm_load = true
		_load_msg = ""
		mark_dirty()
		return
	_confirm_load = false
	_load_msg = SaveGame.import_code(code)
	if _load_msg == "":
		_load_msg = "Loaded! Welcome back to your notebook."
		_paste.text = ""
	mark_dirty()


## A volume slider (0–100%) under its On/Off switch.
func _slider(key: String, enabled: bool) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var l := Label.new()
	l.text = "Volume"
	l.add_theme_font_size_override("font_size", 24)
	l.modulate.a = 0.7 if enabled else 0.35
	row.add_child(l)
	var s := HSlider.new()
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.05
	s.value = Settings.get(key)
	s.editable = enabled
	s.focus_mode = Control.FOCUS_NONE
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.custom_minimum_size = Vector2(0, 52)
	_style_slider(s)
	var pct := Label.new()
	pct.custom_minimum_size = Vector2(70, 0)
	pct.add_theme_font_size_override("font_size", 24)
	pct.text = "%d%%" % roundi(s.value * 100.0)
	s.value_changed.connect(func(v: float) -> void:
		pct.text = "%d%%" % roundi(v * 100.0)
		Settings.set_volume(key, v))
	s.drag_ended.connect(func(_changed: bool) -> void: Settings.set_volume(key, s.value, true))
	row.add_child(s)
	row.add_child(pct)
	body.add_child(row)


## A thick pencil-grey track, filled in highlighter yellow, with a big round handle.
func _style_slider(s: HSlider) -> void:
	var track := StyleBoxFlat.new()
	track.bg_color = Color(Ink.PENCIL, 0.35)
	track.set_corner_radius_all(6)
	track.content_margin_top = 7
	track.content_margin_bottom = 7
	s.add_theme_stylebox_override("slider", track)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Ink.HIGHLIGHT
	fill.set_corner_radius_all(6)
	fill.content_margin_top = 7
	fill.content_margin_bottom = 7
	s.add_theme_stylebox_override("grabber_area", fill)
	s.add_theme_stylebox_override("grabber_area_highlight", fill)
	var knob := _knob_texture()
	s.add_theme_icon_override("grabber", knob)
	s.add_theme_icon_override("grabber_highlight", knob)


static var _knob: ImageTexture

static func _knob_texture() -> ImageTexture:
	if _knob == null:
		var size := 40
		var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
		var c := Vector2(size, size) * 0.5
		for y in size:
			for x in size:
				var d := Vector2(x + 0.5, y + 0.5).distance_to(c)
				var col := Color(0, 0, 0, 0)
				if d <= 18.5:
					col = Ink.DARK_INK if d > 15.0 else Color("#fff3a6")
				img.set_pixel(x, y, col)
		_knob = ImageTexture.create_from_image(img)
	return _knob


## A row with the setting's name and an On/Off switch-button.
func _toggle(title: String, key: String, note: String, enabled := true) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var l := Label.new()
	l.text = title
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_theme_font_size_override("font_size", 30)
	if not enabled:
		l.modulate.a = 0.45
	row.add_child(l)
	var on: bool = Settings.get(key)
	var b := make_button("On" if on else "Off", func() -> void: Settings.set_option(key, not on), enabled)
	b.custom_minimum_size = Vector2(110, 56)
	b.toggle_mode = true
	b.set_pressed_no_signal(on and enabled)
	row.add_child(b)
	body.add_child(row)
	if note != "":
		add_note(note, 0.6)
