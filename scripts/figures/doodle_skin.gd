class_name DoodleSkin
extends RefCounted
## The Doodle Studio's drawing: the player's own look for the Doodle (head, body, arms, legs),
## kept as pen strokes so it stays crisp at any size and wobbles like the rest of the ink.
##
## Saved in `Sketchbook.skin`:
##   {"on": bool, "body": "" or "#rrggbb", "keep": {"torso": bool, "arm": bool, "leg": bool},
##    "mode": "parts" or "free",
##    "head" / "torso" / "arm" / "leg" / "free": [{"c": "ink" or "#rrggbb", "w": float, "p": [x, y, ...]}]}
## Mode "free" ("Draw anything"): one whole drawing replaces the stick figure. Its points are in a
## box as tall as the figure and as wide (y = -1 top, +1 the feet), and it moves as one piece:
## it hops and sways when walking, squashes when hit, leans into attacks.
## Mode "parts" ("Dress the Doodle"): drawings ride on the stick figure's head and bones.
## Head points are in a unit square (-1..1) centred on the head, where 1 = SPAN head radii.
## Body-part points ride on their bone: y runs from the bone's root (-1: neck, shoulder, hip) to
## its tip (+1: hip, hand, foot), so arms and legs bend at the elbow and knee; x is across the
## bone, 1 = ACROSS[part] bone lengths. Both arms share one drawing, as do both legs. "keep" says
## whether the plain stick line is still drawn under that part. Widths are in head radii; "ink"
## strokes use the Doodle's own ink, so they follow the night page.
##
## The Bookshop's clothes (head, body and legs pieces, Store.worn(), see Outfits) and ink are worn
## on top: `current()` is the look the Doodle really has. The clothes' strokes join the Studio
## drawing's own ("parts" mode; a "Draw anything" drawing replaces the whole figure, so it wears
## no outfit), or sit on the classic Doodle, whose head and eyes are then drawn as strokes too
## ("classic_head": true) so the hat goes over them. The equipped ink is the body colour unless the drawing sets its own.
## Head pieces grow with a big drawn head (`head_fit`), and on a dark page dark strokes get a thin
## light halo (`halo`) so a top hat or black trousers still read.
##
## Stickers ("stickers": [{"id", "on", "side", "x", "y", "s", "r"}]): owned Bookshop pieces the
## player placed anywhere in the Studio, as many as MAX_STICKERS, on top of the worn clothes. "on"
## is the part they ride on ("free" in "Draw anything"), "side" which arm or leg (0 the front one,
## 1 the back; a sticker sits on that limb only, in "arm_0", "leg_1"... of the dressed look),
## (x, y) where the piece's middle sits in that part's frame, s its size (1 = as worn) and r its
## turn in radians. A piece is drawn with its own part's strokes (a hat's head, a shirt's body,
## a shoe's leg: `sticker_art`), moved into the target part's frame. Pieces no longer owned are
## skipped.

const SPAN := 3.0 ## The drawing area reaches this many head radii out from the head's centre.
const PARTS := ["head", "torso", "arm", "leg"]
const ALL_PARTS := ["head", "torso", "arm", "leg", "free"]
const LIMB_KEYS := ["arm_0", "arm_1", "leg_0", "leg_1"] ## One-limb sticker strokes in a dressed look.
const ACROSS := {"torso": 0.5, "arm": 0.3, "leg": 0.25}
const LENGTH := {"torso": 0.33, "arm": 0.35, "leg": 0.47} ## Bone length as a share of the figure's height.
const MAX_STROKES := 200
const MAX_POINTS := 6000
const WIDTHS := [0.2, 0.32, 0.5] ## Fine, medium and bold pens, in head radii.
const COLORS := ["ink", "#e0413a", "#f08c2a", "#f2c12e", "#3fae5a", "#3a7bd5", "#8a4fd0", "#ec6fae", "#8b5a2b", "#ffffff"]
const MAX_STICKERS := 12
const STICKER_ROOM := 2.5 ## How far out of its part's frame a sticker may sit, in frame units.
const BODY_COLORS := ["", "#e0413a", "#3fae5a", "#3a7bd5", "#8a4fd0", "#ec6fae", "#8b5a2b", "#2b2b2b"]


static func active() -> bool:
	return bool(Sketchbook.skin.get("on", false)) and has_drawing(Sketchbook.skin)


static func has_drawing(s: Dictionary) -> bool:
	if _has_stickers(s):
		return true
	if String(s.get("mode", "parts")) == "free":
		return not (s.get("free", []) as Array).is_empty()
	for part: String in PARTS:
		if not (s.get(part, []) as Array).is_empty():
			return true
	return false


## True if `s` has stickers for its own mode.
static func _has_stickers(s: Dictionary) -> bool:
	var free := String(s.get("mode", "parts")) == "free"
	for st: Variant in s.get("stickers", []):
		if st is Dictionary and (String((st as Dictionary).get("on", "")) == "free") == free:
			return true
	return false


