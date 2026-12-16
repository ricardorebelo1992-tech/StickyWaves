class_name SettingsScreen
extends NotebookScreen
## Settings, opened from the gear: page theme, effects, sound, saving.

func _init() -> void:
	super("Settings")
	Settings.changed.connect(mark_dirty)


func rebuild() -> void:
	add_section("Page")
	_toggle("Night page", "night_page", "Dark-blue paper with chalky ink, easier on the eyes at night.")
	add_section("Effects")
	_toggle("Screen shake", "screen_shake", "The page shakes on big hits and erases.")
	_toggle("Damage numbers", "damage_numbers", "Little numbers pop up when a weapon hits.")
	add_section("Sound")
	_toggle("Music", "music", "A calm doodling-in-class loop, and a tenser one on Eraser Spawn Lines.")
	_slider("music_volume", Settings.music)
	_toggle("Sound effects", "sounds", "Pencil swipes, paper thwips, ink splats and page turns.")
	_slider("sounds_volume", Settings.sounds)
	add_section("Saving")
	add_note("Your game saves on this device every few seconds and when you leave. Cloud save, to move your notebook between devices, is coming later.")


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
