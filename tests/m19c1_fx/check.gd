extends SceneTree

# --path game --script ../tests/m19c1_fx/check.gd
# 实窗额外检查像素并保存预览，第一排轻落地，第二排斧暴击。
const FX = preload("res://battle/duel/rig19/landing_fx.gd")
const Hero = preload("res://assets/rig19/hero4/edge_frames160.gd")
const AGES := [0.0, 0.075, 0.16, 0.24]
var board := Node2D.new()
var frames := 0
var preview := false
var failed := false


func _initialize() -> void:
    root.add_child(board)
    board.draw.connect(paint)
    run.call_deferred()


func paint() -> void:
    frames += 1
    if preview:
        var cell: Array = Hero.FRAMES[0]
        const PAGE = preload("res://assets/rig19/hero4/edge160.png")
        var dims := Vector2(cell[2], cell[3])
        for row in 2:
            var y := 300 + row * 330
            board.draw_rect(Rect2(0, y - 10, 1280, 64), Color("37334e"))
            for col in 4:
                var foot := Vector2(150 + col * 320, y)
                var pos := foot + Vector2(cell[4], cell[5]) * 1.3875
                board.draw_texture_rect_region(PAGE, Rect2(pos, dims * 1.3875),
                    Rect2(Vector2(cell[0], cell[1]), dims))
                FX.draw(board, foot, 1, AGES[col], row == 1, false)
        return
    for col in 4:
        var foot := Vector2(160 + col * 320, 100)
        FX.draw(board, foot, 1, AGES[col], false, false)
        FX.draw(board, foot + Vector2(0, 120), 1, AGES[col], true, false)
        FX.draw(board, foot + Vector2(0, 240), -1, AGES[col], false, false)
        FX.draw(board, foot + Vector2(0, 360), 1, AGES[col], col % 2 == 0, true)
        FX.draw(board, foot + Vector2(0, 480), 1, [-0.01, 0.30, 0.31, 1.0][col], true, false)


func check(ok: bool, label: String) -> void:
    if not ok:
        push_error(label)
        failed = true


func run() -> void:
    await process_frame
    await process_frame
    check(frames > 0, "未执行绘制")
    if DisplayServer.get_name() != "headless":
        var image := root.get_texture().get_image()
        var blank := image.get_region(Rect2i(0, 600, 1280, 120))
        for y in [360, 480]:
            check(image.get_region(Rect2i(0, y, 1280, 120)).get_data() == blank.get_data(), "禁用或超时仍有特效")
        for i in 4:
            var light := image.get_region(Rect2i(i * 320, 0, 320, 120)).get_data()
            var heavy := image.get_region(Rect2i(i * 320, 120, 320, 120)).get_data()
            var empty := blank.get_region(Rect2i(0, 0, 320, 120)).get_data()
            check(light != empty and heavy != empty and light != heavy, "轻重反馈异常 %d" % i)
        check(image.get_region(Rect2i(320, 0, 320, 120)).get_data() !=
            image.get_region(Rect2i(320, 240, 320, 120)).get_data(), "朝向无变化")
        preview = true
        board.queue_redraw()
        await RenderingServer.frame_post_draw
        var path := OS.get_cache_dir().path_join("m19c1_fx.png")
        check(root.get_texture().get_image().save_png(path) == OK, "预览保存失败")
        print(path)
    print("m19c1_fx ", DisplayServer.get_name(), " ", "FAIL" if failed else "PASS")
    quit(1 if failed else 0)