## The Doodle's body ink: the chosen colour, or the page's ink.
static func body_color(default_col: Color) -> Color:
	var hex := String(current().get("body", ""))
	return default_col if hex == "" else Color(hex)


## Puts the Doodle's look (Studio drawing, outfit and ink) on a figure, or the classic Doodle.
## Cheap enough to call every frame: the merged look is only rebuilt when something changes.
static func apply(f: StickFigure, default_col: Color) -> void:
	wear(f, current(), default_col)


static var _look: Dictionary = {}
static var _look_key: Array = []
static var _look_src: Dictionary = {}
static var _look_dirty := true
static var _hooked := false


## The look the Doodle has now: the Studio drawing (if on) with the Bookshop clothes and ink.
static func current() -> Dictionary:
	var studio := active()
	var ids := _known(Store.worn())
	var ink_hex := String(Store.ink(String(Store.equipped.get("ink", "black"))).get("color", ""))
	if ids.is_empty() and ink_hex == "" and not (studio and _has_stickers(Sketchbook.skin)):
		return Sketchbook.skin if studio else {}
	if not _hooked:
		_hooked = true
		Store.equipped_changed.connect(func() -> void: _look_dirty = true)
		Store.owned_changed.connect(func() -> void: _look_dirty = true)
		Sketchbook.skin_changed.connect(func() -> void: _look_dirty = true)
	var key := [ids, ink_hex, studio, Ink.PLAYER]
	if _look_dirty or key != _look_key or not is_same(_look_src, Sketchbook.skin):
		_look = _dress(Sketchbook.skin if studio else {}, ids, ink_hex)
		_look_key = key
		_look_src = Sketchbook.skin
		_look_dirty = false
	return _look


## The Doodle's look as if it wore `outfits` (one piece id, or a list of them: head, body and
## legs, mixed from anywhere) and ink `ink_id`, for previews and thumbnails: the Studio drawing
## (if on) dressed like `current()` would dress it.
## `studio` false: the plain Doodle (shop cards show the piece itself, never covered by your drawing).
static func look(outfits: Variant, ink_id: String, studio := true) -> Dictionary:
	var ink_hex := String(Store.ink(ink_id).get("color", ""))
	var ids: Array[String] = []
	if outfits is String:
		ids.append(String(outfits))
	elif outfits is Array:
		for id: Variant in outfits:
			ids.append(String(id))
	ids = _known(ids)
	var base: Dictionary = Sketchbook.skin if studio and active() else {}
	if ids.is_empty() and ink_hex == "" and not _has_stickers(base):
		return base
	return _dress(base, ids, ink_hex)


## The ids in `ids` that have a drawing.
static func _known(ids: Array[String]) -> Array[String]:
	var out: Array[String] = []
	for id in ids:
		if id != "" and not Outfits.skin(id).is_empty():
			out.append(id)
	return out


## Drawing `s` ({} = the classic Doodle) wearing the clothes `ids` with body ink `ink_hex`.
static func _dress(s: Dictionary, ids: Array[String], ink_hex: String) -> Dictionary:
	var out := s.duplicate()
	if s.is_empty():
		out = {"on": true, "body": "", "mode": "parts", "keep": {"torso": true, "arm": true, "leg": true}}
	if String(out.get("body", "")) == "":
		out["body"] = ink_hex
	var free := String(out.get("mode", "parts")) == "free"
	# Outfit lines drawn in "ink" stay pencil-coloured even on a coloured Doodle.
	var pencil := "ink" if String(out["body"]) == "" else "#" + Ink.PLAYER.to_html(false)
	if not free:
		var fit := head_fit(s)
		for id in ids:
			var outfit := Outfits.skin(id)
			for part: String in PARTS:
				var extra: Array = outfit.get(part, [])
				_add_strokes(out, part, _scaled(extra, fit) if part == "head" and fit != 1.0 else extra, pencil)
	for raw: Variant in s.get("stickers", []):
		var st: Dictionary = raw if raw is Dictionary else {}
		var id := String(st.get("id", ""))
		var on := String(st.get("on", ""))
		if id == "" or not on in ALL_PARTS or not Store.owns(id) or (on == "free") != free:
			continue
		var key := on if not on in ["arm", "leg"] else "%s_%d" % [on, clampi(int(st.get("side", 0)), 0, 1)]
		_add_strokes(out, key, sticker_strokes(st), pencil)
	if not free and (s.get("head", []) as Array).is_empty() and not (out.get("head", []) as Array).is_empty():
		out["classic_head"] = true
	return out


## How much bigger than the classic head drawing `s`'s own head is (1 without one): head pieces
## are scaled by it, so a hat sits on top of a big drawn head and a beard hangs from its chin
## instead of covering the face. Most of the head's points (not the odd stray ear) count.
static func head_fit(s: Dictionary) -> float:
	var d: Array[float] = []
	for st: Variant in s.get("head", []):
		var flat: Array = (st as Dictionary).get("p", []) if st is Dictionary else []
		for i in range(0, flat.size() - 1, 2):
			d.append(Vector2(float(flat[i]), float(flat[i + 1])).length())
	if d.size() < 4:
		return 1.0
	d.sort()
	return snappedf(clampf(d[int(d.size() * 0.85)] / Outfits.R, 0.8, 2.4), 0.05)


