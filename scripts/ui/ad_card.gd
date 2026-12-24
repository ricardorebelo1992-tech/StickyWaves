class_name AdCard
extends Control
## The test-mode stand-in for a rewarded ad: a clean notebook page with a little doodled TV,
## "An ad would play here", and a 5-second countdown drawn as a pencil circle filling up.
## When it is full, "Collect reward" gives the reward; the small "Close" in the corner gives
## up on it. The fight pauses underneath. Opened only by the Ads autoload (never in headless
## runs, where Ads hands out the reward straight away).

const COUNTDOWN := 5.0 ## Seconds the "ad" plays before the reward can be collected.

var _t := 0.0
var _reward_id := ""
var _on_done := Callable()
var _was_paused := false
var _collect: Button
var _close_btn: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	if Ads.card == null or not is_instance_valid(Ads.card):
		Ads.card = self


func showing() -> bool:
	return visible


## Shows the card for `reward_id`; `on_done(true)` once collected, `on_done(false)` if closed.
func open(reward_id: String, on_done: Callable) -> void:
	_reward_id = reward_id
	_on_done = on_done
	_t = 0.0
	_build()
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_set_paused(true)
	Audio.play("page")


func _build() -> void:
	for c in get_children():
		c.queue_free()
	var view := get_viewport_rect().size
	_collect = _make_button("Collect reward", 34)
	_collect.position = Vector2(view.x * 0.5 - 210, view.y - 250)
	_collect.size = Vector2(420, 90)
	_collect.visible = false
	_collect.pressed.connect(_end.bind(true))
	_close_btn = _make_button("Close", 26)
	_close_btn.position = Vector2(view.x - 150, 34)
	_close_btn.size = Vector2(116, 56)
	_close_btn.add_theme_color_override("font_color", Ink.PENCIL.darkened(0.2))
	_close_btn.pressed.connect(_end.bind(false))


func _make_button(text: String, font_size: int) -> Button:
	var b := Button.new()
	b.text = text
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", Ink.FONT)
	b.add_theme_font_size_override("font_size", font_size)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(c, Ink.DARK_INK)
	var empty := StyleBoxEmpty.new()
	for s in ["normal", "hover", "pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(s, empty)
	add_child(b)
	return b


func _end(earned: bool) -> void:
	if not visible:
		return
	Audio.play("page")
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_set_paused(false)
	var done := _on_done
	_on_done = Callable()
	if done.is_valid():
		done.call(earned)


## Pauses the fight while the card is up (not in headless runs), and puts back whatever
## pause state there was before.
func _set_paused(on: bool) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if on:
		_was_paused = get_tree().paused
		get_tree().paused = true
	else:
		get_tree().paused = _was_paused


func _process(delta: float) -> void:
	if not visible:
		return
	var before := _t
	_t += delta
	# A little pencil tick each second of the countdown.
	if floorf(before) != floorf(_t) and _t < COUNTDOWN + 0.5:
		Audio.play("pen", 0.0)
	_collect.visible = _t >= COUNTDOWN
	queue_redraw()


func _reward_name() -> String:
	var rewards: Dictionary = Store.data.get("ads", {}).get("rewards", {})
	return String(rewards.get(_reward_id, {}).get("name", ""))


func _draw() -> void:
	if not visible:
		return
	var view := get_viewport_rect().size
	var a := clampf(_t / 0.3, 0.0, 1.0)
	var ink := Color(Ink.DARK_INK, a)
	var seed_v := Ink.boil_seed(83)
	var font := Ink.FONT
	draw_rect(Rect2(Vector2.ZERO, view), Color(Ink.PAPER, a))
	# Faint ruled lines and the red margin, like a fresh notebook page.
	for y in range(160, int(view.y), 48):
		draw_line(Vector2(0, y), Vector2(view.x, y), Color(0.45, 0.6, 0.85, 0.18 * a), 2.0)
	draw_line(Vector2(48, 0), Vector2(48, view.y), Color(0.9, 0.35, 0.35, 0.35 * a), 2.0)

	# Close, small in the corner, with a little pencil x.
	var cp := _close_btn.position
	Ink.stroke(self, PackedVector2Array([cp + Vector2(4, 18), cp + Vector2(20, 36)]), Color(Ink.PENCIL, a), 3.0, seed_v + 40, 0.5)
	Ink.stroke(self, PackedVector2Array([cp + Vector2(20, 18), cp + Vector2(4, 36)]), Color(Ink.PENCIL, a), 3.0, seed_v + 41, 0.5)

	# The heading, underlined in red.
	var title := "An ad would play here"
	var tsize := 52
	var tw := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, tsize).x
	draw_string(font, Vector2(view.x * 0.5 - tw * 0.5, 210), title, HORIZONTAL_ALIGNMENT_LEFT, -1, tsize, ink)
	var under := clampf((_t - 0.2) / 0.5, 0.0, 1.0)
	Ink.stroke(self, PackedVector2Array([Vector2(view.x * 0.5 - tw * 0.5, 230), Vector2(view.x * 0.5 + tw * 0.5, 234)]), Color(Ink.HIT, a), 4.0, seed_v, 0.6, under)
	var rname := _reward_name()
	if rname != "":
		_centered("Reward: " + rname, 286, 30, Color(Ink.DARK_INK, 0.75 * a))

	_draw_tv(Vector2(view.x * 0.5, 520), seed_v, a)

	# The countdown: a faint pencil ring, drawn over in dark pencil as the seconds pass.
	var c := Vector2(view.x * 0.5, 830)
	var r := 74.0
	var k := clampf(_t / COUNTDOWN, 0.0, 1.0)
	Ink.line(self, Ink.circle_points(c, r, 91, 1.5, 40), Color(Ink.PENCIL, 0.35 * a), 3.0)
	Ink.line(self, Ink.trim(Ink.circle_points(c, r, 92, 1.5, 40), k), ink, 6.0)
	if _t < COUNTDOWN:
		var left := str(int(ceilf(COUNTDOWN - _t)))
		var nsize := 70
		var nw := font.get_string_size(left, HORIZONTAL_ALIGNMENT_LEFT, -1, nsize).x
		draw_string(font, c + Vector2(-nw * 0.5, 24), left, HORIZONTAL_ALIGNMENT_LEFT, -1, nsize, ink)
		_centered("Wait for it...", c.y + r + 60, 28, Color(Ink.DARK_INK, 0.6 * a))
	else:
		# Done: a red tick drawn into the ring.
		var tick := clampf((_t - COUNTDOWN) / 0.3, 0.0, 1.0)
		Ink.stroke(self, PackedVector2Array([c + Vector2(-34, 2), c + Vector2(-8, 30), c + Vector2(38, -30)]), Color(Ink.HIT, a), 8.0, seed_v + 3, 0.8, tick)
		_centered("Thanks for watching!", c.y + r + 60, 28, Color(Ink.DARK_INK, 0.75 * a))
		# A wobbly pencil box around the Collect button.
		var br := Rect2(_collect.position, _collect.size)
		var box := PackedVector2Array([br.position, br.position + Vector2(br.size.x, 0), br.end, br.position + Vector2(0, br.size.y), br.position])
		Ink.fill(self, PackedVector2Array([br.position, br.position + Vector2(br.size.x, 0), br.end, br.position + Vector2(0, br.size.y)]), Color(1.0, 0.9, 0.2, 0.35 * a))
		Ink.stroke(self, box, ink, 4.0, seed_v + 5, 1.4, clampf((_t - COUNTDOWN) / 0.4, 0.0, 1.0))
	_centered("Test mode: no real ads yet", view.y - 90, 24, Color(Ink.DARK_INK, 0.4 * a))


