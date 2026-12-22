
extends Node2D


const MAP_SIZE := 15000

const ROAD_WIDTH := 240
const SIDEWALK_WIDTH := 70
const ROAD_HALF := 120

const ASPHALT_TEXTURE: Texture2D = preload("res://textures/asphalt_texture.png")
const SIDEWALK_TEXTURE: Texture2D = preload("res://textures/sidewalk_texture.png")

const CROSSWALK_COLOR := Color(0.85, 0.85, 0.82)
const LANE_MARK_COLOR := Color(0.9, 0.82, 0.55)
const CROSSWALK_STRIPE_WIDTH := 12.0
const CROSSWALK_STRIPE_GAP := 10.0
const CROSSWALK_DEPTH := 65.0
const CROSSWALK_OFFSET := 165.0
const LANE_MARK_LENGTH := 36.0
const LANE_MARK_GAP := 30.0
const LANE_MARK_WIDTH := 5.0
const VERTICAL_MIN_DISTANCE := 1100
const VERTICAL_MAX_DISTANCE := 1600
const HORIZONTAL_MIN_DISTANCE := 1050
const HORIZONTAL_MAX_DISTANCE := 1450

const T_JUNCTION_CHANCE := 0.35


var rng := RandomNumberGenerator.new()

var vertical_roads: Array[int] = []
var horizontal_roads: Array[int] = []

# 0 = верх
# 1 = право
# 2 = низ
# 3 = лево
var closed_edges: Dictionary = {}
var sidewalk_rects: Array[Rect2] = []
var crosswalk_rects: Array[Rect2] = []

const NAV_CELL_SIZE := 35.0
const NAV_GRID_SIZE := int(MAP_SIZE / NAV_CELL_SIZE)

var navigation_grid := AStarGrid2D.new()

func _ready() -> void:
	rng.randomize()

func generate_map_layout() -> void:
	generate_road_positions()
	generate_junctions()

# ==========================================================
# СОЗДАНИЕ ТЕКСТУРНЫХ ПРЯМОУГОЛЬНИКОВ
# ==========================================================

func _add_textured_rect(
	rect_position: Vector2,
	rect_size: Vector2,
	texture: Texture2D
) -> void:
	var rect := TextureRect.new()
	rect.position = rect_position
	rect.size = rect_size
	rect.texture = texture
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_TILE
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(rect)

	# Запоминаем геометрию только тротуаров.
	if texture == SIDEWALK_TEXTURE:
		sidewalk_rects.append(
			Rect2(rect_position, rect_size)
		)


# ==========================================================
# ПОЗИЦИИ ДОРОГ
# ==========================================================

func generate_road_positions() -> void:
	vertical_roads.clear()
	horizontal_roads.clear()

	var road_position := 700

	while road_position < MAP_SIZE - 500:
		vertical_roads.append(road_position)

		road_position += rng.randi_range(
			VERTICAL_MIN_DISTANCE,
			VERTICAL_MAX_DISTANCE
		)

	road_position = 700

	while road_position < MAP_SIZE - 500:
		horizontal_roads.append(road_position)

		road_position += rng.randi_range(
			HORIZONTAL_MIN_DISTANCE,
			HORIZONTAL_MAX_DISTANCE
		)


# ==========================================================
# Г-ОБРАЗНЫЕ ПЕРЕКРЁСТКИ
# ==========================================================

func generate_junctions() -> void:
	closed_edges.clear()

	for x_index in range(1, vertical_roads.size() - 1):
		for y_index in range(1, horizontal_roads.size() - 1):
			if rng.randf() > T_JUNCTION_CHANCE:
				continue

			var directions := [0, 1, 2, 3]
			directions.shuffle()

			for direction in directions:
				if can_close_edge(x_index, y_index, direction):
					close_edge(x_index, y_index, direction)
					break


# ==========================================================
# ПРОВЕРКА ЗАКРЫТИЯ
# ==========================================================

func can_close_edge(
	x_index: int,
	y_index: int,
	direction: int
) -> bool:
	var other_x := x_index
	var other_y := y_index

	match direction:
		0:
			other_y -= 1
		1:
			other_x += 1
		2:
			other_y += 1
		3:
			other_x -= 1

	if other_x < 0 or other_y < 0:
		return false

	if other_x >= vertical_roads.size():
		return false

	if other_y >= horizontal_roads.size():
		return false

	var current_degree := get_junction_degree(x_index, y_index)
	var other_degree := get_junction_degree(other_x, other_y)

	# Не создаём тупик.
	if current_degree <= 2:
		return false

	if other_degree <= 2:
		return false

	return true


