extends Node
##Runtime glue for the mobile prototype.
##Owns rings/score/lives, damage + ring scatter, level decoration
##(springs, badniks, goal, loop) and the win/lose flow.
class_name GameManager

signal toast(text: String, duration: float)
signal state_changed

const SPRING_SCENE := preload("res://Game/scenes/Spring.tscn")
const BADNIK_SCENE := preload("res://Game/scenes/Badnik.tscn")
const GOAL_SCENE := preload("res://Game/scenes/Goal.tscn")
const RING_SCENE := preload("res://Game/scenes/ScatteredRing.tscn")
const LOOP_SCENE := preload("res://Game/scenes/Loop.tscn")
const CHECKPOINT_SCENE := preload("res://Game/scenes/Checkpoint.tscn")

const SFX_RING := preload("res://Demo/audio/Sonic 2/ring.wav")
const SFX_LOST_RINGS := preload("res://Demo/audio/Sonic 2/lost_rings.wav")
const SFX_HURT := preload("res://Demo/audio/Sonic 2/ouch.wav")
const SFX_DEATH := preload("res://Demo/audio/Sonic 2/ouch.wav")
const SFX_ENEMY_POP := preload("res://Demo/audio/Sonic 2/enemy_pop.wav")
const SFX_GOAL := preload("res://Demo/audio/Sonic 2/checkpoint.wav")

const HURT_INVULN := 1.6
const GROUND_MASK := 1 | 2 | 4
const MAX_SCATTER := 32

var player: MoonCastPlayer2D
var level: Node2D

var rings: int = 0
var score: int = 0
var lives: int = 3
var elapsed: float = 0.0
var invuln: float = 0.0
var dead: bool = false
var cleared: bool = false
var game_over: bool = false

var checkpoint: Vector2 = Vector2.ZERO
var death_y: float = 4000.0

var _player_id: int = 0
var _last_ring_db: int = 0
var _blink_time: float = 0.0
var _speed_shoes_time: float = 0.0
var _base_top_speed: float = 0.0
var _audio: AudioStreamPlayer
var _world: Rect2 = Rect2()

#Debug/telemetry counters (also handy for the headless smoke test).
var springs_spawned: int = 0
var badniks_spawned: int = 0
var goal_spawned: bool = false
var loop_spawned: bool = false
var goal_position: Vector2 = Vector2.ZERO
var loop_position: Vector2 = Vector2.ZERO
var loop_radius_used: float = 0.0
var checkpoints_spawned: int = 0


func _ready() -> void:
	add_to_group(&"game_manager")
	_audio = AudioStreamPlayer.new()
	_audio.bus = &"SFX"
	add_child(_audio)


func setup(level_node: Node2D) -> void:
	level = level_node
	var found := level.find_children("*", "MoonCastPlayer2D", true, false)
	if found.is_empty():
		push_error("GameManager: no MoonCastPlayer2D found in level")
		return

	player = found[0] as MoonCastPlayer2D
	_player_id = player.get_instance_id()
	checkpoint = player.global_position
	_last_ring_db = int(Ring2D.collection_db.get(_player_id, 0))

	_decorate_level()
	death_y = _world.end.y + 400.0
	toast.emit("SAKURA HILL  -  ACT 1", 2.5)
	state_changed.emit()


func _physics_process(delta: float) -> void:
	if not is_instance_valid(player):
		return

	if not dead and not cleared:
		elapsed += delta
		_track_authored_rings()

	if invuln > 0.0:
		invuln = maxf(0.0, invuln - delta)
		_blink_time += delta
		player.modulate.a = 0.35 if fmod(_blink_time, 0.16) < 0.08 else 1.0
		if invuln == 0.0:
			player.modulate.a = 1.0

	if _speed_shoes_time > 0.0:
		_speed_shoes_time -= delta
		if _speed_shoes_time <= 0.0:
			_speed_shoes_time = 0.0
			player.physics.ground_top_speed = _base_top_speed
			toast.emit("SPEED DOWN", 0.8)

	if not dead and not cleared and player.global_position.y > death_y:
		_die()


func _track_authored_rings() -> void:
	var current := int(Ring2D.collection_db.get(_player_id, 0))
	if current > _last_ring_db:
		var gained := current - _last_ring_db
		rings += gained
		score += 10 * gained
		_play(SFX_RING, -6.0)
		_last_ring_db = current
	elif current < _last_ring_db:
		_last_ring_db = current


func add_ring(amount: int = 1) -> void:
	rings += amount
	score += 10 * amount
	_play(SFX_RING, -6.0)
	state_changed.emit()


