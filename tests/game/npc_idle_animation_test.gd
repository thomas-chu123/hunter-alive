extends SceneTree

const NPC_TILESET := preload("res://assets/npc/npc_tileset.tres")
const NpcTileMap := preload("res://scripts/scene/npc_tile_map.gd")
const STANDING_ATLAS := preload("res://assets/npc/villagers.png")
const FRAME_COUNT := 3

var failures := 0


func _initialize() -> void:
	run_checks.call_deferred()


func check(condition: bool, description: String) -> void:
	if not condition:
		failures += 1
	print("%s %s" % ["PASS" if condition else "FAIL", description])


func run_checks() -> void:
	var layer := NpcTileMap.new()
	layer.tile_set = NPC_TILESET
	root.add_child(layer)
	var atlas := NPC_TILESET.get_source(0) as TileSetAtlasSource
	var sheet := atlas.texture.get_image()
	var standing := STANDING_ATLAS.get_image()
	check(atlas.get_tiles_count() == 15 and atlas.texture_region_size == Vector2i(320, 320)
		and sheet.get_size() == Vector2i(1600, 2880), "one 3-frame animation for each of the 15 NPC tiles")
	var frame_regions := {}
	for index in atlas.get_tiles_count():
		var coords := atlas.get_tile_id(index)
		var tile := atlas.get_tile_data(coords, 0)
		var cue: String = tile.get_custom_data("dialogue_cue")
		var original_region := Rect2i(coords * atlas.texture_region_size, atlas.texture_region_size)
		var original := standing.get_region(original_region)
		var base_height := original.get_used_rect().size.y
		var frames: Array[PackedByteArray] = []
		var frames_align := true
		var regions_are_unique := true
		var sprite_top := INF
		var frame_count := atlas.get_tile_animation_frames_count(coords)
		for step in frame_count:
			var region := atlas.get_tile_texture_region(coords, step)
			var frame := sheet.get_region(region)
			var bounds := frame.get_used_rect()
			sprite_top = minf(sprite_top, bounds.position.y - region.size.y / 2.0 - tile.texture_origin.y)
			frames_align = frames_align and bounds.has_area() and bounds.end.y == region.size.y
			frames_align = frames_align and absf(bounds.size.y - base_height) <= base_height * 0.10
			regions_are_unique = regions_are_unique and not frame_regions.has(region)
			frame_regions[region] = true
			var pixels := frame.get_data()
			if not frames.has(pixels):
				frames.append(pixels)
		check(frame_count == FRAME_COUNT and frames.size() == FRAME_COUNT and regions_are_unique
			and frames[0] == original.get_data() and frames_align,
			"%s keeps the original pose and adds two distinct anchored poses" % cue)
		var pause := atlas.get_tile_animation_frame_duration(coords, 0)
		var gesture := atlas.get_tile_animation_total_duration(coords) - pause
		check(atlas.get_tile_animation_mode(coords) == TileSetAtlasSource.TILE_ANIMATION_MODE_RANDOM_START_TIMES
			and pause > gesture and gesture > 0.0, "%s pauses between staggered idle gestures" % cue)
		var name_bottom := layer._nameplate_baseline(tile) + layer.name_font.get_descent(NpcTileMap.NAME_FONT_SIZE)
		name_bottom += NpcTileMap.NAME_OUTLINE_SIZE
		check(is_equal_approx(sprite_top - name_bottom, NpcTileMap.NAME_GAP),
			"%s name stays above every idle frame" % cue)
	layer.free()
	print("NPC idle animation checks finished with %d failures" % failures)
	quit(1 if failures else 0)
