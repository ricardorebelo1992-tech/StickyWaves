class_name StripScene
extends ComicScene
## One panel of a Book's comic strip (see StoryStrip): a tiny live scene on that Book's own
## paper, with the real boss Scribble and the player's Doodle. Posed from `t` like every
## ComicScene, so it reads the same however it is reached. Words are sound effects only.
##
## Panels ("art"):
##   arrive  - the page turns over and the Doodle drops onto the Book's paper: FWUMP!
##   look    - the Doodle looks round: "?"; a shadow falls over it: "!"
##   loom    - the boss's silhouette rises, eyes glowing, its rumble word; a flash shows it
##   roar    - the boss bursts in on its page and roars its word; the Doodle gulps
##   beaten  - the Doodle lands the last hits: POW! a white flash and the boss goes POOF
##   dressed - the Doodle cheers and the outfit it earned drops onto its head: PLOP!
##   next    - the page turns to the next Book's paper and the Doodle runs on into it
## Volume 2's opening strip ("volume"):
##   seep    - ink soaks through the white Last Page from the other side: SEEP
##   wake    - the Doodle wakes up lying on the back of the page, sits up: "?!"
##   master  - in the dark, the Master Eraser's silhouette rises, eyes glowing: SKRRRK
## A Volume 2 Book's ending ("outro") has "found" in place of "dressed":
##   found   - a drop of the Book's lost colour falls, splashes, and soaks back into the page: PLIP!

## The Doodle, wearing its look (or `look`, a preview of a new outfit) in `ink`.
class StripDoodle extends ComicScene.Doodle:
	var ink := Ink.DARK_INK
	var look: Dictionary = {}

	func _process(delta: float) -> void:
		if look.is_empty():
			DoodleSkin.apply(self, ink)
		else:
			DoodleSkin.wear(self, look, ink)
		animate(delta)


const FOOT := 340.0 ## Where feet stand, in design units (panels are 400 high).
const LIGHT_INK := Color("f4f1e6")

var world: Dictionary = {}
var boss_id := ""
var words: Dictionary = {} ## The Book's sound words ("loom", "poof"), from its "strip" in balance.json.
var paper: Dictionary = {}
var next_world: Dictionary = {}
var outfit_id := "" ## The outfit this boss gives, dropped onto the Doodle in "dressed".
var ink := Ink.DARK_INK ## The Doodle's ink: dark on light paper, light on dark paper.
var _boss: Enemy
var _doodle: StripDoodle
var _turn := Vector2.ZERO ## When the page turn starts and ends (0, 0 = no turn).
var _turn_mask: Control ## The new paper shows through this while the page turns.


func _init(art_id: String, w: Dictionary, boss: String, panel_size: Vector2) -> void:
	super(art_id, panel_size)
	world = w
	boss_id = boss
	words = w.get("strip", {})
	paper = BookTheme.get_theme(String(w.get("theme", "notebook")))
	next_world = next_world_of(w)
	outfit_id = boss_outfit(boss)
	ink = ink_on(paper)
	_scale_to(400.0)
	match art:
		"arrive":
			_paper_layer(_prev_theme(), paper, 0.15, 0.75)
			_doodle_at(Vector2(vsize().x * 0.3, FOOT), 2.4)
			_layer(self, _fx_arrive)
		"look":
			_paper_layer({}, paper, 0.0, 0.0)
			_doodle_at(Vector2(vsize().x * 0.45, FOOT + 20.0), 3.0)
			_layer(stage, _paint_shadow)
			_layer(self, _fx_look)
		"loom":
			_paper_layer({}, paper, 0.0, 0.0)
			_layer(stage, _paint_spot)
			_boss_at(Vector2(vsize().x * 0.5, 420.0), 330.0)
			_layer(self, _fx_loom)
		"roar":
			_paper_layer({}, paper, 0.0, 0.0)
			_boss_at(Vector2(vsize().x * 0.66, FOOT + 10.0), 300.0)
			_doodle_at(Vector2(vsize().x * 0.16, FOOT + 10.0), 1.9)
			_layer(self, _fx_roar)
		"beaten":
			_paper_layer({}, paper, 0.0, 0.0)
			_boss_at(Vector2(vsize().x * 0.64, FOOT + 10.0), 270.0)
			_doodle_at(Vector2(vsize().x * 0.22, FOOT + 10.0), 2.2)
			_layer(stage, _paint_poof)
			_layer(self, _fx_beaten)
		"dressed":
			_paper_layer({}, paper, 0.0, 0.0)
			_doodle_at(Vector2(vsize().x * 0.5, FOOT + 30.0), 3.0)
			_layer(stage, _paint_drop)
			_layer(self, _fx_dressed)
		"seep":
			_paper_layer({}, BookTheme.get_theme("last_page"), 0.0, 0.0)
			_layer(stage, _paint_seep)
			_layer(self, _fx_seep)
		"wake":
			_paper_layer({}, paper, 0.0, 0.0)
			_doodle_at(Vector2(vsize().x * 0.52, FOOT + 20.0), 2.4)
			_layer(self, _fx_wake)
		"master":
			_layer(stage, _paint_master)
			_layer(self, _fx_master)
		"found":
			_paper_layer({}, paper, 0.0, 0.0)
			_layer(stage, _paint_found)
			_doodle_at(Vector2(vsize().x * 0.24, FOOT + 10.0), 2.2)
			_layer(self, _fx_found)
		"next":
			var to := BookTheme.get_theme(String(next_world.get("theme", "notebook")))
			_paper_layer(paper, to, 0.25, 1.1)
			_doodle_at(Vector2(-80, FOOT + 20.0), 2.2)
			_doodle.ink = ink_on(to)
			_doodle.look = _earned_look() # still wearing the outfit it just got
			_layer(self, _fx_next)


