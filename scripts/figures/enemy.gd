class_name Enemy
extends StickFigure

## Debug: draw the hit area over every Scribble.
static var show_hitboxes := false
## A Scribble: walks to the Doodle and attacks it. Stats come from balance.json.

signal died(enemy: Enemy, rewarded: bool)

var battlefield: Battlefield
var type_id := "basic"
var max_hp := 10.0
var hp := 10.0
var speed := 50.0
var damage := 4.0
var attack_interval := 1.0
var shavings := 1
var knockback_taken := 1.0
var hit_radius := 14.0
var keep_range := 0.0 ## Ranged Scribbles stop this far away and throw ink.
var attack_range := 0.0 ## Bosses: attack from this far away, even while still walking in (0 = only once stopped).
var shot_speed := 0.0
var is_special := false ## Smudges and Eraser Spawn: drop loot, show an HP bar.
var gear := "" ## "sword" (Duelist: telegraphed strike) or "shield" (blocks shots from the front).
var windup := 0.0 ## Seconds a Duelist holds its sword up before striking.
var _windup_left := -1.0 ## >= 0 while winding up.
var stuck := 0.0 ## Seconds left frozen under a Sticky Bird's note.
var held := false ## Wrapped by the Paper Clip Snake: `stuck` without the sticky note.
var chalked := 0.0 ## Seconds left dusted by the Chalk Ghost: moves `chalk_slow` slower.
var chalk_slow := 0.0
var portrait := false ## Drawn in the Field Guide: walks in place, never fights.
## A portrait steps this often, and only while on screen (0 = every frame, always: comics).
var portrait_fps := OnScreen.ANIM_FPS
var _portrait_step := 1.0
var aim_at := Vector2.ZERO ## Where a Bow Scribble locked its aim when it started drawing.
var grid_walk := false ## Ruler Scribble: only moves straight across or straight down the grid.
var _grid_axis := 0 ## 0 = moving across, 1 = moving up/down.
var regen_pct := 0.0 ## Soggy Scribble: heals this share of its max HP per second.
## Seconds since the last hit. A Soggy only heals once it has gone REGEN_DELAY seconds without
## one, so steady damage always wins (unchecked regen once made a page impossible to finish).
var since_hit := 99.0
const REGEN_DELAY := 2.0
var armor_hits := 0 ## Note-Shell: sticky notes left; each hit peels one off instead of hurting.
var blink_interval := 0.0 ## Folded Note: seconds between folds.
var blink_distance := 0.0
var _blink_timer := 0.0
var summon_id := "" ## The Big Spill: what it shakes loose, every `summon_interval` seconds.
var summon_interval := 0.0
var _summon_timer := 0.0
var max_armor := 0
var armor_regen := 0.0 ## Old Sticky: seconds for a peeled note to grow back.
var _armor_timer := 0.0
var slam_radius := 0.0 ## The Compass: size of the circle it marks.
var drain_radius := 0.0 ## Low Battery: the Doodle's weapons slow down inside this circle round it.
var drain_mult := 1.0 ## ...to this share of their normal speed.
var armor_text := "peeled" ## What pops up when a hit takes off one of its armor pieces.
var step_interval := 0.0 ## Block Invader: moves in hops, one every this many seconds, instead of walking.
var _step_timer := 0.0
var _steps := 0
var bounce := false ## Bouncer: flies straight and bounces off the edges of the screen.
var comet := false ## Comet: streaks across the page, swings round off the edge and comes back.
var orbit := false ## Satellite: circles round the Doodle at its range instead of standing still.
var pull := 0.0 ## The Black Hole: how fast it drags the Doodle (and shots) toward it.
var pull_radius := 0.0
var _orbit_dir := 1.0
var double_hit := 0.0 ## Times Table: its melee hit lands again this many seconds later.
var _second_hit := -1.0
var swap_interval := 0.0 ## Pop Quiz: swaps places with another Scribble this often.
var _swap_timer := 0.0
var dust_radius := 0.0 ## Chalk Dust: Scribbles inside this radius can't be targeted.
var questions := 0 ## The Final Exam: Exam Questions it writes when it arrives.
var question_shield := 1.0 ## Damage it takes while any of its questions is left.
var _wrote := false
var dash_interval := 0.0 ## Measuring Tape Worm: shoots out at the Doodle this often, then reels back.
var _dash_t := 0.0
var builds: Array = [] ## The Machine: the parts it draws for itself, in order.
var build_time := 0.0
var built: Array[String] = []
var _build_slow := 1.0
var _build_left := 0.0
var _part: Enemy = null
var part_progress := 0.0 ## Machine Part: how far through being drawn it is (0..1).
var rebuilds := 0.0 ## Skeleton Doodle: comes back once with this share of its HP.
var rebuilt := false
var dive: Array = [] ## Sea Serpent: [seconds under the paper, seconds up].
var _dive_t := 0.0
var steal := 0.0 ## Parrot: grabs this many kills' worth of shavings, then flies off.
var stolen := 0
var tentacles := 0 ## The Ink Kraken: tentacles it raises each time it goes under.
var surface_time := 0.0
var _surface_left := 0.0
var _kraken_started := false
var smear := 0.0 ## Smudge Blot: drops a wet smear this often while it moves (seconds).
var smear_life := 4.0
var smear_slow := 0.6
var _smear_t := 0.0
var echo_delay := 0.0 ## Echo: walks where the Doodle was this many seconds ago.
var mirror_walk := false ## Backwards Letter: stands where the Doodle's mirror image is.
var copies_ring := false ## The Mirror: throws copies of the Doodle's own weapon ring.
## Book 14 (The Quiet Song).
var hop: Array = [] ## Hopping Note: [seconds sitting, seconds in the air] per jump at the Doodle.
var _hop_state := 0 ## 0 sitting, 1 in the air.
var _hop_t := 0.0
var _hop_from := Vector2.ZERO
var _hop_lift := 0.0 ## How high it is right now (drawing only).
var _land_fx := 0.0 ## Seconds since it last landed (the ring on the paper).
const HOP_REACH := 230.0 ## The furthest one jump goes.
var baton := 0.0 ## Eighth Notes: half the length of the beam that twirls between the two notes.
var baton_spin := 2.0 ## Radians per second.
var _baton_angle := 0.0
var _contact_t := 0.0 ## Seconds before the beam (or the Metronome's arm) can hurt again.
var shout_range := 0.0 ## Forte: how far its shout reaches, and how wide (degrees).
var shout_degrees := 50.0
var _shout_fx := 0.0
var tempo := 0.0 ## The Metronome: seconds per tick-tock (one swing there and back).
var arm_length := 0.0
var arm_swing := 60.0 ## Degrees either side of straight down.
var tick_shots := 0 ## Notes it flings from the weight at each tick (from its second phase).
var _swing_t := 0.0
var _swing_side := 0.0
var rest_every := 0 ## The Metronome: every this many ticks it stops to wind itself up...
var rest_time := 0.0 ## ...for this long, hanging low over the page (the arm limp, harmless).
var _ticks := 0
var _rest_left := 0.0
var _slack := 0.0 ## 0 swinging .. 1 hanging still while it winds up.
var _tick_fx := 0.0
var flicker_on := 0.0 ## Flicker: seconds lit (hittable), then `flicker_off` seconds dark (can't be hit).
var flicker_off := 0.0
var _flicker_t := 0.0
var phased := false ## True while a Flicker is dark.
var eats_beams := false ## Neon Moth: a beam stops at it and heals it.
var word := "" ## Sign Snake / The Broken Sign: the glowing letters it's made of (letters still on it).
var letter := "" ## Fallen Letter: which letter it is.
var _trail: Array[Vector2] = [] ## Sign Snake: where its head has been, newest first.
var _bounce_vel := Vector2.ZERO
var charge: Array = [] ## Scribble Rider: [seconds between charges, seconds rearing up first], then a straight gallop.
var charge_mult := 3.0 ## How much faster than its walk the charge is.
var charge_range := 360.0 ## Only charges when the Doodle is this close.
var _charge_state := 0 ## 0 walking in, 1 rearing up (telegraph), 2 charging.
var _charge_t := 0.0
var _charge_dir := Vector2.RIGHT
var _charge_left := 0.0 ## Pixels of the current charge or dive still to go.
var _hit_this_pass := false
var plane: Array = [] ## Paper Plane: [seconds circling, seconds aiming with a red "!"], then a dive.
var circle_radius := 230.0
var dive_mult := 4.0
var _plane_state := 0 ## 0 circling, 1 aiming (telegraph), 2 diving.
var _plane_t := 0.0
var _plane_dir := Vector2.RIGHT

## A 3x5 pixel font for The High Score's digits: each row is 3 bits, top row first.
const PIXEL_DIGITS := [[7, 5, 5, 5, 7], [2, 6, 2, 2, 7], [7, 1, 7, 4, 7], [7, 1, 7, 1, 7], [5, 5, 7, 1, 1],
	[7, 4, 7, 1, 7], [7, 4, 7, 5, 7], [7, 1, 2, 2, 2], [7, 5, 7, 5, 7], [7, 5, 7, 1, 7]]
var body := "" ## "" = a stick figure; "paper", "car", "horse", "rider" or "blob" for the odd ones.
var flier := false ## Flying Paper: floats over traps and puddles.
var zigzag := 0.0 ## Radians it swerves left and right of its path (horses, fluttering paper).
var zigzag_rate := 3.0
## Boss phases (balance.json `phases`): at each HP share it gets angrier and changes its attack.
var phases: Array = []
var phase := 0 ## Phases passed so far.
var shot_count := 1 ## Shots per throw, in a fan.
var _rage := 0.0 ## The red flash when a phase starts.
var elite := false ## A bigger, tougher, golden version that drops extra loot.
var inked := false ## A Volume 1 Scribble on a Volume 2 page: soaked through from the front, all grey.

# Element statuses (see balance.json → elements).
var burn_time := 0.0 ## Fire: seconds of burning left.
var burn_dps := 0.0
var chill := 0 ## Frost: stacks, each slowing it; enough of them freeze it.
var chill_time := 0.0
var frozen := 0.0 ## Seconds left frozen solid.
var poison := 0 ## Ink: stacks of poison.
var poison_time := 0.0
var poison_dps := 0.0 ## Per stack.
var shred := 0 ## Graphite: stacks of smudge, each making it take more damage.
var shred_time := 0.0
var _dot := 0.0 ## Burn and poison damage waiting to be shown as one number.
var _dot_tick := 0.0

var _attack_timer := 0.4
var _knockback := Vector2.ZERO


func setup(id: String, line: int) -> void:
	var def := Balance.enemy(id)
	var lines := Balance.section("lines")
	type_id = id
	max_hp = float(def["hp"]) * Balance.line_growth("hp", line)
	if def.get("boss", false):
		var loot := Balance.section("loot")
		var tier := maxi(1, line / int(loot["boss_every"]))
		max_hp *= 1.0 + float(loot["boss_tier_hp_bonus"]) * (tier - 1)
	hp = max_hp
	damage = float(def["damage"]) * Balance.line_growth("damage", line)
	speed = float(def["speed"]) * randf_range(0.9, 1.1)
	attack_interval = float(def["attack_interval"])
	shavings = int(def["shavings"])
	knockback_taken = float(def["knockback_taken"])
	height = float(def["size"])
	line_width = float(def["line_width"])
	ink_color = Color(String(def["color"]))
	gait = GAIT_BY_NAME.get(String(def["gait"]), Gait.SHAMBLE)
	head_style = String(def.get("head", "scribble"))
	is_special = bool(def.get("special", false))
	keep_range = float(def.get("keep_range", 0.0))
	attack_range = float(def.get("attack_range", 0.0))
	shot_speed = float(def.get("shot_speed", 0.0))
	gear = String(def.get("gear", ""))
	windup = float(def.get("windup", 0.0))
	grid_walk = bool(def.get("grid_walk", false))
	regen_pct = float(def.get("regen_pct", 0.0))
	armor_hits = int(def.get("armor_hits", 0))
	blink_interval = float(def.get("blink_interval", 0.0))
	blink_distance = float(def.get("blink_distance", 0.0))
	_blink_timer = blink_interval * randf_range(0.6, 1.0)
	summon_id = String(def.get("summon", ""))
	summon_interval = float(def.get("summon_interval", 0.0))
	_summon_timer = summon_interval * 0.5
	max_armor = armor_hits
	armor_regen = float(def.get("armor_regen", 0.0))
	slam_radius = float(def.get("slam_radius", 0.0))
	drain_radius = float(def.get("drain_radius", 0.0))
	drain_mult = float(def.get("drain_mult", 1.0))
	armor_text = String(def.get("armor_text", "peeled"))
	step_interval = float(def.get("step_interval", 0.0))
	_step_timer = step_interval
	bounce = bool(def.get("bounce", false))
	comet = bool(def.get("comet", false))
	orbit = bool(def.get("orbit", false))
	_orbit_dir = 1.0 if randf() < 0.5 else -1.0
	pull = float(def.get("pull", 0.0))
	double_hit = float(def.get("double_hit", 0.0))
	_second_hit = -1.0
	swap_interval = float(def.get("swap_interval", 0.0))
	_swap_timer = swap_interval * randf_range(0.5, 1.0)
	dust_radius = float(def.get("dust_radius", 0.0))
	questions = int(def.get("questions", 0))
	question_shield = float(def.get("question_shield", 1.0))
	_wrote = false
	dash_interval = float(def.get("dash_interval", 0.0))
	_dash_t = randf() * dash_interval
	builds = def.get("builds", [])
	build_time = float(def.get("build_time", 0.0))
	built.clear()
	_build_slow = 1.0
	_part = null
	rebuilds = float(def.get("rebuilds", 0.0))
	rebuilt = false
	dive = def.get("dive", [])
	_dive_t = randf() * 3.0
	steal = float(def.get("steal", 0.0))
	stolen = 0
	tentacles = int(def.get("tentacles", 0))
	surface_time = float(def.get("surface_time", 0.0))
	_kraken_started = false
	smear = float(def.get("smear", 0.0))
	smear_life = float(def.get("smear_life", 4.0))
	smear_slow = float(def.get("smear_slow", 0.6))
	_smear_t = 0.0
	echo_delay = float(def.get("echo_delay", 0.0))
	mirror_walk = bool(def.get("mirror_walk", false))
	copies_ring = bool(def.get("copies_ring", false))
	hop = def.get("hop", [])
	_hop_state = 0
	_hop_t = float(hop[0]) * randf_range(0.5, 1.0) if not hop.is_empty() else 0.0
	_hop_lift = 0.0
	_land_fx = 9.0
	baton = float(def.get("baton", 0.0))
	baton_spin = float(def.get("baton_spin", 2.0)) * (1.0 if randf() < 0.5 else -1.0)
	_baton_angle = randf() * TAU
	_contact_t = 0.0
	shout_range = float(def.get("shout_range", 0.0))
	shout_degrees = float(def.get("shout_degrees", 50.0))
	_shout_fx = 9.0
	tempo = float(def.get("tempo", 0.0))
	arm_length = float(def.get("arm_length", 0.0))
	arm_swing = float(def.get("arm_swing", 60.0))
	tick_shots = int(def.get("tick_shots", 0))
	_swing_t = 0.0
	_swing_side = 0.0
	rest_every = int(def.get("rest_every", 0))
	rest_time = float(def.get("rest_time", 0.0))
	_ticks = 0
	_rest_left = 0.0
	_slack = 0.0
	_tick_fx = 9.0
	inked = false
	self_modulate = Color(1, 1, 1, 0.62 if echo_delay > 0.0 else 1.0) # an Echo is only a faded copy
	_geo_h = -1.0 # body numbers changed: work the hit shape out again
	pull_radius = float(def.get("pull_radius", 0.0))
	flicker_on = float(def.get("flicker_on", 0.0))
	flicker_off = float(def.get("flicker_off", 0.0))
	_flicker_t = randf() * (flicker_on + flicker_off)
	phased = false
	eats_beams = bool(def.get("eats_beams", false))
	word = String(def.get("snake_text", def.get("sign_text", "")))
	_trail.clear()
	_bounce_vel = Vector2.ZERO
	charge = def.get("charge", [])
	charge_mult = float(def.get("charge_mult", 3.0))
	charge_range = float(def.get("charge_range", 360.0))
	_charge_state = 0
	_charge_t = float(charge[0]) * randf_range(0.3, 0.7) if not charge.is_empty() else 0.0
	plane = def.get("plane", [])
	circle_radius = float(def.get("circle_radius", 230.0))
	dive_mult = float(def.get("dive_mult", 4.0))
	_plane_state = 0
	_plane_t = float(plane[0]) * randf_range(0.6, 1.0) if not plane.is_empty() else 0.0
	body = String(def.get("body", ""))
	_geo_h = -1.0
	flier = bool(def.get("flier", false))
	zigzag = float(def.get("zigzag", 0.0))
	zigzag_rate = float(def.get("zigzag_rate", 3.0))
	phases = def.get("phases", [])
	phase = 0
	shot_count = 1
	if not is_special and not def.get("boss", false):
		# Big waves: many more Scribbles, each one a bit weaker (see `waves` in balance.json).
		var waves := Balance.section("waves")
		max_hp *= float(waves.get("hp_mult", 1.0))
		hp = max_hp
		damage *= float(waves.get("damage_mult", 1.0))
	hit_radius = height * 0.26
	reveal = 0.0


## A Volume 1 Scribble that soaked through onto a Volume 2 page: drawn in grey `col`, a little
## see-through, with a grey ink stain under it (see Battlefield.is_guest).
func ink_through(col: Color) -> void:
	inked = true
	ink_color = col
	self_modulate = Color(1, 1, 1, 0.88)


## Makes this Scribble an Elite: bigger, much tougher, golden, and it drops loot.
func make_elite() -> void:
	var cfg := Balance.section("waves")
	elite = true
	max_hp *= float(cfg.get("elite_hp", 4.0))
	hp = max_hp
	damage *= float(cfg.get("elite_damage", 1.5))
	height *= 1.35
	line_width *= 1.3
	hit_radius = height * 0.26
	shavings *= int(cfg.get("elite_shavings", 5))
	knockback_taken *= 0.4


# The body's shape for its height (body_center, body_width, touches): recomputed if it grows.
var _geo_h := -1.0
var _geo_center := Vector2.ZERO
var _geo_w := 0.0
var _geo_bound := 0.0 ## No point further than this from `position` is on the body.


func _cache_geo() -> void:
	_geo_h = height
	_geo_center = _center_offset()
	_geo_w = _width_raw()
	var seg := body_segment()
	_geo_bound = maxf(seg[0].distance_to(position), seg[1].distance_to(position)) + _geo_w + 1.0
	# Parts that move or are set after the cache: a twirling beam reaches its full baton out from
	# the centre at any angle, and a hopping note rises up to 1.1 heights.
	_geo_bound = maxf(_geo_bound, _geo_center.length() + baton + _geo_w + 1.0)
	if body == "note":
		_geo_bound += height * 1.2


## The body as a capsule: a line from the hips' level down near the feet up to the head,
## `body_width` thick. Matches the drawn figure much better than one circle. Cars and
## horses are long and low, blobs round, Flying Paper floats.
func body_segment() -> PackedVector2Array:
	match body:
		"car", "horse", "rider":
			return PackedVector2Array([position + Vector2(-height * 0.45, -height * 0.42), position + Vector2(height * 0.45, -height * 0.42)])
		"blob", "ink_slime", "plane", "paper", "spinner", "bug", "badge", "bouncer", "pixel_slime", "invader", "star", "comet", "satellite", "blackhole", "dust", "question", "gear", "part", "serpent", "parrot", "tentacle", "blot", "backwards", "note", "forte":
			var c := body_center()
			return PackedVector2Array([c + Vector2(-1, 0), c + Vector2(1, 0)])
		"beamed":
			return beam_points()
		"snake", "tape":
			var head := body_center()
			return PackedVector2Array([head, head + 0.01 * Vector2.ONE])
		"sign":
			var c := body_center()
			return PackedVector2Array([c + Vector2(-height * 0.4, 0), c + Vector2(height * 0.4, 0)])
		"notification", "chat", "score", "exam", "machine", "kraken", "mirror", "metronome":
			var c := body_center()
			return PackedVector2Array([c + Vector2(-height * 0.28, 0), c + Vector2(height * 0.28, 0)])
		"typing":
			var c := body_center()
			return PackedVector2Array([c + Vector2(-height * 0.18, 0), c + Vector2(height * 0.18, 0)])
		"battery":
			var c := body_center()
			return PackedVector2Array([c + Vector2(0, -height * 0.18), c + Vector2(0, height * 0.18)])
		"window":
			var c := body_center()
			return PackedVector2Array([c + Vector2(-height * 0.22, 0), c + Vector2(height * 0.22, 0)])
	return PackedVector2Array([position + Vector2(0, -height * 0.12), position + Vector2(0, -height * 0.9)])


func body_width() -> float:
	if _geo_h != height:
		_cache_geo()
	return _geo_w


func _width_raw() -> float:
	match body:
		"car", "horse", "rider":
			return height * 0.22
		"blob", "ink_slime":
			return height * 0.4
		"plane":
			return height * 0.3
		"paper":
			return height * 0.3
		"window":
			return height * 0.3
		"spinner":
			return height * 0.36
		"bug":
			return height * 0.3
		"notification":
			return height * 0.24
		"badge":
			return height * 0.45
		"typing":
			return height * 0.3
		"battery":
			return height * 0.24
		"chat":
			return height * 0.32
		"invader":
			return height * 0.4
		"pixel_slime":
			return height * 0.42
		"bouncer":
			return height * 0.45
		"score":
			return height * 0.32
		"snake":
			return height * 0.42
		"moth":
			return height * 0.4
		"letter":
			return height * 0.3
		"sign":
			return height * 0.24
		"constellation":
			return height * 0.24
		"star":
			return height * 0.42
		"comet":
			return height * 0.36
		"satellite":
			return height * 0.36
		"blackhole":
			return height * 0.36
		"times", "quiz":
			return height * 0.28
		"dust":
			return height * 0.42
		"question":
			return height * 0.34
		"exam":
			return height * 0.3
		"gear":
			return height * 0.42
		"triangle":
			return height * 0.3
		"tape":
			return height * 0.45
		"part":
			return height * 0.36
		"skeleton":
			return height * 0.2
		"serpent":
			return height * 0.36
		"parrot":
			return height * 0.3
		"tentacle":
			return height * 0.26
		"kraken":
			return height * 0.34
		"blot":
			return height * 0.3
		"backwards":
			return height * 0.28
		"mirror":
			return height * 0.24
		"note":
			return height * 0.24
		"beamed":
			return height * 0.14
		"forte":
			return height * 0.3
		"metronome":
			return height * 0.3
		"machine":
			return height * 0.3
	return height * 0.17


## Where its body's middle is. Its offset from `position` only depends on the body and height,
## so it is worked out once (see _cache_geo): weapons ask this thousands of times a second.
func body_center() -> Vector2:
	if _geo_h != height:
		_cache_geo()
	if body == "note":
		return position + _geo_center + Vector2(0, -_hop_lift) # the hop moves it every frame: not cached
	return position + _geo_center


## body_center()'s offset from `position`.
func _center_offset() -> Vector2:
	match body:
		"car", "horse", "rider":
			return Vector2(0, -height * 0.42)
		"blob":
			return Vector2(0, -height * 0.42)
		"ink_slime":
			return Vector2(0, -height * 0.36)
		"plane":
			return Vector2(0, -height * 0.8)
		"paper":
			return Vector2(0, -height * 0.85)
		"window":
			return Vector2(0, -height * 0.78)
		"spinner":
			return Vector2(0, -height * 0.45)
		"bug":
			return Vector2(0, -height * 0.28)
		"notification", "typing":
			return Vector2(0, -height * 0.75)
		"badge":
			return Vector2(0, -height * 0.6)
		"battery":
			return Vector2(0, -height * 0.5)
		"chat", "score":
			return Vector2(0, -height * 0.7)
		"invader", "bouncer":
			return Vector2(0, -height * 0.6)
		"pixel_slime":
			return Vector2(0, -height * 0.42)
		"snake":
			return Vector2(0, -height * 0.5)
		"moth":
			return Vector2(0, -height * 0.7)
		"letter":
			return Vector2(0, -height * 0.55)
		"sign":
			return Vector2(0, -height * 0.65)
		"satellite", "blackhole", "dust", "question":
			return Vector2(0, -height * 0.6)
		"exam":
			return Vector2(0, -height * 0.7)
		"gear", "tape":
			return Vector2(0, -height * 0.5)
		"part":
			return Vector2(0, -height * 0.6)
		"serpent":
			return Vector2(0, -height * 0.32)
		"parrot":
			return Vector2(0, -height * 0.62)
		"tentacle":
			return Vector2(0, -height * 0.5)
		"kraken":
			return Vector2(0, -height * 0.36)
		"blot":
			return Vector2(0, -height * 0.3)
		"backwards":
			return Vector2(0, -height * 0.55)
		"mirror":
			return Vector2(0, -height * 0.62)
		"note":
			return Vector2(0, -height * 0.3) # + the hop, added in body_center()
		"beamed":
			return Vector2(0, -height * 0.45)
		"forte":
			return Vector2(0, -height * 0.5)
		"metronome":
			return Vector2(0, -height * 0.5)
		"machine":
			return Vector2(0, -height * 0.62)
	return Vector2(0, -height * 0.5)


