extends SceneTree
## Headless smoke test: runs the game for 90 simulated seconds and checks that
## Lines get cleared, Scribbles spawn and die, and shavings are earned.
## Run: godot --headless --fixed-fps 60 -s res://tests/smoke_test.gd

const FRAMES := 60 * 90

var _frame := 0
var _max_line := 1
var _max_enemies := 0
var _state: Node


func _initialize() -> void:
	seed(1234)
	root.add_child(load("res://scenes/main.tscn").instantiate())
	_state = root.get_node("GameState")


func _process(_delta: float) -> bool:
	_frame += 1
	var bf := root.get_node("Main/Battlefield")
	_max_line = maxi(_max_line, _state.line)
	_max_enemies = maxi(_max_enemies, bf.enemies.size())
	if _frame < FRAMES:
		return false
	print("line=%d best=%d shavings=%d hp=%.1f max_enemies=%d" % [_state.line, _max_line, _state.shavings, _state.hp, _max_enemies])
	var ok: bool = _max_line >= 3 and _state.shavings > 0 and _max_enemies > 0 and _field_guide_ok()
	print("SMOKE TEST ", "PASSED" if ok else "FAILED")
	quit(0 if ok else 1)
	return true


## The Field Guide: one picture card per entry, traits read from the data, words in the tooltip.
func _field_guide_ok() -> bool:
	var ok := true
	var bal := root.get_node("Balance")
	# Loaded at run time: these scripts use autoloads, which don't exist yet when tests compile.
	var guide: GDScript = load("res://scripts/ui/field_guide_screen.gd")
	var card_script: GDScript = load("res://scripts/ui/guide_card.gd")
	var ids: Array = guide.guide_ids()
	for id: String in ids:
		var card: Control = card_script.new(id)
		if card.tooltip_text == "" or (card.boss != bool(bal.enemy(id).get("boss", false))):
			print("Field Guide: bad card for ", id)
			ok = false
		card.free()
	var expect := {"blob": "splits", "archer": "shoots", "shield": "shield", "paper": "flies", "spill": "summons", "soggy": "heals"}
	for id: String in expect:
		if not card_script.traits_of(bal.enemy(id)).has(expect[id]):
			print("Field Guide: %s should show '%s'" % [id, expect[id]])
			ok = false
	if card_script.traits_of(bal.enemy("basic")).size() != 0:
		print("Field Guide: a plain Scribble should show no traits")
		ok = false
	return ok
