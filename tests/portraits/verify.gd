extends SceneTree

const Atlas = preload("res://assets/portraits/atlas.gd")
const MOODS := ["neutral", "tense", "smile", "grief", "angry", "resolve"]
const LABELS := ["常态", "紧张", "微笑", "悲痛", "愤怒", "决断"]
const NAMES := [
    "艾德里安", "罗兰", "艾琳娜", "布鲁诺", "莉娅", "埃里克", "诺埃尔", "奥菲莉娅",
    "赫克托", "塞西莉亚", "凯尔", "托比", "菲奥娜", "雷欧", "卢修斯", "芙蕾雅",
    "莎琳", "莉赛特", "米蕾雅", "加雷斯", "薇洛妮卡", "多里安", "伊莎贝尔", "阿尔文",
    "卡西乌斯", "露弥娜", "玄岚", "莫尔迦娜", "伊芙", "巴尔德", "莉蒂亚", "亚修", "玛蒂尔达", "西格",
]
const GOLD := Color("f1be73")
const PALE := Color("fff0d6")
var board: Node2D
var font := SystemFont.new()
var page := 0
var failed := false


func check(ok: bool, context: String) -> void:
    if not ok:
        push_error(context)
        failed = true


func _initialize() -> void:
    for id in [-1, 0, 35, 41, 101]:
        check(Atlas.portrait(id) == null, "未支持编号")
    for mood: String in ["", "neutral ", "idle", "ANGRY"]:
        check(Atlas.portrait(1, mood) == null, "未支持表情")
    var source := Atlas.SHEET.get_image()
    check(source.get_size() == Vector2i(1200, 1972), "图集尺寸")
    var images: Dictionary = {}
    var silhouettes: Dictionary = {}
    var faces: Dictionary = {}
    for id in range(1, 35):
        check(Atlas.portrait(id) == Atlas.portrait(id, "neutral"), "默认表情")
        var neutral: Image
        for j in MOODS.size():
            var tex := Atlas.portrait(id, MOODS[j]) as AtlasTexture
            var context := "%02d %s" % [id, MOODS[j]]
            check(tex != null and tex.get_size() == Vector2(96, 112), context)
            if tex == null:
                quit(1)
                return
            check(tex == Atlas.portrait(id, MOODS[j]), "缓存 " + context)
            var x := ((id-1)%2*6+j)*100 + 2
            var y := (id-1)/2*116 + 2
            check(tex.region == Rect2(x, y, 96, 112) and tex.filter_clip, context)
            var image := source.get_region(Rect2i(x, y, 96, 112))
            var padded := source.get_region(Rect2i(x-2, y-2, 100, 116))
            var bounds := padded.get_used_rect()
            check(Rect2i(2, 2, 96, 112).encloses(bounds) and bounds.end.y == 114, context)
            check(image.get_pixel(0, 0).a == 0 and image.get_pixel(95, 0).a == 0, context)
            images[image.get_data().hex_encode().sha256_text()] = true
            var face := image.get_region(Rect2i(31, 32, 36, 29))
            faces[face.get_data().hex_encode().sha256_text()] = true
            if j == 0:
                neutral = image
                var mask := BitMap.new()
                mask.create_from_image_alpha(image)
                check(mask.get_true_bit_count() > 4200, "主体面积 " + context)
                silhouettes[mask.convert_to_image().get_data().hex_encode().sha256_text()] = true
            else:
                check(image.get_region(Rect2i(0, 70, 96, 42)).get_data() ==
                    neutral.get_region(Rect2i(0, 70, 96, 42)).get_data(), "服装一致 " + context)
    check(images.size() == 204 and faces.size() == 204, "帧与面部去重")
    check(silhouettes.size() == 34, "轮廓去重")
    print("Portraits ", images.size(), ", face crops ", faces.size(), ", silhouettes ", silhouettes.size())
    if DisplayServer.get_name() == "headless":
        quit(1 if failed else 0)
        return
    board = Node2D.new()
    font.font_names = PackedStringArray(["Microsoft YaHei", "SimHei"])
    board.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    board.draw.connect(_draw)
    root.add_child(board)
    _capture.call_deferred()


func label(pos: Vector2, s: String, size: int, color: Color = PALE) -> void:
    board.draw_string(font, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func show_face(id: int, mood: String, pos: Vector2, scale: float) -> void:
    board.draw_texture_rect(Atlas.portrait(id, mood), Rect2(pos, Vector2(96,112)*scale), false)


func _draw() -> void:
    board.draw_rect(Rect2(0,0,1280,720), Color("101929"))
    if page < 6:
        label(Vector2(50,48), "灰 烬 王 冠    /    正式军团    ·    " + LABELS[page], 23, GOLD)
        for i in 34:
            var p := Vector2(50 + i%9*132, 66 + i/9*161)
            var bg := Color("516480") if i%2 == 0 else Color("c1a57e")
            board.draw_rect(Rect2(p,Vector2(120,112)),bg)
            show_face(i+1, MOODS[page], p+Vector2(12,0), 1.0)
            label(p+Vector2(0,136), "%02d %s" % [i+1,NAMES[i]], 17)
        return
    board.draw_rect(Rect2(28,28,768,252),Color("283b59"))
    show_face(1,"tense",Vector2(46,56),2.0)
    label(Vector2(264,105),"艾德里安",25,GOLD)
    label(Vector2(264,167),"天亮前，我们必须把他们带回家。",24)
    board.draw_rect(Rect2(28,308,768,380),Color("222d45"))
    label(Vector2(58,357),"出 战 编 队",23,GOLD)
    for j in 8:
        var id: int = [2, 7, 9, 13, 19, 23, 29, 31][j]
        var p := Vector2(58+j%4*179,389+j/4*128)
        show_face(id,"neutral",p,0.75)
        label(p+Vector2(75,53),NAMES[id-1],18)
    board.draw_rect(Rect2(824,28,428,660),Color("552c49"))
    board.draw_colored_polygon(PackedVector2Array([Vector2(824,259),Vector2(1252,86),
        Vector2(1252,290),Vector2(824,464)]),Color("914452"))
    label(Vector2(860,89),"薇洛妮卡",28,GOLD)
    label(Vector2(860,156),"赤 鳞 飞 龙    /    决 断",20)
    show_face(21,"resolve",Vector2(846,240),4.0)


func _capture() -> void:
    var folder := ProjectSettings.globalize_path("res://../tests/portraits/captures/")
    check(DirAccess.make_dir_recursive_absolute(folder) == OK, folder)
    for i in 7:
        page = i
        board.queue_redraw()
        await RenderingServer.frame_post_draw
        var image := root.get_texture().get_image()
        check(image.get_size() == Vector2i(1280,720), "窗口尺寸")
        var file: String = MOODS[i] if i < 6 else "preview"
        check(image.save_png(folder+file+".png") == OK, "截图 " + file)
        if i < 6:
            for j in 34:
                var p := Vector2i(50+j%9*132,66+j/9*161)
                check(image.get_pixelv(p) == image.get_pixelv(p+Vector2i(12,0)), "透明角")
                check(image.get_pixelv(p) != image.get_pixelv(p+Vector2i(61,49)), "肖像可见")
    print(folder)
    quit(1 if failed else 0)
