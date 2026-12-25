extends SceneTree

const Faces = preload("res://assets/portraits/atlas.gd")
const BOTTOM := [404, 401, 400, 394, 398, 400, 393]
var failures := 0


func _initialize() -> void:
    run.call_deferred()


func check(ok: bool, message: String) -> void:
    if not ok:
        failures += 1
        push_error(message)


func run() -> void:
    check(Faces.EXPRESSIONS == ["neutral", "tense", "smile", "grief", "angry",
        "resolve", "shock", "closed", "critical"], "表情顺序")
    for id in range(20, 27):
        var sheet := load("res://assets/cast/hero%d.png" % id) as Texture2D
        if sheet == null:
            check(false, "缺少图集 %d" % id)
            continue
        var source := sheet.get_image()
        check(source.detect_alpha() != Image.ALPHA_NONE, "透明通道 %d" % id)
        var cell := sheet.get_size() / 3.0
        var seen := {}
        for frame in 9:
            var tile := AtlasTexture.new()
            tile.atlas = sheet
            var row := floori(frame / 3.0)
            var origin := (cell * Vector2(frame % 3, row)).round()
            tile.region = Rect2(origin, Vector2(cell.x - 1, BOTTOM[id - 20]))
            tile.filter_clip = true
            var part := source.get_region(Rect2i(tile.region))
            var bounds := part.get_used_rect()
            var tag := "%d %s" % [id, Faces.EXPRESSIONS[frame]]
            check(bounds.size.y > cell.y * 0.8 and bounds.size.x > cell.x * 0.65, tag)
            check(bounds.end.y == part.get_height(), tag + " 底部留白")
            seen[hash(part.get_data())] = true
            var sprite := Sprite2D.new()
            sprite.texture = tile
            sprite.scale = Vector2.ONE * (220.0 / cell.x)
            sprite.position = Vector2(400 + 240 * (frame % 3), 120 + 240 * row)
            root.add_child(sprite)
        check(seen.size() == 9, "重复表情 %d" % id)
        if DisplayServer.get_name() != "headless":
            await RenderingServer.frame_post_draw
            var path := "user://art3-hero%d.png" % id
            check(root.get_texture().get_image().save_png(path) == OK, path)
            print(ProjectSettings.globalize_path(path))
        for child in root.get_children():
            if child is Sprite2D:
                child.free()
    print("M18-B art3 failures: ", failures)
    quit(int(failures > 0))
