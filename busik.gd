extends CharacterBody2D


var speed := 1000.0
var capacity := 5

func _physics_process(_delta: float) -> void:
	var direction := Vector2(
		Input.get_axis("move_left", "move_right"),
		Input.get_axis("move_up", "move_down")
	).normalized()

	velocity = direction * speed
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
