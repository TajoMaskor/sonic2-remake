extends SceneTree
##One-off level patch helper (temporary): opens the demo level and edits the
##collision TileMapLayer, then saves it back.
##  godot --headless --path . -s res://Game/tools/patch_level.gd

const LEVEL_PATH := "res://Demo/levels/demo_2d/DemoZone2D.tscn"


func _init() -> void:
	var packed: PackedScene = load(LEVEL_PATH)
	var root := packed.instantiate()
	var layer: TileMapLayer = root.get_node("Tiles/CollisionLayer")

	#Open the right wall of the closed shaft at x~4720 so the player can leave
	#the dead end (cells were found with LevelRun's map dump).
	for gy in range(-3, 0):
		var cell := Vector2i(296, gy)
		print("erase ", cell, " had=", layer.get_cell_source_id(cell))
		layer.erase_cell(cell)

	#Bridge the drop right after the shaft: the player leaves the shaft at
	#(4726,-35) and falls, and the next existing floor is at y~48 far to the
	#right, so connect them at that level.
	for gx in range(297, 390):
		for gy in range(3, 6):
			layer.set_cell(Vector2i(gx, gy), 0, Vector2i(15, 0))
	print("bridged floor x=297..389 y=3..5")

	var out := PackedScene.new()
	out.pack(root)
	var err := ResourceSaver.save(out, LEVEL_PATH)
	print("save err=", err)
	root.free()
	quit(0 if err == OK else 1)
