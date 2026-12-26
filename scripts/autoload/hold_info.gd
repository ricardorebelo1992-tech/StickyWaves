extends CanvasLayer
## Press and hold anything that explains itself (it has a tooltip): the "what's this?" window
## (InfoNote) opens with the words. That's the phone habit (Android shows a label on long-press;
## there is no hover), and on a computer it works with the mouse too, next to the hover tooltip.
## A quick tap still does what the button does; the release after a hold never presses it.
## Tooltips themselves are switched off on phones (project.godot), so the black hover box never
## shows there.
##
## Skipped inside nodes in the group "no_hold_info": things whose press-and-hold already means
## something else (lifting a sticker or gem, moving a ring weapon).

const HOLD := 0.5 ## Seconds a finger stays still before the window opens.
const STILL := 16.0 ## Pixels a finger may wander and still count as holding.

var info := InfoNote.new()
var _down := false
var _at := Vector2.ZERO
var _held := 0.0
var _opened_by_hold := false


func _ready() -> void:
	layer = 110
	process_mode = Node.PROCESS_MODE_ALWAYS
	var holder := Control.new()
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(holder)
	holder.add_child(info)


func _input(event: InputEvent) -> void:
	if SmoothScroll._is_cancel(event):
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_down = true
			_at = event.position
			_held = 0.0
			_opened_by_hold = false
		else:
			_down = false
			if _opened_by_hold:
				_opened_by_hold = false
				# The finger was asking, not tapping: its release mustn't press the button.
				get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _down and event.position.distance_to(_at) > STILL:
		_down = false


func _process(delta: float) -> void:
	if not _down or info.is_open():
		return
	_held += delta
	if _held >= HOLD:
		_down = false
		var text := tip_at(get_viewport().gui_get_hovered_control())
		if text != "":
			_opened_by_hold = true
			SmoothScroll.cancel_tap()
			info.open(text, _at)


## The words `c` (or its nearest parent with any) explains itself with; "" when there are none or
## it's in a no_hold_info node.
func tip_at(c: Control) -> String:
	if c == null or c == info or info.is_ancestor_of(c):
		return ""
	var n: Node = c
	while n != null:
		if n.is_in_group("no_hold_info"):
			return ""
		n = n.get_parent()
	n = c
	while n is Control:
		var t := (n as Control).tooltip_text.strip_edges()
		if t != "":
			return t
		n = n.get_parent()
	return ""


## Back / Esc: true if it closed the window.
func go_back() -> bool:
	if info.is_open():
		info.close()
		return true
	return false
