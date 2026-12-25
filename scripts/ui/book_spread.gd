class_name BookSpread
extends Control
## A Book from the Bookshelf, lying open on its own paper. Left page: its number and name, its
## 10 Pages as little sheets (ticked when done, a red bookmark on the one you're on, its boss on
## the last) and its 3 stars, each with a tiny picture of how to earn it. Right page: its comic
## strips as looping thumbnails (Opening, Boss, Ending) to tap and watch again; ones not earned
## yet are grey with a padlock. A locked Book is a grey spread with a padlock.

const H := 560.0
const KINDS := ["open", "boss", "outro"]
const NAMES := {"open": "Opening", "boss": "Boss", "outro": "Ending"}
const ARTS := {"open": "arrive", "boss": "roar", "outro": "beaten"} ## The panel each thumbnail loops.

var book := 1
var track := "" ## Which shelf it came from (GameState.TRACK_V1 / TRACK_V2).
var world: Dictionary = {}
var paper: Dictionary = {}
var open := false
var thumbs: Array[StripThumb] = []
var _boss: Enemy


func _init(b: int, on_track := "") -> void:
	book = b
	track = GameState.TRACK_V1 if on_track == "" else on_track
	var first := (book - 1) * GameState.PAGES_PER_BOOK + 1
	world = GameState.world(first, track)
	paper = BookTheme.of_line(first, track)
	open = BookshelfScreen.unlocked(book, track)
	custom_minimum_size = Vector2(0, H)
	mouse_filter = Control.MOUSE_FILTER_PASS
	if open:
		var boss_id := String(world.get("boss", ""))
		_boss = Enemy.new()
		_boss.setup(boss_id, 1)
		_boss.portrait = true
		_boss.move_speed = 0.0
		if not Sketchbook.met.has(boss_id):
			var m := ShaderMaterial.new()
			m.shader = GuideCard.SILHOUETTE
			m.set_shader_parameter("tint", Color(0.25, 0.25, 0.27))
			_boss.material = m
		add_child(_boss)
	for kind: String in KINDS if open else []:
		if kind == "outro" and bool(world.get("endless", false)):
			continue
		var th := StripThumb.new(world, kind, BookshelfScreen.strip_unlocked(world, kind))
		add_child(th)
		thumbs.append(th)
	resized.connect(_place)


func left_page() -> Rect2:
	return Rect2(14, 10, size.x * 0.5 - 16, H - 26)


func right_page() -> Rect2:
	return Rect2(size.x * 0.5 + 2, 10, size.x * 0.5 - 16, H - 26)


## Page `i`'s little sheet (0..9) on the left page.
func page_rect(i: int) -> Rect2:
	var lp := left_page()
	var cell := Vector2(minf(48.0, (lp.size.x - 28.0 - 4 * 8.0) / 5.0), 60.0)
	var gap := (lp.size.x - 28.0 - cell.x * 5) / 4.0
	return Rect2(lp.position + Vector2(14.0 + (i % 5) * (cell.x + gap), 92.0 + (i / 5) * (cell.y + 16.0)), cell)


func _place() -> void:
	var rp := right_page()
	var n := thumbs.size()
	var h := (rp.size.y - 28.0 - (n - 1) * 14.0) / 3.0
	var top := rp.position.y + 14.0 + (rp.size.y - 28.0 - n * h - (n - 1) * 14.0) * 0.5
	for i in n:
		thumbs[i].position = Vector2(rp.position.x + 16.0, top + i * (h + 14.0))
		thumbs[i].size = Vector2(rp.size.x - 32.0, h)
	if _boss != null:
		var r := page_rect(GameState.PAGES_PER_BOOK - 1)
		_boss.scale = Vector2.ONE * clampf(minf(r.size.y * 0.62, r.size.x * 0.8) / maxf(_boss.height, 1.0), 0.08, 1.0)
		_boss.position = Vector2(r.get_center().x, r.end.y - 16.0)


