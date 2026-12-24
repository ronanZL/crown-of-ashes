extends Node2D

const TITLE := "灰烬王冠"
var font := SystemFont.new()


func _ready() -> void:
    font.font_names = PackedStringArray(["Microsoft YaHei", "SimHei", "Noto Sans CJK SC"])
    if "--smoke" not in OS.get_cmdline_user_args():
        return
    var save := ConfigFile.new()
    save.set_value("test", "title", TITLE)
    var path := "user://smoke_%s.cfg" % OS.get_process_id()
    if save.save(path) != OK or save.load(path) != OK or save.get_value("test", "title") != TITLE:
        push_error("Save round trip failed")
        get_tree().quit(1)
        return
    DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
    for index in TITLE.length():
        if not font.has_char(TITLE.unicode_at(index)):
            push_error("Chinese font unavailable")
            get_tree().quit(1)
            return
    if DisplayServer.get_name() != "headless":
        await RenderingServer.frame_post_draw
        var frame := get_viewport().get_texture().get_image()
        if frame == null or frame.save_png("user://smoke.png") != OK:
            get_tree().quit(1)
            return
    print("COA_SMOKE_OK ", DisplayServer.get_name(), " ", RenderingServer.get_video_adapter_name())
    get_tree().quit()


func _draw() -> void:
    var gold := Color("edbd76")
    var design := ["#   #   #", "## ### ##", "#########", " ####### ", "         ", " ####### "]
    for row in design.size():
        for col in design[row].length():
            if design[row][col] == "#":
                draw_rect(Rect2(604 + col * 8, 192 + row * 8, 8, 8), gold)
    draw_string(font, Vector2(0, 336), TITLE, HORIZONTAL_ALIGNMENT_CENTER, 1280, 62, Color("fff1d7"))
    draw_string(font, Vector2(0, 389), "C R O W N    O F    A S H E S", HORIZONTAL_ALIGNMENT_CENTER, 1280, 19, gold)
    draw_line(Vector2(548, 438), Vector2(732, 438), Color("715b47"), 2)
    draw_string(font, Vector2(0, 493), "开发环境验证  ·  Windows x64", HORIZONTAL_ALIGNMENT_CENTER, 1280, 20, Color("aabbd3"))
    draw_string(font, Vector2(0, 650), "Esc  退出", HORIZONTAL_ALIGNMENT_CENTER, 1280, 17, Color("aabbd3"))


func _unhandled_input(event: InputEvent) -> void:
    if event.is_action_pressed("ui_cancel"):
        get_tree().quit()
