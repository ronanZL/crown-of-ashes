extends SceneTree

# --path game --script ../tests/m15_platform/check.gd -- --mobile --test-settings
# 实窗截图保存在 TEMP，副屏由 Display 模拟。建议启动前将 APPDATA 指向测试目录。

const Start = preload("res://scenes/start.gd")
const Match = preload("res://campaign/match.gd")
const Display = preload("res://mobile/display.gd")
const Navigation = preload("res://ui/navigation.gd")
var game: Match
var display: Display
var nav: Navigation
var errors := 0
var measured: Dictionary = {}


func _initialize() -> void:
    create_timer(30.0).timeout.connect(func() -> void:
        push_error("M15_PLATFORM 超时")
        quit(1))
    run.call_deferred()


func check(ok: bool, label: String) -> void:
    if not ok:
        errors += 1
        push_error("M15_PLATFORM " + label)


func run() -> void:
    var scene := load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene
    var start := scene.instantiate() as Start
    root.add_child(start)
    current_scene = start
    game = start.session
    game.campaign.book = Start.SmokeBook.new()
    game.instant = true
    game.rng.seed = 301
    await process_frame
    if not start.display:
        start.install_display()
    display = start.display
    nav = display.nav as Navigation
    display.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
    await resize_to(Vector2i(800,450))
    button("campaign")
    button("skip_lines")
    await process_frame
    check(game.mode == "idle" and game.campaign.chapter == 0, "首章")
    hold_pad()
    await route()
    if game.mode == "moved":
        await forecast()
    if game.mode == "moved":
        await dossier()
    check(game.mode == "selected" and game.selected.get("pos") == ORIGIN, "撤销回原位")
    if errors == 0:
        print("M15_PLATFORM_OK ", DisplayServer.get_name())
    quit(int(errors != 0))


const ORIGIN := Vector2i(5,2)
const VIA := Vector2i(2,2)
const LAND := Vector2i(2,5)
const ENEMY := Vector2i(1,5)
const EXT := {"external":Vector2i(800,450), "secondary_touch":true}


func resize_to(size: Vector2i) -> void:
    root.size = size
    await process_frame
    await process_frame
    display.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
    check(display.primary.region.size.x <= size.x + 1 and display.primary.region.size.y <= size.y + 1, "屏幕边界 " + str(display.primary.region))


func capture(label: String, lower := false) -> void:
    if DisplayServer.get_name() == "headless":
        return
    await process_frame
    await process_frame
    await RenderingServer.frame_post_draw
    var texture: Texture2D = display.secondary_texture() if lower else root.get_texture()
    var image := texture.get_image()
    check(image.get_size() == (display.output.size if lower else root.size), "截图尺寸")
    var path := OS.get_environment("TEMP").path_join("coa_m15_platform_" + label + ".png")
    check(image.save_png(path) == OK, "截图 " + label)
    print(path)


func pad(code: JoyButton, down: bool) -> void:
    var e := InputEventJoypadButton.new()
    e.button_index = code
    e.pressed = down
    root.push_input(e,true)


func press(code: JoyButton) -> void:
    pad(code,true)
    pad(code,false)


func tap(point: Vector2, token := -1) -> void:
    for down: bool in [true,false]:
        var e := InputEventScreenTouch.new()
        e.position = point
        e.pressed = down
        if token < 0:
            root.push_input(e,true)
        else:
            display.secondary_touch(e,token)


func tile(cell: Vector2i) -> void:
    var p: Vector2 = game.board.to_global(Vector2(cell)*32+Vector2(16,16))
    tap(display.primary.transform*p)


func button(key: String) -> void:
    var box: Rect2
    if display.layout == "single":
        check(key in game.hud.active, "主屏 " + key)
        box = display.primary.transform * display.primary.buttons.get(key,game.hud.buttons[key].get_global_rect())
        if root.size==Vector2i(450,800) and key.begins_with("weapon_"):
            check(box.size.y>=48 and display.primary.available.encloses(box),"竖屏触控区尺寸")
    else:
        check(key in display.secondary.buttons, "下屏 " + key)
        if key not in display.secondary.buttons:
            return
        box = display.secondary.transform * display.secondary.buttons[key]
    var label := display.layout + "/" + key
    if not measured.has(label):
        measured[label] = box.size
        print(label, " px ", box.size)
    tap(box.get_center(),display.generation if display.layout == "external" else -1)


