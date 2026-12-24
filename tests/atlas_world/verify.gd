extends SceneTree

const Atlas = preload("res://assets/atlas_world/atlas.gd")
const Actor = preload("res://assets/frontier/atlas.gd")
const Maps = preload("res://core/contracts/frontier.gd")
const CHAPTERS := [5, 6, 7, 8, 9, 9, 10]
const ROUTES := ["", "", "", "", "A", "B", ""]
const HEROES := [11, 20, 13, 14, 22, 23, 10]
const DIR := [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
const NAMES := ["cells", "fort", "west", "ruins", "snow", "port", "elm"]
var failed := false
var board := Node2D.new()
var page := 0
var sample: Array = Maps.rows(2)


func check(ok: bool, context: String) -> void:
    if not ok:
        failed = true
        push_error(context)


func _initialize() -> void:
    # 加入竖桥、内院、单格门洞，所有主题共用同一份测试数据。
    sample[1] = ".f..##..rr.##=##..ff"
    sample[2] = "..=====.rr.#.=..#..."
    sample[3] = "..=.f.=.rr.#.===#..."
    sample[10] = "..=...=.rr...=..##.."
    sample[12] = "rrbrrrrrrrr..=..=..f"
    for rows: Array in [[], [""], ["..", "."], [1], [".", null], ["?"], ["f\nr"]]:
        check(Atlas.field(rows, 5) == null, "非法地形")
    for chapter in [-1, 4, 11]:
        check(Atlas.field(sample, chapter) == null and Atlas.backdrop(chapter) == null, "章节范围")
    check(Atlas.field(sample, 9, "C") == null and Atlas.backdrop(9, "C") == null, "路线范围")
    check(Atlas.backdrop(9) == Atlas.backdrop(9, "A"), "北境默认路线")
    check(Atlas.field(["=b="], 10, "B") == Atlas.field(["=b="], 10, "A"), "路线汇合")
    var rows: Array[String] = ["#f.", "=b=", ".r."]
    var original := Atlas.field(rows, 5)
    check(original.get_size() == Vector2(96, 96), "任意尺寸")
    rows[1] = "=r="
    var changed := Atlas.field(rows, 5)
    check(original != changed and original.get_image().get_pixel(48, 48)
        != changed.get_image().get_pixel(48, 48), "改图")
    rows[1] = "=b="
    check(original == Atlas.field(rows, 5), "回溯")
    _masks()
    var maps: Dictionary = {}
    var scenes: Dictionary = {}
    var source := Atlas.TILES.get_image()
    for i in CHAPTERS.size():
        var texture := Atlas.field(sample, CHAPTERS[i], ROUTES[i])
        var background := Atlas.backdrop(CHAPTERS[i], ROUTES[i])
        check(texture != null and background != null, NAMES[i])
        if texture == null or background == null:
            quit(1)
            return
        check(texture == Atlas.field(sample.duplicate(), CHAPTERS[i], ROUTES[i]), "内容缓存")
        check(texture.get_size() == Vector2(640, 480), "地图尺寸")
        check(background.get_size() == Vector2(640, 360), "特写尺寸")
        var image := texture.get_image()
        maps[image.get_data().hex_encode().sha256_text()] = true
        scenes[background.get_image().get_data().hex_encode().sha256_text()] = true
        for y in sample.size():
            for x in sample[y].length():
                var symbol: String = sample[y][x]
                var tile := Atlas._tile(sample, x, y)
                var kind: String = [".f#", "=", "r", "b"][tile.y]
                if tile.y == 0:
                    kind = ".f#"[mini(tile.x / 4, 2)]
                check(kind == symbol, "地形映射")
                var inset := 6 if symbol == "=" else 0
                var src := Rect2i((tile + Vector2i(0, i*4))*32, Vector2i(32, 32)).grow(-inset)
                var dst := Rect2i(x*32, y*32, 32, 32).grow(-inset)
                check(source.get_region(src).get_data() == image.get_region(dst).get_data(), "格子边界")
        var intersection := Rect2i(14*32-6, 4*32-6, 12, 12)
        var patch := Rect2i(10, (i*4+1)*32+10, 12, 12)
        check(image.get_region(intersection).get_data() == source.get_region(patch).get_data(), "宽路接缝")
    check(maps.size() == 7 and scenes.size() == 7, "场景去重")
    check(Atlas._cache.size() == 8, "缓存容量")
    print("7 fields, 2100 cells, 7 backdrops, 48 masks, mutation, rollback, route and cache checks")
    board.draw.connect(_draw)
    root.add_child(board)
    _render.call_deferred()


func _masks() -> void:
    for mask in 16:
        for center: String in ["=", "b", "r"]:
            var grid := ["rrr", "r" + center + "r", "rrr"]
            for i in 4:
                if mask & (1 << i):
                    var p: Vector2i = Vector2i.ONE + DIR[i]
                    grid[p.y][p.x] = "="
            var tile := Atlas._tile(grid, 1, 1)
            check(tile.x == mask, "四邻格 %s %d" % [center, mask])
    check(Atlas._tile(["r.r", "rbr", "r.r"], 1, 1).x == 5, "无引道竖桥")
    check(Atlas._tile(["rrr", ".b.", "rrr"], 1, 1).x == 10, "无引道横桥")


func _draw() -> void:
    var chapter: int = CHAPTERS[page]
    var route: String = ROUTES[page]
    board.draw_texture(Atlas.field(sample, chapter, route), Vector2(0, 120))
    board.draw_texture(Atlas.backdrop(chapter, route), Vector2(640, 180))
    var hero := {"sprite":"hero_%02d" % HEROES[page], "team":0}
    var other := {"sprite":"hero_09", "team":1}
    Actor.draw_actor(board, hero, Vector2(240, 264), "idle", 0.0)
    Actor.draw_actor(board, other, Vector2(336, 264), "idle", 0.0)
    board.draw_set_transform(Vector2(640, 180), 0, Vector2.ONE*4)
    Actor.draw_actor(board, hero, Vector2(53, 58), "attack", 0.3)
    Actor.draw_actor(board, other, Vector2(107, 58), "idle", 0.0)


func _render() -> void:
    if DisplayServer.get_name() != "headless":
        var folder := ProjectSettings.globalize_path("res://../tests/atlas_world/captures/")
        check(DirAccess.make_dir_recursive_absolute(folder) == OK, folder)
        for i in CHAPTERS.size():
            page = i
            board.queue_redraw()
            await RenderingServer.frame_post_draw
            var image := root.get_texture().get_image()
            check(image.get_size() == Vector2i(1280, 720), "窗口尺寸")
            check(image.save_png(folder + NAMES[i] + ".png") == OK, "截图")
        print(folder)
    quit(1 if failed else 0)
