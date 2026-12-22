extends Node2D


const BuildingAtlasScript = preload(
	"res://assets/buildings/building_atlas.gd"
)

const MIN_SCALE := 1.3
const MAX_SCALE := 1.5

const MIN_BUILDING_GAP := 1.0
const MAX_BUILDING_GAP := 30.0

const MAX_ROW_SEARCH_NODES := 400
const MAX_VERTICAL_SEARCH_NODES := 300
const MAX_ROW_LAYOUT_CANDIDATES := 20

const MAX_BUILDINGS_IN_ROW := 15
const MAX_BLOCK_ATTEMPTS := 5

const EPSILON := 0.5
const GAP_VARIATIONS_PER_LAYOUT := 4

const BASE_BUILDING_WIDTH := 442.0 * 1.5
const BASE_BUILDING_HEIGHT := 261.0 * 1.5
const BASE_GARAGE_OFFSET := 70.0

var roads: Node2D
var building_atlas

var rng := RandomNumberGenerator.new()

var buildings: Array[AtlasTexture] = []

var row_search_nodes := 0
var vertical_search_nodes := 0

var best_placements: Array[Dictionary] = []
var best_building_count := 0
var best_filled_zones := 0
var total_zones := 0

var best_partial_placements: Array[Dictionary] = []
var best_partial_count := 0
var best_partial_height := 0.0


func _ready() -> void:
	roads = get_parent().get_node("Roads")
	building_atlas = BuildingAtlasScript.new()
	rng.randomize()
	buildings = get_building_catalog()


func get_building_catalog() -> Array[AtlasTexture]:
	return building_atlas.get_city_buildings()


func clear_buildings() -> void:
	for child in get_children():
		remove_child(child)
		child.free()


# ==========================================================
# ПОЛУЧЕНИЕ ОБЫЧНЫХ КВАРТАЛОВ
# ==========================================================

func get_block_rects() -> Array[Rect2]:
	var blocks: Array[Rect2] = []

	for x_index in range(roads.vertical_roads.size() - 1):
		for y_index in range(roads.horizontal_roads.size() - 1):
			var x1: float = roads.vertical_roads[x_index]
			var x2: float = roads.vertical_roads[x_index + 1]

			var y1: float = roads.horizontal_roads[y_index]
			var y2: float = roads.horizontal_roads[y_index + 1]

			var block_rect := Rect2(
				Vector2(x1 + 190.0, y1 + 190.0),
				Vector2(
					x2 - x1 - 380.0,
					y2 - y1 - 380.0
				)
			)

			if block_rect.size.x > 0.0 and block_rect.size.y > 0.0:
				blocks.append(block_rect)

	return blocks


# ==========================================================
# ПОЛУЧЕНИЕ ЗАКРЫТЫХ УЧАСТКОВ
# ==========================================================

func get_closed_area_rects() -> Array[Rect2]:
	var areas: Array[Rect2] = []

	for y_index in range(roads.horizontal_roads.size()):
		var y: float = roads.horizontal_roads[y_index]

		for x_index in range(roads.vertical_roads.size() - 1):
			var x1: float = roads.vertical_roads[x_index]
			var x2: float = roads.vertical_roads[x_index + 1]

			var closed_left: bool = roads.is_edge_closed(
				x_index,
				y_index,
				1
			)

			var closed_right: bool = roads.is_edge_closed(
				x_index + 1,
				y_index,
				3
			)

			if not closed_left and not closed_right:
				continue

			var area := Rect2(
				Vector2(x1 + 190.0, y - 190.0),
				Vector2(x2 - x1 - 380.0, 380.0)
			)

			if area.size.x > 0.0 and area.size.y > 0.0:
				areas.append(area)

	for x_index in range(roads.vertical_roads.size()):
		var x: float = roads.vertical_roads[x_index]

		for y_index in range(roads.horizontal_roads.size() - 1):
			var y1: float = roads.horizontal_roads[y_index]
			var y2: float = roads.horizontal_roads[y_index + 1]

			var closed_top: bool = roads.is_edge_closed(
				x_index,
				y_index,
				2
			)

			var closed_bottom: bool = roads.is_edge_closed(
				x_index,
				y_index + 1,
				0
			)

			if not closed_top and not closed_bottom:
				continue

			var area := Rect2(
				Vector2(x - 190.0, y1 + 190.0),
				Vector2(380.0, y2 - y1 - 380.0)
			)

			if area.size.x > 0.0 and area.size.y > 0.0:
				areas.append(area)

	return areas


