extends Node2D
class_name Piece

enum Type { PAWN, ROOK, KNIGHT, BISHOP, QUEEN, KING }
enum Team { WHITE, BLACK }

@export var piece_type: Type
@export var piece_color: Team
var board_position: Vector2i
var board_ref
var has_moved = false
var just_moved_two = false

# 动画相关
var is_selected = false
var is_moving = false
var move_start_pos: Vector2
var move_target_pos: Vector2
var move_progress: float = 0.0
var move_duration: float = 0.5

# 视觉元素
var label: Label
var base_modulate: Color

signal move_completed()
signal capture_animation_finished()

func _ready():
	# 创建棋子视觉表示
	label = Label.new()
	add_child(label)
	label.add_theme_font_size_override("font_size", 36)
	label.position = Vector2(-18, -18)
	
	# 设置棋子符号
	var symbols = {
		Type.PAWN: ["♟", "♙"],
		Type.ROOK: ["♜", "♖"],
		Type.KNIGHT: ["♞", "♘"],
		Type.BISHOP: ["♝", "♗"],
		Type.QUEEN: ["♛", "♕"],
		Type.KING: ["♚", "♔"]
	}
	
	if piece_color == Team.BLACK:
		label.text = symbols[piece_type][0]
		base_modulate = Color.BLACK
	else:
		label.text = symbols[piece_type][1]
		base_modulate = Color.WHITE
	
	label.modulate = base_modulate

func _process(delta):
	# 选中闪烁效果
	if is_selected and not is_moving:
		var alpha = (sin(Time.get_ticks_msec() * 0.003) + 1.0) * 0.3 + 0.4
		modulate.a = alpha
	else:
		modulate.a = 1.0
	
	# 移动动画
	if is_moving:
		move_progress += delta / move_duration
		if move_progress >= 1.0:
			move_progress = 1.0
			is_moving = false
			position = move_target_pos
			emit_signal("move_completed")
		else:
			# 缓动函数：开始加速，中间匀速，结束减速
			var eased_progress = ease_in_out_cubic(move_progress)
			position = move_start_pos.lerp(move_target_pos, eased_progress)

func ease_in_out_cubic(t: float) -> float:
	if t < 0.5:
		return 4.0 * t * t * t
	else:
		var p = 2.0 * t - 2.0
		return 1.0 + p * p * p / 2.0

func set_selected(selected: bool):
	is_selected = selected
	if selected:
		z_index = 10
	else:
		z_index = 5

func animate_move(to_pos: Vector2):
	if is_moving:
		return
	
	move_start_pos = position
	move_target_pos = to_pos
	move_progress = 0.0
	
	# 根据距离调整移动时间
	var distance = move_start_pos.distance_to(move_target_pos)
	move_duration = min(0.3 + distance / 1000.0, 0.8)
	
	is_moving = true
	z_index = 15

func animate_capture():
	# 被吃掉的动画
	var tween = create_tween()
	tween.set_parallel(true)
	
	# 倒下效果
	tween.tween_property(self, "rotation", PI/4, 0.3)
	tween.tween_property(self, "modulate:a", 0.0, 0.5)
	tween.tween_property(self, "scale", Vector2(0.5, 0.5), 0.5)
	
	# 在动画进行中创建粒子效果
	if board_ref and board_ref.effects_enabled:
		# 延迟一点创建粒子，让棋子先开始倒下
		var particle_timer = Timer.new()
		add_child(particle_timer)
		particle_timer.wait_time = 0.15
		particle_timer.one_shot = true
		particle_timer.timeout.connect(func():
			create_capture_particles()
			particle_timer.queue_free()
		)
		particle_timer.start()
		
		# 相机震动
		if board_ref.has_method("shake_camera"):
			board_ref.shake_camera()
	
	# 动画完成后发出信号
	tween.finished.connect(func(): emit_signal("capture_animation_finished"))

