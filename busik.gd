extends CharacterBody2D


# ============================================================
# СТАТЫ БУСИКА
# ============================================================

@export var max_speed := 500.0
@export var acceleration := 180.0
@export var braking := 250.0

@export var min_turn_speed := 1.0
@export var max_turn_speed := 4.0


# ============================================================
# ТЕКУЩЕЕ СОСТОЯНИЕ
# ============================================================

var current_speed := 0.0
var capacity := 5


func _physics_process(delta: float) -> void:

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

	if throttle > 0.0:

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

	if abs(current_speed) > 0.1 and abs(steering) > 0.0:

		var speed_ratio: float = (
			abs(current_speed) / max_speed
		)

		var turn_speed: float = lerp(
			min_turn_speed,
			max_turn_speed,
			speed_ratio
		)

		rotation += (
			steering *
			turn_speed *
			delta *
			sign(current_speed)
		)


	# ========================================================
	# ДВИЖЕНИЕ ВПЕРЁД
	# ========================================================

	var forward := Vector2.UP.rotated(rotation)

	velocity = forward * current_speed

	move_and_slide()


func deliver_recruits() -> void:

	var map = get_parent()

	if map.recruit_count > 0:

		var earned_cash = map.recruit_count * 100

		map.cash += earned_cash
		map.delivered_count += map.recruit_count
		map.recruit_count = 0

		map.update_recruit_counter()
		map.show_cash_popup(earned_cash)