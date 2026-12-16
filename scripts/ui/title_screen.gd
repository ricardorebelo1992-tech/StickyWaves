class_name TitleScreen
extends Control
## The first thing you see when the app opens: the title, the Doodle with its weapons
## circling, your records (best Line, current Page and Line), a big Play sticky note
## in the middle, and the Settings gear. The fight waits, paused, until you press Play.

signal play_pressed

const MARCH_COUNT := 7 ## Scribbles doodled around the edges of the cover.

var _time := 0.0
var _doodle: StickFigure
var _marchers: Array[StickFigure] = []
var _play: Control
var _gear: SettingsGear
var _settings: SettingsScreen
var _shelf: BookshelfScreen
var _shelf_link: Control
var _leaving := 0.0 ## Counts up once Play is pressed; the cover fades out.


## The title is skipped in headless runs (tests, sims) and with `-- --no-title` (captures).
static func wanted() -> bool:
	return DisplayServer.get_name() != "headless" and not OS.get_cmdline_user_args().has("--no-title")


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var stage := Node2D.new()
	add_child(stage)
	_doodle = _figure(Ink.PLAYER, "face", 1.0, 170.0)
	stage.add_child(_doodle)
	var heads := ["scribble", "scribble", "scribble"]
	for k in MARCH_COUNT:
		var m := _figure(Color("#b83a3a"), String(heads[k % heads.size()]), 1.0 if k % 2 == 0 else -1.0, 70.0)
		m.gait = StickFigure.Gait.WALK
		m.modulate.a = 0.35
		m.set_meta("lane", k)
		stage.add_child(m)
		_marchers.append(m)

	_play = Control.new()
	_play.mouse_filter = Control.MOUSE_FILTER_STOP
	_play.custom_minimum_size = Vector2(300, 150)
	_play.size = _play.custom_minimum_size
	_play.draw.connect(_draw_play)
	_play.gui_input.connect(_on_play_input)
	add_child(_play)

	_gear = SettingsGear.new()
	_gear.position = Vector2(8, 8)
	_gear.size = Vector2(72, 80)
	_gear.tapped.connect(_toggle_settings)
	add_child(_gear)

	_settings = SettingsScreen.new()
	_settings.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_settings.offset_top = 100
	_settings.offset_bottom = -40
	_settings.offset_left = 30
	_settings.offset_right = -30
	_settings.visible = false
	_settings.close_requested.connect(_toggle_settings)
	add_child(_settings)

	_shelf = BookshelfScreen.new()
	_shelf.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shelf.offset_top = 100
	_shelf.offset_bottom = -40
	_shelf.offset_left = 30
	_shelf.offset_right = -30
	_shelf.visible = false
	_shelf.close_requested.connect(func() -> void: _shelf.visible = false)
	add_child(_shelf)
	# "Open the Bookshelf", under the records.
	_shelf_link = Control.new()
	_shelf_link.mouse_filter = Control.MOUSE_FILTER_STOP
	_shelf_link.size = Vector2(300, 56)
	_shelf_link.draw.connect(func() -> void:
		var c := _shelf_link.size * 0.5
		Ink.text(_shelf_link, c + Vector2(0, 10), "Open the Bookshelf", 30, Ink.PLAYER)
		Ink.stroke(_shelf_link, PackedVector2Array([c + Vector2(-112, 20), c + Vector2(112, 18)]), Color(Ink.HIT, 0.8), 2.4, 9, 1.0))
	_shelf_link.gui_input.connect(func(event: InputEvent) -> void:
		if _settings.visible or _leaving > 0.0:
			return
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			Audio.play("page")
			_shelf.visible = true
			_shelf_link.accept_event())
	add_child(_shelf_link)
	move_child(_shelf, -1)
	move_child(_settings, -1)

	Settings.changed.connect(queue_redraw)
	resized.connect(_place)
	_place()
	_set_paused(true)


func _figure(color: Color, head: String, facing: float, height: float) -> StickFigure:
	var f := StickFigure.new()
	f.height = height
	f.line_width = 6.0 if height > 100.0 else 4.0
	f.ink_color = color
	f.head_style = head
	f.facing = facing
	f.gait = StickFigure.Gait.IDLE
	return f


func _place() -> void:
	_doodle.position = Vector2(size.x * 0.5, size.y * 0.47)
	_play.position = Vector2(size.x * 0.5, size.y * 0.69) - _play.size * 0.5
	if _shelf_link:
		_shelf_link.position = Vector2(size.x * 0.5 - _shelf_link.size.x * 0.5, _play.position.y + _play.size.y + 108.0)


func _process(delta: float) -> void:
	_time += delta
	DoodleSkin.apply(_doodle, Ink.PLAYER)
	_doodle.animate(delta)
	# Scribbles wander along the top and bottom of the cover, never near the middle.
	for m in _marchers:
		var lane: int = m.get_meta("lane")
		var speed := 40.0 + 9.0 * lane
		var span := size.x + 160.0
		var x := fmod(_time * speed + lane * 211.0, span) - 80.0
		if m.facing < 0:
			x = size.x - x
		var y := size.y * (0.13 if lane % 3 == 0 else (0.86 if lane % 3 == 1 else 0.92)) + (lane % 2) * 26.0
		m.position = Vector2(x, y)
		m.animate(delta)
	if _leaving > 0.0:
		_leaving += delta
		modulate.a = 1.0 - _leaving / 0.35
		if modulate.a <= 0.0:
			queue_free()
	queue_redraw()
	_play.queue_redraw()


