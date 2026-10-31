extends Node2D

var delivered_count := 0
var recruit_count := 0
var cash := 0

@export var recruit_scene: PackedScene

var rng := RandomNumberGenerator.new()

func _ready() -> void:
	
	place_base()
	rng.randomize()
	create_block_collisions()
	update_recruit_counter()
	
func is_position_in_base(check_position: Vector2) -> bool:
	var base = $Base
	var base_size = base.get_node("Body").size
	var base_position = base.position

	var base_rect = Rect2(
		base_position - base_size / 2,
		base_size
	)

	return base_rect.has_point(check_position)

func add_recruit() -> void:
	if recruit_count >= $busik.capacity:
		return

	recruit_count += 1
	update_recruit_counter()

func update_recruit_counter() -> void:
	$UI/RecruitCounter.text = "Бродяги: " + str(recruit_count) + "/" + str($busik.capacity)
	$UI/DeliveredCounter.text = "Сдано: " + str(delivered_count)
	$UI/CashCounter.text = "Кэш: " + str(cash)

func show_cash_popup(amount: int) -> void:
	var popup = $busik/CashPopup

	popup.text = "+" + str(amount) + " бачей"
	popup.visible = true
	popup.modulate.a = 1.0

	# Компенсируем поворот бусика,
	# чтобы текст всегда был ровным.
	popup.rotation = -$busik.rotation

	# Запоминаем мировую позицию
	var start_position = popup.global_position

	var tween = create_tween()

	tween.set_parallel(true)

	# Всегда двигаем строго вверх по экрану
	tween.tween_property(
		popup,
		"global_position",
		start_position + Vector2(0, -40),
		0.7
	)

	# Плавно исчезаем
	tween.tween_property(
		popup,
		"modulate:a",
		0.0,
		0.7
	)

	await tween.finished

	popup.visible = false

	popup.global_position = start_position
	popup.modulate.a = 1.0
	popup.rotation = 0.0

func place_base() -> void:

	var roads = $Roads
	var base = $Base
	var base_size = base.get_node("Body").size

	var possible_positions: Array[Dictionary] = []

	for y_index in range(
		roads.horizontal_roads.size() - 1
	):

		var y1 = roads.horizontal_roads[y_index]
		var y2 = roads.horizontal_roads[y_index + 1]

		for x_index in range(
			roads.vertical_roads.size() - 1
		):

			var x1 = roads.vertical_roads[x_index]
			var x2 = roads.vertical_roads[x_index + 1]

			var block_width = x2 - x1
			var block_height = y2 - y1

			if block_width < base_size.x + 300:
				continue

			if block_height < base_size.y + 300:
				continue


			# Нижняя сторона

			if not roads.is_edge_closed(
				x_index,
				y_index + 1,
				1
			) and not roads.is_edge_closed(
				x_index + 1,
				y_index + 1,
				3
			):
						
				possible_positions.append({
					"position": Vector2(
						x1 + block_width * 0.5,
						y2 - 120 - 70 - base_size.y * 0.5
					),
					"rotation": 0.0,
					"block_width": block_width,
					"block_height": block_height
				})


			# Верхняя сторона

			if not roads.is_edge_closed(
				x_index,
				y_index,
				1
			) and not roads.is_edge_closed(
				x_index + 1,
				y_index,
				3
			):
				possible_positions.append({
					"position": Vector2(
						x1 + block_width * 0.5,
						y1 + 120 + 70 + base_size.y * 0.5
					),
					"rotation": PI,
					"block_width": block_width,
					"block_height": block_height
				})

			# Левая сторона

			if not roads.is_edge_closed(
				x_index,
				y_index,
				2
			) and not roads.is_edge_closed(
				x_index,
				y_index + 1,
				0
			):
				possible_positions.append({
					"position": Vector2(
						x1 + 120 + 70 + base_size.x * 0.5 + 20,
						y1 + block_height * 0.5
					),
					"rotation": PI / 2,
					"block_width": block_width,
					"block_height": block_height
				})


			# Правая сторона

			if not roads.is_edge_closed(
				x_index + 1,
				y_index,
				2
			) and not roads.is_edge_closed(
				x_index + 1,
				y_index + 1,
				0
			):
				possible_positions.append({
					"position": Vector2(
						x2 - 120 - 70 - base_size.x * 0.5 - 20,
						y1 + block_height * 0.5
					),
					"rotation": -PI / 2,
					"block_width": block_width,
					"block_height": block_height
				})

	if possible_positions.is_empty():
		return


	var random_index = rng.randi_range(
		0,
		possible_positions.size() - 1
	)

	var selected = possible_positions[random_index]

	base.position = selected["position"]
	base.rotation = selected["rotation"]

	$busik.position = base.position
	$busik.rotation = base.rotation
	
	generate_base_area(selected)