## True if a circle of `radius` at `point` touches the body.
func touches(point: Vector2, radius: float) -> bool:
	if _geo_h != height:
		_cache_geo()
	# Far away: no need for the capsule (most Scribbles, for most shots).
	var reach := _geo_bound + radius
	if point.distance_squared_to(position) > reach * reach:
		return false
	var seg := body_segment()
	var closest := Geometry2D.get_closest_point_to_segment(point, seg[0], seg[1])
	return closest.distance_to(point) <= body_width() + radius


## A shield-bearer blocks a shot travelling toward its front (from within about
## 60 degrees of the way it faces). Shots from above, below or behind get through.
func blocks(shot_velocity: Vector2) -> bool:
	if dying:
		return false
	var incoming := -shot_velocity.normalized()
	if gear == "triangle":
		return absf(incoming.x) > 0.6 # Drafting Triangle: blocks from both sides, not from above or below.
	if gear != "shield":
		return false
	return incoming.dot(Vector2(facing, 0.0)) > 0.5


func is_targetable() -> bool:
	return not dying and reveal > 0.5 and not phased and not (battlefield != null and battlefield.any_dust and battlefield.hidden_in_dust(self))


func take_hit(amount: float, from_dir: Vector2, knock := 120.0, element := "", bonus := {}) -> void:
	if dying or phased:
		return
	since_hit = 0.0
	if armor_hits > 0:
		# Peel one sticky note off instead of taking damage.
		armor_hits -= 1
		hit_flash = 0.6
		_knockback += from_dir.normalized() * knock * 0.5 * knockback_taken
		battlefield.spawn_block(body_center() + Vector2(0, -height * 0.1), armor_text)
		queue_redraw()
		return
	Audio.play("hit")
	var combat := Balance.section("combat")
	var crit_chance := float(combat.get("crit_chance", 0.05)) + float(bonus.get("crit", 0.0))
	if is_special and Balance.enemy(type_id).get("boss", false):
		amount *= 1.0 + float(bonus.get("boss", 0.0))
	if element == "glitter":
		crit_chance += float(Balance.element("glitter").get("crit_bonus", 0.0))
	var crit := randf() < crit_chance
	if crit:
		amount *= float(combat.get("crit_mult", 2.0))
	if element == "fire" and frozen > 0.0:
		# Melt: fire on a frozen Scribble.
		amount *= float(Balance.element("fire").get("melt_mult", 2.0))
		frozen = 0.0
		stuck = 0.0
		battlefield.spawn_combo_text(body_center() + Vector2(0, -height * 0.7), "MELT!", Color(String(Balance.element("fire")["color"])))
	amount *= damage_taken_mult()
	hp -= amount
	var is_boss := bool(Balance.enemy(type_id).get("boss", false))
	if hp > 0.0 and not is_boss and hp / max_hp < float(bonus.get("gem_execute", 0.0)):
		hp = 0.0 # Onyx: finished off.
		battlefield.spawn_combo_text(body_center() + Vector2(0, -height * 0.7), "EXECUTE!", Color(String(GameState.gem_def("onyx").get("color", "333333"))))
	hit_flash = 1.0
	_knockback += from_dir.normalized() * knock * knockback_taken
	battlefield.spawn_damage_text(body_center() + Vector2(0, -height * 0.5), amount, Color(0, 0, 0, 0), crit, self)
	battlefield.spawn_smudge(position + Vector2(randf_range(-10, 10), randf_range(-6, 2)), from_dir)
	if hp > 0.0:
		_check_phase()
	if hp <= 0.0:
		if crit:
			battlefield.shake(3.0) # A crit that finishes it off lands with a jolt.
		if float(bonus.get("heal_on_kill", 0.0)) > 0.0:
			GameState.heal(GameState.max_hp * float(bonus["heal_on_kill"])) # Vampire Fangs.
		die(true)
		if randf() < float(bonus.get("gem_explode", 0.0)):
			# Ruby: it bursts and hurts the ones round it (no bonus passed on, so no endless chain).
			var gems := Balance.section("gems")
			battlefield.blast(body_center(), float(gems["explode_radius"]), amount * float(gems["explode_damage"]),
				Color(String(GameState.gem_def("ruby")["color"])), self)
		if crit and int(bonus.get("gem_chain", 0.0)) > 0:
			battlefield.gem_arc(self, amount, int(bonus["gem_chain"]))
		return
	if crit:
		if float(bonus.get("gem_freeze", 0.0)) > 0.0:
			# Sapphire: a crit freezes it solid.
			var t := float(bonus["gem_freeze"]) * (0.5 if is_boss else 1.0)
			frozen = maxf(frozen, t)
			stuck = maxf(stuck, t)
			_windup_left = -1.0
		if int(bonus.get("gem_chain", 0.0)) > 0:
			battlefield.gem_arc(self, amount, int(bonus["gem_chain"]))
	if element != "":
		apply_element(element, amount)


## A boss below its next phase's HP share switches to that phase (one big hit can pass two).
func _check_phase() -> void:
	while phase < phases.size() and hp / max_hp <= float(phases[phase].get("at", 0.0)):
		enter_phase(phases[phase])
		phase += 1


func enter_phase(def: Dictionary) -> void:
	var set_: Dictionary = def.get("set", {})
	attack_interval *= float(set_.get("attack_interval_mult", 1.0))
	speed *= float(set_.get("speed_mult", 1.0))
	windup *= float(set_.get("windup_mult", 1.0))
	slam_radius *= float(set_.get("slam_radius_mult", 1.0))
	summon_interval *= float(set_.get("summon_interval_mult", 1.0))
	blink_interval *= float(set_.get("blink_interval_mult", 1.0))
	armor_regen *= float(set_.get("armor_regen_mult", 1.0))
	shot_count = int(set_.get("shot_count", shot_count))
	pull *= float(set_.get("pull_mult", 1.0))
	# Plain values switch something on that it didn't do before (a boss starting to blink).
	for key in ["blink_interval", "summon_interval", "armor_regen"]:
		if set_.has(key):
			set(key, float(set_[key]))
	if set_.has("blink_interval"):
		_blink_timer = float(set_["blink_interval"]) * 0.5
	if set_.has("questions"):
		battlefield.write_questions(self, int(set_["questions"]))
	if set_.has("tentacles"):
		tentacles = int(set_["tentacles"])
	if set_.has("drop_letters"):
		battlefield.drop_letters(self, int(set_["drop_letters"]))
	tempo *= float(set_.get("tempo_mult", 1.0))
	tick_shots = int(set_.get("tick_shots", tick_shots))
	if set_.has("max_armor_add"):
		max_armor += int(set_["max_armor_add"])
		armor_hits = max_armor
	# A roar: it flashes red, the page shakes, and it takes a breath before the next attack.
	_rage = 1.0
	hit_flash = 1.0
	lunge = 1.0
	_attack_timer = maxf(_attack_timer, 1.0)
	_windup_left = -1.0
	battlefield.shake(8.0)
	Audio.play("boss", 0.0)
	if copies_ring:
		Audio.play("mirror_crack", 0.04) # The Mirror cracks a little more with each phase.
	battlefield.spawn_combo_text(body_center() + Vector2(0, -height * 0.9), "ANGRY!", Ink.HIT)
	var nm := String(Balance.enemy(type_id).get("name", type_id))
	GameState.announce("%s %s" % [nm, String(def.get("text", "gets angry!"))], {"kind": "rage", "id": type_id})
	queue_redraw()


## Graphite smudges make it take more from every hit.
func damage_taken_mult() -> float:
	var m := 1.0 + shred * float(Balance.element("graphite").get("shred_per", 0.0))
	if questions > 0 and battlefield != null and battlefield.questions_left(self) > 0:
		m *= question_shield # The Final Exam, while a question is still unanswered.
	return m


## Puts an element's status on this Scribble. `amount` is the hit that carried it.
func apply_element(element: String, amount: float) -> void:
	var cfg := Balance.element(element)
	match element:
		"fire":
			var add := amount * float(cfg["burn_pct"])
			burn_dps = minf(burn_dps + add, add * float(cfg["burn_max_mult"]))
			burn_time = float(cfg["burn_time"])
		"frost":
			chill += 1
			chill_time = float(cfg["chill_time"])
			if chill >= int(cfg["freeze_at"]):
				chill = 0
				frozen = float(cfg["freeze_time"])
				stuck = maxf(stuck, frozen)
				_windup_left = -1.0
		"spark":
			battlefield.chain_lightning(self, amount)
		"ink":
			poison = mini(poison + 1, int(cfg["poison_max"]))
			poison_dps = maxf(poison_dps, amount * float(cfg["poison_pct"]))
			poison_time = float(cfg["poison_time"])
		"graphite":
			shred = mini(shred + 1, int(cfg["shred_max"]))
			shred_time = float(cfg["shred_time"])


## Burn and poison tick down; chill and smudge wear off. Damage is shown twice a second.
func _tick_statuses(delta: float) -> void:
	if burn_time > 0.0:
		burn_time -= delta
		_dot += burn_dps * delta
		if burn_time <= 0.0:
			burn_dps = 0.0
	if poison > 0:
		poison_time -= delta
		_dot += poison * poison_dps * delta
		if poison_time <= 0.0:
			poison = 0
			poison_dps = 0.0
	if chill > 0:
		chill_time -= delta
		if chill_time <= 0.0:
			chill = 0
	frozen = maxf(0.0, frozen - delta)
	chalked = maxf(0.0, chalked - delta)
	if shred > 0:
		shred_time -= delta
		if shred_time <= 0.0:
			shred = 0
	_dot_tick += delta
	if _dot_tick >= 0.5 and _dot > 0.0:
		_dot_tick = 0.0
		var dmg := _dot * damage_taken_mult()
		_dot = 0.0
		hp -= dmg
		var col := Color(String(Balance.element("fire" if burn_time > 0.0 else "ink")["color"])).darkened(0.2)
		battlefield.spawn_damage_text(body_center() + Vector2(0, -height * 0.4), dmg, col, false, self)
		if hp <= 0.0:
			die(true)


func _speed_mult() -> float:
	var dust := 1.0 - chalk_slow if chalked > 0.0 else 1.0
	return maxf(0.2, (1.0 - chill * float(Balance.element("frost").get("chill_slow", 0.0))) * dust)


func die(rewarded: bool) -> void:
	if dying:
		return
	dying = true
	if copies_ring and rewarded:
		Audio.play("mirror_shatter", 0.0)
	died.emit(self, rewarded)


func _process(delta: float) -> void:
	crowd_throttle = not portrait
	if portrait:
		_portrait_step += delta
		if portrait_fps > 0.0 and (_portrait_step + 0.001 < 1.0 / portrait_fps or not OnScreen.seen(self)):
			return
		reveal = 1.0
		animate(minf(_portrait_step, 0.1))
		_portrait_step = 0.0
		queue_redraw()
		return
	if dying:
		move_speed = 0.0
		animate(delta)
		if death >= 1.0:
			queue_free()
		return
	reveal = minf(1.0, reveal + delta * 2.5)
	_rage = maxf(0.0, _rage - delta * 0.8)
	if flicker_on > 0.0:
		_flicker_t = fmod(_flicker_t + delta, flicker_on + flicker_off)
		var was := phased
		phased = _flicker_t > flicker_on
		if phased != was:
			modulate.a = 0.12 if phased else 1.0
			queue_redraw()
	if body == "snake" or body == "tape" or comet:
		if _trail.is_empty() or _trail[0].distance_to(position) > 4.0:
			_trail.push_front(position)
			if _trail.size() > (30 if comet else 80):
				_trail.pop_back()
	_tick_statuses(delta)
	if dying:
		return
	since_hit += delta
	if regen_pct > 0.0 and hp < max_hp and since_hit >= REGEN_DELAY:
		hp = minf(max_hp, hp + max_hp * regen_pct * delta)
	if armor_regen > 0.0 and armor_hits < max_armor:
		_armor_timer += delta
		if _armor_timer >= armor_regen:
			_armor_timer = 0.0
			armor_hits += 1
			queue_redraw()
	if questions > 0 and not _wrote and reveal >= 1.0:
		_wrote = true
		battlefield.write_questions(self, questions)
	if swap_interval > 0.0 and reveal >= 1.0 and stuck <= 0.0:
		_swap_timer -= delta
		if _swap_timer <= 0.0:
			_swap_timer = swap_interval
			battlefield.quiz_swap(self)
	if _second_hit >= 0.0:
		_second_hit -= delta
		if _second_hit < 0.0 and body_center().distance_to(battlefield.ring.position) <= battlefield.player_body_radius() + hit_radius + 40.0:
			lunge = 1.0
			battlefield.hurt_player(damage, type_id)
	if summon_id != "" and reveal >= 1.0 and stuck <= 0.0:
		_summon_timer -= delta
		if _summon_timer <= 0.0:
			_summon_timer = summon_interval
			lunge = 1.0
			battlefield.summon(self, summon_id)
	if stuck > 0.0:
		# Frozen under a sticky note: no moving, no attacking, a wind-up is cancelled.
		stuck -= delta
		_windup_left = -1.0
		_charge_state = 0
		_plane_state = 0
		move_speed = 0.0
		_knockback = _knockback.move_toward(Vector2.ZERO, 700.0 * delta)
		position += _knockback * delta
		animate(delta)
		return

	if smear > 0.0 and reveal >= 1.0 and move_speed > 5.0:
		_smear_t += delta
		if _smear_t >= smear:
			_smear_t = 0.0
			Audio.play("smear", 0.15)
			battlefield.add_smear(position + Vector2(0, -height * 0.05), smear_life, smear_slow, height * 0.42)
	if echo_delay > 0.0:
		_echo_move(delta)
		var step := int(_walk_phase / PI)
		animate(delta)
		if move_speed > 20.0 and int(_walk_phase / PI) != step:
			Audio.play("echo_step", 0.15) # Whispery footsteps, one per stride.
		return
	if mirror_walk:
		_mirror_move(delta)
		animate(delta)
		return
	if shout_range > 0.0:
		_shout_fx += delta
	if not hop.is_empty():
		_hop_move(delta)
		animate(delta)
		return
	if baton > 0.0:
		_baton_move(delta)
		animate(delta)
		return
	if tempo > 0.0:
		_metronome(delta)
		animate(delta)
		return
	if tentacles > 0 and reveal >= 1.0:
		_kraken(delta)
		if phased:
			animate(delta)
			return
	if not dive.is_empty() and _serpent(delta):
		animate(delta)
		return
	if stolen > 0:
		_flee(delta)
		animate(delta)
		return
	if bounce:
		_bounce_move(delta)
		animate(delta)
		return
	if comet:
		_comet_move(delta)
		animate(delta)
		return
	if dash_interval > 0.0:
		_tape_move(delta)
		animate(delta)
		return
	if not plane.is_empty():
		_plane_move(delta)
		animate(delta)
		return
	if not charge.is_empty() and _charge_move(delta):
		animate(delta)
		return
	if not builds.is_empty() and reveal >= 1.0:
		_build(delta)
	# Melee Scribbles walk right up to the Doodle and hit its body; the weapons on the ring
	# turn inward to deal with them (see WeaponRing). Ranged ones stop at their range.
	var to_player := battlefield.ring.position - body_center()
	var dist := to_player.length()
	var reach := keep_range if keep_range > 0.0 else battlefield.player_body_radius() + hit_radius + 6.0
	_knockback = _knockback.move_toward(Vector2.ZERO, 700.0 * delta)
	if blink_interval > 0.0 and dist > reach + 60.0:
		_blink_timer -= delta
		if _blink_timer <= 0.0:
			_blink(to_player / dist, minf(blink_distance, dist - reach - 20.0))
	var stopped := false # In place at its range, so it can attack (bosses attack on the move too).
	if dist > reach:
		var dir := to_player / dist
		if grid_walk:
			# Along the grid: keep going one way until the other way is clearly further.
			var ax := absf(to_player.x)
			var ay := absf(to_player.y)
			if _grid_axis == 0 and ay > ax * 1.6 + 20.0:
				_grid_axis = 1
			elif _grid_axis == 1 and ax > ay * 1.6 + 20.0:
				_grid_axis = 0
			if _grid_axis == 0 and ax < 8.0:
				_grid_axis = 1
			elif _grid_axis == 1 and ay < 8.0:
				_grid_axis = 0
			dir = Vector2(signf(to_player.x), 0.0) if _grid_axis == 0 else Vector2(0.0, signf(to_player.y))
		if zigzag > 0.0 and dist > reach + 40.0:
			# Horses and fluttering paper swerve from side to side on the way in.
			dir = dir.rotated(sin(_time * zigzag_rate + figure_seed) * zigzag)
		var vel := dir * speed * _speed_mult() * battlefield.slow_at(position) * (0.3 if reveal < 1.0 else 1.0) + battlefield.separation(self)
		if step_interval > 0.0:
			# Block Invaders hop: still between hops, then one jump of a whole step's distance.
			_step_timer -= delta
			if _step_timer <= 0.0:
				_step_timer = step_interval
				_steps += 1
				position += vel * step_interval
				lunge = 0.5
		else:
			position += vel * delta
		move_speed = vel.length()
		if absf(dir.x) > 0.15:
			facing = signf(dir.x)
	else:
		stopped = true
		move_speed = move_toward(move_speed, 0.0, 300.0 * delta)
		if absf(to_player.x) > 2.0:
			facing = signf(to_player.x)
		if orbit and dist > 1.0:
			# Satellites keep circling round the Doodle, still at their range.
			var tangent := (to_player / dist).orthogonal() * _orbit_dir
			position += tangent * speed * _speed_mult() * delta + battlefield.separation(self) * delta
			move_speed = speed
	if stopped or (attack_range > 0.0 and dist <= attack_range and reveal >= 1.0):
		_attack_timer -= delta
		if _attack_timer <= 0.0 and _windup_left < 0.0:
			_attack_timer = attack_interval
			if windup > 0.0:
				# Raise the sword / draw the bow first: the Doodle can walk away.
				_windup_left = windup
				aim_at = battlefield.ring.position
				Audio.play("bowdraw" if gear == "bow" else "windup")
				GameState.request_hint("windup")
			else:
				lunge = 1.0
				battlefield.enemy_attacks(self)
				if steal > 0.0:
					_steal()
				if double_hit > 0.0:
					_second_hit = double_hit
	if _windup_left >= 0.0:
		_windup_left -= delta
		if _windup_left < 0.0:
			lunge = 1.0
			if gear == "sword":
				_strike(dist <= reach + 25.0)
			elif gear == "compass" or gear == "tentacle":
				_compass_strike()
			elif gear == "forte":
				_shout()
			else:
				battlefield.enemy_attacks(self)
	position += _knockback * delta
	var hop := int(_walk_phase / PI)
	animate(delta)
	if body == "ink_slime" and int(_walk_phase / PI) != hop: Audio.play("squelch")


## Bouncer: flies in a straight line, bounces off the edges of the screen (turning a little toward
## the Doodle each time) and hurts the Doodle if it flies into it.
func _bounce_move(delta: float) -> void:
	if _bounce_vel == Vector2.ZERO:
		var aim := (battlefield.ring.position - body_center()).normalized()
		_bounce_vel = aim.rotated(randf_range(-0.5, 0.5)) * speed
	var v := _bounce_vel * _speed_mult() * battlefield.slow_at(position) * (0.3 if reveal < 1.0 else 1.0)
	position += v * delta
	move_speed = v.length()
	facing = signf(v.x) if absf(v.x) > 1.0 else facing
	var r := battlefield.play_rect.grow(-height * 0.5)
	var bounced := false
	if (position.x < r.position.x and _bounce_vel.x < 0.0) or (position.x > r.end.x and _bounce_vel.x > 0.0):
		_bounce_vel.x = -_bounce_vel.x
		bounced = true
	var top := r.position.y + height * 0.6
	if (position.y < top and _bounce_vel.y < 0.0) or (position.y > r.end.y and _bounce_vel.y > 0.0):
		_bounce_vel.y = -_bounce_vel.y
		bounced = true
	if bounced:
		# Turn a bit toward the Doodle, so it doesn't just bounce round the edges forever.
		var aim := (battlefield.ring.position - body_center()).normalized()
		_bounce_vel = _bounce_vel.normalized().slerp(aim, 0.3).normalized() * speed
		lunge = 1.0
		Audio.play("tap")
	_attack_timer -= delta
	if _attack_timer <= 0.0 and body_center().distance_to(battlefield.ring.position) <= battlefield.player_body_radius() + body_width():
		_attack_timer = attack_interval
		battlefield.enemy_attacks(self)
		# It bounces off the Doodle too.
		_bounce_vel = (body_center() - battlefield.ring.position).normalized() * speed


## Comet: flies in a straight line through where the Doodle was. Once it's well past the edge
## of the page it swings round and makes another pass. Hurts the Doodle if it hits it.
func _comet_move(delta: float) -> void:
	var r := battlefield.play_rect.grow(140.0)
	if _bounce_vel == Vector2.ZERO or not r.has_point(position):
		var aim := (battlefield.ring.position - body_center()).normalized()
		_bounce_vel = aim.rotated(randf_range(-0.15, 0.15)) * speed
		if not r.has_point(position):
			position = position.clamp(r.position, r.end) # Back on the turning line, not drifting off.
			_trail.clear()
	var v := _bounce_vel * _speed_mult() * battlefield.slow_at(position) * (0.3 if reveal < 1.0 else 1.0)
	position += v * delta
	move_speed = v.length()
	facing = signf(v.x) if absf(v.x) > 1.0 else facing
	_attack_timer -= delta
	if _attack_timer <= 0.0 and body_center().distance_to(battlefield.ring.position) <= battlefield.player_body_radius() + body_width():
		_attack_timer = attack_interval
		battlefield.enemy_attacks(self)


## Measuring Tape Worm: creeps toward the Doodle, then every `dash_interval` shoots its end out
## at four times its speed and reels back in. Its metal end hurts on contact.
func _tape_move(delta: float) -> void:
	_dash_t += delta
	var k := fmod(_dash_t, dash_interval)
	var mult := 4.0 if k < 0.45 else (-1.5 if k < 1.05 else 1.0)
	var to_player := battlefield.ring.position - body_center()
	var dist := to_player.length()
	var reach := battlefield.player_body_radius() + hit_radius + 6.0
	if dist > 1.0 and (dist > reach or mult < 0.0):
		var dir := to_player / dist
		var vel := dir * speed * mult * _speed_mult() * battlefield.slow_at(position) * (0.3 if reveal < 1.0 else 1.0) + battlefield.separation(self)
		position += vel * delta
		move_speed = absf(speed * mult)
		if absf(dir.x) > 0.15:
			facing = signf(dir.x)
	lunge = 1.0 if k < 0.45 else lunge
	_knockback = _knockback.move_toward(Vector2.ZERO, 700.0 * delta)
	position += _knockback * delta
	_attack_timer -= delta
	if _attack_timer <= 0.0 and dist <= reach + 10.0:
		_attack_timer = attack_interval
		battlefield.enemy_attacks(self)


## Scribble Rider: walks in like anyone else, but once the Doodle is within `charge_range` the
## horse rears up (a red "!" and the lane it will take), then gallops in a straight line through
## where the Doodle was. Hurts once per charge if it runs into the Doodle. Returns true while
## rearing or charging (the normal walk is skipped).
func _charge_move(delta: float) -> bool:
	var to_player := battlefield.ring.position - body_center()
	var dist := to_player.length()
	_knockback = _knockback.move_toward(Vector2.ZERO, 700.0 * delta)
	match _charge_state:
		0:
			_charge_t -= delta
			var reach := battlefield.player_body_radius() + hit_radius + 60.0
			if _charge_t <= 0.0 and reveal >= 1.0 and dist < charge_range and dist > reach:
				_charge_state = 1
				_charge_t = float(charge[1])
				aim_at = battlefield.ring.position
				_charge_dir = to_player / dist
				facing = signf(_charge_dir.x) if absf(_charge_dir.x) > 0.05 else facing
				Audio.play("neigh")
			return _charge_state != 0
		1:
			_charge_t -= delta
			move_speed = 0.0
			position += _knockback * delta
			if _charge_t > 0.0:
				return true
			_charge_state = 2
			_charge_left = body_center().distance_to(aim_at) + 150.0
			_hit_this_pass = false
			lunge = 1.0
			Audio.play("gallop")
	var v := speed * charge_mult * _speed_mult() * battlefield.slow_at(position)
	position += _charge_dir * v * delta + _knockback * delta
	_charge_left -= v * delta
	move_speed = v
	_contact_hit()
	if _charge_left <= 0.0 or not battlefield.play_rect.grow(40.0).has_point(position):
		_charge_state = 0
		_charge_t = float(charge[0])
	return true


