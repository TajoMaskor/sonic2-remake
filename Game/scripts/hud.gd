extends CanvasLayer
##Minimal mobile HUD: rings, score, time, lives + centered toast messages,
##plus the end-of-level overlay (game over / level clear) with touch buttons.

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

var _overlay: Control
var _overlay_title: Label
var _overlay_sub: Label
var _retry_button: Button
var _exit_button: Button


func _ready() -> void:
	#Above the touch controls (layer 10) so the end screens get the input.
	layer = 20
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

	_build_overlay(root)


func _build_overlay(root: Control) -> void:
	_overlay = Control.new()
	_overlay.name = "Overlay"
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.visible = false
	root.add_child(_overlay)

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_overlay.add_child(dim)

	var box := VBoxContainer.new()
	box.name = "Box"
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 10)
	_overlay.add_child(box)

	_overlay_title = _make_label("GAME OVER", 30, Color(1, 1, 1))
	_overlay_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_overlay_title)

	_overlay_sub = _make_label("", 12, Color(1, 1, 1, 0.85))
	_overlay_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_overlay_sub)

	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 14)
	box.add_child(buttons)

	_retry_button = _make_button("RETRY")
	_retry_button.pressed.connect(_on_retry_pressed)
	buttons.add_child(_retry_button)

	_exit_button = _make_button("EXIT")
	_exit_button.pressed.connect(_on_exit_pressed)
	buttons.add_child(_exit_button)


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


func _make_button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(150, 46)
	button.focus_mode = Control.FOCUS_NONE
	if _font != null:
		button.add_theme_font_override("font", _font)
	button.add_theme_font_size_override("font_size", 16)
	return button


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
		_show_overlay(
			"LEVEL CLEAR!",
			"SCORE  %d      TIME  %s" % [manager.score, manager.time_text()],
			"PLAY AGAIN"
		)
	elif manager.game_over:
		_show_overlay(
			"GAME OVER",
			"SCORE  %d" % manager.score,
			"RETRY"
		)
	else:
		_overlay.visible = false


func _show_overlay(title: String, subtitle: String, retry_text: String) -> void:
	_overlay_title.text = title
	_overlay_sub.text = subtitle
	_retry_button.text = retry_text
	_overlay.visible = true


func _on_retry_pressed() -> void:
	if manager != null:
		manager.restart_level()


func _on_exit_pressed() -> void:
	if manager != null:
		manager.exit_to_menu()
	else:
		get_tree().quit()


func _on_toast(text: String, duration: float) -> void:
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()
	_toast_label.text = text
	_toast_label.modulate.a = 1.0
	_toast_tween = create_tween()
	_toast_tween.tween_interval(maxf(duration, 0.2))
	_toast_tween.tween_property(_toast_label, "modulate:a", 0.0, 0.35)
