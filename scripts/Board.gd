extends Node2D
class_name Board

const BOARD_SIZE = 8
const SQUARE_SIZE = 64
const BOARD_OFFSET = Vector2(100, 60)

var squares = []
var pieces = []
var selected_piece = null
var current_turn = Piece.Team.WHITE
var valid_move_highlights = []
var game_ended = false
var last_move_from = null
var last_move_to = null

# 特效设置
var effects_enabled = true
var camera_shake_enabled = true
var move_trail_enabled = true
var camera_shake_intensity = 0.0
var camera_original_position: Vector2

# 移动轨迹
var move_trail: Line2D = null
var current_trail_tween: Tween = null

signal move_made(from, to)
signal game_over(winner)
signal check_mate(loser)
signal stale_mate()

func _ready():
	position = BOARD_OFFSET
	create_board()
	setup_pieces()
	setup_move_trail()
	camera_original_position = position

func _process(delta):
	# 相机震动效果
	if camera_shake_intensity > 0:
		camera_shake_intensity -= delta * 10.0
		if camera_shake_intensity > 0:
			var shake_offset = Vector2(
				randf_range(-camera_shake_intensity, camera_shake_intensity),
				randf_range(-camera_shake_intensity, camera_shake_intensity)
			)
			position = camera_original_position + shake_offset
		else:
			position = camera_original_position

func setup_move_trail():
	move_trail = Line2D.new()
	add_child(move_trail)
	move_trail.width = 3.0
	move_trail.default_color = Color(1, 1, 0, 0.5)
	move_trail.z_index = 4
	move_trail.visible = false

func set_move_trail_enabled(enabled: bool):
	move_trail_enabled = enabled
	if not enabled:
		hide_move_trail()

func create_board():
	# 创建棋盘背景
	var board_bg = ColorRect.new()
	board_bg.size = Vector2(SQUARE_SIZE * BOARD_SIZE + 20, SQUARE_SIZE * BOARD_SIZE + 20)
	board_bg.position = Vector2(-10, -10)
	board_bg.color = Color(0.2, 0.15, 0.1)
	board_bg.z_index = -1
	add_child(board_bg)
	
	# 创建坐标标签
	create_board_labels()
	
	# 创建棋盘格子
	for y in range(BOARD_SIZE):
		var row = []
		for x in range(BOARD_SIZE):
			var square = ColorRect.new()
			square.size = Vector2(SQUARE_SIZE, SQUARE_SIZE)
			square.position = Vector2(x * SQUARE_SIZE, y * SQUARE_SIZE)
			
			if (x + y) % 2 == 0:
				square.color = Color(0.94, 0.85, 0.71)
			else:
				square.color = Color(0.54, 0.39, 0.28)
			
			add_child(square)
			row.append(square)
		squares.append(row)

func create_board_labels():
	# 添加列标签 (a-h)
	for x in range(BOARD_SIZE):
		var label = Label.new()
		label.text = char('a'.unicode_at(0) + x)
		label.position = Vector2(x * SQUARE_SIZE + SQUARE_SIZE/2 - 10, BOARD_SIZE * SQUARE_SIZE + 5)
		label.add_theme_font_size_override("font_size", 16)
		label.modulate = Color(0.8, 0.8, 0.8)
		add_child(label)
	
	# 添加行标签 (1-8)
	for y in range(BOARD_SIZE):
		var label = Label.new()
		label.text = str(8 - y)
		label.position = Vector2(-25, y * SQUARE_SIZE + SQUARE_SIZE/2 - 10)
		label.add_theme_font_size_override("font_size", 16)
		label.modulate = Color(0.8, 0.8, 0.8)
		add_child(label)