# ==========================================================
# ПОЛУЧЕНИЕ ДОСТУПНЫХ ЗОН
# ==========================================================

func get_available_zones() -> Array[Rect2]:
	var base := get_parent().get_node("Base")

	var zones: Array[Rect2] = []
	zones.append_array(get_block_rects())
	zones.append_array(get_closed_area_rects())

	var available: Array[Rect2] = []

	var base_rect := Rect2(
		Vector2(
			base.position.x - 331.5,
			base.position.y - 321.5
		),
		Vector2(663.0, 391.5)
	)

	for zone in zones:
		if not zone.intersects(base_rect):
			available.append(zone)
			continue

		var intersection := zone.intersection(base_rect)

		# Участок сверху.
		var top_height: float = intersection.position.y - zone.position.y

		if top_height > EPSILON:
			available.append(Rect2(
				zone.position,
				Vector2(zone.size.x, top_height)
			))

		# Участок снизу.
		var bottom_y: float = intersection.end.y
		var bottom_height: float = zone.end.y - bottom_y

		if bottom_height > EPSILON:
			available.append(Rect2(
				Vector2(zone.position.x, bottom_y),
				Vector2(zone.size.x, bottom_height)
			))

		# Участок слева.
		var left_width: float = intersection.position.x - zone.position.x

		if left_width > EPSILON:
			available.append(Rect2(
				Vector2(zone.position.x, intersection.position.y),
				Vector2(left_width, intersection.size.y)
			))

		# Участок справа.
		var right_x: float = intersection.end.x
		var right_width: float = zone.end.x - right_x

		if right_width > EPSILON:
			available.append(Rect2(
				Vector2(right_x, intersection.position.y),
				Vector2(right_width, intersection.size.y)
			))

	return available


# ==========================================================
# ГЕНЕРАЦИЯ ГОРОДА
# ==========================================================

func generate_city(apply_result: bool = true) -> bool:
	if buildings.is_empty():
		push_error("Каталог зданий пуст")
		return false

	var available_zones := get_available_zones()

	total_zones = available_zones.size()

	best_placements.clear()
	best_building_count = 0
	best_filled_zones = 0

	var attempt_placements: Array[Dictionary] = []

	for zone in available_zones:
		var zone_placements := pack_block(zone)

		if not zone_placements.is_empty():
			best_filled_zones += 1
			attempt_placements.append_array(zone_placements)

	best_placements = attempt_placements
	best_building_count = best_placements.size()

	if apply_result:
		apply_best_placements()

	return best_filled_zones == total_zones


func apply_best_placements() -> void:
	create_building_sprites(best_placements)


# ==========================================================
# ЗАПОЛНЕНИЕ ОДНОЙ ЗОНЫ
# ==========================================================

func pack_block(block_rect: Rect2) -> Array[Dictionary]:
	best_partial_placements.clear()
	best_partial_count = 0
	best_partial_height = 0.0

	for attempt in range(MAX_BLOCK_ATTEMPTS):
		row_search_nodes = 0
		vertical_search_nodes = 0

		var placements: Array[Dictionary] = []

		if pack_vertical_rows(
			block_rect.position,
			block_rect.size.x,
			block_rect.size.y,
			placements,
			0.0
		):
			return placements

	return best_partial_placements.duplicate(true)


# ==========================================================
# ВЕРТИКАЛЬНОЕ РАЗМЕЩЕНИЕ РЯДОВ
# ==========================================================

