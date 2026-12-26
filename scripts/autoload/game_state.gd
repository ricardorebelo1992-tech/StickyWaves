extends Node
## State of the current page (run): Line, shavings, HP and weapons.
##
## Weapons are Dictionaries {"id", "type", "rarity", "traits"}. `weapons` holds
## every weapon owned; `equipped` holds the same Dictionary objects per ring
## slot ({} for an empty slot). Weapons not in the ring are kept in the Margin.

signal line_changed(line: int)
signal shavings_changed(total: int)
signal hp_changed(hp: float, max_hp: float)
signal loadout_changed
signal loot_changed
signal announced(text: String)
signal page_started
signal rare_find(w: Dictionary) ## A Legendary or Mythic (or a first Epic) just turned up.
signal hint_requested(id: String, text: String)
signal story_page_requested(page: Dictionary) ## A full page of story (the end of a Volume).
signal story_strip_requested(strip: Dictionary) ## A Book's short comic strip (see StoryStrip).
signal colour_found(id: String, at: Vector2) ## Volume 2: a boss's lost colour came back (FoundColourFx); `at` on screen.
signal notes_offered(choices: Array) ## Margin Notes to pick from (ids); the UI shows the picker.
signal notes_changed
signal paths_offered(choices: Array) ## The path fork: path ids to pick from for the next page.
signal path_changed(id: String)

## First-page tips, each shown once ever, when it's useful.
const HINTS := {
	"move": "Touch and hold anywhere on the page, then slide your finger: the Doodle walks that way. Your weapons spin around you and hit what's in front of them.",
	"windup": "A red \"!\" means a big hit is coming. Walk away, or step off the dotted line!",
	"sticker": "You found a sticker! Pick a weapon in the Margin and stick it on.",
	"gem": "You found a gem! Gems go into Epic and better weapons, in the Margin. 3 of a kind merge into a better one, and they're kept forever.",
	"pack": "You have enough shavings for the Sharpener: a new weapon, in the Pencil Case.",
	"loot": "The boss dropped weapons into your Margin. Feed 2 spares of the same rarity to a weapon to merge it up a rarity.",
	"erased": "Erased! You go back 5 pages. Get weapons at the Sharpener, or spend Ink in the Sketchbook.",
	"new_page": "Past Page 10, a New Edition (Sketchbook) pays Ink. The further you got, the more.",
}

var announce_pic: Dictionary = {} ## The picture of the announcement being sent (see announce).
## Shown once by the HUD when the game opens, e.g. shavings earned while away.
var welcome_message := ""

var line := 1
var best_line := 1
var page_best := 1 ## Furthest Line reached on this page; sets the New Page Ink payout.
var shavings := 0
var max_hp := 100.0
var hp := 100.0
# Stats derived from Sketchbook upgrades; see recalculate().
var attack_speed := 1.0
var damage_mult := 1.0
var ring_radius := 92.0
var armor := 0.0
var shavings_mult := 1.0
var weapons: Array[Dictionary] = []
var equipped: Array[Dictionary] = []
var stickers: Dictionary = {} ## Loose stickers on the sticker sheet: kind -> how many.
signal stickers_changed
## Only for loading saves from before boss loot went straight to the Margin.
var pending_loot: Array[Dictionary] = []
var notes: Array[String] = [] ## Margin Notes picked this Edition (the same one can stack).
var path := "" ## This page's path from the fork ("treasure", "challenge", "rest"), or "".
var erased_in_book := false ## Erased since this Book's Page 1 (no "clean" star then).
var paths_upto := 0 ## The furthest Line this Edition that already offered the path fork.
var notes_upto := 0 ## The furthest Line this Edition that already offered Margin Notes.
var _shavings_frac := 0.0 ## The part of a shaving earned but not yet paid out.
var sharpened := 0 ## Weapons bought from the Sharpener this Edition (sets its price; see sharpener_price).

var _next_weapon_id := 1

## Volumes. Beating the Ink Kraken (Book 12) opens a choice: stay on Volume 1 and carry on into
## the endless Last Page ("v1_endless"), or open Volume 2, a new story ("v2"). Both count Lines
## from 121 after Book 12: on Volume 2, Books 13-24 are Lines 121-240; on The Last Page, Line
## 121+ is the endless page. `world()` looks a Line up on the track you're on. The track you're
## not on keeps its place in `parked`, so switching back (from the Bookshelf) carries on there.
const TRACK_V1 := "v1_endless"
const TRACK_V2 := "v2"
const VOLUME_2_LINE := 121 ## Volume 2's first Line (Book 13, Page 1).
signal track_changed(track: String)
var track := TRACK_V1
var parked: Dictionary = {} ## The other track's place: line, best_line, notes_upto, paths_upto, path, erased_in_book.
var edition_from := 1 ## The Line this Edition started on (121 for an Edition started on Volume 2).


func _ready() -> void:
	Sketchbook.ranks_changed.connect(recalculate)
	Gear.changed.connect(recalculate)
	start_page()


## Starts a fresh page: Line 1, starting weapons, and any head starts from the Sketchbook.
func start_page() -> void:
	line = first_line()
	page_best = line
	best_line = maxi(best_line, line)
	edition_from = line
	parked = {} # A New Edition starts the other track over too.
	shavings = int(Sketchbook.bonus("start_shavings"))
	sharpened = 0
	for w in weapons:
		return_gems(w) # Gems outlive the Edition: back to the pouch.
	weapons.clear()
	pending_loot.clear()
	equipped.clear()
	stickers.clear()
	notes.clear()
	notes_upto = 0
	paths_upto = 0
	path = ""
	erased_in_book = false
	recalculate()
	hp = max_hp
	for entry: Dictionary in Balance.data["starting_loadout"]:
		add_weapon(make_weapon(entry["type"], entry["rarity"]))
	if Sketchbook.rank("start_weapon") > 0:
		add_weapon(roll_weapon(Balance.section("loot")["miniboss_weights"]))
	line_changed.emit(line)
	shavings_changed.emit(shavings)
	hp_changed.emit(hp, max_hp)
	loadout_changed.emit()
	loot_changed.emit()
	page_started.emit()


## Flips to a New Page (prestige): the run resets, Ink and Sketchbook upgrades stay.
func new_page() -> void:
	var ink := new_page_ink()
	if ink > 0:
		Sketchbook.add_ink(ink)
	Sketchbook.pages += 1
	Audio.play("new_page")
	Sketchbook.check_achievements()
	start_page()


## Re-applies Sketchbook upgrades to this page's stats.
func recalculate() -> void:
	var hp_frac := hp / max_hp if max_hp > 0.0 else 1.0
	max_hp = float(Balance.section("player")["max_hp"]) * Sketchbook.mult("max_hp")
	hp = max_hp * hp_frac
	max_hp *= maxf(0.3, 1.0 + note_bonus("max_hp")) * Gear.hp_mult()
	hp = max_hp * hp_frac
	damage_mult = Sketchbook.mult("damage") * (1.0 + note_bonus("damage"))
	attack_speed = Sketchbook.mult("attack_speed") * (1.0 + note_bonus("attack_speed"))
	ring_radius = float(Balance.section("ring")["radius"]) + Sketchbook.bonus("ring_size") + note_bonus("ring")
	armor = minf(0.8, (Sketchbook.bonus("armor") + note_bonus("armor") + Gear.total("armor")) / 100.0)
	shavings_mult = Sketchbook.mult("shavings_bonus") * (1.0 + note_bonus("shavings"))
	var slots := 0
	for n in ring_sizes():
		slots += n
	var grew := equipped.size() != slots
	while equipped.size() < slots:
		equipped.append({})
	equipped.resize(slots) # Fewer rings (never in play, but a hand-edited save): back to the Margin.
	hp_changed.emit(hp, max_hp)
	if grew:
		loadout_changed.emit()


