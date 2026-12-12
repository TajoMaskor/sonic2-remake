extends Node2D
##Loop-the-loop gimmick.
##
##A full 360-degree arcade loop is animated as a course correction: when the
##player enters the bottom trigger fast enough, the loop takes over for a
##fraction of a second and carries them around the ring, then releases them
##with a small speed boost. This is the same trick classic 16-bit Sonic games
##use (scripted loop + sprite rotation); it stays reliable on touch screens
##where a real curved-collision loop is easy to snag on.
##
##The arc itself is generated as a polygon, so the radius can be changed from
##the level decorator without any extra art.

@export var radius: float = 44.0
@export var thickness: float = 9.0
@export var segments: int = 56
@export var ride_time: float = 0.85
@export var min_speed: float = 3.2

var _rider: MoonCastPlayer2D
var _ride_t: float = 0.0
var _entry_speed: float = 0.0
var _trigger: Area2D


func _ready() -> void:
	build()
	_build_trigger()


func build() -> void:
	var outer: Array[Vector2] = []
	var inner: Array[Vector2] = []
	for i in segments:
		var angle := TAU * float(i) / float(segments)
		var dir := Vector2.from_angle(angle)
		outer.append(dir * (radius + thickness))
		inner.append(dir * radius)

	var polygon := PackedVector2Array()
	for point in outer:
		polygon.append(point)
	for i in range(inner.size() - 1, -1, -1):
		polygon.append(inner[i])

	var fill := Polygon2D.new()
	fill.polygon = polygon
	fill.color = Color(0.62, 0.26, 0.42)
	fill.z_index = -1
	add_child(fill)

	var edge := Line2D.new()
	edge.points = PackedVector2Array(inner)
	edge.width = 2.5
	edge.default_color = Color(1.0, 0.86, 0.92, 0.9)
	edge.z_index = -1
	add_child(edge)

	var outer_edge := Line2D.new()
	outer_edge.points = PackedVector2Array(outer)
	outer_edge.width = 1.5
	outer_edge.default_color = Color(0.4, 0.15, 0.28)
	outer_edge.z_index = -1
	add_child(outer_edge)


func _build_trigger() -> void:
	_trigger = Area2D.new()
	_trigger.name = "LoopTrigger"
	_trigger.collision_layer = 0
	_trigger.collision_mask = 1
	add_child(_trigger)

	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(radius * 0.8, 20.0)
	shape.shape = rect
	shape.position = Vector2(0, radius)
	_trigger.add_child(shape)

	_trigger.body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	if _rider != null or not (body is MoonCastPlayer2D):
		return
	var target := body as MoonCastPlayer2D
	var speed := absf(target.ground_velocity)
	if speed < min_speed:
		return
	_rider = target
	_entry_speed = clampf(speed, min_speed, 12.0)
	_ride_t = 0.0
	_trigger.set_deferred(&"monitoring", false)
	target.set_physics_process(false)
	target.is_rolling = true
	target.is_attacking = true
	print("[LOOP] ride start speed=%.2f" % _entry_speed)


func _physics_process(delta: float) -> void:
	if _rider == null:
		return
	if not is_instance_valid(_rider):
		_rider = null
		return

	_ride_t += delta
	var t := clampf(_ride_t / ride_time, 0.0, 1.0)
	# start at the bottom of the ring, travel one full turn.
	var angle := PI * 0.5 - TAU * t
	_rider.global_position = global_position + Vector2.from_angle(angle) * radius
	if is_instance_valid(_rider.node_animated_sprite):
		_rider.node_animated_sprite.global_rotation = angle + PI * 0.5

	if t >= 1.0:
		_finish_ride()


func _finish_ride() -> void:
	var target := _rider
	_rider = null
	if not is_instance_valid(target):
		return

	target.global_position = global_position + Vector2(0.0, radius - 2.0)
	target.set_physics_process(true)
	target.is_rolling = true
	target.is_attacking = true
	target.space_velocity = Vector2(_entry_speed + 1.0, -0.5)
	target.ground_velocity = _entry_speed + 1.0
	print("[LOOP] ride finish")

	await get_tree().create_timer(1.2).timeout
	if is_instance_valid(_trigger):
		_trigger.monitoring = true