## Ink that reads on this paper: dark on light paper, light on dark.
static func ink_on(sheet: Dictionary) -> Color:
	return LIGHT_INK if BookTheme.color(sheet, "base", Ink.PAPER).get_luminance() < 0.4 else Ink.DARK_INK


## The Book after `w` (none after the last Book of a Volume, or past the shelf).
static func next_world_of(w: Dictionary) -> Dictionary:
	var worlds: Array = Balance.data.get("worlds", [])
	for i in worlds.size() - 1:
		if String(worlds[i].get("id", "")) == String(w.get("id", "")):
			var nw: Dictionary = worlds[i + 1]
			return {} if bool(nw.get("endless", false)) else nw
	return {}


## The Bookshop outfit a boss gives the first time it falls ("" if none).
static func boss_outfit(boss: String) -> String:
	for o: Dictionary in Store.data.get("outfits", []):
		if String(o.get("boss", "")) == boss and not Outfits.skin(String(o["id"])).is_empty():
			return String(o["id"])
	return ""


func _prev_theme() -> Dictionary:
	var worlds: Array = Balance.data.get("worlds", [])
	for i in range(1, worlds.size()):
		if String(worlds[i].get("id", "")) == String(world.get("id", "")):
			return BookTheme.get_theme(String(worlds[i - 1].get("theme", "notebook")))
	return COMIC_LINED


## The strips' sound words heard on cue (see ComicScene._cue); the page turn and PLOP only when shown.
func _cues() -> Array:
	var cues := [["arrive", LAND, "fwump", 0.0], ["loom", 0.1, "rumble", 0.0], ["roar", 0.4, "rumble", 0.0],
		["beaten", 0.15, "pow", 0.0], ["beaten", KO, "poof", 0.0], ["seep", 0.4, "glub", 0.0], ["master", 0.6, "rumble", 0.0], ["found", SPLASH, "plop", 0.0]]
	if _turn != Vector2.ZERO:
		cues.append([art, _turn.x, "page_turn", 0.0])
	if outfit_id != "":
		cues.append(["dressed", PLOP, "plop", 0.0])
	return cues


func play(local_t: float) -> void:
	super.play(local_t)
	_update_turn()
	match art:
		"arrive": _pose_arrive()
		"look": _pose_look()
		"loom": _pose_loom()
		"roar": _pose_roar()
		"beaten": _pose_beaten()
		"dressed": _pose_dressed()
		"next": _pose_next()
		"wake": _pose_wake()
		"found": _pose_found()


# --- Building blocks ---------------------------------------------------------------------------

## The paper: `to` all over, and if `from` is given, `from` on top turning over right to left
## between `t0` and `t1` (a page of the notebook flipping): the new paper shows through a mask
## that opens from the right, so neither page is squashed.
func _paper_layer(from: Dictionary, to: Dictionary, t0: float, t1: float) -> void:
	var r := Rect2(Vector2(-20, -20), vsize() + Vector2(40, 40))
	if from.is_empty():
		_layer(stage, func(ci: CanvasItem) -> void: BookTheme.draw_page(ci, r, to, 0.6), true)
		return
	_turn = Vector2(t0, t1)
	_layer(stage, func(ci: CanvasItem) -> void: BookTheme.draw_page(ci, r, from, 0.6), true)
	_turn_mask = _mask(r)
	_layer(_turn_mask, func(ci: CanvasItem) -> void: BookTheme.draw_page(ci, r, to, 0.6), true)
	_layer(stage, func(ci: CanvasItem) -> void:
		var f := _turned()
		if f <= 0.0 or f >= 1.0:
			return
		# The turning sheet's back, curling over to the left, with a shadow on the new page.
		var edge := _turn_mask.position.x
		var curl := 130.0 * sin(f * PI) + 8.0
		ci.draw_rect(Rect2(edge, r.position.y, 30.0, r.size.y), Color(0, 0, 0, 0.16))
		var back := PackedVector2Array([Vector2(edge, r.position.y), Vector2(edge - curl, r.position.y + 24.0),
			Vector2(edge - curl * 0.85, r.end.y), Vector2(edge, r.end.y)])
		ci.draw_colored_polygon(back, Color(0.97, 0.96, 0.92))
		ci.draw_line(Vector2(edge - curl * 0.5, r.position.y + 40.0), Vector2(edge - curl * 0.45, r.end.y - 20.0), Color(0, 0, 0, 0.08), curl * 0.4)
		Ink.stroke(ci, back + PackedVector2Array([back[0]]), Ink.DARK_INK, 3.0, 91, 0.6))


