extends SceneTree

const Atlas = preload("res://assets/portraits/atlas.gd")
const HEIGHTS := [[404,404,404], [395,395,395], [410,410,410], [414,414,414],
    [410,411,412], [409,409,409], [397,395,403]]
var failures := 0


func _initialize() -> void:
    run.call_deferred()


func check(ok: bool, label: String) -> void:
    if not ok:
        failures += 1
        push_error(label)


func run() -> void:
    var seen: Dictionary = {}
    for id in range(6, 13):
        var sheet := load("res://assets/cast/hero%d.png" % id) as Texture2D
        if not sheet:
            check(false, str(id))
            continue
        var cell := sheet.get_size() / 3.0
        var source := sheet.get_image()
        check(source.detect_alpha() != Image.ALPHA_NONE, "alpha %d" % id)
        var board := Node2D.new()
        root.add_child(board)
        var bottoms: Array[int] = []
        for frame in 9:
            var origin := (cell * Vector2(frame % 3, floori(frame / 3.0))).round()
            var region := Rect2(origin, Vector2(floorf(cell.x - 1), floorf(cell.y)))
            if id == 7:
                region.position.x = 401 * (frame % 3)
                region.size.x = 451 if frame == 8 else 400
            var tile := source.get_region(Rect2i(region))
            var key := "%d %s" % [id, Atlas.EXPRESSIONS[frame]]
            var face := tile.get_region(Rect2i(Vector2i(cell * 0.25), Vector2i(cell * 0.5)))
            check(face.get_used_rect().get_area() > cell.x * cell.y * 0.15, key)
            seen[hash(face.get_data())] = true
            var bottom: int = HEIGHTS[id - 6][floori(frame / 3.0)]
            bottoms.append(bottom)
            var solid := 0
            for x in tile.get_width():
                if tile.get_pixel(x, bottom - 1).a > 0.8:
                    solid += 1
            check(solid > tile.get_width() * 0.45, key + " baseline")
            var part := AtlasTexture.new()
            part.atlas = sheet
            region.size.y = bottom
            part.region = region
            part.filter_clip = true
            var sprite := Sprite2D.new()
            sprite.texture = part
            sprite.scale = Vector2.ONE * 232.0 / maxf(cell.x, cell.y)
            sprite.position = Vector2(350 + 290 * (frame % 3), 120 + 240 * floori(frame / 3.0))
            board.add_child(sprite)
        print(id, " ", sheet.get_size(), " ", bottoms)
        if DisplayServer.get_name() != "headless":
            await RenderingServer.frame_post_draw
            var path := "user://hero%d.png" % id
            check(root.get_texture().get_image().save_png(path) == OK, path)
            print(ProjectSettings.globalize_path(path))
        board.queue_free()
        await process_frame
    check(seen.size() == 63, "63 distinct faces")
    print("M18B_ART1 failures=", failures)
    quit(int(failures > 0))