func add_score(amount: int) -> void:
	score += amount
	state_changed.emit()


##Reward from a monitor: extra life.
func give_extra_life() -> void:
	lives += 1
	_play(SFX_GOAL, -4.0)
	toast.emit("1 UP!", 1.0)
	state_changed.emit()


##Reward from a monitor: shield, implemented as a longer hurt protection.
func give_shield(duration: float = 8.0) -> void:
	invuln = maxf(invuln, duration)
	_blink_time = 0.0
	toast.emit("SHIELD!", 1.0)
	state_changed.emit()


##Reward from a monitor: temporary top speed increase.
func give_speed_shoes(duration: float = 10.0) -> void:
	if _speed_shoes_time <= 0.0 and is_instance_valid(player):
		_base_top_speed = player.physics.ground_top_speed
		player.physics.ground_top_speed *= 1.5
	_speed_shoes_time = maxf(_speed_shoes_time, duration)
	toast.emit("SPEED UP!", 1.0)
	state_changed.emit()


func play_enemy_pop() -> void:
	_play(SFX_ENEMY_POP, -4.0)


func hurt(from_position: Vector2) -> void:
	if invuln > 0.0 or dead or cleared:
		return

	if rings > 0:
		var scatter_count := mini(rings * 2, MAX_SCATTER)
		_scatter_rings(scatter_count)
		rings = 0
		_last_ring_db = 0
		Ring2D.collection_db[_player_id] = 0
		invuln = HURT_INVULN
		_blink_time = 0.0
		_play(SFX_HURT, -4.0)
		_play(SFX_LOST_RINGS, -6.0)
		_knockback(from_position)
		toast.emit("RINGS LOST!", 1.0)
		state_changed.emit()
	else:
		_die()


func _knockback(from_position: Vector2) -> void:
	var dir := signf(player.global_position.x - from_position.x)
	if is_zero_approx(dir):
		dir = -player.facing_direction
	player.is_rolling = false
	player.is_crouching = false
	player.ground_velocity = 0.0
	player.space_velocity = Vector2(dir * 2.0, -3.5)
	player.is_grounded = false


func _scatter_rings(count: int) -> void:
	var origin := player.global_position + Vector2(0.0, -8.0)
	for i in count:
		var ring := RING_SCENE.instantiate()
		var angle := deg_to_rad(lerpf(-160.0, -20.0, float(i) / maxf(1.0, float(count - 1))))
		var speed := randf_range(2.6, 5.4)
		var ring_velocity := Vector2.from_angle(angle) * speed
		if i % 2 == 1:
			ring_velocity.x *= -0.6
		#Deferred: adding colliding nodes and moving them while the physics
		#server is flushing queries raises "Can't change this state while
		#flushing queries". Deferred calls keep their order, so the node is in
		#the tree before setup() runs.
		level.add_child.call_deferred(ring)
		ring.call_deferred(&"setup", origin, ring_velocity)


func _die() -> void:
	if dead:
		return
	dead = true
	lives -= 1
	player.set_physics_process(false)
	player.modulate.a = 1.0
	_play(SFX_DEATH, -2.0)
	toast.emit("GAME OVER" if lives <= 0 else "TRY AGAIN...", 2.0)
	state_changed.emit()

	#Classic death hop: the frozen player pops up and drops off the screen
	#while the respawn timer runs.
	var death_pos := player.global_position
	var hop := create_tween()
	hop.tween_property(player, "global_position", death_pos + Vector2(0.0, -64.0), 0.35) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	hop.tween_property(player, "global_position", death_pos + Vector2(0.0, 240.0), 0.9) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

	await get_tree().create_timer(2.2).timeout
	if not is_inside_tree():
		return

	if lives <= 0:
		game_over = true
		state_changed.emit()
		return

	dead = false
	player.global_position = checkpoint
	player.velocity = Vector2.ZERO
	player.space_velocity = Vector2.ZERO
	player.ground_velocity = 0.0
	player.is_rolling = false
	player.is_jumping = false
	player.is_crouching = false
	player.physics.is_grounded = false
	player.physics.vertical_velocity = 0.0
	player.physics.forward_velocity = 0.0
	player.set_physics_process(true)
	invuln = 2.0
	toast.emit("GO!", 0.8)
	state_changed.emit()


##Move the respawn point. Called by checkpoint posts.
func set_checkpoint(point: Vector2) -> void:
	checkpoint = point
	toast.emit("CHECKPOINT!", 1.2)
	state_changed.emit()


func restart_level() -> void:
	get_tree().reload_current_scene()