## `strokes` (head square) scaled by `k` around the head's centre, lines a little thicker.
static func _scaled(strokes: Array, k: float) -> Array:
	var out: Array = []
	for st: Dictionary in strokes:
		var p: Array = []
		for v: Variant in st["p"]:
			p.append(float(v) * k)
		out.append({"c": st["c"], "w": float(st["w"]) * sqrt(k), "p": p})
	return out


## Drawing `s` as a fight would show it once saved: its stickers, the worn clothes and the
## equipped ink (an empty drawing is the classic Doodle). What the Studio's previews show.
static func dressed(s: Dictionary) -> Dictionary:
	var ink_hex := String(Store.ink(String(Store.equipped.get("ink", "black"))).get("color", ""))
	return _dress(s if has_drawing(s) else {}, _known(Store.worn()), ink_hex)


## Adds `extra` strokes to `out[part]` (a new array), "ink" lines in `pencil`.
static func _add_strokes(out: Dictionary, part: String, extra: Array, pencil: String) -> void:
	if extra.is_empty():
		return
	var merged: Array = (out.get(part, []) as Array).duplicate()
	for st: Dictionary in extra:
		merged.append(st if String(st["c"]) != "ink" else {"c": pencil, "w": st["w"], "p": st["p"]})
	out[part] = merged


# --- stickers ----------------------------------------------------------------

static var _art: Dictionary = {}


## Part `part`'s frame units in head radii (x across, y along the bone).
static func unit(part: String) -> Vector2:
	if part == "head":
		return Vector2(SPAN, SPAN)
	if part == "free":
		return Vector2(5.0, 5.0) # Half the figure's height.
	var half := float(LENGTH.get(part, 0.33)) * 5.0
	return Vector2(float(ACROSS.get(part, 0.3)) * half * 2.0, half)


## Piece `id` as a sticker: the strokes of its own part (a hat's head, a shirt's body, a shoe's
## leg) in head radii around their middle, and `half` its half-size. {} if it has no drawing.
static func sticker_art(id: String) -> Dictionary:
	if _art.has(id):
		return _art[id]
	var outfit := Outfits.skin(id)
	if outfit.is_empty():
		return {}
	var part := String({"body": "torso", "legs": "leg"}.get(Store.slot_of(id), "head"))
	for p: String in [part] + PARTS:
		if not (outfit.get(p, []) as Array).is_empty():
			part = p
			break
	var src: Array = outfit.get(part, [])
	if src.is_empty():
		return {}
	var u := unit(part)
	var lo := Vector2(INF, INF)
	var hi := -lo
	for st: Dictionary in src:
		var flat: Array = st["p"]
		for i in range(0, flat.size() - 1, 2):
			var q := Vector2(flat[i], flat[i + 1]) * u
			lo = lo.min(q)
			hi = hi.max(q)
	var mid := (lo + hi) * 0.5
	var strokes: Array = []
	for st: Dictionary in src:
		var flat: Array = st["p"]
		var p: Array = []
		for i in range(0, flat.size() - 1, 2):
			var q := Vector2(flat[i], flat[i + 1]) * u - mid
			p.append_array([q.x, q.y])
		strokes.append({"c": st["c"], "w": st["w"], "p": p})
	var art := {"part": part, "strokes": strokes, "mid": mid, "half": ((hi - lo) * 0.5).max(Vector2(0.3, 0.3))}
	_art[id] = art
	return art


## Sticker `st` as strokes in its part's frame.
static func sticker_strokes(st: Dictionary) -> Array:
	var art := sticker_art(String(st.get("id", "")))
	if art.is_empty():
		return []
	var u := unit(String(st.get("on", "head")))
	var at := Vector2(float(st.get("x", 0.0)), float(st.get("y", 0.0)))
	var sc := float(st.get("s", 1.0))
	var rot := float(st.get("r", 0.0))
	var out: Array = []
	for a: Dictionary in art["strokes"]:
		var flat: Array = a["p"]
		var p: Array = []
		for i in range(0, flat.size() - 1, 2):
			var q := (Vector2(flat[i], flat[i + 1]) * sc).rotated(rot) / u + at
			p.append_array([q.x, q.y])
		out.append({"c": a["c"], "w": float(a["w"]) * sc, "p": p})
	return out


## A sticker of piece `id` where it is worn: its own part, its usual spot, usual size.
static func natural_sticker(id: String) -> Dictionary:
	var art := sticker_art(id)
	if art.is_empty():
		return {}
	var at: Vector2 = art["mid"] / unit(String(art["part"]))
	return {"id": id, "on": art["part"], "side": 0, "x": at.x, "y": at.y, "s": 1.0, "r": 0.0}


