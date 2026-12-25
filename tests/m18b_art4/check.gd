extends SceneTree

const Faces = preload("res://assets/portraits/atlas.gd")
const NAMES := ["玄岚", "莫尔迦娜", "伊芙", "巴尔德", "莉蒂亚", "亚修", "玛蒂尔达", "西格"]
# 从第 27 人开始，三行各自的起始和截止纵坐标，右下角动作较宽。
const TOP := [[0,418,830], [0,418,836], [0,418,836], [0,418,836],
    [0,418,836], [0,402,820], [0,406,832], [0,418,830]]
const END := [[393,808,1225], [406,824,1241], [395,814,1232], [403,821,1239],
    [401,819,1237], [393,807,1230], [395,813,1231], [401,820,1246]]
var failures := 0


func _initialize() -> void:
    run.call_deferred()


func check(ok: bool, label: String) -> void:
    if not ok:
        failures += 1
        push_error(label)


func run() -> void:
    var hashes := {}
    check(Faces.EXPRESSIONS == ["neutral", "tense", "smile", "grief", "angry",
        "resolve", "shock", "closed", "critical"], "表情顺序")
    for index in NAMES.size():
        var id := index + 27
        var sheet := load("res://assets/cast/hero%d.png" % id) as Texture2D
        if sheet == null:
            check(false, NAMES[index])
            continue
        var source := sheet.get_image()
        check(source.has_mipmaps() == false and source.detect_alpha() != Image.ALPHA_NONE, NAMES[index])
        var panel := Control.new()
        root.add_child(panel)
        for frame in 9:
            var region := crop(id, frame)
            var tag: String = NAMES[index] + " " + Faces.EXPRESSIONS[frame]
            check(Rect2i(Vector2i.ZERO, source.get_size()).encloses(region), tag)
            var part := source.get_region(region)
            var key := hash(part.get_data())
            check(not hashes.has(key), tag)
            hashes[key] = true
            check(part.get_pixelv(region.size / 2).a > 0.9, tag)
            var tex := AtlasTexture.new()
            tex.atlas = sheet
            tex.region = region
            tex.filter_clip = true
            var portrait := TextureRect.new()
            portrait.texture = tex
            portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
            portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
            portrait.size = Vector2(280, 236)
            portrait.position = Vector2(220 + frame % 3 * 280, floori(frame / 3.0) * 240)
            panel.add_child(portrait)
        if DisplayServer.get_name() != "headless":
            await RenderingServer.frame_post_draw
            var path := "user://art4-%d.png" % id
            check(root.get_texture().get_image().save_png(path) == OK, path)
            print(ProjectSettings.globalize_path(path))
        root.remove_child(panel)
        panel.free()
    check(hashes.size() == 72, "独立分格")
    print("M18B_ART4 frames=", hashes.size(), " failures=", failures)
    quit(int(failures > 0))


func crop(id: int, frame: int) -> Rect2i:
    var row := floori(frame / 3.0)
    var top: int = TOP[id - 27][row]
    var bottom: int = END[id - 27][row]
    var width := 412 if frame == 7 else 417
    return Rect2i(frame % 3 * 418, top, width, bottom - top)
