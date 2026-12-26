extends SceneTree
## Stickers and gems onto weapons by press-and-hold and drag (KitDrag), with real touch events:
## a held sticker drops onto a ring weapon; a gem dropped on a weapon with no socket flies back;
## a quick drag that starts on a sticker scrolls the page instead; "Auto" fills the ring; a sticker
## comes off by a tap or a drag off the weapon; a gem carried onto its two twins merges; the
## Coach's ghost carry shows once and is gone after the first sticker.
## Run: godot --headless --fixed-fps 60 -s res://tests/kit_drag_test.gd

var _failed := false
var _gs: Node
var _sb: Node
var _ui: Node
var _margin: Node
var _sc: ScrollContainer
var _kd: GDScript ## KitDrag, loaded once the autoloads are up.


func _initialize() -> void:
	seed(11)
	_sb = root.get_node("Sketchbook")
	_gs = root.get_node("GameState")
	for id: String in _gs.HINTS:
		_sb.hints_seen.append(id)
	for w: Dictionary in root.get_node("Balance").data["worlds"]:
		_sb.hints_seen.append("story_" + String(w["id"]))
		_sb.hints_seen.append("boss_" + String(w.get("boss", "")))
	_sb.hints_seen.append_array(["books_and_pages", "margin_ring"])
	root.add_child(load("res://scenes/main.tscn").instantiate())
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print(("  ok   " if ok else "  FAIL ") + what)
	if not ok:
		_failed = true


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame


## Sends `e` (in game pixels) to the page. Headless has no real window (its size is 0, so the
## usual window-to-game scaling is meaningless): the event goes straight into the viewport.
func _send(e: InputEvent) -> void:
	root.push_input(e, true)