## How many weapon slots each ring has, the Doodle's own ring first (6, or 7 with the Sketchbook's
## Seventh Slot), then one more ring of `ring.outer_slots` for each Second Circle Margin Note.
func ring_sizes() -> Array[int]:
	var cfg := Balance.section("ring")
	var out: Array[int] = [int(cfg["slots"]) + int(Sketchbook.bonus("seventh_slot"))]
	for k in extra_rings():
		out.append(int(cfg.get("outer_slots", 3)))
	return out


## Outer weapon rings from Margin Notes (0 = just the Doodle's own ring).
func extra_rings() -> int:
	return clampi(roundi(note_bonus("rings")), 0, int(Balance.section("ring").get("max_extra_rings", 2)))


## The radius of ring `k` (0 = the Doodle's own ring): each outer ring sits `ring.ring_gap` further out.
func ring_radius_of(k: int) -> float:
	return ring_radius + k * float(Balance.section("ring").get("ring_gap", 66.0))


# --- Line, HP and shavings -------------------------------------------------

## Shavings from kills and cleared Lines, boosted by the Sketchbook.
func earn_shavings(base: float) -> int:
	# Fractions carry over, so lots of small kills still add up.
	var exact := base * shavings_mult * float(Balance.section("economy").get("shavings_scale", 1.0)) + _shavings_frac
	var amount := SaveFile.count(exact)
	_shavings_frac = clampf(exact - amount, 0.0, 1.0)
	add_shavings(amount)
	return amount


func add_shavings(amount: int) -> void:
	var first := sharpener_price(0)
	if shavings + amount >= first and shavings < first:
		request_hint("pack")
	shavings = SaveFile.add(shavings, amount)
	shavings_changed.emit(shavings)


## Spends shavings if there are enough. Returns false and spends nothing otherwise.
func spend(amount: int) -> bool:
	if amount > shavings:
		return false
	shavings -= amount
	shavings_changed.emit(shavings)
	return true


func damage_player(amount: float) -> void:
	hp = maxf(0.0, hp - amount * (1.0 - armor))
	hp_changed.emit(hp, max_hp)


func heal(amount: float) -> void:
	hp = minf(max_hp, hp + amount)
	hp_changed.emit(hp, max_hp)


func complete_line() -> void:
	line += 1
	if page_of(line) == 1:
		erased_in_book = false # A fresh Book: a clean run can start again.
	best_line = maxi(best_line, line)
	page_best = maxi(page_best, line)
	Sketchbook.note_best(track, line)
	if page_best == int(Balance.section("new_page")["min_line"]) + 2:
		request_hint("new_page")
	Sketchbook.best_line_ever = maxi(Sketchbook.best_line_ever, line)
	announce_new_weapons()
	Sketchbook.check_achievements()
	line_changed.emit(line)


var _stuck_line := -1 ## The Line the Doodle was last erased on, and how many times in a row.
var _stuck_count := 0


## The Doodle got erased: knock the page back a few Lines and redraw at full HP. Erased three times
## on the same Line, it suggests a New Edition (if it would pay Ink): playtests showed players who
## never try one stay stuck for hours.
func apply_setback() -> void:
	erased_in_book = true
	_stuck_count = _stuck_count + 1 if line == _stuck_line else 1
	_stuck_line = line
	if _stuck_count >= 3:
		_stuck_count = 0
		var ink := new_page_ink()
		if ink > 0:
			announce("Stuck here? A New Edition (Sketchbook) pays +%d Ink now, and Ink makes you stronger for good." % ink,
				{"kind": "stuck", "amount": ink})
	line = maxi(first_line(), setback_line(line)) # never behind the track's first Line (Volume 2: 121)
	hp = 0.0 # The battlefield refills it while the Doodle is redrawn.
	line_changed.emit(line)
	hp_changed.emit(hp, max_hp)


## Where an erasure on `at_line` sends the Doodle: `death_setback` Lines back, but from
## `lines.setback_floor_from` on never behind the first page of the Book it's in. Playtests:
## one bad page late in the game slid casual players back into the previous Book's boss
## (e.g. The Broken Sign on Line 80 from Line 91), and they stayed stuck there.
func setback_line(at_line: int) -> int:
	var cfg := Balance.section("lines")
	var to := maxi(1, at_line - int(cfg["death_setback"]))
	if at_line >= int(cfg.get("setback_floor_from", 1000000)):
		to = maxi(to, int(world(at_line).get("from_line", 1)))
	return to


func set_hp(value: float) -> void:
	hp = clampf(value, 0.0, max_hp)
	hp_changed.emit(hp, max_hp)


## Shows `text` under the HUD. `pic` ({"kind": ..., see AnnouncePic}) shows it as a picture
## instead; listeners of `announced` still get the text, and read the picture from
## `announce_pic` while the signal runs.
func announce(text: String, pic: Dictionary = {}) -> void:
	announce_pic = pic
	announced.emit(text)
	announce_pic = {}


# --- Weapons ---------------------------------------------------------------

func make_weapon(type_id: String, rarity_id: String) -> Dictionary:
	var w := {"id": _next_weapon_id, "type": type_id, "rarity": rarity_id, "traits": [], "stickers": [], "gems": []}
	_next_weapon_id += 1
	fill_traits(w)
	return w


## Rolls random traits until the weapon has as many as its rarity allows (a merge or an
## upgrade keeps the old ones and adds new). No trait is rolled twice on one weapon.
func fill_traits(w: Dictionary) -> void:
	var cfg := Balance.section("traits")
	var want := int(cfg["counts"].get(w["rarity"], 0))
	var traits: Array = w.get("traits", [])
	var have := traits.map(func(t: Dictionary) -> String: return String(t["id"]))
	var pool: Array = (cfg["list"] as Array).filter(func(t: Dictionary) -> bool: return not String(t["id"]) in have)
	pool.shuffle()
	while traits.size() < want and not pool.is_empty():
		var t: Dictionary = pool.pop_back()
		traits.append({"id": String(t["id"]), "v": randi_range(int(t["min"]), int(t["max"]))})
	w["traits"] = traits


## The total of trait `id` on a weapon, as a fraction (12% → 0.12).
func trait_value(w: Dictionary, id: String) -> float:
	var total := 0.0
	for t: Dictionary in w.get("traits", []):
		if t["id"] == id:
			total += float(t["v"]) / 100.0
	return total


## Short text for a weapon's traits, e.g. "+12% dmg · +6% crit".
func traits_text(w: Dictionary) -> String:
	var parts: Array[String] = []
	for t: Dictionary in w.get("traits", []):
		for def: Dictionary in Balance.section("traits")["list"]:
			if def["id"] == t["id"]:
				parts.append(String(def["short"]).replace("{v}", str(int(t["v"]))))
	return " · ".join(parts)


## Extras every hit from this weapon carries: crit chance and bonus damage to bosses.
func hit_bonus(w: Dictionary) -> Dictionary:
	return {"crit": trait_value(w, "crit") + sticker_value(w, "crit") + note_bonus("crit"), "boss": trait_value(w, "boss"),
		"heal_on_kill": sticker_value(w, "heal_on_kill"), "gem_explode": gem_value(w, "explode"),
		"gem_freeze": gem_value(w, "freeze"), "gem_chain": gem_value(w, "chain"), "gem_execute": gem_value(w, "execute")}


## Leans rarity weights toward higher tiers: tier i is multiplied by 1 + amount × i.
static func shift_weights(weights: Array, amount: float) -> Array:
	var out := []
	for i in weights.size():
		out.append(float(weights[i]) * (1.0 + amount * i))
	return out


# --- Margin Notes (run perks) ----------------------------------------------

func note_def(id: String) -> Dictionary:
	return Balance.section("margin_notes")["notes"].get(id, {})


## The sum of one effect over every Margin Note picked this Edition.
func note_bonus(key: String) -> float:
	var total := 0.0
	for id in notes:
		total += float(note_def(id).get("effects", {}).get(key, 0.0))
	return total


