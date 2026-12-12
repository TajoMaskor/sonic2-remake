extends Area2D
##Simple patrolling badnik (ladybug). Stomp it or roll into it to destroy it,
##touching it while vulnerable costs a ring.

@export var speed: float = 26.0
@export var patrol_radius: float = 40.0
@export var score_value: int = 100

@onready var sprite: AnimatedSprite2D = $Sprite

var _origin_x: float = 0.0
var _dir: float = 1.0
var _defeated: bool = false


func _ready() -> void:
	_origin_x = global_position.x
	body_entered.connect(_on_body_entered)
	monitoring = true
	if sprite.sprite_frames != null:
		sprite.play(&"walk")


func _physics_process(delta: float) -> void:
	if _defeated:
		return
	position.x += _dir * speed * delta
	if position.x > _origin_x + patrol_radius:
		_dir = -1.0
	elif position.x < _origin_x - patrol_radius:
		_dir = 1.0
	if is_instance_valid(sprite):
		sprite.flip_h = _dir < 0.0


func _on_body_entered(body: Node2D) -> void:
	if _defeated:
		return
	if not (body is MoonCastPlayer2D):
		return

	var target := body as MoonCastPlayer2D
	if target.is_attacking or target.is_rolling:
		_defeat(target)
	else:
		var manager := get_tree().get_first_node_in_group(&"game_manager")
		if manager != null:
			manager.hurt(global_position)


func _defeat(target: MoonCastPlayer2D) -> void:
	_defeated = true
	set_physics_process(false)
	#Deferred: flipping monitoring inside body_entered hits the physics query
	#flush and raises "Can't change this state while flushing queries".
	set_deferred(&"monitoring", false)

	var manager := get_tree().get_first_node_in_group(&"game_manager")
	if manager != null:
		manager.add_score(score_value)
		manager.play_enemy_pop()

	# Bounce the player, classic stomp feel.
	target.space_velocity.y = -7.5
	target.is_grounded = false
	target.is_rolling = true
	target.is_attacking = true

	if is_instance_valid(sprite):
		var tween := create_tween()
		tween.tween_property(sprite, "scale", Vector2(1.6, 0.2), 0.1)
		tween.parallel().tween_property(self, "modulate:a", 0.0, 0.18)
		tween.tween_callback(queue_free)
	else:
		queue_free()
