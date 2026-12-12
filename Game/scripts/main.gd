extends Node2D
##Entry point of the mobile prototype.

@onready var level: Node2D = $Level
@onready var manager: GameManager = $GameManager
@onready var hud: CanvasLayer = $HUD
@onready var controls: CanvasLayer = $MobileControls


func _ready() -> void:
	# Landscape orientation is enforced by project.godot for all platforms.
	manager.setup(level)
	hud.setup(manager)
	controls.setup(manager)
