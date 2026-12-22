extends Node2D


const PEOPLE_COUNT := 1000
const LOAD_RADIUS := 1500.0
const LOAD_RADIUS_SQUARED := LOAD_RADIUS * LOAD_RADIUS

const PERSON_SPEED_MIN := 30.0
const PERSON_SPEED_MAX := 55.0

const ACTIVE_CHANCE_PER_SECOND := 0.0001
const PERSON_LANE_OFFSET := 18.0

@export var recruit_scene: PackedScene


var rng := RandomNumberGenerator.new()

var people: Array[Dictionary] = []

var sidewalk_segments: Array[Dictionary] = []
var sidewalk_connections: Array[Dictionary] = []

func _ready() -> void:
	rng.randomize()


var collision_check_timer := 0.0


func _process(delta: float) -> void:

	update_people(delta)

	collision_check_timer += delta

	if collision_check_timer >= 0.1:
		collision_check_timer = 0.0
		avoid_people_collisions()

	update_visual_people()


# ============================================================
# СОЗДАНИЕ ГРАФА ТРОТУАРОВ
# ============================================================

func build_sidewalk_graph() -> void:
	sidewalk_segments.clear()

	var roads = get_parent().get_node("Roads")

	var vertical_roads = roads.vertical_roads
	var horizontal_roads = roads.horizontal_roads

	# --------------------------------------------------------
	# Горизонтальные тротуары
	# --------------------------------------------------------

	for y_index in range(horizontal_roads.size()):
		var y: float = horizontal_roads[y_index]

		for x_index in range(vertical_roads.size() - 1):
			var x1: float = vertical_roads[x_index]
			var x2: float = vertical_roads[x_index + 1]

			if roads.is_edge_closed(x_index, y_index, 1):
				continue

			if roads.is_edge_closed(x_index + 1, y_index, 3):
				continue

			# Верхняя сторона.
			sidewalk_segments.append({
				"a": Vector2(x1 + 155.0, y - 155.0),
				"b": Vector2(x2 - 155.0, y - 155.0)
			})

			# Нижняя сторона.
			sidewalk_segments.append({
				"a": Vector2(x1 + 155.0, y + 155.0),
				"b": Vector2(x2 - 155.0, y + 155.0)
			})

	# --------------------------------------------------------
	# Вертикальные тротуары
	# --------------------------------------------------------

	for x_index in range(vertical_roads.size()):
		var x: float = vertical_roads[x_index]

		for y_index in range(horizontal_roads.size() - 1):
			var y1: float = horizontal_roads[y_index]
			var y2: float = horizontal_roads[y_index + 1]

			if roads.is_edge_closed(x_index, y_index, 2):
				continue

			if roads.is_edge_closed(x_index, y_index + 1, 0):
				continue

			# Левая сторона.
			sidewalk_segments.append({
				"a": Vector2(x - 155.0, y1 + 155.0),
				"b": Vector2(x - 155.0, y2 - 155.0)
			})

			# Правая сторона.
			sidewalk_segments.append({
				"a": Vector2(x + 155.0, y1 + 155.0),
				"b": Vector2(x + 155.0, y2 - 155.0)
			})

	# --------------------------------------------------------
	# Тротуары на закрытых перекрёстках
	# --------------------------------------------------------

	for x_index in range(vertical_roads.size()):
		for y_index in range(horizontal_roads.size()):
			var x: float = vertical_roads[x_index]
			var y: float = horizontal_roads[y_index]

			var top_closed: bool = roads.is_edge_closed(
				x_index, y_index, 0
			)
			var right_closed: bool = roads.is_edge_closed(
				x_index, y_index, 1
			)
			var bottom_closed: bool = roads.is_edge_closed(
				x_index, y_index, 2
			)
			var left_closed: bool = roads.is_edge_closed(
				x_index, y_index, 3
			)

			# Учитываем закрытие со стороны соседних перекрёстков.
			if y_index > 0:
				top_closed = top_closed or roads.is_edge_closed(
					x_index, y_index - 1, 2
				)

			if x_index < vertical_roads.size() - 1:
				right_closed = right_closed or roads.is_edge_closed(
					x_index + 1, y_index, 3
				)

			if y_index < horizontal_roads.size() - 1:
				bottom_closed = bottom_closed or roads.is_edge_closed(
					x_index, y_index + 1, 0
				)

			if x_index > 0:
				left_closed = left_closed or roads.is_edge_closed(
					x_index - 1, y_index, 1
				)

			var closed_count: int = (
				int(top_closed)
				+ int(right_closed)
				+ int(bottom_closed)
				+ int(left_closed)
			)

			if closed_count < 1:
				continue

			# Верхняя площадка.
			if top_closed:
				sidewalk_segments.append({
					"a": Vector2(x - 190.0, y - 155.0),
					"b": Vector2(x + 190.0, y - 155.0)
				})

			# Правая площадка.
			if right_closed:
				sidewalk_segments.append({
					"a": Vector2(x + 155.0, y - 120.0),
					"b": Vector2(x + 155.0, y + 120.0)
				})

			# Нижняя площадка.
			if bottom_closed:
				sidewalk_segments.append({
					"a": Vector2(x - 190.0, y + 155.0),
					"b": Vector2(x + 190.0, y + 155.0)
				})

			# Левая площадка.
			if left_closed:
				sidewalk_segments.append({
					"a": Vector2(x - 155.0, y - 120.0),
					"b": Vector2(x - 155.0, y + 120.0)
				})

	split_sidewalk_segments_at_intersections()
	build_sidewalk_connections()


