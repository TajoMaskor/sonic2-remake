extends VisibleOnScreenNotifier2D
##Basic object that will make sure it is not onscreen at any given moment, for panning the camera to
##fit a certain area.
##
##Limits are recomputed from *all* stops currently on screen instead of
##save/restore pairs. The old approach stored the previous value in a single int
##per side, so overlapping stops (or a stop exiting on the other side of the
##camera) wrote 0 back into the camera limits and made the camera jump.
class_name CamStop

##The target [Camera2D] which will be limited.
@export var target:Camera2D
##If enabled, this [CamStop] will limit the camera's horizontal movement.
@export var limit_x:bool = true
##If enabled, this [CamStop] will limit the camera's vertical movement.
@export var limit_y:bool = true

#Camera instance id -> the stops currently limiting it.
static var _active_stops:Dictionary = {}
#Camera instance id -> its limits before any stop was applied.
static var _original_limits:Dictionary = {}


func _ready() -> void:
	if not is_instance_valid(target):
		push_warning("No valid target set for CamStop ", name, "!")
		return
	
	connect(&"screen_entered", _on_screen_entered)
	connect(&"screen_exited", _on_screen_exited)


func _on_screen_entered() -> void:
	var id:int = target.get_instance_id()
	if not _original_limits.has(id):
		_original_limits[id] = {
			"left": target.limit_left,
			"right": target.limit_right,
			"top": target.limit_top,
			"bottom": target.limit_bottom,
		}
	var stops:Array = _active_stops.get(id, [])
	if not stops.has(self):
		stops.append(self)
	_active_stops[id] = stops
	_recompute(id)


func _on_screen_exited() -> void:
	var id:int = target.get_instance_id()
	var stops:Array = _active_stops.get(id, [])
	stops.erase(self)
	_active_stops[id] = stops
	_recompute(id)


##Reapply every active stop on top of the camera's original limits.
static func _recompute(id:int) -> void:
	if not _original_limits.has(id):
		return
	
	var camera := instance_from_id(id) as Camera2D
	if camera == null:
		_original_limits.erase(id)
		_active_stops.erase(id)
		return
	
	var original:Dictionary = _original_limits[id]
	var left:int = original["left"]
	var right:int = original["right"]
	var top:int = original["top"]
	var bottom:int = original["bottom"]
	
	for stop in _active_stops.get(id, []):
		if not is_instance_valid(stop) or not is_instance_valid(stop.target):
			continue
		if stop.limit_x:
			if camera.global_position.x > stop.global_position.x:
				left = maxi(left, int(stop.global_position.x + stop.rect.position.x + stop.rect.size.x))
			else:
				right = mini(right, int(stop.global_position.x + stop.rect.position.x))
		if stop.limit_y:
			if camera.global_position.y < stop.global_position.y:
				bottom = mini(bottom, int(stop.global_position.y + stop.rect.position.y))
			else:
				top = maxi(top, int(stop.global_position.y + stop.rect.position.y + stop.rect.size.y))
	
	camera.limit_left = left
	camera.limit_right = right
	camera.limit_top = top
	camera.limit_bottom = bottom
