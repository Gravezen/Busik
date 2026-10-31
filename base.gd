extends Area2D

var busik_nearby: CharacterBody2D = null


func _on_body_entered(body: Node2D) -> void:
	if body.name == "busik":
		busik_nearby = body
		body.set_garage_nearby(true)


func _on_body_exited(body: Node2D) -> void:
	if body == busik_nearby:
		busik_nearby = null
		body.set_garage_nearby(false)