func setup_pieces():
	for y in range(BOARD_SIZE):
		var row = []
		for x in range(BOARD_SIZE):
			row.append(null)
		pieces.append(row)
	
	var white_order = [
		Piece.Type.ROOK, Piece.Type.KNIGHT, Piece.Type.BISHOP, Piece.Type.QUEEN,
		Piece.Type.KING, Piece.Type.BISHOP, Piece.Type.KNIGHT, Piece.Type.ROOK
	]
	
	for x in range(BOARD_SIZE):
		create_piece(white_order[x], Piece.Team.WHITE, Vector2i(x, 7))
		create_piece(Piece.Type.PAWN, Piece.Team.WHITE, Vector2i(x, 6))
		create_piece(white_order[x], Piece.Team.BLACK, Vector2i(x, 0))
		create_piece(Piece.Type.PAWN, Piece.Team.BLACK, Vector2i(x, 1))

func create_piece(type: Piece.Type, color: Piece.Team, pos: Vector2i):
	var piece_scene = preload("res://scenes/Piece.tscn")
	var piece = piece_scene.instantiate()
	piece.piece_type = type
	piece.piece_color = color
	piece.board_position = pos
	piece.board_ref = self
	piece.position = Vector2(pos.x * SQUARE_SIZE + SQUARE_SIZE/2, pos.y * SQUARE_SIZE + SQUARE_SIZE/2)
	
	add_child(piece)
	pieces[pos.y][pos.x] = piece

func _input(event):
	if game_ended:
		return
		
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if current_turn == Piece.Team.WHITE:
			var local_pos = get_local_mouse_position()
			handle_click(local_pos)

func handle_click(local_pos: Vector2):
	var board_pos = Vector2i(int(local_pos.x / SQUARE_SIZE), int(local_pos.y / SQUARE_SIZE))
	
	if not is_valid_position(board_pos):
		return
	
	var clicked_piece = get_piece_at(board_pos)
	
	if selected_piece:
		if board_pos in selected_piece.get_valid_moves():
			var from_pos = selected_piece.board_position
			animate_piece_move(selected_piece.board_position, board_pos)
			clear_selection()
		else:
			clear_selection()
			if clicked_piece and clicked_piece.piece_color == current_turn:
				select_piece(clicked_piece)
	else:
		if clicked_piece and clicked_piece.piece_color == current_turn:
			select_piece(clicked_piece)

func select_piece(piece):
	if selected_piece:
		selected_piece.set_selected(false)
	
	selected_piece = piece
	selected_piece.set_selected(true)
	highlight_valid_moves(piece)

func clear_selection():
	if selected_piece:
		selected_piece.set_selected(false)
	selected_piece = null
	clear_highlights()

func highlight_valid_moves(piece):
	clear_highlights()
	var moves = piece.get_valid_moves()
	
	for move in moves:
		var highlight_scene = preload("res://scenes/MoveHighlight.tscn")
		var highlight = highlight_scene.instantiate()
		highlight.position = Vector2(move.x * SQUARE_SIZE, move.y * SQUARE_SIZE)
		add_child(highlight)
		valid_move_highlights.append(highlight)

func clear_highlights():
	for highlight in valid_move_highlights:
		highlight.queue_free()
	valid_move_highlights.clear()

func animate_piece_move(from: Vector2i, to: Vector2i):
	var piece = pieces[from.y][from.x]
	
	# 显示移动轨迹
	show_move_trail(from, to)
	
	# 动画移动
	var target_pos = Vector2(to.x * SQUARE_SIZE + SQUARE_SIZE/2, to.y * SQUARE_SIZE + SQUARE_SIZE/2)
	piece.animate_move(target_pos)
	
	# 等待移动完成
	await piece.move_completed
	
	# 隐藏轨迹
	hide_move_trail()
	
	# 执行实际移动逻辑
	execute_move(from, to)

