extends SceneTree

const Maps = preload("res://core/contracts/frontier.gd")
const Atlas = preload("res://assets/frontier/atlas.gd")
const POSES := ["idle", "idle", "walk", "walk", "walk", "walk",
    "attack", "attack", "attack", "attack", "hurt", "hurt"]
const PHASES := [0.0, 0.5, 0.0, 0.25, 0.5, 0.75, 0.0, 0.25, 0.5, 1.0, 0.0, 0.6]
var fields: Array[Texture2D] = []
var board := Node2D.new()
var page := 0
var failed := false


func check(ok: bool, context: String) -> void:
    if not ok:
        failed = true
        push_error(context)


func _initialize() -> void:
    var broken: Array = Maps.rows(2)
    broken[4] = "..=.f.==rr=======..."
    for rows: Array in [Maps.BRIDGE, broken, Maps.NORTH, Maps.KEEP]:
        var texture := Atlas.field(rows)
        check(texture != null and texture.get_size() == Vector2(640, 480), "地图匹配")
        fields.append(texture)
    broken[8] = broken[8].replace("bb", "rr")
    check(Atlas.field(broken) == null and Atlas.field([]) == null, "非契约地图")
    check(Atlas.backdrop(1) == null and Atlas.backdrop(5) == null, "章节边界")
    for i in range(2, 5):
        check(Atlas.backdrop(i).get_size() == Vector2(640, 360), "背景尺寸")
    for key: String in ["", "hero_05", "hero_35", "hero_6", "hero_x6", "axe"]:
        check(not Atlas.draw_actor(board, {"sprite":key}, Vector2.ZERO, "", 0.0), key)
    if failed:
        quit(1)
        return
    var before := fields[0].get_image()
    var after := fields[1].get_image()
    var differences: Array[Vector2i] = []
    for y in 15:
        for x in 20:
            var area := Rect2i(x * 32, y * 32, 32, 32)
            if before.get_region(area).get_data() != after.get_region(area).get_data():
                differences.append(Vector2i(x, y))
    check(differences == [Vector2i(8, 4), Maps.CROSSING], "断桥差异")
    print("Changed cells ", differences)
    check(after.get_pixel(288, 144).b > after.get_pixel(288, 144).r, "断口水流")
    for pos: Vector2i in [Maps.CROSSING, Vector2i(9, 8)]:
        var deck := before.get_pixelv(pos * 32 + Vector2i(13, 16))
        check(deck.r > deck.b, "木桥")
    for pair: Array in [[0, Maps.REFUGEES], [0, Maps.HAVEN], [0, Maps.ASH],
            [2, Maps.CART], [2, Maps.DEPOT], [3, Maps.CITADEL]]:
        var pos: Vector2i = pair[1]
        var tile := fields[pair[0]].get_image().get_region(Rect2i(pos * 32, Vector2i(32, 32)))
        var outlines := 0
        for y in 32:
            for x in 32:
                if tile.get_pixel(x, y).to_html(false) == "292038":
                    outlines += 1
        check(outlines > 20, "地标 %s" % pos)
    var sheet := Atlas.COMPANY.get_image()
    check(sheet.get_size() == Vector2i(576, 1160), "图集尺寸")
    var unique: Dictionary = {}
    for row in 29:
        for frame in 12:
            var img := sheet.get_region(Rect2i(frame * 48, row * 40, 48, 40))
            var area := img.get_used_rect()
            check(area.has_area() and area.end.y == 35, "脚底")
            check(Atlas._frame(POSES[frame], PHASES[frame]) == frame, "帧索引")
            unique[img.get_data().hex_encode()] = true
    check(unique.size() == 348, "重复帧")
    print("Landmarks 6, distinct frames ", unique.size())
    board.draw.connect(_paint)
    root.add_child(board)
    _capture.call_deferred()


func actor(id: int, team: int, center: Vector2, frame: int) -> void:
    var unit := {"sprite":"hero_%02d" % id, "team":team}
    check(Atlas.draw_actor(board, unit, center, POSES[frame], PHASES[frame]), str(id))


func _paint() -> void:
    if page < 4:
        board.draw_set_transform(Vector2(160, 0), 0, Vector2.ONE * 1.5)
        board.draw_texture(fields[page], Vector2.ZERO)
        var ids: Array = [[6, 7, 32], [6, 7, 32], [21, 30, 31], [8, 9, 6]][page]
        var cells: Array = [[7, 4, 14, 5, 13, 9], [7, 4, 14, 5, 13, 9],
            [4, 7, 5, 6, 6, 7], [11, 11, 11, 4, 16, 4]][page]
        for i in 3:
            actor(ids[i], 0, Vector2(cells[i*2], cells[i*2+1]) * 32 + Vector2(16, 16), i)
    elif page < 7:
        board.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE * 2)
        board.draw_texture(Atlas.backdrop(page - 2), Vector2.ZERO)
        board.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE * 8)
        actor([6, 21, 8][page-4], 0, Vector2(53, 58), 7)
        actor([32, 31, 9][page-4], 1, Vector2(107, 58), 0)
    else:
        for row in 29:
            for frame in 12:
                var center := Vector2(30 + frame*51 + (row/15)*640, 23 + row%15*47)
                actor(row+6, 0, center, frame)
        actor(6, 1, Vector2(670, 681), 0)


func _capture() -> void:
    if DisplayServer.get_name() == "headless":
        page = 7
        board.queue_redraw()
        await process_frame
        await process_frame
    else:
        var folder := ProjectSettings.globalize_path("res://../tests/frontier_art/captures/")
        check(DirAccess.make_dir_recursive_absolute(folder) == OK, folder)
        for i in 8:
            page = i
            board.queue_redraw()
            await RenderingServer.frame_post_draw
            var image := root.get_texture().get_image()
            check(image.get_size() == Vector2i(1280, 720), "窗口尺寸")
            check(image.save_png(folder + str(i) + ".png") == OK, "截图")
            if i == 7:
                var mirror := image.get_region(Rect2i(646, 659, 48, 40))
                mirror.flip_x()
                check(mirror.get_data() == image.get_region(Rect2i(6, 1, 48, 40)).get_data(), "朝向")
        print(folder)
    quit(1 if failed else 0)
