
extends Control

var transition_in_progress := false
var map_music: AudioStreamPlayer2D = null
var map_music_start_volume := 0.0


@onready var garage_music: AudioStreamPlayer = $GarageMusic
@onready var door_sound: AudioStreamPlayer = $GarageDoorSound


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()

	$GaragePanel/VBoxContainer/ExitButton.pressed.connect(
		_on_exit_button_pressed
	)


func open_garage_transition() -> void:
	if transition_in_progress:
		return

	transition_in_progress = true

	var map := get_tree().current_scene
	var fade_rect := map.get_node_or_null("TransitionLayer/FadeRect")

	if fade_rect == null:
		push_warning("Не найден TransitionLayer/FadeRect")
		transition_in_progress = false
		return

	map_music = map.get_node_or_null("MapMusic") as AudioStreamPlayer2D

	if is_instance_valid(map_music):
		map_music_start_volume = map_music.volume_db

	fade_rect.visible = true
	fade_rect.color = Color.BLACK
	fade_rect.modulate.a = 0.0

	if door_sound.stream != null:
		door_sound.stop()
		door_sound.play()

	var tween := create_tween()
	tween.set_parallel(true)

	tween.tween_property(
		fade_rect,
		"modulate:a",
		1.0,
		1.0
	)

	if is_instance_valid(map_music):
		tween.tween_property(
			map_music,
			"volume_db",
			-30.0,
			1.0
		)

	await tween.finished
	get_tree().paused = true
	show()

	if garage_music.stream != null:
		garage_music.stop()
		garage_music.volume_db = 0.0
		garage_music.play()

	await fade_from_black(0.8)

	transition_in_progress = false


func _on_exit_button_pressed() -> void:
	if transition_in_progress:
		return

	transition_in_progress = true

	var map := get_tree().current_scene
	var fade_rect := map.get_node_or_null("TransitionLayer/FadeRect")

	if fade_rect == null:
		hide()
		_reset_busik_garage_state()
		transition_in_progress = false
		return

	if door_sound.stream != null:
		door_sound.stop()
		door_sound.play()

	await fade_to_black(0.8)

	hide()
	get_tree().paused = false
	garage_music.stop()

	if is_instance_valid(map_music):
		map_music.volume_db = -30.0
		map_music.play()

		var music_tween := create_tween()
		music_tween.tween_property(
			map_music,
			"volume_db",
			map_music_start_volume,
			1.0
		)

	fade_rect.modulate.a = 1.0
	_reset_busik_garage_state()

	await fade_from_black(1.0)

	transition_in_progress = false


func fade_to_black(duration: float = 1.0) -> void:
	var fade_rect := get_tree().current_scene.get_node_or_null(
		"TransitionLayer/FadeRect"
	)

	if fade_rect == null:
		return

	fade_rect.visible = true
	fade_rect.color = Color.BLACK

	var tween := create_tween()
	tween.tween_property(
		fade_rect,
		"modulate:a",
		1.0,
		duration
	)

	await tween.finished


func fade_from_black(duration: float = 0.8) -> void:
	var fade_rect := get_tree().current_scene.get_node_or_null(
		"TransitionLayer/FadeRect"
	)

	if fade_rect == null:
		return

	fade_rect.visible = true
	fade_rect.modulate.a = 1.0

	var tween := create_tween()
	tween.tween_property(
		fade_rect,
		"modulate:a",
		0.0,
		duration
	)

	await tween.finished
	fade_rect.visible = false


func find_map_music(map: Node) -> AudioStreamPlayer2D:
	var players := map.find_children(
		"*",
		"AudioStreamPlayer2D",
		true,
		false
	)

	for node in players:
		if node.name == "MapMusic":
			return node as AudioStreamPlayer2D

	return null


func _reset_busik_garage_state() -> void:
	var busik := get_tree().get_first_node_in_group("busik")

	if busik != null:
		busik.is_garage_open = false