# ==========================================================
# СТЕПЕНЬ ПЕРЕКРЁСТКА
# ==========================================================

func get_junction_degree(
	x_index: int,
	y_index: int
) -> int:
	var degree := 4

	if is_edge_closed(x_index, y_index, 0):
		degree -= 1

	if is_edge_closed(x_index, y_index, 1):
		degree -= 1

	if is_edge_closed(x_index, y_index, 2):
		degree -= 1

	if is_edge_closed(x_index, y_index, 3):
		degree -= 1

	return degree


# ==========================================================
# ЗАКРЫТЬ УЧАСТОК
# ==========================================================

func close_edge(
	x_index: int,
	y_index: int,
	direction: int
) -> void:
	var key := str(x_index) + "_" + str(y_index)
	closed_edges[key] = direction


# ==========================================================
# ПРОВЕРКА ЗАКРЫТОГО УЧАСТКА
# ==========================================================

func is_edge_closed(
	x_index: int,
	y_index: int,
	direction: int
) -> bool:
	var key := str(x_index) + "_" + str(y_index)

	if not closed_edges.has(key):
		return false

	return closed_edges[key] == direction

# ==========================================================
# ТРОТУАРЫ
# ==========================================================

func generate_sidewalks() -> void:
	sidewalk_rects.clear()
	# Горизонтальные тротуары.
	for y_index in range(horizontal_roads.size()):
		var y: float = horizontal_roads[y_index]

		for x_index in range(vertical_roads.size() - 1):
			var x1: float = vertical_roads[x_index]
			var x2: float = vertical_roads[x_index + 1]

			if is_edge_closed(x_index, y_index, 1):
				continue

			if is_edge_closed(x_index + 1, y_index, 3):
				continue

			var length: float = x2 - x1

			_add_textured_rect(
				Vector2(x1, y - ROAD_HALF - SIDEWALK_WIDTH),
				Vector2(length, SIDEWALK_WIDTH),
				SIDEWALK_TEXTURE
			)

			_add_textured_rect(
				Vector2(x1, y + ROAD_HALF),
				Vector2(length, SIDEWALK_WIDTH),
				SIDEWALK_TEXTURE
			)

	# Вертикальные тротуары.
	for x_index in range(vertical_roads.size()):
		var x: float = vertical_roads[x_index]

		for y_index in range(horizontal_roads.size() - 1):
			var y1: float = horizontal_roads[y_index]
			var y2: float = horizontal_roads[y_index + 1]

			if is_edge_closed(x_index, y_index, 2):
				continue

			if is_edge_closed(x_index, y_index + 1, 0):
				continue

			var length: float = y2 - y1

			_add_textured_rect(
				Vector2(x - ROAD_HALF - SIDEWALK_WIDTH, y1),
				Vector2(SIDEWALK_WIDTH, length),
				SIDEWALK_TEXTURE
			)

			_add_textured_rect(
				Vector2(x + ROAD_HALF, y1),
				Vector2(SIDEWALK_WIDTH, length),
				SIDEWALK_TEXTURE
			)

	generate_junction_sidewalks()
	generate_outer_sidewalks()


# ==========================================================
# ДОРОЖНОЕ ПОЛОТНО И ЦЕНТРАЛЬНАЯ РАЗМЕТКА
# ==========================================================

