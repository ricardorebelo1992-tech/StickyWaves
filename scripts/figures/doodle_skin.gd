class_name DoodleSkin
extends RefCounted
## The Doodle Studio's drawing: the player's own head for the Doodle, kept as pen strokes so it
## stays crisp at any size and wobbles like the rest of the ink.
##
## Saved in `Sketchbook.skin`:
##   {"on": bool, "body": "" or "#rrggbb", "head": [{"c": "ink" or "#rrggbb", "w": float, "p": [x, y, x, y, ...]}]}
## Points are in a unit square (-1..1) centred on the head, where 1 = SPAN head radii, so the
## drawing scales with the figure (small in a fight, big on the title page). Widths are in head
## radii. "ink" strokes use the Doodle's own ink, so they follow the night page.

const SPAN := 3.0 ## The drawing area reaches this many head radii out from the head's centre.
const MAX_STROKES := 120
const MAX_POINTS := 6000
const WIDTHS := [0.2, 0.32, 0.5] ## Fine, medium and bold pens, in head radii.
const COLORS := ["ink", "#e0413a", "#f08c2a", "#f2c12e", "#3fae5a", "#3a7bd5", "#8a4fd0", "#ec6fae", "#8b5a2b", "#ffffff"]
const BODY_COLORS := ["", "#e0413a", "#3fae5a", "#3a7bd5", "#8a4fd0", "#ec6fae", "#8b5a2b", "#2b2b2b"]


static func active() -> bool:
	var s: Dictionary = Sketchbook.skin
	return bool(s.get("on", false)) and not (s.get("head", []) as Array).is_empty()


## The Doodle's body ink: the chosen colour, or the page's ink.
static func body_color(default_col: Color) -> Color:
	var hex := String(Sketchbook.skin.get("body", ""))
	return default_col if hex == "" or not active() else Color(hex)


## Puts the saved drawing on a figure (or puts the classic Doodle back).
static func apply(f: StickFigure, default_col: Color) -> void:
	if active():
		f.head_style = "custom"
		f.custom_head = Sketchbook.skin["head"]
		f.ink_color = body_color(default_col)
	else:
		f.head_style = "face"
		f.custom_head = []
		f.ink_color = default_col


## Draws the strokes around `center`. `ink` is the figure's ink (already tinted by hits);
## `flash` tints coloured strokes red too. `reveal` < 1 draws only the first strokes.
static func draw_head(ci: CanvasItem, center: Vector2, head_r: float, strokes: Array, ink: Color,
		flash: float, seed_value: int, reveal := 1.0, wobble := 0.5) -> void:
	var span := head_r * SPAN
	var shown := strokes.size() * clampf(reveal, 0.0, 1.0)
	for k in strokes.size():
		var part := clampf(shown - k, 0.0, 1.0)
		if part <= 0.0:
			break
		var st: Dictionary = strokes[k]
		var col := ink if String(st.get("c", "ink")) == "ink" else Color(String(st["c"])).lerp(Ink.HIT, flash * 0.8)
		col.a = ink.a
		var w := maxf(1.0, float(st.get("w", 0.3)) * head_r)
		var flat: Array = st.get("p", [])
		if flat.size() == 2:
			ci.draw_circle(center + Vector2(flat[0], flat[1]) * span, w * 0.5, col)
			continue
		var pts := PackedVector2Array()
		for i in range(0, flat.size() - 1, 2):
			pts.append(center + Vector2(float(flat[i]), float(flat[i + 1])) * span)
		Ink.stroke(ci, pts, col, w, seed_value + k * 3, wobble, part)


## Cleans a drawing loaded from a save or the cloud: known keys only, numbers in range, size caps.
static func sanitize(d: Variant) -> Dictionary:
	if typeof(d) != TYPE_DICTIONARY:
		return {}
	var out := {"on": bool(d.get("on", false)), "body": "", "head": []}
	var body := String(d.get("body", ""))
	if body == "" or body.is_valid_html_color():
		out["body"] = body
	var total := 0
	var head: Array = d.get("head", []) if typeof(d.get("head", [])) == TYPE_ARRAY else []
	for st: Variant in head:
		if typeof(st) != TYPE_DICTIONARY or out["head"].size() >= MAX_STROKES:
			continue
		var c := String(st.get("c", "ink"))
		if c != "ink" and not c.is_valid_html_color():
			c = "ink"
		var flat: Array = st.get("p", []) if typeof(st.get("p", [])) == TYPE_ARRAY else []
		var pts: Array = []
		for i in range(0, flat.size() - 1, 2):
			if total >= MAX_POINTS:
				break
			pts.append(clampf(float(flat[i]), -1.0, 1.0))
			pts.append(clampf(float(flat[i + 1]), -1.0, 1.0))
			total += 1
		if pts.size() >= 2:
			out["head"].append({"c": c, "w": clampf(float(st.get("w", 0.3)), 0.05, 1.5), "p": pts})
	return out
