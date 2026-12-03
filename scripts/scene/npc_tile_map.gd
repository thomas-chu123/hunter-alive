@tool
extends TileMapLayer

const TALK_RADIUS := 48.0
const NAME_FONT := preload("res://assets/ui/fonts/game_font.tres")
# The NPC layer renders at 0.25 scale, so these produce 14 px text
# with a 4 px outline and a 3 px gap in world coordinates.
const NAME_FONT_SIZE := 56
const NAME_OUTLINE_SIZE := 16
const NAME_GAP := 12.0
const DEFAULT_NAMEPLATE_HEIGHT := 320

var name_font: FontVariation


func _ready() -> void:
	name_font = FontVariation.new()
	name_font.base_font = NAME_FONT
	var weight_axis := TextServerManager.get_primary_interface().name_to_tag("wght")
	name_font.variation_opentype = {weight_axis: 600}
	changed.connect(queue_redraw)
	queue_redraw()


func _draw() -> void:
	if name_font == null:
		return
	for cell in get_used_cells():
		var tile := get_cell_tile_data(cell)
		if tile == null:
			continue
		var cue: String = tile.get_custom_data("dialogue_cue")
		if cue.is_empty():
			continue
		var npc_name := nameplate_name(tile)
		var width := name_font.get_string_size(npc_name, HORIZONTAL_ALIGNMENT_LEFT, -1, NAME_FONT_SIZE).x
		var at := map_to_local(cell) + Vector2(-width / 2.0, _nameplate_baseline(tile))
		draw_string_outline(name_font, at, npc_name, HORIZONTAL_ALIGNMENT_LEFT, -1,
			NAME_FONT_SIZE, NAME_OUTLINE_SIZE, Color("#241a14"))
		draw_string(name_font, at, npc_name, HORIZONTAL_ALIGNMENT_LEFT, -1, NAME_FONT_SIZE, Color("#fff1cd"))


func display_name(tile: TileData) -> String:
	return tr("NPC_DISPLAY_" + str(tile.get_custom_data("dialogue_cue")).to_upper())


func nameplate_name(tile: TileData) -> String:
	if Engine.is_editor_hint():
		return str(tile.get_custom_data("npc_name")).get_slice("｜", 0)
	return tr("NPC_NAME_" + str(tile.get_custom_data("dialogue_cue")).to_upper(), &"dialogue")


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED:
		queue_redraw()


func _nameplate_baseline(tile: TileData) -> float:
	# Height is measured from the feet to the highest visible pixel across the idle cycle.
	var height: int = tile.get_custom_data("nameplate_height")
	if height <= 0:
		height = DEFAULT_NAMEPLATE_HEIGHT
	return -height - NAME_GAP - NAME_OUTLINE_SIZE - name_font.get_descent(NAME_FONT_SIZE)


func nearest_to(world_position: Vector2, radius: float = TALK_RADIUS) -> TileData:
	if tile_set == null:
		return null
	var local_position := to_local(world_position)
	var center := local_to_map(local_position)
	var layer_transform := global_transform
	var world_tile_size := Vector2(tile_set.tile_size) * layer_transform.get_scale().abs()
	var search_cells := Vector2i((Vector2.ONE * radius / world_tile_size).ceil())
	var nearest: TileData
	var best_distance := radius * radius
	for y in range(center.y - search_cells.y, center.y + search_cells.y + 1):
		for x in range(center.x - search_cells.x, center.x + search_cells.x + 1):
			var cell := Vector2i(x, y)
			var distance := world_position.distance_squared_to(layer_transform * map_to_local(cell))
			if distance >= best_distance:
				continue
			var tile := get_cell_tile_data(cell)
			if tile != null and tile.get_custom_data("dialogue_cue") != "":
				nearest = tile
				best_distance = distance
	return nearest