func generate_road_segments() -> void:
	# Горизонтальные дороги.
	for y_index in range(horizontal_roads.size()):
		var y: float = horizontal_roads[y_index]

		for x_index in range(vertical_roads.size() - 1):
			var x1: float = vertical_roads[x_index]
			var x2: float = vertical_roads[x_index + 1]

			if is_edge_closed(x_index, y_index, 1):
				continue

			if is_edge_closed(x_index + 1, y_index, 3):
				continue

			_add_textured_rect(
				Vector2(x1, y - ROAD_HALF),
				Vector2(x2 - x1, ROAD_WIDTH),
				ASPHALT_TEXTURE
			)

			# Центральная линия заканчивается перед переходами.
			var mark_x: float = x1 + CROSSWALK_OFFSET + CROSSWALK_DEPTH

			while mark_x + LANE_MARK_LENGTH < x2 - CROSSWALK_OFFSET - CROSSWALK_DEPTH:
				var mark := ColorRect.new()
				mark.position = Vector2(
					mark_x,
					y - LANE_MARK_WIDTH / 2.0
				)
				mark.size = Vector2(
					LANE_MARK_LENGTH,
					LANE_MARK_WIDTH
				)
				mark.color = LANE_MARK_COLOR
				mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
				add_child(mark)

				mark_x += LANE_MARK_LENGTH + LANE_MARK_GAP

	# Вертикальные дороги.
	for x_index in range(vertical_roads.size()):
		var x: float = vertical_roads[x_index]

		for y_index in range(horizontal_roads.size() - 1):
			var y1: float = horizontal_roads[y_index]
			var y2: float = horizontal_roads[y_index + 1]

			if is_edge_closed(x_index, y_index, 2):
				continue

			if is_edge_closed(x_index, y_index + 1, 0):
				continue

			_add_textured_rect(
				Vector2(x - ROAD_HALF, y1),
				Vector2(ROAD_WIDTH, y2 - y1),
				ASPHALT_TEXTURE
			)

			# Центральная линия заканчивается перед переходами.
			var mark_y: float = y1 + CROSSWALK_OFFSET + CROSSWALK_DEPTH

			while mark_y + LANE_MARK_LENGTH < y2 - CROSSWALK_OFFSET - CROSSWALK_DEPTH:
				var mark := ColorRect.new()
				mark.position = Vector2(
					x - LANE_MARK_WIDTH / 2.0,
					mark_y
				)
				mark.size = Vector2(
					LANE_MARK_WIDTH,
					LANE_MARK_LENGTH
				)
				mark.color = LANE_MARK_COLOR
				mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
				add_child(mark)

				mark_y += LANE_MARK_LENGTH + LANE_MARK_GAP

	# Центры перекрёстков всегда остаются дорогой.
	for x_index in range(vertical_roads.size()):
		for y_index in range(horizontal_roads.size()):
			var x: float = vertical_roads[x_index]
			var y: float = horizontal_roads[y_index]

			_add_textured_rect(
				Vector2(x - ROAD_HALF, y - ROAD_HALF),
				Vector2(ROAD_WIDTH, ROAD_WIDTH),
				ASPHALT_TEXTURE
			)


# ==========================================================
# ТРОТУАРЫ НА ПЕРЕКРЁСТКАХ
# ==========================================================

func generate_junction_sidewalks() -> void:
	for x_index in range(vertical_roads.size()):
		for y_index in range(horizontal_roads.size()):
			var x: float = vertical_roads[x_index]
			var y: float = horizontal_roads[y_index]

			var top_closed: bool = is_edge_closed(x_index, y_index, 0)
			var right_closed: bool = is_edge_closed(x_index, y_index, 1)
			var bottom_closed: bool = is_edge_closed(x_index, y_index, 2)
			var left_closed: bool = is_edge_closed(x_index, y_index, 3)

			if y_index > 0:
				top_closed = top_closed or is_edge_closed(x_index, y_index - 1, 2)

			if x_index < vertical_roads.size() - 1:
				right_closed = right_closed or is_edge_closed(x_index + 1, y_index, 3)

			if y_index < horizontal_roads.size() - 1:
				bottom_closed = bottom_closed or is_edge_closed(x_index, y_index + 1, 0)

			if x_index > 0:
				left_closed = left_closed or is_edge_closed(x_index - 1, y_index, 1)

			var closed_count: int = (
				int(top_closed)
				+ int(right_closed)
				+ int(bottom_closed)
				+ int(left_closed)
			)

			if closed_count >= 2:
				if top_closed:
					_add_sidewalk(
						Vector2(
							x - ROAD_HALF - SIDEWALK_WIDTH,
							y - ROAD_HALF - SIDEWALK_WIDTH
						),
						Vector2(
							ROAD_WIDTH + SIDEWALK_WIDTH * 2,
							SIDEWALK_WIDTH
						)
					)

				if bottom_closed:
					_add_sidewalk(
						Vector2(
							x - ROAD_HALF - SIDEWALK_WIDTH,
							y + ROAD_HALF
						),
						Vector2(
							ROAD_WIDTH + SIDEWALK_WIDTH * 2,
							SIDEWALK_WIDTH
						)
					)

				if left_closed:
					_add_sidewalk(
						Vector2(
							x - ROAD_HALF - SIDEWALK_WIDTH,
							y - ROAD_HALF
						),
						Vector2(SIDEWALK_WIDTH, ROAD_WIDTH)
					)

				if right_closed:
					_add_sidewalk(
						Vector2(x + ROAD_HALF, y - ROAD_HALF),
						Vector2(SIDEWALK_WIDTH, ROAD_WIDTH)
					)


