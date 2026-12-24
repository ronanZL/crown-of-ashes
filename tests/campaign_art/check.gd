extends SceneTree

const Atlas = preload("res://assets/campaign/atlas.gd")
const Maps = preload("res://core/contracts/campaign_maps.gd")
const POSES := ["idle", "idle", "walk", "walk", "walk", "walk",
    "attack", "attack", "attack", "attack", "hurt", "hurt"]
const TIMES := [0.0, 0.5, 0.0, 0.25, 0.5, 0.75, 0.0, 0.25, 0.5, 0.75, 0.0, 0.6]
const NAMES := ["bruno", "lia"]
var failed: bool = false
var board: Node2D


func check(ok: bool, label: String) -> void:
    if not ok:
        failed = true
        push_error(label)


func _initialize() -> void:
    call_deferred("run")


func run() -> void:
    for rows: Array in [Maps.PALACE, Maps.VILLAGE]:
        var field: Texture2D = Atlas.field(rows.duplicate())
        check(field != null and field.get_size() == Vector2(rows[0].length()*32, rows.size()*32),
            "战场尺寸")
        var changed: Array = rows.duplicate()
        changed[0] = ""
        check(Atlas.field(changed) == null, "未知地图应交还主场景")
    check(Atlas.RECRUITS.get_size() == Vector2(384, 64), "图集尺寸")
    for i in 12:
        check(Atlas._frame(POSES[i], TIMES[i]) == i, "动作 %d" % i)
    check(Atlas._frame("walk", 1.0) == 2 and Atlas._frame("attack", 1.5) == 9
        and Atlas._frame("hurt", 0.599) == 10 and Atlas._frame("idle", -1.0) == 0,
        "相位边界")
    var sheet: Image = Atlas.RECRUITS.get_image()
    var unique: Dictionary = {}
    for row in 2:
        for i in 12:
            var tile: Image = sheet.get_region(Rect2i(i*32, row*32, 32, 32))
            var bounds: Rect2i = tile.get_used_rect()
            check(bounds.size.x >= 18 and bounds.end.y == 28, "角色边界 %d %d" % [row,i])
            if i not in [3,5]:
                var key: int = hash(tile.get_data())
                check(not unique.has(key), "重复帧 %d %d" % [row,i])
                unique[key] = true
    print("Checked both fields, 24 frames and phase boundaries")
    if DisplayServer.get_name() != "headless":
        board = Node2D.new()
        board.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
        board.draw.connect(paint)
        root.add_child(board)
        await RenderingServer.frame_post_draw
        var image: Image = root.get_texture().get_image()
        check(image.get_size() == Vector2i(1280,720), "窗口尺寸")
        for row in 2:
            for i in 12:
                var matches: int = 0
                for x in 32:
                    for y in 28:
                        var src: Color = sheet.get_pixel(i*32+x,row*32+y)
                        if src.a == 1.0 and src == image.get_pixel(64+i*96+x*3,504+row*96+y*3):
                            matches += 1
                check(matches > 180, "绘制 %d %d" % [row,i])
        var path: String = ProjectSettings.globalize_path("res://../tests/campaign_art/preview.png")
        check(image.save_png(path) == OK, "写入截图")
        print(path)
    quit(1 if failed else 0)


func paint() -> void:
    board.draw_rect(Rect2(0,0,1280,720),Color("141425"))
    board.draw_texture(Atlas.field(Maps.PALACE), Vector2(64,48))
    board.draw_texture(Atlas.field(Maps.VILLAGE), Vector2(576,0))
    for point: Vector2i in [Maps.CIVILIAN, Maps.EXIT]:
        Atlas.draw_recruit(board, {"sprite":"bruno"}, Vector2(80,64)+Vector2(point)*32, "idle", 0)
    for point: Vector2i in [Maps.FORGE, Maps.HUT, Maps.HOME]:
        var sprite: String = "bruno" if point == Maps.FORGE else "lia"
        Atlas.draw_recruit(board, {"sprite":sprite}, Vector2(592,16)+Vector2(point)*32, "idle", 0)
    board.draw_set_transform(Vector2(64,504),0,Vector2(3,3))
    board.draw_rect(Rect2(0,0,384,64),Color("686983"))
    for row in 2:
        for i in 12:
            Atlas.draw_recruit(board, {"sprite":NAMES[row]}, Vector2(16.2+i*32,16+row*32),
                POSES[i], TIMES[i])
