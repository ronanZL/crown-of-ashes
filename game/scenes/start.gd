extends Node2D

const TITLE := "灰烬王冠"
const Board = preload("res://battle/map/board.gd")
const Combat = preload("res://core/combat/combat.gd")
const Hud = preload("res://ui/hud.gd")
const Match = preload("res://campaign/match.gd")
const Art = preload("res://assets/pixel_art.gd")
const Navigation = preload("res://ui/navigation.gd")

const Display = preload("res://mobile/display.gd")
const AndroidBridge = preload("res://mobile/android_bridge.gd")
const Remap = preload("res://remap/panel.gd")
var display: Display
var remap: Remap
var layout_index := 0
const LAYOUTS := ["自动","上下交换","单屏","强制上下分区"]
var session := Match.new()


func install_controls() -> void:
    var mobile := OS.has_feature("android") or "--mobile" in OS.get_cmdline_user_args()
    if mobile:
        get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
        get_tree().quit_on_go_back = false
        Input.emulate_mouse_from_touch = false
        display = Display.new()
        add_child(display)
        display.attach(session)
        if OS.has_feature("android"):
            var bridge := AndroidBridge.new()
            add_child(bridge)
            bridge.attach(display)
    remap = Remap.new()
    add_child(remap)
    session.hud.bindings = remap.bindings
    var real := DisplayServer.get_name()!="headless" and not OS.get_cmdline_args().has("--script") and OS.get_cmdline_user_args().has("--test-settings")==false
    if real:
        get_tree().auto_accept_quit = false
        get_window().close_requested.connect(session.sound.shutdown)
        remap.configure()
        session.sound.configure(session)
    if "--check-launch" in OS.get_cmdline_user_args():
        get_tree().create_timer(1.0).timeout.connect(check_launch)
    remap.changed.connect(session.hud.queue_redraw)
    remap.closed.connect(session.hud.queue_redraw)
    session.remap_requested.connect(open_remap)
    if display:
        display.overlay = remap
        session.hud.layout_name = LAYOUTS[0]
        session.hud.action.connect(func(key: String) -> void:
            if key=="layout":
                layout_index = (layout_index+1)%LAYOUTS.size()
                session.hud.layout_name = LAYOUTS[layout_index]
                display.set_layout(layout_index==2,layout_index==1,layout_index==3)
                session.refresh())
        display.layout_changed.connect(func(_layout: String,_token: int) -> void:
            if remap.visible:
                remap.open(display.primary.region))


func check_launch() -> void:
    if not session.sound.active or not is_instance_valid(remap) or session.mode!="menu":
        push_error("启动服务检查失败")
    else:
        print("COA_LAUNCH_OK ",display.layout if display else "desktop")
    session.hud.choose("quit")


func open_remap() -> void:
    for child: Node in session.get_children():
        if child.has_method("navigate"):
            child.release()
    if display:
        display.interrupt()
        remap.open(display.primary.region)
    else:
        remap.open()


func _notification(what: int) -> void:
    if what==NOTIFICATION_APPLICATION_PAUSED and remap:
        remap.interrupt()


class SmokeBook extends "res://memory/chronicle.gd":
    var folder := "user://smoke-campaign-%d-%d" % [OS.get_process_id(),Time.get_ticks_usec()]

    func _directory() -> String:
        return folder


