extends Area2D
##Aring that pops out of the player when they take damage. Can be collected again
##after a short delay.

var velocity: Vector2 = Vector2.ZERO
var age: float = 0.0
var _collected: bool = false

@onready var sprite: AnimatedSprite2D = $Sprite


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	if sprite.sprite_frames != null and sprite.sprite_frames.has_animation(&"default"):
		sprite.play(&"default")


func setup(new_position: Vector2, new_velocity: Vector2) -> void:
	global_position = new_position
	velocity = new_velocity


func _physics_process(delta: float) -> void:
	age += delta
	velocity.y += 900.0 * delta
	global_position += velocity * delta
	rotation += 12.0 * delta
	if age > 8.0 or global_position.y > 20000.0:
		queue_free()


func _on_body_entered(body: Node2D) -> void:
	if _collected or age < 0.6:
		return
	if not (body is MoonCastPlayer2D):
		return
	_collected = true
	var manager := get_tree().get_first_node_in_group(&"game_manager")
	if manager != null:
		manager.add_ring(1)
	queue_free()