func build_sidewalk_connections() -> void:
	sidewalk_connections.clear()

	const CONNECTION_DISTANCE := 0.01
	const CONNECTION_DISTANCE_SQUARED := (
		CONNECTION_DISTANCE * CONNECTION_DISTANCE
	)

	# Создаём две точки связей для каждого сегмента.
	for i in range(sidewalk_segments.size()):
		sidewalk_connections.append({
			"a": [],
			"b": []
		})

	# Проверяем концы всех сегментов.
	for i in range(sidewalk_segments.size()):
		var segment_a: Dictionary = sidewalk_segments[i]

		for j in range(i + 1, sidewalk_segments.size()):
			var segment_b: Dictionary = sidewalk_segments[j]

			var endpoints_a := [
				{
					"name": "a",
					"position": segment_a["a"]
				},
				{
					"name": "b",
					"position": segment_a["b"]
				}
			]

			var endpoints_b := [
				{
					"name": "a",
					"position": segment_b["a"]
				},
				{
					"name": "b",
					"position": segment_b["b"]
				}
			]

			for endpoint_a in endpoints_a:
				for endpoint_b in endpoints_b:
					var distance_squared: float = (
						endpoint_a["position"].distance_squared_to(
							endpoint_b["position"]
						)
					)

					if distance_squared > CONNECTION_DISTANCE_SQUARED:
						continue

					var name_a: String = endpoint_a["name"]
					var name_b: String = endpoint_b["name"]

					sidewalk_connections[i][name_a].append({
						"segment": j,
						"endpoint": name_b
					})

					sidewalk_connections[j][name_b].append({
						"segment": i,
						"endpoint": name_a
					})

# ============================================================
# СОЗДАЁМ ЛОГИЧЕСКИХ ЛЮДЕЙ
# ============================================================

func create_people() -> void:

	people.clear()

	if sidewalk_segments.is_empty():
		return

	for i in range(PEOPLE_COUNT):

		var segment_index = rng.randi_range(
			0,
			sidewalk_segments.size() - 1
		)

		var segment = sidewalk_segments[segment_index]

		var progress = rng.randf()

		var person_position = segment["a"].lerp(
			segment["b"],
			progress
		)

		people.append({
			"position": person_position,
			"segment": segment_index,
			"progress": progress,
			"direction": 1,
			"previous_segment": -1,
			"speed": rng.randf_range(
				PERSON_SPEED_MIN,
				PERSON_SPEED_MAX
			),
			"original_speed": 0.0,
			"is_fleeing": false,
			"is_frozen": false,
			"is_active": false,
			"visual": null
		})

		people[people.size() - 1]["original_speed"] = people[people.size() - 1]["speed"]

# ============================================================
# ОБНОВЛЯЕМ ЛОГИЧЕСКИХ ЛЮДЕЙ
# ============================================================