func _draw() -> void:
	var lp := left_page()
	var rp := right_page()
	var cover := BookTheme.spine(paper) if open else BookshelfScreen.Shelf.DUSTY
	# The cover peeking out round the pages, and a shadow under it.
	var outer := Rect2(lp.position - Vector2(8, 6), Vector2(rp.end.x - lp.position.x + 16, lp.size.y + 16))
	draw_rect(Rect2(outer.position + Vector2(6, 8), outer.size), Color(0, 0, 0, 0.22))
	draw_rect(outer, cover)
	Ink.stroke(self, _box(outer), Ink.DARK_INK, 2.4, 700 + book, 0.8)
	for p in [lp, rp]:
		if open:
			BookTheme.draw_page(self, p, paper, 0.4)
		else:
			draw_rect(p, Color("c9c6bf"))
		Ink.stroke(self, _box(p), Color(Ink.DARK_INK, 0.7), 1.8, 710 + int(p.position.x), 0.6)
	# The crease down the middle.
	var mid := size.x * 0.5 - 7.0
	for k in 3:
		draw_line(Vector2(mid - 4 + k * 4, lp.position.y), Vector2(mid - 4 + k * 4, lp.end.y), Color(0, 0, 0, 0.12 - k * 0.03), 4.0)
	var ink := StripScene.ink_on(paper) if open else Ink.DARK_INK
	# The Book's number on a round spine-coloured badge, and its name.
	var badge := lp.position + Vector2(38, 44)
	Ink.disc(self, badge, 26.0, cover)
	Ink.circle(self, badge, 26.0, Ink.DARK_INK, 2.2, 720 + book, 0.8)
	Ink.text(self, badge + Vector2(0, 10), str(book), 30, BookshelfScreen.ink_for(cover))
	var title := String(world.get("name", "?")) if open else "?"
	draw_string(Ink.FONT, badge + Vector2(36, 10), title, HORIZONTAL_ALIGNMENT_LEFT, lp.end.x - badge.x - 44.0, 28, ink)
	if not open:
		Pics.padlock(self, lp.get_center() + Vector2(0, 20), 120.0, 730 + book)
		Pics.padlock(self, rp.get_center() + Vector2(0, 20), 120.0, 731 + book)
		return
	_draw_pages(ink)
	_draw_stars(ink, lp)


func _draw_pages(ink: Color) -> void:
	# The place on this spread's track: where you are, or where that track was left.
	var now := GameState.line if track == GameState.track else SaveFile.num(GameState.parked.get("line"), GameState.VOLUME_2_LINE)
	for i in GameState.PAGES_PER_BOOK:
		var line := (book - 1) * GameState.PAGES_PER_BOOK + i + 1
		var r := page_rect(i)
		draw_rect(Rect2(r.position + Vector2(3, 3), r.size), Color(0, 0, 0, 0.2))
		draw_rect(r, BookTheme.color(paper, "base", Ink.PAPER)) # plain sheets: busy papers spill out of small boxes
		Ink.stroke(self, _box(r), Color(ink, 0.85), 1.8, 740 + i, 0.6)
		Ink.text(self, Vector2(r.get_center().x, r.end.y - 5), str(i + 1), 18, Color(ink, 0.75))
		var c := r.get_center() + Vector2(0, -6)
		if line < now:
			Pics.tick(self, c, 34.0, Pics.GREEN, 760 + i)
		elif line == now:
			# A red bookmark ribbon hanging over the top edge.
			var bx := r.end.x - 18.0
			Ink.fill(self, PackedVector2Array([Vector2(bx, r.position.y - 8), Vector2(bx + 12, r.position.y - 8),
				Vector2(bx + 12, r.position.y + 30), Vector2(bx + 6, r.position.y + 23), Vector2(bx, r.position.y + 30)]), Ink.HIT)


## The 3 stars, big, each over a tiny picture of how it's earned.
func _draw_stars(ink: Color, lp: Rect2) -> void:
	var defs := Sketchbook.star_defs()
	var y := page_rect(9).end.y + 74.0
	for k in defs.size():
		var id := String(defs[k]["id"])
		var c := Vector2(lp.position.x + lp.size.x * (k + 0.5) / defs.size(), y)
		var got := Sketchbook.has_star(book, id, track)
		if got:
			Ink.glow_dot(self, c, 18.0, Color("ffe27a"), 0.6)
		BookshelfScreen.draw_star(self, c, 28.0, got, ink)
		_star_pic(id, c + Vector2(0, 66), ink, 800 + k)


