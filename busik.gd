extends CharacterBody2D


# ============================================================
# СТАТЫ БУСИКА
# ============================================================

@export var max_speed := 500.0
@export var acceleration := 100.0
@export var braking := 250.0

# Сила торможения пробелом
@export var brake_force := 500.0

@export var min_turn_speed := 1.0
@export var max_turn_speed := 4.0

# ============================================================
# РУЛЕВОЕ УПРАВЛЕНИЕ
# ============================================================

@export var max_steering_angle := 0.8
@export var steering_acceleration := 1.0
@export var steering_return_speed := 3.5

var current_steering_angle := 0.0

# ============================================================
# ПОДБОР РЕКРУТЕРОВ
# ============================================================

@export var recruit_collection_time := 10.0
@export var recruit_pickup_distance := 100.0
@export var flee_radius := 250.0

var is_collecting := false
var collection_timer := 0.0
var target_recruit: Area2D = null
var target_person: Dictionary = {}

# ============================================================
# ТЕКУЩЕЕ СОСТОЯНИЕ
# ============================================================

var current_speed := 0.0
var capacity := 5
var is_near_garage := false
var is_garage_open := false

# ============================================================
# ЗАНОС И СЦЕПЛЕНИЕ
# ============================================================

@export var grip := 3.5
@export var drift_grip := 0.5

@export var collision_bounce := 0.22
@export var collision_tangent_retention := 0.92
@export var collision_rotation_speed := 3.0

@export var collision_hit_threshold := 80.0
@export var collision_shake_scale := 0.012
@export var collision_impulse_scale := 0.12

var movement_velocity := Vector2.ZERO

# ============================================================
# РЕАКЦИЯ НА УДАРЫ И ПОПАДАНИЯ
# ============================================================

@export var hit_shake_duration := 0.18
@export var hit_shake_strength := 5.0

var hit_shake_timer := 0.0
var current_hit_shake := 0.0
var panel_rest_position := Vector2.ZERO



func _ready() -> void:
	panel_rest_position = $Sprite2D.position

func set_garage_nearby(value: bool) -> void:
	is_near_garage = value


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact") and is_near_garage:
		if is_garage_open:
			return

		open_garage()


func open_garage() -> void:
	if is_garage_open:
		return

	var garage := get_parent().get_node_or_null("GarageLayer/Garage")

	if garage == null:
		push_warning("Не найден интерфейс GarageLayer/Garage")
		return

	is_garage_open = true
	garage.open_garage_transition()
	

func _physics_process(delta: float) -> void:

	$CashPopup.rotation = -global_rotation
	update_collection_bar()

	# ========================================================
	# ПОДБОР РЕКРУТЕРА
	# ========================================================

	if is_collecting:
		current_speed = 0.0
		movement_velocity = Vector2.ZERO
		velocity = Vector2.ZERO

		if not Input.is_action_pressed("collect_recruit"):
			cancel_recruit_collection()
			return

		collection_timer += delta

		if collection_timer >= recruit_collection_time:
			finish_recruit_collection()

		return

	if Input.is_action_just_pressed("collect_recruit"):
		start_recruit_collection()
		return


	# ========================================================
	# УПРАВЛЕНИЕ
	# ========================================================

	var throttle := Input.get_axis(
		"move_down",
		"move_up"
	)

	var steering := Input.get_axis(
		"move_left",
		"move_right"
	)


	# ========================================================
	# РАЗГОН / ТОРМОЖЕНИЕ
	# ========================================================

	if Input.is_action_pressed("brake"):
		current_speed = move_toward(
			current_speed,
			0.0,
			brake_force * delta
		)
	elif throttle > 0.0:
		current_speed = move_toward(
			current_speed,
			max_speed,
			acceleration * delta
		)
	elif throttle < 0.0:
		current_speed = move_toward(
			current_speed,
			-max_speed * 0.5,
			acceleration * delta
		)
	else:
		current_speed = move_toward(
			current_speed,
			0.0,
			braking * delta
		)

	# ========================================================
	# ПОВОРОТ
	# ========================================================

	if abs(current_speed) > 0.1:
		if abs(steering) > 0.0:
			current_steering_angle = move_toward(
				current_steering_angle,
				steering * max_steering_angle,
				steering_acceleration * delta
			)
		else:
			current_steering_angle = move_toward(
				current_steering_angle,
				0.0,
				steering_return_speed * delta
			)

		var speed_ratio: float = clampf(
			abs(current_speed) / max_speed,
			0.0,
			1.0
		)

		var turn_speed: float = lerp(
			min_turn_speed,
			max_turn_speed,
			speed_ratio
		)

		rotation += (
			current_steering_angle
			* turn_speed
			* delta
			* sign(current_speed)
		)
	else:
		current_steering_angle = move_toward(
			current_steering_angle,
			0.0,
			steering_return_speed * delta
		)


	# ========================================================
	# ДВИЖЕНИЕ С ИНЕРЦИЕЙ И ЗАНОСОМ
	# ========================================================

	var forward := Vector2.UP.rotated(rotation)
	var target_velocity := forward * current_speed

	var current_grip := grip

	if Input.is_action_pressed("brake") and abs(current_speed) > 50.0:
		current_grip = drift_grip

	# Инерция постепенно меняет направление к направлению корпуса.
	# При заносе сцепление слабее, поэтому скольжение длится дольше.
	movement_velocity = movement_velocity.move_toward(
		target_velocity,
		current_grip * max_speed * delta
	)

	var incoming_velocity := movement_velocity

	velocity = incoming_velocity
	move_and_slide()

	if get_slide_collision_count() > 0:
		var impact_velocity := incoming_velocity

		for i in range(get_slide_collision_count()):
			var collision := get_slide_collision(i)
			var normal: Vector2 = collision.get_normal()
			var velocity_into_wall := impact_velocity.dot(normal)

			if velocity_into_wall < -5.0:

				var impact_strength: float = absf(velocity_into_wall)

				if impact_strength >= collision_hit_threshold:
					var shake_strength := clampf(
						impact_strength * collision_shake_scale,
						0.5,
						5.0
					)

					current_hit_shake = maxf(
						current_hit_shake,
						shake_strength
					)

					hit_shake_timer = hit_shake_duration

				var tangent_velocity := impact_velocity.slide(normal)

				impact_velocity = (
					tangent_velocity * collision_tangent_retention
					+ normal * abs(velocity_into_wall) * collision_bounce
				)

		movement_velocity = impact_velocity

		# Плавно доворачиваем корпус к направлению движения.
		if movement_velocity.length() > 30.0:
			var movement_angle := movement_velocity.angle() + PI / 2.0
			var rotation_correction := wrapf(
				movement_angle - rotation,
				-PI,
				PI
			)

			rotation += clampf(
				rotation_correction,
				-collision_rotation_speed * delta,
				collision_rotation_speed * delta
			)

		var forward_after_hit := Vector2.UP.rotated(rotation)
		current_speed = movement_velocity.dot(forward_after_hit)
	else:
		movement_velocity = velocity