## Paper Plane: circles the Doodle at `circle_radius`, then slows and points its nose at the
## Doodle with a red "!" and a dotted line (that spot is locked in), then dives straight through
## it. Dragging the Doodle off the line dodges it. Hurts once per dive.
func _plane_move(delta: float) -> void:
	var center := battlefield.ring.position
	var from_player := body_center() - center
	var dist := maxf(1.0, from_player.length())
	var mult := _speed_mult() * (0.3 if reveal < 1.0 else 1.0)
	_knockback = _knockback.move_toward(Vector2.ZERO, 700.0 * delta)
	var v := speed * mult
	match _plane_state:
		0:
			var radial := from_player / dist
			var want := radial.orthogonal() * _orbit_dir + radial * clampf((circle_radius - dist) / 90.0, -1.2, 1.2)
			_plane_dir = _plane_dir.slerp(want.normalized(), minf(1.0, delta * 3.0)).normalized()
			_plane_t -= delta
			if _plane_t <= 0.0 and reveal >= 1.0 and dist < circle_radius + 140.0:
				_plane_state = 1
				_plane_t = float(plane[1])
				aim_at = center
				Audio.play("windup")
		1:
			_plane_dir = _plane_dir.slerp((aim_at - body_center()).normalized(), minf(1.0, delta * 8.0)).normalized()
			v *= 0.25
			_plane_t -= delta
			if _plane_t <= 0.0:
				_plane_state = 2
				_plane_dir = (aim_at - body_center()).normalized()
				_charge_left = body_center().distance_to(aim_at) + 170.0
				_hit_this_pass = false
				lunge = 1.0
				Audio.play("plane_dive")
		2:
			v *= dive_mult
			_charge_left -= v * delta
			_contact_hit()
			if _charge_left <= 0.0:
				_plane_state = 0
				_plane_t = float(plane[0]) * randf_range(0.8, 1.2)
	position += _plane_dir * v * delta + _knockback * delta
	move_speed = v
	if absf(_plane_dir.x) > 0.05:
		facing = signf(_plane_dir.x)


## Riders and planes hurt the Doodle once per pass if they run into it.
func _contact_hit() -> void:
	if not _hit_this_pass and body_center().distance_to(battlefield.ring.position) <= battlefield.player_body_radius() + body_width() + 6.0:
		_hit_this_pass = true
		battlefield.enemy_attacks(self)
		battlefield.shake(4.0)


## True while it shows a red "!" warning before a big hit (the Rider rearing, the Plane aiming).
func telegraphing() -> bool:
	return _charge_state == 1 or _plane_state == 1


## The Machine: draws its next part (a Machine Part next to it). If the part is still there when
## the time's up it snaps on (legs: faster, arms: more shots, cannon: harder, quicker hits). If
## the Doodle breaks it first, the Machine starts that part again, half as fast again.
func _build(delta: float) -> void:
	if built.size() >= builds.size():
		return
	var kind := String(builds[built.size()])
	if _part == null:
		_build_left = build_time * _build_slow
		_part = battlefield.spawn_part(self, kind)
		return
	if not is_instance_valid(_part) or _part.dying:
		_part = null
		_build_slow *= 1.5
		battlefield.spawn_combo_text(body_center() + Vector2(0, -height * 0.8), "BROKEN!", Ink.HIT)
		GameState.announce("The Machine's %s broke! It starts again, slower." % kind, {"kind": "machine", "part": kind, "broke": true})
		return
	_build_left -= delta
	_part.part_progress = 1.0 - _build_left / (build_time * _build_slow)
	if _build_left <= 0.0:
		battlefield.enemies.erase(_part)
		_part.queue_free()
		_part = null
		built.append(kind)
		match kind:
			"legs":
				speed *= 2.2
			"arms":
				shot_count += 2
			"cannon":
				damage *= 1.4
				attack_interval *= 0.75
		lunge = 1.0
		battlefield.shake(6.0)
		GameState.announce("The Machine attaches its %s!" % kind, {"kind": "machine", "part": kind})
		battlefield.enemies_left_changed.emit(battlefield.enemies.size())
		queue_redraw()


## The Ink Kraken: hides in its ink pool (can't be hit) while its tentacles are up. Once every
## tentacle is broken its head comes up for `surface_time` seconds, then it sinks and raises a new
## set (more of them after each phase).
func _kraken(delta: float) -> void:
	if not _kraken_started:
		_kraken_started = true
		phased = true
		battlefield.raise_tentacles(self, tentacles)
		return
	if phased:
		if battlefield.tentacles_left() == 0:
			phased = false
			_surface_left = surface_time
			_attack_timer = 0.6
			battlefield.shake(8.0)
			battlefield.spawn_splat(body_center(), Color(ink_color, 0.5), height * 0.4)
			GameState.announce("The Ink Kraken comes up! Hit it now!", {"kind": "kraken", "up": true})
			queue_redraw()
	else:
		_surface_left -= delta
		if _surface_left <= 0.0:
			phased = true
			_windup_left = -1.0
			GameState.announce("The Ink Kraken sinks back into the ink...", {"kind": "kraken", "up": false})
			battlefield.raise_tentacles(self, tentacles)
			queue_redraw()


## Echo: walks the Doodle's own path, `echo_delay` seconds behind it, and hits it if it catches
## up (it only does when the Doodle stands still or doubles back).
func _echo_move(delta: float) -> void:
	var goal := battlefield.echo_point(echo_delay) + (position - body_center())
	var to_goal := goal - position
	var step := speed * _speed_mult() * battlefield.slow_at(position) * (0.3 if reveal < 1.0 else 1.0) * delta
	_knockback = _knockback.move_toward(Vector2.ZERO, 700.0 * delta)
	position += to_goal.limit_length(step * 1.4) + _knockback * delta
	move_speed = minf(to_goal.length() / maxf(delta, 0.001), speed * 1.4)
	if absf(to_goal.x) > 1.5:
		facing = signf(to_goal.x)
	var dist := body_center().distance_to(battlefield.ring.position)
	if dist <= battlefield.player_body_radius() + hit_radius + 8.0 and reveal >= 1.0:
		_attack_timer -= delta
		if _attack_timer <= 0.0:
			_attack_timer = attack_interval
			lunge = 1.0
			battlefield.enemy_attacks(self)


## Backwards Letter: walks to the Doodle's mirror image across the middle of the page (at least
## `keep_range` away from it) and throws letters from there.
func _mirror_move(delta: float) -> void:
	var r := battlefield.play_rect.grow(-50.0)
	var me := battlefield.ring.position
	var spot := Vector2(2.0 * r.get_center().x - me.x, me.y)
	if absf(spot.x - me.x) < keep_range:
		var side := signf(spot.x - me.x) if absf(spot.x - me.x) > 1.0 else (1.0 if figure_seed % 2 == 0 else -1.0)
		spot.x = me.x + side * keep_range
		if not r.has_point(spot):
			spot.x = me.x - side * keep_range
	spot = spot.clamp(r.position, r.end) + (position - body_center())
	var to_spot := spot - position
	var step := speed * _speed_mult() * battlefield.slow_at(position) * (0.3 if reveal < 1.0 else 1.0) * delta
	_knockback = _knockback.move_toward(Vector2.ZERO, 700.0 * delta)
	position += to_spot.limit_length(step) + battlefield.separation(self) * delta + _knockback * delta
	move_speed = speed if to_spot.length() > 6.0 else move_toward(move_speed, 0.0, 300.0 * delta)
	var look := me - body_center()
	if absf(look.x) > 2.0:
		facing = -signf(look.x) # It faces the wrong way, of course.
	if to_spot.length() < 70.0 and reveal >= 1.0:
		_attack_timer -= delta
		if _attack_timer <= 0.0:
			_attack_timer = attack_interval
			lunge = 1.0
			battlefield.enemy_attacks(self)


## The Mirror: the weapon types in the Doodle's ring right now (at least 3, at most 8), plus one
## more for each phase it has passed.
func copied_ring() -> Array[String]:
	var out: Array[String] = []
	for w: Dictionary in GameState.equipped:
		if not w.is_empty() and out.size() < 8:
			out.append(String(w["type"]))
	if out.is_empty():
		out.append_array(["sword", "bow", "staff"])
	var n := out.size()
	while out.size() < 3:
		out.append(out[out.size() % n])
	for k in phase:
		out.append(out[k % n])
	return out


## Sea Serpent: swims under the paper (can't be hit) toward the Doodle, then comes up beside it for
## a couple of seconds and fights normally. Returns true while it's under.
func _serpent(delta: float) -> bool:
	_dive_t += delta
	var under := float(dive[0])
	var was := phased
	phased = fmod(_dive_t, under + float(dive[1])) < under
	if phased != was:
		battlefield.spawn_splat(position + Vector2(0, -height * 0.2), Color(ink_color, 0.35), height * 0.3)
		_windup_left = -1.0
		queue_redraw()
	if not phased:
		return false
	var to_player := battlefield.ring.position - body_center()
	var dist := to_player.length()
	var stop := battlefield.player_body_radius() + hit_radius + 10.0
	if dist > stop:
		position += to_player / dist * minf(speed * 2.0 * _speed_mult() * delta, dist - stop)
		facing = signf(to_player.x) if absf(to_player.x) > 1.0 else facing
	move_speed = speed * 2.0
	return true


## Parrot: grabs a few kills' worth of shavings (never more than you have).
func _steal() -> void:
	var worth := SaveFile.count(shavings * steal * GameState.shavings_mult * float(Balance.section("economy").get("shavings_scale", 1.0)))
	var amount := mini(GameState.shavings, maxi(1, worth))
	if amount <= 0 or not GameState.spend(amount):
		return
	stolen = amount
	battlefield.spawn_combo_text(body_center() + Vector2(0, -height * 0.6), "-%d!" % amount, Ink.HIT)
	Audio.play("page")


## Parrot with shavings: flies straight off the nearest edge. If it gets away, they're gone.
func _flee(delta: float) -> void:
	var away := body_center() - battlefield.ring.position
	if away.length() < 1.0:
		away = Vector2.RIGHT
	position += away.normalized() * speed * 1.2 * _speed_mult() * delta + _knockback * delta
	_knockback = _knockback.move_toward(Vector2.ZERO, 700.0 * delta)
	move_speed = speed
	facing = signf(away.x) if absf(away.x) > 1.0 else facing
	if not battlefield.play_rect.grow(60.0).has_point(position):
		GameState.announce("The Parrot got away with %d shavings!" % stolen, {"kind": "parrot", "amount": stolen})
		stolen = 0
		die(false)


## Folded Note: vanishes in a puff and is redrawn further along toward the Doodle.
func _blink(dir: Vector2, distance: float) -> void:
	_blink_timer = blink_interval
	if distance < 20.0:
		return
	battlefield.spawn_splat(position + Vector2(0, -height * 0.4), Color(ink_color, 0.5), height * 0.18)
	position += dir * distance
	reveal = 0.35 # Quickly drawn back in at the new spot.
	Audio.play("page")


## The Compass digs in: it only hurts if the Doodle is still inside the marked circle.
func _compass_strike() -> void:
	battlefield.spawn_splat(aim_at, Color(ink_color, 0.5), slam_radius * 0.35)
	battlefield.shake(6.0)
	Audio.play("blast")
	if battlefield.ring.position.distance_to(aim_at) <= slam_radius:
		battlefield.hurt_player(damage, type_id)
	else:
		Audio.play("dodge")
		Sketchbook.bump("dodges")


## The Duelist's slash lands only if the Doodle is still in reach.
func _strike(in_reach: bool) -> void:
	var dir := (battlefield.ring.position - body_center()).normalized()
	battlefield.spawn_slash(body_center() + dir * height * 0.3, dir, height * 0.9, 0.7, ink_color)
	if in_reach:
		battlefield.enemy_attacks(self)
	else:
		Audio.play("sword")
		Audio.play("dodge")
		Sketchbook.bump("dodges")


func _draw() -> void:
	if _rage > 0.0 and not dying:
		Ink.glow_dot(self, body_center() - position, height * (0.6 + 0.3 * (1.0 - _rage)), Ink.HIT, _rage)
	if inked and not dying and reveal > 0.0:
		# The stain it soaked through in.
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.45))
		Ink.disc(self, Vector2.ZERO, height * 0.42, Color(0.3, 0.3, 0.38, 0.1 * minf(reveal, 1.0)))
		Ink.disc(self, Vector2(height * 0.12, height * 0.05), height * 0.24, Color(0.3, 0.3, 0.38, 0.1 * minf(reveal, 1.0)))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if elite and not dying and reveal > 0.0:
		# A golden halo marks an Elite.
		var pulse := 0.6 + 0.2 * sin(_time * 4.0)
		Ink.glow_dot(self, body_center() - position, height * 0.55, Color("f2c230"), pulse * reveal)
	if body == "echo":
		_draw_echo_path()
		super()
	elif body == "":
		super()
	else:
		_draw_body()
	if not dying and reveal >= 1.0 and not portrait:
		_draw_statuses()
	if stuck > 0.0 and frozen <= 0.0 and not dying and not held:
		# The sticky note slapped across its middle.
		draw_set_transform(Vector2(0, -height * 0.55), 0.2, Vector2.ONE)
		var r := Rect2(Vector2(-height * 0.22, -height * 0.18), Vector2(height * 0.44, height * 0.36))
		draw_rect(r, Color("#fff3a6", minf(1.0, stuck * 2.0)))
		draw_rect(Rect2(r.position + Vector2(r.size.x * 0.3, -3), Vector2(r.size.x * 0.4, 7)), Color(1, 1, 1, 0.6 * minf(1.0, stuck * 2.0)))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if armor_hits > 0 and not dying and body not in ["window", "chat", "score"]:
		# The sticky notes stuck over its body, one per hit it can still shrug off.
		for i in armor_hits:
			draw_set_transform(Vector2(facing * height * 0.03 * i, -height * (0.5 - 0.12 * i)), -0.15 + 0.3 * i, Vector2.ONE)
			var r := Rect2(Vector2(-height * 0.2, -height * 0.16), Vector2(height * 0.4, height * 0.32))
			draw_rect(r, Color("#ffe873", 0.92 * reveal))
			draw_rect(r, Color(ink_color.darkened(0.3), 0.6 * reveal), false, 1.5)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if not dying and reveal >= 1.0:
		_draw_gear()
		if telegraphing() and not portrait:
			_draw_telegraph()
	if show_hitboxes:
		# Debug: the capsule weapons actually test against, in local coordinates.
		var seg := body_segment()
		var w := body_width()
		draw_line(seg[0] - position, seg[1] - position, Color(1, 0, 1, 0.25), w * 2.0)
		Ink.disc(self, seg[0] - position, w, Color(1, 0, 1, 0.25))
		Ink.disc(self, seg[1] - position, w, Color(1, 0, 1, 0.25))
	if elite and not dying and reveal >= 1.0:
		# A little gold crown on top.
		var top := body_center() - position + Vector2(0, -height * (0.62 if body == "" else 0.45))
		var cw := height * 0.14
		var crown := PackedVector2Array([top + Vector2(-cw, 0), top + Vector2(-cw, -cw * 0.9), top + Vector2(-cw * 0.4, -cw * 0.4),
			top + Vector2(0, -cw * 1.1), top + Vector2(cw * 0.4, -cw * 0.4), top + Vector2(cw, -cw * 0.9), top + Vector2(cw, 0)])
		_fill_poly(crown, Color("f2c230"))
		Ink.line(self, crown + PackedVector2Array([crown[0]]), Ink.PLAYER, 1.6)
	if (is_special or elite) and not dying and reveal >= 1.0 and not portrait:
		var bar := Rect2(-height * 0.4, -height * 1.32, height * 0.8, 9)
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(hp / max_hp, 0.0, 1.0), bar.size.y)), Color(ink_color, 0.6))
		draw_rect(bar, Ink.PLAYER, false, 2.0)
		for i in phases.size():
			# A notch on the bar for each phase still to come.
			if i >= phase:
				var x := bar.position.x + bar.size.x * float(phases[i].get("at", 0.0))
				draw_line(Vector2(x, bar.position.y - 5), Vector2(x, bar.end.y + 5), Ink.HIT, 3.0)
	if phase > 0 and not dying and not portrait:
		# Angry marks by its head, one more for each phase.
		var head := body_center() - position + Vector2(height * 0.3 * facing, -height * 0.72)
		var r := maxf(9.0, height * 0.09)
		for k in phase:
			var c := head + Vector2(facing * k * r * 2.6, k * r * 0.6)
			for q in 4:
				# A cartoon anger mark: four little curved strokes around a point.
				var d := Vector2.from_angle(q * PI * 0.5 + 0.785)
				var side := d.orthogonal() * r * 0.45
				Ink.line(self, PackedVector2Array([c + d * r * 0.35 + side, c + d * r * 0.55, c + d * r * 0.35 - side]), Color(Ink.HIT, 0.95), 3.0)


## Little crayon marks for each status: flames, frost ticks, an ice block, green drips, smudges.
func _draw_statuses() -> void:
	var t := Time.get_ticks_msec() / 1000.0
	var s := Ink.boil_seed(figure_seed + 40)
	if burn_time > 0.0:
		var col := Color(String(Balance.element("fire")["color"]))
		for k in 3:
			var x := (k - 1) * height * 0.12
			var base := Vector2(x, -height * 1.02)
			var h := height * (0.16 + 0.06 * sin(t * 12.0 + k * 2.0))
			var flame := PackedVector2Array([base + Vector2(-4, 0), base + Vector2(sin(t * 9.0 + k) * 3.0, -h), base + Vector2(4, 0)])
			_fill_poly(flame, Color(col, 0.75))
			Ink.stroke(self, flame, col.darkened(0.3), 1.6, s + k, 0.3)
	if chill > 0 and frozen <= 0.0:
		var col := Color(String(Balance.element("frost")["color"]))
		for k in chill:
			var a := TAU * k / 5.0 + 0.4
			var c := Vector2(0, -height * 0.55) + Vector2.from_angle(a) * height * 0.32
			Ink.stroke(self, PackedVector2Array([c - Vector2(4, 0), c + Vector2(4, 0)]), col.darkened(0.2), 2.0, s + 10 + k, 0.2)
			Ink.stroke(self, PackedVector2Array([c - Vector2(0, 4), c + Vector2(0, 4)]), col.darkened(0.2), 2.0, s + 20 + k, 0.2)
	if chalked > 0.0:
		# Chalk dust from the Chalk Ghost: pale puffs drifting slowly off it.
		for k in 4:
			var y := fmod(t * 8.0 + k * 9.0, height * 0.5)
			var c := Vector2((k - 1.5) * height * 0.14, -height * 0.35 - y)
			Ink.disc(self, c, 3.0, Color(1, 1, 1, 0.75 * minf(1.0, chalked) * (1.0 - y / (height * 0.5))))
			Ink.circle(self, c, 3.0, Color(Ink.PLAYER, 0.25 * minf(1.0, chalked)), 1.0, s + 50 + k, 0.2)
	if frozen > 0.0:
		var col := Color(String(Balance.element("frost")["color"]))
		var r := Rect2(-height * 0.3, -height * 1.15, height * 0.6, height * 1.15)
		draw_rect(r, Color(col, 0.35))
		Ink.stroke(self, PackedVector2Array([r.position, r.position + Vector2(r.size.x, 0), r.end, r.position + Vector2(0, r.size.y), r.position]), Color(col.darkened(0.3), 0.9), 2.2, s + 30, 1.0)
		Ink.stroke(self, PackedVector2Array([r.position + Vector2(6, 10), r.position + Vector2(16, 0)]), Color(1, 1, 1, 0.8), 2.0, s + 31, 0.3)
	if poison > 0:
		var col := Color(String(Balance.element("ink")["color"]))
		for k in mini(poison, 4):
			var x := (k - 1.5) * height * 0.1
			var y := fmod(t * 30.0 + k * 13.0, height * 0.35)
			Ink.disc(self, Vector2(x, -height * 0.45 + y), 2.6, Color(col, 0.85 * (1.0 - y / (height * 0.35))))
	if shred > 0:
		var col := Color(String(Balance.element("graphite")["color"]))
		for k in shred:
			var y := -height * (0.35 + 0.1 * k)
			Ink.stroke(self, PackedVector2Array([Vector2(-height * 0.2, y), Vector2(height * 0.2, y - 6)]), Color(col, 0.6), 3.0, s + 50 + k, 0.5)


