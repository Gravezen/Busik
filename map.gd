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


func create_block_collisions() -> void:

	var roads = $Roads

	var obstacles = Node2D.new()
	obstacles.name = "BlockCollisions"
	add_child(obstacles)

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

			var base_position: Vector2 = $Base.position

			var base_inside_block: bool = (
                base_position.x > x1
                and base_position.x < x2
                and base_position.y > y1
                and base_position.y < y2
            )

			if base_inside_block:
				continue

			var obstacle = StaticBody2D.new()

			var shape = CollisionShape2D.new()
			var rectangle = RectangleShape2D.new()

			rectangle.size = Vector2(
                block_width - 380.0,
                block_height - 380.0
            )

			shape.shape = rectangle

			obstacle.position = Vector2(
                (x1 + x2) * 0.5,
                (y1 + y2) * 0.5
            )

			obstacle.add_child(shape)
			obstacles.add_child(obstacle)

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