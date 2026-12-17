class_name Player
extends StickFigure
## The Doodle: stands in the middle of the page while its weapons circle around it.


func _init() -> void:
	super()
	height = 76.0
	ink_color = Ink.PLAYER
	line_width = 4.0
	gait = Gait.IDLE
	fall_angle = 1.35


## How fast the Doodle is drawn back in, in reveals per second.
var redraw_speed := 1.1


func _process(delta: float) -> void:
	DoodleSkin.apply(self, Ink.PLAYER) # the Doodle Studio drawing, if any
	if not dying and reveal < 1.0:
		reveal = minf(1.0, reveal + delta * redraw_speed)
	animate(delta)


func flinch() -> void:
	hit_flash = 1.0


func celebrate() -> void:
	cheer = 1.0


func erase_out() -> void:
	dying = true
	death = 0.0


## Draws the Doodle back in, stroke by stroke, after a setback.
func redraw(speed := 1.1) -> void:
	redraw_speed = speed
	dying = false
	death = 0.0
	hit_flash = 0.0
	erased = 0.0 # A New Edition can start halfway through being rubbed out.
	reveal = 0.0
