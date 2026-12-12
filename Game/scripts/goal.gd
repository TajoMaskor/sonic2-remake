extends Area2D
##Goal sign. Touching it clears the act.

var _triggered: bool = false


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	if _triggered or not (body is MoonCastPlayer2D):
		return
	_triggered = true
	var manager := get_tree().get_first_node_in_group(&"game_manager")
	if manager != null:
		manager.level_clear()