## Draws the Duelist's sword or the shield-bearer's shield in red ink.
## The non-stick-figure Scribbles, drawn in ink like everything else. Local space: the
## node's origin is at the feet / wheels.
func _draw_body() -> void:
	if reveal <= 0.0:
		return
	var col := ink_color.lerp(Ink.HIT, hit_flash * 0.8)
	col.a *= (1.0 - smoothstep(0.45, 1.0, death)) * clampf(reveal * 1.5, 0.0, 1.0)
	var s := Ink.boil_seed(figure_seed)
	var w := line_width
	var t := _time
	var grow := 0.6 + 0.4 * clampf(reveal, 0.0, 1.0)
	# Shadow on the ground (smaller and fainter under a flier).
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.32))
	var shadow_r := height * (0.16 if flier else (0.5 if body in ["car", "horse", "rider"] else 0.3))
	Ink.disc(self, Vector2.ZERO, shadow_r, Color(0.2, 0.2, 0.3, 0.12 * col.a))
	var sx := 1.0 + 0.14 * hit_flash
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(facing * sx * grow, grow / sx))
	var h := height
	match body:
		"paper":
			# A sheet of notebook paper flapping through the air.
			var y := -h * 0.85 + sin(t * 3.0 + figure_seed) * h * 0.06
			var flap := sin(t * 9.0 + figure_seed) * 0.35
			var hw := h * 0.28
			var hh := h * 0.34
			var tilt := sin(t * 2.0) * 0.25 + lunge * 0.4
			var pts := PackedVector2Array([Vector2(-hw, -hh + hw * flap), Vector2(hw, -hh - hw * flap), Vector2(hw * 0.9, hh), Vector2(-hw * 0.9, hh)])
			for i in pts.size():
				pts[i] = pts[i].rotated(tilt) + Vector2(0, y)
			_fill_poly(pts, Color(1, 1, 0.97, 0.95 * col.a))
			Ink.stroke(self, pts + PackedVector2Array([pts[0]]), col, w, s, 0.5)
			for k in 3:
				var ly := -hh * 0.35 + k * hh * 0.4
				var a := (Vector2(-hw * 0.7, ly)).rotated(tilt) + Vector2(0, y)
				var b := (Vector2(hw * 0.7, ly)).rotated(tilt) + Vector2(0, y)
				draw_line(a, b, Color(0.55, 0.7, 0.9, 0.7 * col.a), 1.2)
			var eye := Vector2(hw * 0.25, -hh * 0.45).rotated(tilt) + Vector2(0, y)
			Ink.scribble_fill(self, eye, h * 0.06, col, 1.4, s + 3)
			Ink.scribble_fill(self, eye + Vector2(-hw * 0.55, 0).rotated(tilt), h * 0.06, col, 1.4, s + 4)
		"car":
			# A scribbled little car with a Scribble at the wheel.
			var bounce := absf(sin(_walk_phase * 2.0)) * h * 0.03
			var base := -h * 0.16 - bounce
			var shell := PackedVector2Array([Vector2(-h * 0.62, base), Vector2(h * 0.62, base), Vector2(h * 0.62, base - h * 0.24),
				Vector2(h * 0.3, base - h * 0.28), Vector2(h * 0.14, base - h * 0.52), Vector2(-h * 0.34, base - h * 0.52),
				Vector2(-h * 0.48, base - h * 0.26), Vector2(-h * 0.62, base - h * 0.24), Vector2(-h * 0.62, base)])
			_fill_poly(shell, Color(col, 0.35 * col.a))
			Ink.stroke(self, shell, col, w, s, 0.6)
			# The driver's scribbly head in the window.
			var head := Vector2(-h * 0.08, base - h * 0.38)
			Ink.circle(self, head, h * 0.09, col.darkened(0.3), w * 0.8, s + 5, 0.6)
			Ink.scribble_fill(self, head, h * 0.06, col.darkened(0.3), 1.4, s + 6)
			for k in 2:
				var c := Vector2((-0.36 + 0.72 * k) * h, -h * 0.13)
				Ink.disc(self, c, h * 0.13, Color(0.15, 0.15, 0.2, col.a))
				var spin := _walk_phase * 1.5
				draw_line(c + Vector2.from_angle(spin) * h * 0.09, c - Vector2.from_angle(spin) * h * 0.09, Color(0.85, 0.85, 0.85, col.a), 2.0)
			# Speed lines behind it.
			if move_speed > 60.0:
				for k in 3:
					var yy := base - h * (0.08 + 0.14 * k)
					draw_line(Vector2(-h * 0.75, yy), Vector2(-h * (0.95 + 0.1 * k), yy), Color(col, 0.4 * col.a), 2.0)
		"horse", "rider":
			# A scribble horse: a long body, a neck up to the head, four trotting legs and a tail.
			# Rearing up on its hind legs before a charge; leaning in, with dust, while charging.
			var rear := 0.0
			if _charge_state == 1:
				rear = 0.45 + 0.06 * sin(t * 22.0)
			elif _charge_state == 2:
				rear = -0.1
			if rear != 0.0:
				var pivot := Vector2(-h * 0.32, 0)
				draw_set_transform_matrix(Transform2D(0.0, Vector2(facing * sx * grow, grow / sx), 0.0, Vector2.ZERO) * Transform2D(-rear, pivot) * Transform2D(0.0, -pivot))
			if _charge_state == 2:
				for k in 3:
					var puff := Vector2(-h * (0.55 + 0.2 * k), -h * 0.04 - k * 3.0)
					Ink.circle(self, puff, h * (0.06 + 0.03 * k) * (1.0 + 0.3 * sin(t * 18.0 + k)), Color(col, 0.35 * col.a), 1.6, s + 30 + k, 1.2)
				for k in 3:
					var yy := -h * (0.35 + 0.12 * k)
					draw_line(Vector2(-h * 0.55, yy), Vector2(-h * (0.8 + 0.12 * k), yy), Color(col, 0.45 * col.a), 2.0)
			var gallop := _walk_phase
			var back := -h * 0.52 + sin(gallop * 2.0) * h * 0.03
			var hip := Vector2(-h * 0.32, back)
			var shoulder := Vector2(h * 0.28, back)
			Ink.stroke(self, PackedVector2Array([hip, shoulder]), col, w * 1.6, s, 0.6)
			var head := Vector2(h * 0.55, back - h * 0.3 + lunge * h * 0.1)
			Ink.stroke(self, PackedVector2Array([shoulder, shoulder + Vector2(h * 0.12, -h * 0.2), head]), col, w * 1.2, s + 1, 0.5)
			Ink.stroke(self, PackedVector2Array([head, head + Vector2(h * 0.16, h * 0.06)]), col, w * 1.6, s + 2, 0.4)
			Ink.disc(self, head + Vector2(h * 0.02, -h * 0.04), maxf(1.6, w * 0.5), Color(Ink.PLAYER, col.a))
			for k in 4:
				var root := hip if k < 2 else shoulder
				var ph := gallop + k * PI * 0.5
				var foot := root + Vector2(sin(ph) * h * 0.14, h * 0.5 + back * 0)
				foot.y = -absf(cos(ph)) * h * 0.05
				var knee := (root + foot) * 0.5 + Vector2(cos(ph) * h * 0.05, 0)
				Ink.stroke(self, PackedVector2Array([root, knee, foot]), col, w, s + 3 + k, 0.4)
			var tail := PackedVector2Array([hip, hip + Vector2(-h * 0.14, h * 0.05 + sin(t * 8.0) * h * 0.04), hip + Vector2(-h * 0.22, h * 0.18)])
			Ink.stroke(self, tail, col, w, s + 8, 0.8)
			if body == "rider" and not dying:
				# A Scribble on its back, holding the reins (it falls off when the horse is beaten).
				var seat := Vector2(-h * 0.02, back - h * 0.04)
				var neck := seat + Vector2(h * 0.04, -h * 0.34)
				var rider_col := Color(String(Balance.enemy(type_id).get("rider_color", "#b83a3a")))
				rider_col.a = col.a
				Ink.stroke(self, PackedVector2Array([seat, neck]), rider_col, w, s + 9, 0.5)
				Ink.circle(self, neck + Vector2(0, -h * 0.1), h * 0.1, rider_col, w, s + 10, 0.6)
				Ink.scribble_fill(self, neck + Vector2(0, -h * 0.1), h * 0.07, rider_col, 1.4, s + 11)
				Ink.stroke(self, PackedVector2Array([neck + Vector2(0, h * 0.08), head + Vector2(-h * 0.05, h * 0.02)]), rider_col, w * 0.8, s + 12, 0.4)
				Ink.stroke(self, PackedVector2Array([seat, seat + Vector2(h * 0.06, h * 0.2)]), rider_col, w, s + 13, 0.4)
		"blob":
			# A wobbly round blob of scribble that splits when it pops.
			var r := h * 0.42
			var squash := 1.0 + sin(t * 5.0 + figure_seed) * 0.06 + lunge * 0.15
			var c := Vector2(0, -r / squash)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2(facing * sx * grow * squash, grow / sx / squash))
			Ink.disc(self, c, r, Color(col, 0.3 * col.a))
			Ink.circle(self, c, r, col, w, s, 2.0)
			Ink.scribble_fill(self, c + Vector2(-r * 0.1, r * 0.15), r * 0.55, Color(col, 0.5 * col.a), maxf(1.2, w * 0.4), s + 1)
			Ink.disc(self, c + Vector2(r * 0.3, -r * 0.25), maxf(2.0, r * 0.12), Color(1, 1, 1, col.a))
			Ink.disc(self, c + Vector2(r * 0.32, -r * 0.24), maxf(1.2, r * 0.06), Color(Ink.PLAYER, col.a))
			Ink.disc(self, c + Vector2(-r * 0.05, -r * 0.25), maxf(2.0, r * 0.12), Color(1, 1, 1, col.a))
			Ink.disc(self, c + Vector2(-r * 0.03, -r * 0.24), maxf(1.2, r * 0.06), Color(Ink.PLAYER, col.a))
		"ink_slime":
			_draw_ink_slime(col, w, s, t, sx, grow)
		"plane":
			_draw_plane(col, w, s, t, grow)
		"window":
			_draw_window(col, w, s, t)
		"bug":
			_draw_bug(col, w, s, t)
		"spinner":
			_draw_spinner(col, w, s, t)
		"notification":
			_draw_notification(col, w, s, t)
		"badge":
			_draw_badge(col, w, s, t, grow)
		"typing":
			_draw_typing(col, w, s, t)
		"battery":
			_draw_battery(col, w, s, t)
		"chat":
			_draw_chat(col, w, s, t)
		"invader":
			_draw_invader(col, t)
		"pixel_slime":
			_draw_pixel_slime(col, t)
		"bouncer":
			_draw_bouncer(col, t, grow)
		"score":
			_draw_score(col, t, grow)
		"snake":
			_draw_snake(col, t, grow)
		"moth":
			_draw_moth(col, w, s, t)
		"letter":
			_draw_letter(col, w, s, t, grow)
		"sign":
			_draw_sign(col, w, s, t, grow)
		"constellation":
			_draw_constellation(col, w, t)
		"star":
			_draw_star(col, t)
		"comet":
			_draw_comet(col, t, grow)
		"satellite":
			_draw_satellite(col, w, s, t)
		"blackhole":
			_draw_blackhole(col, t, grow)
		"times":
			_draw_times(col, w, t)
		"quiz":
			_draw_quiz(col, w, t, grow)
		"dust":
			_draw_dust(col, t)
		"question":
			_draw_question(col, w, t, grow)
		"exam":
			_draw_exam(col, w, t, grow)
		"gear":
			_draw_cog(col, w, t)
		"skeleton":
			_draw_skeleton(col, w, t)
		"serpent":
			_draw_serpent(col, w, t, grow)
		"parrot":
			_draw_parrot(col, w, t, grow)
		"tentacle":
			_draw_tentacle(col, w, t, grow)
		"kraken":
			_draw_kraken(col, w, t, grow)
		"blot":
			_draw_blot(col, w, t, grow)
		"backwards":
			_draw_backwards(col, w, t, grow)
		"mirror":
			_draw_mirror(col, w, t, grow)
		"note":
			_draw_note(col, w, t, grow)
		"beamed":
			_draw_beamed(col, w, t, grow)
		"forte":
			_draw_forte(col, w, t, grow)
		"metronome":
			_draw_metronome(col, w, t, grow)
		"triangle":
			_draw_triangle(col, w, t)
		"tape":
			_draw_tape(col, w, t, grow)
		"part":
			_draw_part(col, w, t, grow)
		"machine":
			_draw_machine(col, w, t, grow)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if dying:
		_draw_cross_out(s)


## Ink Slime: a glossy drop of spilt ink that oozes along in squashy hops, drips running down
## its sides and a little puddle under it. Two white eyes so it reads on any paper.
func _draw_ink_slime(col: Color, w: float, s: int, t: float, sx: float, grow: float) -> void:
	var h := height
	var hop := absf(sin(_walk_phase))
	var squash := 1.0 + (0.5 - hop) * 0.22 + lunge * 0.18
	# The ink puddle it leaves under itself.
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(facing * sx * grow * squash, 0.3 * grow))
	Ink.disc(self, Vector2(-h * 0.1, 0), h * 0.5, Color(col, 0.22 * col.a))
	Ink.disc(self, Vector2(-h * 0.5, 4.0), h * 0.08, Color(col, 0.22 * col.a))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(facing * sx * grow * squash, grow / sx / squash))
	var r := h * 0.4
	var lift := hop * h * 0.08
	var pts := PackedVector2Array()
	for i in 19:
		var a := PI + PI * i / 18.0 # Left side over the top to the right side.
		var wob := 1.0 + 0.06 * sin(a * 3.0 + t * 5.0 + figure_seed)
		var p := Vector2(cos(a) * r * 1.1, sin(a) * r * 1.1 * wob) + Vector2(0, -lift)
		if i == 9:
			p.y -= r * 0.35 # The drop's little peak, swaying.
			p.x += sin(t * 4.0) * r * 0.12
		pts.append(p)
	pts.append(Vector2(r * 1.05, -lift * 0.3))
	pts.append(Vector2(-r * 1.05, -lift * 0.3))
	_fill_poly(pts, Color(col, 0.88 * col.a))
	# A dark outline on day paper, a pale one at night so the ink still reads.
	Ink.stroke(self, pts + PackedVector2Array([pts[0]]), col.lightened(0.55) if Ink.night else col.darkened(0.4), w, s, 0.8)
	# A shine on top.
	Ink.stroke(self, PackedVector2Array([Vector2(-r * 0.55, -r * 0.55 - lift), Vector2(-r * 0.3, -r * 0.8 - lift)]), Color(1, 1, 1, 0.55 * col.a), maxf(2.0, w * 0.9), s + 1, 0.2)
	# Drips sliding down its sides.
	for k in 2:
		var side := -1.0 if k == 0 else 1.0
		var f := fmod(t * 0.7 + k * 0.5 + figure_seed * 0.1, 1.0)
		var d := Vector2(side * r * (0.85 + 0.15 * f), -r * 0.55 * (1.0 - f) - lift * (1.0 - f))
		Ink.disc(self, d, maxf(1.8, r * 0.1 * (1.0 - f * 0.4)), Color(col, col.a))
	# Eyes.
	for k in 2:
		var e := Vector2((0.05 + 0.36 * k) * r, -r * 0.42 - lift)
		Ink.disc(self, e, maxf(2.4, r * 0.16), Color(1, 1, 1, col.a))
		Ink.disc(self, e + Vector2(r * 0.04, r * 0.02), maxf(1.4, r * 0.08), Color(Ink.PLAYER, col.a))


## Paper Plane: a folded plane seen from the side, nose first, wobbling as it glides. It shakes
## while it aims and leaves speed lines on a dive.
func _draw_plane(col: Color, w: float, s: int, t: float, grow: float) -> void:
	var h := height
	var c := body_center() - position + Vector2(0, sin(t * 3.0 + figure_seed) * h * 0.04)
	var ang := atan2(_plane_dir.y, absf(_plane_dir.x)) * 0.8
	if _plane_state == 1:
		c += Vector2(randf_range(-1.5, 1.5), randf_range(-1.5, 1.5))
	draw_set_transform(c, ang * facing, Vector2(facing * grow, grow) * 1.25)
	var flap := sin(t * 7.0 + figure_seed) * h * 0.04
	var nose := Vector2(h * 0.55, 0)
	var tail_top := Vector2(-h * 0.5, -h * 0.3 + flap)
	var tail_mid := Vector2(-h * 0.4, -h * 0.04)
	var keel := Vector2(-h * 0.38, h * 0.2)
	var wing := PackedVector2Array([nose, tail_top, tail_mid])
	var body_pts := PackedVector2Array([nose, tail_mid, keel])
	_fill_poly(body_pts, Color(0.86, 0.88, 0.92, 0.95 * col.a))
	_fill_poly(wing, Color(1, 1, 0.97, 0.97 * col.a))
	for k in 2:
		# Notebook lines on the wing.
		var y := -h * (0.1 + 0.08 * k) + flap * 0.5
		draw_line(Vector2(-h * (0.36 - 0.05 * k), y), Vector2(h * (0.1 - 0.14 * k), y * 0.5), Color(0.55, 0.7, 0.9, 0.8 * col.a), 1.2)
	Ink.stroke(self, PackedVector2Array([nose, tail_top, tail_mid, nose]), col, w, s, 0.5)
	Ink.stroke(self, PackedVector2Array([tail_mid, keel, nose]), col, w, s + 1, 0.5)
	# The Scribble face near the nose.
	Ink.scribble_fill(self, Vector2(h * 0.18, h * 0.02), h * 0.045, col, 1.3, s + 2)
	if _plane_state == 1:
		Ink.stroke(self, PackedVector2Array([Vector2(h * 0.1, -h * 0.06), Vector2(h * 0.24, -h * 0.02)]), col, 2.0, s + 3, 0.2)
	if _plane_state == 2:
		for k in 3:
			var y := -h * 0.08 + k * h * 0.09
			draw_line(Vector2(-h * 0.5, y), Vector2(-h * (0.75 + 0.12 * k), y), Color(col, 0.5 * col.a), 2.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Pop-up Window / The Frozen Window: a floating program window with a title bar, an X button
## and a cross little face. The boss shows a blue "crash" screen in its last phase.
func _draw_window(col: Color, w: float, s: int, t: float) -> void:
	var h := height
	var y := -h * 0.78 + sin(t * 2.2 + figure_seed) * h * 0.04 - lunge * h * 0.06
	var hw := h * 0.48
	var hh := h * 0.36
	var r := Rect2(Vector2(-hw, y - hh), Vector2(hw * 2.0, hh * 2.0))
	var crashed := not phases.is_empty() and phase >= phases.size()
	var inside := Color("2b4fc4") if crashed else Color(1, 1, 1)
	draw_rect(r, Color(inside, 0.93 * col.a))
	var bar := Rect2(r.position, Vector2(r.size.x, hh * 0.42))
	draw_rect(bar, Color(col, 0.85 * col.a))
	var outline := PackedVector2Array([r.position, r.position + Vector2(r.size.x, 0), r.end, r.position + Vector2(0, r.size.y), r.position])
	Ink.stroke(self, outline, col.darkened(0.35), w, s, 0.5)
	# The X button, top right (the drawing is mirrored to face the Doodle, so it stays on the far side).
	var bx := Rect2(Vector2(r.end.x - hh * 0.4, r.position.y + hh * 0.06), Vector2(hh * 0.3, hh * 0.3))
	draw_rect(bx, Color(Ink.HIT, 0.9 * col.a))
	draw_line(bx.position + Vector2(3, 3), bx.end - Vector2(3, 3), Color(1, 1, 1, col.a), 2.0)
	draw_line(bx.position + Vector2(bx.size.x - 3, 3), bx.position + Vector2(3, bx.size.y - 3), Color(1, 1, 1, col.a), 2.0)
	# Two "minimize" ticks on the bar, and a face in the window.
	for k in 2:
		var tx := r.end.x - hh * (0.75 + 0.35 * k)
		draw_line(Vector2(tx, bar.end.y - hh * 0.12), Vector2(tx + hh * 0.2, bar.end.y - hh * 0.12), Color(1, 1, 1, 0.8 * col.a), 2.0)
	var face := Vector2(0, y + hh * 0.2)
	var ink := Color(1, 1, 1, col.a) if crashed else col.darkened(0.4)
	var e := h * 0.05
	for k in 2:
		var ex := face + Vector2((k - 0.5) * hw * 0.6, -hh * 0.15)
		if crashed:
			Ink.disc(self, ex, e * 0.7, ink)
		else:
			# Angry slanted brows over dot eyes.
			Ink.disc(self, ex, e * 0.6, ink)
			var slope := Vector2(e * 1.4, e * (0.7 if k == 0 else -0.7))
			Ink.stroke(self, PackedVector2Array([ex + Vector2(-e * 1.4, -e * 1.6) * Vector2(1, 1), ex + slope + Vector2(0, -e * 1.6)]), ink, 2.2, s + 6 + k, 0.2)
	var mouth := PackedVector2Array()
	for k in 7:
		var u := k / 6.0
		var my := face.y + hh * 0.38 + (sin(u * PI) * hh * 0.18 if crashed else sin(u * PI * 3.0 + t * 6.0) * hh * 0.05)
		mouth.append(Vector2(lerpf(-hw * 0.35, hw * 0.35, u), my))
	if crashed:
		# A sad crash mouth: curving down.
		for k in mouth.size():
			mouth[k].y = face.y + hh * 0.5 - sin(k / 6.0 * PI) * hh * 0.18
	Ink.stroke(self, mouth, ink, 2.4, s + 9, 0.3)
	if armor_hits > 0:
		# Not Responding: frosted panes over the window, one per hit it can still shrug off.
		for i in armor_hits:
			var pane := Rect2(Vector2(-hw + i * hw * 2.0 / armor_hits, bar.end.y), Vector2(hw * 2.0 / armor_hits, r.end.y - bar.end.y))
			draw_rect(pane.grow(-3), Color(0.75, 0.9, 1.0, 0.55 * col.a))
			draw_line(pane.position + Vector2(6, 8), pane.position + Vector2(pane.size.x * 0.45, pane.size.y * 0.4), Color(1, 1, 1, 0.8 * col.a), 2.0)


## A filled rounded rectangle (phone-world shapes are soft and round).
func _round_rect(box: Rect2, radius: float, color: Color) -> void:
	radius = minf(radius, minf(box.size.x, box.size.y) * 0.5)
	draw_rect(Rect2(box.position + Vector2(radius, 0), Vector2(box.size.x - radius * 2.0, box.size.y)), color)
	draw_rect(Rect2(box.position + Vector2(0, radius), Vector2(box.size.x, box.size.y - radius * 2.0)), color)
	for c in [box.position + Vector2(radius, radius), Vector2(box.end.x - radius, box.position.y + radius),
			box.end - Vector2(radius, radius), Vector2(box.position.x + radius, box.end.y - radius)]:
		Ink.disc(self, c, radius, color)


## The outline of a rounded rectangle, as points for `Ink.stroke`.
func _round_rect_points(box: Rect2, radius: float) -> PackedVector2Array:
	radius = minf(radius, minf(box.size.x, box.size.y) * 0.5)
	var pts := PackedVector2Array()
	var corners := [box.end - Vector2(radius, radius), Vector2(box.position.x + radius, box.end.y - radius),
		box.position + Vector2(radius, radius), Vector2(box.end.x - radius, box.position.y + radius)]
	for k in 4:
		for q in 5:
			pts.append(corners[k] + Vector2.from_angle(k * PI * 0.5 + q * PI / 8.0) * radius)
	pts.append(pts[0])
	return pts


## Notification: a banner with an app icon and two lines of text that drops in from the top of
## the screen. The app icon is its angry little face.
func _draw_notification(col: Color, w: float, s: int, t: float) -> void:
	var h := height
	var drop := (1.0 - clampf(reveal, 0.0, 1.0)) * h * 2.2 # Falls in as it is drawn.
	var y := -h * 0.75 - drop + sin(t * 2.6 + figure_seed) * h * 0.04 - lunge * h * 0.08
	var box := Rect2(Vector2(-h * 0.55, y - h * 0.22), Vector2(h * 1.1, h * 0.44))
	_round_rect(Rect2(box.position + Vector2(2, 4), box.size), h * 0.12, Color(0, 0, 0, 0.1 * col.a))
	_round_rect(box, h * 0.12, Color(1, 1, 1, 0.95 * col.a))
	Ink.stroke(self, _round_rect_points(box, h * 0.12), Color(col.darkened(0.3), col.a), w * 0.8, s, 0.4)
	var icon := Rect2(box.position + Vector2(h * 0.06, h * 0.07), Vector2(h * 0.3, h * 0.3))
	_round_rect(icon, h * 0.08, col)
	var ic := icon.get_center()
	for k in 2:
		var ex := ic + Vector2((k - 0.5) * h * 0.12, -h * 0.02)
		Ink.disc(self, ex, h * 0.03, Color(1, 1, 1, col.a))
		draw_line(ex + Vector2(-h * 0.04, -h * (0.07 if k == 0 else 0.05)), ex + Vector2(h * 0.04, -h * (0.05 if k == 0 else 0.07)), Color(1, 1, 1, col.a), 1.8)
	draw_line(ic + Vector2(-h * 0.06, h * 0.08), ic + Vector2(h * 0.06, h * 0.08), Color(1, 1, 1, col.a), 1.8)
	var ink := Color(Ink.PLAYER, 0.55 * col.a)
	draw_line(Vector2(icon.end.x + h * 0.06, y - h * 0.07), Vector2(box.end.x - h * 0.1, y - h * 0.07), Color(Ink.PLAYER, 0.75 * col.a), maxf(2.0, h * 0.05))
	draw_line(Vector2(icon.end.x + h * 0.06, y + h * 0.08), Vector2(box.end.x - h * 0.28, y + h * 0.08), ink, maxf(1.5, h * 0.035))
	# Its own little red badge in the corner: the badges it bursts into.
	Ink.disc(self, Vector2(box.end.x - h * 0.03, box.position.y + h * 0.02), h * 0.09, Color("e23b3b", col.a))


## Badge: a little red bubble with a number in it, hurrying on short legs.
func _draw_badge(col: Color, w: float, s: int, t: float, grow: float) -> void:
	var h := height
	var c := Vector2(0, -h * 0.6 - absf(sin(_walk_phase * 2.0)) * h * 0.08)
	Ink.disc(self, c, h * 0.45, Color(col, 0.95 * col.a))
	Ink.circle(self, c, h * 0.45, Color(1, 1, 1, col.a), maxf(1.5, w), s, 0.4)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(grow, grow)) # Not mirrored, so the number reads right.
	Ink.text(self, c + Vector2(0, h * 0.2), str(1 + figure_seed % 9), int(h * 0.6), Color(1, 1, 1, col.a))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(facing * grow, grow))


## Typing Bubble: a chat bubble with an angry little face; while it winds up the "..." fills in
## one dot at a time, then the message flies.
func _draw_typing(col: Color, w: float, s: int, t: float) -> void:
	var h := height
	var y := -h * 0.75 + sin(t * 2.0 + figure_seed) * h * 0.05 - lunge * h * 0.1
	var box := Rect2(Vector2(-h * 0.42, y - h * 0.3), Vector2(h * 0.84, h * 0.6))
	var tail := PackedVector2Array([Vector2(-h * 0.2, box.end.y - 2), Vector2(-h * 0.36, box.end.y + h * 0.18), Vector2(-h * 0.02, box.end.y - 2)])
	_fill_poly(tail, col)
	_round_rect(box, h * 0.22, col)
	Ink.stroke(self, _round_rect_points(box, h * 0.22), Color(col.darkened(0.35), col.a), w * 0.8, s, 0.4)
	var white := Color(1, 1, 1, col.a)
	# Cross eyebrows over two eyes.
	for k in 2:
		var ex := Vector2((k - 0.5) * h * 0.3, y - h * 0.1)
		Ink.disc(self, ex, h * 0.035, white)
		draw_line(ex + Vector2(-h * 0.06, -h * (0.1 if k == 0 else 0.07)), ex + Vector2(h * 0.06, -h * (0.07 if k == 0 else 0.1)), white, 2.0)
	var charge := -1.0
	if _windup_left >= 0.0:
		charge = clampf(1.0 - _windup_left / maxf(windup, 0.01), 0.0, 1.0)
	for k in 3:
		var dot := Vector2((k - 1) * h * 0.15, y + h * 0.12)
		if charge >= 0.0:
			var on := charge * 3.0 > k
			Ink.disc(self, dot, h * (0.05 if on else 0.035), Color(1, 1, 1, col.a * (1.0 if on else 0.4)))
		else:
			dot.y -= maxf(0.0, sin(t * 6.0 - k * 0.9)) * h * 0.05
			Ink.disc(self, dot, h * 0.04, Color(1, 1, 1, 0.8 * col.a))


## Low Battery: an upright battery on stubby legs with a nearly empty red level and sleepy eyes.
## Its drain circle (where your weapons slow down) is drawn faintly round it.
func _draw_battery(col: Color, w: float, s: int, t: float) -> void:
	var h := height
	if not portrait and drain_radius > 0.0 and not dying:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var c0 := body_center() - position
		Ink.disc(self, c0, drain_radius, Color(Ink.HIT, 0.05 * col.a))
		var dashes := 28
		for k in dashes:
			var a0 := TAU * k / dashes + t * 0.3
			Ink.arc(self, c0, drain_radius, a0, a0 + TAU / dashes * 0.5, 4, Color(Ink.HIT, 0.35 * col.a), 2.0)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(facing, 1.0) * (0.6 + 0.4 * clampf(reveal, 0.0, 1.0)))
	var bob := absf(sin(_walk_phase)) * h * 0.04
	for k in 2:
		var hip := Vector2((k - 0.5) * h * 0.2, -h * 0.16 - bob)
		var foot := Vector2((k - 0.5) * h * 0.22 + sin(_walk_phase + k * PI) * h * 0.06, 0)
		Ink.stroke(self, PackedVector2Array([hip, foot]), col.darkened(0.4), w, s + k, 0.3)
	var box := Rect2(Vector2(-h * 0.24, -h * 0.82 - bob), Vector2(h * 0.48, h * 0.68))
	_round_rect(Rect2(Vector2(-h * 0.09, box.position.y - h * 0.07), Vector2(h * 0.18, h * 0.09)), h * 0.03, Color(col.darkened(0.3), col.a))
	_round_rect(box, h * 0.07, Color(1, 1, 1, 0.92 * col.a))
	# The charge left: a thin red sliver at the bottom that flickers.
	var level := 0.16 + 0.04 * sin(t * 5.0)
	var fill := Rect2(Vector2(box.position.x + 4, box.end.y - 4 - (box.size.y - 8) * level), Vector2(box.size.x - 8, (box.size.y - 8) * level))
	draw_rect(fill, Color(Ink.HIT, 0.85 * col.a))
	Ink.stroke(self, _round_rect_points(box, h * 0.07), Color(col.darkened(0.35), col.a), w, s + 3, 0.5)
	# Sleepy half-shut eyes and a flat mouth.
	var face := box.get_center() + Vector2(0, -h * 0.08)
	var ink := Color(col.darkened(0.5), col.a)
	for k in 2:
		var ex := face + Vector2((k - 0.5) * h * 0.2, 0)
		Ink.arc(self, ex, h * 0.05, 0.0, PI, 6, ink, 2.2)
	draw_line(face + Vector2(-h * 0.06, h * 0.12), face + Vector2(h * 0.06, h * 0.12), ink, 2.0)
	# A tiny lightning bolt with a cross through it: no charge.
	var zc := face + Vector2(0, -h * 0.2)
	Ink.stroke(self, PackedVector2Array([zc + Vector2(h * 0.03, -h * 0.06), zc + Vector2(-h * 0.02, 0), zc + Vector2(h * 0.02, 0), zc + Vector2(-h * 0.03, h * 0.06)]), Color(col, col.a), 2.0, s + 5, 0.2)


