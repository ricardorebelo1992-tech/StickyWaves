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
	_toggle("Sound effects", "sounds", "Pencil swipes, paper thwips, ink splats and page turns.")
	add_section("Saving")
	add_note("Your game saves on this device every few seconds and when you leave. Cloud save, to move your notebook between devices, is coming later.")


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
