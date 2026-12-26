class_name StoryStrip
extends Control
## A Book's story told as a short comic strip of 1 to 3 live panels (StripScene): a card slides
## down over the paused fight, the panels pop in one after another and play for a few seconds,
## then it slides away by itself. A tap closes it at once. Shown by
## `GameState.story_strip_requested`; strips asked for while one is up wait their turn.
##
## Strip: {"kind": "open" | "boss" | "outro", "world": world id, "boss": boss id (default: the
## world's), "then": a StoryPage to show once it closes (the end of Volume 1)}.
##   open  - the Doodle arrives on the Book's paper; the boss's silhouette looms.
##   boss  - the boss bursts onto its page (the first time it is met) and roars.
##   outro - the boss goes POOF, the Doodle cheers and gets its outfit; the page turns on.
##   volume - Volume 2 begins: ink soaks through, the Doodle wakes on the back, the Master Eraser.

const DELAY := 0.6 ## Seconds before it slides in (lets a page turn finish).
const SLIDE := 0.35
const ARRIVE := 1.1 ## Seconds between panels.
const HOLD := 2.5 ## Seconds the last panel plays before the strip goes.
const OUT := 0.3
const CARD_X := 14.0
const PAD := 12.0
const TAB_H := 50.0
const WIDE_H := 270.0
const HALF_H := 300.0
const BOSS_H := 340.0
const GAP := 14.0

var _queue: Array[Dictionary] = []
var _strip: Dictionary = {}
var _world: Dictionary = {}
var _arts: Array[String] = []
var _scenes: Array[StripScene] = []
var _t := 0.0
var _closing := -1.0 ## When it started sliding away (-1 = not yet).
var _overlay: Control


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	GameState.story_strip_requested.connect(request)


## Up on screen: past its DELAY (it has paused the fight and slides in). Not while it's still
## counting down to that: then it gives way to anything else that wants the screen. Counting the
## countdown as "showing" deadlocked it with a Margin Notes pick offered in that moment (each waited
## for the other, and no strip or pick came up again that session).
func showing() -> bool:
	return visible and _t >= DELAY


func request(strip: Dictionary) -> void:
	_queue.append(strip)


## The panels a strip shows, in order.
static func panels_for(strip: Dictionary) -> Array[String]:
	var w := world_by_id(String(strip.get("world", "")))
	match String(strip.get("kind", "")):
		"open":
			return ["arrive", "look", "loom"]
		"boss":
			return ["roar"]
		"volume":
			return ["seep", "wake", "master"]
		"outro":
			var arts: Array[String] = ["beaten", "dressed"]
			if int(w.get("volume", 1)) == 2 and FoundColours.of_world(w) != "":
				arts[1] = "found" # Volume 2: the colour the boss had taken splashes back onto the page.
			if not StripScene.next_world_of(w).is_empty():
				arts.append("next")
			return arts
	return []


static func world_by_id(id: String) -> Dictionary:
	for w: Dictionary in Balance.data.get("worlds", []):
		if String(w.get("id", "")) == id:
			return w
	return {}


## How long a strip of `n` panels plays, slide-in to gone.
static func duration(n: int) -> float:
	return DELAY + SLIDE + ARRIVE * maxi(n - 1, 0) + HOLD + OUT


func _start(strip: Dictionary) -> void:
	_strip = strip
	_world = world_by_id(String(strip.get("world", "")))
	_arts = panels_for(strip)
	_t = 0.0
	_closing = -1.0
	for c in get_children():
		c.queue_free()
	_scenes.clear()
	var boss := String(strip.get("boss", _world.get("boss", "")))
	for i in _arts.size():
		var sc := StripScene.new(_arts[i], _world, boss, _panel_rect(i).size)
		sc.visible = false
		add_child(sc)
		_scenes.append(sc)
	_overlay = Control.new()
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.draw.connect(_draw_overlay)
	add_child(_overlay)
	visible = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Something else is on screen that the strip should wait for: the cover, the launch card, a
