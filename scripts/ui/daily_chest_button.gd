class_name DailyChestButton
extends VBoxContainer
## The daily chest, drawn: once a day the player may watch an optional ad (the little TV on
## it) to open it. The lid pops, a weapon flies out glowing in its rarity colour and shavings
## burst out. Inside is one weapon, rolled with the same odds as a Smudge drop, plus shavings
## worth about two Lines of play. Opened today: a shut chest with a moon. Out of ads for the
## day: a grey chest with the TV crossed out. Works on its own: `DailyChestButton.new()`.

signal opened(weapon: Dictionary, shavings: int)

const REWARD_ID := "daily_chest"
const LINES_OF_SHAVINGS := 2.0
const HEIGHT := 340.0

var button: Button ## The whole picture is the button; its tooltip says what it does.
var result: Label ## What was found (kept for the announcement; the picture shows it).
var _waiting := false
var _t := 0.0
var _open_t := -1.0 ## Time since it opened (-1: not opened on this screen).
var _found: Dictionary = {}
var _found_shavings := 0


func _init() -> void:
	add_theme_constant_override("separation", 0)
	button = Button.new()
	button.custom_minimum_size = Vector2(0, HEIGHT)
	button.flat = true
	button.focus_mode = Control.FOCUS_NONE
	var empty := StyleBoxEmpty.new()
	for s: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		button.add_theme_stylebox_override(s, empty)
	button.pressed.connect(open_chest)
	button.draw.connect(_draw_chest)
	add_child(button)
	result = Label.new()
	result.visible = false
	add_child(result)
	refresh()


func _ready() -> void:
	Ads.watched.connect(func(_id: String) -> void: refresh())
	visibility_changed.connect(refresh)
	# The day can roll over while the screen is open.
	var t := Timer.new()
	t.wait_time = 30.0
	t.autostart = true
	t.timeout.connect(refresh)
	add_child(t)


## Already opened today ("tomorrow"), out of ads for the day ("cap"), or "ready".
func state() -> String:
	if _waiting:
		return "waiting"
	if Ads.can_show(REWARD_ID):
		return "ready"
	var per_day := int(Ads._cfg().get("rewards", {}).get(REWARD_ID, {}).get("per_day", 1))
	if int(Ads.counts.get(REWARD_ID, 0)) >= per_day:
		return "tomorrow"
	return "cap"


func refresh() -> void:
	match state():
		"ready":
			button.tooltip_text = "Daily chest: watch an ad"
		"waiting":
			button.tooltip_text = "Opening the chest..."
		"tomorrow":
			button.tooltip_text = "Daily chest: come back tomorrow"
		_:
			button.tooltip_text = "Daily chest: no more ads today"
	button.disabled = state() != "ready"
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if state() == "ready" else Control.CURSOR_ARROW
	button.queue_redraw()


func open_chest() -> void:
	if state() != "ready":
		return
	_waiting = true
	refresh()
	Ads.show_rewarded(REWARD_ID, _on_ad_done)


func _on_ad_done(rewarded: bool) -> void:
	_waiting = false
	if rewarded:
		var got := GameState.add_boss_loot(1, GameState.smudge_loot_weights())
		var shavings := GameState.earn_shavings(GameState.line_reward(GameState.line) * LINES_OF_SHAVINGS)
		var w: Dictionary = got[0] if not got.is_empty() else {}
		var found := "Daily chest: %s and +%d shavings!" % [GameState.weapon_name(w), shavings] if not w.is_empty() \
				else "Daily chest: +%d shavings!" % shavings
		result.text = found
		_found = w
		_found_shavings = shavings
		_open_t = 0.0
		GameState.announce(found, {"kind": "chest", "weapon": w, "amount": shavings})
		Audio.play("chest_open")
		opened.emit(w, shavings)
	refresh()


func _process(delta: float) -> void:
	_t += delta
	if state() == "ready" and _open_t < 0.0 and is_visible_in_tree() and fmod(_t, 6.6) < fmod(_t - delta, 6.6): Audio.play("chest_wobble")
	if _open_t >= 0.0:
		_open_t += delta
		if _open_t >= 0.5 and _open_t - delta < 0.5: Audio.play("sparkle")
	if is_visible_in_tree():
		button.queue_redraw()