## Where point `p` (a figure's local space, see StickFigure.bones()) lands on the Doodle: the
## truly nearest part and the point in its frame, {"on", "side", "at"}, kept within REACH of that
## part (`clamp_at`), so a piece dropped out in the air comes to rest against the Doodle.
## `free`: the drawing as a whole.
static func attach(bones: Dictionary, p: Vector2, free: bool) -> Dictionary:
	if free:
		var half := float(bones["height"]) * 0.5
		return {"on": "free", "side": 0, "at": clamp_at("free", (p - Vector2(0, -half)) / half)}
	var head: Vector2 = bones["head"]
	var hr: float = bones["head_r"]
	var best := {"on": "head", "side": 0, "at": (p - head) / (hr * SPAN)}
	# Distance to the head's outline (a little way around it counts as on it); the head wins ties.
	var best_d := maxf(0.0, p.distance_to(head) - hr * 1.2)
	for part: String in ["torso", "arm", "leg"]:
		var paths: Array = bones[part]
		for side in paths.size():
			var hit := _bone_hit(paths[side], part, p)
			if float(hit["d"]) < best_d:
				best_d = hit["d"]
				best = {"on": part, "side": side, "at": hit["at"]}
	best["at"] = clamp_at(String(best["on"]), best["at"])
	return best


## How far a sticker's middle may sit from its part, in head radii (more above the head, for
## stacked hats).
const REACH := 1.6
const REACH_UP := 4.5


## Frame point `at` of part `on` pulled back to within REACH of the part.
static func clamp_at(on: String, at: Vector2) -> Vector2:
	var u := unit(on)
	if on == "free":
		return at.clamp(Vector2(-1.3, -1.3), Vector2(1.3, 1.1))
	if on == "head":
		return at.clamp(Vector2(-REACH - 1.0, -REACH_UP) / u, Vector2(REACH + 1.0, REACH + 1.0) / u)
	var room := Vector2(REACH / u.x, 1.0 + REACH / u.y)
	return at.clamp(-room, room)


## The nearest point of bone `path` to `p`: its distance "d" and `p` in the bone's frame "at".
static func _bone_hit(path: PackedVector2Array, part: String, p: Vector2) -> Dictionary:
	var cum: Array[float] = [0.0]
	for i in range(1, path.size()):
		cum.append(cum[i - 1] + path[i].distance_to(path[i - 1]))
	var total: float = maxf(cum[cum.size() - 1], 0.001)
	var best := {"d": INF, "at": Vector2.ZERO}
	for i in range(1, path.size()):
		var seg := path[i] - path[i - 1]
		var seg_len := maxf(seg.length(), 0.001)
		var t := (p - path[i - 1]).dot(seg) / (seg_len * seg_len)
		var d := p.distance_to(path[i - 1] + seg * clampf(t, 0.0, 1.0))
		if d >= float(best["d"]):
			continue
		# Past the bone's ends the frame carries on in a straight line.
		t = clampf(t, -INF if i == 1 else 0.0, INF if i == path.size() - 1 else 1.0)
		var off := (p - (path[i - 1] + seg * t)).dot((seg / seg_len).rotated(-PI * 0.5))
		var along := cum[i - 1] + t * seg_len
		best = {"d": d, "at": Vector2(off / (float(ACROSS[part]) * total), along / total * 2.0 - 1.0)}
	return best


## Frame point `at` of part `on` (bone `side`) in a figure's local space, and the frame's turn
## there (0 = upright). [position, angle].
static func frame_point(bones: Dictionary, on: String, side: int, at: Vector2) -> Array:
	if on == "free":
		var half := float(bones["height"]) * 0.5
		return [Vector2(0, -half) + at * half, 0.0]
	if on == "head":
		return [(bones["head"] as Vector2) + at * float(bones["head_r"]) * SPAN, 0.0]
	var paths: Array = bones.get(on, [])
	if paths.is_empty():
		return [Vector2.ZERO, 0.0]
	var path: PackedVector2Array = paths[clampi(side, 0, paths.size() - 1)]
	var cum: Array[float] = [0.0]
	for i in range(1, path.size()):
		cum.append(cum[i - 1] + path[i].distance_to(path[i - 1]))
	var total: float = maxf(cum[cum.size() - 1], 0.001)
	var pos := _on_bone(path, cum, total, float(ACROSS[on]) * total, at.x, at.y)
	var d := (at.y + 1.0) * 0.5 * total
	var i := 1
	while i < path.size() - 1 and cum[i] < d:
		i += 1
	return [pos, (path[i] - path[i - 1]).angle() - PI * 0.5]


## Draws piece `id`'s sticker art centred on `c`, `px` pixels per head radius, turned by `rot`.
static func draw_sticker(ci: CanvasItem, c: Vector2, px: float, id: String, rot: float, ink: Color, seed_value: int) -> void:
	var art := sticker_art(id)
	if art.is_empty():
		return
	var strokes: Array = art["strokes"]
	var placed: Array[PackedVector2Array] = []
	for st: Dictionary in strokes:
		var flat: Array = st["p"]
		var pts := PackedVector2Array()
		for i in range(0, flat.size() - 1, 2):
			pts.append(c + Vector2(flat[i], flat[i + 1]).rotated(rot) * px)
		placed.append(pts)
	_paint(ci, strokes, placed, px, ink, 0.0, seed_value, 1.0, 0.0)


