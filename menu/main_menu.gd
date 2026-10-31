extends Control

@onready var menu_music: AudioStreamPlayer = $MenuMusic
@onready var main_buttons: VBoxContainer = $MainButtons
@onready var difficulty_page: Control = $DifficultyPage

@onready var single_player_button: Button = $MainButtons/SinglePlayerButton
@onready var multiplayer_button: Button = $MainButtons/MultiplayerButton
@onready var settings_button: Button = $MainButtons/SettingsButton
@onready var exit_button: Button = $MainButtons/ExitButton

@onready var new_game_button: Button = $MainButtons/NewGameButton
@onready var load_game_button: Button = $MainButtons/LoadGameButton
@onready var main_back_button: Button = $MainButtons/BackButton

@onready var difficulty_back_button: Button = $DifficultyPage/BackButton
@onready var difficulty_1_button: Button = $DifficultyPage/CardsContainer/Difficulty1Card/CardContent/SelectButton
@onready var difficulty_2_button: Button = $DifficultyPage/CardsContainer/Difficulty2Card/CardContent/SelectButton
@onready var difficulty_3_button: Button = $DifficultyPage/CardsContainer/Difficulty3Card/CardContent/SelectButton

@onready var backgrounds: Array[TextureRect] = [
	$Background/Background1,
	$Background/Background2,
	$Background/Background3
]

@onready var vignette: ColorRect = $Background/Vignette

var current_background_index: int = 0
var background_transition_running: bool = false

const MUSIC_VOLUME_DB: float = -8.0
const SILENT_VOLUME_DB: float = -40.0
const FADE_IN_TIME: float = 3.0
const FADE_OUT_TIME: float = 3.0
const MUSIC_DURATION: float = 118.9
const BACKGROUND_INTERVAL: float = 10.0
const FADE_DURATION: float = 2.0

# Укажи здесь путь к своей игровой сцене.
const MAP_SCENE_PATH: String = "res://map.tscn"



var music_tween: Tween
var music_cycle_running: bool = true
var selected_difficulty: int = 0


func _ready() -> void:

	menu_music.volume_db = SILENT_VOLUME_DB
	menu_music.play()

	single_player_button.pressed.connect(_show_single_player_menu)
	multiplayer_button.pressed.connect(_on_unavailable_button)
	settings_button.pressed.connect(_on_unavailable_button)
	exit_button.pressed.connect(_on_exit_pressed)

	new_game_button.pressed.connect(_on_new_game_pressed)
	load_game_button.pressed.connect(_on_load_game_pressed)
	main_back_button.pressed.connect(_show_main_menu)

	difficulty_back_button.pressed.connect(_show_single_player_menu)

	difficulty_1_button.pressed.connect(_select_difficulty.bind(1))
	difficulty_2_button.pressed.connect(_select_difficulty.bind(2))
	difficulty_3_button.pressed.connect(_select_difficulty.bind(3))

	_show_main_menu()
	_run_music_cycle()

	for button in main_buttons.get_children():
		if button is Button:
			setup_button_hover(button)

	for button in difficulty_page.find_children("*", "Button", true, false):
		setup_button_hover(button)
	
	_start_background_animation()

func _show_main_menu() -> void:
	$GameTitle.show()
	main_buttons.show()
	difficulty_page.hide()

	single_player_button.show()
	multiplayer_button.show()
	settings_button.show()
	exit_button.show()

	new_game_button.hide()
	load_game_button.hide()
	main_back_button.hide()


func _show_single_player_menu() -> void:
	main_buttons.show()
	difficulty_page.hide()

	single_player_button.hide()
	multiplayer_button.hide()
	settings_button.hide()
	exit_button.hide()

	new_game_button.show()
	load_game_button.show()
	main_back_button.show()


func _on_new_game_pressed() -> void:
	$GameTitle.hide()
	main_buttons.hide()
	difficulty_page.show()


func _on_load_game_pressed() -> void:
	$GameTitle.hide()
	print("Загрузка сохранений будет добавлена позже.")


func _on_unavailable_button() -> void:
	pass


