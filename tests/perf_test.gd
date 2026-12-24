extends SceneTree
## Phone performance guards: Field Guide cards off screen (scrolled away) don't redraw or step
## their Scribble, cards that scroll in come alive, a closed screen stops processing, and the
## grid-based Scribble separation pushes exactly like checking every pair.
## Run: godot --headless --fixed-fps 60 -s res://tests/perf_test.gd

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
		160:
			print("PERF TEST ", "PASSED" if _ok else "FAILED")
			quit(0 if _ok else 1)
	return false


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
