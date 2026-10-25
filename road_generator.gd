extends Node2D


const MAP_SIZE := 10000

const ROAD_WIDTH := 240
const SIDEWALK_WIDTH := 70
const ROAD_HALF := 120

const VERTICAL_MIN_DISTANCE := 800
const VERTICAL_MAX_DISTANCE := 1500

const HORIZONTAL_MIN_DISTANCE := 500
const HORIZONTAL_MAX_DISTANCE := 1100

const T_JUNCTION_CHANCE := 0.35


var rng := RandomNumberGenerator.new()

var vertical_roads: Array[int] = []
var horizontal_roads: Array[int] = []

# 0 = верх
# 1 = право
# 2 = низ
# 3 = лево
var closed_edges: Dictionary = {}


func _ready() -> void:

	rng.randomize()

	generate_road_positions()
	generate_junctions()
	generate_roads()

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

			var directions := [
				0,
				1,
				2,
				3
			]

			directions.shuffle()

			for direction in directions:

				if can_close_edge(
					x_index,
					y_index,
					direction
				):

					close_edge(
						x_index,
						y_index,
						direction
					)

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


	if other_x < 0:
		return false

	if other_y < 0:
		return false

	if other_x >= vertical_roads.size():
		return false

	if other_y >= horizontal_roads.size():
		return false


	var current_degree := get_junction_degree(
		x_index,
		y_index
	)

	var other_degree := get_junction_degree(
		other_x,
		other_y
	)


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


	if is_edge_closed(
		x_index,
		y_index,
		0
	):
		degree -= 1


	if is_edge_closed(
		x_index,
		y_index,
		1
	):
		degree -= 1


	if is_edge_closed(
		x_index,
		y_index,
		2
	):
		degree -= 1


	if is_edge_closed(
		x_index,
		y_index,
		3
	):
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
# ГЕНЕРАЦИЯ ДОРОГ
# ==========================================================

func generate_roads() -> void:

	generate_sidewalks()
	generate_road_segments()


# ==========================================================
# ТРОТУАРЫ
# ==========================================================

func generate_sidewalks() -> void:

	# ------------------------------------------------------
	# ГОРИЗОНТАЛЬНЫЕ
	# ------------------------------------------------------

	for y_index in range(horizontal_roads.size()):

		var y := horizontal_roads[y_index]

		for x_index in range(
			vertical_roads.size() - 1
		):

			var x1 := vertical_roads[x_index]
			var x2 := vertical_roads[x_index + 1]


			if is_edge_closed(
				x_index,
				y_index,
				1
			):
				continue


			if is_edge_closed(
				x_index + 1,
				y_index,
				3
			):
				continue


			var length := x2 - x1


			var sidewalk_top := ColorRect.new()

			sidewalk_top.position = Vector2(
				x1,
				y - ROAD_HALF - SIDEWALK_WIDTH
			)

			sidewalk_top.size = Vector2(
				length,
				SIDEWALK_WIDTH
			)

			sidewalk_top.color = Color(
				0.45,
				0.45,
				0.45
			)

			add_child(sidewalk_top)


			var sidewalk_bottom := ColorRect.new()

			sidewalk_bottom.position = Vector2(
				x1,
				y + ROAD_HALF
			)

			sidewalk_bottom.size = Vector2(
				length,
				SIDEWALK_WIDTH
			)

			sidewalk_bottom.color = Color(
				0.45,
				0.45,
				0.45
			)

			add_child(sidewalk_bottom)


	# ------------------------------------------------------
	# ВЕРТИКАЛЬНЫЕ
	# ------------------------------------------------------

	for x_index in range(vertical_roads.size()):

		var x := vertical_roads[x_index]

		for y_index in range(
			horizontal_roads.size() - 1
		):

			var y1 := horizontal_roads[y_index]
			var y2 := horizontal_roads[y_index + 1]


			if is_edge_closed(
				x_index,
				y_index,
				2
			):
				continue


			if is_edge_closed(
				x_index,
				y_index + 1,
				0
			):
				continue


			var length := y2 - y1


			var sidewalk_left := ColorRect.new()

			sidewalk_left.position = Vector2(
				x - ROAD_HALF - SIDEWALK_WIDTH,
				y1
			)

			sidewalk_left.size = Vector2(
				SIDEWALK_WIDTH,
				length
			)

			sidewalk_left.color = Color(
				0.45,
				0.45,
				0.45
			)

			add_child(sidewalk_left)


			var sidewalk_right := ColorRect.new()

			sidewalk_right.position = Vector2(
				x + ROAD_HALF,
				y1
			)

			sidewalk_right.size = Vector2(
				SIDEWALK_WIDTH,
				length
			)

			sidewalk_right.color = Color(
				0.45,
				0.45,
				0.45
			)

			add_child(sidewalk_right)
	
	generate_junction_sidewalks()
	generate_outer_sidewalks()

# ==========================================================
# ДОРОГИ
# ==========================================================