## True if reaching `at_line` should offer Margin Notes: Page 5 of a Book or the first page after
## a boss, once per page per Edition (being erased and coming back doesn't offer them again).
func notes_due(at_line: int) -> bool:
	if Daily.active:
		return false # The Daily Page's loadout is fixed.
	if at_line <= 1 or at_line <= notes_upto:
		return false
	for p in Balance.section("margin_notes").get("offer_pages", [5, 1]):
		if int(p) == page_of(at_line): # JSON numbers load as floats
			return true
	return false


## Rolls `count` different notes, weighted; notes that need a Friend only come when one is along.
func roll_notes(count := 3) -> Array[String]:
	var pool: Array[String] = []
	var weights: Array[float] = []
	for id: String in Balance.section("margin_notes")["notes"]:
		var def := note_def(id)
		if def.get("needs", "") == "friend" and Sketchbook.friend == "":
			continue
		if line < int(def.get("from_line", 0)) or (def.has("max") and notes.count(id) >= int(def["max"])):
			continue # Late treats (Second Circle) only come deep into a run, and only so many times.
		pool.append(id)
		weights.append(float(def.get("weight", 1.0)))
	var out: Array[String] = []
	while out.size() < count and not pool.is_empty():
		var total := 0.0
		for wt in weights:
			total += wt
		var roll := randf() * total
		var i := 0
		while i < pool.size() - 1 and roll > weights[i]:
			roll -= weights[i]
			i += 1
		out.append(pool[i])
		pool.remove_at(i)
		weights.remove_at(i)
	return out


## Offers Margin Notes for `at_line` (the UI shows the picker; headless runs pick at once).
func offer_notes(at_line: int) -> void:
	notes_upto = at_line
	var choices := roll_notes(int(Balance.section("margin_notes").get("choices", 3)))
	if choices.is_empty():
		return
	if DisplayServer.get_name() == "headless" or notes_offered.get_connections().is_empty():
		take_note(auto_note(choices))
	else:
		notes_offered.emit(choices)


## The note picked for you if you don't choose: the kind you've picked most, else the first;
## never one that costs max HP while another choice doesn't (stacked, those left 90 HP).
func auto_note(choices: Array) -> String:
	var safe := choices.filter(func(id: String) -> bool: return float(note_def(id).get("effects", {}).get("max_hp", 0.0)) >= 0.0)
	if not safe.is_empty():
		choices = safe
	var best: String = choices[0]
	var best_n := 0
	for id: String in choices:
		var n := notes.count(id)
		if n > best_n:
			best = id
			best_n = n
	return best


func take_note(id: String) -> void:
	if note_def(id).is_empty():
		return
	notes.append(id)
	recalculate()
	notes_changed.emit()
	announce("Margin Note: %s" % String(note_def(id)["name"]), {"kind": "note", "id": id})


# --- Book stars ---------------------------------------------------------------

## The boss of this Book was just beaten: hand out the stars earned (each only once, ever).
func boss_beaten_stars() -> Array[String]:
	if Daily.active:
		return []
	var book := book_of(line)
	var cfg := Balance.section("book_stars")
	var got: Array[String] = []
	var earned := ["boss"]
	if not erased_in_book:
		earned.append("clean")
	if hp >= max_hp * float(cfg.get("healthy_hp", 0.5)):
		earned.append("healthy")
	for id: String in earned:
		if Sketchbook.award_star(book, id, track):
			got.append(id)
	return got


# --- The path fork --------------------------------------------------------

func path_def(id: String) -> Dictionary:
	return Balance.section("page_paths").get("paths", {}).get(id, {})


## A value of this page's path (`key` in its balance.json entry), or `fallback` with no path.
func path_value(key: String, fallback: float) -> float:
	return float(path_def(path).get(key, fallback))


## Whether the page `at_line` (about to start) opens with the path fork.
func paths_due(at_line: int) -> bool:
	if Daily.active:
		return false
	var cfg := Balance.section("page_paths")
	return at_line >= int(cfg.get("first_line", 7)) and at_line > paths_upto \
		and page_of(at_line) == int(cfg.get("fork_page", 7))


func offer_paths(at_line: int) -> void:
	paths_upto = at_line
	var choices: Array = Balance.section("page_paths").get("paths", {}).keys()
	if DisplayServer.get_name() == "headless" or paths_offered.get_connections().is_empty():
		take_path(String(choices[0]))
	else:
		paths_offered.emit(choices)


func take_path(id: String) -> void:
	path = id if not path_def(id).is_empty() else ""
	path_changed.emit(path)
	if path != "":
		announce("%s!" % String(path_def(path)["name"]), {"kind": "path", "id": path})


func clear_path() -> void:
	if path != "":
		path = ""
		path_changed.emit(path)


# --- Rarity gates ---------------------------------------------------------

## The Line this page must reach before rarity `id` can drop, merge or upgrade.
func rarity_unlock_line(id: String) -> int:
	return int(Balance.section("rarity_gates").get(id, 1))


## Why rarity tier `tier` is still locked on this page, or "" if it's open.
func rarity_lock_reason(tier: int) -> String:
	var r := Balance.rarity_at(tier)
	var id := String(r["id"])
	var gates := Balance.section("rarity_gates")
	if id == "mythic" and bool(gates.get("mythic_needs_new_page", false)) and Sketchbook.pages < 2:
		return "%s after your first New Edition" % r["name"]
	if page_best < rarity_unlock_line(id):
		return "%s from %s" % [r["name"], page_words(rarity_unlock_line(id))]
	return ""


## The rarest tier that can turn up on this page right now.
func rarity_cap() -> int:
	var cap := 0
	for i in range(1, Balance.rarity_count()):
		if rarity_lock_reason(i) != "":
			break
		cap = i
	return cap


## `weights` with the still-locked rarities taken out (the rest keep their odds).
func gated_weights(weights: Array) -> Array:
	var cap := rarity_cap()
	var out := []
	for i in weights.size():
		out.append(float(weights[i]) if i <= cap else 0.0)
	return out


## Weapon types that can drop: a new family joins from its `first_line` (reached in any Edition).
## Volume 2's weapons ("volume": 2) count only Lines reached on Volume 2.
func weapon_types() -> Array:
	var reached := maxi(Sketchbook.best_line_ever, line)
	var reached_v2 := maxi(Sketchbook.track_best(TRACK_V2), line if track == TRACK_V2 else 0)
	return Balance.section("shop")["weapon_types"].filter(func(t: String) -> bool:
		var def := Balance.weapon(t)
		return int(def.get("first_line", 1)) <= (reached_v2 if int(def.get("volume", 1)) == 2 else reached))


## The first time a page unlocks a weapon family, say so (once ever).
func announce_new_weapons() -> void:
	var fams: Array[String] = []
	for t: String in Balance.section("shop")["weapon_types"]:
		var def := Balance.weapon(t)
		var fam := String(def.get("family", ""))
		if int(def.get("volume", 1)) == 2 and track != TRACK_V2:
			continue
		if int(def.get("first_line", 1)) <= line and int(def.get("first_line", 1)) > 1 and not fam in fams \
				and Sketchbook.stat_value("family_" + fam) == 0:
			fams.append(fam)
	for fam in fams:
		Sketchbook.bump("family_" + fam)
		var names: Array[String] = []
		var shown: Array = []
		for t: String in Balance.section("shop")["weapon_types"]:
			if Balance.weapon_family(t) == fam:
				names.append(String(Balance.weapon(t)["name"]))
				shown.append({"type": t, "rarity": "common"})
		announce("New weapons can drop now: %s!" % ", ".join(names), {"kind": "unlock", "weapons": shown})
	# Space weapons belong to families seen long before, so they get their own announcement.
	var space: Array[String] = []
	var space_shown: Array = []
	for t: String in Balance.section("shop")["weapon_types"]:
		var def := Balance.weapon(t)
		if def.get("space", false) and int(def.get("first_line", 1)) <= line:
			space.append(String(def["name"]))
			space_shown.append({"type": t, "rarity": "common"})
	if not space.is_empty() and Sketchbook.stat_value("set_space") == 0:
		Sketchbook.bump("set_space")
		announce("Space weapons can drop now: %s!" % ", ".join(space), {"kind": "unlock", "weapons": space_shown})