func show_move_trail(from: Vector2i, to: Vector2i):
	# 如果轨迹线被禁用，直接返回
	if not move_trail_enabled:
		return
	
	# 停止之前的动画
	if current_trail_tween and current_trail_tween.is_valid():
		current_trail_tween.kill()
	
	# 重置透明度和可见性
	move_trail.modulate.a = 1.0
	move_trail.visible = true
	
	# 清除之前的点
	move_trail.clear_points()
	move_trail.add_point(Vector2(from.x * SQUARE_SIZE + SQUARE_SIZE/2, from.y * SQUARE_SIZE + SQUARE_SIZE/2))
	move_trail.add_point(Vector2(to.x * SQUARE_SIZE + SQUARE_SIZE/2, to.y * SQUARE_SIZE + SQUARE_SIZE/2))
	
	# 轨迹渐隐效果
	current_trail_tween = create_tween()
	current_trail_tween.tween_property(move_trail, "modulate:a", 0.0, 0.5).set_delay(0.3)
	current_trail_tween.tween_callback(func(): move_trail.visible = false)

func hide_move_trail():
	# 停止动画
	if current_trail_tween and current_trail_tween.is_valid():
		current_trail_tween.kill()
	
	# 重置状态
	move_trail.visible = false
	move_trail.modulate.a = 1.0
	move_trail.clear_points()

func execute_move(from: Vector2i, to: Vector2i):
	var piece = pieces[from.y][from.x]
	var captured = pieces[to.y][to.x]
	
	# 清除所有兵的 just_moved_two 标记
	clear_en_passant_flags()
	
	# 检查是否是兵的两格移动
	if piece.piece_type == Piece.Type.PAWN and abs(to.y - from.y) == 2:
		piece.just_moved_two = true
	
	# 处理吃过路兵
	if piece.piece_type == Piece.Type.PAWN and abs(to.x - from.x) == 1 and not captured:
		var en_passant_target_y = from.y
		var en_passant_target = pieces[en_passant_target_y][to.x]
		if en_passant_target:
			en_passant_target.animate_capture()
			await en_passant_target.capture_animation_finished
			pieces[en_passant_target_y][to.x] = null
			en_passant_target.queue_free()
	
	# 处理王车易位
	if piece.piece_type == Piece.Type.KING and abs(to.x - from.x) == 2:
		if to.x > from.x:  # 短易位
			var rook = pieces[from.y][7]
			pieces[from.y][7] = null
			pieces[from.y][5] = rook
			rook.board_position = Vector2i(5, from.y)
			var rook_target = Vector2(5 * SQUARE_SIZE + SQUARE_SIZE/2, from.y * SQUARE_SIZE + SQUARE_SIZE/2)
			rook.animate_move(rook_target)
			rook.has_moved = true
		else:  # 长易位
			var rook = pieces[from.y][0]
			pieces[from.y][0] = null
			pieces[from.y][3] = rook
			rook.board_position = Vector2i(3, from.y)
			var rook_target = Vector2(3 * SQUARE_SIZE + SQUARE_SIZE/2, from.y * SQUARE_SIZE + SQUARE_SIZE/2)
			rook.animate_move(rook_target)
			rook.has_moved = true
	
	# 处理吃子
	if captured:
		captured.animate_capture()
		if captured.piece_type == Piece.Type.KING:
			game_ended = true
			emit_signal("game_over", piece.piece_color)
		await captured.capture_animation_finished
		captured.queue_free()
	
	# 移动棋子
	pieces[to.y][to.x] = piece
	pieces[from.y][from.x] = null
	piece.board_position = to
	piece.has_moved = true
	
	# 检查兵的升变
	if piece.piece_type == Piece.Type.PAWN:
		var promotion_row = 0 if piece.piece_color == Piece.Team.WHITE else 7
		if to.y == promotion_row:
			promote_pawn(piece, to)
	
	# 记录最后一步
	last_move_from = from
	last_move_to = to
	
	# 继续游戏流程
	if not game_ended:
		# 先切换回合
		if current_turn == Piece.Team.WHITE:
			current_turn = Piece.Team.BLACK
		else:
			current_turn = Piece.Team.WHITE
		
		# 检查游戏状态
		check_game_state()
		
		# 发出移动完成信号（只有在游戏未结束时）
		if not game_ended:
			emit_signal("move_made", from, to)

