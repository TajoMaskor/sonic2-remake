extends Node
##Headless level audit: walks the whole level with raycasts and compares the
##collision layer against the visual layers, so geometry gaps ("fall through"
##spots) and invisible walls are found without a screen.
##  godot --headless --path . res://Game/tools/LevelAudit.tscn
##Exit code is always 0; read the [AUDIT] lines.

const STEP: float = 8.0
const CLIMB_LIMIT: float = 40.0

var main: Node
var level: Node2D
var player: MoonCastPlayer2D
var _world: Rect2


func _ready() -> void:
	main = $Main
	await get_tree().process_frame
	level = main.manager.level
	player = main.manager.player
	main.manager.lives = 99

	var tm: TileMapLayer = level.get_node("Tiles/CollisionLayer")
	var used := tm.get_used_rect()
	var ts: Vector2i = tm.tile_set.tile_size
	_world = Rect2(tm.global_position + Vector2(used.position) * Vector2(ts), Vector2(used.size) * Vector2(ts))
	print("[AUDIT] world=", _world)

	_scan_floor()
	_detail_scan()
	_compare_cells(tm)
	get_tree().quit(0)


##Optional fine scan around DETAIL_X (env) to inspect a hole found by the runner.
func _detail_scan() -> void:
	var detail: String = OS.get_environment("DETAIL_X")
	if detail == "":
		return
	var center_x := float(detail)
	var line := ""
	for dx in range(-80, 81, 2):
		var y := _ground_y(center_x + dx)
		line += "%d:%s " % [dx, "INF" if y == INF else str(int(y))]
	print("[AUDIT] detail around %.0f: %s" % [center_x, line])


func _ground_y(x: float) -> float:
	var query := PhysicsRayQueryParameters2D.create(
		Vector2(x, _world.position.y - 200.0),
		Vector2(x, _world.end.y + 400.0),
		1
	)
	query.exclude = [player.get_rid()]
	var hit := level.get_world_2d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return INF
	return (hit["position"] as Vector2).y


func _scan_floor() -> void:
	var prev_y: float = INF
	var prev_x: float = _world.position.x
	var gap_start: float = NAN
	var deep_start: float = NAN
	var deep_min_y: float = 0.0
	var climb: Array = []
	var drops: int = 0
	var x := _world.position.x
	while x <= _world.end.x:
		var y := _ground_y(x)
		if y == INF:
			if is_nan(gap_start):
				gap_start = x
		else:
			if not is_nan(gap_start):
				print("[AUDIT] GAP x=%.0f..%.0f (%.0f px)" % [gap_start, x, x - gap_start])
				gap_start = NAN
			#Very low floor = a death pit once the player falls below death_y.
			if y > 400.0:
				if is_nan(deep_start):
					deep_start = x
					deep_min_y = y
				deep_min_y = maxf(deep_min_y, y)
			elif not is_nan(deep_start):
				print("[AUDIT] DEATH PIT x=%.0f..%.0f lowest_y=%.0f" % [deep_start, x, deep_min_y])
				deep_start = NAN
			if prev_y != INF:
				if prev_y - y > 24.0: #surface went up -> wall / step
					climb.append([prev_x, y, prev_y - y])
				elif y - prev_y > 24.0: #surface went down -> ledge
					drops += 1
			prev_y = y
		prev_x = x
		x += STEP
	if not is_nan(gap_start):
		print("[AUDIT] GAP x=%.0f..%.0f (%.0f px)" % [gap_start, _world.end.x, _world.end.x - gap_start])
	if not is_nan(deep_start):
		print("[AUDIT] DEATH PIT x=%.0f..%.0f lowest_y=%.0f" % [deep_start, _world.end.x, deep_min_y])

	#Merge consecutive climb samples into wall runs.
	var run_start: float = NAN
	var run_max: float = 0.0
	var run_end: float = NAN
	var walls: Array = []
	for c in climb:
		if is_nan(run_start):
			run_start = c[0]
			run_max = c[2]
		elif c[0] - run_end > STEP * 1.5:
			walls.append([run_start, run_end, run_max])
			run_start = c[0]
			run_max = c[2]
		else:
			run_max = maxf(run_max, c[2])
		run_end = c[0]
	if not is_nan(run_start):
		walls.append([run_start, run_end, run_max])
	for w in walls:
		print("[AUDIT] STEP UP x=%.0f..%.0f height=%.0f%s" % [
			w[0], w[1], w[2], "  <-- TOO TALL TO JUMP" if w[2] > CLIMB_LIMIT else ""])
	print("[AUDIT] ledges down: %d" % drops)


func _compare_cells(collision_layer: TileMapLayer) -> void:
	var visual_layers: Array[TileMapLayer] = []
	for name in ["VisualLayer FG", "VisualLayer BG", "VisualLayer BG2"]:
		visual_layers.append(level.get_node("Tiles/" + name))

	#Collision cells with no visual tile at the same coordinates are the only
	#ones that are truly invisible. (The visual layers are decoration; their
	#per-tile polygons do not drive gameplay collision.)
	var invisible: Array[Vector2i] = []
	for cell in collision_layer.get_used_cells():
		var drawn := false
		for visual in visual_layers:
			if visual.get_cell_source_id(cell) != -1:
				drawn = true
				break
		if not drawn:
			invisible.append(cell)

	print("[AUDIT] collision cells checked: %d" % collision_layer.get_used_cells().size())
	_print_cells("INVISIBLE COLLISION (no visual tile)", invisible)


func _print_cells(label: String, cells: Array[Vector2i]) -> void:
	cells.sort_custom(func(a, b): return a.x < b.x or (a.x == b.x and a.y < b.y))
	print("[AUDIT] %s: %d" % [label, cells.size()])
	var line := ""
	for cell in cells:
		line += "%d,%d " % [cell.x, cell.y]
		if line.length() > 120:
			print("[AUDIT]   ", line)
			line = ""
	if line != "":
		print("[AUDIT]   ", line)
