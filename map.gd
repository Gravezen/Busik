extends Node2D

var delivered_count := 0
var recruit_count := 0
var cash := 0

@export var recruit_scene: PackedScene

var rng := RandomNumberGenerator.new()

const MAP_SIZE := 15000
const GRASS_TEXTURE: Texture2D = preload("res://assets/grass.png")

var selected_base_data: Dictionary = {}

func _ready() -> void:
	rng.randomize()
	create_ground()

	# Генерируем дорожную сетку
	$Roads.generate_map_layout()

	# Размещаем базу
	if not place_base():
		push_error("Не удалось найти место для базы")
		return

	# Создаём дороги, тротуары и переходы
	$Roads.restore_map($Roads.get_map_data())

	# Создаём территорию базы
	generate_base_area(selected_base_data)

	# Создаём коллизии кварталов
	create_block_collisions()

	# Генерируем здания и сразу применяем их
	$CityBuildings.generate_city(true)

	# Создаём жителей
	$PeopleManager.regenerate_people()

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

func place_base() -> bool:
	var roads = $Roads
	var base = $Base
	var base_size: Vector2 = base.get_node("Body").size

	var possible_positions: Array[Dictionary] = []

	const BUILDING_WIDTH: float = 663.0
	const MIN_HOUSE_WIDTH: float = 119.6
	const SIDE_MARGIN: float = 190.0
	const MIN_FREE_HEIGHT: float = 547.5

	for y_index in range(roads.horizontal_roads.size() - 1):
		var y1: float = roads.horizontal_roads[y_index]
		var y2: float = roads.horizontal_roads[y_index + 1]

		for x_index in range(roads.vertical_roads.size() - 1):
			var x1: float = roads.vertical_roads[x_index]
			var x2: float = roads.vertical_roads[x_index + 1]

			var block_width: float = x2 - x1
			var block_height: float = y2 - y1

			var free_width: float = block_width - 380.0
			var free_height: float = block_height - 380.0

			if free_height < MIN_FREE_HEIGHT:
				continue

			var base_x_positions: Array[float] = []

			if free_width >= BUILDING_WIDTH and free_width <= BUILDING_WIDTH + 30.0:
				base_x_positions.append((x1 + x2) * 0.5)

			elif free_width >= BUILDING_WIDTH + MIN_HOUSE_WIDTH:
				base_x_positions.append(
					x1 + SIDE_MARGIN + BUILDING_WIDTH * 0.5
				)

				base_x_positions.append(
					x2 - SIDE_MARGIN - BUILDING_WIDTH * 0.5
				)
			else:
				continue

			if roads.is_edge_closed(x_index, y_index + 1, 1):
				continue

			if roads.is_edge_closed(x_index + 1, y_index + 1, 3):
				continue

			for base_x in base_x_positions:
				possible_positions.append({
					"position": Vector2(
						base_x,
						y2 - 120.0 - 70.0 - base_size.y * 0.5
					),
					"rotation": 0.0,
					"block_width": block_width,
					"block_height": block_height,
					"sprite_offset_x": base_x - (x1 + x2) * 0.5
				})

	if possible_positions.is_empty():
		return false

	var random_index: int = rng.randi_range(
		0,
		possible_positions.size() - 1
	)

	var selected: Dictionary = possible_positions[random_index]

	selected_base_data = selected.duplicate(true)

	base.position = selected["position"]
	base.rotation = 0.0

	$busik.position = base.position
	$busik.rotation = 0.0

	return true

func generate_base_area(_data: Dictionary) -> void:
	var base_visual = $BaseVisual

	for child in base_visual.get_children():
		base_visual.remove_child(child)
		child.free()

	var base = $Base

	var visual := Sprite2D.new()

	visual.texture = load("res://assets/buildings/CityAtlas_1.png")
	visual.region_enabled = true
	visual.region_rect = Rect2(641, 569, 442, 261)

	visual.scale = Vector2(1.5, 1.5)
	visual.centered = false

	visual.position = Vector2(
		-331.5,
		-321.5
	)

	base_visual.add_child(visual)

	base_visual.position = base.position
	base_visual.rotation = 0.0

func create_block_collisions() -> void:
	var roads = $Roads

	if roads.vertical_roads.size() < 2:
		return

	if roads.horizontal_roads.size() < 2:
		return

	if has_node("BlockCollisions"):
		var old_obstacles = get_node("BlockCollisions")
		remove_child(old_obstacles)
		old_obstacles.free()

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

func create_ground() -> void:
	if has_node("Ground"):
		var old_ground = get_node("Ground")
		remove_child(old_ground)
		old_ground.free()

	var ground := Sprite2D.new()
	ground.name = "Ground"
	ground.texture = GRASS_TEXTURE
	ground.centered = false
	ground.position = Vector2.ZERO
	ground.scale = Vector2(0.3, 0.3)

	ground.region_enabled = true
	ground.region_rect = Rect2(0, 0, 50000, 50000)
	ground.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED

	ground.z_as_relative = false
	ground.z_index = -4096
	
	add_child(ground)
	move_child(ground, 0)