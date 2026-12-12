extends Node
##Headless smoke test used during development:
##  godot --headless --fixed-fps 60 --path . res://Game/tools/SmokeTest.tscn
##It drives the player to the right and prints physics/telemetry so regressions
##in the 360 physics, ring counter or level decoration are visible in CI logs.
##The run ends with a PASS/FAIL summary; the exit code is non-zero on failure
##so the GitHub Actions build turns red when a gimmick stops working.

const SPRING_SCRIPT := preload("res://Game/scripts/spring.gd")
const BADNIK_SCRIPT := preload("res://Game/scripts/badnik.gd")
const SCATTERED_SCRIPT := preload("res://Game/scripts/scattered_ring.gd")
const ITEM_BOX_SCRIPT := preload("res://Demo/global_objects/item_monitor/item_box.gd")
const ITEM_BOX_SCENE := preload("res://Demo/global_objects/item_monitor/item_box.tscn")

var main: Node
var player: MoonCastPlayer2D
var manager: GameManager
var _time: float = 0.0
var _log_timer: float = 0.0
var _last_x: float = 0.0
var _stuck_time: float = 0.0
var _loop_tested: bool = false
var _goal_tested: bool = false
var _clear_reported: bool = false

#Gimmick checks (see _finish()).
var _buttons_ok: bool = false
var _ring_tested: bool = false
var _ring_ok: bool = false
var _spring_tested: bool = false
var _spring_ok: bool = false
var _damage_tested: bool = false
var _damage_ok: bool = false
var _loop_ok: bool = false
var _authored_rings: int = 0
var _box_tested: bool = false
var _box_ok: bool = false
var _rings_before_box: int = 0


func _ready() -> void:
	main = $Main
	await get_tree().process_frame
	manager = main.manager
	player = manager.player
	if manager != null:
		manager.lives = 99
	_buttons_ok = _check_touch_buttons()
	print("[SMOKE] player=", player, " spawn=", player.global_position if player else Vector2.ZERO)
	print("[SMOKE] springs=", manager.springs_spawned, " badniks=", manager.badniks_spawned,
		" checkpoints=", manager.checkpoints_spawned,
		" goal=", manager.goal_spawned, " loop=", manager.loop_spawned,
		" touch_buttons=", _buttons_ok)


