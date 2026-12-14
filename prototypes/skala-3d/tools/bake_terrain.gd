extends SceneTree
## Kör efter ändringar i terrängreglerna. Samma klassificering som i spelet,
## men ett enda uppslag per ruta när ett fordon eller en lärling rör sig.
const Game = preload("res://scripts/sim/game.gd")

func _initialize() -> void:
	var bytes := Game.make_terrain()
	var f := FileAccess.open(Game.TERRAIN_PATH, FileAccess.WRITE)
	if not f:
		push_error("Kunde inte öppna " + Game.TERRAIN_PATH)
		quit(1)
		return
	f.store_buffer(bytes)
	f.close()
	print("Terrängrutor ", bytes.size())
	quit()