func deliver_recruits() -> void:

	var map = get_parent()

	if map.recruit_count > 0:

		var earned_cash = map.recruit_count * 100

		map.cash += earned_cash
		map.delivered_count += map.recruit_count
		map.recruit_count = 0

		map.update_recruit_counter()
		map.show_cash_popup(earned_cash)

# ============================================================
# НАЧАЛО ПОДБОРА
# ============================================================

func start_recruit_collection() -> void:
	if get_parent().recruit_count >= capacity:
		return

	var people_manager = get_parent().get_node("PeopleManager")
	var nearest_person: Dictionary = {}
	var nearest_distance_squared := recruit_pickup_distance * recruit_pickup_distance

	for person in people_manager.people:
		if not person["is_active"]:
			continue

		var distance_squared: float = global_position.distance_squared_to(
			person["position"]
		)

		if distance_squared > nearest_distance_squared:
			continue

		nearest_distance_squared = distance_squared
		nearest_person = person

	if nearest_person.is_empty():
		return

	target_person = nearest_person
	target_recruit = target_person["visual"]

	if target_recruit == null:
		target_person.clear()
		return

	is_collecting = true
	collection_timer = 0.0
	update_collection_bar()

	current_speed = 0.0
	movement_velocity = Vector2.ZERO
	velocity = Vector2.ZERO

	target_recruit.freeze_recruit()


# ============================================================
# ОТМЕНА ПОДБОРА
# ============================================================

func cancel_recruit_collection() -> void:
	is_collecting = false
	collection_timer = 0.0
	update_collection_bar()

	if is_instance_valid(target_recruit):
		target_recruit.unfreeze_recruit()

	target_recruit = null
	target_person = {}


# ============================================================
# ЗАВЕРШЕНИЕ ПОДБОРА
# ============================================================

func finish_recruit_collection() -> void:
	if target_person.is_empty():
		cancel_recruit_collection()
		return

	if get_parent().recruit_count >= capacity:
		cancel_recruit_collection()
		return

	var people_manager = get_parent().get_node("PeopleManager")

	people_manager.remove_collected_person(target_person)

	get_parent().add_recruit()

	is_collecting = false
	collection_timer = 0.0
	update_collection_bar()
	target_recruit = null
	target_person = {}

func update_collection_bar() -> void:
	var bar = get_parent().get_node_or_null("CollectionBar")

	if bar == null:
		return

	bar.visible = is_collecting

	if is_collecting:
		bar.value = collection_timer
	else:
		bar.value = 0.0

	bar.global_position = global_position + Vector2(-35.0, 45.0)
	bar.rotation = 0.0

func _process(delta: float) -> void:
	if hit_shake_timer > 0.0:
		hit_shake_timer = maxf(
			hit_shake_timer - delta,
			0.0
		)

		var fade := hit_shake_timer / hit_shake_duration
		var time := Time.get_ticks_msec() * 0.001

		var shake_offset := Vector2(
			sin(time * 75.0),
			cos(time * 61.0)
		) * current_hit_shake * fade

		$Sprite2D.position = panel_rest_position + shake_offset
	else:
		$Sprite2D.position = panel_rest_position
		current_hit_shake = 0.0

func apply_hit(
	hit_direction: Vector2,
	impulse: float,
	shake_strength: float = -1.0
) -> void:
	if hit_direction.length_squared() > 0.001:
		movement_velocity += hit_direction.normalized() * impulse
		velocity = movement_velocity

	current_hit_shake = maxf(
		current_hit_shake,
		hit_shake_strength if shake_strength < 0.0 else shake_strength
	)

	hit_shake_timer = hit_shake_duration