## The Group Chat: one big bubble with a face, and above it a stack of reply bubbles, one per hit
## it can still shrug off. New replies pile back on; in its last phase it's ALL CAPS and red.
func _draw_chat(col: Color, w: float, s: int, t: float) -> void:
	var h := height
	var caps := not phases.is_empty() and phase >= phases.size()
	var main_col := Color("e0524a") if caps else col
	var y := -h * 0.55 + sin(t * 1.8 + figure_seed) * h * 0.04 - lunge * h * 0.05
	var box := Rect2(Vector2(-h * 0.46, y - h * 0.26), Vector2(h * 0.92, h * 0.52))
	var tail := PackedVector2Array([Vector2(h * 0.18, box.end.y - 2), Vector2(h * 0.38, box.end.y + h * 0.2), Vector2(h * 0.0, box.end.y - 2)])
	_fill_poly(tail, Color(main_col, col.a))
	_round_rect(box, h * 0.2, Color(main_col, col.a))
	Ink.stroke(self, _round_rect_points(box, h * 0.2), Color(main_col.darkened(0.35), col.a), w * 0.7, s, 0.4)
	var white := Color(1, 1, 1, col.a)
	for k in 2:
		var ex := Vector2((k - 0.5) * h * 0.34, y - h * 0.06)
		Ink.disc(self, ex, h * 0.04, white)
		draw_line(ex + Vector2(-h * 0.07, -h * (0.1 if k == 0 else 0.06)), ex + Vector2(h * 0.07, -h * (0.06 if k == 0 else 0.1)), white, 3.0)
	var mouth := PackedVector2Array()
	for k in 7:
		var u := k / 6.0
		mouth.append(Vector2(lerpf(-h * 0.16, h * 0.16, u), y + h * 0.12 + sin(u * PI * 4.0 + t * 10.0) * h * 0.025))
	Ink.stroke(self, mouth, white, 3.0, s + 2, 0.3)
	# The reply stack: bubbles alternating left and right, the newest on top.
	var top := box.position.y
	for i in armor_hits:
		var left := i % 2 == 0
		var bw := h * (0.62 - 0.06 * (i % 3))
		var bh := h * 0.2
		var bx := -h * 0.5 if left else h * 0.5 - bw
		var b := Rect2(Vector2(bx, top - h * 0.05 - bh * (i + 1) - h * 0.04 * i), Vector2(bw, bh))
		var fillc := Color(1, 1, 1, 0.95 * col.a) if left else Color(col.lightened(0.35), 0.95 * col.a)
		_round_rect(b, bh * 0.45, fillc)
		Ink.stroke(self, _round_rect_points(b, bh * 0.45), Color(col.darkened(0.35), col.a), 2.0, s + 10 + i, 0.3)
		if caps:
			# "!!!" reads the same mirrored, so no need to undo the facing flip.
			Ink.text(self, b.get_center() + Vector2(0, bh * 0.3), "!!!", int(bh * 0.8), Color(Ink.HIT, col.a))
		else:
			for q in 2:
				var lx := b.position.x + bh * 0.4
				draw_line(Vector2(lx, b.position.y + bh * (0.35 + 0.3 * q)), Vector2(b.end.x - bh * (0.4 + 0.8 * q), b.position.y + bh * (0.35 + 0.3 * q)), Color(Ink.PLAYER, 0.5 * col.a), 2.0)


## Draws a pixel-art sprite: `rows` of strings, "#" = a square of `col`, "o" = white, "." = empty,
## centered on `center` with squares `px` wide.
func _sprite(rows: Array, center: Vector2, px: float, col: Color) -> void:
	var w := float(String(rows[0]).length())
	var origin := center - Vector2(w, rows.size()) * px * 0.5
	for y in rows.size():
		var row := String(rows[y])
		for x in row.length():
			var ch := row[x]
			if ch == ".":
				continue
			var c := col if ch == "#" else (Color(1, 1, 1, col.a) if ch == "o" else Color(0.05, 0.05, 0.1, col.a))
			draw_rect(Rect2(origin + Vector2(x, y) * px, Vector2(px + 0.5, px + 0.5)), c)


## Block Invader: our own pixel critter: a square body with two antenna-ears, big square eyes
## and legs that swap every hop.
func _draw_invader(col: Color, t: float) -> void:
	var h := height
	var px := h / 9.0
	var up := _steps % 2 == 0
	var rows := [
		"..#...#..",
		"...#.#...",
		"..#####..",
		".##ooo##.",
		"###oxo###" if not up else "##oxo####",
		"#########",
		".#######.",
		"#.#...#.#" if up else ".#.#.#.#.",
	]
	Ink.glow_dot(self, Vector2(0, -h * 0.6), h * 0.55, col, 0.25 * col.a)
	_sprite(rows, Vector2(0, -h * 0.6 - lunge * px), px, col)


## Pixel Slime: a wobbly square blob made of squares, with two eyes; it squashes as it moves.
func _draw_pixel_slime(col: Color, t: float) -> void:
	var h := height
	var px := maxf(3.0, h / 8.0)
	var squash := 1.0 + sin(_walk_phase * 2.0) * 0.08
	var rows := [
		"..####..",
		".######.",
		"##o##o##",
		"##x##x##",
		"########",
		"########",
	]
	draw_set_transform(Vector2(0, 0), 0.0, Vector2(facing * squash, 1.0 / squash))
	Ink.glow_dot(self, Vector2(0, -h * 0.4), h * 0.5, col, 0.2 * col.a)
	_sprite(rows, Vector2(0, -px * 3.0), px, col)
	draw_rect(Rect2(Vector2(-px * 2.5, -px * 5.0), Vector2(px, px)), Color(1, 1, 1, 0.6 * col.a)) # Shine.


## Bouncer: a chunky pixel ball with a short trail of squares behind it.
func _draw_bouncer(col: Color, t: float, grow: float) -> void:
	var h := height
	var px := h / 7.0
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(grow, grow))
	var c := Vector2(0, -h * 0.6)
	if _bounce_vel != Vector2.ZERO and not portrait:
		var back := -_bounce_vel.normalized()
		for k in 4:
			var p := c + back * (h * 0.35 + k * px * 1.6)
			var sz := px * (1.6 - k * 0.3)
			draw_rect(Rect2(p - Vector2(sz, sz) * 0.5, Vector2(sz, sz)), Color(col, (0.5 - k * 0.11) * col.a))
	Ink.glow_dot(self, c, h * 0.6, col, 0.3 * col.a)
	var rows := [
		"..###..",
		".#####.",
		"##o#o##",
		"##x#x##",
		"#######",
		".##.##.",
		"..###..",
	]
	_sprite(rows, c, px, col)


## The High Score: a row of big glowing pixel digits (one per hit it can still soak up) over an
## arcade screen with a pixel face. In its last phase the digits flash.
func _draw_score(col: Color, t: float, grow: float) -> void:
	var h := height
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(grow, grow)) # Never mirrored: digits must read right.
	var y := -h * 0.6 + sin(t * 1.7 + figure_seed) * h * 0.04 - lunge * h * 0.05
	var screen := Rect2(Vector2(-h * 0.42, y - h * 0.2), Vector2(h * 0.84, h * 0.46))
	Ink.glow_dot(self, screen.get_center(), h * 0.7, col, 0.25 * col.a)
	draw_rect(screen.grow(6.0), Color(0.2, 0.15, 0.4, col.a))
	draw_rect(screen, Color(0.05, 0.04, 0.1, col.a))
	draw_rect(screen.grow(6.0), Color(col, col.a), false, 3.0)
	var px := h * 0.06
	var face := [
		"#........#",
		".#......#.",
		"..##..##..",
		"..##..##..",
		"..........",
		"..######..",
		".#......#.",
	]
	_sprite(face, screen.get_center() + Vector2(0, px * 0.3), px * 0.8, col)
	# The digits: "9" repeated, one per armor hit left, in the pixel font.
	var n := armor_hits
	if n <= 0 or dying:
		return
	var flash := phase >= phases.size() and phases.size() > 0 and int(t * 6.0) % 2 == 0
	var dcol := Color(Ink.HIT, col.a) if flash else Color(col, col.a)
	var dpx := h * 0.045
	var dw := dpx * 4.0
	var x0 := -dw * n * 0.5
	var top := screen.position.y - dpx * 7.5
	var digits := str(int(pow(10.0, n)) - 1) # 9, 99, 999...
	for i in n:
		var d := int(digits[i]) if i < digits.length() else 9
		var glyph: Array = PIXEL_DIGITS[d]
		for row in 5:
			for colm in 3:
				if int(glyph[row]) & (4 >> colm):
					draw_rect(Rect2(Vector2(x0 + i * dw + colm * dpx, top + row * dpx), Vector2(dpx + 0.5, dpx + 0.5)), dcol)


## A neon tube: a wide soft glow, the colored tube, and a thin white-hot core.
func _neon(points: PackedVector2Array, col: Color, width: float) -> void:
	Ink.glow(self, points, col, width * 3.5, 0.45 * col.a)
	Ink.line(self, points, col, width)
	Ink.line(self, points, Color(1, 1, 1, 0.7 * col.a), maxf(1.0, width * 0.35))


## A glowing letter: a halo and the letter in tube color, with a white core.
func _neon_letter(c: Vector2, ch: String, size: int, col: Color) -> void:
	Ink.glow_dot(self, c + Vector2(0, -size * 0.3), size * 0.7, col, 0.45 * col.a)
	Ink.text(self, c + Vector2(1.5, 1.5), ch, size, Color(col.darkened(0.3), col.a))
	Ink.text(self, c, ch, size, col)


## Sign Snake: its word strung out along the path its head took, the first letter as the head
## (with two little eyes).
func _draw_snake(col: Color, t: float, grow: float) -> void:
	var h := height
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(grow, grow)) # Never mirrored: letters must read right.
	var gap := h * 0.8
	var pts: Array[Vector2] = [Vector2.ZERO]
	var want := gap
	var walked := 0.0
	for i in range(1, _trail.size()):
		var seg := _trail[i - 1].distance_to(_trail[i])
		while walked + seg >= want and pts.size() < word.length():
			var u := (want - walked) / maxf(seg, 0.001)
			pts.append(_trail[i - 1].lerp(_trail[i], u) - position)
			want += gap
		walked += seg
		if pts.size() >= word.length():
			break
	while pts.size() < word.length():
		pts.append(pts[-1] + Vector2(-gap * facing, 0)) # Not enough path walked yet: trail straight behind.
	# A tube linking the letters, then the letters, tail first so the head is on top.
	var link := PackedVector2Array()
	for p in pts:
		link.append(p + Vector2(0, -h * 0.5))
	if link.size() >= 2:
		Ink.glow(self, link, col, h * 0.5, 0.18 * col.a)
	# Keep the word reading left to right: heading right, the head is the word's last letter.
	var backwards := pts[-1].x < pts[0].x - 1.0
	for i in range(word.length() - 1, -1, -1):
		var p := pts[i] + Vector2(0, -h * 0.5 + sin(t * 6.0 - i * 0.8) * h * 0.06)
		var ch := word[word.length() - 1 - i] if backwards else word[i]
		_neon_letter(p + Vector2(0, h * 0.35), ch, int(h * (1.0 if i == 0 else 0.85)), col)
	var head := pts[0] + Vector2(0, -h * 0.5)
	for k in 2:
		Ink.disc(self, head + Vector2((k - 0.5) * h * 0.3, -h * 0.42), h * 0.07, Color(1, 1, 1, col.a))
		Ink.disc(self, head + Vector2((k - 0.5) * h * 0.3, -h * 0.42), h * 0.035, Color(0.05, 0.05, 0.1, col.a))


## Neon Moth: two fluttering pairs of glowing wings and a little body with feelers.
func _draw_moth(col: Color, w: float, s: int, t: float) -> void:
	var h := height
	var c := Vector2(0, -h * 0.7 + sin(t * 3.0 + figure_seed) * h * 0.08)
	var flap := 0.55 + 0.45 * absf(sin(t * 14.0 + figure_seed))
	for side in [-1.0, 1.0]:
		var top := PackedVector2Array([c, c + Vector2(side * h * 0.55 * flap, -h * 0.4), c + Vector2(side * h * 0.6 * flap, -h * 0.05), c])
		var low := PackedVector2Array([c, c + Vector2(side * h * 0.42 * flap, h * 0.1), c + Vector2(side * h * 0.25 * flap, h * 0.35), c])
		_fill_poly(top, Color(col, 0.35 * col.a))
		_fill_poly(low, Color(col, 0.25 * col.a))
		_neon(top, col, maxf(1.5, w * 0.7))
		_neon(low, col, maxf(1.2, w * 0.55))
		Ink.disc(self, c + Vector2(side * h * 0.35 * flap, -h * 0.2), h * 0.06, Color(Ink.HIT, 0.8 * col.a))
	_neon(PackedVector2Array([c + Vector2(0, -h * 0.15), c + Vector2(0, h * 0.3)]), col.lightened(0.3), w * 1.4)
	for k in 2:
		_neon(PackedVector2Array([c + Vector2(0, -h * 0.15), c + Vector2((k - 0.5) * h * 0.3, -h * 0.42)]), col, 1.4)


## Fallen Letter: one big glowing letter walking on two little tube legs.
func _draw_letter(col: Color, w: float, s: int, t: float, grow: float) -> void:
	var h := height
	var step := sin(_walk_phase)
	for k in 2:
		var hip := Vector2((k - 0.5) * h * 0.22, -h * 0.22)
		var foot := Vector2((k - 0.5) * h * 0.26 + step * (1.0 if k == 0 else -1.0) * h * 0.1, 0)
		_neon(PackedVector2Array([hip, foot]), col, w * 0.8)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(grow, grow))
	_neon_letter(Vector2(0, -h * 0.2 - absf(step) * h * 0.04), letter if letter != "" else "?", int(h * 0.85), col)


## The Broken Sign: a big sign board in a buzzing tube frame, hanging off two chains, with its
## word on it. Letters that have dropped off leave faint gaps, and once hurt a letter buzzes.
func _draw_sign(col: Color, w: float, s: int, t: float, grow: float) -> void:
	var h := height
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(grow, grow)) # Never mirrored: letters must read right.
	var y := -h * 0.65 + sin(t * 1.5 + figure_seed) * h * 0.03 - lunge * h * 0.05
	var full := String(Balance.enemy(type_id).get("sign_text", word))
	var bw := h * 0.24 * full.length() + h * 0.2
	var board := Rect2(Vector2(-bw * 0.5, y - h * 0.22), Vector2(bw, h * 0.44))
	# It hangs more crooked with every phase. Letters drop off the end of the word first.
	draw_set_transform(Vector2.ZERO, 0.06 * phase, Vector2(grow, grow))
	for k in 2:
		var top := Vector2(board.position.x + board.size.x * (0.2 + 0.6 * k), board.position.y)
		Ink.line(self, PackedVector2Array([top, top + Vector2(0, -h * 0.3)]), Color(0.6, 0.6, 0.7, 0.7 * col.a), 2.0)
	draw_rect(board, Color(0.08, 0.05, 0.14, 0.92 * col.a))
	var frame := PackedVector2Array([board.position, Vector2(board.end.x, board.position.y), board.end, Vector2(board.position.x, board.end.y), board.position])
	_neon(frame, col, maxf(2.0, w * 0.5))
	var buzz := int(t * 9.0 + figure_seed) % 7
	for i in full.length():
		var c := Vector2(board.position.x + h * 0.1 + h * 0.24 * (i + 0.5), board.end.y - h * 0.11)
		var ch := full[i]
		if i >= word.length():
			# Fallen off: just the empty bracket where the tube was.
			Ink.text(self, c, ch, int(h * 0.3), Color(0.35, 0.3, 0.4, 0.35 * col.a))
			continue
		var lit := Color("ffd23f", col.a)
		if i == buzz and phase > 0:
			lit.a *= 0.35 # A letter buzzing on and off.
		_neon_letter(c, ch, int(h * 0.3), lit)
	# An angry face made of two tube eyes above the word.
	for k in 2:
		var ex := Vector2((k - 0.5) * bw * 0.35, board.position.y + h * 0.13)
		_neon(PackedVector2Array([ex + Vector2(-h * 0.05, -h * 0.03 * (1 if k == 0 else -1)), ex + Vector2(h * 0.05, h * 0.03 * (1 if k == 0 else -1))]), col, 3.0)
		Ink.disc(self, ex + Vector2(0, h * 0.05), h * 0.025, Color(1, 1, 1, col.a))


## Bug: a little beetle with six skittering legs and feelers.
func _draw_bug(col: Color, w: float, s: int, t: float) -> void:
	var h := height
	var c := Vector2(0, -h * 0.28)
	var step := _walk_phase * 2.0
	for k in 6:
		var side := -1.0 if k < 3 else 1.0
		var along := (k % 3 - 1) * h * 0.22
		var swing := sin(step + k * 2.1) * h * 0.08
		var hip := c + Vector2(along, side * h * 0.1)
		var foot := hip + Vector2(swing + along * 0.3, side * h * 0.22)
		Ink.stroke(self, PackedVector2Array([hip, (hip + foot) * 0.5 + Vector2(0, -side * h * 0.04), foot]), col.darkened(0.3), maxf(1.4, w * 0.7), s + k, 0.3)
	Ink.disc(self, c, h * 0.3, Color(col, 0.9 * col.a))
	Ink.circle(self, c, h * 0.3, col.darkened(0.4), w, s + 7, 0.6)
	draw_line(c + Vector2(-h * 0.25, 0), c + Vector2(h * 0.22, 0), Color(col.darkened(0.45), col.a), 1.5)
	var head := c + Vector2(h * 0.32, -h * 0.02)
	Ink.disc(self, head, h * 0.13, Color(col.darkened(0.45), col.a))
	Ink.disc(self, head + Vector2(h * 0.05, -h * 0.04), h * 0.045, Color(1, 1, 1, col.a))
	for k in 2:
		var root := head + Vector2(h * 0.06, (k - 0.5) * h * 0.1)
		var tip := root + Vector2(h * 0.2, (k - 0.5) * h * 0.34 + sin(t * 9.0 + k) * h * 0.04)
		Ink.stroke(self, PackedVector2Array([root, tip]), col.darkened(0.4), 1.6, s + 20 + k, 0.2)
	# A glitchy pixel or two flickering off its back.
	if int(t * 10.0 + figure_seed) % 4 == 0:
		draw_rect(Rect2(c + Vector2(-h * 0.2, -h * 0.4), Vector2(4, 4)), Color(col.lightened(0.4), col.a))


## Loading Spinner: a wheel of dots going round, a face in the middle, and a loading bar that
## fills up until the next Bug pops out.
func _draw_spinner(col: Color, w: float, s: int, t: float) -> void:
	var h := height
	var c := Vector2(0, -h * 0.45 - absf(sin(_walk_phase)) * h * 0.04)
	var r := h * 0.34
	var dots := 8
	var head := fmod(t * 6.0, float(dots))
	for k in dots:
		var a := TAU * k / dots - PI * 0.5
		var behind := fmod(head - k + dots, float(dots)) / dots # 0 = the leading dot.
		Ink.disc(self, c + Vector2.from_angle(a) * r, h * (0.075 - 0.03 * behind), Color(col, (1.0 - 0.8 * behind) * col.a))
	Ink.disc(self, c, r * 0.6, Color(1, 1, 1, 0.8 * col.a))
	Ink.circle(self, c, r * 0.6, col.darkened(0.3), w * 0.8, s, 0.6)
	var ink := col.darkened(0.45)
	Ink.disc(self, c + Vector2(-r * 0.2, -r * 0.1), h * 0.03, Color(ink, col.a))
	Ink.disc(self, c + Vector2(r * 0.2, -r * 0.1), h * 0.03, Color(ink, col.a))
	Ink.stroke(self, PackedVector2Array([c + Vector2(-r * 0.2, r * 0.22), c + Vector2(r * 0.2, r * 0.22)]), ink, 2.0, s + 3, 0.2)
	if summon_interval > 0.0 and not portrait:
		var fill := clampf(1.0 - _summon_timer / summon_interval, 0.0, 1.0)
		var bar := Rect2(c + Vector2(-r, r + h * 0.1), Vector2(r * 2.0, h * 0.08))
		draw_rect(bar, Color(1, 1, 1, 0.8 * col.a))
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * fill, bar.size.y)), Color(col, 0.85 * col.a))
		draw_rect(bar, Color(ink, col.a), false, 1.5)


func _draw_gear() -> void:
	if _arm_a.is_empty():
		return
	var hand: Vector2 = _arm_a[_arm_a.size() - 1]
	var hand_pos := Vector2(hand.x * facing, hand.y)
	match gear:
		"sword":
			# Angle above horizontal: resting forward, raised high while winding up,
			# slashing down on the strike.
			var raise := -0.4
			if _windup_left >= 0.0:
				raise = lerpf(-0.4, -2.3, clampf(1.0 - _windup_left / maxf(windup, 0.01), 0.0, 1.0) * 3.0)
			raise = lerpf(raise, 0.7, lunge)
			var angle := raise if facing > 0.0 else PI - raise
			var glow := 0.25
			if _windup_left >= 0.0:
				glow = 0.6 + 0.4 * sin(Time.get_ticks_msec() / 40.0)
			draw_set_transform(hand_pos, angle, Vector2.ONE * height / 48.0)
			WeaponArt.draw(self, "sword", Ink.HIT, glow, 1.0, 0.0, Ink.boil_seed(figure_seed), ink_color.darkened(0.3))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		"bow":
			# Held out toward the locked aim; the string pulls back as it draws, and a
			# dotted line shows where the arrow will fly.
			var drawing := _windup_left >= 0.0
			var target := position + Vector2(facing * 200.0, -height * 0.5)
			if battlefield != null:
				target = aim_at if drawing else battlefield.ring.position
			var local_target := target - position # Both in the battlefield's space.
			var aim_dir := (local_target - hand_pos).normalized()
			var charge := 0.2
			if drawing:
				charge = clampf(1.0 - _windup_left / maxf(windup, 0.01), 0.0, 1.0)
				var from := hand_pos + aim_dir * 30.0
				var dash := 0.0
				var length := minf(local_target.distance_to(from), 520.0)
				while dash < length:
					draw_line(from + aim_dir * dash, from + aim_dir * minf(dash + 10.0, length), Color(Ink.HIT, 0.25 + 0.45 * charge), 2.0)
					dash += 22.0
			draw_set_transform(hand_pos, aim_dir.angle(), Vector2.ONE * height / 46.0)
			WeaponArt.draw(self, "bow", Ink.HIT, 0.25 + 0.5 * charge, charge, 0.0, Ink.boil_seed(figure_seed), ink_color.darkened(0.3))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		"compass":
			# A drawing compass in its hand: two legs, a pencil on one.
			var top := hand_pos + Vector2(0, -height * 0.18)
			var spread := 0.35 if _windup_left < 0.0 else 0.6
			var leg_len := height * 0.34
			var cs := Ink.boil_seed(figure_seed + 5)
			var leg_a := top + Vector2(sin(spread), cos(spread)) * leg_len
			var leg_b := top + Vector2(-sin(spread), cos(spread)) * leg_len
			Ink.stroke(self, PackedVector2Array([top, leg_a]), ink_color.darkened(0.3), 3.0, cs, 0.4)
			Ink.stroke(self, PackedVector2Array([top, leg_b]), ink_color.darkened(0.3), 3.0, cs + 1, 0.4)
			Ink.disc(self, top, 5.0, ink_color.darkened(0.3))
			Ink.stroke(self, PackedVector2Array([leg_b, leg_b + (leg_b - top).normalized() * 10.0]), Color("e0b040"), 4.0, cs + 2, 0.3)
			if _windup_left >= 0.0 and battlefield != null:
				# The circle it is marking around the Doodle, drawn in as it charges.
				var charge := clampf(1.0 - _windup_left / maxf(windup, 0.01), 0.0, 1.0)
				var c := aim_at - position
				Ink.disc(self, c, slam_radius, Color(Ink.HIT, 0.08 + 0.12 * charge))
				Ink.stroke(self, Ink.trim(Ink.circle_points(c, slam_radius, cs + 3, 1.5, 32), charge), Color(Ink.HIT, 0.75), 3.0, cs + 3, 0.0)
		"shield":
			var c := Vector2(facing * height * 0.2, -height * 0.55)
			var r := height * 0.2
			Ink.disc(self, c, r, Color(0.93, 0.86, 0.7, 0.95))
			var s := Ink.boil_seed(figure_seed + 3)
			Ink.circle(self, c, r, ink_color.darkened(0.3), 3.0, s, 0.8)
			Ink.stroke(self, PackedVector2Array([c + Vector2(0, -r * 0.7), c + Vector2(0, r * 0.7)]), ink_color.darkened(0.3), 2.4, s + 1, 0.4)
			Ink.stroke(self, PackedVector2Array([c + Vector2(-r * 0.7, 0), c + Vector2(r * 0.7, 0)]), ink_color.darkened(0.3), 2.4, s + 2, 0.4)
	if _windup_left >= 0.0:
		_draw_alert()