func _turned() -> float:
	return smoothstep(_turn.x, _turn.y, t)


## Opens the turning page's mask to where the sheet has got to.
func _update_turn() -> void:
	if _turn_mask == null:
		return
	var r := Rect2(Vector2(-20, -20), vsize() + Vector2(40, 40))
	var edge := r.position.x + r.size.x * (1.0 - _turned())
	_turn_mask.position = Vector2(edge, r.position.y)
	_turn_mask.size = Vector2(r.end.x - edge, r.size.y)
	(_turn_mask.get_child(0) as Node2D).position = -_turn_mask.position


func _doodle_at(pos: Vector2, s: float) -> void:
	_doodle = StripDoodle.new()
	_doodle.ink = ink
	_doodle.position = pos
	_doodle.scale = Vector2.ONE * s
	stage.add_child(_doodle)
	_player = _doodle


## The real boss Scribble, standing at `foot`, scaled to about `tall` design units high.
func _boss_at(foot: Vector2, tall: float) -> void:
	var size_v := float(Balance.enemy(boss_id).get("size", 130.0))
	_boss = _scribble(boss_id, stage, foot, tall / size_v)
	_boss.facing = -1.0


## A boss's head, in panel pixels.
func _boss_head() -> Vector2:
	return (_boss.position + Vector2(_boss._head.x * _boss.facing, _boss._head.y) * _boss.scale) * k


func _doodle_head() -> Vector2:
	return _doodle.position + _doodle._head * _doodle.scale


## A dust cloud: puffs swelling out from `c` and fading by `f` = 1.
static func puff(ci: CanvasItem, c: Vector2, r: float, f: float, seed_v: int) -> void:
	if f <= 0.0 or f >= 1.0:
		return
	var a := 1.0 - f
	for q in 9:
		var d := Vector2.from_angle(TAU * q / 9.0 + Ink.rand_signed(seed_v, q) * 0.3)
		var p := c + d * r * (0.35 + 0.9 * f) * Vector2(1.0, 0.7)
		var rr := r * (0.3 + 0.12 * Ink.rand01(seed_v, q + 9)) * (0.6 + f)
		Ink.disc(ci, p, rr, Color(0.93, 0.92, 0.9, 0.9 * a))
		Ink.circle(ci, p, rr, Color(Ink.DARK_INK, 0.6 * a), 2.0, seed_v + q, 0.8)


func _ink_col(a := 1.0) -> Color:
	return Color(ink, a)


## The Doodle's look wearing the outfit this boss gives ({} = its own look).
func _earned_look() -> Dictionary:
	if outfit_id == "":
		return {}
	return DoodleSkin.look(outfit_id, String(Store.equipped.get("ink", "black")))


# --- arrive: the page turns, the Doodle drops in ------------------------------------------------

const LAND := 1.05


func _pose_arrive() -> void:
	var d := _doodle
	var x := vsize().x * 0.3
	if t < LAND:
		var f := clampf((t - 0.6) / (LAND - 0.6), 0.0, 1.0)
		d.position = Vector2(x, lerpf(-260.0, FOOT, f * f))
		d.cheer = 0.3
		d.move_speed = 0.0
	else:
		var walk := clampf((t - 1.6) / 1.2, 0.0, 1.0)
		d.position = Vector2(x + walk * 220.0, FOOT)
		d.hit_flash = clampf(1.0 - (t - LAND) * 5.0, 0.0, 1.0) * 0.6 # the squash of the landing
		d.move_speed = 90.0 if walk > 0.0 and walk < 1.0 else 0.0
		d.facing = 1.0
		d.cheer = 0.0
	d.gait = StickFigure.Gait.WALK


