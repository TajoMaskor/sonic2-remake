extends Node
##Headless full-level autopilot: runs right from the spawn to the goal, jumping
##when blocked and charging a spindash when a jump is not enough. It reports
##every spot it gets stuck at, so level blockers are visible without a screen.
##  godot --headless --fixed-fps 60 --path . res://Game/tools/LevelRun.tscn
##Exit code 0 when the goal was reached, 1 otherwise.

const MAX_TIME: float = 180.0
const STUCK_TIME: float = 0.35

var main: Node
var player: MoonCastPlayer2D
var manager: GameManager
var _t: float = 0.0
var _max_x: float = -INF
var _progress_x: float = -INF
var _stuck: float = 0.0
var _jump_hold: float = 0.0
var _jump_cooldown: float = 0.0
var _dash_cycle: float = 0.0
var _reverse_time: float = 0.0
var _recoveries: int = 0
var _log_timer: float = 0.0
var _stuck_spots: Array[Vector2] = []
var _deaths: int = 0
var _was_dead: bool = false
var _map_dumped: bool = false
var _last_ground_pos: Vector2 = Vector2.ZERO
var _trace_timer: float = 0.0


func _ready() -> void:
	main = $Main
	await get_tree().process_frame
	manager = main.manager
	player = manager.player
	manager.lives = 99
	_progress_x = player.global_position.x
	_max_x = _progress_x
	print("[RUN] start at ", player.global_position, " goal=", manager.goal_position)


func _physics_process(delta: float) -> void:
	if player == null or manager == null:
		return
	_t += delta
	_log_timer += delta

	if _was_dead and not manager.dead:
		_deaths += 1
		_progress_x = player.global_position.x
		_stuck = 0.0
		_reverse_time = 0.0
		print("[RUN] respawn after death #%d at t=%.1f" % [_deaths, _t])
	elif manager.dead and not _was_dead:
		print("[RUN] died at %s t=%.1f rings=%d vel=%s vvel=%.2f on_floor=%s last_ground=%s" % [
			str(player.global_position), _t, manager.rings,
			str(player.velocity), player.physics.vertical_velocity, str(player.is_on_floor()),
			str(_last_ground_pos)])
		_report_nearby_hazards()
	_was_dead = manager.dead

	if manager.cleared:
		print("[RUN] PASS reached goal at t=%.1f max_x=%.1f deaths=%d" % [_t, _max_x, _deaths])
		get_tree().quit(0)
		return
	if _t > MAX_TIME:
		print("[RUN] FAIL timeout max_x=%.1f pos=%s deaths=%d" % [
			_max_x, str(player.global_position), _deaths])
		_dump_stuck()
		get_tree().quit(1)
		return
	if manager.dead:
		return

	var x := player.global_position.x
	if x > _max_x:
		_max_x = x
	if player.physics.is_grounded:
		_last_ground_pos = player.global_position

	#No progress: the player has not advanced past the last reached x for a while.
	if x > _progress_x + 1.0:
		_progress_x = x
		_stuck = 0.0
	else:
		_stuck += delta

	#Record a new stuck spot when blocked for a moment.
	if _stuck > STUCK_TIME and (_stuck_spots.is_empty()
			or _stuck_spots[-1].distance_to(player.global_position) > 32.0):
		_stuck_spots.append(player.global_position)
		print("[RUN] blocked at %s t=%.1f" % [str(player.global_position), _t])

	#Hold right forever, unless a recovery rollback is running.
	if _stuck > 6.0 and _reverse_time <= 0.0:
		_reverse_time = 1.2
		_recoveries += 1
		_stuck = 0.0
		print("[RUN] recovery #%d: backing up at %s t=%.1f" % [
			_recoveries, str(player.global_position), _t])
	if _reverse_time > 0.0:
		_reverse_time -= delta
		Input.action_release(&"right")
		Input.action_press(&"left")
	else:
		Input.action_release(&"left")
		Input.action_press(&"right")
	#Jump when blocked, with a cooldown so the input is released between jumps.
	_jump_cooldown = maxf(0.0, _jump_cooldown - delta)
	if _stuck > STUCK_TIME and _jump_cooldown <= 0.0:
		_jump_hold = 0.28
		_jump_cooldown = 1.0
	if _jump_hold > 0.0:
		_jump_hold -= delta
		Input.action_press(&"a")
	else:
		Input.action_release(&"a")

	#If jumping does not help, charge and release a spindash.
	if _stuck > 2.5:
		_dash_cycle += delta
		if fmod(_dash_cycle, 0.9) < 0.65:
			Input.action_press(&"down")
		else:
			Input.action_release(&"down")
	else:
		_dash_cycle = 0.0
		Input.action_release(&"down")

	#One-shot ASCII map of collision cells around the first hard blocker.
	if _stuck > 3.0 and not _map_dumped:
		_map_dumped = true
		_dump_collision_map()

	if _log_timer >= 5.0:
		_log_timer = 0.0
		print("[RUN] t=%.1f pos=(%.1f,%.1f) max_x=%.1f grounded=%s gsp=%.2f" % [
			_t, x, player.global_position.y, _max_x,
			str(player.physics.is_grounded), player.physics.ground_velocity])

	#Trace the fall after the patched shaft, to see where the floor is missed.
	_trace_timer += delta
	if _trace_timer >= 0.1 and x > 4800.0 and player.global_position.y > -250.0:
		_trace_timer = 0.0
		print("[RUN] trace pos=(%.1f,%.1f) vel=%s vvel=%.2f on_floor=%s" % [
			x, player.global_position.y, str(player.velocity),
			player.physics.vertical_velocity, str(player.is_on_floor())])


##Print game hazards near the death spot, to tell enemies from pits.
func _report_nearby_hazards() -> void:
	for node in manager.level.find_children("*", "", true, false):
		var script: Script = node.get_script() as Script
		if script == null or not (node is Node2D):
			continue
		if script.resource_path.ends_with("badnik.gd") or script.resource_path.ends_with("spring.gd"):
			var dist := (node as Node2D).global_position.distance_to(player.global_position)
			if dist < 220.0:
				print("[RUN]   nearby %s at %s (%.0f px)" % [
					script.resource_path.get_file(), str((node as Node2D).global_position), dist])


func _dump_stuck() -> void:
	var line := ""
	for spot in _stuck_spots:
		line += "(%.0f,%.0f) " % [spot.x, spot.y]
		if line.length() > 120:
			print("[RUN]   stuck: ", line)
			line = ""
	if line != "":
		print("[RUN]   stuck: ", line)


func _dump_collision_map() -> void:
	var layer: TileMapLayer = manager.level.get_node("Tiles/CollisionLayer")
	var center := layer.local_to_map(player.global_position)
	print("[RUN] collision map around cell ", center, " (player ", player.global_position, ")")
	var rows := ""
	for gy in range(center.y - 14, center.y + 10):
		var row := ""
		for gx in range(center.x - 10, center.x + 14):
			if gx == center.x and gy == center.y:
				row += "P"
			else:
				row += "#" if layer.get_cell_source_id(Vector2i(gx, gy)) != -1 else "."
		rows += "%4d %s\n" % [gy, row]
	print(rows)