func generate_base_area(data: Dictionary) -> void:

	var base_visual = $BaseVisual
	var base = $Base

	var block_width: float = data["block_width"]
	var block_height: float = data["block_height"]
	var base_rotation: float = data["rotation"]

	var base_size = base.get_node("Body").size


	# ----------------------------------------------------------
	# Свободное пространство между тротуарами
	# ----------------------------------------------------------

	var free_width = block_width - 380.0
	var free_height = block_height - 380.0


	# ----------------------------------------------------------
	# Размер территории базы
	# ----------------------------------------------------------

	var territory_width: float
	var territory_depth: float


	# База смотрит вверх или вниз
	if base_rotation == 0.0 or base_rotation == PI:

		# Ширина вдоль дороги
		if free_width >= 600.0:
			territory_width = 300.0
		else:
			territory_width = free_width

		# Глубина от дороги в сторону квартала
		territory_depth = min(
			free_height,
			400.0
		)

		# Если после 400 px осталось меньше 150 px,
		# дорисовываем территорию до противоположного тротуара.
		if free_height - territory_depth < 150.0:
			territory_depth = free_height


	# База смотрит влево или вправо
	else:

		# Ширина вдоль дороги
		if free_height >= 600.0:
			territory_width = 300.0
		else:
			territory_width = free_height

		# Глубина от дороги в сторону квартала
		territory_depth = min(
			free_width,
			400.0
		)

		# Если после 400 px осталось меньше 150 px,
		# дорисовываем территорию до противоположного тротуара.
		if free_width - territory_depth < 150.0:
			territory_depth = free_width


	# ----------------------------------------------------------
	# Создаём визуальную территорию
	# ----------------------------------------------------------

	var visual = ColorRect.new()

	visual.size = Vector2(
		territory_width,
		territory_depth
	)

	# Территория начинается от края гаража,
	# обращённого внутрь квартала.

	visual.position = Vector2(
		-territory_width * 0.5,
		base_size.y * 0.5 - territory_depth
	)

	visual.color = Color(
		0.25,
		0.35,
		0.25
	)

	base_visual.add_child(visual)


	# ----------------------------------------------------------
	# Привязываем территорию к гаражу
	# ----------------------------------------------------------

	base_visual.position = base.position
	base_visual.rotation = base.rotation