func _fx_arrive(ci: CanvasItem) -> void:
	var feet := Vector2(vsize().x * 0.3, FOOT) * k
	if t > 0.6 and t < LAND:
		ComicArt.speed_lines(ci, _doodle.position * k + Vector2(0, -60), Vector2.DOWN, 90.0, 30.0, t, _ink_col(0.6))
	puff(ci, feet, 60.0, clampf((t - LAND) / 0.7, 0.0, 1.0), 7)
	ComicArt.burst(ci, feet + Vector2(120, -110), "FWUMP!", 30, ComicArt.YELLOW, Ink.HIT, -0.12, ComicArt.window(t, LAND, LAND + 1.2))
	ComicArt.burst(ci, Vector2(size.x * 0.8, size.y * 0.2), "FLIP", 22, Color.WHITE, Ink.DARK_INK, 0.15, ComicArt.window(t, 0.15, 0.9))


# --- look: "?" then a shadow falls --------------------------------------------------------------

const SHADOW := 1.2


func _pose_look() -> void:
	var d := _doodle
	d.facing = -1.0 if fmod(t, 1.0) < 0.5 and t < SHADOW else 1.0
	d.gait = StickFigure.Gait.WALK
	d.move_speed = 0.0
	if t >= SHADOW + 0.3:
		# Jumps with fright and backs off.
		d.facing = 1.0
		d.hit_flash = clampf(1.0 - (t - SHADOW - 0.3) * 3.0, 0.0, 1.0)
		d.position.x = vsize().x * 0.45 - minf(t - SHADOW - 0.3, 0.6) * 60.0


func _paint_shadow(ci: CanvasItem) -> void:
	var f := smoothstep(SHADOW - 0.4, SHADOW + 0.4, t)
	if f <= 0.0:
		return
	var w := vsize().x
	var h := vsize().y
	# A big dark shape sliding in from the right over the page: something huge is there.
	var x0 := w * (0.9 - 0.55 * f)
	var pts := PackedVector2Array([Vector2(w + 20, -20), Vector2(x0 + 40, -20), Vector2(x0, h * 0.35),
		Vector2(x0 + 30, h * 0.6), Vector2(x0 - 20, h + 20), Vector2(w + 20, h + 20)])
	ci.draw_colored_polygon(pts, Color(0.05, 0.04, 0.1, 0.55 * f))


func _fx_look(ci: CanvasItem) -> void:
	var head := _doodle_head() * k
	ComicArt.bubble(ci, head + Vector2(-40, -90), "?", 30, head + Vector2(-8, -30), ComicArt.pop(t, 0.2) if t < SHADOW else 0.0)
	ComicArt.burst(ci, head + Vector2(50, -70), "!", 40, ComicArt.YELLOW, Ink.HIT, 0.2, ComicArt.window(t, SHADOW + 0.3, 9.0))
	if t > SHADOW + 0.3:
		for q in 3:
			# Shaking lines beside it.
			var y := head.y + 30.0 + q * 26.0
			ci.draw_line(Vector2(head.x - 70, y), Vector2(head.x - 92, y - 6), _ink_col(0.7), 3.0, true)


# --- loom: the boss's silhouette rises, eyes glow, a flash shows it -----------------------------

const FLASH := 1.5


func _pose_loom() -> void:
	var rise := 1.0 - smoothstep(0.0, 1.2, t)
	_boss.position.y = 420.0 + rise * 140.0
	_boss.lunge = 0.35 + 0.25 * sin(t * 5.0)
	var lit := ComicArt.window(t, FLASH, FLASH + 0.35)
	_boss.modulate = Color(0.1, 0.09, 0.14).lerp(Color.WHITE, clampf(lit, 0.0, 1.0))


func _paint_spot(ci: CanvasItem) -> void:
	# A pale glow behind it, so its dark shape stands out on any paper.
	Ink.glow_dot(ci, Vector2(vsize().x * 0.5, 230.0), 260.0, Color(1.0, 0.95, 0.8), 0.55)


func _fx_loom(ci: CanvasItem) -> void:
	var lit := ComicArt.window(t, FLASH, FLASH + 0.35)
	if lit < 0.5:
		var open := clampf((t - 0.5) / 0.25, 0.0, 1.0)
		ComicArt.eyes(ci, _boss_head() + Vector2(0, 6), 26.0 * k * 1.6, 9.0 * k * 1.6, open, Color(1.0, 0.85, 0.25))
	if t > 0.4:
		ComicArt.focus_lines(ci, Vector2(size.x * 0.5, size.y * 0.45), size.x * 0.75, size.x * 0.42, t, Color(Ink.DARK_INK, 0.35))
	var word := String(words.get("loom", "RUMBLE"))
	ComicArt.burst(ci, Vector2(size.x * 0.5, size.y * 0.16), word, 24, ComicArt.YELLOW, Ink.HIT, -0.1, ComicArt.window(t, 0.9, 9.0))
	if t > FLASH and t < FLASH + 0.15:
		ci.draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, 0.7))


# --- roar: the boss bursts onto its page --------------------------------------------------------