## A random weapon type with a rarity picked from `weights` (one per rarity tier).
## Rarities this page hasn't unlocked yet never roll. The type leans a little to a merge on
## the way (`loot.type_lean`, see pick_type()).
func roll_weapon(weights: Array) -> Dictionary:
	var lean := float(Balance.section("loot").get("type_lean", 0.0))
	weights = gated_weights(weights)
	var total := 0.0
	for x in weights:
		total += float(x)
	if total <= 0.0:
		var top: String = Balance.rarity_at(rarity_cap())["id"]
		return make_weapon(pick_type(top, lean), top)
	var roll := randf() * total
	var tier := 0
	for i in weights.size():
		roll -= float(weights[i])
		if roll < 0.0:
			tier = i
			break
	var rid: String = Balance.rarity_at(tier)["id"]
	return make_weapon(pick_type(rid, lean), rid)


func weapon_name(w: Dictionary) -> String:
	return "%s %s" % [Balance.rarity(w["rarity"])["name"], weapon_type_name(String(w["type"]))]


func weapon_type_name(type_id: String) -> String:
	return String(Balance.weapon(type_id).get("name", type_id.capitalize()))


func weapon_family(w: Dictionary) -> String:
	return Balance.weapon_family(String(w["type"]))


## The weapon's element ("" for plain ink).
func weapon_element(w: Dictionary) -> String:
	var own := String(Balance.weapon(String(w["type"])).get("element", ""))
	if own != "":
		return own
	for kind: String in w.get("stickers", []):
		var e := String(sticker_def(kind).get("element", ""))
		if e != "":
			return e # The first element sticker on a plain weapon.
	return ""


## How far a weapon reaches: the type's base range; bows and staffs reach further with rarity.
func weapon_range(w: Dictionary) -> float:
	var base := float(Balance.weapon(w["type"])["range"])
	var extra := 1.0 + trait_value(w, "range")
	if weapon_family(w) in ["blade", "flame"]:
		return base * float(perk(w).get("reach_mult", 1.0)) * extra
	return base * float(Balance.rarity(w["rarity"]).get("range_mult", 1.0)) * extra


## An Epic or Legendary weapon's special perk numbers ({} for lower rarities). Epic perks are half-strength.
func perk(w: Dictionary) -> Dictionary:
	if w.is_empty() or not w["rarity"] in ["epic", "legendary", "mythic"]:
		return {}
	var def := Balance.weapon(w["type"])
	if w["rarity"] == "mythic":
		return def.get("mythic", def.get("legendary", {}))
	return def.get(w["rarity"], {})


## Seconds between attacks: the weapon type's base cooldown, shortened by rarity.
func weapon_cooldown(w: Dictionary) -> float:
	return float(Balance.weapon(w["type"])["cooldown"]) / float(Balance.rarity(w["rarity"]).get("speed_mult", 1.0)) \
		/ (1.0 + trait_value(w, "speed"))


func weapon_damage(w: Dictionary) -> float:
	return float(Balance.weapon(w["type"])["damage"]) * float(Balance.rarity(w["rarity"])["damage_mult"]) \
		* (1.0 + trait_value(w, "dmg")) * (1.0 + sticker_value(w, "damage"))


## Rough damage per second, used to sort weapons for "Equip best".
func weapon_power(w: Dictionary) -> float:
	return weapon_damage(w) / weapon_cooldown(w)


## Adds a weapon to the collection and puts it in an empty ring slot if there is one.
func add_weapon(w: Dictionary) -> void:
	weapons.append(w)
	if w["rarity"] == "legendary" and Sketchbook.stat_value("legendary") == 0:
		Sketchbook.bump("legendary")
	var empty := _empty_slot()
	if empty >= 0:
		equipped[empty] = w
	loadout_changed.emit()


func slot_of(w: Dictionary) -> int:
	for i in equipped.size():
		if not equipped[i].is_empty() and equipped[i]["id"] == w["id"]:
			return i
	return -1


func spare_weapons() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for w in weapons:
		if slot_of(w) < 0:
			out.append(w)
	return out


## Puts `w` in ring slot `slot`. If `w` was in another slot, the two swap places;
## otherwise whatever was in `slot` goes back to the Margin.
func equip(w: Dictionary, slot: int) -> void:
	var from := slot_of(w)
	var previous := equipped[slot]
	equipped[slot] = w
	if from >= 0 and from != slot:
		equipped[from] = previous
	loadout_changed.emit()


func unequip(w: Dictionary) -> void:
	var slot := slot_of(w)
	if slot >= 0:
		equipped[slot] = {}
		loadout_changed.emit()


## Fills the ring with the strongest weapons owned.
func equip_best() -> void:
	var sorted := weapons.duplicate()
	sorted.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return weapon_power(a) > weapon_power(b))
	for i in equipped.size():
		equipped[i] = sorted[i] if i < sorted.size() else {}
	loadout_changed.emit()


func _empty_slot() -> int:
	for i in equipped.size():
		if equipped[i].is_empty():
			return i
	return -1


# --- Pencil Case: the Sharpener, merging, boss loot --------------------------
# Shavings buy weapons at the Sharpener: a random weapon from the types unlocked so far, its
# rarity rolled from `sharpener.weights`, leaning rarer with each Book this Edition reached and
# never above rarity_cap(). The price grows with every buy and starts over at a New Edition.
# A weapon only goes up a rarity by merging (merge()); shavings never raise one.

## The Sharpener's price for buy number `n` this Edition (default: the next one).
func sharpener_price(n := -1) -> int:
	var cfg := Balance.section("sharpener")
	var k := mini(sharpened if n < 0 else n, 300) # Far past any real Edition; keeps the number finite.
	var price := float(cfg["base"]) * pow(float(cfg["growth"]), k) * (1.0 - Sketchbook.bonus("upgrade_discount") / 100.0)
	return maxi(1, SaveFile.count(round(price)))


func can_sharpen() -> bool:
	return shavings >= sharpener_price() and not weapon_types().is_empty()


## The Sharpener's rarity odds right now, one share per rarity tier (they sum to 1). Each Book
## this Edition reached past the first shifts them rarer (`book_luck`) and locked tiers are 0.
## (The type it picks leans to merges on the way: see pick_type().)
func sharpener_odds() -> Array:
	var cfg := Balance.section("sharpener")
	var books := mini(book_of(page_best) - 1, int(cfg.get("max_books", 12)))
	var weights := shift_weights(cfg["weights"], float(cfg.get("book_luck", 0.0)) * books + Sketchbook.bonus("loot_luck") / 100.0)
	weights = gated_weights(weights)
	var total := 0.0
	for x in weights:
		total += float(x)
	var out := []
	for i in Balance.rarity_count():
		out.append(float(weights[i]) / total if i < weights.size() and total > 0.0 else 0.0)
	return out


## How many weapons of `type_id` and `rarity_id` you own (ring and Margin).
func copies_of(type_id: String, rarity_id: String) -> int:
	var n := 0
	for w in weapons:
		if String(w["type"]) == type_id and w["rarity"] == rarity_id:
			n += 1
	return n


## The types a new weapon of `rarity_id` could complete a merge with, as {type: weight}:
## types you hold 1 or 2 of at that rarity (2 weighs double: that's the third copy), and
## double again if one of them is in the ring. Empty when nothing is on the way.
func merge_wants(rarity_id: String) -> Dictionary:
	var types := weapon_types()
	var out := {}
	for w in weapons:
		if w["rarity"] != rarity_id or not String(w["type"]) in types or out.has(w["type"]):
			continue
		var held := copies_of(String(w["type"]), rarity_id) % 3
		if held == 0:
			continue
		var ring := false
		for e in equipped:
			if not e.is_empty() and e["type"] == w["type"] and e["rarity"] == rarity_id:
				ring = true
		out[w["type"]] = float(held) * (2.0 if ring else 1.0)
	return out