func create_block_collisions() -> void:
	var roads = $Roads

	if roads.vertical_roads.size() < 2:
		return

	if roads.horizontal_roads.size() < 2:
		return

	if has_node("BlockCollisions"):
		get_node("BlockCollisions").queue_free()

	var obstacles := Node2D.new()
	obstacles.name = "BlockCollisions"
	add_child(obstacles)

	var base: Node2D = $Base
	var base_size: Vector2 = base.get_node("Body").size

	# --------------------------------------------------
	# КОЛЛИЗИИ ВНУТРИ КВАРТАЛОВ
	# --------------------------------------------------

	for y_index in range(roads.horizontal_roads.size() - 1):
		var y1: float = roads.horizontal_roads[y_index]
		var y2: float = roads.horizontal_roads[y_index + 1]

		for x_index in range(roads.vertical_roads.size() - 1):
			var x1: float = roads.vertical_roads[x_index]
			var x2: float = roads.vertical_roads[x_index + 1]

			var block_rect := Rect2(
				Vector2(x1 + 190.0, y1 + 190.0),
				Vector2(x2 - x1 - 380.0, y2 - y1 - 380.0)
			)

			if block_rect.size.x <= 0.0 or block_rect.size.y <= 0.0:
				continue

			if block_rect.has_point(base.position):
				_add_block_with_garage_opening(
					obstacles,
					block_rect,
					base.position,
					base_size,
					base.rotation
				)
			else:
				_add_collision_rect(
					obstacles,
					block_rect.position + block_rect.size / 2.0,
					block_rect.size
				)

	# --------------------------------------------------
	# ЗАКРЫТЫЕ ГОРИЗОНТАЛЬНЫЕ УЧАСТКИ
	# --------------------------------------------------

	for y_index in range(roads.horizontal_roads.size()):
		var y: float = roads.horizontal_roads[y_index]

		for x_index in range(roads.vertical_roads.size() - 1):
			var x1: float = roads.vertical_roads[x_index]
			var x2: float = roads.vertical_roads[x_index + 1]

			var closed_left: bool = roads.is_edge_closed(
				x_index, y_index, 1
			)
			var closed_right: bool = roads.is_edge_closed(
				x_index + 1, y_index, 3
			)

			if not closed_left and not closed_right:
				continue

			var segment_length: float = x2 - x1 - 380.0

			if segment_length <= 0.0:
				continue

			_add_collision_rect(
				obstacles,
				Vector2((x1 + x2) / 2.0, y),
				Vector2(segment_length, 380.0)
			)

	# --------------------------------------------------
	# ЗАКРЫТЫЕ ВЕРТИКАЛЬНЫЕ УЧАСТКИ
	# --------------------------------------------------

	for x_index in range(roads.vertical_roads.size()):
		var x: float = roads.vertical_roads[x_index]

		for y_index in range(roads.horizontal_roads.size() - 1):
			var y1: float = roads.horizontal_roads[y_index]
			var y2: float = roads.horizontal_roads[y_index + 1]

			var closed_top: bool = roads.is_edge_closed(
				x_index, y_index, 2
			)
			var closed_bottom: bool = roads.is_edge_closed(
				x_index, y_index + 1, 0
			)

			if not closed_top and not closed_bottom:
				continue

			var segment_length: float = y2 - y1 - 380.0

			if segment_length <= 0.0:
				continue

			_add_collision_rect(
				obstacles,
				Vector2(x, (y1 + y2) / 2.0),
				Vector2(380.0, segment_length)
			)