func _on_play_input(event: InputEvent) -> void:
	if _leaving > 0.0 or _settings.visible or _shelf.visible:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		Audio.play("page")
		start()
		_play.accept_event()


## Leaves the cover and lets the fight run.
func start() -> void:
	if _leaving > 0.0:
		return
	_leaving = 0.001
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_set_paused(false)
	play_pressed.emit()


func _toggle_settings() -> void:
	_settings.visible = not _settings.visible
	_shelf.visible = false
	_gear.active = _settings.visible


func _set_paused(on: bool) -> void:
	if DisplayServer.get_name() == "headless":
		return
	get_tree().paused = on


func _draw() -> void:
	# Notebook paper, the same as the page under the game.
	draw_rect(Rect2(Vector2.ZERO, size), Ink.PAPER)
	var y := 120.0
	while y < size.y:
		draw_line(Vector2(0, y), Vector2(size.x, y), Ink.RULE, 1.5)
		y += 40.0
	draw_line(Vector2(56, 0), Vector2(56, size.y), Ink.MARGIN, 2.0)
	# A few faded doodles in the corners, like a bored student's notebook cover.
	var boil := Ink.boil_seed(3)
	Ink.circle(self, Vector2(size.x * 0.86, size.y * 0.2), 34.0, Color(Ink.PLAYER, 0.15), 2.0, boil, 3.0)
	Ink.circle(self, Vector2(size.x * 0.16, size.y * 0.62), 22.0, Color(Ink.PLAYER, 0.12), 2.0, boil + 1, 3.0)
	for k in 5:
		var star := Vector2(size.x * (0.2 + 0.16 * k), size.y * 0.77 + sin(k * 1.7) * 18.0)
		_draw_star(star, 9.0 + (k % 2) * 4.0, Color(Ink.PLAYER, 0.12 + 0.03 * (k % 3)))

	# Title with a highlighter swipe.
	var top := size.y * 0.2
	var swipe := PackedVector2Array([Vector2(size.x * 0.18, top + 18), Vector2(size.x * 0.82, top + 12)])
	Ink.line(self, swipe, Ink.HIGHLIGHT, 22.0)
	Ink.text(self, Vector2(size.x * 0.5, top), "The Last Doodle", 72, Ink.PLAYER)

	# The Doodle's weapons circling it, like in a fight.
	var center := _doodle.position + Vector2(0, -60)
	var ring_r := 150.0
	Ink.circle(self, center, ring_r, Ink.PENCIL, 1.5, Ink.boil_seed(7), 2.0)
	var shown := ["sword", "bow", "staff", "quill", "shuriken", "laser_pointer"]
	var colors := ["legendary", "epic", "rare", "uncommon", "mythic", "rare"]
	for k in shown.size():
		var a := _time * 0.6 + TAU * k / shown.size()
		var p := center + Vector2.from_angle(a) * ring_r
		var col := Balance.rarity_color(String(colors[k]))
		Ink.glow_dot(self, p, 26.0, col, 0.7)
		draw_set_transform(p, a + PI * 0.5, Vector2.ONE * 1.4)
		WeaponArt.draw(self, String(shown[k]), col, 0.8, 1.0, 0.0, Ink.boil_seed(k + 20))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Records, under the Play note.
	var rec_y := _play.position.y + _play.size.y + 54.0
	Ink.text(self, Vector2(size.x * 0.5, rec_y), "Best: %s" % GameState.page_words(maxi(Sketchbook.best_line_ever, GameState.best_line)), 40, Ink.PLAYER)
	Ink.text(self, Vector2(size.x * 0.5, rec_y + 46.0), "Now on %s · %s" % [GameState.page_words(GameState.line), GameState.edition_name(Sketchbook.pages)], 30, Color(Ink.PLAYER, 0.65))


func _draw_star(c: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for k in 11:
		var rr := r if k % 2 == 0 else r * 0.45
		pts.append(c + Vector2.from_angle(-PI * 0.5 + TAU * k / 10.0) * rr)
	Ink.line(self, pts, col, 2.0)


## The Play button: a big yellow sticky note, gently bobbing, with a pencil-drawn arrow.
func _draw_play() -> void:
	var s := _play.size
	var bob := sin(_time * 2.4) * 4.0
	var tilt := sin(_time * 1.3) * 0.03
	_play.draw_set_transform(s * 0.5 + Vector2(0, bob), tilt, Vector2.ONE)
	var r := Rect2(-s * 0.5, s)
	_play.draw_rect(Rect2(r.position + Vector2(6, 8), r.size), Color(0, 0, 0, 0.12))
	_play.draw_rect(r, Color("#ffe066"))
	# A folded corner and a strip of tape.
	var br := r.end
	_play.draw_colored_polygon(PackedVector2Array([br - Vector2(30, 0), br, br - Vector2(0, 30)]), Color("#e6c24f"))
	_play.draw_rect(Rect2(Vector2(-50, r.position.y - 12), Vector2(100, 26)), Color(1, 1, 1, 0.55))
	Ink.text(_play, Vector2(18, 12), "Play", 64, Color("1d2340"))
	var tri := PackedVector2Array([Vector2(-108, -22), Vector2(-108, 26), Vector2(-70, 2), Vector2(-108, -22)])
	_play.draw_colored_polygon(tri, Color("1d2340"))
	_play.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