func create_capture_particles():
	var particles = CPUParticles2D.new()
	# 将粒子添加为棋子的子节点，这样粒子会跟随棋子移动
	add_child(particles)
	particles.position = Vector2.ZERO  # 相对于棋子的位置
	particles.emitting = true
	particles.amount = 400  # 粒子数量
	particles.lifetime = 0.6
	particles.one_shot = true
	particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	particles.emission_sphere_radius = 15.0
	particles.initial_velocity_min = 80.0
	particles.initial_velocity_max = 200.0
	particles.angular_velocity_min = -360.0
	particles.angular_velocity_max = 360.0
	particles.gravity = Vector2(0, 600)
	particles.scale_amount_min = 0.8
	particles.scale_amount_max = 1.2
	
	# 设置粒子颜色为红色
	var gradient = Gradient.new()
	gradient.add_point(0.0, Color(1, 0, 0, 1))      # 开始：亮红色
	gradient.add_point(0.5, Color(0.8, 0, 0, 0.8))  # 中间：深红色
	gradient.add_point(1.0, Color(0.4, 0, 0, 0))    # 结束：透明深红
	particles.color_ramp = gradient
	
	# 添加一些随机性
	particles.direction = Vector2(0, -1)
	particles.spread = 45.0
	# 移除了 initial_velocity_random，因为这个属性不存在
	
	# 设置绘制顺序，确保粒子在棋子上方
	particles.z_index = 20
	
	# 自动清理 - 粒子会随着棋子一起被清理
	particles.finished.connect(func(): 
		if particles and is_instance_valid(particles):
			particles.queue_free()
	)

func get_valid_moves() -> Array:
	var moves = []
	
	match piece_type:
		Type.PAWN:
			moves = get_pawn_moves()
		Type.ROOK:
			moves = get_rook_moves()
		Type.KNIGHT:
			moves = get_knight_moves()
		Type.BISHOP:
			moves = get_bishop_moves()
		Type.QUEEN:
			moves = get_queen_moves()
		Type.KING:
			moves = get_king_moves()
	
	if piece_type == Type.KING:
		moves = filter_safe_king_moves(moves)
	
	return moves

func get_pawn_moves() -> Array:
	var moves = []
	var direction = -1 if piece_color == Team.WHITE else 1
	var start_row = 6 if piece_color == Team.WHITE else 1
	var en_passant_row = 3 if piece_color == Team.WHITE else 4
	
	# 前进一格
	var forward_pos = board_position + Vector2i(0, direction)
	if board_ref.is_valid_position(forward_pos) and not board_ref.get_piece_at(forward_pos):
		moves.append(forward_pos)
		
		# 初始位置可以前进两格（只有在能前进一格的情况下）
		if board_position.y == start_row and not has_moved:
			var double_forward = board_position + Vector2i(0, direction * 2)
			if board_ref.is_valid_position(double_forward) and not board_ref.get_piece_at(double_forward):
				moves.append(double_forward)
	
	# 斜向吃子
	for dx in [-1, 1]:
		var capture_pos = board_position + Vector2i(dx, direction)
		if board_ref.is_valid_position(capture_pos):
			var target = board_ref.get_piece_at(capture_pos)
			if target and target.piece_color != piece_color:
				moves.append(capture_pos)
	
	# 吃过路兵
	if board_position.y == en_passant_row:
		for dx in [-1, 1]:
			var side_pos = board_position + Vector2i(dx, 0)
			if board_ref.is_valid_position(side_pos):
				var side_piece = board_ref.get_piece_at(side_pos)
				if side_piece and side_piece.piece_type == Type.PAWN and \
				   side_piece.piece_color != piece_color and side_piece.just_moved_two:
					var en_passant_pos = board_position + Vector2i(dx, direction)
					if board_ref.is_valid_position(en_passant_pos):
						moves.append(en_passant_pos)
	
	return moves

func get_rook_moves() -> Array:
	var moves = []
	var directions = [Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0)]
	
	for dir in directions:
		for i in range(1, 8):
			var new_pos = board_position + dir * i
			if not board_ref.is_valid_position(new_pos):
				break
			
			var piece_at_pos = board_ref.get_piece_at(new_pos)
			if piece_at_pos:
				if piece_at_pos.piece_color != piece_color:
					moves.append(new_pos)
				break
			else:
				moves.append(new_pos)
	
	return moves