func update_people(delta: float) -> void:
	var busik = get_parent().get_node("busik")
	var busik_position: Vector2 = busik.global_position
	var collection_active: bool = busik.is_collecting
	var flee_radius_squared := 250.0 * 250.0

	for person in people:
		# Рекрутер, которого подбирают, не двигается
		if collection_active and person == busik.target_person:
			person["is_frozen"] = true
			continue

		person["is_frozen"] = false

		var distance_squared: float = (
			busik_position.distance_squared_to(person["position"])
		)

		var should_flee: bool = (
			collection_active
			and distance_squared <= flee_radius_squared
		)

		# Включаем бегство только в момент его начала
		if should_flee and not person["is_fleeing"]:
			person["is_fleeing"] = true
			choose_flee_direction(person, busik_position)

		elif not should_flee:
			person["is_fleeing"] = false

		if person["is_fleeing"]:
			person["speed"] = person["original_speed"] * 2.0
		else:
			person["speed"] = person["original_speed"]

		move_person(person, delta)

		if not person["is_active"]:
			var chance = 1.0 - pow(
				1.0 - ACTIVE_CHANCE_PER_SECOND,
				delta
			)

			if rng.randf() < chance:
				person["is_active"] = true

# ============================================================
# ДВИЖЕНИЕ ОДНОГО ЧЕЛОВЕКА
# ============================================================

func move_person(
	person: Dictionary,
	delta: float
) -> void:
	if person["is_frozen"]:
		return

	var remaining_distance = (
		person["speed"] * delta
	)

	while remaining_distance > 0.0:

		var segment = sidewalk_segments[
			person["segment"]
		]

		var segment_length = segment["a"].distance_to(
			segment["b"]
		)

		if segment_length <= 0.0:
			return


		var progress = person["progress"]
		var direction = person["direction"]


		# ----------------------------------------------------
		# Движемся вперёд
		# ----------------------------------------------------

		if direction == 1:

			var distance_to_end = (
				1.0 - progress
			) * segment_length

			if remaining_distance < distance_to_end:

				progress += (
					remaining_distance /
					segment_length
				)

				remaining_distance = 0.0

			else:

				remaining_distance -= distance_to_end

				progress = 1.0

				person["progress"] = progress

				person["position"] = segment["b"]

				move_to_next_segment(person, true)

				continue


		# ----------------------------------------------------
		# Движемся назад
		# ----------------------------------------------------

		else:

			var distance_to_start = (
				progress * segment_length
			)

			if remaining_distance < distance_to_start:

				progress -= (
					remaining_distance /
					segment_length
				)

				remaining_distance = 0.0

			else:

				remaining_distance -= distance_to_start

				progress = 0.0

				person["progress"] = progress

				person["position"] = segment["a"]

				move_to_next_segment(person, false)

				continue


		person["progress"] = progress

		person["position"] = segment["a"].lerp(
			segment["b"],
			progress
		)

# ============================================================
# ПЕРЕХОД НА СЛЕДУЮЩИЙ УЧАСТОК
# ============================================================

