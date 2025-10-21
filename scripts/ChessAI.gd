extends Node
class_name ChessAI

static func get_best_move(board: Board) -> Dictionary:
	var best_move = {}
	var best_score = -INF
	var black_pieces = board.get_all_pieces_for_color(Piece.Team.BLACK)
	
	# 收集所有可能的移动
	var all_moves = []
	for piece in black_pieces:
		var moves = piece.get_valid_moves()
		for move in moves:
			all_moves.append({
				"piece": piece,
				"from": piece.board_position,
				"to": move,
				"score": evaluate_move(board, piece, move)
			})
	
	# 根据评分排序，优先考虑好的移动
	all_moves.sort_custom(func(a, b): return a.score > b.score)
	
	# 评估前几个最好的移动
	var moves_to_evaluate = min(all_moves.size(), 10)
	for i in range(moves_to_evaluate):
		var move_data = all_moves[i]
		var piece = move_data.piece
		var move = move_data.to
		
		# 模拟移动
		var original_pos = piece.board_position
		var captured_piece = board.get_piece_at(move)
		var captured_type = null
		var captured_color = null
		
		if captured_piece:
			captured_type = captured_piece.piece_type
			captured_color = captured_piece.piece_color
			board.pieces[move.y][move.x] = null
		
		board.pieces[original_pos.y][original_pos.x] = null
		board.pieces[move.y][move.x] = piece
		piece.board_position = move
		
		# 评估位置
		var score = evaluate_board(board, Piece.Team.BLACK)
		
		# 还原移动
		board.pieces[move.y][move.x] = captured_piece
		board.pieces[original_pos.y][original_pos.x] = piece
		piece.board_position = original_pos
		
		if captured_piece:
			board.pieces[move.y][move.x] = captured_piece
		
		# 更新最佳移动
		if score > best_score:
			best_score = score
			best_move = {
				"from": original_pos,
				"to": move
			}
	
	# 如果没有找到移动，尝试任意合法移动
	if best_move.is_empty() and all_moves.size() > 0:
		var random_move = all_moves[randi() % all_moves.size()]
		best_move = {
			"from": random_move.from,
			"to": random_move.to
		}
	
	return best_move

static func evaluate_move(board: Board, piece: Piece, to: Vector2i) -> float:
	var score = 0.0
	
	# 吃子优先
	var target = board.get_piece_at(to)
	if target:
		score += get_piece_value(target.piece_type) * 10
	
	# 中心控制
	var center_distance = abs(to.x - 3.5) + abs(to.y - 3.5)
	score += (7 - center_distance) * 0.1
	
	# 避免被吃
	if board.is_position_under_attack(to, Piece.Team.BLACK):
		score -= get_piece_value(piece.piece_type) * 5
	
	return score

static func evaluate_board(board: Board, team: Piece.Team) -> float:
	var score = 0.0
	
	for y in range(board.BOARD_SIZE):
		for x in range(board.BOARD_SIZE):
			var piece = board.pieces[y][x]
			if piece:
				var piece_value = get_piece_value(piece.piece_type)
				var position_value = get_position_value(piece, Vector2i(x, y))
				
				if piece.piece_color == team:
					score += piece_value + position_value
				else:
					score -= piece_value + position_value
	
	return score

static func get_piece_value(type: Piece.Type) -> float:
	match type:
		Piece.Type.PAWN: return 1.0
		Piece.Type.KNIGHT: return 3.0
		Piece.Type.BISHOP: return 3.2
		Piece.Type.ROOK: return 5.0
		Piece.Type.QUEEN: return 9.0
		Piece.Type.KING: return 100.0
		_: return 0.0

static func get_position_value(piece: Piece, pos: Vector2i) -> float:
	var value = 0.0
	
	# 中心控制加分
	var center_distance = abs(pos.x - 3.5) + abs(pos.y - 3.5)
	value += (7 - center_distance) * 0.05
	
	# 根据棋子类型的特殊位置评估
	match piece.piece_type:
		Piece.Type.PAWN:
			# 兵前进加分
			if piece.piece_color == Piece.Team.WHITE:
				value += (7 - pos.y) * 0.1
			else:
				value += pos.y * 0.1
		
		Piece.Type.KNIGHT:
			# 马在中心更强
			if pos.x >= 2 and pos.x <= 5 and pos.y >= 2 and pos.y <= 5:
				value += 0.3
		
		Piece.Type.KING:
			# 王在开局应该躲在角落
			if piece.piece_color == Piece.Team.WHITE:
				if pos.y >= 6:
					value += 0.5
			else:
				if pos.y <= 1:
					value += 0.5
	
	return value
