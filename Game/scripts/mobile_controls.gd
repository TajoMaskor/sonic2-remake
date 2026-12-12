extends CanvasLayer
##Semi-transparent touch controls for landscape phones:
##left / right arrows, a ROLL (down) button, a big jump button and pause.
##Uses TouchScreenButton so several fingers can be held at once.
##
##TouchScreenButton draws its texture from the top-left corner of the node
##(draw_texture(texture, Point2()) in the engine source) while the touch shape
##is centered on the texture (shape_centered). Labels are therefore centered on
##the texture's visual center, not on the node origin.

const PAD_TEXTURE := preload("res://Demo/gui/VirtualDPad.png")
const FONT_PATH := "res://Demo/gui/fonts_and_text/GreenHillSans.ttf"
const KNOB_REGION := Rect2(22, 334, 155, 155)

const LEFT_SCALE := 0.34
const RIGHT_SCALE := 0.34
const ROLL_SCALE := 0.28
const JUMP_SCALE := 0.46
const PAUSE_SCALE := 0.22

var manager: GameManager

var _left: TouchScreenButton
var _right: TouchScreenButton
var _roll: TouchScreenButton
var _jump: TouchScreenButton
var _pause: TouchScreenButton
var _left_label: Label
var _right_label: Label
var _roll_label: Label
var _jump_label: Label
var _pause_label: Label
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
	_left = _make_button(&"left", LEFT_SCALE, true)
	_right = _make_button(&"right", RIGHT_SCALE, true)
	_roll = _make_button(&"down", ROLL_SCALE, false)
	_jump = _make_button(&"a", JUMP_SCALE, false)
	_pause = _make_button(&"", PAUSE_SCALE, false)
	_pause.pressed.connect(_on_pause_pressed)

	_left_label = _make_label("<")
	_right_label = _make_label(">")
	_roll_label = _make_label("ROLL")
	_jump_label = _make_label("A")
	_pause_label = _make_label("II")


func _make_button(action: StringName, scale_value: float, passby: bool) -> TouchScreenButton:
	var button := TouchScreenButton.new()
	button.action = action
	button.texture_normal = _make_knob_texture()
	button.scale = Vector2(scale_value, scale_value)
	button.modulate = Color(1, 1, 1, 0.48)
	button.passby_press = passby
	button.visibility_mode = TouchScreenButton.VISIBILITY_ALWAYS
	var shape := CircleShape2D.new()
	#Shape coordinates are in unscaled texture pixels and shape_centered keeps
	#them on the texture center, so match the texture size exactly.
	shape.radius = KNOB_REGION.size.x * 0.5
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
	_left.position = Vector2(56, size.y - 56)
	_right.position = Vector2(138, size.y - 56)
	_roll.position = Vector2(97, size.y - 124)
	_jump.position = Vector2(size.x - 68, size.y - 66)
	_pause.position = Vector2(size.x - 46, 46)

	_place_label(_left_label, _left, 14)
	_place_label(_right_label, _right, 14)
	_place_label(_roll_label, _roll, 10)
	_place_label(_jump_label, _jump, 18)
	_place_label(_pause_label, _pause, 12)


##Center the label on the drawn texture: TouchScreenButton draws from its
##origin, so the visual center is origin + texture size * scale / 2.
func _place_label(label: Label, button: TouchScreenButton, font_size: int) -> void:
	var visual_center := button.position + KNOB_REGION.size * button.scale * 0.5
	label.add_theme_font_size_override("font_size", font_size)
	label.size = Vector2(60, 26)
	label.position = visual_center - Vector2(30, 13)


func _on_pause_pressed() -> void:
	if manager != null:
		manager.toggle_pause()
