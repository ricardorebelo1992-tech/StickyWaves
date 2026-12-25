extends SceneTree
## Phone performance guards: Field Guide cards off screen (scrolled away) don't redraw or step
## their Scribble, cards that scroll in come alive, a closed screen stops processing, and the
## grid-based Scribble separation pushes exactly like checking every pair.
## Phone pass 2: Scribbles under an open notebook screen or off screen redraw only every
## COVERED_EVERY frames; the quick distance check in Enemy.touches never misses a real touch; the
## Margin's ring redraws at the boil rate when still, ~30 fps while something moves, never off
## screen; picture buttons step at ~30 fps; the HUD doesn't redraw every frame while a text
## announcement sits still; halftone dots are baked once into a texture.
## Run: godot --headless --fixed-fps 60 -s res://tests/perf_test.gd
## (tests/perf_bench.gd times the crowded scenes: fights, bosses, Daily Page, Boss Rush, Margin...)

var _frame := 0
var _ok := true
var _screen: Control
var _scroll: ScrollContainer
var _draws := {} ## CanvasItem instance id -> redraws counted.
var _cards: Array = []


func _process(_delta: float) -> bool:
	_frame += 1
	match _frame:
		1:
			for id: String in load("res://scripts/ui/field_guide_screen.gd").guide_ids():
				root.get_node("Sketchbook").meet(id)
			_screen = load("res://scripts/ui/field_guide_screen.gd").new()
			_screen.position = Vector2.ZERO
			_screen.size = Vector2(640, 1000)
			root.add_child(_screen)
			_screen.mark_dirty()
		10:
			_scroll = _screen.find_children("*", "ScrollContainer", true, false)[0]
			_cards = _screen.find_children("*", "GuideCard", true, false)
			_check(_cards.size() > 30, "the Field Guide should have its cards (%d)" % _cards.size())
			_check(_scroll.clip_contents, "the scroll view should clip, so cards can tell they're off screen")
			for card: Control in _cards:
				_hook(card)
		70:
			_check_culling("top")
			_scroll.scroll_vertical = 999999
			_draws.clear()
		90:
			_draws.clear()
		150:
			_check_culling("end")
			_screen.visible = false
		152:
			_check(_screen.process_mode == Node.PROCESS_MODE_DISABLED and not (_cards[0] as Node).can_process(),
				"a closed screen should stop processing")
			_screen.visible = true
			# The fight is paused behind an open screen: the page must still take input (drag to
			# scroll from a button) and animate, so it must run while paused.
			paused = true
			var page: Node = _screen.find_children("*", "SmoothScroll", true, false)[0]
			_check(_screen.process_mode == Node.PROCESS_MODE_ALWAYS and page.can_process(),
				"an open screen should process again, even with the fight paused")
			paused = false
			_separation_ok()
			_touches_ok()
			_screen.visible = false
			_start_figures()
		161, 162, 163, 164, 165, 166, 167, 168, 169, 170, 171, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 182, 183, 184:
			_step_figures()
		185:
			_check_figures()
			_start_widgets()
		246:
			_check_widgets("still")
			(_ring as Object).set("drag_item", {"kind": "sticker", "id": "fire"})
		306:
			_check_widgets("moving")
			_ring.visible = false
			_button.visible = false
		336:
			_check(_draw_count(_ring) == 0 and _draw_count(_button) == 0, "a hidden ring or picture button should not redraw (%d, %d)" % [_draw_count(_ring), _draw_count(_button)])
			_halftone_ok()
			for c: Node in [_ring, _button, _hud, _screen]:
				c.free()
			print("PERF TEST ", "PASSED" if _ok else "FAILED")
			quit(0 if _ok else 1)
	if _frame > 185 and _frame < 336:
		_tally_widgets()
	return false


# --- Phone pass 2 ------------------------------------------------------------------------------

var _figs: Array = [] ## [enemy, draws]: in plain view, under a screen, off screen.
var _fig_draws := [0, 0, 0]


