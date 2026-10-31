extends Control


const MAP_SIZE := 15000
const MINIMAP_SIZE := 220
const ROAD_HALF := 120


var vertical_roads: Array[int] = []
var horizontal_roads: Array[int] = []

var closed_edges: Dictionary = {}

func _ready() -> void:

	var roads = get_tree().current_scene.get_node("Roads")

	vertical_roads = roads.vertical_roads
	horizontal_roads = roads.horizontal_roads

	closed_edges = roads.closed_edges

	queue_redraw()

	set_process(true)


func _process(_delta: float) -> void:

	queue_redraw()


func is_edge_closed(
	x_index: int,
	y_index: int,
	direction: int
) -> bool:

	var key := str(x_index) + "_" + str(y_index)

	if not closed_edges.has(key):
		return false

	return closed_edges[key] == direction


func _draw() -> void:

	var scale_factor := float(MINIMAP_SIZE) / MAP_SIZE


	# =====================================================
	# ФОН
	# =====================================================

	draw_rect(
		Rect2(
			0,
			0,
			MINIMAP_SIZE,
			MINIMAP_SIZE
		),
		Color(
			0.08,
			0.08,
			0.08
		)
	)


	# =====================================================
	# ГОРИЗОНТАЛЬНЫЕ ДОРОГИ
	# =====================================================

	for y_index in range(horizontal_roads.size()):

		var y := horizontal_roads[y_index]

		for x_index in range(vertical_roads.size() - 1):

			var x1 := vertical_roads[x_index]
			var x2 := vertical_roads[x_index + 1]

			if is_edge_closed(x_index, y_index, 1):
				continue

			if is_edge_closed(x_index + 1, y_index, 3):
				continue

			var start_x := x1 * scale_factor
			var end_x := x2 * scale_factor

			var road_y := y * scale_factor

			draw_rect(
				Rect2(
					start_x,
					road_y - ROAD_HALF * scale_factor,
					end_x - start_x,
					ROAD_HALF * 2 * scale_factor
				),
				Color(
					0.30,
					0.30,
					0.30
				)
			)


	# =====================================================
	# ВЕРТИКАЛЬНЫЕ ДОРОГИ
	# =====================================================

	for x_index in range(vertical_roads.size()):

		var x := vertical_roads[x_index]

		for y_index in range(horizontal_roads.size() - 1):

			var y1 := horizontal_roads[y_index]
			var y2 := horizontal_roads[y_index + 1]

			if is_edge_closed(x_index, y_index, 2):
				continue

			if is_edge_closed(x_index, y_index + 1, 0):
				continue

			var start_y := y1 * scale_factor
			var end_y := y2 * scale_factor

			var road_x := x * scale_factor

			draw_rect(
				Rect2(
					road_x - ROAD_HALF * scale_factor,
					start_y,
					ROAD_HALF * 2 * scale_factor,
					end_y - start_y
				),
				Color(
					0.30,
					0.30,
					0.30
				)
			)


	# =====================================================
	# RECRUITS
	# =====================================================

	var people_manager = get_tree().current_scene.get_node("PeopleManager")

	for person in people_manager.people:

		if not person["is_active"]:
			continue

		var person_position: Vector2 = person["position"]

		var recruit_position = person_position * scale_factor

		draw_circle(
			recruit_position,
			3.0,
			Color(1.0, 0.75, 0.10)
		)


	# ======================================================
	# BUSIK
	# ======================================================

	var busik = get_tree().current_scene.get_node("busik")

	if busik:

		var busik_position = (
			busik.global_position
			* scale_factor
		)

		draw_circle(
			busik_position,
			5.0,
			Color(
				0.20,
				0.60,
				1.0
			)
		)


	# ======================================================
	# BASE
	# ======================================================

	var base = get_tree().current_scene.get_node("Base")

	if base:

		var base_position = (
			base.global_position
			* scale_factor
		)

		draw_circle(
			base_position,
			5.0,
			Color(
				0.20,
				0.90,
				0.30
			)
		)