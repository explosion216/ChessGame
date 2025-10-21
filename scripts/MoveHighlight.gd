extends Node2D
class_name MoveHighlight

# 可在 Inspector 中调整
var square_size: float = 64.0
var stripe_width: float = 8.0            # 条纹宽度（像素，垂直于条纹方向）
var stripe_spacing_mult: float = 2.0     # 条纹间距倍数（通常 2 => 间隔 = stripe_width * 2）
var animation_speed: float = 20.0        # 动画速度（像素/秒 的感知量）
var base_color: Color = Color(0, 1, 0, 0.15)
var stripe_color: Color = Color(0, 1, 0, 0.08)

func _ready():
	z_index = 3
	set_process(true)

func _draw():
	# 绘制基础高亮（限制在格子内）
	draw_rect(Rect2(0, 0, square_size, square_size), base_color)

	# 准备裁剪矩形
	var clip_rect = Rect2(0, 0, square_size, square_size)

	# 斜线方向（45° 向右下）
	var v_dir = Vector2(1, 1).normalized()
	# 垂直于条纹的向量（用于控制条纹宽度与偏移）
	var v_perp = Vector2(-v_dir.y, v_dir.x)  # 已经单位化，因为 v_dir 被 normalized()
	# 实际间距与半宽
	var spacing = stripe_width * stripe_spacing_mult
	var half_width = stripe_width * 0.5

	# 动画偏移（持续移动）
	var time_offset = Time.get_ticks_msec() * 0.001 * animation_speed
	# 把 time_offset 投影到 perp 方向上（仅用于产生平行位移）
	var animated_offset = fmod(time_offset, spacing)

	# 为了保证条纹足够长，使其完全覆盖格子，设置一个较大的延伸长度
	var long_len = square_size * 3.0

	# 决定循环范围：靠近格子中心 +/- 若干条足够覆盖
	var range_count = int(ceil((square_size + long_len) / spacing)) + 4

	for i in range(-range_count, range_count):
		# 中心线在 perp 方向上的偏移
		var center_offset = (i * spacing) + animated_offset

		# 中心点（位于格子局部坐标系中）
		var center = v_perp * center_offset

		# 构造无限长的平行四边形（沿 v_dir 方向延伸，宽为 stripe_width）
		var p1 = center + v_dir * -long_len + v_perp * half_width
		var p2 = center + v_dir * -long_len - v_perp * half_width
		var p3 = center + v_dir * long_len - v_perp * half_width
		var p4 = center + v_dir * long_len + v_perp * half_width

		var stripe_poly = [p1, p2, p3, p4]

		# 将条纹多边形裁剪到格子矩形内
		var clipped = _clip_polygon_to_rect(stripe_poly, clip_rect)
		if clipped.size() >= 3:
			var pa = PackedVector2Array(clipped)
			draw_colored_polygon(pa, stripe_color)

func _process(_delta):
	# 持续重绘以实现动画效果
	queue_redraw()

# ---------------------------
# Sutherland–Hodgman 多边形裁剪（裁剪到矩形）
# polygon: Array of Vector2
# rect: Rect2
# 返回：Array of Vector2（裁剪后的多边形点）
func _clip_polygon_to_rect(polygon: Array, rect: Rect2) -> Array:
	var output = polygon.duplicate()

	# 定义四个边的闭包：每个返回 (inside(point), intersection(p1,p2))
	# 左边 x >= rect.position.x
	output = _sutherland_clip_edge(output, "left", rect.position.x)
	# 右边 x <= rect.position.x + rect.size.x
	output = _sutherland_clip_edge(output, "right", rect.position.x + rect.size.x)
	# 上边 y >= rect.position.y
	output = _sutherland_clip_edge(output, "top", rect.position.y)
	# 下边 y <= rect.position.y + rect.size.y
	output = _sutherland_clip_edge(output, "bottom", rect.position.y + rect.size.y)

	return output

func _sutherland_clip_edge(points: Array, edge_type: String, edge_value: float) -> Array:
	# 修改处：Array 在某些 Godot 版本没有 empty()，改为 size() 判断
	if points.size() == 0:
		return []

	var result: Array = []
	var prev = points[points.size() - 1]
	var prev_inside = _point_inside_edge(prev, edge_type, edge_value)

	for i in range(points.size()):
		var curr = points[i]
		var curr_inside = _point_inside_edge(curr, edge_type, edge_value)

		if curr_inside:
			if prev_inside:
				# prev in, curr in -> keep curr
				result.append(curr)
			else:
				# prev out, curr in -> add intersection then curr
				var ip = _compute_intersection(prev, curr, edge_type, edge_value)
				if ip != null:
					result.append(ip)
				result.append(curr)
		else:
			if prev_inside:
				# prev in, curr out -> add intersection
				var ip2 = _compute_intersection(prev, curr, edge_type, edge_value)
				if ip2 != null:
					result.append(ip2)
			# prev out, curr out -> add nothing

		prev = curr
		prev_inside = curr_inside

	return result

func _point_inside_edge(p: Vector2, edge_type: String, edge_value: float) -> bool:
	match edge_type:
		"left":
			return p.x >= edge_value - 1e-6
		"right":
			return p.x <= edge_value + 1e-6
		"top":
			return p.y >= edge_value - 1e-6
		"bottom":
			return p.y <= edge_value + 1e-6
		_:
			return true

func _compute_intersection(p1: Vector2, p2: Vector2, edge_type: String, edge_value: float) -> Variant:
	# 线段 p1->p2 与垂直或水平线的交点
	var d = p2 - p1
	if edge_type == "left" or edge_type == "right":
		if abs(d.x) < 1e-9:
			return null
		var t = (edge_value - p1.x) / d.x
		if t < -1e-6 or t > 1.0 + 1e-6:
			return null
		return p1 + d * t
	elif edge_type == "top" or edge_type == "bottom":
		if abs(d.y) < 1e-9:
			return null
		var t2 = (edge_value - p1.y) / d.y
		if t2 < -1e-6 or t2 > 1.0 + 1e-6:
			return null
		return p1 + d * t2
	return null
