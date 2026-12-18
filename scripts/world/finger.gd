extends RefCounted
## The phone world's tool: a fingertip touching the screen, with the glowing swipe trail it
## leaves behind. Shared by the redraw (RedrawPen) and the erase (EraserTool).

const SKIN := Color("f0c4a4")
const NAIL := Color("f8e2d6")


## Adds the tool's current position to `trail` and drops points older than `life` seconds.
## Each point is {pos, age}.
static func track(trail: Array, pos: Vector2, delta: float, life := 0.35) -> void:
	for p in trail:
		p["age"] += delta
	trail.append({"pos": pos, "age": 0.0})
	while not trail.is_empty() and trail[0]["age"] > life:
		trail.pop_front()


## Draws the swipe trail (fading toward its tail), then the finger with its pad on `origin`
## (the node's position). `alpha` fades the whole thing in and out.
static func draw(ci: CanvasItem, origin: Vector2, trail: Array, alpha: float, glow: Color, life := 0.35) -> void:
	for i in range(1, trail.size()):
		var a: Dictionary = trail[i - 1]
		var b: Dictionary = trail[i]
		var k: float = 1.0 - float(b["age"]) / life
		if k <= 0.0:
			continue
		ci.draw_line(a["pos"] - origin, b["pos"] - origin, Color(glow, 0.22 * k * alpha), 18.0 * k + 4.0)
		ci.draw_line(a["pos"] - origin, b["pos"] - origin, Color(1, 1, 1, 0.7 * k * alpha), 4.0 * k + 1.0)
	# A soft touch ripple under the pad.
	Ink.disc(ci, Vector2.ZERO, 16.0, Color(glow, 0.25 * alpha))
	# The finger comes in from the lower right, leaning like a right hand's index finger.
	ci.draw_set_transform(Vector2.ZERO, -0.55, Vector2.ONE)
	var shade := Color(0.55, 0.35, 0.28, alpha)
	var finger := Rect2(-13, 2, 26, 120)
	ci.draw_rect(finger, Color(SKIN, alpha))
	Ink.disc(ci, Vector2(0, 2 + 13), 13.0, Color(SKIN, alpha))
	ci.draw_rect(Rect2(-9, 8, 18, 16), Color(NAIL, alpha))
	Ink.disc(ci, Vector2(0, 8 + 9), 9.0, Color(NAIL, alpha))
	ci.draw_line(Vector2(-8, 52), Vector2(8, 52), Color(shade, 0.45 * alpha), 1.5)
	ci.draw_line(Vector2(-7, 57), Vector2(7, 57), Color(shade, 0.35 * alpha), 1.2)
	Ink.line(ci, PackedVector2Array([Vector2(-13, 122), Vector2(-13, 15)]), shade, 2.2)
	Ink.line(ci, PackedVector2Array([Vector2(13, 15), Vector2(13, 122)]), shade, 2.2)
	Ink.arc(ci, Vector2(0, 15), 13.0, PI, TAU, 10, shade, 2.2)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
