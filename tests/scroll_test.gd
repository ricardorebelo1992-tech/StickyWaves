extends SceneTree
## SmoothScroll's fake "finger away" event must be recognised at any screen scale: on a phone
## Godot scales it from window pixels into the 720×1280 view, so it never lands exactly on
## CANCEL_AT. Mistaking it for the finger threw the page to its end on every real phone.

func _init() -> void:
	var ok := true
	for k in [1.0, 0.75, 1.5, 0.375, 2.7]:
		var mm := InputEventMouseMotion.new()
		mm.position = SmoothScroll.CANCEL_AT * k
		var up := InputEventMouseButton.new()
		up.position = SmoothScroll.CANCEL_AT * k
		if not SmoothScroll._is_cancel(mm) or not SmoothScroll._is_cancel(up):
			print("FAIL: fake event at scale %s not recognised" % k)
			ok = false
	var real := InputEventMouseMotion.new()
	real.position = Vector2(300, 600)
	if SmoothScroll._is_cancel(real):
		print("FAIL: a real finger taken for the fake event")
		ok = false
	var edge := InputEventMouseMotion.new()
	edge.position = Vector2(-50, 600) # a finger sliding off the left edge
	if SmoothScroll._is_cancel(edge):
		print("FAIL: a finger just off-screen taken for the fake event")
		ok = false
	if ok:
		print("scroll_test PASSED")
	quit()