func _start_figures() -> void:
	var enemy_script: GDScript = load("res://scripts/figures/enemy.gd")
	var sf: GDScript = load("res://scripts/figures/stick_figure.gd")
	sf.set("crowd", 60)
	sf.set("view", Rect2(-400, -700, 800, 1400))
	sf.set("cover", Rect2(-300, -500, 600, 900))
	for i in 3:
		var e: Node2D = enemy_script.new()
		e.setup("basic", 1)
		e.on_page = true
		e.crowd_throttle = true
		e.position = [Vector2(0, -600), Vector2(0, 0), Vector2(0, 2000)][i]
		root.add_child(e)
		e.set_process(false) # (no Battlefield here: the test steps its pose itself)
		var k := i
		e.draw.connect(func() -> void: _fig_draws[k] += 1)
		_figs.append(e)


func _step_figures() -> void:
	for e: Node2D in _figs:
		e.call("animate", 1.0 / 60.0)


func _check_figures() -> void:
	# 24 frames: in view (crowd of 60) on threes = 8; under the screen or off screen: 24 / 8 = 3.
	_check(_fig_draws[0] >= 6, "a Scribble in plain view should redraw on threes (%d in 24 frames)" % _fig_draws[0])
	_check(_fig_draws[1] <= 4, "a Scribble under a notebook screen should redraw rarely (%d in 24 frames)" % _fig_draws[1])
	_check(_fig_draws[2] <= 4, "a Scribble off screen should redraw rarely (%d in 24 frames)" % _fig_draws[2])
	var sf: GDScript = load("res://scripts/figures/stick_figure.gd")
	sf.set("cover", Rect2())
	sf.set("view", Rect2())
	sf.set("crowd", 0)
	for e: Node in _figs:
		e.free()


## The quick distance check in Enemy.touches gives the same answer as the capsule, for every
## body, grown or not.
func _touches_ok() -> void:
	var enemy_script: GDScript = load("res://scripts/figures/enemy.gd")
	seed(3)
	var bad := 0
	var tried := 0
	for id: String in root.get_node("Balance").data["enemies"]:
		var e: Node2D = enemy_script.new()
		e.setup(id, 1)
		for grow in 2:
			if grow == 1:
				e.height *= 1.35 # an Elite / a Daily giant
			e.position = Vector2(randf_range(-200, 200), randf_range(-200, 200))
			for k in 40:
				var p: Vector2 = e.position + Vector2.from_angle(randf() * TAU) * randf_range(0.0, e.height * 2.0)
				var r := randf_range(2.0, 30.0)
				var seg: PackedVector2Array = e.body_segment()
				var want: bool = Geometry2D.get_closest_point_to_segment(p, seg[0], seg[1]).distance_to(p) <= float(e.body_width()) + r
				tried += 1
				if e.touches(p, r) != want:
					bad += 1
		e.free()
	_check(tried > 1000 and bad == 0, "Enemy.touches should match the capsule exactly (%d wrong of %d)" % [bad, tried])


var _ring: Control
var _button: Control
var _hud: Control
var _widget_draws := {}


func _start_widgets() -> void:
	root.get_node("Sketchbook").hints_seen.append("margin_ring") # no tutorial finger
	_ring = load("res://scripts/ui/ring_view.gd").new()
	_ring.position = Vector2(0, 0)
	_ring.size = Vector2(600, 600)
	root.add_child(_ring)
	_button = load("res://scripts/ui/pic_button.gd").new(Vector2(60, 60), func(_ci: CanvasItem, _t: float) -> void: pass)
	_button.position = Vector2(10, 620)
	root.add_child(_button)
	_hud = load("res://scripts/ui/hud.gd").new()
	_hud.size = Vector2(640, 200)
	root.add_child(_hud)
	for c: CanvasItem in [_ring, _button, _hud]:
		var id := c.get_instance_id()
		_widget_draws[id] = 0
		c.draw.connect(func() -> void: _widget_draws[id] = int(_widget_draws[id]) + 1)
	root.get_node("GameState").announce("Page 3")


func _draw_count(c: CanvasItem) -> int:
	return int(_widget_draws.get(c.get_instance_id(), 0))


func _tally_widgets() -> void:
	pass