func pack_vertical_rows(
	start_position: Vector2,
	block_width: float,
	remaining_height: float,
	placements: Array[Dictionary],
	filled_height: float
) -> bool:

	var current_count := placements.size()

	if (
		current_count > best_partial_count
		or (
			current_count == best_partial_count
			and filled_height > best_partial_height
		)
	):
		best_partial_count = current_count
		best_partial_height = filled_height
		best_partial_placements = placements.duplicate(true)

	if remaining_height <= EPSILON:
		return true

	if vertical_search_nodes >= MAX_VERTICAL_SEARCH_NODES:
		return false

	vertical_search_nodes += 1

	var row_candidates := get_row_layout_candidates(
		block_width,
		remaining_height
	)

	for row_buildings in row_candidates:
		if row_buildings.is_empty():
			continue

		var row_height := 0.0

		for data in row_buildings:
			var texture: AtlasTexture = data["texture"]
			var scale_value: float = data["scale"]

			var building_height := (
				texture.get_size().y * scale_value
			)

			row_height = maxf(
				row_height,
				building_height
			)

		if row_height <= EPSILON:
			continue

		if row_height > remaining_height + EPSILON:
			continue

		var row_placements: Array[Dictionary] = []
		var current_x := start_position.x

		for data in row_buildings:
			var texture: AtlasTexture = data["texture"]
			var scale_value: float = data["scale"]
			var gap_after: float = data["gap_after"]

			var building_height := (
				texture.get_size().y * scale_value
			)

			row_placements.append({
				"texture": texture,
				"position": Vector2(
					current_x,
					start_position.y + row_height - building_height
				),
				"scale": Vector2.ONE * scale_value
			})

			current_x += (
				texture.get_size().x * scale_value
				+ gap_after
			)

		var next_placements := placements.duplicate()
		next_placements.append_array(row_placements)

		var height_left := remaining_height - row_height

		if pack_vertical_rows(
			start_position + Vector2(0.0, row_height),
			block_width,
			height_left,
			next_placements,
			filled_height + row_height
		):
			placements.clear()
			placements.append_array(next_placements)
			return true

	return false

# ==========================================================
# ВАРИАНТЫ ГОРИЗОНТАЛЬНОГО РЯДА
# ==========================================================

func get_row_layout_candidates(
	row_width: float,
	remaining_height: float
) -> Array[Array]:
	var result: Array[Array] = []
	var selected: Array[Dictionary] = []

	search_row_buildings(
		row_width,
		remaining_height,
		0.0,
		0.0,
		selected,
		result
	)

	return result


# ==========================================================
# РЕКУРСИВНЫЙ ПОИСК ЗДАНИЙ
# ==========================================================

