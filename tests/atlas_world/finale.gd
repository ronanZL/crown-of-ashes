extends SceneTree

const Atlas = preload("res://assets/atlas_world/atlas.gd")
const Actor = preload("res://assets/frontier/atlas.gd")
const Maps = preload("res://core/contracts/frontier.gd")
const NAMES := [
    "ravine", "frontier", "archive", "grove", "founders", "council",
    "march", "rampart", "crown", "standard", "comrades", "dawn",
    "ring", "sanctuary", "covenant", "forgotten", "resonance", "balance",
]
var failed := false
var board := Node2D.new()
var page := 0
var sample: Array = Maps.rows(2)


func chapter(i: int) -> int:
    return 11 + i if i < 6 else 17 + i % 3


func route(i: int) -> String:
    return "" if i < 6 else "ABCS"[(i - 6) / 3]


func check(ok: bool, context: String) -> void:
    if not ok:
        failed = true
        push_error(context)


func _initialize() -> void:
    sample[1] = ".f..##..rr.##=##..ff"
    sample[2] = "..===...rr.#.=..#..."
    sample[3] = "..=.#.=.rr.#.===#..."
    sample[12] = "rrbrrrrrrrr..=..=..f"
    check(Atlas.TILES.get_size() == Vector2i(512, 3200), "主题图集尺寸")
    check(Atlas.field(sample, 19, "D") == null and Atlas.backdrop(17, "X") == null, "无效路线")
    for index in range(11, 17):
        check(Atlas.backdrop(index, "A") == Atlas.backdrop(index, "B"), "中段汇合")
    for index in range(17, 20):
        check(Atlas.backdrop(index) == Atlas.backdrop(index, "A"), "缺省路线")
    _benchmark()
    _verify()
    board.draw.connect(_draw)
    root.add_child(board)
    _capture.call_deferred()


func _benchmark() -> void:
    var rows: Array[String] = []
    for y in 30:
        var row: String = sample[y % 15]
        rows.append(row + row.left(16))
    var builds: Array[int] = []
    var start: int
    var duration := 0
    for i in 18:
        start = Time.get_ticks_usec()
        var tex := Atlas.field(rows, chapter(i), route(i))
        builds.append(Time.get_ticks_usec() - start)
        check(tex != null and tex.get_size() == Vector2(1152, 960), NAMES[i])
        var last: Texture2D
        start = Time.get_ticks_usec()
        for attempt in 100:
            last = Atlas.field(rows, chapter(i), route(i))
        duration += Time.get_ticks_usec() - start
        check(last == tex, "会战缓存")
    print("36x30 CPU us: first ", builds[0], ", max ", builds.max(),
        ", mean ", float(builds.reduce(_sum, 0)) / builds.size(),
        ", warm mean ", duration / 1800.0)
    check(Atlas._cache.size() == 8, "会战缓存上限")


func _sum(a: int, b: int) -> int:
    return a + b


func _verify() -> void:
    var maps: Dictionary = {}
    var views: Dictionary = {}
    var source := Atlas.TILES
    var changed := sample.duplicate()
    changed[4] = changed[4].replace("bb", "rr")
    for i in 18:
        var c := chapter(i)
        var line := route(i)
        var tex := Atlas.field(sample, c, line)
        var bg := Atlas.backdrop(c, line)
        check(bg.resource_path.get_file() == NAMES[i] + ".png", "侧景映射")
        check(bg.get_size() == Vector2(640, 360), "侧景尺寸")
        views[bg.get_image().get_data().hex_encode().sha256_text()] = true
        var image := tex.get_image()
        maps[image.get_data().hex_encode().sha256_text()] = true
        var after := Atlas.field(changed, c, line).get_image()
        for y in sample.size():
            for x in sample[y].length():
                var code: String = sample[y][x]
                var tile := Atlas._tile(sample, x, y)
                var kind: String = ["", "=", "r", "b"][tile.y]
                if tile.y == 0:
                    kind = ".f#"[mini(tile.x / 4, 2)]
                check(code == kind, "地形类型")
                var inset := 6 if code == "=" else 0
                var src := Rect2i((tile + Vector2i(0, (7+i)*4))*32, Vector2i(32, 32)).grow(-inset)
                var dst := Rect2i(x*32, y*32, 32, 32).grow(-inset)
                var pixels := image.get_region(dst).get_data()
                check(pixels == source.get_region(src).get_data(), "图集映射")
                var differs := pixels != after.get_region(dst).get_data()
                check(differs == (y == 4 and x >= 7 and x <= 10), "横桥与引道变更")
        check(Atlas.field(sample, c, line) == tex, "回溯命中")
    check(maps.size() == 18 and views.size() == 18, "场景去重")
    print("18 fields, 5400 cells, 18 backdrops, branch isolation and bridge rollback")


func _draw() -> void:
    var c := chapter(page)
    var line := route(page)
    board.draw_texture(Atlas.field(sample, c, line), Vector2(0, 120))
    board.draw_texture(Atlas.backdrop(c, line), Vector2(640, 180))
    var left := {"sprite":"hero_31", "team":0}
    var right := {"sprite":"hero_25", "team":1}
    Actor.draw_actor(board, left, Vector2(240, 264), "idle", 0.0)
    Actor.draw_actor(board, right, Vector2(336, 264), "idle", 0.0)
    board.draw_set_transform(Vector2(640, 180), 0, Vector2.ONE*4)
    Actor.draw_actor(board, left, Vector2(53, 58), "attack", 0.3)
    Actor.draw_actor(board, right, Vector2(107, 58), "idle", 0.0)


func _capture() -> void:
    if DisplayServer.get_name() != "headless":
        var folder := ProjectSettings.globalize_path("res://../tests/atlas_world/captures/")
        check(DirAccess.make_dir_recursive_absolute(folder) == OK, folder)
        var overview := Image.create_empty(1280, 6*240, false, Image.FORMAT_RGB8)
        for i in 18:
            page = i
            board.queue_redraw()
            await RenderingServer.frame_post_draw
            var image := root.get_texture().get_image()
            check(image.get_size() == Vector2i(1280, 720), "窗口尺寸")
            check(image.save_png(folder + NAMES[i] + ".png") == OK, "截图")
            var crop := image.get_region(Rect2i(0, 120, 1280, 480))
            crop.convert(Image.FORMAT_RGB8)
            crop.resize(640, 240, Image.INTERPOLATE_NEAREST)
            overview.blit_rect(crop, Rect2i(0, 0, 640, 240), Vector2i(i%2*640, i/2%6*240))
            if i in [11, 17]:
                var rows := 6 if i == 11 else 3
                var summary := overview.get_region(Rect2i(0, 0, 1280, rows * 240))
                check(summary.save_png(folder + "overview%d.png" % i) == OK, "总览截图")
                overview.fill(Color.BLACK)
        print(folder)
    quit(1 if failed else 0)