## A warning "!" over its head before a big hit.
func _draw_alert(above := 1.15) -> void:
	var top := Vector2(0, -height * above)
	var pop := 1.0 + 0.12 * sin(Time.get_ticks_msec() / 60.0)
	Ink.disc(self, top, 14.0 * pop, Color(Ink.HIT, 0.9))
	Ink.text(self, top + Vector2(0, 8), "!", 24, Color.WHITE)


## Rider and Plane wind-up: a dotted red lane from it through the locked spot, then the "!".
func _draw_telegraph() -> void:
	var from := body_center() - position
	var to := aim_at - position
	var dir := (to - from).normalized()
	var length := from.distance_to(to) + 60.0
	var left := (_charge_t if _charge_state == 1 else _plane_t)
	var full := float((charge if _charge_state == 1 else plane)[1])
	var k := clampf(1.0 - left / maxf(full, 0.01), 0.0, 1.0)
	var dash := 24.0
	while dash < length * minf(1.0, k * 1.6 + 0.2):
		draw_line(from + dir * dash, from + dir * minf(dash + 12.0, length), Color(Ink.HIT, 0.3 + 0.5 * k), 3.0)
		dash += 24.0
	if _plane_state == 1:
		# The target mark where it will dive.
		Ink.circle(self, to, 18.0 + 8.0 * (1.0 - k), Color(Ink.HIT, 0.4 + 0.5 * k), 2.5, Ink.boil_seed(figure_seed + 7), 1.0)
	_draw_alert(1.5 if _charge_state == 1 else 1.2) # Clear of the rearing horse's rider.


## A little four-pointed twinkle with a soft halo: the stars of the Star Chart Scribbles.
func _twinkle(c: Vector2, r: float, col: Color, t: float) -> void:
	var k := 0.85 + 0.15 * sin(t * 5.0 + c.x * 0.1)
	Ink.glow_dot(self, c, r * 2.2, col, 0.4 * col.a)
	var pts := PackedVector2Array()
	for i in 8:
		var a := i * PI / 4.0
		pts.append(Vector2.from_angle(a) * (r * k if i % 2 == 0 else r * 0.32))
	for i in pts.size():
		pts[i] += c
	_fill_poly(pts, Color(col.lightened(0.4), col.a))


## Constellation: a stick figure drawn dot-to-dot, stars at the joints and dashed lines between.
func _draw_constellation(col: Color, w: float, t: float) -> void:
	var h := height
	var step := sin(_walk_phase)
	var bob := sin(t * 2.0 + figure_seed) * h * 0.03
	var head := Vector2(0, -h * 0.86 + bob)
	var neck := Vector2(0, -h * 0.66 + bob)
	var hip := Vector2(0, -h * 0.36 + bob)
	var hands := [Vector2(-h * 0.3, -h * 0.5 + bob + step * h * 0.05), Vector2(h * 0.3, -h * 0.52 + bob - step * h * 0.05)]
	var feet := [Vector2(-h * 0.2 + step * h * 0.08, -h * 0.04), Vector2(h * 0.2 - step * h * 0.08, -h * 0.04)]
	var links := [[head, neck], [neck, hip], [neck, hands[0]], [neck, hands[1]], [hip, feet[0]], [hip, feet[1]]]
	var dim := Color(col, 0.55 * col.a)
	for l in links:
		var a: Vector2 = l[0]
		var b: Vector2 = l[1]
		var n := int(a.distance_to(b) / 7.0)
		for i in n:
			if i % 2 == 0:
				draw_line(a.lerp(b, float(i) / n), a.lerp(b, float(i + 1) / n), dim, maxf(1.2, w * 0.5))
	for p in [head, neck, hip, hands[0], hands[1], feet[0], feet[1]]:
		_twinkle(p, h * (0.14 if p == head else 0.095), col, t)
	for k in 2:
		Ink.disc(self, head + Vector2((k - 0.5) * h * 0.08, -h * 0.01), h * 0.022, Color(0.08, 0.1, 0.25, col.a))


## Loose Star: one big twinkling star with two little eyes.
func _draw_star(col: Color, t: float) -> void:
	var h := height
	var c := Vector2(0, -h * 0.5 + sin(t * 6.0 + figure_seed) * h * 0.06)
	draw_set_transform(c, t * 1.5, Vector2.ONE)
	_twinkle(Vector2.ZERO, h * 0.42, col, t)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for k in 2:
		Ink.disc(self, c + Vector2((k - 0.5) * h * 0.16, -h * 0.02), h * 0.045, Color(0.08, 0.1, 0.25, col.a))


## Comet: a glowing head with a long burning tail along the path it took.
func _draw_comet(col: Color, t: float, grow: float) -> void:
	var h := height
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(grow, grow))
	var head := Vector2(0, -h * 0.5)
	var n := _trail.size()
	for i in range(n - 1, 0, -1):
		var k := 1.0 - float(i) / n
		var p := _trail[i] - position + head
		Ink.disc(self, p, h * 0.3 * k + 1.0, Color(col.lerp(Color("ffe08a"), 1.0 - k), 0.35 * k * col.a))
	Ink.glow_dot(self, head, h * 0.6, col, 0.55 * col.a)
	Ink.disc(self, head, h * 0.3, Color(col.lightened(0.3), col.a))
	Ink.disc(self, head + Vector2(-h * 0.08, -h * 0.08), h * 0.12, Color(1, 1, 0.85, col.a))
	for k in 2:
		Ink.disc(self, head + Vector2((k - 0.5) * h * 0.2, h * 0.02), h * 0.05, Color(0.15, 0.06, 0.02, col.a))


## Satellite: a little box with two solar panels and a dish, slowly turning.
func _draw_satellite(col: Color, w: float, s: int, t: float) -> void:
	var h := height
	var c := Vector2(0, -h * 0.6 + sin(t * 2.5 + figure_seed) * h * 0.05)
	draw_set_transform(c, sin(t * 0.8 + figure_seed) * 0.35, Vector2.ONE)
	var panel := Color("3a5fb0", 0.85 * col.a)
	for side in [-1.0, 1.0]:
		var r := Rect2(Vector2(side * h * 0.2 if side > 0 else -h * 0.62, -h * 0.13), Vector2(h * 0.42, h * 0.26))
		draw_rect(r, panel)
		for k in 3:
			var x := r.position.x + r.size.x * (k + 1) / 4.0
			draw_line(Vector2(x, r.position.y), Vector2(x, r.end.y), Color(col, 0.6 * col.a), 1.2)
		draw_rect(r, Color(col, col.a), false, maxf(1.2, w * 0.6))
	var box := Rect2(Vector2(-h * 0.17, -h * 0.17), Vector2(h * 0.34, h * 0.34))
	draw_rect(box, Color(0.85, 0.88, 0.95, 0.95 * col.a))
	draw_rect(box, Color(col.darkened(0.2), col.a), false, w)
	Ink.line(self, PackedVector2Array([Vector2(0, -h * 0.17), Vector2(0, -h * 0.32)]), Color(col, col.a), 1.6)
	draw_arc(Vector2(0, -h * 0.36), h * 0.1, PI * 0.1, PI * 0.9, 8, Color(col, col.a), 2.0)
	for k in 2:
		Ink.disc(self, Vector2((k - 0.5) * h * 0.14, 0), h * 0.035, Color(0.08, 0.1, 0.25, col.a))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## The Black Hole: a black disc ringed by a spinning purple swirl that streams inward, with two
## hungry eyes. It looks bigger the harder it pulls.
func _draw_blackhole(col: Color, t: float, grow: float) -> void:
	var h := height
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(grow, grow))
	var c := Vector2(0, -h * 0.6)
	var size := h * (0.32 + 0.04 * phase)
	Ink.glow_dot(self, c, size * 2.6, col, 0.35 * col.a)
	# The swirl: arms that spiral in toward the middle.
	for arm in 4:
		var pts := PackedVector2Array()
		for i in 18:
			var k := float(i) / 17.0
			var a := arm * TAU / 4.0 - t * 1.6 + k * 2.6
			pts.append(c + Vector2.from_angle(a) * size * (2.0 - 1.1 * k) * Vector2(1.0, 0.55))
		Ink.line(self, pts, Color(col.lightened(0.2), 0.65 * col.a), maxf(1.5, line_width * 0.5))
	# The bright ring right at the edge.
	var ring := PackedVector2Array()
	for i in 33:
		ring.append(c + Vector2.from_angle(TAU * i / 32.0) * size * 1.15 * Vector2(1.0, 0.55))
	Ink.glow(self, ring, Color("ffb46b"), 10.0, 0.5 * col.a)
	Ink.line(self, ring, Color("ffd9a0", col.a), 2.5)
	Ink.disc(self, c, size, Color(0.02, 0.01, 0.06, col.a))
	for k in 2:
		var e := c + Vector2((k - 0.5) * size * 0.8, -size * 0.1)
		Ink.disc(self, e, size * 0.14, Color(1, 1, 1, col.a))
		Ink.disc(self, e + Vector2(0, size * 0.03), size * 0.06, Color(col, col.a))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## A chalk stroke: rough and broken up, a little lighter in places, with dust specks beside it.
func _chalk(a: Vector2, b: Vector2, col: Color, w: float) -> void:
	var n := maxi(2, int(a.distance_to(b) / 5.0))
	var side := (b - a).orthogonal().normalized()
	for i in n:
		var k := Ink.rand01(figure_seed + 3, i + int(a.x))
		if k < 0.08:
			continue # A gap where the chalk skipped.
		var p0 := a.lerp(b, float(i) / n)
		var p1 := a.lerp(b, float(i + 1) / n)
		draw_line(p0, p1, Color(col, col.a * (0.6 + 0.4 * k)), w)
		if k > 0.85:
			Ink.disc(self, p0 + side * w * (1.2 if i % 2 == 0 else -1.2), 1.2, Color(col, 0.4 * col.a))


func _chalk_legs(col: Color, w: float, hip_y: float) -> void:
	var h := height
	var step := sin(_walk_phase)
	for k in 2:
		var hip := Vector2((k - 0.5) * h * 0.16, hip_y)
		var foot := Vector2((k - 0.5) * h * 0.26 + step * (1.0 if k == 0 else -1.0) * h * 0.1, 0)
		_chalk(hip, foot, col, w * 0.8)


## Times Table: a big chalk × on two legs, eyes where its strokes cross.
func _draw_times(col: Color, w: float, t: float) -> void:
	var h := height
	var c := Vector2(0, -h * 0.58 - absf(sin(_walk_phase)) * h * 0.04)
	var r := h * 0.34
	_chalk_legs(col, w, -h * 0.26)
	_chalk(c + Vector2(-r, -r), c + Vector2(r, r), col, w * 1.6)
	_chalk(c + Vector2(r, -r), c + Vector2(-r, r), col, w * 1.6)
	for k in 2:
		Ink.disc(self, c + Vector2((k - 0.5) * h * 0.14, -h * 0.05), h * 0.05, Color(1, 1, 1, col.a))
		Ink.disc(self, c + Vector2((k - 0.5) * h * 0.14, -h * 0.04), h * 0.025, Color(0.1, 0.16, 0.12, col.a))
	if _second_hit >= 0.0:
		Ink.text(self, c + Vector2(h * 0.35, -h * 0.25), "×2", int(h * 0.3), Color(Ink.HIT, col.a))


## Pop Quiz: a big pink chalk question mark hopping on two legs.
func _draw_quiz(col: Color, w: float, t: float, grow: float) -> void:
	var h := height
	_chalk_legs(col, w, -h * 0.2)
	var c := Vector2(0, -h * 0.62 - absf(sin(_walk_phase)) * h * 0.05)
	var pts := PackedVector2Array()
	for i in 12:
		var a := lerpf(PI * 1.05, PI * 2.45, i / 11.0)
		pts.append(c + Vector2(cos(a), sin(a)) * h * 0.24 + Vector2(0, -h * 0.1))
	pts.append(c + Vector2(0, h * 0.12))
	for i in pts.size() - 1:
		_chalk(pts[i], pts[i + 1], col, w * 1.5)
	Ink.disc(self, c + Vector2(0, h * 0.22), w * 1.1, col)
	for k in 2:
		Ink.disc(self, c + Vector2((k - 0.5) * h * 0.12, -h * 0.12), h * 0.035, Color(1, 1, 1, col.a))


## Chalk Dust: a slowly churning cloud of pale puffs, with two sleepy eyes.
func _draw_dust(col: Color, t: float) -> void:
	var h := height
	var c := Vector2(0, -h * 0.6)
	Ink.disc(self, c, dust_radius * 0.95, Color(col, 0.08 * col.a))
	for i in 9:
		var a := TAU * i / 9.0 + t * 0.4
		var rr := dust_radius * (0.35 + 0.35 * Ink.rand01(figure_seed, i))
		Ink.disc(self, c + Vector2.from_angle(a) * rr, h * (0.22 + 0.1 * sin(t * 2.0 + i)), Color(col, 0.16 * col.a))
	Ink.disc(self, c, h * 0.34, Color(col, 0.45 * col.a))
	for k in 2:
		var e := c + Vector2((k - 0.5) * h * 0.22, 0)
		draw_line(e - Vector2(h * 0.05, 0), e + Vector2(h * 0.05, 0), Color(0.15, 0.22, 0.18, col.a), 2.5)


## Exam Question: a chalk box written on the board with a sum and a big "?".
func _draw_question(col: Color, w: float, t: float, grow: float) -> void:
	var h := height
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(grow, grow))
	var box := Rect2(Vector2(-h * 0.42, -h * 0.85), Vector2(h * 0.84, h * 0.5))
	var pts := [box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)]
	for i in 4:
		_chalk(pts[i], pts[(i + 1) % 4], col, w)
	var sums := ["7×8=?", "12÷3=?", "9+6=?", "5×6=?", "15-8=?"]
	Ink.text(self, box.get_center() + Vector2(0, h * 0.1), sums[figure_seed % sums.size()], int(h * 0.26), col)
	var bob := sin(t * 3.0 + figure_seed) * h * 0.03
	Ink.text(self, Vector2(box.end.x - h * 0.02, box.position.y + bob), "?", int(h * 0.36), Color(Ink.HIT, col.a))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## The Final Exam: a big test sheet with ruled lines, "FINAL EXAM" across the top, a red grade
## box and an unimpressed face. While its questions are on the board, a chalk shield rings it.
func _draw_exam(col: Color, w: float, t: float, grow: float) -> void:
	var h := height
	draw_set_transform(Vector2.ZERO, 0.04 * sin(t * 1.3) + 0.05 * phase, Vector2(grow, grow))
	var y := -h * 0.7 + sin(t * 1.5 + figure_seed) * h * 0.03 - lunge * h * 0.05
	var sheet := Rect2(Vector2(-h * 0.34, y - h * 0.44), Vector2(h * 0.68, h * 0.88))
	draw_rect(sheet, Color(0.97, 0.96, 0.92, 0.97 * col.a))
	for k in 6:
		var ly := sheet.position.y + h * (0.24 + 0.1 * k)
		draw_line(Vector2(sheet.position.x + h * 0.05, ly), Vector2(sheet.end.x - h * 0.05, ly), Color(0.55, 0.7, 0.9, 0.6 * col.a), 1.2)
	draw_line(Vector2(sheet.position.x + h * 0.1, sheet.position.y), Vector2(sheet.position.x + h * 0.1, sheet.end.y), Color(0.9, 0.45, 0.45, 0.6 * col.a), 1.2)
	draw_rect(sheet, Color(0.2, 0.2, 0.25, col.a), false, 2.5)
	Ink.text(self, Vector2(0, sheet.position.y + h * 0.13), "FINAL EXAM", int(h * 0.1), Color(0.15, 0.15, 0.2, col.a))
	var grade := Rect2(Vector2(sheet.end.x - h * 0.2, sheet.position.y + h * 0.18), Vector2(h * 0.14, h * 0.14))
	draw_rect(grade, Color(Ink.HIT, col.a), false, 2.5)
	Ink.text(self, grade.get_center() + Vector2(0, h * 0.045), "F" if phase >= 2 else ("D" if phase == 1 else "?"), int(h * 0.11), Color(Ink.HIT, col.a))
	# The face: flat, cross eyebrows that get crosser each phase.
	for k in 2:
		var e := Vector2((k - 0.5) * h * 0.22, y - h * 0.02)
		Ink.disc(self, e, h * 0.035, Color(0.15, 0.15, 0.2, col.a))
		var tilt := (0.04 + 0.03 * phase) * h * (1 if k == 0 else -1)
		draw_line(e + Vector2(-h * 0.06, -h * 0.06 - tilt), e + Vector2(h * 0.06, -h * 0.06 + tilt), Color(0.15, 0.15, 0.2, col.a), 3.0)
	draw_line(Vector2(-h * 0.1, y + h * 0.14), Vector2(h * 0.1, y + h * 0.14), Color(0.15, 0.15, 0.2, col.a), 3.0)
	var left := battlefield.questions_left(self) if battlefield != null and questions > 0 else 0
	if left > 0:
		# One arc of the chalk shield per question still on the board: each one answered takes an arc.
		var arcs := maxi(left, questions)
		var ring := PackedVector2Array()
		for i in 25:
			ring.append(Vector2(0, y) + Vector2.from_angle(TAU * i / 24.0 + t * 0.6) * h * 0.62)
		for i in 24:
			if i % 2 == 0 and i * arcs < left * 24:
				_chalk(ring[i], ring[i + 1], Color(1, 1, 1, 0.8 * col.a), 3.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## A ruler-straight blueprint line with a faint construction-line ghost beside it.
func _bp(points: PackedVector2Array, col: Color, w: float) -> void:
	draw_polyline(points, Color(col, 0.25 * col.a), w + 3.0)
	draw_polyline(points, col, w)



## Fills a polygon safely: drops a repeated closing point, skips degenerate shapes, and falls back
## to the convex hull when the outline crosses itself, so the renderer never fails to triangulate.
func _fill_poly(points: PackedVector2Array, color: Color) -> void:
	if color.a <= 0.0:
		return
	var pts := PackedVector2Array()
	for p in points:
		if pts.is_empty() or pts[pts.size() - 1].distance_squared_to(p) > 0.0001:
			pts.append(p)
	while pts.size() > 3 and pts[0].distance_squared_to(pts[pts.size() - 1]) <= 0.0001:
		pts.resize(pts.size() - 1)
	if pts.size() < 3:
		return
	var area := 0.0
	for i in pts.size():
		area += pts[i].cross(pts[(i + 1) % pts.size()])
	if absf(area) < 0.01 or not is_finite(area):
		return
	var tris := Geometry2D.triangulate_polygon(pts)
	if tris.is_empty():
		pts = Geometry2D.convex_hull(pts)
		pts.resize(pts.size() - 1)
		if pts.size() < 3:
			return
		tris = Geometry2D.triangulate_polygon(pts)
		if tris.is_empty():
			return
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), tris, pts, PackedColorArray([color]))

## A closed outline drawn straight with draw_polyline, skipped when the shape has shrunk to fewer
## than two distinct points (see Ink.safe_points).
func _outline(points: PackedVector2Array, color: Color, width: float) -> void:
	var pts := Ink.safe_points(points)
	if pts.size() >= 2 and color.a > 0.0:
		draw_polyline(pts, color, width)


func _cog_points(c: Vector2, r: float, teeth: int, spin: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in teeth * 4 + 1:
		var a := spin + TAU * i / (teeth * 4.0)
		pts.append(c + Vector2.from_angle(a) * (r if (i % 4) < 2 else r * 0.78))
	return pts


## Gearling: a rolling cog with a hub and two eyes that stay upright.
func _draw_cog(col: Color, w: float, t: float) -> void:
	var h := height
	var c := Vector2(0, -h * 0.5)
	var spin := (position.x + position.y) * 0.03
	var pts := _cog_points(c, h * 0.42, 8, spin)
	_fill_poly(pts, Color(0.12, 0.33, 0.62, 0.8 * col.a))
	_bp(pts, col, w)
	draw_arc(c, h * 0.14, 0, TAU, 16, col, w * 0.8)
	for k in 2:
		Ink.disc(self, c + Vector2((k - 0.5) * h * 0.2, -h * 0.02), h * 0.05, Color(1, 1, 1, col.a))
		Ink.disc(self, c + Vector2((k - 0.5) * h * 0.2, -h * 0.01), h * 0.025, Color(0.1, 0.2, 0.4, col.a))


## Drafting Triangle: a set square with its cut-out middle, walking on two straight legs.
func _draw_triangle(col: Color, w: float, t: float) -> void:
	var h := height
	var step := sin(_walk_phase)
	for k in 2:
		var hip := Vector2((k - 0.5) * h * 0.2, -h * 0.24)
		_bp(PackedVector2Array([hip, Vector2((k - 0.5) * h * 0.3 + step * (1.0 if k == 0 else -1.0) * h * 0.1, 0)]), col, w * 0.8)
	var y := -h * 0.24 - absf(step) * h * 0.03
	var outer := PackedVector2Array([Vector2(-h * 0.34, y), Vector2(h * 0.34, y), Vector2(-h * 0.34, y - h * 0.68), Vector2(-h * 0.34, y)])
	var inner := PackedVector2Array([Vector2(-h * 0.24, y - h * 0.08), Vector2(h * 0.08, y - h * 0.08), Vector2(-h * 0.24, y - h * 0.42), Vector2(-h * 0.24, y - h * 0.08)])
	_fill_poly(outer, Color(0.6, 0.8, 1.0, 0.25 * col.a))
	_bp(outer, col, w * 1.2)
	_bp(inner, Color(col, 0.7 * col.a), w * 0.7)
	for k in 6:
		var x := -h * 0.3 + k * h * 0.1
		draw_line(Vector2(x, y), Vector2(x, y - h * 0.05), Color(col, 0.8 * col.a), 1.2)
	for k in 2:
		Ink.disc(self, Vector2(-h * 0.08 + k * h * 0.12, y - h * 0.2), h * 0.035, Color(1, 1, 1, col.a))


## Measuring Tape Worm: a yellow tape laid along where its end has been, with tick marks, and a
## metal hook for a head.
func _draw_tape(col: Color, w: float, t: float, grow: float) -> void:
	var h := height
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(grow, grow))
	var pts := PackedVector2Array([Vector2(0, -h * 0.5)])
	var walked := 0.0
	for i in range(1, _trail.size()):
		walked += _trail[i - 1].distance_to(_trail[i])
		pts.append(_trail[i] - position + Vector2(0, -h * 0.5))
		if walked > h * 4.0:
			break
	if pts.size() >= 2:
		draw_polyline(pts, Color(0.55, 0.42, 0.05, col.a), h * 0.42)
		draw_polyline(pts, col, h * 0.34)
		var acc := 0.0
		for i in range(1, pts.size()):
			acc += pts[i - 1].distance_to(pts[i])
			if int(acc / 10.0) != int((acc - pts[i - 1].distance_to(pts[i])) / 10.0):
				var n := (pts[i] - pts[i - 1]).orthogonal().normalized()
				draw_line(pts[i] - n * h * 0.17, pts[i] - n * h * 0.04, Color(0.2, 0.15, 0.05, col.a), 1.2)
	var head := Vector2(0, -h * 0.5)
	draw_rect(Rect2(head - Vector2(h * 0.26, h * 0.26), Vector2(h * 0.52, h * 0.52)), Color(0.75, 0.78, 0.82, col.a))
	draw_rect(Rect2(head - Vector2(h * 0.26, h * 0.26), Vector2(h * 0.52, h * 0.52)), Color(0.3, 0.32, 0.36, col.a), false, 2.0)
	for k in 2:
		Ink.disc(self, head + Vector2((k - 0.5) * h * 0.22, -h * 0.04), h * 0.06, Color(1, 1, 1, col.a))
		Ink.disc(self, head + Vector2((k - 0.5) * h * 0.22, -h * 0.03), h * 0.03, Color(0.1, 0.1, 0.15, col.a))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Machine Part: the part being drawn, in dashed construction lines that fill in solid as it's