func _on_exit_pressed() -> void:
	get_tree().quit()


func _select_difficulty(difficulty: int) -> void:
	selected_difficulty = difficulty
	print("Выбрана сложность: ", selected_difficulty)

	await fade_out_music()

	var error := get_tree().change_scene_to_file(MAP_SCENE_PATH)

	if error != OK:
		push_error("Не удалось открыть игровую сцену. Проверь MAP_SCENE_PATH.")


func _run_music_cycle() -> void:
	while music_cycle_running:
		_kill_music_tween()

		music_tween = create_tween()
		music_tween.tween_property(
			menu_music,
			"volume_db",
			MUSIC_VOLUME_DB,
			FADE_IN_TIME
		).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

		await music_tween.finished

		var play_time: float = maxf(
			0.0,
			MUSIC_DURATION - FADE_IN_TIME - FADE_OUT_TIME
		)
		await get_tree().create_timer(play_time).timeout

		if not music_cycle_running:
			break

		_kill_music_tween()
		music_tween = create_tween()
		music_tween.tween_property(
			menu_music,
			"volume_db",
			SILENT_VOLUME_DB,
			FADE_OUT_TIME
		).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)

		await music_tween.finished

		if not music_cycle_running:
			break

		menu_music.stop()
		menu_music.play()


func _kill_music_tween() -> void:
	if music_tween and music_tween.is_running():
		music_tween.kill()


func fade_out_music() -> void:
	music_cycle_running = false
	_kill_music_tween()

	music_tween = create_tween()
	music_tween.tween_property(
		menu_music,
		"volume_db",
		SILENT_VOLUME_DB,
		FADE_OUT_TIME
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)

	await music_tween.finished
	menu_music.stop()

func setup_button_hover(button: Button) -> void:
	button.pivot_offset = button.size / 2.0
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	button.mouse_entered.connect(_on_button_mouse_entered.bind(button))
	button.mouse_exited.connect(_on_button_mouse_exited.bind(button))


func _on_button_mouse_entered(button: Button) -> void:
	var tween := create_tween()
	tween.set_trans(Tween.TRANS_SINE)
	tween.set_ease(Tween.EASE_OUT)
	tween.tween_property(button, "scale", Vector2(1.035, 1.035), 0.12)


func _on_button_mouse_exited(button: Button) -> void:
	var tween := create_tween()
	tween.set_trans(Tween.TRANS_SINE)
	tween.set_ease(Tween.EASE_OUT)
	tween.tween_property(button, "scale", Vector2.ONE, 0.12)

func _start_background_animation() -> void:
	await get_tree().process_frame

	for i in range(backgrounds.size()):
		var background: TextureRect = backgrounds[i]

		background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		background.mouse_filter = Control.MOUSE_FILTER_IGNORE
		background.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		background.scale = Vector2.ONE

		if i == 0:
			background.modulate.a = 1.0
			background.show()
		else:
			background.modulate.a = 0.0
			background.hide()

	vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vignette.show()

	_background_rotation_loop()


func _background_rotation_loop() -> void:
	while is_inside_tree():
		await get_tree().create_timer(BACKGROUND_INTERVAL).timeout

		if not is_inside_tree():
			return

		await _show_next_background()


func _show_next_background() -> void:
	if background_transition_running:
		return

	background_transition_running = true

	var old_background: TextureRect = backgrounds[current_background_index]

	current_background_index = (
		current_background_index + 1
	) % backgrounds.size()

	var new_background: TextureRect = backgrounds[current_background_index]

	new_background.modulate.a = 0.0
	new_background.scale = Vector2.ONE
	new_background.show()

	var tween := create_tween()
	tween.set_parallel(true)
	tween.set_trans(Tween.TRANS_SINE)
	tween.set_ease(Tween.EASE_IN_OUT)

	tween.tween_property(
		old_background,
		"modulate:a",
		0.0,
		FADE_DURATION
	)

	tween.tween_property(
		new_background,
		"modulate:a",
		1.0,
		FADE_DURATION
	)

	await tween.finished

	old_background.hide()
	background_transition_running = false