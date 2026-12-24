extends SceneTree

const Board = preload("res://battle/map/board.gd")
const Art = preload("res://assets/pixel_art.gd")


class Reference extends "res://battle/map/board.gd":
    # 仅替换格线绘制，其他画布与正式棋盘保持一致。
    func _draw_grid(canvas: Node2D, rows: Array) -> void:
        for y in rows.size():
            for x in rows[y].length():
                canvas.draw_rect(Rect2(x*32, y*32, 32, 32), Color("#101b2b19"), false, -1)


func _initialize() -> void:
    compare.call_deferred()


func compare() -> void:
    var old := Reference.new()
    var current := Board.new()
    for board: Board in [old, current]:
        root.add_child(board)
        board.set_art(Art.new())
    for dims: Vector2i in [Vector2i(36,30), Vector2i(15,12), Vector2i(17,13), Vector2i(36,30)]:
        var rows: Array[String] = []
        for y in dims.y:
            rows.append(".".repeat(dims.x))
        var view := {
            "rows": rows, "units": [], "selected": {}, "target": {}, "reduced": true,
            "hover_cell": Vector2i(2,3), "moves": [Vector2i(2,3)], "danger": [],
            "attacks": [], "path": [Vector2i(2,2), Vector2i(2,3)],
        }
        var pixels := minf(810.0/dims.x, 648.0/dims.y)
        for board: Board in [old, current]:
            board.scale = Vector2.ONE * pixels / 32.0
            board.position = Vector2(437,360) - Vector2(dims) * pixels * 0.5
            board.refresh(view)
        if DisplayServer.get_name() == "headless":
            # 无渲染设备时核对每格四条有向边和尺寸切换后的缓存。
            await process_frame
            var expected_grid := PackedVector2Array()
            var corners := [Vector2.ZERO, Vector2(32,0), Vector2(32,32), Vector2(0,32), Vector2.ZERO]
            for y in dims.y:
                for x in dims.x:
                    var origin := Vector2(x*32,y*32)
                    for side in 4:
                        expected_grid.append(origin + corners[side])
                        expected_grid.append(origin + corners[side+1])
            if current._grid != expected_grid:
                push_error("Grid geometry mismatch %s" % dims)
                quit(1)
                return
            continue
        current.hide()
        old.show()
        await RenderingServer.frame_post_draw
        var image := root.get_texture().get_image()
        if image.is_empty() or image.get_pixel(image.get_width() >> 2, image.get_height() >> 1) == image.get_pixel(0, 0):
            push_error("Missing reference terrain")
            quit(1)
            return
        var expected := image.get_data()
        old.hide()
        current.show()
        await RenderingServer.frame_post_draw
        var actual := root.get_texture().get_image().get_data()
        if actual != expected:
            var differences := 0
            for i in actual.size():
                if actual[i] != expected[i]:
                    differences += 1
                    if differences < 4:
                        print(i, " ", expected[i], " ", actual[i])
            push_error("Grid mismatch %s bytes=%d" % [dims, differences])
            quit(1)
            return
    print("GRID_OK ", DisplayServer.get_name(), " ", root.size)
    quit(0)