func _pose_roar() -> void:
	var x := vsize().x * 0.66
	var come := smoothstep(0.0, 0.35, t)
	_boss.position.x = lerpf(vsize().x + 260.0, x, come)
	_boss.move_speed = 200.0 if come < 1.0 else 0.0
	_boss.lunge = 0.0 if come < 1.0 else 0.6 + 0.4 * sin(t * 16.0)
	var shake := ComicArt.window(t, 0.45, 1.3)
	stage.position = Vector2(sin(t * 61.0), cos(t * 47.0)) * 8.0 * shake
	var d := _doodle
	d.facing = 1.0
	d.hit_flash = clampf(1.0 - (t - 0.5) * 2.0, 0.0, 1.0) if t > 0.5 else 0.0
	d.position.x = vsize().x * 0.16 - minf(maxf(t - 0.5, 0.0), 0.5) * 50.0


func _fx_roar(ci: CanvasItem) -> void:
	if t < 0.4:
		ComicArt.speed_lines(ci, _boss.position * k + Vector2(0, -100), Vector2.LEFT, 160.0, 70.0, t, Color(Ink.DARK_INK, 0.5))
	elif t < 2.2:
		ComicArt.focus_lines(ci, _boss_head(), size.x * 0.6, 90.0, t, Color(Ink.HIT, 0.45))
	var word := String(words.get("loom", "ROAR!"))
	ComicArt.burst(ci, Vector2(size.x * 0.52, size.y * 0.2), word, 34, ComicArt.YELLOW, Ink.HIT, -0.08, ComicArt.window(t, 0.45, 9.0))
	var head := _doodle_head() * k
	ComicArt.bubble(ci, head + Vector2(40, -70), "gulp", 20, head + Vector2(6, -24), ComicArt.pop(t, 1.1))


# --- beaten: POW, flash, POOF -------------------------------------------------------------------

const KO := 0.75


func _pose_beaten() -> void:
	var d := _doodle
	d.facing = 1.0
	d.gait = StickFigure.Gait.WALK
	if t < KO:
		d.lunge = 1.0 if fmod(t, 0.28) < 0.12 else 0.3
		_boss.hit_flash = 1.0 if fmod(t + 0.1, 0.28) < 0.12 else 0.2
		_boss.position.x = vsize().x * 0.64 + t * 50.0
		_boss.visible = true
	else:
		_boss.visible = false
		d.lunge = 0.0
		d.cheer = 1.0 if t > KO + 0.5 and t < KO + 0.6 else d.cheer


func _paint_poof(ci: CanvasItem) -> void:
	var c := Vector2(vsize().x * 0.64 + KO * 50.0, FOOT - 120.0)
	var f := clampf((t - KO) / 1.3, 0.0, 1.0)
	puff(ci, c, 150.0, f, 23)
	if f > 0.0 and f < 1.0:
		# Bits of the boss flying off.
		for q in 8:
			var a := -PI * 0.1 - PI * 0.8 * Ink.rand01(29, q)
			var p := c + Vector2.from_angle(a) * 300.0 * f + Vector2(0, 200.0 * f * f)
			Ink.disc(ci, p, 8.0 * (1.0 - f), Color(Ink.DARK_INK, 0.8))


func _fx_beaten(ci: CanvasItem) -> void:
	if t < KO:
		ComicArt.burst(ci, _boss_head() + Vector2(-40, 10), "POW!", 28, ComicArt.YELLOW, Ink.HIT, 0.15, ComicArt.window(t, 0.15, KO))
	var flash := clampf(1.0 - absf(t - KO) / 0.12, 0.0, 1.0)
	if flash > 0.0:
		ci.draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, flash))
	var c := Vector2(vsize().x * 0.64 + KO * 50.0, FOOT - 140.0) * k
	ComicArt.burst(ci, c, String(words.get("poof", "POOF!")), 36, Color.WHITE, Ink.HIT, -0.1, ComicArt.window(t, KO + 0.05, 9.0))
	if t > KO + 0.5:
		var head := _doodle_head() * k
		ComicArt.burst(ci, head + Vector2(-10, -70), "YES!", 22, ComicArt.YELLOW, Ink.DARK_INK, 0.15, ComicArt.pop(t, KO + 0.5))


# --- dressed: the earned outfit drops onto the Doodle's head ------------------------------------

const DROP := 0.55
const PLOP := 1.05


func _pose_dressed() -> void:
	var d := _doodle
	d.facing = 1.0
	if t < PLOP:
		d.cheer = 1.0 if t < 0.2 else d.cheer
	else:
		if d.look.is_empty():
			d.look = _earned_look()
		d.hit_flash = clampf(1.0 - (t - PLOP) * 5.0, 0.0, 1.0) * 0.5
		if t > PLOP + 0.35 and t < PLOP + 0.45:
			d.cheer = 1.0