## What a star asks for: the boss crossed out; an eraser crossed out (never erased); a heart
## still half full.
func _star_pic(id: String, c: Vector2, ink: Color, s: int) -> void:
	match id:
		"boss":
			Ink.circle(self, c, 16.0, Color(Ink.HIT, 0.9), 2.2, s, 0.8)
			draw_line(c + Vector2(-9, -8), c + Vector2(-3, -4), Ink.HIT, 2.0, true)
			draw_line(c + Vector2(9, -8), c + Vector2(3, -4), Ink.HIT, 2.0, true)
			draw_line(c + Vector2(-6, 7), c + Vector2(6, 7), Ink.HIT, 2.0, true)
			Pics.tick(self, c + Vector2(16, -10), 22.0, Pics.GREEN, s + 1)
		"clean":
			var e := PackedVector2Array([c + Vector2(-18, -2), c + Vector2(8, -14), c + Vector2(18, 0), c + Vector2(-8, 12)])
			Ink.fill(self, e, Color("f29bb0"))
			Ink.stroke(self, e + PackedVector2Array([e[0]]), ink, 2.0, s, 0.5)
			Ink.stroke(self, PackedVector2Array([c + Vector2(-20, -18), c + Vector2(20, 16)]), Ink.HIT, 3.0, s + 1, 0.6)
			Ink.stroke(self, PackedVector2Array([c + Vector2(20, -18), c + Vector2(-20, 16)]), Ink.HIT, 3.0, s + 2, 0.6)
		"healthy":
			# A heart over an HP bar still more than half full.
			Pics.heart(self, c + Vector2(0, -6), 28.0, Ink.HIT, s)
			var bar := Rect2(c + Vector2(-20, 14), Vector2(40, 9))
			draw_rect(Rect2(bar.position, Vector2(bar.size.x * 0.6, bar.size.y)), Pics.GREEN)
			Ink.stroke(self, _box(bar), ink, 1.8, s + 1, 0.3)


static func _box(r: Rect2) -> PackedVector2Array:
	return PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position])


## One strip as a looping thumbnail on paper; tap to watch it again. Locked: grey, a padlock.
class StripThumb extends Button:
	var world: Dictionary = {}
	var kind := ""
	var ready_to_watch := false
	var _scene: StripScene
	var _frame: Control ## Drawn over the live panel: its frame and the play badge.
	var _t := 0.0

	func _init(w: Dictionary, k: String, can_watch: bool) -> void:
		world = w
		kind = k
		ready_to_watch = can_watch
		name = String(BookSpread.NAMES[k])
		tooltip_text = name
		flat = true
		focus_mode = Control.FOCUS_NONE
		disabled = not can_watch
		clip_contents = true
		var bare := StyleBoxEmpty.new()
		for st in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
			add_theme_stylebox_override(st, bare)
		pressed.connect(func() -> void:
			Audio.play("page")
			GameState.story_strip_requested.emit(BookshelfScreen.strip_for(world, kind)))
		resized.connect(_build)

	## The live panel, rebuilt to fit whenever the thumbnail changes size.
	func _build() -> void:
		if not ready_to_watch or size.x < 10.0:
			return
		if _scene != null and _scene.size.is_equal_approx(size):
			return
		if _scene != null:
			_scene.queue_free()
		_scene = StripScene.new(String(BookSpread.ARTS[kind]), world, String(world.get("boss", "")), size)
		add_child(_scene)
		move_child(_scene, 0)
		_scene.play(_t)
		if _frame == null:
			_frame = Control.new()
			_frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_frame.draw.connect(_draw_frame)
			add_child(_frame)

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		_t += delta
		if _scene != null:
			_scene.play(0.7 + fmod(_t, 2.8)) # past the page turn, round the action

	func _draw() -> void:
		if not ready_to_watch:
			draw_rect(Rect2(Vector2.ZERO, size), Color("bdbab3"))
			for k in 4: # faint hatching
				var x := size.x * (k + 0.5) / 4.0
				Ink.stroke(self, PackedVector2Array([Vector2(x - 30, size.y), Vector2(x + 30, 0)]), Color(0, 0, 0, 0.08), 6.0, 820 + k, 1.0)
			Pics.padlock(self, size * 0.5 + Vector2(0, 4), minf(size.y * 0.55, 64.0), 830 + kind.length())
			_draw_frame(self)

	## The frame (a white gutter inside a pencil line, so it reads on any paper) and, on one
	## that can be watched, a round "play" badge in the corner.
	func _draw_frame(ci: CanvasItem = null) -> void:
		if ci == null:
			ci = _frame
		var r := Rect2(Vector2.ZERO, size)
		Ink.line(ci, BookSpread._box(r.grow(-4.0)), Pics.CREAM, 7.0)
		Ink.stroke(ci, BookSpread._box(r.grow(-1.5)), Ink.DARK_INK, 3.0, 840 + kind.length(), 0.6)
		if ready_to_watch:
			var c := Vector2(size.x - 26, size.y - 26)
			Ink.disc(ci, c, 16.0, Color(Pics.CREAM, 0.92))
			Ink.circle(ci, c, 16.0, Ink.DARK_INK, 2.0, 850, 0.4)
			Ink.fill(ci, PackedVector2Array([c + Vector2(-5, -8), c + Vector2(9, 0), c + Vector2(-5, 8)]), Ink.HIT)