func quit_game() -> void:
	get_tree().quit()


##Leave the level and return to the main menu.
func exit_to_menu() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://Demo/gui/main_menu.tscn")


##Pause/resume. The pause menu is injected into every scene by GlobalsInjector
##(see global_scenes.ini), so it is looked up at call time.
func toggle_pause() -> void:
	var pause_menu := get_tree().current_scene.get_node_or_null("PauseMenu")
	if pause_menu != null and pause_menu.has_method("toggle_pause"):
		pause_menu.toggle_pause(not pause_menu.pause_active)


func level_clear() -> void:
	if cleared or dead:
		return
	cleared = true
	score += rings * 100
	score += maxi(0, 10000 - int(elapsed) * 10)
	_play(SFX_GOAL, -2.0)
	player.set_physics_process(false)
	toast.emit("LEVEL CLEAR!", 4.0)
	state_changed.emit()


func time_text() -> String:
	var total := int(elapsed)
	return "%d:%02d" % [total / 60, total % 60]


func _play(stream: AudioStream, volume_db: float = 0.0) -> void:
	if not is_instance_valid(_audio):
		return
	_audio.stream = stream
	_audio.volume_db = volume_db
	_audio.play()


#region Level decoration
func _decorate_level() -> void:
	var tm := level.get_node_or_null("Tiles/CollisionLayer") as TileMapLayer
	if tm == null or tm.tile_set == null:
		push_warning("GameManager: collision TileMapLayer not found, level decoration skipped")
		return

	var used := tm.get_used_rect()
	var ts: Vector2i = tm.tile_set.tile_size
	_world = Rect2(
		tm.global_position + Vector2(used.position) * Vector2(ts),
		Vector2(used.size) * Vector2(ts)
	)

	var width := _world.size.x
	var start_x := _world.position.x
	print("[LEVEL] world=", _world, " used=", used, " tile=", ts)

	# Springs
	for f in [0.14, 0.36, 0.58, 0.8]:
		var point := _find_ground_flexible(start_x + width * f, 220.0)
		if point != Vector2.INF:
			var spring := SPRING_SCENE.instantiate()
			level.add_child(spring)
			spring.global_position = point + Vector2(0.0, -3.0)
			springs_spawned += 1

	# Badniks
	for f in [0.22, 0.3, 0.46, 0.66, 0.88]:
		var point := _find_ground_flexible(start_x + width * f, 260.0, -0.1)
		#Steep sections may have no walkable ground right at the fraction; try
		#nearby columns before giving up.
		var shift := 32.0
		while point == Vector2.INF and shift <= 256.0:
			point = _find_ground_flexible(start_x + width * f + shift, 160.0, -0.1)
			if point == Vector2.INF:
				point = _find_ground_flexible(start_x + width * f - shift, 160.0, -0.1)
			shift += 32.0
		if point == Vector2.INF:
			print("[LEVEL] no ground for badnik at x=%.0f (f=%.2f)" % [start_x + width * f, f])
		else:
			var badnik := BADNIK_SCENE.instantiate()
			level.add_child(badnik)
			badnik.global_position = point + Vector2(0.0, -7.0)
			badnik.patrol_radius = randf_range(28.0, 56.0)
			badniks_spawned += 1

	# Checkpoints along the level
	for f in [0.25, 0.55]:
		var point := _find_ground_flexible(start_x + width * f, 180.0)
		if point != Vector2.INF:
			var checkpoint_node := CHECKPOINT_SCENE.instantiate()
			level.add_child(checkpoint_node)
			checkpoint_node.global_position = point + Vector2(0.0, -16.0)
			checkpoints_spawned += 1

	# Goal sign near the end of the level, on the lower route. The upper ledge
	# is not reachable without a redesign, and ray probes from _ready are not
	# reliable in every column, so the finish sits on the bridge that was added
	# to the lower route (top of cells y=3 -> world y=48).
	var goal := GOAL_SCENE.instantiate()
	level.add_child(goal)
	goal.global_position = Vector2(_world.end.x - 160.0, 48.0 - 14.0)
	goal_spawned = true
	goal_position = goal.global_position
	print("[LEVEL] goal at ", goal.global_position)

	# Optional loop-the-loop on a flat stretch
	var loop_x := _find_flat_stretch(start_x + width * 0.5, width * 0.35, 70.0)
	if loop_x != INF:
		var loop := LOOP_SCENE.instantiate()
		var ground := _ground_at(loop_x, _world.position.y - 100.0)
		var ground_y: float = ground.get("position", Vector2.ZERO).y
		loop.radius = 40.0
		loop.thickness = 9.0
		level.add_child(loop)
		loop.global_position = Vector2(loop_x, ground_y - loop.radius - loop.thickness)
		loop_spawned = true
		loop_position = loop.global_position
		loop_radius_used = loop.radius
		print("[LEVEL] loop at ", loop.global_position)