## A weapon type for a new weapon of `rarity_id`: with chance `lean` one that completes a merge on
## the way (merge_wants(), weighted), else any type that can drop.
func pick_type(rarity_id: String, lean: float) -> String:
	var types := weapon_types()
	var wants := merge_wants(rarity_id)
	if not wants.is_empty() and randf() < lean:
		var total := 0.0
		for t: String in wants:
			total += float(wants[t])
		var roll := randf() * total
		for t: String in wants:
			roll -= float(wants[t])
			if roll < 0.0:
				return t
		return String(wants.keys().back())
	return String(types.pick_random())


## Buys one weapon from the Sharpener: spends the price, counts the buy and adds the weapon (to
## an empty ring slot, else the Margin). Returns it, or {} if the shavings are short. The
## Pencil Case passes `cheer` false and celebrates the find itself once its reveal is done.
func sharpen(cheer := true) -> Dictionary:
	if not can_sharpen() or not spend(sharpener_price()):
		return {}
	sharpened += 1
	var odds := sharpener_odds()
	var roll := randf()
	var tier := 0
	for i in odds.size():
		roll -= float(odds[i])
		if roll < 0.0 and float(odds[i]) > 0.0:
			tier = i
			break
	var rid: String = Balance.rarity_at(tier)["id"]
	var w := make_weapon(pick_type(rid, float(Balance.section("sharpener").get("type_lean", 0.0))), rid)
	add_weapon(w)
	loot_changed.emit()
	Sketchbook.bump("sharpened")
	if cheer:
		celebrate(w)
	return w


# --- Stickers -----------------------------------------------------------------

func sticker_def(kind: String) -> Dictionary:
	return Balance.section("stickers")["kinds"].get(kind, {})


## How many stickers `w` can carry (by rarity).
func sticker_slots(w: Dictionary) -> int:
	var slots: Array = Balance.section("stickers")["slots"]
	return int(slots[mini(Balance.rarity_index(w["rarity"]), slots.size() - 1)])


## The sum of one effect (crit, damage, double, charge, heal_on_kill) over `w`'s stickers.
func sticker_value(w: Dictionary, key: String) -> float:
	var total := 0.0
	for kind: String in w.get("stickers", []):
		total += float(sticker_def(kind).get(key, 0.0))
	return total


func add_sticker(kind: String) -> void:
	stickers[kind] = int(stickers.get(kind, 0)) + 1
	stickers_changed.emit()
	announce("New sticker: %s!" % String(sticker_def(kind).get("name", kind)), {"kind": "sticker", "id": kind})
	request_hint("sticker")


## A random sticker kind.
func roll_sticker() -> String:
	return String(Balance.section("stickers")["kinds"].keys().filter(func(k: String) -> bool: return not k.begins_with("_")).pick_random())


## Sticks a loose sticker onto `w`. False if there's none of that kind or no free slot.
func stick(w: Dictionary, kind: String) -> bool:
	if int(stickers.get(kind, 0)) <= 0:
		return false
	if not w.has("stickers"):
		w["stickers"] = []
	if w["stickers"].size() >= sticker_slots(w):
		return false
	stickers[kind] = int(stickers[kind]) - 1
	if stickers[kind] <= 0:
		stickers.erase(kind)
	w["stickers"].append(kind)
	Audio.play("tap", 0.0)
	stickers_changed.emit()
	loadout_changed.emit()
	return true


## Peels sticker number `index` off `w` back onto the sheet.
func peel(w: Dictionary, index: int) -> bool:
	var list: Array = w.get("stickers", [])
	if index < 0 or index >= list.size():
		return false
	var kind := String(list[index])
	list.remove_at(index)
	stickers[kind] = int(stickers.get(kind, 0)) + 1
	Audio.play("page", 0.0)
	stickers_changed.emit()
	loadout_changed.emit()
	return true


# --- Gems -----------------------------------------------------------------------
# A gem is a "kind:tier" key ("ruby:2" = a Polished Ruby). Loose ones live in the gem pouch
# (Sketchbook.gems, kept forever); socketed ones in w["gems"]. They come back to the pouch
# when their weapon goes (merged away, or a New Edition).

func gem_def(kind: String) -> Dictionary:
	return Balance.section("gems")["kinds"].get(kind, {})


static func gem_kind(key: String) -> String:
	return key.get_slice(":", 0)


static func gem_tier(key: String) -> int:
	return int(key.get_slice(":", 1))


func gem_valid(key: String) -> bool:
	return not gem_def(gem_kind(key)).is_empty() and gem_tier(key) >= 1 \
		and gem_tier(key) <= Balance.section("gems")["tiers"].size()


## "Polished Ruby".
func gem_name(key: String) -> String:
	var tiers: Array = Balance.section("gems")["tiers"]
	return "%s %s" % [tiers[clampi(gem_tier(key) - 1, 0, tiers.size() - 1)], gem_def(gem_kind(key)).get("name", gem_kind(key))]


func gem_color(key: String) -> Color:
	return Color(String(gem_def(gem_kind(key)).get("color", "888888")))


## The gem's effect strength at its tier.
func gem_effect_value(key: String) -> float:
	var values: Array = gem_def(gem_kind(key)).get("values", [0.0])
	return float(values[clampi(gem_tier(key) - 1, 0, values.size() - 1)])


## What the gem does, e.g. "Kills can explode: 22% chance".
func gem_desc(key: String) -> String:
	var d := gem_def(gem_kind(key))
	var v := gem_effect_value(key)
	var shown := "%d%%" % roundi(v * 100.0) if d.get("percent", false) else ("%d" % int(v) if v == floorf(v) else "%.1f" % v)
	return String(d.get("desc", "")).replace("{v}", shown)


func gem_sockets(w: Dictionary) -> int:
	var sockets: Array = Balance.section("gems")["sockets"]
	return 0 if w.is_empty() else int(sockets[mini(Balance.rarity_index(w["rarity"]), sockets.size() - 1)])


## The highest gem tier `w` can hold.
func gem_max_tier(w: Dictionary) -> int:
	var tiers: Array = Balance.section("gems")["max_tier"]
	return 0 if w.is_empty() else int(tiers[mini(Balance.rarity_index(w["rarity"]), tiers.size() - 1)])


## The sum of one gem effect (explode, freeze, chain, execute, charge) over `w`'s gems.
func gem_value(w: Dictionary, effect: String) -> float:
	var total := 0.0
	for key: String in w.get("gems", []):
		if String(gem_def(gem_kind(key)).get("effect", "")) == effect:
			total += gem_effect_value(key)
	return total


func add_gem(key: String, quiet := false) -> void:
	Sketchbook.gems[key] = int(Sketchbook.gems.get(key, 0)) + 1
	Sketchbook.gems_changed.emit()
	if not quiet:
		announce("New gem: %s!" % gem_name(key), {"kind": "gem", "key": key})
		request_hint("gem")


## A random Chipped gem.
func roll_gem() -> String:
	var kinds: Array = Balance.section("gems")["kinds"].keys()
	return "%s:1" % String(kinds.pick_random())


## Can `key` go into `w` right now? "" if yes, else why not.
func socket_block(w: Dictionary, key: String) -> String:
	if int(Sketchbook.gems.get(key, 0)) <= 0:
		return "You don't have one."
	if w.get("gems", []).size() >= gem_sockets(w):
		return "No free socket." if gem_sockets(w) > 0 else "Only Epic and better weapons have sockets."
	if gem_tier(key) > gem_max_tier(w):
		return "Too strong for a %s weapon." % Balance.rarity(w["rarity"])["name"]
	return ""


func socket(w: Dictionary, key: String) -> bool:
	if socket_block(w, key) != "":
		return false
	if not w.has("gems"):
		w["gems"] = []
	_take_gem(key)
	w["gems"].append(key)
	Audio.play("discover", 0.0)
	Sketchbook.gems_changed.emit()
	loadout_changed.emit()
	return true


## Takes gem number `index` out of `w` back into the pouch.
func unsocket(w: Dictionary, index: int) -> bool:
	var list: Array = w.get("gems", [])
	if index < 0 or index >= list.size():
		return false
	var key := String(list[index])
	list.remove_at(index)
	add_gem(key, true)
	Audio.play("tap", 0.0)
	loadout_changed.emit()
	return true