## Where the falling outfit is now, relative to where it lands.
func _drop_offset() -> Vector2:
	var f := clampf((t - DROP) / (PLOP - DROP), 0.0, 1.0)
	return Vector2(sin(f * 6.0) * 20.0 * (1.0 - f), -420.0 * (1.0 - f * f))


func _paint_drop(ci: CanvasItem) -> void:
	if outfit_id == "" or t < DROP or t >= PLOP:
		return
	var skin := Outfits.skin(outfit_id)
	var d := _doodle
	var s := d.scale.x
	var off := _drop_offset()
	var head_r := d.height * 0.1 * s
	var head: Array = skin.get("head", [])
	if not head.is_empty():
		DoodleSkin.draw_head(ci, _doodle_head() + off, head_r, head, ink, 0.0, 77)
	var torso: Array = skin.get("torso", [])
	if not torso.is_empty():
		var path := PackedVector2Array([d.position + d._neck * s + off, d.position + d._hip * s + off])
		DoodleSkin.draw_part(ci, path, "torso", torso, ink, 0.0, head_r, 79)


func _fx_dressed(ci: CanvasItem) -> void:
	var head := _doodle_head() * k
	ComicArt.burst(ci, Vector2(size.x * 0.22, size.y * 0.2), "YAY!", 26, ComicArt.YELLOW, Ink.HIT, -0.15, ComicArt.window(t, 0.0, 0.9))
	if outfit_id != "" and t > DROP and t < PLOP:
		ComicArt.speed_lines(ci, head + _drop_offset() * k + Vector2(0, -30), Vector2.DOWN, 70.0, 26.0, t, _ink_col(0.5))
	ComicArt.burst(ci, head + Vector2(70, -70), "PLOP!", 24, Color.WHITE, Ink.HIT, 0.15, ComicArt.window(t, PLOP, 9.0) if outfit_id != "" else 0.0)
	if t > PLOP:
		# Sparkles round the new look.
		for q in 6:
			var a := TAU * q / 6.0 + t * 0.8
			var p := head + Vector2.from_angle(a) * (70.0 + 10.0 * sin(t * 5.0 + q))
			var r := 7.0 * clampf((t - PLOP) * 3.0, 0.0, 1.0)
			ci.draw_line(p - Vector2(r, 0), p + Vector2(r, 0), ComicArt.GOLD, 3.0, true)
			ci.draw_line(p - Vector2(0, r), p + Vector2(0, r), ComicArt.GOLD, 3.0, true)


# --- next: the page turns to the next Book, the Doodle runs on ----------------------------------

func _pose_next() -> void:
	var d := _doodle
	var run := clampf((t - 1.0) / 1.3, 0.0, 1.0)
	d.position.x = lerpf(-80.0, vsize().x * 0.62, run)
	d.gait = StickFigure.Gait.SPRINT
	d.move_speed = 260.0 if run > 0.0 and run < 1.0 else 0.0
	d.facing = 1.0
	d.cheer = 1.0 if run >= 1.0 and t < 2.45 else d.cheer


func _fx_next(ci: CanvasItem) -> void:
	ComicArt.burst(ci, Vector2(size.x * 0.7, size.y * 0.18), "FLIP!", 26, ComicArt.YELLOW, Ink.HIT, 0.12, ComicArt.window(t, 0.4, 1.4))
	var d := _doodle
	if d.move_speed > 0.0:
		ComicArt.speed_lines(ci, (d.position + Vector2(0, -90)) * k, Vector2.RIGHT, 80.0, 30.0, t, _ink_col(0.6))
	if not next_world.is_empty():
		# The next Book's number, scribbled on its fresh paper.
		var a := clampf((t - 1.1) / 0.3, 0.0, 1.0)
		var col := ink_on(BookTheme.get_theme(String(next_world.get("theme", "notebook"))))
		Ink.text(ci, Vector2(size.x * 0.5, size.y * 0.24), "Book %d" % GameState.book_of(int(next_world.get("from_line", 1))), 30, Color(col, a))


# --- Volume 2: seep, wake, master -----------------------------------------------------------------