func _ground_at(x: float, from_y: float) -> Dictionary:
	if not is_instance_valid(player):
		return {}
	var query := PhysicsRayQueryParameters2D.create(
		Vector2(x, from_y),
		Vector2(x, from_y + _world.size.y + 1200.0),
		GROUND_MASK
	)
	query.exclude = [player.get_rid()]
	query.collide_with_areas = false
	return level.get_world_2d().direct_space_state.intersect_ray(query)


func _find_flat_ground(x: float, tolerance: float) -> Vector2:
	var offsets := [0.0, 16.0, -16.0, 32.0, -32.0, 56.0, -56.0, 80.0, -80.0, 120.0, -120.0, 160.0, -160.0]
	for off in offsets:
		var probe_x: float = x + off
		var hit := _ground_at(probe_x, _world.position.y - 100.0)
		if hit.is_empty():
			continue
		var normal: Vector2 = hit.get("normal", Vector2.UP)
		if normal.y > -0.82:
			continue
		if tolerance > 0.0:
			var left := _ground_at(probe_x - tolerance, _world.position.y - 100.0)
			var right := _ground_at(probe_x + tolerance, _world.position.y - 100.0)
			if left.is_empty() or right.is_empty():
				continue
			var lh: float = left.get("position", Vector2.ZERO).y
			var rh: float = right.get("position", Vector2.ZERO).y
			var ch: float = hit.get("position", Vector2.ZERO).y
			if absf(lh - ch) > 10.0 or absf(rh - ch) > 10.0:
				continue
		return hit.get("position", Vector2.INF)
	return Vector2.INF


##Tries flat ground first, then any walkable ground, then a wider window.
##Probes from several heights, because in underground sections the first
##surface under the world top is a ceiling, not a floor.
func _find_ground_flexible(x: float, search_radius: float, min_normal_y: float = -0.5) -> Vector2:
	var starts: Array[float] = [
		_world.position.y - 100.0, player.global_position.y, -100.0, 0.0, 100.0, 300.0, 500.0
	]
	for from_y in starts:
		var point := _find_ground_near(x, search_radius, true, from_y, min_normal_y)
		if point != Vector2.INF:
			return point
	for from_y in starts:
		var point := _find_ground_near(x, search_radius * 3.0, false, from_y, min_normal_y)
		if point != Vector2.INF:
			return point
	return Vector2.INF


##Scans a horizontal window for walkable ground. Used to place springs, badniks,
##checkpoints and the goal without hard-coding coordinates into the demo level.
##Probes start at [param x] and expand outwards, so the closest valid ground wins.
func _find_ground_near(x: float, search_radius: float, require_flat: bool,
		from_y: float = NAN, min_normal_y: float = -0.5) -> Vector2:
	if is_nan(from_y):
		from_y = _world.position.y - 100.0
	var steps := maxi(3, int(search_radius / 16.0) * 2 + 1)
	var offsets: Array[float] = []
	for i in steps:
		offsets.append(-search_radius + (search_radius * 2.0) * float(i) / float(steps - 1))
	offsets.sort_custom(func(a: float, b: float) -> bool: return absf(a) < absf(b))
	for offset in offsets:
		var probe_x := x + offset
		var hit := _ground_at(probe_x, from_y)
		if hit.is_empty():
			continue
		var normal: Vector2 = hit.get("normal", Vector2.UP)
		if normal.y > min_normal_y:
			continue
		if require_flat:
			var left := _ground_at(probe_x - 12.0, from_y)
			var right := _ground_at(probe_x + 12.0, from_y)
			if left.is_empty() or right.is_empty():
				continue
			var lh: float = left.get("position", Vector2.ZERO).y
			var rh: float = right.get("position", Vector2.ZERO).y
			var ch: float = hit.get("position", Vector2.ZERO).y
			if absf(lh - ch) > 16.0 or absf(rh - ch) > 16.0:
				continue
		return hit.get("position", Vector2.INF)
	return Vector2.INF


func _find_flat_stretch(center_x: float, search_radius: float, span: float) -> float:
	var steps := 24
	for i in steps:
		var t := float(i) / float(steps - 1)
		var x := center_x - search_radius * 0.5 + search_radius * t
		if _find_flat_ground(x, span) != Vector2.INF:
			return x
	return INF
#endregion
