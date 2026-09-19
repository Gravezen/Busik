extends AnimatableBody2D

var is_open := false
@onready var animation_player: AnimationPlayer = get_parent().get_node("AnimationPlayer")
var player_near := false

func _process(_delta: float) -> void:
	if Input.is_action_just_pressed("interact") and player_near:
		is_open = !is_open

		if is_open:
			animation_player.play("open")
		else:
			animation_player.play("close")

func _on_area_2d_body_entered(body: Node2D) -> void:
	if body.name == "Recruter":
		player_near = true


func _on_area_2d_body_exited(body: Node2D) -> void:
	if body.name == "Recruter":
		player_near = false