## The classic head (a loop and two eyes) as strokes, so an outfit can be drawn over it.
static func _classic_head(f: StickFigure) -> Array:
	var r := 1.0 / SPAN
	var w := f.line_width / maxf(0.1 * f.height, 0.001)
	var loop: Array = []
	for i in 16:
		var a := -PI * 0.6 + TAU * 1.06 * i / 15.0
		var rr := r * (1.0 + 0.04 * sin(i * 2.3))
		loop.append_array([cos(a) * rr, sin(a) * rr])
	return [{"c": "ink", "w": w, "p": loop},
		{"c": "ink", "w": w * 0.9, "p": [0.2 * r, -0.15 * r]},
		{"c": "ink", "w": w * 0.9, "p": [0.6 * r, -0.15 * r]}]


## Puts drawing `s` (same format as the save) on figure `f`.
static func wear(f: StickFigure, s: Dictionary, default_col: Color) -> void:
	var free := String(s.get("mode", "parts")) == "free"
	f.free_drawing = s.get("free", []) if free else []
	var head: Array = s.get("head", []) if not free else []
	if bool(s.get("classic_head", false)) and not head.is_empty():
		head = _with_classic_head(f, s, head)
	f.custom_head = head
	f.head_style = "custom" if not head.is_empty() else "face"
	f.custom_parts = s if not free else {}
	var hex := String(s.get("body", ""))
	f.ink_color = default_col if hex == "" else Color(hex)


## `head` with the classic head under it, kept on the figure until the look or its size changes.
static func _with_classic_head(f: StickFigure, s: Dictionary, head: Array) -> Array:
	var key := [f.line_width, f.height]
	if f.has_meta("skin_src") and is_same(f.get_meta("skin_src"), s) and f.get_meta("skin_key") == key:
		return f.get_meta("skin_head")
	var full := _classic_head(f) + head
	f.set_meta("skin_src", s)
	f.set_meta("skin_key", key)
	f.set_meta("skin_head", full)
	return full


## On a dark page, a stroke in a dark colour (a top hat, a robber's beanie, black trousers) gets
## a thin halo of the page's light ink under it, the way the Doodle's own ink turns light at night.
## The halo colour, or clear if `hex` reads fine on this paper ("ink" always does).
static func halo(hex: String) -> Color:
	if hex == "ink" or Ink.PAPER.get_luminance() > 0.4:
		return Color.TRANSPARENT
	if Color(hex).get_luminance() > 0.25:
		return Color.TRANSPARENT
	return Color(Ink.PLAYER, 0.55)


## How much wider than its stroke a halo is, for strokes about `head_r` pixels per head radius.
static func halo_pad(head_r: float) -> float:
	return clampf(head_r * 0.32, 2.0, 5.0)


## Draws `pts` (one stroke, `k`-th of its list) as its halo only, if it needs one.
static func _halo_stroke(ci: CanvasItem, pts: PackedVector2Array, hex: String, w: float, pad: float,
		alpha: float, seed_value: int, wobble: float, shown: float) -> void:
	var h := halo(hex)
	if h.a <= 0.0:
		return
	h.a *= alpha
	if pts.size() == 1:
		Ink.disc(ci, pts[0], w * 0.5 + pad * 0.5, h)
	else:
		Ink.stroke(ci, pts, h, w + pad, seed_value, wobble, shown)


## Draws the strokes around `center`. `ink` is the figure's ink (already tinted by hits);
## `flash` tints coloured strokes red too. `reveal` < 1 draws only the first strokes.
static func draw_head(ci: CanvasItem, center: Vector2, head_r: float, strokes: Array, ink: Color,
		flash: float, seed_value: int, reveal := 1.0, wobble := 0.5) -> void:
	var span := head_r * SPAN
	var placed: Array[PackedVector2Array] = []
	for st: Dictionary in strokes:
		var flat: Array = st.get("p", [])
		var pts := PackedVector2Array()
		for i in range(0, flat.size() - 1, 2):
			pts.append(center + Vector2(float(flat[i]), float(flat[i + 1])) * span)
		placed.append(pts)
	_paint(ci, strokes, placed, head_r, ink, flash, seed_value, reveal, wobble)


## Draws a body part's strokes along its bone `path` (root first; 2 or 3 points).
static func draw_part(ci: CanvasItem, path: PackedVector2Array, part: String, strokes: Array, ink: Color,
		flash: float, head_r: float, seed_value: int, reveal := 1.0, wobble := 0.4) -> void:
	if path.size() < 2 or strokes.is_empty():
		return
	var cum: Array[float] = [0.0]
	for i in range(1, path.size()):
		cum.append(cum[i - 1] + path[i].distance_to(path[i - 1]))
	var total: float = maxf(cum[cum.size() - 1], 0.001)
	var across := float(ACROSS.get(part, 0.3)) * total
	var placed: Array[PackedVector2Array] = []
	for st: Dictionary in strokes:
		var flat: Array = st.get("p", [])
		var pts := PackedVector2Array()
		for i in range(0, flat.size() - 1, 2):
			pts.append(_on_bone(path, cum, total, across, float(flat[i]), float(flat[i + 1])))
		placed.append(pts)
	_paint(ci, strokes, placed, head_r, ink, flash, seed_value, reveal, wobble)