func search_row_buildings(
	target_width: float,
	remaining_height: float,
	current_width: float,
	current_height: float,
	selected: Array[Dictionary],
	results: Array[Array]
) -> void:
	if row_search_nodes >= MAX_ROW_SEARCH_NODES:
		return

	if results.size() >= MAX_ROW_LAYOUT_CANDIDATES:
		return

	row_search_nodes += 1

	var building_count := selected.size()

	if building_count > 0:
		var gap_count := building_count - 1
		var remaining_width := target_width - current_width

		var min_gap_total := gap_count * MIN_BUILDING_GAP
		var max_gap_total := gap_count * MAX_BUILDING_GAP

		if (
			remaining_width >= min_gap_total - EPSILON
			and remaining_width <= max_gap_total + EPSILON
		):
			for gap_attempt in range(GAP_VARIATIONS_PER_LAYOUT):
				if results.size() >= MAX_ROW_LAYOUT_CANDIDATES:
					return

				var gaps := create_gap_variation(
					gap_count,
					remaining_width
				)

				if gaps.is_empty() and gap_count > 0:
					continue

				var layout: Array[Dictionary] = []

				for i in range(selected.size()):
					var data: Dictionary = selected[i]
					var gap_after := 0.0

					if i < gaps.size():
						gap_after = gaps[i]

					layout.append({
						"texture": data["texture"],
						"scale": data["scale"],
						"gap_after": gap_after
					})

				results.append(layout)

	if selected.size() >= MAX_BUILDINGS_IN_ROW:
		return

	var candidates: Array[Dictionary] = []

	for texture in buildings:
		var texture_size := texture.get_size()

		if texture_size.x <= 0.0 or texture_size.y <= 0.0:
			continue

		var maximum_scale := minf(
			MAX_SCALE,
			remaining_height / texture_size.y
		)

		if maximum_scale < MIN_SCALE:
			continue

		var scale_value := rng.randf_range(
			MIN_SCALE,
			maximum_scale
		)

		var building_width := texture_size.x * scale_value

		if building_width + MIN_BUILDING_GAP > target_width:
			continue

		candidates.append({
			"texture": texture,
			"scale": scale_value
		})

	candidates.shuffle()

	for candidate in candidates:
		if row_search_nodes >= MAX_ROW_SEARCH_NODES:
			return

		if results.size() >= MAX_ROW_LAYOUT_CANDIDATES:
			return

		var texture: AtlasTexture = candidate["texture"]
		var scale_value: float = candidate["scale"]

		if selected.size() >= 2:
			var previous: Dictionary = selected[selected.size() - 1]
			var before_previous: Dictionary = selected[selected.size() - 2]

			if (
				previous["texture"] == texture
				and before_previous["texture"] == texture
			):
				continue

		var building_width := (
			texture.get_size().x * scale_value
		)

		var building_height := (
			texture.get_size().y * scale_value
		)

		var next_width := current_width + building_width
		var next_height := maxf(
			current_height,
			building_height
		)

		var next_count := selected.size() + 1
		var next_gap_count := next_count - 1

		var next_min_width := (
			next_width
			+ next_gap_count * MIN_BUILDING_GAP
		)

		if next_min_width > target_width + EPSILON:
			continue

		if next_height > remaining_height + EPSILON:
			continue

		selected.append({
			"texture": texture,
			"scale": scale_value
		})

		search_row_buildings(
			target_width,
			remaining_height,
			next_width,
			next_height,
			selected,
			results
		)

		selected.pop_back()


# ==========================================================
# СОЗДАНИЕ ПРОМЕЖУТКОВ
# ==========================================================

func create_gap_variation(
	gap_count: int,
	total_gap: float
) -> Array[float]:
	var gaps: Array[float] = []

	if gap_count == 0:
		return gaps

	var min_total := gap_count * MIN_BUILDING_GAP
	var max_total := gap_count * MAX_BUILDING_GAP

	if total_gap < min_total - EPSILON:
		return []

	if total_gap > max_total + EPSILON:
		return []

	for i in range(gap_count):
		gaps.append(MIN_BUILDING_GAP)

	var extra := total_gap - min_total

	var indices: Array[int] = []

	for i in range(gap_count):
		indices.append(i)

	indices.shuffle()

	for index in indices:
		if extra <= EPSILON:
			break

		var available := MAX_BUILDING_GAP - MIN_BUILDING_GAP

		var addition := rng.randf_range(
			0.0,
			minf(available, extra)
		)

		gaps[index] += addition
		extra -= addition

	if extra > 0.001:
		for i in range(gaps.size()):
			var available := MAX_BUILDING_GAP - gaps[i]
			var addition := minf(available, extra)

			gaps[i] += addition
			extra -= addition

			if extra <= 0.001:
				break

	if extra > 0.01:
		return []

	return gaps


# ==========================================================
# СОЗДАНИЕ СПРАЙТОВ
# ==========================================================

func create_building_sprites(
	placements: Array[Dictionary]
) -> void:
	clear_buildings()

	for data in placements:
		var sprite := Sprite2D.new()

		sprite.texture = data["texture"]
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		sprite.centered = false

		sprite.position = data["position"]
		sprite.scale = data["scale"]

		add_child(sprite)