func _add_sidewalk(
	sidewalk_position: Vector2,
	sidewalk_size: Vector2
) -> void:
	_add_textured_rect(
		sidewalk_position,
		sidewalk_size,
		SIDEWALK_TEXTURE
	)


# ==========================================================
# ВНЕШНИЕ ТРОТУАРЫ
# ==========================================================

func generate_outer_sidewalks() -> void:
	if vertical_roads.is_empty() or horizontal_roads.is_empty():
		return

	var first_x: float = vertical_roads[0]
	var last_x: float = vertical_roads[-1]
	var first_y: float = horizontal_roads[0]
	var last_y: float = horizontal_roads[-1]

	# Верхний край.
	_add_sidewalk(
		Vector2(
			first_x - ROAD_HALF - SIDEWALK_WIDTH,
			first_y - ROAD_HALF - SIDEWALK_WIDTH
		),
		Vector2(
			last_x - first_x + ROAD_WIDTH + SIDEWALK_WIDTH * 2,
			SIDEWALK_WIDTH
		)
	)

	# Нижний край.
	_add_sidewalk(
		Vector2(
			first_x - ROAD_HALF - SIDEWALK_WIDTH,
			last_y + ROAD_HALF
		),
		Vector2(
			last_x - first_x + ROAD_WIDTH + SIDEWALK_WIDTH * 2,
			SIDEWALK_WIDTH
		)
	)

	# Левый край.
	_add_sidewalk(
		Vector2(
			first_x - ROAD_HALF - SIDEWALK_WIDTH,
			first_y - ROAD_HALF - SIDEWALK_WIDTH
		),
		Vector2(
			SIDEWALK_WIDTH,
			last_y - first_y + ROAD_WIDTH + SIDEWALK_WIDTH * 2
		)
	)

	# Правый край.
	_add_sidewalk(
		Vector2(
			last_x + ROAD_HALF,
			first_y - ROAD_HALF - SIDEWALK_WIDTH
		),
		Vector2(
			SIDEWALK_WIDTH,
			last_y - first_y + ROAD_WIDTH + SIDEWALK_WIDTH * 2
		)
	)


# ==========================================================
# КОЛЛИЗИИ ВНЕШНИХ ГРАНИЦ
# ==========================================================

func generate_sidewalk_collisions() -> void:
	if vertical_roads.is_empty() or horizontal_roads.is_empty():
		return

	var obstacles := StaticBody2D.new()
	obstacles.name = "SidewalkCollisions"
	add_child(obstacles)

	var first_x: float = vertical_roads[0]
	var last_x: float = vertical_roads[-1]
	var first_y: float = horizontal_roads[0]
	var last_y: float = horizontal_roads[-1]

	var wall_width := 10.0

	# Верхняя граница.
	_add_wall(
		obstacles,
		Vector2(
			(first_x + last_x) / 2.0,
			first_y - ROAD_HALF - SIDEWALK_WIDTH - wall_width / 2.0
		),
		Vector2(
			last_x - first_x + ROAD_WIDTH + SIDEWALK_WIDTH * 2.0,
			wall_width
		)
	)

	# Нижняя граница.
	_add_wall(
		obstacles,
		Vector2(
			(first_x + last_x) / 2.0,
			last_y + ROAD_HALF + SIDEWALK_WIDTH + wall_width / 2.0
		),
		Vector2(
			last_x - first_x + ROAD_WIDTH + SIDEWALK_WIDTH * 2.0,
			wall_width
		)
	)

	# Левая граница.
	_add_wall(
		obstacles,
		Vector2(
			first_x - ROAD_HALF - SIDEWALK_WIDTH - wall_width / 2.0,
			(first_y + last_y) / 2.0
		),
		Vector2(
			wall_width,
			last_y - first_y + ROAD_WIDTH + SIDEWALK_WIDTH * 2.0
		)
	)

	# Правая граница.
	_add_wall(
		obstacles,
		Vector2(
			last_x + ROAD_HALF + SIDEWALK_WIDTH + wall_width / 2.0,
			(first_y + last_y) / 2.0
		),
		Vector2(
			wall_width,
			last_y - first_y + ROAD_WIDTH + SIDEWALK_WIDTH * 2.0
		)
	)