## Merges 3 of `key` in the pouch into 1 of the next tier.
func merge_gems(key: String) -> bool:
	var need := int(Balance.section("gems")["merge"])
	if int(Sketchbook.gems.get(key, 0)) < need or gem_tier(key) >= Balance.section("gems")["tiers"].size():
		return false
	for i in need:
		_take_gem(key)
	var up := "%s:%d" % [gem_kind(key), gem_tier(key) + 1]
	add_gem(up, true)
	Audio.play("upgrade", 0.0)
	announce("Merged into a %s!" % gem_name(up), {"kind": "gem", "key": up, "merged": true})
	return true


func _take_gem(key: String) -> void:
	Sketchbook.gems[key] = int(Sketchbook.gems.get(key, 0)) - 1
	if Sketchbook.gems[key] <= 0:
		Sketchbook.gems.erase(key)


## Puts `w`'s gems back in the pouch (the weapon is going away).
func return_gems(w: Dictionary) -> void:
	for key: String in w.get("gems", []):
		add_gem(key, true)
	w["gems"] = []


## How many gems are in the pouch.
func gem_count() -> int:
	var n := 0
	for key in Sketchbook.gems:
		n += int(Sketchbook.gems[key])
	return n


## Stickers best first for "Auto" (the Margin's wand): raw damage, then the extra attacks and
## crits, then an element, then the skill and the healing.
const STICKER_RANK := ["gold_star", "double_tap", "lucky_star", "fire", "bolt", "snowflake", "battery", "fangs"]


## The sticker kind "Auto" would put on `w` next from the loose ones, or "" (none fits or none left).
## An element sticker only goes on a weapon with no element yet (a second one does nothing).
func best_sticker_for(w: Dictionary) -> String:
	if w.get("stickers", []).size() >= sticker_slots(w):
		return ""
	var kinds: Array = STICKER_RANK.duplicate()
	for kind: String in stickers:
		if not kind in kinds:
			kinds.append(kind)
	for kind: String in kinds:
		if int(stickers.get(kind, 0)) <= 0:
			continue
		if String(sticker_def(kind).get("element", "")) != "" and weapon_element(w) != "":
			continue
		return kind
	return ""


## The gem "Auto" would set in `w` next from the pouch, or "": the highest tier that fits.
func best_gem_for(w: Dictionary) -> String:
	var best := ""
	for key: String in Sketchbook.gems:
		if socket_block(w, key) != "":
			continue
		if best == "" or gem_tier(key) > gem_tier(best) or (gem_tier(key) == gem_tier(best) and key < best):
			best = key
	return best


## "Auto": fills the ring weapons' empty sticker slots and gem sockets with the best loose
## stickers and gems, strongest weapon first. Nothing already on is moved. Returns how many went on.
func auto_kit() -> int:
	var ring: Array = equipped.filter(func(w: Dictionary) -> bool: return not w.is_empty())
	ring.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return weapon_power(a) > weapon_power(b))
	var n := 0
	for w: Dictionary in ring:
		var kind := best_sticker_for(w)
		while kind != "" and stick(w, kind):
			n += 1
			kind = best_sticker_for(w)
		var key := best_gem_for(w)
		while key != "" and socket(w, key):
			n += 1
			key = best_gem_for(w)
	return n


## True if "Auto" would put something on.
func auto_kit_ready() -> bool:
	for w: Dictionary in equipped:
		if not w.is_empty() and (best_sticker_for(w) != "" or best_gem_for(w) != ""):
			return true
	return false


## Rolls the gem drop for a beaten Scribble ("boss" or "elite").
func roll_gem_drop(kind_key: String) -> String:
	var cfg := Balance.section("gems")
	if line < int(cfg.get("first_line", 1)) or randf() >= float(cfg["drops"].get(kind_key, 0.0)):
		return ""
	var key := roll_gem()
	add_gem(key)
	return key


## Why `w` can't go up a rarity yet ("" if it can, or if it's simply at the top).
func next_rarity_lock(w: Dictionary) -> String:
	var next := Balance.rarity_index(w["rarity"]) + 1
	if next >= Balance.rarity_count():
		return ""
	return rarity_lock_reason(next)


## The two copies `w` would eat in a merge: weapons of the same type and rarity, spares first
## (the weakest first), then copies in the ring (three of one kind often all sit in the ring).
## Fewer than two means it can't merge yet.
func merge_partners(w: Dictionary) -> Array[Dictionary]:
	var pool: Array[Dictionary] = []
	for other in weapons:
		if other["id"] != w["id"] and other["rarity"] == w["rarity"] and other["type"] == w["type"]:
			pool.append(other)
	pool.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if (slot_of(a) >= 0) != (slot_of(b) >= 0):
			return slot_of(a) < 0
		return weapon_power(a) < weapon_power(b))
	return pool.slice(0, 2)


func can_merge(w: Dictionary) -> bool:
	return not w.is_empty() and Balance.rarity_index(w["rarity"]) < Balance.rarity_count() - 1 \
		and next_rarity_lock(w) == "" and merge_partners(w).size() == 2


## Merges: `w` eats two copies (same type and rarity) and goes up one rarity. A copy eaten
## from the ring leaves its slot to `w` (if `w` was a spare) or empty.
func merge(w: Dictionary) -> bool:
	if not can_merge(w):
		return false
	for other in merge_partners(w):
		for kind: String in other.get("stickers", []):
			stickers[kind] = int(stickers.get(kind, 0)) + 1 # Its stickers go back on the sheet.
		return_gems(other)
		var slot := slot_of(other)
		if slot >= 0:
			equipped[slot] = w if slot_of(w) < 0 else {}
		weapons.erase(other)
	w["rarity"] = Balance.rarity_at(Balance.rarity_index(w["rarity"]) + 1)["id"]
	fill_traits(w)
	loadout_changed.emit()
	Audio.play("upgrade", 0.0)
	announce("Merged into a %s!" % weapon_name(w), {"kind": "merge", "weapon": w.duplicate()})
	Sketchbook.bump("rarity_ups")
	celebrate(w)
	if w["rarity"] == "legendary" and Sketchbook.stat_value("legendary") == 0:
		Sketchbook.bump("legendary")
	return true


## The best weapon that could merge right now (for hints, badges and the sim), or {}.
## Ring weapons come first: they're the ones worth raising.
func any_mergeable() -> Dictionary:
	var best: Dictionary = {}
	for w in weapons:
		if can_merge(w) and (best.is_empty() or (slot_of(w) >= 0 and slot_of(best) < 0)
				or (slot_of(w) >= 0) == (slot_of(best) >= 0) and weapon_power(w) > weapon_power(best)):
			best = w
	return best


## A boss dropped loot: it goes straight to the ring (empty slots) or the Margin.
func add_boss_loot(count: int, weights: Array) -> Array[Dictionary]:
	var got: Array[Dictionary] = []
	for i in count:
		var w := roll_weapon(weights)
		add_weapon(w)
		got.append(w)
		celebrate(w)
	loot_changed.emit()
	request_hint("loot")
	return got


## Old saves: loot that was waiting in the Pencil Case joins the weapons.
func keep_loot() -> void:
	if pending_loot.is_empty():
		return
	for w in pending_loot:
		add_weapon(w)
	pending_loot.clear()
	loot_changed.emit()


## A world boss beaten for the first time ever leaves one guaranteed showcase drop of
## its rarity (`showcase` on the boss). Returns it, or {} if it was already given.
func showcase_drop(boss_id: String) -> Dictionary:
	var rarity := String(Balance.enemy(boss_id).get("showcase", ""))
	var key := "showcase_" + boss_id
	if rarity == "" or Sketchbook.stat_value(key) > 0:
		return {}
	Sketchbook.bump(key)
	var types: Array = weapon_types()
	var w := make_weapon(types.pick_random(), rarity)
	w["showcase"] = true
	add_weapon(w)
	loot_changed.emit()
	celebrate(w)
	return w