## story page, a big find, a Margin Notes pick.
func _blocked() -> bool:
	var root := get_tree().root
	if root.find_child("TitleScreen", true, false) != null or root.find_child("LoadingScreen", true, false) != null:
		return true
	return _other_showing()


func _other_showing() -> bool:
	for c in get_parent().get_children():
		if c != self and c.has_method("showing") and c.showing():
			return true
	return false


func _card_h() -> float:
	match _arts.size():
		1: return TAB_H + BOSS_H + PAD * 2.0
		2: return TAB_H + WIDE_H * 2.0 + GAP + PAD * 2.0
	return TAB_H + WIDE_H + HALF_H + GAP + PAD * 2.0


## The card where it rests.
func _card_rect() -> Rect2:
	var view := get_viewport_rect().size
	var h := _card_h()
	return Rect2(CARD_X, maxf(90.0, (view.y - h) * 0.42), view.x - CARD_X * 2.0, h)


## How far the card is above its place (0 = home): it drops in with a bounce and flies back up.
func _drop() -> float:
	var card := _card_rect()
	var away := card.end.y + 20.0
	if _closing >= 0.0:
		var f := clampf((_t - _closing) / OUT, 0.0, 1.0)
		return away * f * f
	var k := clampf((_t - DELAY) / SLIDE, 0.0, 1.0)
	var c1 := 1.4
	var ease := 1.0 + (c1 + 1.0) * pow(k - 1.0, 3.0) + c1 * pow(k - 1.0, 2.0)
	return away * (1.0 - ease)


## Panel `i` inside the card, at rest.
func _panel_rect(i: int) -> Rect2:
	var card := _card_rect()
	var x := card.position.x + PAD
	var w := card.size.x - PAD * 2.0
	var y := card.position.y + TAB_H
	if _arts.size() == 1:
		return Rect2(x, y, w, BOSS_H)
	if i == 0:
		return Rect2(x, y, w, WIDE_H)
	if _arts.size() == 2:
		return Rect2(x, y + WIDE_H + GAP, w, WIDE_H)
	var hw := (w - GAP) * 0.5
	return Rect2(x + (i - 1) * (hw + GAP), y + WIDE_H + GAP, hw, HALF_H)


func _arrival(i: int) -> float:
	return DELAY + SLIDE * 0.6 + ARRIVE * i


## A tap closes it.
func _gui_input(event: InputEvent) -> void:
	# Mouse only: on phones a touch also arrives as a mouse click, so counting both fires twice.
	var tap: bool = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed
	if tap and visible and _closing < 0.0 and _t > DELAY + 0.3:
		_close()
		accept_event()


func _close() -> void:
	_closing = _t
	Audio.play("page", 0.0)


func _finish() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for c in get_children():
		c.queue_free()
	_scenes.clear()
	var then: Dictionary = _strip.get("then", {})
	_strip = {}
	if _queue.is_empty() and not _other_showing():
		_set_paused(false)
	if not then.is_empty():
		GameState.story_page_requested.emit(then)


## Pauses the fight while the strip is up (not in headless tests and sims).
func _set_paused(on: bool) -> void:
	if DisplayServer.get_name() == "headless":
		return
	get_tree().paused = on