func move_piece(from: Vector2i, to: Vector2i):
	# 防止在动画过程中重复调用
	if selected_piece or game_ended:
		return
	
	# AI移动时也使用动画
	animate_piece_move(from, to)

func shake_camera():
	if camera_shake_enabled and effects_enabled:
		camera_shake_intensity = 5.0

func set_effects_enabled(enabled: bool):
	effects_enabled = enabled

func set_camera_shake_enabled(enabled: bool):
	camera_shake_enabled = enabled

func clear_en_passant_flags():
	for y in range(BOARD_SIZE):
		for x in range(BOARD_SIZE):
			var piece = pieces[y][x]
			if piece and piece.piece_type == Piece.Type.PAWN:
				piece.just_moved_two = false

func promote_pawn(pawn: Piece, pos: Vector2i):
	# 简单处理：自动升变为皇后
	pawn.piece_type = Piece.Type.QUEEN
	pawn.queue_free()
	create_piece(Piece.Type.QUEEN, pawn.piece_color, pos)

func is_position_under_attack(pos: Vector2i, by_color: Piece.Team) -> bool:
	var attacking_color = Piece.Team.BLACK if by_color == Piece.Team.WHITE else Piece.Team.WHITE
	
	for y in range(BOARD_SIZE):
		for x in range(BOARD_SIZE):
			var piece = pieces[y][x]
			if piece and piece.piece_color == attacking_color:
				# 特殊处理兵的攻击范围
				if piece.piece_type == Piece.Type.PAWN:
					var direction = -1 if piece.piece_color == Piece.Team.WHITE else 1
					for dx in [-1, 1]:
						var attack_pos = piece.board_position + Vector2i(dx, direction)
						if attack_pos == pos:
							return true
				# 特殊处理国王的攻击范围（避免递归）
				elif piece.piece_type == Piece.Type.KING:
					if abs(pos.x - piece.board_position.x) <= 1 and \
					   abs(pos.y - piece.board_position.y) <= 1:
						return true
				else:
					# 其他棋子正常检查
					var moves = piece.get_valid_moves()
					if pos in moves:
						return true
	
	return false

func find_king(color: Piece.Team) -> Piece:
	for y in range(BOARD_SIZE):
		for x in range(BOARD_SIZE):
			var piece = pieces[y][x]
			if piece and piece.piece_type == Piece.Type.KING and piece.piece_color == color:
				return piece
	return null

func is_king_in_check(color: Piece.Team) -> bool:
	var king = find_king(color)
	if king:
		return is_position_under_attack(king.board_position, color)
	return false

func has_legal_moves(color: Piece.Team) -> bool:
	var pieces_of_color = get_all_pieces_for_color(color)
	for piece in pieces_of_color:
		if piece.get_valid_moves().size() > 0:
			return true
	return false

func check_game_state():
	var opponent_color = Piece.Team.BLACK if current_turn == Piece.Team.WHITE else Piece.Team.WHITE
	
	if is_king_in_check(opponent_color):
		if not has_legal_moves(opponent_color):
			# 将死
			game_ended = true
			emit_signal("check_mate", opponent_color)
	else:
		if not has_legal_moves(opponent_color):
			# 僵局
			game_ended = true
			emit_signal("stale_mate")

func get_piece_at(pos: Vector2i):
	if is_valid_position(pos):
		return pieces[pos.y][pos.x]
	return null

func is_valid_position(pos: Vector2i) -> bool:
	return pos.x >= 0 and pos.x < BOARD_SIZE and pos.y >= 0 and pos.y < BOARD_SIZE

func get_all_pieces_for_color(color: Piece.Team) -> Array:
	var result = []
	for y in range(BOARD_SIZE):
		for x in range(BOARD_SIZE):
			var piece = pieces[y][x]
			if piece and piece.piece_color == color:
				result.append(piece)
	return result

func switch_to_player_turn():
	if not game_ended:
		current_turn = Piece.Team.WHITE