func generate_road_segments() -> void:

    # --------------------------------------------------------
    # Горизонтальные дороги
    # --------------------------------------------------------

	for y_index in range(horizontal_roads.size()):

		var y := horizontal_roads[y_index]

		for x_index in range(
            vertical_roads.size() - 1
        ):

			var x1 := vertical_roads[x_index]
			var x2 := vertical_roads[x_index + 1]

			if is_edge_closed(
                x_index,
                y_index,
                1
            ):
				continue

			if is_edge_closed(
                x_index + 1,
                y_index,
                3
            ):
				continue

			var road := ColorRect.new()

			road.position = Vector2(
                x1,
                y - ROAD_HALF
            )

			road.size = Vector2(
                x2 - x1,
                ROAD_WIDTH
            )

			road.color = Color(
                0.15,
                0.15,
                0.15
            )

			add_child(road)


    # --------------------------------------------------------
    # Вертикальные дороги
    # --------------------------------------------------------

	for x_index in range(
        vertical_roads.size()
    ):

		var x := vertical_roads[x_index]

		for y_index in range(
            horizontal_roads.size() - 1
        ):

			var y1 := horizontal_roads[y_index]
			var y2 := horizontal_roads[y_index + 1]

			if is_edge_closed(
                x_index,
                y_index,
                2
            ):
				continue

			if is_edge_closed(
                x_index,
                y_index + 1,
                0
            ):
				continue

			var road := ColorRect.new()

			road.position = Vector2(
                x - ROAD_HALF,
                y1
            )

			road.size = Vector2(
                ROAD_WIDTH,
                y2 - y1
            )

			road.color = Color(
                0.15,
                0.15,
                0.15
            )

			add_child(road)


    # --------------------------------------------------------
    # ДОБАВЛЯЕМ ЦЕНТРЫ ПЕРЕКРЁСТКОВ
    #
    # Это исправляет ситуацию с 2–3 закрытыми направлениями.
    # Центр узла всегда остаётся дорогой.
    # --------------------------------------------------------

	for x_index in range(
        vertical_roads.size()
    ):

		for y_index in range(
            horizontal_roads.size()
        ):

			var x := vertical_roads[x_index]
			var y := horizontal_roads[y_index]

			var road_center := ColorRect.new()

			road_center.position = Vector2(
                x - ROAD_HALF,
                y - ROAD_HALF
            )

			road_center.size = Vector2(
                ROAD_WIDTH,
                ROAD_WIDTH
            )

			road_center.color = Color(
                0.15,
                0.15,
                0.15
            )

			add_child(road_center)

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

			var closed_count: int = int(top_closed) + int(right_closed) + int(bottom_closed) + int(left_closed)

			if closed_count >= 2:

				if top_closed:
					_add_sidewalk(
						Vector2(x - ROAD_HALF - SIDEWALK_WIDTH, y - ROAD_HALF - SIDEWALK_WIDTH),
						Vector2(ROAD_WIDTH + SIDEWALK_WIDTH * 2, SIDEWALK_WIDTH)
					)

				if bottom_closed:
					_add_sidewalk(
						Vector2(x - ROAD_HALF - SIDEWALK_WIDTH, y + ROAD_HALF),
						Vector2(ROAD_WIDTH + SIDEWALK_WIDTH * 2, SIDEWALK_WIDTH)
					)

				if left_closed:
					_add_sidewalk(
						Vector2(x - ROAD_HALF - SIDEWALK_WIDTH, y - ROAD_HALF),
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

	var sidewalk := ColorRect.new()
	sidewalk.position = sidewalk_position
	sidewalk.size = sidewalk_size
	sidewalk.color = Color(0.45, 0.45, 0.45)
	add_child(sidewalk)

func generate_outer_sidewalks() -> void:

	var first_x: float = vertical_roads[0]
	var last_x: float = vertical_roads[-1]
	var first_y: float = horizontal_roads[0]
	var last_y: float = horizontal_roads[-1]

	# Продлеваем тротуары у верхнего и нижнего края сетки.
	_add_sidewalk(
		Vector2(first_x - ROAD_HALF - SIDEWALK_WIDTH, first_y - ROAD_HALF - SIDEWALK_WIDTH),
		Vector2(last_x - first_x + ROAD_WIDTH + SIDEWALK_WIDTH * 2, SIDEWALK_WIDTH)
	)

	_add_sidewalk(
		Vector2(first_x - ROAD_HALF - SIDEWALK_WIDTH, last_y + ROAD_HALF),
		Vector2(last_x - first_x + ROAD_WIDTH + SIDEWALK_WIDTH * 2, SIDEWALK_WIDTH)
	)

	# Продлеваем тротуары у левого и правого края сетки.
	_add_sidewalk(
		Vector2(first_x - ROAD_HALF - SIDEWALK_WIDTH, first_y - ROAD_HALF - SIDEWALK_WIDTH),
		Vector2(SIDEWALK_WIDTH, last_y - first_y + ROAD_WIDTH + SIDEWALK_WIDTH * 2)
	)

	_add_sidewalk(
		Vector2(last_x + ROAD_HALF, first_y - ROAD_HALF - SIDEWALK_WIDTH),
		Vector2(SIDEWALK_WIDTH, last_y - first_y + ROAD_WIDTH + SIDEWALK_WIDTH * 2)
	)