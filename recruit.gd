extends Area2D


func _on_body_entered(body: Node2D) -> void:
	if body.name == "busik":
		get_parent().add_recruit()
		queue_free()