func _physics_process(delta: float) -> void:
	if player == null or manager == null:
		return
	_time += delta
	_log_timer += delta

	if _time > 0.5 and _time < 24.0:
		Input.action_press(&"right")
	else:
		Input.action_release(&"right")

	if _time > 6.0 and _time < 12.5 and fmod(_time, 1.1) < 0.12:
		Input.action_press(&"a")
	else:
		Input.action_release(&"a")

	if _log_timer >= 0.5:
		_log_timer = 0.0
		print("[SMOKE] t=%.1f pos=(%.1f,%.1f) grounded=%s roll=%s rings=%d score=%d cleared=%s dead=%s" % [
			_time, player.global_position.x, player.global_position.y,
			str(player.is_grounded), str(player.is_rolling), manager.rings,
			manager.score, str(manager.cleared), str(manager.dead)
		])

	if absf(player.global_position.x - _last_x) < 0.5:
		_stuck_time += delta
	else:
		_stuck_time = 0.0
	_last_x = player.global_position.x
	_authored_rings = maxi(_authored_rings,
		int(Ring2D.collection_db.get(player.get_instance_id(), 0)))

	if _stuck_time > 4.0:
		print("[SMOKE] STUCK at ", player.global_position)
		print("[SMOKE] DIAG paused=%s phys_proc=%s vvel=%.2f fvel=%.2f on_floor=%s pgrounded=%s vel=%s" % [
			str(get_tree().paused), str(player.is_physics_processing()),
			player.physics.vertical_velocity, player.physics.forward_velocity,
			str(player.is_on_floor()), str(player.physics.is_grounded), str(player.velocity)])
		get_tree().quit(2)
		return

	#Ring: teleport onto an authored ring so the check does not depend on the
	#autopilot's trajectory.
	if _time > 0.6 and not _ring_tested:
		_ring_tested = true
		var ring := _find_first_ring()
		if ring != null:
			player.global_position = ring.global_position
			player.velocity = Vector2.ZERO
			player.space_velocity = Vector2.ZERO
			player.ground_velocity = 0.0
			print("[SMOKE] ring test at ", ring.global_position)
	elif _ring_tested and not _ring_ok and _time > 0.9:
		if int(Ring2D.collection_db.get(player.get_instance_id(), 0)) > 0:
			_ring_ok = true
			print("[SMOKE] ring collect OK")

	#Spring: drop the player onto the first spring and watch for the launch impulse.
	if _time > 1.2 and not _spring_tested:
		_spring_tested = true
		var spring := _find_first(SPRING_SCRIPT)
		if spring != null:
			player.global_position = spring.global_position + Vector2(0.0, -12.0)
			player.velocity = Vector2.ZERO
			player.space_velocity = Vector2.ZERO
			player.ground_velocity = 0.0
			player.is_rolling = false
			player.is_attacking = false
			print("[SMOKE] spring test at ", spring.global_position)
	elif _spring_tested and not _spring_ok and _time > 1.4 and player.space_velocity.y < -6.0:
		_spring_ok = true
		print("[SMOKE] spring launch OK vy=%.2f" % player.space_velocity.y)

	#Badnik: walk into it with rings so the damage/scatter path runs.
	if _time > 3.0 and not _damage_tested:
		_damage_tested = true
		manager.invuln = 0.0
		manager.add_ring(3)
		var badnik := _find_first(BADNIK_SCRIPT)
		if badnik != null:
			player.global_position = badnik.global_position
			player.velocity = Vector2.ZERO
			player.is_rolling = false
			player.is_attacking = false
			player.is_jumping = false
			print("[SMOKE] damage test at ", badnik.global_position)
	elif _damage_tested and not _damage_ok and _time > 3.1:
		var scattered := _count_scattered()
		if manager.rings == 0 and scattered > 0:
			_damage_ok = true
			print("[SMOKE] damage+scatter OK scattered=", scattered)

	#Item box: spawn one right above the player and roll into it.
	if _time > 5.0 and not _box_tested:
		_box_tested = true
		var box := ITEM_BOX_SCENE.instantiate()
		box.set(&"mode", 2) #TenRings
		manager.level.add_child(box)
		box.global_position = player.global_position + Vector2(0.0, -48.0)
		_rings_before_box = manager.rings
		#Just under the box: overlaps the detection circle without being wedged
		#inside the solid monitor.
		player.global_position = box.global_position + Vector2(0.0, 32.0)
		player.velocity = Vector2.ZERO
		player.physics.is_rolling = true
		_stuck_time = 0.0
		print("[SMOKE] item box test at ", box.global_position, " player ", player.global_position)
	elif _box_tested and not _box_ok and _time > 5.3:
		if manager.rings >= _rings_before_box + 10:
			_box_ok = true
			print("[SMOKE] item box reward OK rings=", manager.rings)

	if _time > 13.0 and not _loop_tested and manager.loop_spawned:
		_loop_tested = true
		player.global_position = manager.loop_position + Vector2(0.0, manager.loop_radius_used)
		player.ground_velocity = 6.0
		player.space_velocity = Vector2(6.0, 0.0)
		player.is_rolling = false
		print("[SMOKE] teleported into loop trigger ", player.global_position)

	#Mid-ride the player must sit on the loop arc (radius) and above its centre.
	if _loop_tested and not _loop_ok and manager.loop_spawned and _time > 13.4:
		var from_centre := player.global_position.distance_to(manager.loop_position)
		if absf(from_centre - manager.loop_radius_used) < 16.0 \
				and player.global_position.y < manager.loop_position.y - manager.loop_radius_used * 0.5:
			_loop_ok = true
			print("[SMOKE] loop ride OK dist=%.1f" % from_centre)

	if _time > 17.5 and not _goal_tested and manager.goal_spawned:
		_goal_tested = true
		player.global_position = manager.goal_position
		print("[SMOKE] teleported into goal ", manager.goal_position)

	if manager.cleared and not _clear_reported:
		_clear_reported = true
		print("[SMOKE] CLEAR OK score=%d rings=%d" % [manager.score, manager.rings])

	if _time > 20.0:
		_finish()


func _finish() -> void:
	var checks := {
		"decorations": manager.springs_spawned > 0 and manager.badniks_spawned > 0
			and manager.goal_spawned and manager.loop_spawned,
		"touch_controls": _buttons_ok,
		"ring_collect": _ring_ok,
		"spring_launch": _spring_ok,
		"damage_scatter": _damage_ok,
		"item_box": _box_ok,
		"loop_ride": _loop_ok,
		"level_clear": manager.cleared,
	}
	var failed: Array[String] = []
	for key in checks:
		if not checks[key]:
			failed.append(key)

	print("[SMOKE] finished x=%.1f rings=%d authored=%d score=%d cleared=%s" % [
		player.global_position.x, manager.rings, _authored_rings,
		manager.score, str(manager.cleared)
	])
	if failed.is_empty():
		print("[SMOKE] PASS")
		get_tree().quit(0)
	else:
		print("[SMOKE] FAIL: ", ", ".join(failed))
		get_tree().quit(1)


func _find_first(script: Script) -> Node2D:
	for node in manager.level.find_children("*", "", true, false):
		if node.get_script() == script:
			return node as Node2D
	return null


func _find_first_ring() -> Node2D:
	for node in manager.level.find_children("*", "", true, false):
		if node is Ring2D:
			return node as Node2D
	return null


func _count_scattered() -> int:
	var count := 0
	for node in manager.level.find_children("*", "", true, false):
		if node.get_script() == SCATTERED_SCRIPT:
			count += 1
	return count


func _check_touch_buttons() -> bool:
	var controls: Node = main.get_node_or_null("MobileControls")
	if controls == null:
		return false
	var wanted: Array[StringName] = [&"left", &"right", &"down", &"a"]
	var found: Array[StringName] = []
	for node in controls.find_children("*", "TouchScreenButton", true, false):
		var button := node as TouchScreenButton
		if button.modulate.a >= 1.0:
			return false #touch controls must stay semi-transparent
		found.append(button.action)
	for action in wanted:
		if not found.has(action):
			return false
	return found.size() >= wanted.size()