func move_to_next_segment(
	person: Dictionary,
	reached_end: bool
) -> void:
	var current_index: int = person["segment"]
	var endpoint_name := "b" if reached_end else "a"

	var connections: Array = (
		sidewalk_connections[current_index][endpoint_name]
	)

	var possible_connections: Array = []

	# Собираем доступные переходы.
	for connection in connections:
		var candidate_index: int = connection["segment"]

		if candidate_index == current_index:
			continue

		possible_connections.append(connection)

	if possible_connections.is_empty():
		person["direction"] *= -1
		return

	# Не возвращаемся на предыдущий участок,
	# если есть другие варианты.
	if possible_connections.size() > 1:
		var filtered_connections: Array = []

		for connection in possible_connections:
			if connection["segment"] != person["previous_segment"]:
				filtered_connections.append(connection)

		if not filtered_connections.is_empty():
			possible_connections = filtered_connections

	var selected_connection: Dictionary

	# При бегстве выбираем направление подальше от Бусика.
	if person["is_fleeing"]:
		var busik = get_parent().get_node("busik")
		var busik_position: Vector2 = busik.global_position

		var best_distance_squared := -1.0
		var best_connections: Array = []

		for connection in possible_connections:
			var candidate_index: int = connection["segment"]
			var candidate_endpoint: String = connection["endpoint"]

			var candidate_segment: Dictionary = (
				sidewalk_segments[candidate_index]
			)

			var candidate_end: Vector2

			if candidate_endpoint == "a":
				candidate_end = candidate_segment["b"]
			else:
				candidate_end = candidate_segment["a"]

			var distance_squared: float = (
				candidate_end.distance_squared_to(busik_position)
			)

			if distance_squared > best_distance_squared:
				best_distance_squared = distance_squared
				best_connections.clear()
				best_connections.append(connection)

			elif is_equal_approx(
				distance_squared,
				best_distance_squared
			):
				best_connections.append(connection)

		selected_connection = best_connections[
			rng.randi_range(0, best_connections.size() - 1)
		]

	else:
		selected_connection = possible_connections[
			rng.randi_range(0, possible_connections.size() - 1)
		]

	# Переходим на выбранный сегмент.
	var next_index: int = selected_connection["segment"]
	var next_endpoint: String = selected_connection["endpoint"]

	person["previous_segment"] = current_index
	person["segment"] = next_index

	if next_endpoint == "a":
		person["progress"] = 0.0
		person["direction"] = 1
	else:
		person["progress"] = 1.0
		person["direction"] = -1

	person["position"] = sidewalk_segments[next_index][next_endpoint]

# ============================================================
# ВИЗУАЛЬНЫЕ ЛЮДИ
# ============================================================

func update_visual_people() -> void:

	var busik = get_parent().get_node("busik")
	var busik_position = busik.global_position

	for person in people:

		var person_position: Vector2 = person["position"]

		var distance_squared = (
			busik_position.distance_squared_to(
				person_position
			)
		)

		# ====================================================
		# ПОЛОЖЕНИЕ НА СВОЕЙ СТОРОНЕ ТРОТУАРА
		# ====================================================

		var segment = sidewalk_segments[
			person["segment"]
		]

		var movement_direction: Vector2 = (
			segment["b"] - segment["a"]
		).normalized()

		movement_direction *= person["direction"]

		if person["visual"] != null:
			person["visual"].set_direction(movement_direction)

		var right_offset := Vector2(
			-movement_direction.y,
			movement_direction.x
		) * PERSON_LANE_OFFSET

		var visual_position = (
			person_position + right_offset
		)


		# ====================================================
		# ЧЕЛОВЕК В РАДИУСЕ ЗАГРУЗКИ
		# ====================================================

		if distance_squared <= LOAD_RADIUS_SQUARED:

			# Создаём визуал
			if person["visual"] == null:

				var recruit = recruit_scene.instantiate()

				recruit.global_position = visual_position

				get_parent().add_child(recruit)

				person["visual"] = recruit

				if person["is_active"]:
					recruit.set_active()


			# Обновляем положение
			else:

				person["visual"].set_target_position(
					person_position,
					right_offset
				)

				if person["is_active"]:
					person["visual"].set_active()


		# ====================================================
		# ЧЕЛОВЕК ВНЕ РАДИУСА
		# ====================================================

		else:

			if person["visual"] != null:

				person["visual"].queue_free()

				person["visual"] = null

