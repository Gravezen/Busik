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


func _ready() -> void:

	rng.randomize()

	build_sidewalk_graph()
	create_people()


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

		var y = horizontal_roads[y_index]

		for x_index in range(vertical_roads.size() - 1):

			var x1 = vertical_roads[x_index]
			var x2 = vertical_roads[x_index + 1]


			# Участок дороги существует?
			if roads.is_edge_closed(
				x_index,
				y_index,
				1
			):
				continue

			if roads.is_edge_closed(
				x_index + 1,
				y_index,
				3
			):
				continue


			# Верхний тротуар

			sidewalk_segments.append({
				"a": Vector2(
					x1 + 155,
					y - 155
				),

				"b": Vector2(
					x2 - 155,
					y - 155
				)
			})


			# Нижний тротуар

			sidewalk_segments.append({
				"a": Vector2(
					x1 + 155,
					y + 155
				),

				"b": Vector2(
					x2 - 155,
					y + 155
				)
			})


	# --------------------------------------------------------
	# Вертикальные тротуары
	# --------------------------------------------------------

	for x_index in range(vertical_roads.size()):

		var x = vertical_roads[x_index]

		for y_index in range(horizontal_roads.size() - 1):

			var y1 = horizontal_roads[y_index]
			var y2 = horizontal_roads[y_index + 1]


			# Участок дороги существует?

			if roads.is_edge_closed(
				x_index,
				y_index,
				2
			):
				continue

			if roads.is_edge_closed(
				x_index,
				y_index + 1,
				0
			):
				continue


			# Левый тротуар

			sidewalk_segments.append({
				"a": Vector2(
					x - 155,
					y1 + 155
				),

				"b": Vector2(
					x - 155,
					y2 - 155
				)
			})


			# Правый тротуар

			sidewalk_segments.append({
				"a": Vector2(
					x + 155,
					y1 + 155
				),

				"b": Vector2(
					x + 155,
					y2 - 155
				)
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
	var current_segment = sidewalk_segments[current_index]

	var target_point: Vector2

	if reached_end:
		target_point = current_segment["b"]
	else:
		target_point = current_segment["a"]

	var possible_segments: Array[int] = []

	for i in range(sidewalk_segments.size()):
		if i == current_index:
			continue

		var other = sidewalk_segments[i]

		if other["a"].distance_to(target_point) < 1.0:
			possible_segments.append(i)
		elif other["b"].distance_to(target_point) < 1.0:
			possible_segments.append(i)

	if possible_segments.is_empty():
		person["direction"] *= -1
		return

	var next_index: int

	if person["is_fleeing"]:
		var busik = get_parent().get_node("busik")
		var busik_position: Vector2 = busik.global_position

		var best_distance_squared := -1.0
		var best_segments: Array[int] = []

		for candidate_index in possible_segments:
			var candidate = sidewalk_segments[candidate_index]
			var candidate_end: Vector2

			if candidate["a"].distance_to(target_point) < 1.0:
				candidate_end = candidate["b"]
			else:
				candidate_end = candidate["a"]

			var distance_squared: float = (
				candidate_end.distance_squared_to(busik_position)
			)

			if distance_squared > best_distance_squared:
				best_distance_squared = distance_squared
				best_segments.clear()
				best_segments.append(candidate_index)
			elif is_equal_approx(
				distance_squared,
				best_distance_squared
			):
				best_segments.append(candidate_index)

		next_index = best_segments[
			rng.randi_range(0, best_segments.size() - 1)
		]
	else:
		next_index = possible_segments[
			rng.randi_range(0, possible_segments.size() - 1)
		]

	var next_segment = sidewalk_segments[next_index]
	person["segment"] = next_index

	if next_segment["a"].distance_to(target_point) < 1.0:
		person["progress"] = 0.0
		person["direction"] = 1
	else:
		person["progress"] = 1.0
		person["direction"] = -1

	person["position"] = target_point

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