func _ready() -> void:
    add_child(session)
    session.setup(Board, Combat, Hud, Art.new())
    session.add_child(Navigation.new())
    var font := SystemFont.new()
    font.font_names = PackedStringArray(["Microsoft YaHei", "SimHei", "Noto Sans CJK SC"])
    if "--smoke" not in OS.get_cmdline_user_args():
        install_controls.call_deferred()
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
    session.action("start")
    session.instant = true
    session.press(Vector2i(3, 3))
    session.press(Vector2i(5, 3))
    session.press(Vector2i(6, 3))
    if session.mode != "preview" or session.preview.attacker.damage != 9:
        push_error("Trial opening failed")
        get_tree().quit(1)
        return
    if DisplayServer.get_name() != "headless":
        await RenderingServer.frame_post_draw
        var frame := get_viewport().get_texture().get_image()
        if frame == null or frame.save_png("user://smoke.png") != OK:
            get_tree().quit(1)
            return
    session.action("attack")
    session.action("end_turn")
    if session.turn != 2 or session.mode != "idle":
        push_error("Round trip failed")
        get_tree().quit(1)
        return
    var book := SmokeBook.new()
    session.campaign.book = book
    session.action("menu")
    session.action("campaign")
    session.action("skip_lines")
    session.press(Vector2i(5,2))
    session.press(Vector2i(3,5))
    session.action("wait")
    var ok: bool = session.campaign.flags.get("civilian_saved",false)
    session.action("undo")
    ok = ok and session.campaign.flags.is_empty() and session.army[1].pos == Vector2i(5,2)
    session.begin_chapter(1)
    session.action("skip_lines")
    session.press(Vector2i(6,10))
    session.press(Vector2i(6,4))
    session.action("wait")
    ok = ok and session.army.back().id == 4 and book.load_slot("auto_2").get("chapter",-1) == 1
    session.begin_chapter(2)
    session.action("skip_lines")
    session.press(session.army[0].pos)
    session.press(Match.Run.Frontier.CROSSING)
    session.action("wait")
    ok = ok and session.mode == "choice"
    session.action("answer_cut")
    ok = ok and Art.Frontier.field(session.rows) == Art.Frontier.BROKEN
    session.action("undo")
    ok = ok and Art.Frontier.field(session.rows) == Art.Frontier.BRIDGE
    session.begin_chapter(3)
    session.action("skip_lines")
    ok = ok and session.army[0].temporary and session.army[0].id == 21
    session.campaign.settle(session.army)
    session.enter_camp()
    ok = ok and session.hub.visible and session.campaign.company.members.has(31)
    session.camp_command("depart",0)
    if session.prompt == "最后会面":
        session.action("answer_depart")
    session.action("skip_lines")
    session.action("answer_accept")
    ok = ok and session.mode == "idle" and session.campaign.flags.get("joined_07",false)
    ok = ok and session.duel.backdrop == Art.Frontier.backdrop(4)
    session.begin_chapter(5)
    session.action("skip_lines")
    ok = ok and session.duel.backdrop == Art.World.backdrop(5)
    ok = ok and Art.World.field(session.rows,5) != null and Hud.Portraits.portrait(1) != null
    session.campaign.flags.route9 = "B"
    session.begin_chapter(9)
    ok = ok and session.duel.backdrop == Art.World.backdrop(9,"B")
    session.begin_chapter(10)
    ok = ok and session.army[0].id == 41 and session.army[0].temporary
    session.begin_chapter(11)
    ok = ok and session.duel.backdrop == Art.World.backdrop(11)
    session.begin_chapter(16)
    ok = ok and session.campaign.chapter == 16
    session.campaign.flags.route = "S"
    session.begin_chapter(18)
    ok = ok and session.duel.backdrop == Art.World.backdrop(18,"S") and session.army[0].has("tower_zone")
    session.begin_chapter(19)
    ok = ok and session.campaign.book.last_error==""
    for entry: String in DirAccess.get_files_at(book.folder):
        DirAccess.remove_absolute(book.folder.path_join(entry))
    DirAccess.remove_absolute(book.folder)
    if not ok:
        push_error("Campaign start, rescue, rewind, recruitment or save failed")
        get_tree().quit(1)
        return
    print("COA_FINALE_OK")
    print("COA_MARCH_OK")
    print("COA_FRONTIER_OK")
    print("COA_CAMPAIGN_OK")
    print("COA_SMOKE_OK ", DisplayServer.get_name(), " ", RenderingServer.get_video_adapter_name())
    get_tree().quit()