## Ink soaking through the white page from behind, with the back's writing showing through mirrored.
func _paint_seep(ci: CanvasItem) -> void:
	var w := vsize().x
	var h := vsize().y
	var soak := smoothstep(0.1, 2.2, t)
	var c := Vector2(w * 0.5, h * 0.5)
	var ink := Color(0.16, 0.16, 0.22)
	# Lines of writing from the other side, back to front and faint, coming through as it wets.
	ci.draw_set_transform(Vector2(w, 0), 0.0, Vector2(-1, 1))
	for i in 5:
		var y := h * 0.18 + i * h * 0.15
		var line_w := w * (0.5 + 0.08 * (i % 3))
		var x0 := w * 0.2
		for q in 7:
			var seg := Vector2(x0 + q * line_w / 7.0, y)
			ci.draw_line(seg, seg + Vector2(line_w / 9.0, Ink.rand_signed(70 + i, q) * 4.0), Color(ink, 0.12 * soak), 3.0, true)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if soak <= 0.02:
		return
	var wet := PackedVector2Array()
	var blot := PackedVector2Array()
	for q in 40:
		var a := TAU * q / 40.0
		var wob := 1.0 + 0.2 * sin(a * 3.0 + 2.0) + 0.12 * sin(a * 7.0 + t) + 0.08 * Ink.rand_signed(91, q)
		wet.append(c + Vector2(cos(a) * 260.0, sin(a) * 150.0) * wob * soak * 1.15)
		blot.append(c + Vector2(cos(a) * 260.0, sin(a) * 150.0) * wob * soak)
	ci.draw_colored_polygon(wet, Color(ink, 0.18))
	ci.draw_colored_polygon(blot, Color(ink, 0.55 + 0.3 * soak))
	# Feathery tendrils creeping out along the paper fibres.
	for q in 9:
		var a := q * 0.7 + 0.4
		var d := Vector2.from_angle(a) * Vector2(280.0, 165.0) * soak
		var path := PackedVector2Array([c + d * 0.8, c + d * 1.0 + Vector2(sin(q) * 12.0, 0), c + d * 1.18])
		Ink.stroke(ci, path, Color(ink, 0.5), 3.0, 120 + q, 1.0)


func _fx_seep(ci: CanvasItem) -> void:
	ComicArt.burst(ci, Vector2(size.x * 0.8, size.y * 0.2), "SEEP...", 24, Color(0.8, 0.82, 0.9), Ink.DARK_INK, 0.12, ComicArt.window(t, 0.6, 9.0))


const SIT_UP := 1.1

## The Doodle lies on its back on the reverse side of the page, then sits up and looks round.
func _pose_wake() -> void:
	var d := _doodle
	var f := smoothstep(SIT_UP, SIT_UP + 0.5, t)
	d.rotation = lerpf(-PI * 0.5, 0.0, f)
	d.move_speed = 0.0
	d.gait = StickFigure.Gait.WALK
	d.facing = 1.0 if t < SIT_UP + 0.9 or fmod(t, 0.9) < 0.45 else -1.0
	d.hit_flash = clampf(1.0 - (t - SIT_UP - 0.5) * 4.0, 0.0, 1.0) * 0.4 if t > SIT_UP + 0.5 else 0.0


func _fx_wake(ci: CanvasItem) -> void:
	var head := _doodle_head() * k
	if t < SIT_UP:
		# Asleep: little z's float up.
		for q in 3:
			var f := fmod(t * 0.8 + q * 0.33, 1.0)
			Ink.text(ci, head + Vector2(20 + f * 30.0, -20 - f * 60.0), "z", int(16 + q * 4), Color(ink, 1.0 - f))
	ComicArt.bubble(ci, head + Vector2(-30, -80), "?!", 30, head + Vector2(-6, -28), ComicArt.pop(t, SIT_UP + 0.6))


## The Master Eraser: a huge eraser's shape rising in the dark, eyes lighting up, crumbs falling.
func _paint_master(ci: CanvasItem) -> void:
	var w := vsize().x
	var h := vsize().y
	ci.draw_rect(Rect2(-20, -20, w + 40, h + 40), Color(0.11, 0.1, 0.14))
	Ink.glow_dot(ci, Vector2(w * 0.5, h * 0.45), w * 0.5, Color(0.55, 0.4, 0.6), 0.35)
	var rise := 1.0 - smoothstep(0.0, 1.3, t)
	var c := Vector2(w * 0.5, h * 0.48 + rise * h * 0.6)
	ci.draw_set_transform(c, -0.18 + 0.03 * sin(t * 2.0), Vector2.ONE)
	var body := Rect2(Vector2(-w * 0.36, -h * 0.28), Vector2(w * 0.72, h * 0.56))
	var dark := Color(0.05, 0.04, 0.07)
	ci.draw_rect(body.grow(4.0), Color(0.3, 0.25, 0.32, 0.5))
	ci.draw_rect(body, dark)
	# Its paper sleeve, a little lighter, and a worn, rubbed-down corner.
	ci.draw_rect(Rect2(Vector2(body.position.x + body.size.x * 0.5, body.position.y), Vector2(body.size.x * 0.32, body.size.y)), Color(0.12, 0.11, 0.16))
	ci.draw_colored_polygon(PackedVector2Array([body.position, body.position + Vector2(body.size.x * 0.16, 0), body.position + Vector2(0, body.size.y * 0.2)]), Color(0.11, 0.1, 0.14))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# Crumbs falling off it.
	for q in 10:
		var f := fmod(t * 0.7 + q * 0.1, 1.0)
		var p := Vector2(w * (0.22 + 0.06 * q), c.y + h * 0.25 + f * h * 0.5)
		Ink.disc(ci, p, 4.0 + 2.0 * Ink.rand01(140, q), Color(0.85, 0.55, 0.65, 0.6 * (1.0 - f)))


