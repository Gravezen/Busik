extends CharacterBody2D

@onready var animation_player: AnimationPlayer = $AnimationPlayer

var speed := 200.0
var last_vertical_direction := "front"

# задаём оси движения (Vector2 - показывает что движение по 2-ум осям)
func _physics_process(_delta: float) -> void:
	var direction := Vector2(
		Input.get_axis("move_left", "move_right"),
		Input.get_axis("move_up", "move_down")
	).normalized()

	velocity = direction * speed
	move_and_slide()

	if Input.is_action_pressed("move_down"):
		last_vertical_direction = "front"
		if animation_player.current_animation != "Front_Walk":
			animation_player.play("Front_Walk")
	

	elif Input.is_action_pressed("move_up"):
		last_vertical_direction = "back"		
		if animation_player.current_animation != "Back_Walk":
			animation_player.play("Back_Walk")
	
	elif Input.is_action_pressed("move_left"):
		last_vertical_direction = "left"		
		if animation_player.current_animation != "Left_Walk":
			animation_player.play("Left_Walk")

	elif Input.is_action_pressed("move_right"):
		last_vertical_direction = "right"		
		if animation_player.current_animation != "Right_Walk":
			animation_player.play("Right_Walk")

	else:
		if last_vertical_direction == "front":
			if animation_player.current_animation != "Front_Init":
				animation_player.play("Front_Init")
		elif last_vertical_direction == "left":
			if animation_player.current_animation != "Left_Init":
				animation_player.play("Left_Init")
		elif last_vertical_direction == "right":
			if animation_player.current_animation != "Right_Init":
				animation_player.play("Right_Init")
		else:
			if animation_player.current_animation != "Back_Init":
				animation_player.play("Back_Init")