## Draws `strokes` at their points `placed` (widths in head radii of `head_r` px): halos first
## on a dark page (see `halo`), then the strokes, the first `reveal` share of them.
static func _paint(ci: CanvasItem, strokes: Array, placed: Array[PackedVector2Array], head_r: float, ink: Color,
		flash: float, seed_value: int, reveal: float, wobble: float) -> void:
	var shown := strokes.size() * clampf(reveal, 0.0, 1.0)
	# Bucket fills first, flat and still, so the pencil lines sit on top of their edges.
	for k in strokes.size():
		var part_shown := clampf(shown - k, 0.0, 1.0)
		var st: Dictionary = strokes[k]
		if part_shown <= 0.0 or not bool(st.get("fill", false)):
			continue
		var col := ink if String(st.get("c", "ink")) == "ink" else Color(String(st["c"])).lerp(Ink.HIT, flash * 0.8)
		col.a = ink.a * part_shown
		_paint_fill(ci, placed[k], maxf(1.0, float(st.get("w", 0.1)) * head_r), col)
	if Ink.PAPER.get_luminance() <= 0.4:
		var pad := halo_pad(head_r)
		for k in strokes.size():
			var part_shown := clampf(shown - k, 0.0, 1.0)
			if part_shown <= 0.0:
				break
			var st: Dictionary = strokes[k]
			if bool(st.get("fill", false)):
				continue
			var w := maxf(1.0, float(st.get("w", 0.3)) * head_r)
			_halo_stroke(ci, placed[k], String(st.get("c", "ink")), w, pad, ink.a, seed_value + k * 3, wobble, part_shown)
	for k in strokes.size():
		var part_shown := clampf(shown - k, 0.0, 1.0)
		if part_shown <= 0.0:
			break
		var st: Dictionary = strokes[k]
		if bool(st.get("fill", false)):
			continue
		var col := ink if String(st.get("c", "ink")) == "ink" else Color(String(st["c"])).lerp(Ink.HIT, flash * 0.8)
		col.a = ink.a
		var w := maxf(1.0, float(st.get("w", 0.3)) * head_r)
		var pts := placed[k]
		if pts.size() == 1:
			Ink.disc(ci, pts[0], w * 0.5, col)
		else:
			Ink.stroke(ci, pts, col, w, seed_value + k * 3, wobble, part_shown)


## A bucket fill at its points `pts` (pairs: each row's left and right end) as flat bands `w`
## pixels tall. Rows next to each other are joined into one shape, so there are no seams.
static func _paint_fill(ci: CanvasItem, pts: PackedVector2Array, w: float, col: Color) -> void:
	for i in range(0, pts.size() - 1, 2):
		var a := pts[i]
		var b := pts[i + 1]
		var n := (b - a).normalized().rotated(PI * 0.5) * w * 0.5
		if n == Vector2.ZERO:
			n = Vector2(0, w * 0.5)
		ci.draw_colored_polygon(PackedVector2Array([a - n, b - n, b + n, a + n]), col)


## A point x across / y along the bone, in the figure's space.
static func _on_bone(path: PackedVector2Array, cum: Array[float], total: float, across: float, x: float, y: float) -> Vector2:
	var d := (y + 1.0) * 0.5 * total
	var i := 1
	while i < path.size() - 1 and cum[i] < d:
		i += 1
	var seg := path[i] - path[i - 1]
	var seg_len := maxf(seg.length(), 0.001)
	# Past the bone's ends (stickers only: drawings stay inside) the frame carries on straight.
	var t := clampf((d - cum[i - 1]) / seg_len, -INF if i == 1 else 0.0, INF if i == path.size() - 1 else 1.0)
	var tangent := seg / seg_len
	return path[i - 1].lerp(path[i], t) + tangent.rotated(-PI * 0.5) * x * across


## Draws a whole free drawing standing on `feet`, `height` tall (y = -1 is the top).
static func draw_free(ci: CanvasItem, feet: Vector2, height: float, strokes: Array, ink: Color,
		flash: float, seed_value: int, reveal := 1.0, wobble := 0.5) -> void:
	var half := height * 0.5
	var center := feet - Vector2(0, half)
	var placed: Array[PackedVector2Array] = []
	for st: Dictionary in strokes:
		var flat: Array = st.get("p", [])
		var pts := PackedVector2Array()
		for i in range(0, flat.size() - 1, 2):
			pts.append(center + Vector2(float(flat[i]), float(flat[i + 1])) * half)
		placed.append(pts)
	_paint(ci, strokes, placed, height * 0.1, ink, flash, seed_value, reveal, wobble)


