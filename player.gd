extends CharacterBody2D

var speed := 200.0

# задаём оси движения (Vector2 - показывает что движение по 2-ум осям)
func _physics_process(_delta: float) -> void:
	var direction := Vector2(
		Input.get_axis("move_left", "move_right"),
		Input.get_axis("move_up", "move_down")
	).normalized()

	velocity = direction * speed
	move_and_slide()