## finished, with a progress ring round it.
func _draw_part(col: Color, w: float, t: float, grow: float) -> void:
	var h := height
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(grow, grow))
	var c := Vector2(0, -h * 0.6)
	var shape := PackedVector2Array()
	match word:
		"legs":
			shape = PackedVector2Array([c + Vector2(-h * 0.3, -h * 0.3), c + Vector2(-h * 0.1, 0), c + Vector2(-h * 0.3, h * 0.3), c + Vector2(h * 0.3, h * 0.3), c + Vector2(h * 0.1, 0), c + Vector2(h * 0.3, -h * 0.3)])
		"arms":
			shape = PackedVector2Array([c + Vector2(-h * 0.35, 0), c + Vector2(-h * 0.1, -h * 0.25), c + Vector2(h * 0.1, h * 0.2), c + Vector2(h * 0.35, 0)])
		_:
			shape = PackedVector2Array([c + Vector2(-h * 0.3, h * 0.15), c + Vector2(-h * 0.3, -h * 0.15), c + Vector2(h * 0.35, -h * 0.1), c + Vector2(h * 0.35, h * 0.1), c + Vector2(-h * 0.3, h * 0.15)])
	var done := int(part_progress * (shape.size() - 1) * 4.0)
	var seg := 0
	for i in shape.size() - 1:
		for q in 4:
			var a := shape[i].lerp(shape[i + 1], q / 4.0)
			var b := shape[i].lerp(shape[i + 1], (q + 1) / 4.0)
			if seg < done:
				draw_line(a, b, col, w * 1.3)
			elif q % 2 == 0:
				draw_line(a, b, Color(col, 0.5 * col.a), w * 0.7)
			seg += 1
	draw_arc(c, h * 0.48, -PI * 0.5, -PI * 0.5 + TAU * part_progress, 32, Color(Ink.HIT, 0.85 * col.a), 3.0)
	Ink.text(self, c + Vector2(0, -h * 0.5), word.to_upper(), int(h * 0.18), col)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## The Machine: a riveted box with two gauge eyes; the parts it has built are drawn on.
func _draw_machine(col: Color, w: float, t: float, grow: float) -> void:
	var h := height
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(grow, grow))
	var y := -h * 0.62 + sin(t * 2.0) * h * 0.02 - lunge * h * 0.04
	var box := Rect2(Vector2(-h * 0.3, y - h * 0.24), Vector2(h * 0.6, h * 0.48))
	if "legs" in built:
		var step := sin(_walk_phase)
		for k in 2:
			var hip := Vector2((k - 0.5) * h * 0.36, box.end.y)
			var knee := hip + Vector2((k - 0.5) * h * 0.2, h * 0.14 + step * h * 0.03)
			_bp(PackedVector2Array([hip, knee, Vector2(hip.x + step * (1.0 if k == 0 else -1.0) * h * 0.08, 0)]), col, w)
	elif not built.has("legs"):
		draw_rect(Rect2(Vector2(-h * 0.26, box.end.y), Vector2(h * 0.52, -box.end.y)), Color(col, 0.15 * col.a)) # A plinth.
	if "arms" in built:
		for k in [-1.0, 1.0]:
			var sh := Vector2(k * h * 0.3, y - h * 0.08)
			var el := sh + Vector2(k * h * 0.18, h * 0.12 + sin(t * 3.0 + k) * h * 0.04)
			_bp(PackedVector2Array([sh, el, el + Vector2(k * h * 0.1, -h * 0.12)]), col, w)
			draw_arc(el + Vector2(k * h * 0.1, -h * 0.12), h * 0.05, 0, TAU, 10, col, 2.0)
	if "cannon" in built:
		var base := Vector2(0, box.position.y)
		draw_rect(Rect2(base + Vector2(-h * 0.08, -h * 0.1), Vector2(h * 0.16, h * 0.1)), Color(col, 0.6 * col.a))
		_bp(PackedVector2Array([base + Vector2(-h * 0.05, -h * 0.08), base + Vector2(h * 0.3, -h * 0.26), base + Vector2(h * 0.34, -h * 0.18), base + Vector2(h * 0.05, -h * 0.02)]), col, w)
	draw_rect(box, Color(0.12, 0.33, 0.62, 0.9 * col.a))
	_bp(PackedVector2Array([box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y), box.position]), col, w * 1.2)
	for k in 4:
		var rv := Vector2(box.position.x + h * 0.04 + (k % 2) * (box.size.x - h * 0.08), box.position.y + h * 0.04 + (k / 2) * (box.size.y - h * 0.08))
		Ink.disc(self, rv, h * 0.015, col)
	for k in 2:
		var e := Vector2((k - 0.5) * h * 0.28, y - h * 0.04)
		draw_arc(e, h * 0.08, 0, TAU, 16, col, 2.0)
		var needle := Vector2.from_angle(-PI * 0.5 + sin(t * 2.5 + k) * 0.9 + 0.4 * phase) * h * 0.065
		draw_line(e, e + needle, Color(Ink.HIT, col.a), 2.0)
	_bp(PackedVector2Array([Vector2(-h * 0.12, y + h * 0.14), Vector2(h * 0.12, y + h * 0.14)]), col, 2.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## A bone: a line with a knob at each end.
func _bone(a: Vector2, b: Vector2, col: Color, w: float) -> void:
	draw_line(a, b, Color(0.35, 0.28, 0.18, col.a), w + 2.0)
	draw_line(a, b, col, w)
	for p in [a, b]:
		Ink.disc(self, p, w * 0.9, col)


## Skeleton Doodle: a pirate made of bones (skull, red bandana, ribs). When it rebuilds, the
## bones fly back into place from a heap on the floor.
func _draw_skeleton(col: Color, w: float, t: float) -> void:
	var h := height
	var k := clampf(reveal, 0.0, 1.0) if rebuilt else 1.0
	var heap := func(p: Vector2, i: int) -> Vector2: return p.lerp(Vector2((i % 5 - 2) * h * 0.09, -h * 0.03), 1.0 - k)
	var step := sin(_walk_phase)
	var hip := Vector2(0, -h * 0.42 - absf(step) * h * 0.02)
	var neck := Vector2(lunge * facing * h * 0.06, -h * 0.74)
	for j in 2:
		var side := 1.0 if j == 0 else -1.0
		var knee := hip + Vector2(side * h * 0.08 + step * side * h * 0.08, h * 0.2)
		var foot := Vector2(side * h * 0.12 + step * side * h * 0.14, 0)
		_bone(heap.call(hip, j), heap.call(knee, j + 2), col, w)
		_bone(heap.call(knee, j + 2), heap.call(foot, j + 4), col, w)
	_bone(heap.call(hip, 6), heap.call(neck, 7), col, w * 0.9)
	for r in 3:
		var y := neck.y + h * (0.07 + r * 0.07)
		var c: Vector2 = heap.call(Vector2(neck.x * 0.6, y), 8 + r)
		draw_arc(c, h * (0.12 - r * 0.015), PI * 0.15, PI * 0.85, 10, col, w * 0.8)
	var arm_swing := sin(t * 4.0 + figure_seed) * 0.4 + lunge * 1.2
	for j in 2:
		var side := 1.0 if j == 0 else -1.0
		var sh := neck + Vector2(side * h * 0.1, h * 0.06)
		var hand := sh + Vector2.from_angle(PI * 0.5 - side * (0.5 + (arm_swing if side == facing else 0.0))) * h * 0.26
		_bone(heap.call(sh, 11 + j), heap.call(hand, 13 + j), col, w * 0.8)
	var skull: Vector2 = heap.call(neck + Vector2(0, -h * 0.12), 15)
	Ink.disc(self, skull, h * 0.12, col)
	draw_arc(skull, h * 0.12, 0, TAU, 18, Color(0.35, 0.28, 0.18, col.a), 1.5)
	for j in 2:
		Ink.disc(self, skull + Vector2((j - 0.5) * h * 0.09, -h * 0.005), h * 0.032, Color(0.15, 0.1, 0.08, col.a))
	draw_line(skull + Vector2(-h * 0.04, h * 0.07), skull + Vector2(h * 0.04, h * 0.07), Color(0.15, 0.1, 0.08, col.a), 1.5)
	if k >= 1.0:
		var band := PackedVector2Array([skull + Vector2(-h * 0.13, -h * 0.04), skull + Vector2(-h * 0.1, -h * 0.13), skull + Vector2(h * 0.1, -h * 0.13), skull + Vector2(h * 0.13, -h * 0.04)])
		_fill_poly(band, Color(0.78, 0.2, 0.17, col.a))
		draw_line(skull + Vector2(-facing * h * 0.12, -h * 0.06), skull + Vector2(-facing * h * 0.22, h * 0.02), Color(0.78, 0.2, 0.17, col.a), 3.0)


## Sea Serpent: under the paper it's only a moving ripple; up, three green humps and a finned head.
func _draw_serpent(col: Color, w: float, t: float, grow: float) -> void:
	var h := height
	if phased:
		for r in 3:
			var rr := h * (0.18 + 0.14 * r) + fmod(t * 30.0, h * 0.14)
			draw_arc(Vector2(0, -h * 0.05), rr, PI * 1.1, PI * 1.9, 16, Color(0.24, 0.42, 0.5, 0.5 * col.a * (1.0 - r * 0.28)), 2.0)
		Ink.disc(self, Vector2(0, -h * 0.03), h * 0.2, Color(0.2, 0.3, 0.35, 0.18 * col.a))
		return
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(facing * grow, grow))
	_fill_poly(PackedVector2Array([Vector2(-h * 0.5, 0), Vector2(h * 0.55, 0), Vector2(h * 0.5, h * 0.05), Vector2(-h * 0.45, h * 0.05)]), Color(0.24, 0.42, 0.5, 0.25 * col.a))
	var wave := sin(t * 5.0 + figure_seed) * h * 0.03
	for k in 2:
		var cx := -h * 0.38 + k * h * 0.3
		var r := h * (0.11 + k * 0.03)
		draw_arc(Vector2(cx, 0), r + wave * (k * 2 - 1), PI, TAU, 14, Color(0.15, 0.32, 0.28, col.a), w + 7.0)
		draw_arc(Vector2(cx, 0), r + wave * (k * 2 - 1), PI, TAU, 14, col, w + 4.0)
	var neck := PackedVector2Array([Vector2(h * 0.12, 0), Vector2(h * 0.2, -h * 0.3), Vector2(h * 0.3, -h * 0.48 - lunge * h * 0.06)])
	draw_polyline(neck, Color(0.15, 0.32, 0.28, col.a), w + 8.0)
	draw_polyline(neck, col, w + 5.0)
	var head := Vector2(h * 0.36, -h * 0.5 - lunge * h * 0.06)
	_fill_poly(PackedVector2Array([head + Vector2(-h * 0.1, -h * 0.06), head + Vector2(h * 0.14, -h * 0.02), head + Vector2(h * 0.12, h * 0.06), head + Vector2(-h * 0.08, h * 0.07)]), col)
	_fill_poly(PackedVector2Array([head + Vector2(-h * 0.12, -h * 0.04), head + Vector2(-h * 0.2, -h * 0.16), head + Vector2(-h * 0.04, -h * 0.07)]), Color(0.85, 0.55, 0.2, col.a))
	Ink.disc(self, head + Vector2(h * 0.03, -h * 0.02), h * 0.035, Color(1, 1, 1, col.a))
	Ink.disc(self, head + Vector2(h * 0.04, -h * 0.02), h * 0.018, Color(0.1, 0.1, 0.1, col.a))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Parrot: a green bird with a red wing beating, a hooked beak, a long tail; carrying a little bag
## of shavings when it has stolen some.
func _draw_parrot(col: Color, w: float, t: float, grow: float) -> void:
	var h := height
	var bob := sin(t * 6.0 + figure_seed) * h * 0.04
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(facing * grow, grow))
	var c := Vector2(0, -h * 0.62 + bob)
	_fill_poly(PackedVector2Array([c + Vector2(-h * 0.12, h * 0.05), c + Vector2(-h * 0.42, h * 0.2), c + Vector2(-h * 0.38, h * 0.26), c + Vector2(-h * 0.1, h * 0.12)]), Color(0.2, 0.4, 0.8, col.a))
	var body_pts := Ink.circle_points(c, h * 0.2, figure_seed, 0.5, 16)
	_fill_poly(body_pts.slice(0, 16), col)
	draw_polyline(body_pts, Color(0.1, 0.3, 0.15, col.a), 1.5)
	var flap := sin(t * 16.0) * 0.9
	var wing := PackedVector2Array([c + Vector2(-h * 0.02, -h * 0.04), c + Vector2(-h * 0.3, -h * 0.04 - flap * h * 0.25), c + Vector2(-h * 0.16, h * 0.08)])
	_fill_poly(wing, Color(0.85, 0.2, 0.18, col.a))
	var head := c + Vector2(h * 0.14, -h * 0.17)
	Ink.disc(self, head, h * 0.12, col)
	Ink.disc(self, head + Vector2(h * 0.02, -h * 0.01), h * 0.07, Color(0.95, 0.85, 0.2, col.a))
	Ink.disc(self, head + Vector2(h * 0.04, -h * 0.02), h * 0.03, Color(1, 1, 1, col.a))
	Ink.disc(self, head + Vector2(h * 0.045, -h * 0.02), h * 0.016, Color(0.1, 0.1, 0.1, col.a))
	_fill_poly(PackedVector2Array([head + Vector2(h * 0.09, -h * 0.03), head + Vector2(h * 0.2, h * 0.01), head + Vector2(h * 0.12, h * 0.08), head + Vector2(h * 0.08, h * 0.04)]), Color(0.95, 0.75, 0.25, col.a))
	if stolen > 0:
		var bag := c + Vector2(h * 0.02, h * 0.3)
		draw_line(c + Vector2(0, h * 0.18), bag + Vector2(0, -h * 0.07), Color(0.3, 0.2, 0.1, col.a), 1.5)
		Ink.disc(self, bag, h * 0.09, Color(0.72, 0.55, 0.3, col.a))
		Ink.text(self, bag + Vector2(0, h * 0.04), "$", int(h * 0.12), Color(0.3, 0.2, 0.1, col.a))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Kraken Tentacle: a purple tentacle curling up out of an ink pool, with suckers; while it winds
## up, the circle where it will slam is marked on the map.
func _draw_tentacle(col: Color, w: float, t: float, grow: float) -> void:
	var h := height
	var charge := 0.0
	if _windup_left >= 0.0:
		charge = clampf(1.0 - _windup_left / maxf(windup, 0.01), 0.0, 1.0)
		var at := aim_at - position
		Ink.disc(self, at, slam_radius, Color(Ink.HIT, 0.08 + 0.12 * charge))
		draw_arc(at, slam_radius, -PI * 0.5, -PI * 0.5 + TAU * charge, 40, Color(Ink.HIT, 0.8), 3.0)
	Ink.disc(self, Vector2(0, -h * 0.02), h * 0.24, Color(0.08, 0.06, 0.15, 0.85 * col.a))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(grow, grow))
	var sway := sin(t * 2.2 + figure_seed) * 0.5 - charge * 1.2 * facing
	var pts := PackedVector2Array()
	for i in 9:
		var f := i / 8.0
		pts.append(Vector2(sin(f * 2.6 + sway) * h * 0.18 * f, -f * h * (0.95 - 0.25 * charge)))
	for i in pts.size() - 1:
		var wd := lerpf(h * 0.2, h * 0.04, float(i) / (pts.size() - 1))
		draw_line(pts[i], pts[i + 1], Color(0.12, 0.08, 0.2, col.a), wd + 3.0)
		draw_line(pts[i], pts[i + 1], col, wd)
		Ink.disc(self, pts[i], wd * 0.5, col)
	for i in range(1, 7):
		Ink.disc(self, pts[i] + Vector2(h * 0.035, 0), lerpf(h * 0.035, h * 0.015, i / 7.0), Color(0.85, 0.65, 0.85, col.a))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## The Ink Kraken: under the ink, a dark pool with two glowing eyes and bubbles; up, a huge purple
## head with a hooked beak and short arms thrashing round it.
func _draw_kraken(col: Color, w: float, t: float, grow: float) -> void:
	var h := height
	var pool := PackedVector2Array()
	for i in 25:
		var a := TAU * i / 24.0
		pool.append(Vector2(cos(a) * h * 0.55, sin(a) * h * 0.16) * (1.0 + 0.05 * sin(a * 5.0 + t * 2.0)))
	_fill_poly(pool, Color(0.08, 0.06, 0.15, 0.9 * col.a))
	draw_polyline(pool, Color(0.2, 0.15, 0.3, col.a), 2.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(grow, grow))
	if phased:
		for j in 2:
			var e := Vector2((j - 0.5) * h * 0.22, -h * 0.02)
			Ink.disc(self, e, h * 0.035, Color(0.95, 0.85, 0.3, col.a * (0.6 + 0.4 * sin(t * 3.0))))
		for b in 3:
			var by := -fmod(t * 25.0 + b * 17.0, h * 0.3)
			draw_arc(Vector2((b - 1) * h * 0.18, by), h * 0.025, 0, TAU, 8, Color(0.4, 0.35, 0.6, col.a), 1.5)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	for j in 6:
		var side := -1.0 if j < 3 else 1.0
		var base := Vector2(side * h * (0.12 + (j % 3) * 0.1), -h * 0.06)
		var pts := PackedVector2Array([base])
		for i in range(1, 6):
			var f := i / 5.0
			pts.append(base + Vector2(side * f * h * 0.3, -sin(f * PI) * h * 0.2 + sin(t * 4.0 + j + f * 3.0) * h * 0.05))
		draw_polyline(pts, Color(0.12, 0.08, 0.2, col.a), w + 7.0)
		draw_polyline(pts, col, w + 4.0)
	var top_y := -h * 0.4 - lunge * h * 0.05
	var head := PackedVector2Array()
	for i in 21:
		var a := PI + PI * i / 20.0
		head.append(Vector2(cos(a) * h * 0.3, -h * 0.1 + sin(a) * h * 0.55 * (0.6 + 0.4 * absf(cos(a * 0.5)))))
	head.append(Vector2(h * 0.3, -h * 0.05))
	head.append(Vector2(-h * 0.3, -h * 0.05))
	_fill_poly(head, col)
	draw_polyline(head, Color(0.12, 0.08, 0.2, col.a), 2.5)
	for j in 2:
		var e := Vector2((j - 0.5) * h * 0.24, top_y + h * 0.12)
		Ink.disc(self, e, h * 0.06, Color(0.95, 0.85, 0.3, col.a))
		Ink.disc(self, e + Vector2(0, h * 0.01), h * 0.03, Color(0.1, 0.05, 0.1, col.a))
	_fill_poly(PackedVector2Array([Vector2(-h * 0.05, -h * 0.12), Vector2(h * 0.05, -h * 0.12), Vector2(0, -h * 0.04)]), Color(0.9, 0.75, 0.3, col.a))
	for k in 4:
		Ink.disc(self, Vector2((k - 1.5) * h * 0.12, top_y - h * 0.02 + absf(k - 1.5) * h * 0.04), h * 0.025, Color(0.6, 0.45, 0.75, col.a))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Echo: its stick figure is drawn faded (see setup), and the footsteps it is about to walk in,
## the Doodle's own path, show as grey dots in front of it.
func _draw_echo_path() -> void:
	if portrait or battlefield == null or dying or reveal < 1.0:
		return
	var n := battlefield.trail.size()
	if n < 2:
		return
	var back := clampi(int(round(echo_delay / Battlefield.TRAIL_STEP)), 0, n - 1)
	var feet := position - body_center()
	for i in range(n - 1 - back, n, 3):
		if i < 0:
			continue
		var p := battlefield.trail[i] + feet - position + Vector2(0, -height * 0.02)
		Ink.disc(self, p, 3.0, Color(ink_color, 0.35))


## Smudge Blot: a grey blot of ink with dribbling edges and a wet streak behind it, two pale eyes.
func _draw_blot(col: Color, w: float, t: float, grow: float) -> void:
	var h := height
	var squash := 1.0 + 0.08 * sin(_walk_phase * 2.0)
	var c := Vector2(0, -h * 0.3)
	if h < 4.0 or not is_finite(h):
		return # shrunk to nothing: no shape to fill (see Ink.safe_polygon)
	_fill_poly(PackedVector2Array([Vector2(-h * 0.55, -h * 0.02), Vector2(-h * 0.1, -h * 0.12), Vector2(-h * 0.05, h * 0.02), Vector2(-h * 0.5, h * 0.04)]), Color(col, 0.25 * col.a))
	var pts := PackedVector2Array()
	for i in 22:
		var a := TAU * i / 22.0
		var rr := h * 0.3 * (1.0 + 0.16 * sin(a * 5.0 + figure_seed) + 0.06 * sin(a * 9.0 + t * 3.0))
		pts.append(c + Vector2(cos(a) * rr * squash, sin(a) * rr / squash))
	_fill_poly(pts, col)
	pts.append(pts[0])
	_outline(pts, Color(col.darkened(0.4), col.a), 1.6)
	for k in 3:
		var x := (k - 1) * h * 0.14
		var drip := h * (0.05 + 0.05 * absf(sin(t * 1.5 + k * 2.0)))
		Ink.disc(self, c + Vector2(x, h * 0.26 + drip), h * 0.04, col)
		draw_line(c + Vector2(x, h * 0.2), c + Vector2(x, h * 0.26 + drip), col, h * 0.05)
	for j in 2:
		var e := c + Vector2((j - 0.5) * h * 0.2 + h * 0.04, -h * 0.06)
		Ink.disc(self, e, h * 0.06, Color(0.95, 0.95, 0.95, col.a))
		Ink.disc(self, e + Vector2(h * 0.015, h * 0.01), h * 0.028, Color(0.15, 0.15, 0.18, col.a))
	Ink.circle(self, c + Vector2(-h * 0.12, -h * 0.14), h * 0.05, Color(1, 1, 1, 0.35 * col.a), 1.4, figure_seed, 0.4)


## Backwards Letter: a big letter written the wrong way round (Я, ꓘ, Ǝ...), on two little legs.
const BACKWARDS := ["R", "K", "E", "N", "S", "J", "Z"]

func _draw_backwards(col: Color, w: float, t: float, grow: float) -> void:
	var h := height
	var step := sin(_walk_phase)
	var hip := Vector2(0, -h * 0.28)
	for j in 2:
		var side := 1.0 if j == 0 else -1.0
		var foot := Vector2(side * h * 0.12 + step * side * h * 0.1, 0)
		draw_line(hip + Vector2(side * h * 0.06, 0), foot, col, w)
		draw_line(foot, foot + Vector2(-h * 0.08, 0), col, w) # the toes point back too
	draw_set_transform(Vector2(0, -h * 0.28), sin(t * 2.0 + figure_seed) * 0.08 - lunge * 0.2, Vector2(-grow, grow))
	var ch: String = BACKWARDS[posmod(figure_seed, BACKWARDS.size())]
	var fs := int(h * 0.78) if is_finite(h) else 0
	if fs < 2 or not is_finite(grow) or absf(grow) < 0.01:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(facing * grow, grow))
		return # too small to write a letter
	var tw := Ink.FONT.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string_outline(Ink.FONT, Vector2(-tw * 0.5, 0), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 6, Color(1, 1, 1, 0.5 * col.a))
	draw_string(Ink.FONT, Vector2(-tw * 0.5, 0), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
	draw_set_transform(Vector2(0, -h * 0.28), 0.0, Vector2(facing * grow, grow))
	for j in 2:
		var e := Vector2((j - 0.5) * h * 0.16, -h * 0.4)
		Ink.disc(self, e, h * 0.05, Color(1, 1, 1, col.a))
		Ink.disc(self, e + Vector2(-h * 0.015, 0), h * 0.024, Color(0.1, 0.1, 0.12, col.a))


## The Mirror: a tall silver-framed mirror floating over the page. In the glass the Doodle's
## reflection; round the frame, ghostly copies of the weapons in the Doodle's ring, turning the
## other way. Cracks spread across the glass with each phase.
func _draw_mirror(col: Color, w: float, t: float, grow: float) -> void:
	var h := height
	var bob := sin(t * 1.6 + figure_seed) * h * 0.03
	var c := Vector2(0, -h * 0.62 + bob)
	var rx := h * 0.24
	var ry := h * 0.36
	var frame := PackedVector2Array()
	var glass := PackedVector2Array()
	if rx < 2.0 or ry < 2.0 or not is_finite(c.y):
		return
	for i in 32:
		var a := TAU * i / 32.0
		frame.append(c + Vector2(cos(a) * (rx + h * 0.05), sin(a) * (ry + h * 0.05)))
		glass.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	_fill_poly(frame, Color(0.62, 0.63, 0.68, col.a))
	_fill_poly(glass, Color(0.86, 0.9, 0.95, col.a))
	frame.append(frame[0])
	glass.append(glass[0])
	_outline(frame, Color(0.2, 0.2, 0.25, col.a), 2.5)
	_outline(glass, Color(0.35, 0.36, 0.42, col.a), 1.6)
	# A shine across the glass.
	draw_line(c + Vector2(-rx * 0.6, -ry * 0.3), c + Vector2(-rx * 0.1, -ry * 0.75), Color(1, 1, 1, 0.8 * col.a), h * 0.03)
	draw_line(c + Vector2(-rx * 0.55, -ry * 0.02), c + Vector2(-rx * 0.3, -ry * 0.3), Color(1, 1, 1, 0.6 * col.a), h * 0.015)
	# The reflection: a grey stick Doodle, waving back the wrong way.
	var ref := Color(0.35, 0.36, 0.42, 0.85 * col.a)
	var head := c + Vector2(0, -ry * 0.42)
	Ink.circle(self, head, h * 0.06, ref, 2.0, figure_seed, 0.4)
	draw_line(head + Vector2(0, h * 0.06), c + Vector2(0, ry * 0.35), ref, 2.0)
	draw_line(c + Vector2(0, ry * 0.35), c + Vector2(-h * 0.07, ry * 0.75), ref, 2.0)
	draw_line(c + Vector2(0, ry * 0.35), c + Vector2(h * 0.07, ry * 0.75), ref, 2.0)
	var wave := sin(t * 5.0) * 0.5 + lunge
	draw_line(c + Vector2(0, -ry * 0.12), c + Vector2(-h * 0.1, -ry * 0.12) + Vector2.from_angle(-PI * 0.5 - wave) * h * 0.06, ref, 2.0)
	draw_line(c + Vector2(0, -ry * 0.12), c + Vector2(h * 0.1, ry * 0.05), ref, 2.0)
	# Cracks, one more web of them per phase.
	for k in phase:
		var o := c + Vector2((k * 2 - 1) * rx * 0.35, ry * (0.1 - k * 0.25))
		for q in 5:
			var d := Vector2.from_angle(q * TAU / 5.0 + k)
			draw_line(o, o + d * h * (0.1 + 0.04 * (q % 2)), Color(0.15, 0.15, 0.2, col.a), 1.4)
	# A little stand under it.
	draw_line(c + Vector2(0, ry + h * 0.05), c + Vector2(0, ry + h * 0.14), Color(0.3, 0.3, 0.35, col.a), 3.0)
	draw_line(c + Vector2(-h * 0.1, ry + h * 0.15), c + Vector2(h * 0.1, ry + h * 0.15), Color(0.3, 0.3, 0.35, col.a), 3.0)
	# The copied ring, turning the other way round the frame.
	var copies := copied_ring()
	var n := copies.size()
	var ring_r := h * 0.46
	if absf(grow) < 0.01:
		n = 0 # a squashed-flat transform: nothing to show round the frame
	for i in n:
		var a := -t * 0.9 + TAU * i / n
		var p := c + Vector2(cos(a) * ring_r, sin(a) * ring_r * 0.92)
		draw_set_transform(Vector2(p.x * facing, p.y) * grow, a * facing, Vector2(-0.9 * grow, 0.9 * grow))
		WeaponArt.draw(self, copies[i], Color(0.75, 0.78, 0.85), 0.35, 0.0, 0.0, figure_seed + i, Color(0.38, 0.39, 0.45, 0.85 * col.a))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(facing * grow, grow))


