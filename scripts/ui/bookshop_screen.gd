class_name BookshopScreen
extends NotebookScreen
## The Bookshop: the game's market. A placeholder for now: what's sold here (and whether
## anything costs real money) is still Ricardo's call, so nothing is for sale yet.

func _init() -> void:
	super("Bookshop")


func rebuild() -> void:
	add_note("The Bookshop is still stocking its shelves. Coming soon:", 0.85)
	for line in [
		"Doodle skins: hats, scarves and pen colours",
		"Paper styles: graph paper, napkin, chalkboard",
		"Ink colours and weapon glow trails",
		"Ring decorations",
	]:
		add_note("•  " + line, 0.7)
	add_note("Everything here will be for looks only: nothing that makes your Doodle stronger.", 0.55)
