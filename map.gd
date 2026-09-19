extends Node2D

var delivered_count := 0
var recruit_count := 0

@export var recruit_scene: PackedScene

var rng := RandomNumberGenerator.new()

func _ready() -> void:
	rng.randomize()
	update_recruit_counter()
	
	while true:
		await get_tree().create_timer(5.0).timeout
		spawn_recruit()

func spawn_recruit() -> void:
	var recruit = recruit_scene.instantiate()
	var spawn_position := Vector2.ZERO

	while true:
		spawn_position = Vector2(
			rng.randi_range(50, 1102),
			rng.randi_range(50, 598)
		)

		if not is_position_in_base(spawn_position):
			break

	recruit.position = spawn_position
	add_child(recruit)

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