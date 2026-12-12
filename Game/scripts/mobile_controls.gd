extends CanvasLayer
##Semi-transparent touch controls for landscape phones:
##left / right arrows, a ROLL (down) button and a big jump button.
##Uses TouchScreenButton so several fingers can be held at once.

const PAD_TEXTURE := preload("res://Demo/gui/VirtualDPad.png")
const FONT_PATH := "res://Demo/gui/fonts_and_text/GreenHillSans.ttf"
const KNOB_REGION := Rect2(22, 334, 155, 155)

var manager: GameManager

var _left: TouchScreenButton
var _right: TouchScreenButton
var _roll: TouchScreenButton
var _jump: TouchScreenButton
var _left_label: Label
var _right_label: Label
var _roll_label: Label
var _jump_label: Label
var _font: Font


func _ready() -> void:
	layer = 10
	_font = load(FONT_PATH)
	_build()
	get_viewport().size_changed.connect(_layout)
	_layout()


func setup(game_manager: GameManager) -> void:
	manager = game_manager


func _build() -> void:
	_left = _make_button(&"left", 0.34, true)
	_right = _make_button(&"right", 0.34, true)
	_roll = _make_button(&"down", 0.28, false)
	_jump = _make_button(&"a", 0.46, false)

	_left_label = _make_label("<")
	_right_label = _make_label(">")
	_roll_label = _make_label("ROLL")
	_jump_label = _make_label("A")


func _make_button(action: StringName, scale_value: float, passby: bool) -> TouchScreenButton:
	var button := TouchScreenButton.new()
	button.action = action
	button.texture_normal = _make_knob_texture()
	button.scale = Vector2(scale_value, scale_value)
	button.modulate = Color(1, 1, 1, 0.48)
	button.passby_press = passby
	button.visibility_mode = TouchScreenButton.VISIBILITY_ALWAYS
	var shape := CircleShape2D.new()
	shape.radius = 70.0
	button.shape = shape
	add_child(button)
	return button


func _make_knob_texture() -> AtlasTexture:
	var texture := AtlasTexture.new()
	texture.atlas = PAD_TEXTURE
	texture.region = KNOB_REGION
	return texture


func _make_label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if _font != null:
		label.add_theme_font_override("font", _font)
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", Color(1, 1, 1, 0.92))
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	label.add_theme_constant_override("outline_size", 4)
	label.modulate.a = 0.75
	add_child(label)
	return label


func _layout() -> void:
	var size := get_viewport().get_visible_rect().size
	var left_pos := Vector2(56, size.y - 56)
	var right_pos := Vector2(138, size.y - 56)
	var roll_pos := Vector2(97, size.y - 124)
	var jump_pos := Vector2(size.x - 68, size.y - 66)

	_left.position = left_pos
	_right.position = right_pos
	_roll.position = roll_pos
	_jump.position = jump_pos

	_place_label(_left_label, left_pos, 14)
	_place_label(_right_label, right_pos, 14)
	_place_label(_roll_label, roll_pos, 10)
	_place_label(_jump_label, jump_pos, 18)


func _place_label(label: Label, center: Vector2, font_size: int) -> void:
	label.add_theme_font_size_override("font_size", font_size)
	label.size = Vector2(60, 26)
	label.position = center - Vector2(30, 13)