func _add_wall(
	parent_node: Node2D,
	wall_position: Vector2,
	wall_size: Vector2
) -> void:
	var wall := StaticBody2D.new()
	var collision := CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()

	rectangle.size = wall_size
	collision.shape = rectangle
	wall.position = wall_position
	wall.add_child(collision)
	parent_node.add_child(wall)


# ==========================================================
# ПЕШЕХОДНЫЕ ПЕРЕХОДЫ
# ==========================================================

func generate_crosswalks() -> void:
	crosswalk_rects.clear()
	for x_index in range(vertical_roads.size()):
		for y_index in range(horizontal_roads.size()):
			var x: float = vertical_roads[x_index]
			var y: float = horizontal_roads[y_index]

			var top_closed: bool = is_edge_closed(x_index, y_index, 0)
			var right_closed: bool = is_edge_closed(x_index, y_index, 1)
			var bottom_closed: bool = is_edge_closed(x_index, y_index, 2)
			var left_closed: bool = is_edge_closed(x_index, y_index, 3)

			# Учитываем закрытие со стороны соседнего перекрёстка.
			if y_index > 0:
				top_closed = top_closed or is_edge_closed(x_index, y_index - 1, 2)

			if x_index < vertical_roads.size() - 1:
				right_closed = right_closed or is_edge_closed(x_index + 1, y_index, 3)

			if y_index < horizontal_roads.size() - 1:
				bottom_closed = bottom_closed or is_edge_closed(x_index, y_index + 1, 0)

			if x_index > 0:
				left_closed = left_closed or is_edge_closed(x_index - 1, y_index, 1)

			# Сверху: только если есть продолжение дороги.
			if y_index > 0 and not top_closed:
				_add_crosswalk(
					Vector2(
						x - ROAD_HALF + 15.0,
						y - CROSSWALK_OFFSET - CROSSWALK_DEPTH
					),
					Vector2(
						ROAD_WIDTH - 30.0,
						CROSSWALK_DEPTH
					)
				)

			# Справа.
			if x_index < vertical_roads.size() - 1 and not right_closed:
				_add_crosswalk(
					Vector2(
						x + CROSSWALK_OFFSET,
						y - ROAD_HALF + 15.0
					),
					Vector2(
						CROSSWALK_DEPTH,
						ROAD_WIDTH - 30.0
					)
				)

			# Снизу.
			if y_index < horizontal_roads.size() - 1 and not bottom_closed:
				_add_crosswalk(
					Vector2(
						x - ROAD_HALF + 15.0,
						y + CROSSWALK_OFFSET
					),
					Vector2(
						ROAD_WIDTH - 30.0,
						CROSSWALK_DEPTH
					)
				)

			# Слева.
			if x_index > 0 and not left_closed:
				_add_crosswalk(
					Vector2(
						x - CROSSWALK_OFFSET - CROSSWALK_DEPTH,
						y - ROAD_HALF + 15.0
					),
					Vector2(
						CROSSWALK_DEPTH,
						ROAD_WIDTH - 30.0
					)
				)


func _add_crosswalk(
	crosswalk_position: Vector2,
	crosswalk_size: Vector2
) -> void:
	crosswalk_rects.append(
		Rect2(crosswalk_position, crosswalk_size)
	)
	var stripe_length: float = CROSSWALK_STRIPE_WIDTH
	var stripe_step: float = CROSSWALK_STRIPE_WIDTH + CROSSWALK_STRIPE_GAP

	if crosswalk_size.x > crosswalk_size.y:
		var stripe_x: float = crosswalk_position.x

		while stripe_x + stripe_length <= crosswalk_position.x + crosswalk_size.x:
			var stripe := ColorRect.new()
			stripe.position = Vector2(stripe_x, crosswalk_position.y)
			stripe.size = Vector2(stripe_length, crosswalk_size.y)
			stripe.color = CROSSWALK_COLOR
			stripe.mouse_filter = Control.MOUSE_FILTER_IGNORE
			add_child(stripe)

			stripe_x += stripe_step
	else:
		var stripe_y: float = crosswalk_position.y

		while stripe_y + stripe_length <= crosswalk_position.y + crosswalk_size.y:
			var stripe := ColorRect.new()
			stripe.position = Vector2(crosswalk_position.x, stripe_y)
			stripe.size = Vector2(crosswalk_size.x, stripe_length)
			stripe.color = CROSSWALK_COLOR
			stripe.mouse_filter = Control.MOUSE_FILTER_IGNORE
			add_child(stripe)

			stripe_y += stripe_step