## (Headless has no touch-to-mouse emulation, so this sends the mouse events a phone's touch
## becomes; the windowed touch check sends real ScreenTouch events.)
func _touch(pos: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	e.position = pos
	e.global_position = pos
	_send(e)


func _drag(pos: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.button_mask = MOUSE_BUTTON_MASK_LEFT
	e.position = pos
	e.global_position = pos
	_send(e)


## Press and hold at `a`, carry to `b` (the carried item's centre lands on `b`), let go.
func _carry(a: Vector2, b: Vector2) -> void:
	_touch(a, true)
	await _wait(24) # Past _kd.HOLD.
	var to: Vector2 = b - _kd.LIFT
	for i in 20:
		_drag(a.lerp(to, (i + 1) / 20.0))
		await process_frame
	_touch(to, false)
	await _wait(4)


func _tap(p: Vector2) -> void:
	_touch(p, true)
	await _wait(3)
	_touch(p, false)
	await _wait(4)


func _center(n: String) -> Vector2:
	var c := _margin.find_child(n, true, false) as Control
	return c.get_global_rect().get_center() if c else Vector2(-1, -1)


func _ring() -> Control:
	return _margin.find_children("*", "RingView", true, false)[0]


func _slot(i: int) -> Vector2:
	var r := _ring()
	return r.get_global_transform() * r.slot_pos(i)


## Scrolls so the ring's top is at the top of the page (the stickers and gems show under it).
func _to_ring() -> void:
	await _wait(2)
	_sc.scroll_vertical = int(_ring().global_position.y - _sc.global_position.y + _sc.scroll_vertical - 10)
	await _wait(3)


func _setup() -> void:
	_gs.weapons.clear()
	for i in _gs.equipped.size():
		_gs.equipped[i] = {}
	for p: Array in [["sword", "rare"], ["bow", "epic"], ["staff", "common"], ["sword", "uncommon"], ["bow", "legendary"], ["staff", "rare"], ["sword", "uncommon"], ["bow", "common"]]:
		_gs.add_weapon(_gs.make_weapon(p[0], p[1]))
	_gs.stickers = {"fire": 2, "lucky_star": 1, "battery": 1}
	_gs.stickers_changed.emit()
	_sb.gems = {"ruby:1": 3, "sapphire:1": 1}
	_sb.gems_changed.emit()


func _run() -> void:
	_kd = load("res://scripts/ui/kit_drag.gd")
	_ui = root.get_node("Main").ui
	_gs.hp = 1e9
	_gs.max_hp = 1e9
	root.get_node("Main").battlefield.process_mode = Node.PROCESS_MODE_DISABLED
	# Nothing over the page: the loading card, title and welcome note would catch the touches.
	for n: String in ["LoadingScreen", "TitleScreen", "WelcomeBack"]:
		for c in root.find_children(n, "", true, false):
			c.queue_free()
	paused = false
	_setup()
	_ui._show_screen("Margin")
	_margin = _ui.screen("Margin")
	await _wait(5)
	_sc = _margin.find_children("*", "ScrollContainer", true, false)[0]
	await _to_ring()
	var coach: Node = _ui.coach

	print("The first sticker: the Coach's ghost carry")
	var shown := false
	for i in 240:
		if coach.current() == "coach_sticker":
			shown = true
			break
		await process_frame
	_check(shown and String(coach._target.get("kind", "")) == "carry", "with a sticker owned, the ghost finger carries one onto the ring")

	print("Press, hold and carry a sticker onto a ring weapon")
	var target: Dictionary = _gs.equipped[0]
	_touch(_center("Sticker_fire"), true)
	await _wait(2)
	await _wait(22)
	_check(_margin._drag.lifted, "held still for a moment, it lifts")
	_check(_ring().drag_item == {"sticker": "fire"}, "the ring lights up the weapons with room")
	var full: Dictionary = _gs.make_weapon("sword", "common")
	full["stickers"] = ["battery"]
	_check(_kd.fits(target, {"sticker": "fire"}) and not _kd.fits(full, {"sticker": "fire"}), "only weapons with an empty slot can take it")
	_touch(_center("Sticker_fire"), false)
	await _wait(4)
	# Let go on the sheet: back home, nothing stuck.
	_check(target.get("stickers", []).is_empty() and int(_gs.stickers["fire"]) == 2, "let go where it was: nothing changes")
	await _to_ring()
	await _carry(_center("Sticker_fire"), _slot(0))
	_check(target.get("stickers", []) == ["fire"] and int(_gs.stickers["fire"]) == 1, "dropped on the weapon: it's stuck on")
	_check(not _kd.flash_of(target).is_empty(), "and the weapon shows the slap")
	await _wait(20)
	_check(coach.current() != "coach_sticker" and "coach_sticker" in _sb.hints_seen, "the ghost carry is done for good")

	print("A gem dropped where it can't go flies back")
	await _to_ring()
	var rare: Dictionary = _gs.equipped[0] # Rare: no sockets.
	await _carry(_center("Gem_ruby_1"), _slot(0))
	_check(rare.get("gems", []).is_empty() and int(_sb.gems["ruby:1"]) == 3, "a Rare weapon has no socket: the gem stays in the box")
	await _to_ring()
	var epic_slot := -1
	for i in _gs.equipped.size():
		if not _gs.equipped[i].is_empty() and _gs.equipped[i]["rarity"] == "epic":
			epic_slot = i
	await _carry(_center("Gem_ruby_1"), _slot(epic_slot))
	_check(_gs.equipped[epic_slot].get("gems", []) == ["ruby:1"] and int(_sb.gems["ruby:1"]) == 2, "onto the Epic weapon: set in its socket")

	print("A quick drag that starts on a sticker scrolls the page")
	await _to_ring()
	var before := _sc.scroll_vertical
	var a := _center("Sticker_lucky_star")
	_touch(a, true)
	await process_frame
	for i in 12:
		_drag(a + Vector2(0, -(i + 1) * 22))
		await process_frame
	_touch(a + Vector2(0, -264), false)
	await _wait(6)
	_check(absi(_sc.scroll_vertical - before) > 120, "the page moved (%d px)" % (_sc.scroll_vertical - before))
	_check(not _margin._drag.lifted and _margin._held.is_empty() and int(_gs.stickers.get("lucky_star", 0)) == 1, "nothing was lifted, picked or stuck")

	print("Tap, then tap still works")
	await _to_ring()
	await _tap(_center("Sticker_lucky_star"))
	await _wait(3)
	_check(_margin.info.is_open() and _margin.info.action() == "Equip", "a tap opens the window: what it does, and Equip")
	_margin.info.press_action()
	await _wait(3)
	_check(_margin._held == {"sticker": "lucky_star"}, "Equip picks the sticker up")
	_check(_margin.find_child("StickerInfo", true, false) != null, "and shows what it does under the sheet")
	await _tap(_slot(1))
	_check(_gs.equipped[1].get("stickers", []).has("lucky_star"), "a tap on a weapon sticks it on")

	print("Taking one off")
	await _to_ring()
	await _tap(_slot(0))
	_check(_margin._selected == _gs.equipped[0], "a tap on a weapon picks it up and shows its slots")
	await _wait(3)
	await _tap(_center("StickerSlot0"))
	_check(_gs.equipped[0].get("stickers", []).is_empty() and int(_gs.stickers.get("fire", 0)) == 2, "a tap on its sticker pops it back to the sheet")
	_gs.stick(_gs.equipped[0], "fire")
	await _wait(3)
	var sheet := _margin.find_children("*", "StickerSheet", true, false)[0] as Control
	await _carry(_center("StickerSlot0"), sheet.get_global_rect().get_center())
	_check(_gs.equipped[0].get("stickers", []).is_empty() and int(_gs.stickers.get("fire", 0)) == 2, "dragging it off the weapon puts it back on the sheet")
	_margin._selected = {} # Put the weapon down.
	_margin.mark_dirty()

	print("Gems: three merge into one")
	await _to_ring()
	_sb.gems["ruby:1"] = 3
	_sb.gems_changed.emit()
	await _wait(3)
	# The finger stays on the gem; the lifted one floats just above, still over its twins.
	var gc := _center("Gem_ruby_1")
	await _carry(gc, gc + _kd.LIFT)
	_check(int(_sb.gems.get("ruby:2", 0)) == 1 and not _sb.gems.has("ruby:1"), "carried onto its twins, 3 rubies become a Polished Ruby")

	print("Auto")
	await _to_ring()
	_gs.stickers = {"gold_star": 3, "fire": 4, "bolt": 2}
	_gs.stickers_changed.emit()
	_sb.gems = {"topaz:2": 1, "ruby:3": 1, "sapphire:1": 2}
	_sb.gems_changed.emit()
	await _wait(3)
	var auto := _margin.find_child("AutoKit", true, false) as Button
	_check(auto != null and not auto.disabled, "the wand is ready while slots are empty")
	auto.pressed.emit()
	await _wait(3)
	var full_up := true
	var elements_ok := true
	for w: Dictionary in _gs.equipped:
		if w.is_empty():
			continue
		full_up = full_up and (w.get("stickers", []).size() == _gs.sticker_slots(w) or _gs.best_sticker_for(w) == "")
		var el := 0
		for k: String in w.get("stickers", []):
			if String(_gs.sticker_def(k).get("element", "")) != "":
				el += 1
		elements_ok = elements_ok and el <= 1
	_check(full_up and int(_gs.stickers.get("gold_star", 0)) == 0, "every empty slot that a sticker can help got one, Gold Stars first")
	_check(elements_ok, "never two elements on one weapon")
	var legendary: Dictionary = {}
	for w: Dictionary in _gs.equipped:
		if not w.is_empty() and w["rarity"] == "legendary":
			legendary = w
	_check(legendary.get("gems", []).size() == 1 and _gs.gem_tier(String(legendary["gems"][0])) == 3, "the best gem that fits went in the Legendary")
	_check(not _gs.auto_kit_ready() or _gs.auto_kit() == 0, "nothing left for the wand to do")

	print("KIT DRAG TEST ", "FAILED" if _failed else "PASSED")
	var audio := root.get_node("Audio")
	for p: AudioStreamPlayer in audio._pool + audio._music.values():
		p.stop()
	root.get_node("Main").queue_free()
	await _wait(3)
	quit(1 if _failed else 0)