## Cleans a drawing loaded from a save or the cloud: known keys only, numbers in range, size caps.
static func sanitize(d: Variant) -> Dictionary:
	if typeof(d) != TYPE_DICTIONARY:
		return {}
	var out := {"on": SaveFile.flag(d.get("on")), "body": "", "keep": {},
		"mode": "free" if SaveFile.text(d.get("mode")) == "free" else "parts"}
	var body := SaveFile.text(d.get("body"))
	if body == "" or body.is_valid_html_color():
		out["body"] = body
	var keep: Variant = d.get("keep", {})
	for part: String in ["torso", "arm", "leg"]:
		out["keep"][part] = SaveFile.flag(SaveFile.dict(keep).get(part), true)
	var total := 0
	var count := 0
	for part: String in ALL_PARTS:
		out[part] = []
		var raw: Variant = d.get(part, [])
		if typeof(raw) != TYPE_ARRAY:
			continue
		for st: Variant in raw:
			if typeof(st) != TYPE_DICTIONARY or count >= MAX_STROKES:
				continue
			var cleaned := _clean_stroke(st, MAX_POINTS - total)
			if not cleaned.is_empty():
				out[part].append(cleaned)
				count += 1
				total += (cleaned["p"] as Array).size() / 2
	out["stickers"] = []
	var raw_st: Variant = d.get("stickers", [])
	if typeof(raw_st) == TYPE_ARRAY:
		for st: Variant in raw_st:
			if typeof(st) == TYPE_DICTIONARY and (out["stickers"] as Array).size() < MAX_STICKERS:
				var cleaned := clean_sticker(st)
				if not cleaned.is_empty():
					out["stickers"].append(cleaned)
	return out


## A sticker with known keys only and numbers in range ({} if it isn't one).
static func clean_sticker(st: Dictionary) -> Dictionary:
	var id := SaveFile.text(st.get("id"))
	var on := SaveFile.text(st.get("on"))
	if id == "" or id.length() > 64 or not on in ALL_PARTS:
		return {}
	var num := func(key: String, lo: float, hi: float, fallback: float) -> float:
		var v: Variant = st.get(key, fallback)
		var f := float(v) if typeof(v) in [TYPE_FLOAT, TYPE_INT] else fallback
		return clampf(fallback if is_nan(f) else f, lo, hi)
	return {"id": id, "on": on, "side": 1 if int(num.call("side", 0.0, 1.0, 0.0)) == 1 else 0,
		"x": num.call("x", -STICKER_ROOM, STICKER_ROOM, 0.0),
		"y": num.call("y", -STICKER_ROOM, STICKER_ROOM, 0.0), "s": num.call("s", 0.25, 4.0, 1.0),
		"r": wrapf(num.call("r", -TAU, TAU, 0.0), -PI, PI)}


static func _clean_stroke(st: Dictionary, budget: int) -> Dictionary:
	if budget <= 0:
		return {}
	var c := SaveFile.text(st.get("c"), "ink")
	if c != "ink" and not c.is_valid_html_color():
		c = "ink"
	var flat: Array = st.get("p", []) if typeof(st.get("p", [])) == TYPE_ARRAY else []
	var pts: Array = []
	for i in range(0, flat.size() - 1, 2):
		if pts.size() / 2 >= budget:
			break
		pts.append(clampf(SaveFile.real(flat[i]), -1.0, 1.0))
		pts.append(clampf(SaveFile.real(flat[i + 1]), -1.0, 1.0))
	if pts.size() < 2:
		return {}
	if SaveFile.flag(st.get("fill"), false):
		if pts.size() < 4:
			return {}
		return {"c": c, "w": clampf(SaveFile.real(st.get("w"), 0.1), 0.01, 1.5), "fill": true, "p": pts.slice(0, pts.size() - pts.size() % 4)}
	return {"c": c, "w": clampf(SaveFile.real(st.get("w"), 0.3), 0.05, 1.5), "p": pts}


# --- fill bucket ----------------------------------------------------------------

const FILL_GRID := 96 ## The bucket sees the drawing as this many cells a side.


## The bucket: a fill of the closed area around unit point `at` of part `part`'s drawing
## `strokes`, in colour `color`, as one stroke {"c", "w", "fill": true, "p": [row ends...]}.
## {} if `at` is on a line or the area isn't closed (the paint would run out of the box).
## Earlier fills don't count as walls, so filling again recolours.
static func flood_fill(strokes: Array, part: String, at: Vector2, color: String) -> Dictionary:
	var n := FILL_GRID
	var wall := _fill_walls(strokes, part)
	var sx := clampi(int((at.x + 1.0) * 0.5 * n), 0, n - 1)
	var sy := clampi(int((at.y + 1.0) * 0.5 * n), 0, n - 1)
	if wall[sy * n + sx] == 1:
		return {}
	var inside := PackedByteArray()
	inside.resize(n * n)
	var todo: Array[int] = [sy * n + sx]
	inside[sy * n + sx] = 1
	while not todo.is_empty():
		var i: int = todo.pop_back()
		var x := i % n
		var y := i / n
		if x == 0 or y == 0 or x == n - 1 or y == n - 1:
			return {} # Reached the edge of the box: not a closed shape.
		for j: int in [i - 1, i + 1, i - n, i + n]:
			if inside[j] == 0 and wall[j] == 0:
				inside[j] = 1
				todo.append(j)
	# Grown one cell into the lines around it, so the paint tucks under the pencil.
	var grown := inside.duplicate()
	for i in n * n:
		if inside[i] == 1:
			for j: int in [i - 1, i + 1, i - n, i + n]:
				if j >= 0 and j < n * n:
					grown[j] = 1
	var cell := 2.0 / n
	var p: Array = []
	for y in n:
		var x := 0
		while x < n:
			if grown[y * n + x] == 0:
				x += 1
				continue
			var x0 := x
			while x < n and grown[y * n + x] == 1:
				x += 1
			var yy := snappedf(-1.0 + (y + 0.5) * cell, 0.0001)
			p.append_array([snappedf(-1.0 + x0 * cell, 0.0001), yy, snappedf(-1.0 + x * cell, 0.0001), yy])
	return {"c": color, "w": snappedf(cell * unit(part).y * 1.25, 0.0001), "fill": true, "p": p}