func get_knight_moves() -> Array:
	var moves = []
	var knight_moves = [
		Vector2i(2, 1), Vector2i(2, -1), Vector2i(-2, 1), Vector2i(-2, -1),
		Vector2i(1, 2), Vector2i(1, -2), Vector2i(-1, 2), Vector2i(-1, -2)
	]
	
	for move in knight_moves:
		var new_pos = board_position + move
		if board_ref.is_valid_position(new_pos):
			var piece_at_pos = board_ref.get_piece_at(new_pos)
			if not piece_at_pos or piece_at_pos.piece_color != piece_color:
				moves.append(new_pos)
	
	return moves

func get_bishop_moves() -> Array:
	var moves = []
	var directions = [Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]
	
	for dir in directions:
		for i in range(1, 8):
			var new_pos = board_position + dir * i
			if not board_ref.is_valid_position(new_pos):
				break
			
			var piece_at_pos = board_ref.get_piece_at(new_pos)
			if piece_at_pos:
				if piece_at_pos.piece_color != piece_color:
					moves.append(new_pos)
				break
			else:
				moves.append(new_pos)
	
	return moves

func get_queen_moves() -> Array:
	# 皇后结合了车和象的移动
	return get_rook_moves() + get_bishop_moves()

func get_king_moves() -> Array:
	var moves = []
	var king_moves = [
		Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0),
		Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)
	]
	
	for move in king_moves:
		var new_pos = board_position + move
		if board_ref.is_valid_position(new_pos):
			var piece_at_pos = board_ref.get_piece_at(new_pos)
			if not piece_at_pos or piece_at_pos.piece_color != piece_color:
				moves.append(new_pos)
	
	# 检查王车易位
	if not has_moved and not board_ref.is_position_under_attack(board_position, piece_color):
		# 短易位（王翼）
		var king_side_rook_pos = Vector2i(7, board_position.y)
		var king_side_rook = board_ref.get_piece_at(king_side_rook_pos)
		if king_side_rook and king_side_rook.piece_type == Type.ROOK and \
		   king_side_rook.piece_color == piece_color and not king_side_rook.has_moved:
			# 检查路径是否清空
			var path_clear = true
			for x in range(board_position.x + 1, 7):
				if board_ref.get_piece_at(Vector2i(x, board_position.y)):
					path_clear = false
					break
			# 检查路径是否安全
			if path_clear:
				var path_safe = true
				for x in range(board_position.x, board_position.x + 3):
					if board_ref.is_position_under_attack(Vector2i(x, board_position.y), piece_color):
						path_safe = false
						break
				if path_safe:
					moves.append(Vector2i(board_position.x + 2, board_position.y))
		
		# 长易位（后翼）
		var queen_side_rook_pos = Vector2i(0, board_position.y)
		var queen_side_rook = board_ref.get_piece_at(queen_side_rook_pos)
		if queen_side_rook and queen_side_rook.piece_type == Type.ROOK and \
		   queen_side_rook.piece_color == piece_color and not queen_side_rook.has_moved:
			# 检查路径是否清空
			var path_clear = true
			for x in range(1, board_position.x):
				if board_ref.get_piece_at(Vector2i(x, board_position.y)):
					path_clear = false
					break
			# 检查路径是否安全
			if path_clear:
				var path_safe = true
				for x in range(board_position.x - 2, board_position.x + 1):
					if board_ref.is_position_under_attack(Vector2i(x, board_position.y), piece_color):
						path_safe = false
						break
				if path_safe:
					moves.append(Vector2i(board_position.x - 2, board_position.y))
	
	return moves

func filter_safe_king_moves(moves: Array) -> Array:
	var safe_moves = []
	for move in moves:
		if not board_ref.is_position_under_attack(move, piece_color):
			safe_moves.append(move)
	return safe_moves