func avoid_people_collisions() -> void:

	const SAFE_DISTANCE := 30.0

	var people_by_segment: Dictionary = {}

	# Раскладываем людей по сегментам
	for person in people:

		var segment_index: int = person["segment"]

		if not people_by_segment.has(segment_index):
			people_by_segment[segment_index] = []

		people_by_segment[segment_index].append(person)


	# Проверяем только людей внутри одного сегмента
	for segment_index in people_by_segment:

		var segment_people: Array = people_by_segment[segment_index]

		if segment_people.size() < 2:
			continue

		var segment = sidewalk_segments[segment_index]

		var segment_length = segment["a"].distance_to(
			segment["b"]
		)

		if segment_length <= 0.0:
			continue


		# Проверяем только пары, которые идут
		# в одном направлении
		for i in range(segment_people.size()):

			var person_a = segment_people[i]

			for j in range(i + 1, segment_people.size()):

				var person_b = segment_people[j]

				if person_a["direction"] != person_b["direction"]:
					continue

				var distance_between = abs(
					person_a["progress"] -
					person_b["progress"]
				) * segment_length

				if distance_between > SAFE_DISTANCE:
					continue


				var person_behind
				var person_ahead

				if person_a["direction"] == 1:

					if person_a["progress"] < person_b["progress"]:
						person_behind = person_a
						person_ahead = person_b
					else:
						person_behind = person_b
						person_ahead = person_a

				else:

					if person_a["progress"] > person_b["progress"]:
						person_behind = person_a
						person_ahead = person_b
					else:
						person_behind = person_b
						person_ahead = person_a


				# Если догоняющий быстрее —
				# меняем скорости
				if person_behind["speed"] > person_ahead["speed"]:

					var old_speed = person_behind["speed"]

					person_behind["speed"] = person_ahead["speed"]
					person_ahead["speed"] = old_speed

func remove_collected_person(person: Dictionary) -> void:
	if not people.has(person):
		return

	var visual = person["visual"]

	if visual != null and is_instance_valid(visual):
		visual.queue_free()

	people.erase(person)

func choose_flee_direction(
	person: Dictionary,
	busik_position: Vector2
) -> void:
	var segment = sidewalk_segments[person["segment"]]
	var point: Vector2 = person["position"]

	# Проверяем оба конца текущего тротуара
	var distance_to_a: float = point.distance_squared_to(
		segment["a"]
	)
	var distance_to_b: float = point.distance_squared_to(
		segment["b"]
	)

	var away_from_a: float = segment["a"].distance_squared_to(
		busik_position
	)
	var away_from_b: float = segment["b"].distance_squared_to(
		busik_position
	)

	# Выбираем конец, который дальше от Бусика.
	# Учитываем и расстояние, которое нужно пробежать.
	var score_a: float = away_from_a - distance_to_a
	var score_b: float = away_from_b - distance_to_b

	if score_a > score_b:
		person["direction"] = -1
	elif score_b > score_a:
		person["direction"] = 1
	else:
		# Если оба варианта равноценны — случайный выбор
		person["direction"] = [-1, 1][rng.randi_range(0, 1)]

func regenerate_people() -> void:
	# Удаляем старые визуальные модели людей.
	for person in people:
		var visual = person["visual"]

		if visual != null and is_instance_valid(visual):
			get_parent().remove_child(visual)
			visual.free()

	# Создаём граф тротуаров новой карты.
	build_sidewalk_graph()

	# Создаём людей заново на новых тротуарах.
	create_people()

func split_sidewalk_segments_at_intersections() -> void:
	var original_segments := sidewalk_segments.duplicate(true)
	sidewalk_segments.clear()

	for i in range(original_segments.size()):
		var segment: Dictionary = original_segments[i]
		var point_a: Vector2 = segment["a"]
		var point_b: Vector2 = segment["b"]

		var direction: Vector2 = point_b - point_a
		var length_squared: float = direction.length_squared()

		if length_squared <= 0.0:
			continue

		var split_points: Array[float] = [0.0, 1.0]

		for j in range(original_segments.size()):
			if i == j:
				continue

			var other: Dictionary = original_segments[j]

			for point in [other["a"], other["b"]]:
				var offset: Vector2 = point - point_a
				var progress: float = offset.dot(direction) / length_squared

				if progress <= 0.0 or progress >= 1.0:
					continue

				var projected_point: Vector2 = (
					point_a + direction * progress
				)

				if projected_point.distance_squared_to(point) < 0.01:
					split_points.append(progress)

		split_points.sort()

		var unique_points: Array[float] = []

		for progress in split_points:
			if unique_points.is_empty():
				unique_points.append(progress)
				continue

			if abs(progress - unique_points[-1]) > 0.0001:
				unique_points.append(progress)

		for j in range(unique_points.size() - 1):
			var start_progress: float = unique_points[j]
			var end_progress: float = unique_points[j + 1]

			sidewalk_segments.append({
				"a": point_a.lerp(point_b, start_progress),
				"b": point_a.lerp(point_b, end_progress)
			})
