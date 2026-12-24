extends "campaign.gd"


func axis(code: JoyAxis, value: float) -> void:
    var event := InputEventJoypadMotion.new()
    event.axis = code
    event.axis_value = value
    root.push_input(event,true)


func run() -> void:
    boot()
    await process_frame
    var hud = game.hud
    check(not hud.screen.dual and not hud.screen.simulation and not hud.dual_active,"默认单屏")
    button("campaign")
    button("skip_lines")
    var before := game.snapshot()
    game.hover(Maps.EXIT)
    check(hud.floating.tips_center.y<100,"南门避开键帽提示")
    game.hover(game.army[0].pos)
    pad(JOY_BUTTON_START)
    check(hud.floating.tray and "end_turn" in hud.active,"战场菜单")
    pad(JOY_BUTTON_B)
    check(not hud.floating.tray and not "end_turn" in hud.active,"关闭战场菜单")
    pad(JOY_BUTTON_A)
    check(game.mode=="selected" and not "art" in hud.active,"序章选人")
    pad(JOY_BUTTON_X)
    check(game.mode=="status" and game.status_screen.visible and not hud.visible,"X 战场档案")
    for page in range(1,5):
        pad(JOY_BUTTON_DPAD_RIGHT)
        check(game.status_screen.page==page,"右翻角色资料")
    pad(JOY_BUTTON_RIGHT_SHOULDER)
    check(game.status_screen.index==1,"右肩键换人")
    await capture("m15-status")
    pad(JOY_BUTTON_B)
    check(game.mode=="selected" and game.snapshot()==before,"B 返回不待机")
    pad(JOY_BUTTON_Y)
    check(game.threat,"Y 威胁")
    pad(JOY_BUTTON_Y)
    pad(JOY_BUTTON_START)
    check(hud.focused=="weapons","武器指令焦点")
    pad(JOY_BUTTON_A)
    check(game.mode=="choice" and "answer_w0" in hud.active,"手柄打开换装")
    await capture("m14-weapons")
    pad(JOY_BUTTON_B)
    check(game.mode=="selected" and game.snapshot()==before,"取消换装")
    for i in 2:
        axis(JOY_AXIS_TRIGGER_RIGHT,1)
        axis(JOY_AXIS_TRIGGER_RIGHT,0)
    check(game.zoom==2,"扳机放大")
    game.pan_to(Vector2.ZERO)
    var pos: Vector2 = game.board.position
    for tick in 5:
        axis(JOY_AXIS_RIGHT_Y,1)
        await process_frame
    axis(JOY_AXIS_RIGHT_Y,0)
    check(pos.y>game.board.position.y,"右摇杆平移")
    var zoomed: Vector2 = game.board.position
    pad(JOY_BUTTON_BACK)
    check(game.overview and game.zoom==0 and hud.active==["overview"],"Select 全览")
    pad(JOY_BUTTON_B)
    check(not game.overview and game.zoom==2 and game.board.position==zoomed,"返回原镜头")
    axis(JOY_AXIS_TRIGGER_LEFT,1)
    axis(JOY_AXIS_TRIGGER_LEFT,0)
    check(game.zoom==1 and game.snapshot()==before,"缩小不提交行动")
    game.begin_chapter(1)
    button("skip_lines")
    tap(game.army[0].pos)
    check(game.mode=="selected" and not "art" in hud.active,"第一章隐藏战技")
    game.begin_chapter(2)
    button("skip_lines")
    check(hud.floating.unlock_seconds>0,"第二章首次战技教学")
    boot()
    await process_frame
    main.preferences_file = folder.path_join("display.cfg")
    hud = game.hud
    button("settings")
    button("layout")
    check(hud.screen_page and not "screen_swap" in hud.active,"未启用隐藏交换")
    button("screen_dual")
    await process_frame
    await process_frame
    check(main.display!=null and "screen_swap" in hud.active,"显示设置接入")
    await capture("m14-settings")
    if main.native_window and DisplayServer.get_screen_count()>1 and DisplayServer.get_name()!="headless":
        var aux = main.native_window
        check(aux.window!=null and aux.window.current_screen!=root.current_screen and aux.window.visible and hud.dual_active,"独立副屏")
        var surface = main.display.secondary
        var toggle: Vector2 = surface.buttons.screen_detail.get_center()
        for down in [true,false]:
            var mouse := InputEventMouseButton.new()
            mouse.button_index = MOUSE_BUTTON_LEFT
            mouse.position = toggle*Vector2(aux.window.size)/Vector2(1280,720)
            mouse.pressed = down
            aux.window.window_input.emit(mouse)
        await process_frame
        check(hud.screen.detail==2,"原生窗口坐标映射")
        print("AUX_WINDOW_OK ",aux.window.size)
    hud.choose("screen_simulation")
    await process_frame
    await process_frame
    check(main.display.layout=="fold" and hud.dual_active,"显式上下模拟")
    hud.choose("screen_swap")
    await process_frame
    await process_frame
    check(main.display.primary.role=="panel","交换屏幕")
    var config: Dictionary = hud.screen.duplicate()
    hud.screen.swap = false
    main.load_layout(main.preferences_file)
    check(hud.screen==config,"双屏偏好回读")
    hud.choose("screen_simulation")
    hud.choose("screen_dual")
    await process_frame
    await process_frame
    check(main.display.layout=="single" and not hud.dual_active,"关闭回到单屏")
    finish_suite("HANDHELD_OK")