func _process(delta: float) -> void:
	if not visible:
		if not _queue.is_empty() and not _blocked():
			_start(_queue.pop_front())
		return
	if _t < DELAY and _blocked():
		return # still waiting its turn
	var was := _t
	_t += delta
	if was < DELAY and _t >= DELAY:
		mouse_filter = Control.MOUSE_FILTER_STOP
		_set_paused(true)
		Audio.play("page", 0.0)
	if _closing < 0.0 and _t >= _arrival(_arts.size() - 1) + HOLD:
		_close()
	if _closing >= 0.0 and _t >= _closing + OUT:
		_finish()
		return
	var lift := _drop()
	for i in _scenes.size():
		var local := _t - _arrival(i)
		_scenes[i].visible = local >= 0.0
		if local >= 0.0:
			var pop := clampf(ComicArt.pop(_t, _arrival(i), 0.3), 0.0, 1.04) # a small overshoot, kept inside the card
			var r := _panel_rect(i)
			_scenes[i].scale = Vector2.ONE * maxf(pop, 0.01)
			_scenes[i].position = r.position + r.size * 0.5 * (1.0 - pop) - Vector2(0, lift)
			_scenes[i].play(local)
	queue_redraw()
	_overlay.queue_redraw()


func _caption() -> String:
	var book := GameState.book_of(int(_world.get("from_line", 1)))
	if String(_strip.get("kind", "")) == "boss":
		var boss := String(_strip.get("boss", _world.get("boss", "")))
		return String(Balance.enemy(boss).get("name", ""))
	if String(_strip.get("kind", "")) == "volume":
		return "Volume 2"
	if bool(_world.get("endless", false)):
		return String(_world.get("name", ""))
	return "Book %d: %s" % [book, String(_world.get("name", ""))]


func _draw() -> void:
	if _t < DELAY * 0.5:
		return
	var view := get_viewport_rect().size
	var fade := clampf((_t - DELAY * 0.5) / 0.3, 0.0, 1.0)
	if _closing >= 0.0:
		fade *= 1.0 - clampf((_t - _closing) / OUT, 0.0, 1.0)
	draw_rect(Rect2(Vector2.ZERO, view), Color(0.05, 0.04, 0.1, 0.45 * fade))
	var card := _card_rect()
	card.position.y -= _drop()
	draw_rect(Rect2(card.position + Vector2(8, 10), card.size), Color(0, 0, 0, 0.25))
	draw_rect(card, StoryPage.COMIC_PAPER)
	ComicArt.halftone(self, card, card.end, Color(Ink.DARK_INK, 0.08))


## Over the panels: their pencil borders, the caption tab and the time line along the bottom.
func _draw_overlay() -> void:
	var ci := _overlay
	if _t < DELAY * 0.5:
		return
	var card := _card_rect()
	var lift := _drop()
	card.position.y -= lift
	var seed_v := Ink.boil_seed(61)
	Ink.stroke(ci, _box(card), Ink.DARK_INK, 4.0, seed_v, 0.6)
	for i in _scenes.size():
		var sc := _scenes[i]
		if not sc.visible:
			continue
		var r := Rect2(sc.position, sc.size * sc.scale)
		Ink.stroke(ci, _box(r), Ink.DARK_INK, 4.0, seed_v + 5 + i * 7, 0.6)
	# The caption on a yellow tab, comic style.
	var cap := _caption()
	var font := Ink.FONT
	var cw := font.get_string_size(cap, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x + 28.0
	var tab := Rect2(card.position + Vector2(PAD - 4.0, 8.0), Vector2(cw, 36))
	ci.draw_rect(tab, ComicArt.YELLOW)
	Ink.stroke(ci, _box(tab), Ink.DARK_INK, 2.5, seed_v + 40, 0.4)
	ci.draw_string(font, tab.position + Vector2(14, 27), cap, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Ink.DARK_INK)
	# A pencil line drawing itself along the bottom: how long until it goes.
	var total := _arrival(_arts.size() - 1) + HOLD - DELAY
	var f := clampf((_t - DELAY) / total, 0.0, 1.0)
	var y := card.end.y - 6.0
	var x0 := card.position.x + PAD
	if f > 0.0:
		ci.draw_line(Vector2(x0, y), Vector2(x0 + (card.size.x - PAD * 2.0) * f, y), Color(Ink.DARK_INK, 0.35), 3.0, true)


static func _box(r: Rect2) -> PackedVector2Array:
	return PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position])
