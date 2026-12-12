extends CanvasLayer
##Minimal mobile HUD: rings, score, time, lives + centered toast messages.

const FONT_PATH := "res://Demo/gui/fonts_and_text/GreenHillSans.ttf"

var manager: GameManager

var _rings_label: Label
var _score_label: Label
var _time_label: Label
var _lives_label: Label
var _title_label: Label
var _toast_label: Label
var _toast_tween: Tween
var _font: Font


func _ready() -> void:
	layer = 5
	_build()


func setup(game_manager: GameManager) -> void:
	manager = game_manager
	if manager != null and not manager.toast.is_connected(_on_toast):
		manager.toast.connect(_on_toast)
		manager.state_changed.connect(_refresh)


func _build() -> void:
	_font = load(FONT_PATH)

	var root := Control.new()
	root.name = "Root"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var stats := VBoxContainer.new()
	stats.name = "Stats"
	stats.position = Vector2(10, 6)
	stats.add_theme_constant_override("separation", -2)
	root.add_child(stats)

	_rings_label = _make_label("RINGS  0", 12, Color(1.0, 0.94, 0.55))
	_score_label = _make_label("SCORE  0", 10, Color.WHITE)
	_time_label = _make_label("TIME   0:00", 10, Color.WHITE)
	_lives_label = _make_label("LIVES  3", 10, Color(0.85, 0.95, 1.0))
	stats.add_child(_rings_label)
	stats.add_child(_score_label)
	stats.add_child(_time_label)
	stats.add_child(_lives_label)

	_title_label = _make_label("SAKURA HILL  -  ACT 1", 11, Color(1, 1, 1, 0.92))
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(_title_label)

	_toast_label = _make_label("", 18, Color(1, 0.98, 0.7))
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.modulate.a = 0.0
	root.add_child(_toast_label)


func _make_label(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _font != null:
		label.add_theme_font_override("font", _font)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	label.add_theme_constant_override("outline_size", 4)
	return label


func _process(_delta: float) -> void:
	var viewport_size := get_viewport().get_visible_rect().size
	_title_label.size = Vector2(viewport_size.x, 16)
	_title_label.position = Vector2(0, 6)

	_toast_label.size = Vector2(viewport_size.x, 30)
	_toast_label.position = Vector2(0, viewport_size.y * 0.3)

	if manager == null:
		return
	_rings_label.text = "RINGS  %d" % manager.rings
	_score_label.text = "SCORE  %d" % manager.score
	_time_label.text = "TIME   %s" % manager.time_text()
	_lives_label.text = "LIVES  %d" % maxi(manager.lives, 0)
	_rings_label.add_theme_color_override(
		"font_color",
		Color(1.0, 0.94, 0.55) if manager.rings > 0 else Color(1.0, 0.35, 0.35)
	)


func _refresh() -> void:
	if manager == null:
		return
	if manager.cleared:
		_toast_label.modulate.a = 1.0


func _on_toast(text: String, duration: float) -> void:
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()
	_toast_label.text = text
	_toast_label.modulate.a = 1.0
	_toast_tween = create_tween()
	_toast_tween.tween_interval(maxf(duration, 0.2))
	_toast_tween.tween_property(_toast_label, "modulate:a", 0.0, 0.35)