## True if unit point `u` is painted by fill stroke `st`.
static func fill_has(st: Dictionary, u: Vector2) -> bool:
	var flat: Array = st.get("p", [])
	var half := 1.0 / FILL_GRID
	for i in range(0, flat.size() - 3, 4):
		if absf(u.y - float(flat[i + 1])) <= half and u.x >= float(flat[i]) and u.x <= float(flat[i + 2]):
			return true
	return false


## The cells the drawing's lines cover (1 = line), each line as wide as it is drawn.
static func _fill_walls(strokes: Array, part: String) -> PackedByteArray:
	var n := FILL_GRID
	var wall := PackedByteArray()
	wall.resize(n * n)
	var u := unit(part) # Unit lengths in head radii, so widths come out right across and along.
	var cell := 2.0 / n
	for st: Variant in strokes:
		if not st is Dictionary or bool((st as Dictionary).get("fill", false)):
			continue
		var flat: Array = (st as Dictionary).get("p", [])
		var r := float((st as Dictionary).get("w", 0.3)) * 0.5
		var pts: Array[Vector2] = []
		for i in range(0, flat.size() - 1, 2):
			pts.append(Vector2(float(flat[i]), float(flat[i + 1])))
		if pts.size() == 1:
			pts.append(pts[0])
		for k in range(1, pts.size()):
			var a := pts[k - 1]
			var b := pts[k]
			var pad := Vector2(r / u.x, r / u.y) + Vector2(cell, cell)
			var lo := a.min(b) - pad
			var hi := a.max(b) + pad
			for y in range(maxi(0, int((lo.y + 1.0) / cell)), mini(n, int((hi.y + 1.0) / cell) + 1)):
				for x in range(maxi(0, int((lo.x + 1.0) / cell)), mini(n, int((hi.x + 1.0) / cell) + 1)):
					if wall[y * n + x] == 1:
						continue
					var c := Vector2(-1.0 + (x + 0.5) * cell, -1.0 + (y + 0.5) * cell)
					var q := Geometry2D.get_closest_point_to_segment(c, a, b)
					# Distance in head radii; half a cell more so thin lines leave no gaps.
					if ((c - q) * u).length() <= r + cell * 0.5 * minf(u.x, u.y):
						wall[y * n + x] = 1
	return wall


# --- walking legs for free drawings ---------------------------------------------

const LEG_ROOM := 0.36 ## How long added legs are, in the free box's half-heights.


## What a "Draw anything" drawing needs to walk: {"legs": true} if it has legs of its own (two
## or more separate bits touch its lowest band), else the legs to add: {"legs": false, "bottom"
## (its lowest unit y), "x0", "x1" (the width of its bottom band)}.
static func free_legs(strokes: Array) -> Dictionary:
	var pts: Array[Vector2] = []
	var bottom := -INF
	for st: Variant in strokes:
		if not st is Dictionary or bool((st as Dictionary).get("fill", false)):
			continue
		var flat: Array = (st as Dictionary).get("p", [])
		var prev := Vector2.INF
		for i in range(0, flat.size() - 1, 2):
			var q := Vector2(float(flat[i]), float(flat[i + 1]))
			if prev != Vector2.INF:
				# Points along each segment, so a long flat line counts as one solid bit.
				var steps := int(prev.distance_to(q) / 0.03)
				for s in steps:
					pts.append(prev.lerp(q, float(s + 1) / (steps + 1)))
			pts.append(q)
			bottom = maxf(bottom, q.y)
			prev = q
	if pts.is_empty():
		return {"legs": true}
	var xs: Array[float] = []
	for q in pts:
		if q.y >= bottom - 0.12:
			xs.append(q.x)
	xs.sort()
	var bits := 1
	for i in range(1, xs.size()):
		if xs[i] - xs[i - 1] > 0.1:
			bits += 1
	if bits >= 2 and bottom > 0.75:
		return {"legs": true}
	return {"legs": false, "bottom": bottom, "x0": xs[0], "x1": xs[xs.size() - 1]}
