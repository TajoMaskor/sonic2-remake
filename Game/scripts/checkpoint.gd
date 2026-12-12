extends Area2D
##Checkpoint post. Touching it moves the respawn point and lights the post up.
##Uses the checkpoint sprite that already ships with the MoonCast demo.

const SFX_CHECKPOINT := preload("res://Demo/audio/Sonic 2/checkpoint.wav")

@export var spawn_offset: Vector2 = Vector2(0.0, -18.0)

var active: bool = false

@onready var sprite: Sprite2D = $Sprite


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	sprite.modulate = Color(0.55, 0.55, 0.55, 0.9)


func _on_body_entered(body: Node2D) -> void:
	if active or not (body is MoonCastPlayer2D):
		return
	active = true
	sprite.modulate = Color.WHITE
	var manager := get_tree().get_first_node_in_group(&"game_manager")
	if manager != null:
		manager.set_checkpoint(global_position + spawn_offset)

	var audio := AudioStreamPlayer.new()
	audio.stream = SFX_CHECKPOINT
	audio.volume_db = -4.0
	add_child(audio)
	audio.finished.connect(audio.queue_free)
	audio.play()

	var tween := create_tween()
	tween.tween_property(sprite, "scale", Vector2(1.3, 1.3), 0.08)
	tween.tween_property(sprite, "scale", Vector2.ONE, 0.15)