func _add_block_with_garage_opening(
	parent_node: Node2D,
	block_rect: Rect2,
	base_position: Vector2,
	base_size: Vector2,
	base_rotation: float
) -> void:
	var left: float = block_rect.position.x
	var top: float = block_rect.position.y
	var right: float = left + block_rect.size.x
	var bottom: float = top + block_rect.size.y

	var horizontal_garage: bool = (
		is_equal_approx(base_rotation, 0.0)
		or is_equal_approx(abs(base_rotation), PI)
	)

	var opening_width: float
	var opening_depth: float

	if horizontal_garage:
		opening_width = base_size.x + 20.0
		opening_depth = base_size.y + 10.0
	else:
		opening_width = base_size.x + 20.0
		opening_depth = base_size.y + 10.0

	var half_opening: float = opening_width / 2.0

	# Гараж находится у нижней стороны квартала.
	if abs(base_position.y - bottom) < abs(base_position.y - top) \
	and abs(base_position.y - bottom) < abs(base_position.x - left) \
	and abs(base_position.y - bottom) < abs(base_position.x - right):

		var gap_left: float = clamp(
			base_position.x - half_opening, left, right
		)
		var gap_right: float = clamp(
			base_position.x + half_opening, left, right
		)

		_add_collision_rect(
			parent_node,
			Vector2((left + gap_left) / 2.0, (top + bottom) / 2.0),
			Vector2(gap_left - left, block_rect.size.y)
		)
		_add_collision_rect(
			parent_node,
			Vector2((gap_right + right) / 2.0, (top + bottom) / 2.0),
			Vector2(right - gap_right, block_rect.size.y)
		)
		_add_collision_rect(
			parent_node,
			Vector2((gap_left + gap_right) / 2.0, (top + bottom - opening_depth) / 2.0),
			Vector2(gap_right - gap_left, bottom - top - opening_depth)
		)

	# Гараж находится у верхней стороны квартала.
	elif abs(base_position.y - top) < abs(base_position.x - left) \
	and abs(base_position.y - top) < abs(base_position.x - right):

		var gap_left: float = clamp(
			base_position.x - half_opening, left, right
		)
		var gap_right: float = clamp(
			base_position.x + half_opening, left, right
		)

		_add_collision_rect(
			parent_node,
			Vector2((left + gap_left) / 2.0, (top + bottom) / 2.0),
			Vector2(gap_left - left, block_rect.size.y)
		)
		_add_collision_rect(
			parent_node,
			Vector2((gap_right + right) / 2.0, (top + bottom) / 2.0),
			Vector2(right - gap_right, block_rect.size.y)
		)
		_add_collision_rect(
			parent_node,
			Vector2((gap_left + gap_right) / 2.0, (top + bottom + opening_depth) / 2.0),
			Vector2(gap_right - gap_left, bottom - top - opening_depth)
		)

	# Гараж находится у левой стороны квартала.
	elif abs(base_position.x - left) < abs(base_position.x - right):

		var gap_top: float = clamp(
			base_position.y - half_opening, top, bottom
		)
		var gap_bottom: float = clamp(
			base_position.y + half_opening, top, bottom
		)

		_add_collision_rect(
			parent_node,
			Vector2((left + right) / 2.0, (top + gap_top) / 2.0),
			Vector2(block_rect.size.x, gap_top - top)
		)
		_add_collision_rect(
			parent_node,
			Vector2((left + right) / 2.0, (gap_bottom + bottom) / 2.0),
			Vector2(block_rect.size.x, bottom - gap_bottom)
		)
		_add_collision_rect(
			parent_node,
			Vector2((left + right + opening_depth) / 2.0, (gap_top + gap_bottom) / 2.0),
			Vector2(right - left - opening_depth, gap_bottom - gap_top)
		)

	# Гараж находится у правой стороны квартала.
	else:
		var gap_top: float = clamp(
			base_position.y - half_opening, top, bottom
		)
		var gap_bottom: float = clamp(
			base_position.y + half_opening, top, bottom
		)

		_add_collision_rect(
			parent_node,
			Vector2((left + right) / 2.0, (top + gap_top) / 2.0),
			Vector2(block_rect.size.x, gap_top - top)
		)
		_add_collision_rect(
			parent_node,
			Vector2((left + right) / 2.0, (gap_bottom + bottom) / 2.0),
			Vector2(block_rect.size.x, bottom - gap_bottom)
		)
		_add_collision_rect(
			parent_node,
			Vector2((left + right - opening_depth) / 2.0, (gap_top + gap_bottom) / 2.0),
			Vector2(right - left - opening_depth, gap_bottom - gap_top)
		)


func _add_collision_rect(
	parent_node: Node2D,
	collision_position: Vector2,
	collision_size: Vector2
) -> void:
	if collision_size.x <= 0.0 or collision_size.y <= 0.0:
		return

	var body := StaticBody2D.new()
	var shape := CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()

	rectangle.size = collision_size
	shape.shape = rectangle
	body.position = collision_position
	body.add_child(shape)
	parent_node.add_child(body)