func _fx_master(ci: CanvasItem) -> void:
	var rise := 1.0 - smoothstep(0.0, 1.3, t)
	var c := Vector2(size.x * 0.5, (vsize().y * 0.42 + rise * vsize().y * 0.6) * k)
	var open := clampf((t - 0.9) / 0.25, 0.0, 1.0)
	ComicArt.eyes(ci, c, size.x * 0.16, size.x * 0.035, open, Color(1.0, 0.35, 0.45))
	if t > 0.9:
		ComicArt.focus_lines(ci, c, size.x * 0.8, size.x * 0.4, t, Color(0.9, 0.8, 0.95, 0.25))
	ComicArt.burst(ci, Vector2(size.x * 0.5, size.y * 0.14), "SKRRRK", 22, Color(0.95, 0.6, 0.7), Ink.DARK_INK, -0.1, ComicArt.window(t, 1.1, 9.0))


# --- Volume 2: a lost colour comes back ------------------------------------------------------------

## The colours Volume 2's bosses give back (a world's "color").
const FOUND_COLORS := {"grey": Color("85858f"), "blue": Color("3b6fd1")}
const SPLASH := 0.6


static func found_color(w: Dictionary) -> Color:
	return FOUND_COLORS.get(String(w.get("color", "")), Color("3b6fd1"))


## A drop of colour falls onto the page, splashes, and the colour soaks out across the paper.
func _paint_found(ci: CanvasItem) -> void:
	var w := vsize().x
	var h := vsize().y
	var col := found_color(world)
	var at := Vector2(w * 0.62, h * 0.6)
	if t < SPLASH:
		var f := t / SPLASH
		var p := Vector2(at.x, lerpf(-40.0, at.y, f * f))
		var drop := PackedVector2Array()
		for q in 16:
			var a := TAU * q / 16.0
			var rr := 18.0 * (1.0 + 0.9 * maxf(0.0, -sin(a))) # pointed on top
			drop.append(p + Vector2(cos(a) * 18.0, sin(a) * rr))
		ci.draw_colored_polygon(drop, col)
		Ink.disc(ci, p + Vector2(-6, 2), 4.0, Color(1, 1, 1, 0.6))
		return
	var f := smoothstep(SPLASH, SPLASH + 1.2, t)
	# The colour soaking out through the paper.
	ci.draw_circle(at, 40.0 + w * 0.9 * f, Color(col, 0.16 * (0.4 + f)))
	var blob := PackedVector2Array()
	for q in 30:
		var a := TAU * q / 30.0
		var rr := (34.0 + 26.0 * f) * (1.0 + 0.25 * sin(a * 5.0 + 1.0) + 0.1 * Ink.rand_signed(55, q))
		blob.append(at + Vector2(cos(a) * rr, sin(a) * rr * 0.55))
	ci.draw_colored_polygon(blob, col)
	# Splashes flying out, and rings on the wet paper.
	var g := clampf((t - SPLASH) / 0.5, 0.0, 1.0)
	for q in 9:
		var d := Vector2.from_angle(-PI * (0.1 + 0.8 * q / 8.0))
		var p := at + d * (30.0 + 110.0 * g) + Vector2(0, 160.0 * g * g)
		Ink.disc(ci, p, 7.0 * (1.0 - g * 0.5), Color(col, 1.0 - g * 0.6))
	for q in 2:
		var rg := fmod(t - SPLASH + q * 0.4, 0.8) / 0.8
		ci.draw_arc(at, 50.0 + 140.0 * rg, 0.0, TAU, 32, Color(col, 0.5 * (1.0 - rg)), 3.0)


func _pose_found() -> void:
	var d := _doodle
	d.facing = 1.0
	d.cheer = 1.0 if t > SPLASH + 0.5 and fmod(t, 0.8) < 0.1 else d.cheer


func _fx_found(ci: CanvasItem) -> void:
	var head := _doodle_head() * k
	if t < SPLASH:
		ComicArt.bubble(ci, head + Vector2(20, -70), "!", 30, head + Vector2(6, -24), ComicArt.pop(t, 0.15))
	ComicArt.burst(ci, Vector2(size.x * 0.66, size.y * 0.28), "PLIP!", 26, found_color(world).lightened(0.5), Ink.HIT, 0.12, ComicArt.window(t, SPLASH, 9.0))
