extends Node2D

@onready var board = $Board
@onready var ui_container = $UIContainer
@onready var status_label = $UIContainer/StatusPanel/StatusLabel
@onready var turn_indicator = $UIContainer/StatusPanel/TurnIndicator
@onready var restart_button = $UIContainer/ButtonPanel/RestartButton
@onready var settings_button = $UIContainer/ButtonPanel/SettingsButton
@onready var settings_panel = $SettingsPanel
@onready var game_title = $UIContainer/TitleLabel

var ai_thinking = false
var game_over = false

func _ready():
	setup_ui()
	
	# 连接信号
	board.connect("move_made", _on_move_made)
	board.connect("game_over", _on_game_over)
	board.connect("check_mate", _on_check_mate)
	board.connect("stale_mate", _on_stale_mate)
	restart_button.connect("pressed", _on_restart_pressed)
	
	# 设置按钮
	if settings_button:
		settings_button.connect("pressed", _on_settings_pressed)
	
	# 设置面板初始化
	if settings_panel and settings_panel.has_method("_ready"):
		if "board_ref" in settings_panel:
			settings_panel.board_ref = board
		settings_panel.hide()
	
	# 初始化游戏状态
	update_status_label()
	restart_button.visible = true

func setup_ui():
# 设置UI容器（右侧窄侧栏）
	ui_container.position = Vector2(960, 0)
	ui_container.size = Vector2(320, 720)
	
	# 设置标题
	game_title.text = "国际象棋"
	game_title.add_theme_font_size_override("font_size", 36)
	game_title.position = Vector2(160, 30)
	
	# 设置状态面板
	var status_panel = ui_container.get_node("StatusPanel")
	status_panel.position = Vector2(20, 90)
	status_panel.size = Vector2(280, 120)
	
	# 设置状态标签
	status_label.add_theme_font_size_override("font_size", 24)
	status_label.position = Vector2(10, 12)
	
	# 设置回合指示器
	turn_indicator.position = Vector2(10, 60)
	turn_indicator.size = Vector2(260, 36)
	
	# 设置按钮面板
	var button_panel = ui_container.get_node("ButtonPanel")
	button_panel.position = Vector2(20, 240)
	
	# 设置按钮样式
	restart_button.position = Vector2(0, 0)
	restart_button.size = Vector2(280, 50)
	restart_button.add_theme_font_size_override("font_size", 18)
	
	settings_button.position = Vector2(0, 70)
	settings_button.size = Vector2(280, 50)
	settings_button.add_theme_font_size_override("font_size", 18)
	
	# 设置设置面板（居中模态位置）
	if settings_panel:
		settings_panel.position = Vector2(490, 260)
		settings_panel.size = Vector2(300, 200)

func update_status_label():
	if board.current_turn == Piece.Team.WHITE:
		if board.is_king_in_check(Piece.Team.WHITE):
			status_label.text = "白方回合（将军！）"
			status_label.modulate = Color.WHITE
			update_turn_indicator(Piece.Team.WHITE, true)
		else:
			status_label.text = "白方回合"
			status_label.modulate = Color.WHITE
			update_turn_indicator(Piece.Team.WHITE, false)
	else:
		if board.is_king_in_check(Piece.Team.BLACK):
			status_label.text = "黑方回合（将军！）"
			status_label.modulate = Color(0.3, 0.3, 0.3)  # 深灰色而不是纯黑
			update_turn_indicator(Piece.Team.BLACK, true)
		else:
			status_label.text = "黑方回合"
			status_label.modulate = Color(0.3, 0.3, 0.3)  # 深灰色而不是纯黑
			update_turn_indicator(Piece.Team.BLACK, false)

func update_turn_indicator(team: Piece.Team, in_check: bool):
	if team == Piece.Team.WHITE:
		turn_indicator.color = Color.WHITE
	else:
		turn_indicator.color = Color(0.2, 0.2, 0.2)  # 黑方用深灰色
	
	if in_check:
		turn_indicator.color = Color(1, 0.5, 0)  # 将军时用橙色

func _on_move_made(from, to):
	if game_over:
		return
	
	# 更新状态显示
	update_status_label()
	
	# 玩家移动后，轮到AI
	if board.current_turn == Piece.Team.BLACK and not ai_thinking:
		status_label.text = "黑方思考中..."
		status_label.modulate = Color(0.6, 0.6, 0.6)  # 思考时用浅灰色
		ai_thinking = true
		# 添加短暂延迟，让玩家能看到状态变化
		await get_tree().create_timer(0.5).timeout
		make_ai_move()

func make_ai_move():
	if game_over or not ai_thinking:  # 添加额外检查
		return
		
	var best_move = ChessAI.get_best_move(board)
	if best_move.has("from"):
		board.move_piece(best_move.from, best_move.to)
		# 移动完成后不要立即切换回合，等待move_made信号
	else:
		_on_stale_mate()
	
	ai_thinking = false

func _on_game_over(winner):
	game_over = true
	if winner == Piece.Team.WHITE:
		status_label.text = "游戏结束！白方获胜！"
		status_label.modulate = Color.GREEN
	else:
		status_label.text = "游戏结束！黑方获胜！"
		status_label.modulate = Color.RED
	restart_button.visible = true

func _on_check_mate(loser):
	game_over = true
	if loser == Piece.Team.WHITE:
		status_label.text = "将死！黑方获胜！"
		status_label.modulate = Color.RED
	else:
		status_label.text = "将死！白方获胜！"
		status_label.modulate = Color.GREEN
	restart_button.visible = true

func _on_stale_mate():
	game_over = true
	status_label.text = "僵局！平局！"
	status_label.modulate = Color.YELLOW
	restart_button.visible = true

func _on_restart_pressed():
	get_tree().reload_current_scene()

func _on_settings_pressed():
	if settings_panel:
		settings_panel.visible = !settings_panel.visible
