extends Node2D

var delivered_count := 0
var recruit_count := 0
var cash := 0

@export var recruit_scene: PackedScene

var rng := RandomNumberGenerator.new()

func _ready() -> void:
	
	place_base()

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
			rng.randi_range(100, 9900),
			rng.randi_range(100, 9900)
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
	$UI/CashCounter.text = "Кэш: " + str(cash)

func show_cash_popup(amount: int) -> void:
	var popup = $Base/CashPopup
	
	popup.text = "+" + str(amount) + " бачей"
	popup.visible = true
	popup.modulate.a = 1.0
	
	var start_position = popup.position
	popup.position = start_position
	
	var tween = create_tween()
	tween.set_parallel(true)
	tween.tween_property(popup, "position", start_position + Vector2(0, -40), 0.7)
	tween.tween_property(popup, "modulate:a", 0.0, 0.7)
	
	await tween.finished
	
	popup.visible = false
	popup.position = start_position
	popup.modulate.a = 1.0

func place_base() -> void:

	var roads = $Roads

	var base = $Base

	var base_size = base.get_node("Body").size

	var found_position := false


	for y_index in range(
		roads.horizontal_roads.size() - 1
	):

		if found_position:
			break


		var y1 = roads.horizontal_roads[y_index]
		var y2 = roads.horizontal_roads[y_index + 1]


		for x_index in range(
			roads.vertical_roads.size() - 1
		):

			if found_position:
				break


			var x1 = roads.vertical_roads[x_index]
			var x2 = roads.vertical_roads[x_index + 1]


			# Размер свободного квартала
			var block_width = x2 - x1
			var block_height = y2 - y1


			# Нужен нормальный свободный участок
			if block_width < base_size.x + 300:
				continue

			if block_height < base_size.y + 300:
				continue


			# Ставим базу у нижнего края квартала,
			# прямо возле тротуара.
			var base_x = (
				x1
				+ block_width * 0.5
			)

			var base_y = (
				y2
				- 120
				- 70
				- base_size.y * 0.5
			)


			base.position = Vector2(
				base_x,
				base_y
			)

			found_position = true
