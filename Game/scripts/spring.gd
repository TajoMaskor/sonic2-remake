extends Area2D
##Classic red spring. Launches the player straight up and puts them in ball form.

@export var launch_velocity: float = 13.0
@export var spring_sfx: AudioStream

@onready var sprite: Sprite2D = $Sprite

var _cooldown: float = 0.0
var _audio: AudioStreamPlayer
var _base_scale: Vector2 = Vector2.ONE


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	if is_instance_valid(sprite):
		_base_scale = sprite.scale
	if spring_sfx == null:
		spring_sfx = load("res://Demo/audio/Sonic 2/spring_launch.wav")
	_audio = AudioStreamPlayer.new()
	_audio.stream = spring_sfx
	_audio.volume_db = -4.0
	add_child(_audio)


func _physics_process(delta: float) -> void:
	_cooldown = maxf(0.0, _cooldown - delta)


func _on_body_entered(body: Node2D) -> void:
	if _cooldown > 0.0:
		return
	if body is MoonCastPlayer2D:
		_launch(body as MoonCastPlayer2D)


func _launch(target: MoonCastPlayer2D) -> void:
	_cooldown = 0.3
	target.is_grounded = false
	target.ground_velocity = 0.0
	target.space_velocity = Vector2(target.space_velocity.x, -launch_velocity)
	target.is_rolling = true
	target.is_attacking = true
	if _audio.stream != null:
		_audio.play()

	if is_instance_valid(sprite):
		var tween := create_tween()
		tween.tween_property(sprite, "scale", _base_scale * Vector2(1.35, 0.6), 0.05)
		tween.tween_property(sprite, "scale", _base_scale, 0.12)
