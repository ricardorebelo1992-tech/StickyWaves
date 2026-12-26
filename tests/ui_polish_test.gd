extends SceneTree
## UI polish: smooth pencil loops (Ink.loop_points), the Coach's tab loop, the Boss Rush ring
## clear of the Book number, the Rubber Duck demo's readable hops, and the UI keeping clear of
## a phone's notch.
## Run: godot --headless --fixed-fps 60 -s res://tests/ui_polish_test.gd

var _failed := false


var Ink: GDScript
var Coach: GDScript
var RushCard: GDScript
var FriendDemo: GDScript
var Hud: GDScript


func _initialize() -> void:
	Ink = load("res://scripts/world/ink.gd")
	Coach = load("res://scripts/ui/coach.gd")
	RushCard = load("res://scripts/ui/rush_card.gd")
	FriendDemo = load("res://scripts/ui/friend_demo.gd")
	Hud = load("res://scripts/ui/hud.gd")
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print(("  ok   " if ok else "  FAIL ") + what)
	if not ok:
		_failed = true


## The sharpest turn between consecutive segments, in degrees.
func _sharpest(pts: PackedVector2Array) -> float:
	var worst := 0.0
	for i in range(1, pts.size() - 1):
		var a := pts[i] - pts[i - 1]
		var b := pts[i + 1] - pts[i]
		if a.length() > 0.01 and b.length() > 0.01:
			worst = maxf(worst, rad_to_deg(absf(a.angle_to(b))))
	return worst


func _run() -> void:
	print("Loops:")
	for r: float in [12.0, 60.0, 200.0]:
		for s in 5:
			var pts: PackedVector2Array = Ink.loop_points(Vector2.ZERO, Vector2(r, r * 0.7), s * 31 + 1, 3.0)
			if s == 0:
				_check(pts.size() >= 30, "a loop of radius %d has %d points (round, not a polygon)" % [int(r), pts.size()])
			_check(_sharpest(pts) < (32.0 if r < 20.0 else 22.0), "radius %d seed %d: no corners (sharpest turn %.1f deg)" % [int(r), s, _sharpest(pts)])
	var once: PackedVector2Array = Ink.loop_points(Vector2.ZERO, Vector2(50, 50), 3, 2.0, 1.1)
	var turned := 0.0
	for i in range(1, once.size()):
		turned += absf(once[i - 1].angle_to(once[i]))
	_check(turned > TAU, "a pencil loop goes round a bit more than once")

	print("Coach tab loop:")
	var tab := Rect2(100, 1100, 96, 110)
	var radii: Vector2 = Coach.tap_radii(tab, 0.0)
	var loop: PackedVector2Array = Ink.loop_points(tab.get_center(), radii, 21, 3.0, 1.18)
	var box := Rect2(loop[0], Vector2.ZERO)
	for p in loop:
		box = box.expand(p)
	_check(box.encloses(tab), "the loop goes round the whole tab")
	_check(box.size.x < tab.size.x * 1.6 and box.size.y < tab.size.y * 1.6, "and stays close to it")

	print("Boss Rush ring:")
	for i in 12:
		var t := Rect2(Vector2(40 + (i % 4) * 144, 300 + floori(i / 4.0) * 124), RushCard.CELL)
		var c: Vector2 = RushCard.tab_at(t)
		var nearest := INF
		for p in RushCard.lost_loop(t):
			nearest = minf(nearest, p.distance_to(c))
		_check(nearest > RushCard.TAB_R + 2.0, "sheet %d: the red ring keeps off the Book number (%.0f px)" % [i + 1, nearest - RushCard.TAB_R])

	print("Rubber Duck demo:")
	var demo: Node2D = FriendDemo.new("duck")
	root.add_child(demo)
	var highest := 0.0
	var arcs := 0
	for k in 4:
		var mid: float = lerpf(FriendDemo.DUCK_LEGS[k], FriendDemo.DUCK_LEGS[k + 1], 0.5)
		demo._pose(mid)
		var base: float = minf(FriendDemo.DUCK_STOPS[k].y, FriendDemo.DUCK_STOPS[k + 1].y)
		highest = maxf(highest, base - demo._fig.position.y)
		_check(base - demo._fig.position.y >= 20.0, "hop %d is high in the air halfway (%.0f px)" % [k + 1, base - demo._fig.position.y])
		for fx: Dictionary in demo._fx:
			if String(fx["kind"]) == "arc":
				arcs += 1
	_check(arcs >= 4, "every hop leaves a dashed pencil arc")
	# It hangs at the top: the middle third of a hop stays near the peak.
	var near_top := 0
	var t0: float = FriendDemo.DUCK_LEGS[1]
	var t1: float = FriendDemo.DUCK_LEGS[2]
	for i in 30:
		demo._pose(lerpf(t0, t1, i / 30.0))
		if FriendDemo.DUCK_STOPS[1].y - demo._fig.position.y > FriendDemo.DUCK_HOP[1] * 0.8:
			near_top += 1
	_check(near_top >= 10, "the duck lingers near the top of a hop (%d/30 frames)" % near_top)
	demo.queue_free()

	print("Notch:")
	var game_ui: GDScript = load("res://scripts/ui/game_ui.gd")
	game_ui.fake_insets = Vector2(70, 24)
	root.add_child(load("res://scenes/main.tscn").instantiate())
	for i in 3:
		await process_frame
	var main := root.get_node("Main")
	var ui: Control = main.ui
	_check(is_equal_approx(ui.offset_top, 70.0) and is_equal_approx(ui.offset_bottom, -24.0), "the UI keeps clear of a notch and a gesture bar")
	_check(ui.hud.get_global_rect().position.y >= 70.0, "the HUD sits under the notch")
	var view := root.get_visible_rect().size
	var tabs: Rect2 = ui.tab_button("Margin").get_global_rect()
	_check(tabs.end.y <= view.y - 24.0 + 1.0, "the tabs sit above the gesture bar")
	var page: Rect2 = main.battlefield.page_rect if "page_rect" in main.battlefield else Rect2()
	if page.size != Vector2.ZERO:
		_check(page.position.y + main.battlefield.base_position.y >= 70.0 + Hud.HEIGHT - 1.0, "the fight's page starts under the lowered HUD")
	game_ui.fake_insets = Vector2(-1, -1)
	_check(ui.safe_insets() == Vector2.ZERO, "no insets off a phone")

	print("PASSED" if not _failed else "FAILED")
	quit(1 if _failed else 0)