func _draw_chest() -> void:
	var ci := button
	var sz := button.size
	var seed_v := Ink.boil_seed(41)
	var st := state()
	var c := Vector2(sz.x * 0.5, sz.y * 0.7)
	var s := 92.0
	# A cream paper scrap under it, so it reads on any page.
	Pics.paper(ci, Rect2(Vector2(sz.x * 0.5 - 200, 8), Vector2(400, sz.y - 16)), Pics.CREAM, Color(Ink.DARK_INK, 0.6), seed_v + 90, 2.5)
	if _open_t >= 0.0:
		_draw_opening(ci, c, s, seed_v)
		return
	var grey := st == "cap"
	var rot := 0.0
	var hop := 0.0
	if st == "ready":
		# A little wobble every couple of seconds: "open me!".
		var k := fmod(_t, 2.2)
		if k < 0.6:
			rot = sin(k * 30.0) * 0.08 * (1.0 - k / 0.6)
			hop = -absf(sin(k * 10.0)) * 8.0 * (1.0 - k / 0.6)
	elif st == "waiting":
		rot = sin(_t * 40.0) * 0.05
	if st == "ready":
		# Light leaking out of the lid.
		for i in 7:
			var a := -PI * 0.5 + (i - 3) * 0.32 + sin(_t * 2.0 + i) * 0.04
			var from := c + Vector2(0, -s * 0.2) + Vector2.from_angle(a) * s * 0.6
			Ink.stroke(ci, PackedVector2Array([from, from + Vector2.from_angle(a) * s * (0.35 + 0.1 * sin(_t * 3.0 + i))]),
				Color(Pics.GOLD, 0.9), 4.0, seed_v + i, 0.4)
	ci.draw_set_transform(c + Vector2(0, hop), rot, Vector2.ONE)
	Pics.chest(ci, Vector2.ZERO, s, 0.0, seed_v, grey)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# The badge in the corner: what opening it takes, or why it can't open.
	var badge := c + Vector2(s * 1.25, -s * 0.75)
	match st:
		"ready", "waiting":
			Ink.disc(ci, badge, 44.0, Color.WHITE)
			Ink.circle(ci, badge, 44.0, Ink.DARK_INK, 3.0, seed_v + 20, 0.8)
			Pics.tv(ci, badge + Vector2(0, 6) + Vector2(0, sin(_t * 4.0) * 2.0), 40.0, seed_v + 21)
		"tomorrow":
			Pics.moon(ci, badge, 36.0, seed_v + 22)
		_:
			Pics.tv(ci, badge + Vector2(0, 6), 44.0, seed_v + 23, true)


## The lid pops, the weapon flies up in its rarity colour, shavings burst out; then it rests
## above the open chest with the shavings it came with.
func _draw_opening(ci: CanvasItem, c: Vector2, s: float, seed_v: int) -> void:
	var t := _open_t
	var lid := clampf(t / 0.18, 0.0, 1.0)
	var squash := 1.0 + 0.12 * sin(clampf(t / 0.25, 0.0, 1.0) * PI)
	var col := Balance.rarity_color(String(_found.get("rarity", "common"))) if not _found.is_empty() else Pics.GOLD
	# Rays in the rarity colour behind everything.
	var ray := clampf((t - 0.1) / 0.4, 0.0, 1.0)
	for i in 12:
		var a := TAU * i / 12.0 + t * 0.4
		var from := c + Vector2(-20, -s * 1.5) + Vector2.from_angle(a) * 50.0
		Ink.stroke(ci, PackedVector2Array([from, from + Vector2.from_angle(a) * (60.0 + 30.0 * sin(t * 3.0 + i)) * ray]), Color(col, 0.55), 6.0, seed_v + i, 0.5)
	ci.draw_set_transform(c, 0.0, Vector2(1.0 / squash, squash))
	Pics.chest(ci, Vector2.ZERO, s, lid, seed_v)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# Shavings bursting out and falling around it.
	var burst := clampf((t - 0.08) / 1.1, 0.0, 1.0)
	if burst < 1.0:
		for i in 12:
			var dir := Vector2.from_angle(-PI * 0.5 + Ink.rand_signed(70, i) * 1.3)
			var v := 260.0 + 140.0 * Ink.rand01(71, i)
			var tt := burst * 1.1
			var p := c + Vector2(0, -s * 0.3) + dir * v * tt + Vector2(0, 520.0 * tt * tt)
			Pics.shaving(ci, p, 22.0, tt * 8.0 + i, seed_v + 30 + i)
	# The weapon flies up out of it, spins, and floats above the chest in a glow.
	var fly := clampf((t - 0.12) / 0.5, 0.0, 1.0)
	var wp := (c + Vector2(0, -s * 0.1)).lerp(c + Vector2(-20, -s * 1.5), ease(fly, 0.4)) + Vector2(0, sin(t * 2.5) * 5.0 * fly)
	var spin := (1.0 - ease(fly, 0.4)) * TAU * 1.5 - PI * 0.3
	Ink.glow_dot(ci, wp, 50.0, col, 0.9 * fly)
	if not _found.is_empty():
		var big := 1.2 + 1.9 * fly
		ci.draw_set_transform(wp - Vector2.from_angle(spin) * 10.0 * big, spin, Vector2.ONE * big)
		WeaponArt.draw(ci, String(_found.get("type", "sword")), col, 1.0, 0.0, 0.0, seed_v + 50, Ink.DARK_INK)
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# And how many shavings came with it.
	var cnt := clampf((t - 0.5) / 0.8, 0.0, 1.0)
	if cnt > 0.0:
		Pics.amount(ci, c + Vector2(s * 1.8, -s * 0.5), int(_found_shavings * ease(cnt, 0.6)), 44, seed_v + 60)
	if t > 1.6:
		# Done for today: the moon comes up.
		Pics.moon(ci, c + Vector2(s * 1.55, s * 0.35), 26.0 * clampf((t - 1.6) / 0.3, 0.0, 1.0) + 0.01, seed_v + 22)