# 用固定时间步驱动真实导航节点，避免依赖主机帧率。
func hold_pad() -> void:
    press(JOY_BUTTON_RIGHT_SHOULDER)
    var before := nav.cursor
    pad(JOY_BUTTON_DPAD_DOWN,true)
    nav._process(0.30)
    check(nav.cursor == before + Vector2i.DOWN and nav.repeats == 0, "长按首步")
    nav._process(0.03)
    var first := nav.delay
    for i in 5:
        nav._process(nav.delay + 0.001)
    check(nav.cursor == before + Vector2i.DOWN*7 and nav.delay < first and first < 0.32, "连移加速")
    pad(JOY_BUTTON_DPAD_DOWN,false)
    var last := nav.cursor
    nav._process(0.5)
    check(nav.cursor == last and nav.held == "" and game.hud.controls == "pad", "松开停止")


func route() -> void:
    tile(ENEMY)
    var id: int = game.at(ENEMY).get("id",-1)
    check(game.pins == [id] and not game.hud.view.pinned_moves.is_empty(), "锁定敌军")
    check(not nav.active and game.hud.controls == "touch", "切回触控")
    tile(ENEMY)
    check(game.pins.is_empty(), "解除锁定")
    tile(ENEMY)
    tile(ORIGIN)
    button("route")
    check(game.plan.picking, "指定途经点")
    tile(ENEMY)
    check(game.plan.picking and game.mode == "selected", "拒绝敌军格")
    tile(VIA)
    check(game.plan.anchor == VIA and LAND in game.moves and Vector2i(11,2) not in game.moves, "剩余移动力")
    await capture("route")
    game.instant = false
    tile(LAND)
    await movement()
    check(game.mode == "moved" and game.selected.pos == LAND and VIA in game.plan.walked, "经途经点抵达")
    check(game.hud.view.get("risk",{}).get("count",0) > 0 and id in game.pins, "落点威胁")
    await capture("risk")


func forecast() -> void:
    var snapshot := game.army.duplicate(true)
    var state := game.rng.state
    tile(ENEMY)
    check(game.mode == "preview" and game.target.pos == ENEMY, "预测")
    if game.mode != "preview":
        return
    var initial := game.preview.duplicate(true)
    press(JOY_BUTTON_RIGHT_SHOULDER)
    check(game.pending_weapon == 0 and game.previous_preview == initial and game.preview != initial, "肩键换装")
    await capture("forecast")
    await resize_to(Vector2i(450,800))
    await capture("portrait")
    button("weapon_prev")
    check(game.pending_weapon == -1, "竖屏上一把")
    button("weapon_next")
    check(game.pending_weapon == 0, "竖屏下一把")
    display.set_layout(false,false,true)
    check(display.layout == "fold" and not display.primary.region.intersects(display.secondary.region), "模拟双屏")
    await capture("fold")
    button("weapon_prev")
    check(game.pending_weapon == -1 and game.preview == initial, "下屏上一把")
    display.set_layout(false)
    display.configure(EXT)
    check(display.layout == "external" and display.secondary_texture() != null, "接入副屏")
    button("weapon_next")
    check(game.pending_weapon == 0, "副屏换装")
    await capture("lower",true)
    var token := display.generation
    var attack_box: Rect2 = display.secondary.buttons.get("attack",Rect2())
    check(attack_box.has_area(), "副屏攻击区域")
    var old_attack := display.secondary.transform * attack_box.get_center()
    display.configure()
    check(display.layout == "single" and display.secondary_texture() == null, "拔出副屏")
    display.configure(EXT)
    tap(old_attack,token)
    check(game.mode == "preview" and game.pending_weapon == 0, "丢弃过期副屏事件")
    press(JOY_BUTTON_B)
    check(game.mode == "moved" and game.pending_weapon == -1 and game.preview.is_empty(), "取消预测")
    check(game.army == snapshot and game.rng.state == state, "预测未改变战局")


func dossier() -> void:
    press(JOY_BUTTON_X)
    check(game.mode == "status", "移动后档案")
    if game.mode != "status":
        return
    var panel := game.status_screen
    var index := panel.index
    for i in range(1,5):
        button("@right")
        check(panel.page == i, "档案页 " + str(i))
        button("@down")
        check(panel.offset == mini(1,maxi(0,panel.lines.size()-panel.COUNT)), "下滚边界")
        button("@up")
        check(panel.offset == 0, "上滚归零")
    button("@left")
    check(panel.page == 3, "档案前页")
    button("@next")
    check(panel.index != index, "下一人")
    button("@prev")
    check(panel.index == index, "上一人")
    await capture("status",true)
    button("@back")
    check(game.mode == "moved" and game.selected.pos == LAND, "档案返回")
    var back := game.plan.walked.duplicate()
    back.reverse()
    press(JOY_BUTTON_B)
    check(game.board.get("_path") == back, "原路撤回")
    await movement()


func movement() -> void:
    check(game.mode == "busy", "移动动画开始")
    var limit := Time.get_ticks_msec() + 4000
    while game.mode == "busy" and Time.get_ticks_msec() < limit:
        await process_frame
    await process_frame
    check(game.mode != "busy", "移动动画结束")