func _check_widgets(what: String) -> void:
	# 60 frames at 60 fps. Still: the boil steps 8 times a second. Moving: ~30 fps.
	var ring := _draw_count(_ring)
	if what == "still":
		_check(ring <= 12, "a still ring should only redraw as the ink boils (%d in 60 frames)" % ring)
		var hud := _draw_count(_hud)
		_check(hud <= 12, "the HUD should not redraw every frame while a text announcement sits (%d in 60 frames)" % hud)
	else:
		_check(ring >= 20 and ring <= 36, "a ring with a sticker carried should redraw at ~30 fps (%d in 60 frames)" % ring)
	var b := _draw_count(_button)
	_check(b >= 20 and b <= 36, "%s: a picture button should step at ~30 fps (%d in 60 frames)" % [what, b])
	for id: int in _widget_draws:
		_widget_draws[id] = 0


## Halftone dots are baked into one texture (just the corner they're in) and reused.
func _halftone_ok() -> void:
	var comic: GDScript = load("res://scripts/ui/comic_art.gd")
	var baked: Array = comic.call("_bake_halftone", Vector2(720, 1280), Vector2(720, 1280))
	var tex: Texture2D = baked[0]
	_check(tex != null and tex.get_width() < 720 and tex.get_height() < 1280,
		"the halftone should bake into a texture of just its corner (%s)" % [tex.get_size() if tex else "none"])
	var img := tex.get_image()
	var dots := 0
	for y in range(0, img.get_height(), 3):
		for x in range(0, img.get_width(), 3):
			if img.get_pixel(x, y).a > 0.5:
				dots += 1
	_check(dots > 100, "the baked halftone should have its dots (%d)" % dots)


## Counts redraws of a card and everything drawn inside it (its Scribble, words and pictures).
func _hook(n: Node) -> void:
	if n is CanvasItem:
		var id := n.get_instance_id()
		(n as CanvasItem).draw.connect(func() -> void: _draws[id] = int(_draws.get(id, 0)) + 1)
	for c in n.get_children():
		_hook(c)


func _card_draws(n: Node) -> int:
	var total := int(_draws.get(n.get_instance_id(), 0))
	for c in n.get_children():
		total += _card_draws(c)
	return total


func _check_culling(where: String) -> void:
	var on_screen: GDScript = load("res://scripts/ui/on_screen.gd")
	var seen := 0
	for card: Control in _cards:
		var n := _card_draws(card)
		if on_screen.seen(card):
			seen += 1
			_check(n > 0, "%s: on-screen card %s should animate" % [where, card.type_id])
		else:
			_check(n == 0, "%s: off-screen card %s redrew %d times" % [where, card.type_id, n])
	_check(seen > 0 and seen < _cards.size() / 2, "%s: only a few cards should be on screen (%d)" % [where, seen])


## The grid in Battlefield.separation gives the same push as checking every pair.
func _separation_ok() -> void:
	var bf: Node2D = load("res://scripts/world/battlefield.gd").new()
	var enemy_script: GDScript = load("res://scripts/figures/enemy.gd")
	seed(5)
	for i in 50:
		var e: Node2D = enemy_script.new()
		e.setup("basic" if i % 3 else "blob", 1)
		e.position = Vector2(randf_range(0, 300), randf_range(0, 300))
		bf.enemies.append(e)
	for e: Node2D in bf.enemies:
		var want := Vector2.ZERO
		for o: Node2D in bf.enemies:
			var d: Vector2 = e.position - o.position
			var min_d: float = (e.hit_radius + o.hit_radius) * 1.1
			if o != e and d.length_squared() < min_d * min_d and d.length_squared() > 0.0001:
				want += d.normalized() * (min_d - d.length()) * 6.0
		var got: Vector2 = bf.separation(e)
		_check(got.is_equal_approx(want), "separation: grid %s vs every pair %s" % [got, want])
	for e: Node in bf.enemies:
		e.free()
	bf.free()


func _check(cond: bool, msg: String) -> void:
	if not cond:
		print("FAIL: ", msg)
		_ok = false
