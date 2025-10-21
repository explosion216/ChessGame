extends Control

@onready var title_label = $TitleLabel
@onready var effects_checkbox = $VBoxContainer/EffectsCheckBox
@onready var camera_shake_checkbox = $VBoxContainer/CameraShakeCheckBox
@onready var move_trail_checkbox = $VBoxContainer/MoveTrailCheckBox  # 添加这行
@onready var close_button = $VBoxContainer/CloseButton

var board_ref

func _ready():
	# 创建一个 Panel 作为背景
	var panel = Panel.new()
	add_child(panel)
	move_child(panel, 0)
	panel.size = size
	panel.anchor_right = 1.0
	panel.anchor_bottom = 1.0
	
	# 设置面板样式
	var style = StyleBoxFlat.new()
	style.bg_color = Color(0.2, 0.2, 0.2, 0.95)
	style.corner_radius_top_left = 10
	style.corner_radius_top_right = 10
	style.corner_radius_bottom_left = 10
	style.corner_radius_bottom_right = 10
	style.border_width_left = 2
	style.border_width_top = 2
	style.border_width_right = 2
	style.border_width_bottom = 2
	style.border_color = Color(0.5, 0.5, 0.5)
	panel.add_theme_stylebox_override("panel", style)
	
	# 设置标题
	if title_label:
		title_label.text = "游戏设置"
		title_label.add_theme_font_size_override("font_size", 20)
		title_label.position = Vector2(100, 10)
	
	# 设置容器位置
	if has_node("VBoxContainer"):
		$VBoxContainer.position = Vector2(20, 50)
		$VBoxContainer.size = Vector2(260, 130)
		$VBoxContainer.add_theme_constant_override("separation", 15)
	
	# 连接信号
	if effects_checkbox:
		effects_checkbox.toggled.connect(_on_effects_toggled)
		effects_checkbox.button_pressed = true
		effects_checkbox.add_theme_font_size_override("font_size", 16)
	
	if camera_shake_checkbox:
		camera_shake_checkbox.toggled.connect(_on_camera_shake_toggled)
		camera_shake_checkbox.button_pressed = true
		camera_shake_checkbox.add_theme_font_size_override("font_size", 16)
	
	# 新增移动轨迹复选框
	if move_trail_checkbox:
		move_trail_checkbox.toggled.connect(_on_move_trail_toggled)
		move_trail_checkbox.button_pressed = true
		move_trail_checkbox.add_theme_font_size_override("font_size", 16)
	
	if close_button:
		close_button.pressed.connect(_on_close_pressed)
		close_button.size = Vector2(100, 35)
		close_button.add_theme_font_size_override("font_size", 16)

func _on_effects_toggled(pressed: bool):
	if board_ref:
		board_ref.set_effects_enabled(pressed)

func _on_camera_shake_toggled(pressed: bool):
	if board_ref:
		board_ref.set_camera_shake_enabled(pressed)

func _on_move_trail_toggled(pressed: bool):  # 新增函数
	if board_ref:
		board_ref.set_move_trail_enabled(pressed)

func _on_close_pressed():
	hide()