func restore_map(data: Dictionary) -> void:
	for child in get_children():
		remove_child(child)
		child.free()

	vertical_roads = data["vertical_roads"].duplicate()
	horizontal_roads = data["horizontal_roads"].duplicate()
	closed_edges = data["closed_edges"].duplicate(true)

	generate_sidewalks()
	generate_road_segments()
	generate_crosswalks()
	generate_navigation_grid()
	generate_sidewalk_collisions()

func get_map_data() -> Dictionary:
	return {
		"vertical_roads": vertical_roads.duplicate(),
		"horizontal_roads": horizontal_roads.duplicate(),
		"closed_edges": closed_edges.duplicate(true)
	}

func get_sidewalk_rects() -> Array[Rect2]:
	return sidewalk_rects.duplicate()

# ==========================================================
# ПОСТРОЕНИЕ НАВИГАЦИОННОЙ СЕТКИ
# ==========================================================

func generate_navigation_grid() -> void:
	navigation_grid = AStarGrid2D.new()

	navigation_grid.region = Rect2i(
		0,
		0,
		NAV_GRID_SIZE,
		NAV_GRID_SIZE
	)

	navigation_grid.cell_size = Vector2.ONE * NAV_CELL_SIZE
	navigation_grid.offset = Vector2.ZERO
	navigation_grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	navigation_grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE

	navigation_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	navigation_grid.update()

	# Сначала закрываем всю сетку.
	for x in range(NAV_GRID_SIZE):
		for y in range(NAV_GRID_SIZE):
			navigation_grid.set_point_solid(
				Vector2i(x, y),
				true
			)

	# Затем открываем ячейки, попадающие на тротуары.
	for sidewalk in sidewalk_rects:
		var min_x := maxi(
			0,
			int(floor(sidewalk.position.x / NAV_CELL_SIZE))
		)
		var min_y := maxi(
			0,
			int(floor(sidewalk.position.y / NAV_CELL_SIZE))
		)
		var max_x := mini(
			NAV_GRID_SIZE - 1,
			int(ceil(sidewalk.end.x / NAV_CELL_SIZE))
		)
		var max_y := mini(
			NAV_GRID_SIZE - 1,
			int(ceil(sidewalk.end.y / NAV_CELL_SIZE))
		)

		for x in range(min_x, max_x + 1):
			for y in range(min_y, max_y + 1):
				var cell_center := Vector2(
					(x + 0.5) * NAV_CELL_SIZE,
					(y + 0.5) * NAV_CELL_SIZE
				)

				# Оставляем небольшой запас от краёв.
				var safe_rect := sidewalk.grow(-10.0)

				if safe_rect.has_point(cell_center):
					navigation_grid.set_point_solid(
						Vector2i(x, y),
						false
					)
	# Открываем клетки пешеходных переходов.
	for crosswalk in crosswalk_rects:
		var min_x := maxi(
			0,
			int(floor(crosswalk.position.x / NAV_CELL_SIZE))
		)
		var min_y := maxi(
			0,
			int(floor(crosswalk.position.y / NAV_CELL_SIZE))
		)
		var max_x := mini(
			NAV_GRID_SIZE - 1,
			int(ceil(crosswalk.end.x / NAV_CELL_SIZE))
		)
		var max_y := mini(
			NAV_GRID_SIZE - 1,
			int(ceil(crosswalk.end.y / NAV_CELL_SIZE))
		)

		for x in range(min_x, max_x + 1):
			for y in range(min_y, max_y + 1):
				var cell_center := Vector2(
					(x + 0.5) * NAV_CELL_SIZE,
					(y + 0.5) * NAV_CELL_SIZE
				)

				if crosswalk.has_point(cell_center):
					navigation_grid.set_point_solid(
						Vector2i(x, y),
						false
					)


func get_navigation_grid() -> AStarGrid2D:
	return navigation_grid
