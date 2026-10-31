extends Node

const CITY_ATLAS_1 = preload("res://assets/buildings/CityAtlas_1.png")
const CITY_ATLAS_2 = preload("res://assets/buildings/CityAtlas_2.png")


func create_atlas_texture(
	atlas: Texture2D,
	x: int,
	y: int,
	width: int,
	height: int
) -> AtlasTexture:
	var result := AtlasTexture.new()
	result.atlas = atlas
	result.region = Rect2(x, y, width, height)
	return result


func get_city_buildings() -> Array[AtlasTexture]:
	var buildings: Array[AtlasTexture] = []

	# --------------------------------------------------
	# CITY ATLAS 1 — 18 ЗДАНИЙ
	# --------------------------------------------------

	var atlas_1_regions := [
		Rect2i(362, 18, 247, 185),
		Rect2i(859, 20, 237, 186),
		Rect2i(1364, 33, 156, 166),
		Rect2i(24, 43, 316, 152),
		Rect2i(1115, 47, 222, 155),
		Rect2i(625, 48, 212, 143),
		Rect2i(566, 207, 241, 161),
		Rect2i(22, 209, 309, 153),
		Rect2i(1075, 218, 267, 149),
		Rect2i(835, 219, 210, 156),
		Rect2i(359, 222, 184, 130),
		Rect2i(1368, 229, 153, 133),
		Rect2i(353, 361, 127, 184),
		Rect2i(17, 368, 321, 168),
		Rect2i(498, 368, 345, 173),
		Rect2i(1358, 378, 161, 169),
		Rect2i(868, 389, 201, 156),
		Rect2i(1085, 403, 254, 122)
	]

	for region in atlas_1_regions:
		buildings.append(
			create_atlas_texture(
				CITY_ATLAS_1,
				region.position.x,
				region.position.y,
				region.size.x,
				region.size.y
			)
		)

	# --------------------------------------------------
	# CITY ATLAS 2 — 21 ЗДАНИЕ
	# --------------------------------------------------

	var atlas_2_regions := [
		Rect2i(1425, 31, 92, 199),
		Rect2i(1047, 38, 126, 181),
		Rect2i(603, 40, 191, 179),
		Rect2i(354, 41, 211, 171),
		Rect2i(1198, 44, 194, 176),
		Rect2i(824, 51, 197, 163),
		Rect2i(23, 56, 306, 142),
		Rect2i(544, 230, 209, 136),
		Rect2i(13, 235, 322, 131),
		Rect2i(356, 235, 155, 131),
		Rect2i(1141, 236, 224, 132),
		Rect2i(962, 238, 162, 137),
		Rect2i(775, 240, 165, 130),
		Rect2i(1404, 244, 121, 120),
		Rect2i(459, 382, 180, 142),
		Rect2i(246, 383, 194, 129),
		Rect2i(12, 386, 201, 126),
		Rect2i(1170, 386, 188, 138),
		Rect2i(1387, 386, 133, 130),
		Rect2i(667, 388, 146, 132),
		Rect2i(842, 394, 299, 131)
	]

	for region in atlas_2_regions:
		buildings.append(
			create_atlas_texture(
				CITY_ATLAS_2,
				region.position.x,
				region.position.y,
				region.size.x,
				region.size.y
			)
		)

	return buildings

func get_base_building() -> AtlasTexture:
	return create_atlas_texture(
		CITY_ATLAS_1,
		641,
		569,
		442,
		261
	)

func _ready() -> void:
	var base_building := get_base_building()

	get_parent().get_node("BuildingPreview").texture = base_building
	get_parent().get_node("BuildingPreview").position = Vector2.ZERO