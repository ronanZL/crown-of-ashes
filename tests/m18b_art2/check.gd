extends SceneTree

const Faces = preload("res://assets/portraits/atlas.gd")
const HEIGHTS := [406, 407, 407, 396, 398, 408, 404]
var failures := 0


func _initialize() -> void:
    run.call_deferred()


func check(ok: bool, label: String) -> void:
    if not ok:
        failures += 1
        push_error(label)


func run() -> void:
    check(Faces.EXPRESSIONS == ["neutral", "tense", "smile", "grief", "angry",
        "resolve", "shock", "closed", "critical"], "表情顺序")
    for id in range(13, 20):
        var sheet := load("res://assets/cast/hero%d.png" % id) as Texture2D
        if sheet == null:
            check(false, "缺失立绘 %d" % id)
            continue
        var source := sheet.get_image()
        var cell := sheet.get_size() / 3.0
        var seen := {}
        for frame in range(9):
            var label := "%d %s" % [id, Faces.EXPRESSIONS[frame]]
            var origin := (cell * Vector2(frame % 3, floori(frame / 3.0))).round()
            # 闭眼格右边紧邻暴击发带和发梢，向左取透明间隙。
            if frame == 7:
                origin.x -= 12 if id == 17 else (4 if id in [16, 19] else 0)
            var part := AtlasTexture.new()
            part.atlas = sheet
            part.region = Rect2(origin, Vector2(cell.x - 1, HEIGHTS[id - 13]))
            part.filter_clip = true
            check(Rect2(Vector2.ZERO, sheet.get_size()).encloses(part.region), label)
            var tile := source.get_region(Rect2i(part.region))
            check(tile.detect_alpha() != Image.ALPHA_NONE, label + " 透明度")
            check(tile.get_used_rect().size.y > cell.y * 0.8, label + " 高度")
            var key := hash(tile.get_data())
            check(not seen.has(key), label + " 重复帧")
            seen[key] = true
            var sprite := TextureRect.new()
            sprite.texture = part
            sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
            sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
            sprite.position = Vector2(8 + frame * 141, 8 + (id - 13) % 4 * 176)
            sprite.size = Vector2(138, 168)
            root.add_child(sprite)
        if id in [16, 19]:
            if DisplayServer.get_name() != "headless":
                await RenderingServer.frame_post_draw
                var path := "user://m18b-art2-%d.png" % id
                check(root.get_texture().get_image().save_png(path) == OK, path)
                print(ProjectSettings.globalize_path(path))
            for child in root.get_children():
                child.queue_free()
            await process_frame
    print("M18B_ART2 failures=", failures)
    quit(int(failures > 0))
