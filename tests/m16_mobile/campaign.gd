extends "../mobile/check.gd"


func axis(id: JoyAxis, amount: float) -> void:
    var e := InputEventJoypadMotion.new()
    e.axis = id
    e.axis_value = amount
    root.push_input(e,true)


func run() -> void:
    root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
    root.size = Vector2i(1280,720)
    Input.emulate_mouse_from_touch = false
    var start := Start.instantiate()
    root.add_child(start)
    game = start.session
    game.campaign.book = start.SmokeBook.new()
    game.instant = true
    await process_frame
    start.install_display()
    d = start.display
    d.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
    d.configure(EXT)
    for key in ["campaign","skip_lines"]:
        tap(d.primary.transform*game.hud.buttons[key].get_global_rect().get_center())
        await process_frame
    check(game.mode=="idle" and game.campaign.chapter==0,"进入序章")
    game.rng.seed = 47
    var original: Dictionary = game.snapshot()
    for level in [1,2]:
        axis(JOY_AXIS_TRIGGER_RIGHT,0.9)
        axis(JOY_AXIS_TRIGGER_RIGHT,0)
        check(game.zoom==level and game.hud.view.tile_size==game.board.scale.x*32,"扳机放大同步")
    var initial_pos: Vector2 = game.board.position
    axis(JOY_AXIS_RIGHT_X,1.0)
    for frame in 8:
        await process_frame
    axis(JOY_AXIS_RIGHT_X,0)
    check(game.board.position!=initial_pos and game.hud.view.board_pos==game.board.global_position,"右摇杆平移")
    for level in [1,0]:
        axis(JOY_AXIS_TRIGGER_LEFT,1)
        axis(JOY_AXIS_TRIGGER_LEFT,0)
        check(game.zoom==level,"还原全图")
    check(game.snapshot()==original,"镜头不写入战局")
    for pos in [Vector2i(5,2),Vector2i(2,5),Vector2i(1,5)]:
        tap(cell(pos.x,pos.y))
        await process_frame
    check(game.mode=="preview","罗兰交锋")
    if game.mode!="preview":
        quit(1)
        return
    d.set_layout(false)
    await process_frame
    check(d.layout=="external","接入外屏")
    check(not d.secondary.buttons.has("inspect") and not d.secondary.buttons.has("cancel"),"预测无冗余按钮")
    await process_frame
    check(game.forecast_detail and game.hud.view.forecast_detail,"下屏直接展示完整预测")
    await capture("external-m16-detail")
    tap(button(d.secondary,"attack"),true)
    await process_frame
    var logbook: Array = game.journal.rows
    check(game.mode=="idle" and not logbook.is_empty() and game.hud.view.recent==logbook,"实际交战同步战报")
    await capture("external-m16-log")
    var saved: Dictionary = game.snapshot()
    d.configure({})
    check(d.layout=="single" and game.snapshot()==saved,"拔出保持战局")
    if errors==0:
        print("M16_CAMPAIGN_SCREEN_OK ",DisplayServer.get_name())
    quit(int(errors!=0))