func _centered(text: String, y: float, font_size: int, color: Color) -> void:
	var view := get_viewport_rect().size
	var w := Ink.FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_string(Ink.FONT, Vector2(view.x * 0.5 - w * 0.5, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


## A little doodled TV on legs, two antennas, its screen buzzing with pencil static.
func _draw_tv(c: Vector2, seed_v: int, a: float) -> void:
	var ink := Color(Ink.DARK_INK, a)
	var half := Vector2(150, 105)
	var body := PackedVector2Array([c - half, c + Vector2(half.x, -half.y), c + half, c + Vector2(-half.x, half.y), c - half])
	Ink.fill(self, body.slice(0, 4), Color(0.85, 0.78, 0.62, 0.6 * a))
	Ink.stroke(self, body, ink, 5.0, seed_v + 10, 1.4)
	# Screen.
	var s0 := c + Vector2(-120, -78)
	var s1 := c + Vector2(70, 78)
	var screen := PackedVector2Array([s0, Vector2(s1.x, s0.y), s1, Vector2(s0.x, s1.y)])
	Ink.fill(self, screen, Color(0.78, 0.86, 0.92, a))
	var sl := screen.duplicate()
	sl.append(s0)
	Ink.stroke(self, sl, ink, 4.0, seed_v + 11, 1.0)
	# Static: short scribbled lines that change as the ink boils.
	for i in 9:
		var y := s0.y + 16.0 + i * 15.5
		var x0 := s0.x + 12.0 + Ink.rand01(seed_v, i) * 50.0
		var x1 := s1.x - 12.0 - Ink.rand01(seed_v, i + 20) * 50.0
		Ink.stroke(self, PackedVector2Array([Vector2(x0, y), Vector2(x1, y + 3)]), Color(Ink.PENCIL, 0.55 * a), 2.0, seed_v + 30 + i, 2.0)
	# "AD" scribbled on the screen.
	var ad := "AD"
	var asz := 64
	var aw := Ink.FONT.get_string_size(ad, HORIZONTAL_ALIGNMENT_LEFT, -1, asz).x
	var mid := (s0 + s1) * 0.5
	draw_string(Ink.FONT, mid + Vector2(-aw * 0.5, 22), ad, HORIZONTAL_ALIGNMENT_LEFT, -1, asz, Color(Ink.HIT, a))
	# Knobs on the right.
	Ink.circle(self, c + Vector2(112, -40), 15.0, ink, 3.0, seed_v + 12, 0.8)
	Ink.circle(self, c + Vector2(112, 10), 15.0, ink, 3.0, seed_v + 13, 0.8)
	for i in 3:
		Ink.stroke(self, PackedVector2Array([c + Vector2(98, 50 + i * 12), c + Vector2(126, 50 + i * 12)]), ink, 2.0, seed_v + 14 + i, 0.4)
	# Antennas, wobbling a little.
	var top := c + Vector2(0, -half.y)
	var sway := sin(_t * 3.0) * 6.0
	Ink.stroke(self, PackedVector2Array([top, top + Vector2(-70 + sway, -90)]), ink, 4.0, seed_v + 18, 0.6)
	Ink.stroke(self, PackedVector2Array([top, top + Vector2(60 + sway, -100)]), ink, 4.0, seed_v + 19, 0.6)
	Ink.disc(self, top + Vector2(-70 + sway, -90), 7.0, ink)
	Ink.disc(self, top + Vector2(60 + sway, -100), 7.0, ink)
	# Little legs.
	Ink.stroke(self, PackedVector2Array([c + Vector2(-110, half.y), c + Vector2(-125, half.y + 30)]), ink, 5.0, seed_v + 20, 0.5)
	Ink.stroke(self, PackedVector2Array([c + Vector2(110, half.y), c + Vector2(125, half.y + 30)]), ink, 5.0, seed_v + 21, 0.5)
