extends Area2D


var is_active := false

var target_rotation := 0.0
var target_position := Vector2.ZERO

var current_offset := Vector2.ZERO
var target_offset := Vector2.ZERO


func _ready() -> void:
	target_position = global_position


func _process(delta: float) -> void:

	# Плавно поворачиваем тело
	rotation = lerp_angle(
		rotation,
		target_rotation,
		4.0 * delta
	)

	# Плавно меняем сторону тротуара
	current_offset = current_offset.lerp(
		target_offset,
		8.0 * delta
	)

	# Позиция по траектории всегда точная.
	# Плавится только боковое смещение.
	global_position = target_position + current_offset


func set_active() -> void:

	is_active = true
	$ActiveArrow.visible = true


func set_direction(direction: Vector2) -> void:

	if direction.length_squared() <= 0.0:
		return

	target_rotation = direction.angle()


func set_target_position(
	person_position: Vector2,
	lane_offset: Vector2
) -> void:

	target_position = person_position
	target_offset = lane_offset