## A big find: Legendary and Mythic always get the full-screen reveal, an Epic only the
## first time ever.
func celebrate(w: Dictionary) -> void:
	var tier := Balance.rarity_index(w["rarity"])
	if tier >= Balance.rarity_index("legendary"):
		rare_find.emit(w)
	elif w["rarity"] == "epic" and Sketchbook.stat_value("epic") == 0:
		Sketchbook.bump("epic")
		rare_find.emit(w)


## Boss loot rarity odds: deeper milestones lean toward rarer tiers.
func boss_loot_weights() -> Array:
	var loot := Balance.section("loot")
	var tier := maxi(1, line / int(loot["boss_every"]))
	return shift_weights(loot["boss_weights"], float(loot["boss_tier_luck"]) * (tier - 1) + Sketchbook.bonus("loot_luck") / 100.0)


## Smudge drop odds, with the Lucky Loot upgrade.
func smudge_loot_weights() -> Array:
	return shift_weights(Balance.section("loot")["miniboss_weights"], Sketchbook.bonus("loot_luck") / 100.0)


# --- Saving ----------------------------------------------------------------

## Ink paid out for flipping to a New Page now: nothing before Line 10, then it grows
## with how far this page got, so pushing further before flipping pays more.
func new_page_ink() -> int:
	var np := Balance.section("new_page")
	var curve := func(at: int) -> float:
		var past := at - int(np["min_line"]) + 1
		return 0.0 if past <= 0 else float(np["ink_base"]) * pow(past, float(np["ink_exponent"]))
	# An Edition that started at Volume 2 (Line 121) is paid what its climb adds to the curve,
	# so flipping right away pays nothing.
	return SaveFile.count(round((curve.call(page_best) - curve.call(edition_from)) * Sketchbook.mult("ink_mult")))


## Shows a tutorial hint the first time it applies.
func request_hint(id: String) -> void:
	if HINTS.has(id):
		show_note_once(id, HINTS[id])


const VOLUME_1_END := {
	"title": "The End of Volume 1",
	"panels": [{"art": "inkwell_found"}, {"art": "unfinished"}, {"art": "lid"}, {"art": "soak"}],
	"footer": "",
	"button": "Carry on",
}
## The same page the first time, ending on the choice of two books (see VolumeChoice).
const VOLUME_1_CHOICE := {
	"title": "The End of Volume 1",
	"panels": [{"art": "inkwell_found"}, {"art": "unfinished"}, {"art": "lid"}, {"art": "soak"}],
	"choice": true,
}


## Players who beat the Ink Kraken before Volume 2 existed get the choice once (just the books).
func offer_volume_choice() -> void:
	if volume_2_open() and not "volume_choice" in Sketchbook.hints_seen and not Daily.active:
		story_page_requested.emit({"title": "", "panels": [], "choice": true})


## A world's boss was just beaten: the first time ever, its Book's closing strip (and after
## the Ink Kraken, the end of Volume 1 once the strip is done). Called by the battlefield.
func boss_story(boss_id: String, at := Vector2(-1, -1)) -> void:
	# Bookshop outfits earned by beating this boss (once ever, so a boss back on The Last Page
	# gives nothing new).
	for oid: String in Store.earn_for_boss(boss_id):
		announce("New outfit: %s! Wear it in the Bookshop." % String(Store.outfit(oid).get("name", oid)), {"kind": "outfit", "id": oid})
	# Volume 2: the boss's lost colour comes back (its `found_colour`, or its world's), and with it a
	# new Doodle ink. Before the world's strip, so the strip waits for the drip.
	if track == TRACK_V2 and not Daily.active:
		var colour := FoundColours.of_boss(boss_id)
		if colour != "" and FoundColours.find(colour):
			colour_found.emit(colour, at)
	for w: Dictionary in Balance.data.get("worlds", []):
		if String(w.get("boss", "")) != boss_id or bool(w.get("endless", false)):
			continue
		var page := {}
		if boss_id == "ink_kraken" and not "volume_1_end" in Sketchbook.hints_seen:
			Sketchbook.hints_seen.append("volume_1_end")
			page = VOLUME_1_CHOICE
		if not show_strip_once("outro_" + String(w["id"]), {"kind": "outro", "world": String(w["id"]), "then": page}) and not page.is_empty():
			story_page_requested.emit(page)
		return


## Shows a Book's comic strip once ever, remembered by `id`; false if it was seen already.
func show_strip_once(id: String, strip: Dictionary) -> bool:
	if id in Sketchbook.hints_seen or Daily.active or Daily.swapping:
		return false
	Sketchbook.hints_seen.append(id)
	story_strip_requested.emit(strip)
	return true


## Shows a sticky note (tip or story) once ever, remembered by `id`.
func show_note_once(id: String, text: String) -> void:
	if id in Sketchbook.hints_seen or Daily.active or Daily.swapping:
		return
	Sketchbook.hints_seen.append(id)
	hint_requested.emit(id, text)


## The notebook world a Line belongs to: lined paper, then graph paper, a napkin, sticky notes.
## On a track (default: the one you're on): Volume 1 then The Last Page, or Volume 1's Books
## then Volume 2's (worlds with "volume": 2). Returns an index into `worlds`.
func world_index(at_line: int, on_track := "") -> int:
	if Daily.active:
		return Daily.world_index() # The Daily Page stays on its Book's paper.
	var t := track if on_track == "" else on_track
	var worlds: Array = Balance.data.get("worlds", [])
	var idx := 0
	for i in worlds.size():
		if on_track_world(worlds[i], t) and at_line >= int(worlds[i]["from_line"]):
			idx = i
	return idx


## Whether world `w` is part of track `t`: Volume 2's Books only on Volume 2, the endless page
## only on Volume 1.
static func on_track_world(w: Dictionary, t: String) -> bool:
	if int(w.get("volume", 1)) == 2:
		return t == TRACK_V2
	return t != TRACK_V2 or not bool(w.get("endless", false))


## Which Volume a world id belongs to (1 unless its world says "volume": 2).
static func world_volume(world_id: Variant) -> int:
	if not world_id is String:
		return 1
	for w: Dictionary in Balance.data.get("worlds", []):
		if String(w.get("id", "")) == world_id:
			return int(w.get("volume", 1))
	return 1


## The Line a fresh Edition (and the floor of a setback) starts on: 1, or 121 on Volume 2.
func first_line() -> int:
	return VOLUME_2_LINE if track == TRACK_V2 else 1


static func other_track(t: String) -> String:
	return TRACK_V1 if t == TRACK_V2 else TRACK_V2


## Volume 2 opens once the Ink Kraken has fallen (in any Edition).
func volume_2_open() -> bool:
	return Sketchbook.track_best(TRACK_V1) >= VOLUME_2_LINE or Sketchbook.track_best(TRACK_V2) >= VOLUME_2_LINE


## The track's place, to park it while on the other one.
func _place() -> Dictionary:
	return {"line": line, "best_line": best_line, "notes_upto": notes_upto, "paths_upto": paths_upto,
		"path": path, "erased_in_book": erased_in_book}


## Moves to track `t` (from the choice after Book 12, or the Bookshelf's switch). This track's
## place is parked and the other's comes back (Volume 2's first time: Book 13, Page 1). The
## Edition itself (weapons, shavings, Margin Notes) comes along. False if nothing changed.
func switch_track(t: String) -> bool:
	if t == track or t not in [TRACK_V1, TRACK_V2] or not volume_2_open() or Daily.active:
		return false
	var there := parked
	parked = _place()
	track = t
	if there.is_empty():
		there = {"line": VOLUME_2_LINE} # Book 13's first page, or the start of The Last Page.
	line = maxi(first_line(), SaveFile.num(there.get("line"), first_line()))
	best_line = maxi(line, SaveFile.num(there.get("best_line"), line))
	page_best = maxi(page_best, line)
	notes_upto = SaveFile.num(there.get("notes_upto"), 0)
	paths_upto = SaveFile.num(there.get("paths_upto"), 0)
	erased_in_book = SaveFile.flag(there.get("erased_in_book"))
	path = SaveFile.text(there.get("path"))
	if path_def(path).is_empty():
		path = ""
	hp = max_hp
	Sketchbook.note_best(track, line)
	track_changed.emit(track)
	line_changed.emit(line)
	hp_changed.emit(hp, max_hp)
	page_started.emit()
	return true