# --- Book 14: The Quiet Song ------------------------------------------------------------------

## Hopping Note: sits a moment, then jumps at where the Doodle is (HOP_REACH at most). A red ring
## marks where it will land; the landing hurts only if the Doodle is still inside it.
func _hop_move(delta: float) -> void:
	_knockback = _knockback.move_toward(Vector2.ZERO, 700.0 * delta)
	_land_fx += delta
	move_speed = 0.0
	if reveal < 1.0:
		position += _knockback * delta
		return
	_hop_t -= delta * _speed_mult() * battlefield.slow_at(position)
	if _hop_state == 0:
		position += _knockback * delta + battlefield.separation(self) * delta
		_hop_lift = 0.0
		if _hop_t <= 0.0:
			_hop_state = 1
			_hop_t = float(hop[1])
			_hop_from = position
			var want := battlefield.ring.position - _hop_from
			var r := battlefield.play_rect.grow(-30.0)
			aim_at = (_hop_from + want.limit_length(HOP_REACH)).clamp(r.position, r.end)
			if absf(want.x) > 2.0:
				facing = signf(want.x)
			lunge = 0.6
		return
	var f := 1.0 - clampf(_hop_t / maxf(float(hop[1]), 0.01), 0.0, 1.0)
	position = _hop_from.lerp(aim_at, smoothstep(0.0, 1.0, f))
	_hop_lift = sin(f * PI) * height * 1.1
	if _hop_t <= 0.0:
		_hop_state = 0
		_hop_t = float(hop[0])
		_hop_lift = 0.0
		_land()


## Hopping Note: thump. The paper rings round it, and the Doodle gets hurt if it's in the ring.
func _land() -> void:
	_land_fx = 0.0
	battlefield.shake(2.5)
	Audio.play("fwump", 0.1)
	if battlefield.ring.position.distance_to(position) <= slam_radius:
		lunge = 1.0
		battlefield.hurt_player(damage, type_id)


## Hopping Note: true while it is in the air (it lands where `aim_at` is).
func hopping() -> bool:
	return _hop_state == 1


## Eighth Notes: the two ends of the beam that joins them, twirling round their middle.
func beam_points() -> PackedVector2Array:
	var c := body_center()
	var d := Vector2.from_angle(_baton_angle) * baton * (0.5 + 0.5 * clampf(reveal, 0.0, 1.0))
	return PackedVector2Array([c - d, c + d])


## Eighth Notes: drift up next to the Doodle (about half a beam away, so the beam's end sweeps over
## it) and twirl; the beam hurts whatever it touches, once per `attack_interval`.
func _baton_move(delta: float) -> void:
	_baton_angle = wrapf(_baton_angle + baton_spin * _speed_mult() * delta, 0.0, TAU)
	_contact_t -= delta
	_knockback = _knockback.move_toward(Vector2.ZERO, 700.0 * delta)
	var to := battlefield.ring.position - body_center()
	var dist := to.length()
	var vel := Vector2.ZERO
	var want := baton * 0.55
	if dist > want + 6.0 or dist < want - 20.0:
		vel = to / maxf(dist, 0.01) * signf(dist - want) * speed * _speed_mult() * battlefield.slow_at(position) * (0.3 if reveal < 1.0 else 1.0)
	position += vel * delta + battlefield.separation(self) * delta + _knockback * delta
	move_speed = vel.length()
	if absf(to.x) > 2.0:
		facing = signf(to.x)
	if reveal >= 1.0 and _contact_t <= 0.0:
		var seg := beam_points()
		var p := battlefield.ring.position
		if Geometry2D.get_closest_point_to_segment(p, seg[0], seg[1]).distance_to(p) <= battlefield.player_body_radius() + height * 0.06:
			_contact_t = attack_interval
			lunge = 1.0
			battlefield.hurt_player(damage, type_id)


## Forte: its big breath is out: a cone of noise toward where the Doodle was when it breathed in.
func _shout() -> void:
	_shout_fx = 0.0
	battlefield.shake(4.0)
	Audio.play("blast", 0.1)
	var to := battlefield.ring.position - body_center()
	var dir := (aim_at - body_center()).normalized()
	if to.length() <= shout_range and absf(dir.angle_to(to)) <= deg_to_rad(shout_degrees) * 0.5:
		battlefield.hurt_player(damage, type_id)
	else:
		Audio.play("dodge")
		Sketchbook.bump("dodges")


## The Metronome's arm, in radians from straight down (+ swings to the right).
func arm_angle() -> float:
	var at := _time if portrait else _swing_t
	return deg_to_rad(arm_swing) * sin(TAU * at / maxf(tempo, 0.1)) * (1.0 - _slack)


## Where the end of the Metronome's arm (its weight) is.
func arm_tip() -> Vector2:
	var a := arm_angle()
	var length := height * 0.95 if portrait else arm_length * clampf(reveal, 0.0, 1.0) * (1.0 - 0.7 * _slack)
	return position + Vector2(sin(a), cos(a)) * length


## The Metronome hangs upside down from the top of the page and follows the Doodle along it,
## slowly; its arm swings down across the page, tick, tock. The arm and its weight hurt; from its
## second phase each tick also flings notes from the weight.
func _metronome(delta: float) -> void:
	facing = 1.0
	_contact_t -= delta
	_tick_fx += delta
	_knockback = Vector2.ZERO
	var r := battlefield.play_rect
	var goal := Vector2(clampf(battlefield.ring.position.x, r.position.x + height * 0.45, r.end.x - height * 0.45), r.position.y + height * 1.45)
	if _rest_left > 0.0:
		# Winding itself up: it sinks down near the Doodle, arm limp, and can be reached.
		_rest_left -= delta
		_slack = move_toward(_slack, 1.0, delta * 3.0)
		goal = Vector2(battlefield.ring.position.x + (90.0 if position.x < battlefield.ring.position.x else -90.0), maxf(goal.y, battlefield.ring.position.y - 60.0))
		goal = goal.clamp(r.position + Vector2(height * 0.45, height * 1.1), r.end - Vector2(height * 0.45, 0.0))
	else:
		_slack = move_toward(_slack, 0.0, delta * 2.0)
	var step := speed * _speed_mult() * delta
	position = position.move_toward(goal, step * (4.0 if absf(position.y - goal.y) > 30.0 else 1.0))
	move_speed = 0.0
	if reveal < 1.0 or _rest_left > 0.0:
		return
	_swing_t += delta * _speed_mult()
	var side := signf(cos(TAU * _swing_t / maxf(tempo, 0.1)))
	if side != _swing_side:
		if _swing_side != 0.0:
			_tick()
		_swing_side = side
	if _contact_t <= 0.0 and _slack < 0.3:
		var p := battlefield.ring.position
		var tip := arm_tip()
		var reach := battlefield.player_body_radius()
		if p.distance_to(tip) <= reach + height * 0.16 or Geometry2D.get_closest_point_to_segment(p, position, tip).distance_to(p) <= reach + 4.0:
			_contact_t = attack_interval
			lunge = 1.0
			battlefield.hurt_player(damage, type_id)


## The arm reached the end of its swing: TICK (and, angry, a fan of notes from the weight).
func _tick() -> void:
	_tick_fx = 0.0
	Audio.play("tap", 0.05)
	_ticks += 1
	if rest_every > 0 and _ticks % rest_every == 0:
		_rest_left = rest_time
		Audio.play("coil")
	if tick_shots > 0:
		battlefield.throw_shots(self, arm_tip(), tick_shots)


## Hopping Note: a fat black quarter note with eyes, hopping. In the air a red ring shows where it
## lands; on landing the paper rings round it.
func _draw_note(col: Color, w: float, t: float, grow: float) -> void:
	var h := height
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if _hop_state == 1 and not portrait and not dying:
		var at := aim_at - position
		var f := 1.0 - clampf(_hop_t / maxf(float(hop[1]), 0.01), 0.0, 1.0)
		Ink.disc(self, at, slam_radius, Color(Ink.HIT, (0.06 + 0.14 * f) * col.a))
		draw_arc(at, slam_radius, -PI * 0.5, -PI * 0.5 + TAU * f, 40, Color(Ink.HIT, 0.8 * col.a), 3.0)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.32))
		Ink.disc(self, Vector2.ZERO, h * 0.24, Color(0.2, 0.2, 0.3, 0.16 * col.a))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if _land_fx < 0.45 and not portrait:
		var f := _land_fx / 0.45
		draw_arc(Vector2.ZERO, slam_radius * (0.4 + 0.7 * f), 0.0, TAU, 40, Color(col, 0.7 * (1.0 - f) * col.a), 4.0 * (1.0 - f) + 1.0)
		draw_arc(Vector2.ZERO, slam_radius * (0.2 + 0.5 * f), 0.0, TAU, 32, Color(col, 0.4 * (1.0 - f) * col.a), 2.0)
	var sit := clampf(1.0 - _land_fx / 0.25, 0.0, 1.0) if _hop_state == 0 else 0.0
	var crouch := clampf(1.0 - _hop_t / 0.3, 0.0, 1.0) if _hop_state == 0 and not portrait else 0.0
	var squash := 1.0 + 0.18 * sit + 0.12 * crouch - (0.1 if _hop_state == 1 else 0.0)
	draw_set_transform(Vector2(0, -_hop_lift), 0.0, Vector2(facing * grow * squash, grow / squash))
	# The head: a filled oval, tilted the way notes are.
	var hc := Vector2(-h * 0.05, -h * 0.17)
	var head := PackedVector2Array()
	for i in 24:
		var a := TAU * i / 24.0
		head.append(hc + Vector2(cos(a) * h * 0.22, sin(a) * h * 0.15).rotated(-0.38))
	draw_colored_polygon(head, col)
	head.append(head[0])
	draw_polyline(head, Color(col.darkened(0.5), col.a), 1.8)
	# The stem, up from the head's right side, with a little wiggle as it hops.
	var sx := hc.x + h * 0.2
	var bend := sin(t * 6.0 + figure_seed) * h * 0.02 + (h * 0.05 if _hop_state == 1 else 0.0)
	Ink.stroke(self, PackedVector2Array([Vector2(sx, -h * 0.22), Vector2(sx + bend, -h * 0.6), Vector2(sx, -h * 0.98)]), col, w * 1.3, figure_seed, 0.4)
	# Two eyes on the head, and stubby feet under it.
	for j in 2:
		var e := hc + Vector2((j - 0.5) * h * 0.14 + h * 0.02, -h * 0.03)
		Ink.disc(self, e, h * 0.045, Color(1, 1, 1, col.a))
		Ink.disc(self, e + Vector2(h * 0.012, h * 0.01), h * 0.022, Color(0.1, 0.1, 0.12, col.a))
	if _hop_state == 0:
		for j in 2:
			var fx := hc.x + (j - 0.5) * h * 0.18
			draw_line(Vector2(fx, -h * 0.05), Vector2(fx + h * 0.04, 0.0), col, w)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Eighth Notes: two note heads on stems, joined by one thick beam, twirling like a baton. A pale
## arc behind the beam shows which way it's turning.
func _draw_beamed(col: Color, w: float, t: float, grow: float) -> void:
	var h := height
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var seg := beam_points()
	var a := seg[0] - position
	var b := seg[1] - position
	var c := (a + b) * 0.5
	var half := (b - a).length() * 0.5
	if half < 2.0:
		return
	var d := (b - a) / (half * 2.0)
	var spin := signf(baton_spin)
	# The swish behind both ends.
	if not portrait:
		for end in [1.0, -1.0]:
			var a0: float = (d * end).angle()
			var arc := PackedVector2Array()
			for q in 9:
				arc.append(c + Vector2.from_angle(a0 - spin * q * 0.11) * half * (1.0 - q * 0.02))
			draw_polyline(arc, Color(col, 0.18 * col.a), 6.0)
	var n := d.orthogonal() * (1.0 if spin > 0.0 else -1.0)
	# Stems from the beam's ends, and the heads at their feet.
	for end in [a, b]:
		var foot: Vector2 = end + n * h * 0.28
		draw_line(end, foot, col, w * 1.2)
		var hc: Vector2 = foot + n * h * 0.04 - d * h * 0.06 * (1.0 if end == b else -1.0)
		var pts := PackedVector2Array()
		for i in 20:
			var q := TAU * i / 20.0
			pts.append(hc + Vector2(cos(q) * h * 0.17, sin(q) * h * 0.12).rotated(d.angle() - 0.38))
		draw_colored_polygon(pts, col)
		for j in 2:
			var e: Vector2 = hc + d * (j - 0.5) * h * 0.09 - n * h * 0.01
			Ink.disc(self, e, h * 0.032, Color(1, 1, 1, col.a))
			Ink.disc(self, e + n * h * 0.008, h * 0.016, Color(0.1, 0.1, 0.12, col.a))
	# The beam: a thick bar with a dark edge (the part that hurts).
	draw_line(a, b, Color(col.darkened(0.5), col.a), h * 0.17)
	draw_line(a, b, col, h * 0.13)
	draw_line(a + n * h * 0.02, b + n * h * 0.02, Color(1, 1, 1, 0.25 * col.a), h * 0.02)


## Forte: a big bold "ff" on two legs. Breathing in it swells and a red cone shows where the shout
## will go; then rings of noise roll out along it.
func _draw_forte(col: Color, w: float, t: float, grow: float) -> void:
	var h := height
	var charge := 0.0
	var c := body_center() - position
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var half := deg_to_rad(shout_degrees) * 0.5
	if _windup_left >= 0.0 and not portrait and not dying:
		charge = clampf(1.0 - _windup_left / maxf(windup, 0.01), 0.0, 1.0)
		var a0 := (aim_at - body_center()).angle()
		var cone := PackedVector2Array([c])
		for q in 13:
			cone.append(c + Vector2.from_angle(a0 - half + 2.0 * half * q / 12.0) * shout_range)
		draw_colored_polygon(cone, Color(Ink.HIT, (0.05 + 0.13 * charge) * col.a))
		cone.append(c)
		draw_polyline(cone, Color(Ink.HIT, 0.35 * col.a), 2.0)
		draw_arc(c, shout_range * charge, a0 - half, a0 + half, 16, Color(Ink.HIT, 0.8 * col.a), 3.0)
	if _shout_fx < 0.5 and not portrait:
		var f := _shout_fx / 0.5
		var a1 := (aim_at - body_center()).angle()
		for q in 3:
			var rr := shout_range * clampf(f * 1.2 - q * 0.15, 0.05, 1.0)
			draw_arc(c, rr, a1 - half, a1 + half, 16, Color(col, (1.0 - f) * 0.8 * col.a), 5.0 - q)
	var swell := 1.0 + 0.2 * charge + 0.15 * clampf(1.0 - _shout_fx / 0.2, 0.0, 1.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(facing * grow, grow))
	var step := sin(_walk_phase)
	var hip := Vector2(0, -h * 0.22)
	for j in 2:
		var side := 1.0 if j == 0 else -1.0
		var foot := Vector2(side * h * 0.12 + step * side * h * 0.1, 0)
		draw_line(hip + Vector2(side * h * 0.08, 0), foot, col, w)
		draw_line(foot, foot + Vector2(h * 0.07, 0), col, w)
	draw_set_transform(Vector2(0, -h * 0.24), -0.12 + sin(t * 3.0 + figure_seed) * 0.05, Vector2(facing * grow * swell, grow * swell))
	var fs := int(h * 0.95)
	var tw := Ink.FONT.get_string_size("ff", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string_outline(Ink.FONT, Vector2(-tw * 0.5, 0), "ff", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 8, Color(1, 1, 1, 0.6 * col.a))
	draw_string(Ink.FONT, Vector2(-tw * 0.5 + 2.0, 0), "ff", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
	draw_string(Ink.FONT, Vector2(-tw * 0.5, 0), "ff", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
	# Angry little eyes on the first f, and a mouth that opens wide as it breathes in.
	for j in 2:
		var e := Vector2(-tw * 0.18 + j * h * 0.13, -h * 0.36)
		Ink.disc(self, e, h * 0.045, Color(1, 1, 1, col.a))
		Ink.disc(self, e + Vector2(h * 0.012, 0), h * 0.022, Color(0.1, 0.1, 0.12, col.a))
		draw_line(e + Vector2(-h * 0.05, -h * (0.06 + 0.02 * j)), e + Vector2(h * 0.05, -h * (0.08 - 0.02 * j)), col, 2.0)
	var mouth := h * (0.03 + 0.07 * charge + 0.05 * clampf(1.0 - _shout_fx / 0.3, 0.0, 1.0))
	draw_set_transform(Vector2(0, -h * 0.24) + Vector2(-tw * 0.1 + h * 0.06, -h * 0.2) * grow * swell, 0.0, Vector2(grow, grow * maxf(mouth / (h * 0.06), 0.3)))
	Ink.disc(self, Vector2.ZERO, h * 0.06, Color(0.15, 0.05, 0.1, col.a))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## The Metronome: a wooden pyramid hanging upside down from the top of the page, with a face on
## its front and a winding key; its long arm and brass weight swing down from the point, and the
## arc they sweep is shaded. TICK / TOCK at each end of the swing.
func _draw_metronome(col: Color, w: float, t: float, grow: float) -> void:
	var h := height
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var tip := arm_tip() - position
	var length := tip.length()
	var swing := deg_to_rad(arm_swing)
	var red := Color(Ink.HIT, col.a)
	if not portrait and not dying and length > 10.0 and _slack < 0.2:
		# Where the arm can reach: a faint fan with a dashed edge.
		var fan := PackedVector2Array([Vector2.ZERO])
		for q in 17:
			fan.append(Vector2.from_angle(PI * 0.5 + swing - 2.0 * swing * q / 16.0) * length)
		draw_colored_polygon(fan, Color(Ink.HIT, 0.05 * col.a))
		for q in 16:
			if q % 2 == 0:
				draw_arc(Vector2.ZERO, length + h * 0.16, PI * 0.5 + swing - 2.0 * swing * q / 16.0, PI * 0.5 + swing - 2.0 * swing * (q + 1) / 16.0, 3, Color(red, 0.35), 2.0)
		# A ghost of the arm a moment ago, to show which way it's going.
		var at0 := _swing_t - 0.06 * tempo
		for g in 3:
			var ga := swing * sin(TAU * (at0 - g * 0.03 * tempo) / maxf(tempo, 0.1))
			draw_line(Vector2.ZERO, Vector2(sin(ga), cos(ga)) * length, Color(col, 0.12 * col.a), 6.0)
	# The arm, a steel rod, and its weight near the end.
	var d := tip / maxf(length, 0.01)
	draw_line(Vector2.ZERO, tip, Color(0.15, 0.13, 0.12, col.a), 8.0)
	draw_line(Vector2.ZERO, tip, Color(0.72, 0.72, 0.76, col.a), 4.0)
	var n := d.orthogonal()
	var bw := h * 0.15
	var bob := PackedVector2Array([tip - d * bw * 1.3 + n * bw * 0.55, tip - d * bw * 1.3 - n * bw * 0.55, tip + d * bw * 0.4 - n * bw, tip + d * bw * 0.4 + n * bw])
	draw_colored_polygon(bob, Color(0.85, 0.66, 0.25, col.a))
	bob.append(bob[0])
	draw_polyline(bob, Color(0.25, 0.18, 0.08, col.a), 2.5)
	Ink.disc(self, tip - d * bw * 0.4, h * 0.03, Color(1, 0.95, 0.75, 0.8 * col.a))
	if _tick_fx < 0.5 and not portrait:
		var f := _tick_fx / 0.5
		var word := "TICK" if _swing_side < 0.0 else "TOCK"
		Ink.text(self, tip + Vector2(signf(tip.x) * 30.0, -30.0 - f * 30.0), word, 24, Color(red, 1.0 - f))
	# The body: an upside-down wooden pyramid above the pivot.
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(grow, grow))
	var top := -h * 1.0
	var bot := -h * 0.06
	var body := PackedVector2Array([Vector2(-h * 0.36, top), Vector2(h * 0.36, top), Vector2(h * 0.15, bot), Vector2(-h * 0.15, bot)])
	draw_colored_polygon(body, Color(col.lightened(0.25), col.a))
	var face := PackedVector2Array([Vector2(-h * 0.22, top + h * 0.1), Vector2(h * 0.22, top + h * 0.1), Vector2(h * 0.1, bot - h * 0.12), Vector2(-h * 0.1, bot - h * 0.12)])
	draw_colored_polygon(face, Color(0.95, 0.9, 0.78, col.a))
	for k in 6: # the tempo scale, upside down
		var y := lerpf(top + h * 0.5, bot - h * 0.18, k / 5.0)
		draw_line(Vector2(-h * 0.04, y), Vector2(h * 0.04, y), Color(0.3, 0.22, 0.15, 0.7 * col.a), 1.5)
	draw_rect(Rect2(Vector2(-h * 0.42, top - h * 0.06), Vector2(h * 0.84, h * 0.07)), Color(col.darkened(0.2), col.a))
	body.append(body[0])
	draw_polyline(body, Color(0.2, 0.13, 0.07, col.a), w * 0.6)
	face.append(face[0])
	draw_polyline(face, Color(0.3, 0.22, 0.15, col.a), 1.6)
	# Its face: eyes that follow the arm, brows angrier with each phase.
	for j in 2:
		var e := Vector2((j - 0.5) * h * 0.18, top + h * 0.3)
		Ink.disc(self, e, h * 0.06, Color(1, 1, 1, col.a))
		Ink.circle(self, e, h * 0.06, Color(0.2, 0.13, 0.07, col.a), 1.6, figure_seed + j, 0.3)
		Ink.disc(self, e + Vector2(sin(arm_angle()) * h * 0.03, h * 0.02), h * 0.028, Color(0.1, 0.08, 0.06, col.a))
		var tilt := (0.1 + 0.12 * phase) * (1.0 if j == 0 else -1.0)
		draw_line(e + Vector2(-h * 0.07, -h * 0.08 - tilt * h * 0.2), e + Vector2(h * 0.07, -h * 0.08 + tilt * h * 0.2), Color(0.2, 0.13, 0.07, col.a), 3.0)
	# A winding key on its side, turning.
	var kc := Vector2(h * 0.4, top + h * 0.28)
	draw_line(kc + Vector2(-h * 0.06, 0), kc, Color(0.55, 0.45, 0.3, col.a), 3.0)
	draw_set_transform(kc * grow, t * (2.0 + 10.0 * _slack), Vector2(grow, grow))
	draw_arc(Vector2(0, -h * 0.05), h * 0.045, 0.0, TAU, 12, Color(0.55, 0.45, 0.3, col.a), 3.0)
	draw_arc(Vector2(0, h * 0.05), h * 0.045, 0.0, TAU, 12, Color(0.55, 0.45, 0.3, col.a), 3.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# The pivot.
	Ink.disc(self, Vector2.ZERO, h * 0.045, Color(0.85, 0.66, 0.25, col.a))
	Ink.circle(self, Vector2.ZERO, h * 0.045, Color(0.25, 0.18, 0.08, col.a), 1.6, figure_seed, 0.2)