## The choice after the Ink Kraken: keep going on The Last Page or open Volume 2.
func choose_track(t: String) -> void:
	if not "volume_choice" in Sketchbook.hints_seen:
		Sketchbook.hints_seen.append("volume_choice")
	if not switch_track(t):
		page_started.emit() # Saves the choice; the page carries on.


## Books and Pages: the code counts Lines (1, 2, 3...), the player sees Books of 10 Pages.
## Line 14 is "Book 2 · Page 4". Every Book's last page (10, 20...) is its boss.
const PAGES_PER_BOOK := 10

static func book_of(at_line: int) -> int:
	return (maxi(at_line, 1) - 1) / PAGES_PER_BOOK + 1


static func page_of(at_line: int) -> int:
	return (maxi(at_line, 1) - 1) % PAGES_PER_BOOK + 1


## "Book 2 · Page 4"
static func page_label(at_line: int) -> String:
	return "Book %d · Page %d" % [book_of(at_line), page_of(at_line)]


## "Book 2, Page 4", for inside a sentence.
static func page_words(at_line: int) -> String:
	return "Book %d, Page %d" % [book_of(at_line), page_of(at_line)]


## The prestige run count as a book edition: 1 -> "1st Edition", 2 -> "2nd Edition".
static func edition_name(n: int) -> String:
	var suffix := "th"
	if n % 100 < 11 or n % 100 > 13:
		suffix = {1: "st", 2: "nd", 3: "rd"}.get(n % 10, "th")
	return "%d%s Edition" % [n, suffix]


func world(at_line := -1, on_track := "") -> Dictionary:
	var worlds: Array = Balance.data.get("worlds", [])
	return {} if worlds.is_empty() else worlds[world_index(line if at_line < 0 else at_line, on_track)]


func to_dict() -> Dictionary:
	var slots: Array = []
	for w in equipped:
		slots.append(-1 if w.is_empty() else int(w["id"]))
	return {"line": line, "best_line": best_line, "page_best": page_best, "shavings": shavings, "hp": hp,
		"weapons": weapons, "equipped": slots, "next_weapon_id": _next_weapon_id, "stickers": stickers,
		"notes": notes, "notes_upto": notes_upto, "path": path, "paths_upto": paths_upto, "erased_in_book": erased_in_book,
		"track": track, "parked": parked, "edition_from": edition_from, "sharpened": sharpened}


## Takes in a saved page. Wrong types read as defaults and broken weapons are dropped.
func from_dict(d: Dictionary) -> void:
	# Saves from before Volume 2 are on Volume 1 (The Last Page past Line 120), as they were.
	track = SaveFile.text(d.get("track"), TRACK_V1)
	if track not in [TRACK_V1, TRACK_V2]:
		track = TRACK_V1
	parked = SaveFile.dict(d.get("parked"))
	edition_from = clampi(SaveFile.num(d.get("edition_from"), 1), 1, VOLUME_2_LINE)
	line = maxi(first_line(), SaveFile.num(d.get("line"), 1))
	best_line = maxi(line, SaveFile.num(d.get("best_line"), line))
	page_best = maxi(1, SaveFile.num(d.get("page_best"), line))
	shavings = clampi(SaveFile.num(d.get("shavings"), 0), 0, SaveFile.MAX_COUNT)
	sharpened = clampi(SaveFile.num(d.get("sharpened"), 0), 0, 10000)
	_next_weapon_id = maxi(1, SaveFile.num(d.get("next_weapon_id"), 1))
	weapons.clear()
	for w: Variant in SaveFile.arr(d.get("weapons")):
		if _weapon_ok(w):
			weapons.append(_clean_weapon(w))
	pending_loot.clear()
	for w: Variant in SaveFile.arr(d.get("pending_loot")):
		if _weapon_ok(w):
			pending_loot.append(_clean_weapon(w))
	for w: Dictionary in weapons + pending_loot:
		_next_weapon_id = maxi(_next_weapon_id, int(w["id"]) + 1) # Never reuse an id.
	equipped.clear()
	notes.clear()
	for id: String in SaveFile.strings(d.get("notes")):
		if not note_def(id).is_empty():
			notes.append(id)
	notes_upto = SaveFile.num(d.get("notes_upto"), 0)
	paths_upto = SaveFile.num(d.get("paths_upto"), 0)
	erased_in_book = SaveFile.flag(d.get("erased_in_book"))
	path = SaveFile.text(d.get("path"))
	if path_def(path).is_empty():
		path = ""
	recalculate()
	var slots := SaveFile.arr(d.get("equipped"))
	for i in mini(slots.size(), equipped.size()):
		for w in weapons:
			if int(w["id"]) == SaveFile.num(slots[i], -1) and not w in equipped:
				equipped[i] = w
	keep_loot() # Boss loot no longer waits: older saves get theirs now.
	stickers.clear()
	var saved_stickers := SaveFile.dict(d.get("stickers"))
	for kind: Variant in saved_stickers:
		if Balance.section("stickers")["kinds"].has(kind) and SaveFile.num(saved_stickers[kind]) > 0:
			stickers[String(kind)] = SaveFile.num(saved_stickers[kind])
	hp = clampf(SaveFile.real(d.get("hp"), max_hp), 1.0, max_hp)
	line_changed.emit(line)
	shavings_changed.emit(shavings)
	hp_changed.emit(hp, max_hp)
	loadout_changed.emit()
	loot_changed.emit()
	page_started.emit()


## True if a saved weapon has an id to keep (anything else about it can be mended).
static func _weapon_ok(w: Variant) -> bool:
	return w is Dictionary and SaveFile.num(w.get("id"), -1) >= 0


## JSON turns ints into floats; put weapon fields back in shape.
func _clean_weapon(w: Dictionary) -> Dictionary:
	var clean := {"id": SaveFile.num(w.get("id")), "type": SaveFile.text(w.get("type")), "rarity": SaveFile.text(w.get("rarity")), "traits": []}
	var known_traits: Array = (Balance.section("traits")["list"] as Array).map(func(t: Dictionary) -> String: return String(t["id"]))
	for t: Variant in SaveFile.arr(w.get("traits")):
		if t is Dictionary and SaveFile.text(t.get("id")) in known_traits:
			clean["traits"].append({"id": SaveFile.text(t.get("id")), "v": SaveFile.num(t.get("v"))})
	if not Balance.data["weapons"].has(clean["type"]):
		clean["type"] = "sword" # A weapon from a newer save that this build doesn't know.
	if Balance.rarity(clean["rarity"])["id"] != clean["rarity"]:
		clean["rarity"] = String(Balance.rarity_at(0)["id"])
	fill_traits(clean) # Weapons saved before traits existed get theirs now.
	clean["stickers"] = []
	for kind: String in SaveFile.strings(w.get("stickers")):
		if Balance.section("stickers")["kinds"].has(kind) and clean["stickers"].size() < sticker_slots(clean):
			clean["stickers"].append(String(kind))
	clean["gems"] = []
	for key: String in SaveFile.strings(w.get("gems")):
		if gem_valid(String(key)) and clean["gems"].size() < gem_sockets(clean) and gem_tier(String(key)) <= gem_max_tier(clean):
			clean["gems"].append(String(key))
		elif gem_valid(String(key)):
			add_gem(String(key), true) # Doesn't fit any more: back to the pouch.
	return clean


## Shavings for the Line reward at `at_line`, before the Sketchbook bonus.
func line_reward(at_line: int) -> float:
	var cfg := Balance.section("lines")
	return float(cfg["shavings_per_line_base"]) * pow(float(cfg["shavings_per_line_growth"]), at_line - 1)
