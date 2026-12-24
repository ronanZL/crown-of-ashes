extends "../mobile/check.gd"

const Bridge = preload("res://mobile/android_bridge.gd")
const LOWER := {"external":Vector2i(960,540)}
const RECENT := [
    {"turn":1,"side":0,"text":"艾德里安前进至桥头","cell":Vector2i(5,3),"n":1},
    {"turn":1,"side":1,"text":"山贼挥斧，艾德里安受到 6 点伤害","cell":Vector2i(5,3),"n":2},
    {"turn":1,"side":0,"text":"艾德里安反击，山贼闪避","cell":Vector2i(6,3),"n":3},
]


func shot(label: String, lower := true) -> void:
    if DisplayServer.get_name() == "headless":
        return
    for i in 2:
        await process_frame
        if label in ["enemy","idle"]:
            game.hud.view.recent = RECENT
            d._compose()
    await RenderingServer.frame_post_draw
    var texture: Texture2D = d.secondary_texture() if lower else root.get_texture()
    var image := texture.get_image()
    check(image.get_size() == (d.output.size if lower else root.size),"分辨率")
    check(image.save_png(OS.get_environment("TEMP").path_join("m16_"+label+".png")) == OK,"截图")


func run() -> void:
    root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
    root.size = Vector2i(1280,720)
    Input.emulate_mouse_from_touch = false
    var start := Start.instantiate()
    root.add_child(start)
    game = start.session
    game.campaign.book = start.SmokeBook.new()
    game.instant = true
    game.rng.seed = 301
    await process_frame
    start.install_display()
    d = start.display
    d.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
    d.configure(LOWER)
    check(d.layout == "single" and not d.secondary.visible,"默认单屏")
    tap(d.primary.transform*game.hud.buttons.start.get_global_rect().get_center())
    pad(JOY_BUTTON_DPAD_RIGHT,true)
    tap(cell(3,3))
    pad(JOY_BUTTON_DPAD_RIGHT,false)
    check(game.mode == "selected" and game.hud.controls == "touch" and d.nav.held == "","触控接管")
    tap(cell(5,3))
    tap(cell(6,3))
    check(game.mode == "preview","攻击预测")
    if game.mode != "preview":
        quit(1)
        return
    var state: int = game.rng.state
    var army: Array = game.army.duplicate(true)
    d.set_layout(false)
    game.hud.view.forecast_detail = false
    d._compose()
    await shot("simple")
    var attack := button(d.secondary,"attack")
    d.secondary_touch(finger(attack,true),d.generation)
    game.hud.view.forecast_detail = true
    d.secondary_touch(finger(attack,false),d.generation)
    check(game.mode == "preview" and d._contacts.is_empty(),"详情变化取消旧触点")
    await shot("forecast")
    root.size = Vector2i(450,800)
    await process_frame
    await process_frame
    d.set_layout(false,false,true)
    check(d.secondary.stacked_forecast and d.secondary.scale.y*d.secondary.buttons.attack.size.y >= 48,"紧凑下屏触控尺寸")
    await shot("fold",false)
    d.set_layout(false)
    root.size = Vector2i(1280,720)
    await process_frame
    await process_frame
    d.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
    d.configure(FOLD)
    check(d.layout == "fold" and d.primary.region.end.y <= 348,"上下折叠")
    d.touch(finger(button(d.secondary,"attack"),true))
    root.size = Vector2i(720,1280)
    await process_frame
    await process_frame
    check(d.layout == "fold" and d.primary.region.end.x <= 348 and d.secondary.region.position.x >= 372,"旋转折痕")
    d.touch(finger(button(d.secondary,"attack"),false))
    check(game.mode == "preview" and d._contacts.is_empty(),"旋转抬手")
    root.size = Vector2i(1280,720)
    await process_frame
    await process_frame
    d.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
    check(d.primary.region.end.y <= 348 and d.secondary.region.position.y >= 372,"旋回")
    d.set_layout(false,true)
    d.configure({"external":Vector2i(960,540),"secondary_touch":false})
    check(d.primary.role == "all" and d.secondary.role == "panel","禁触回退")
    d.set_layout(false)
    d.configure(LOWER)
    var token := d.generation
    attack = button(d.secondary,"attack")
    d.secondary_touch(finger(attack,true),token)
    d.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
    d.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
    d.secondary_touch(finger(attack,false),token)
    check(token != d.generation and game.mode == "preview","中断恢复")
    check(game.rng.state == state and game.army == army,"只读预测")
    game.instant = false
    tap(button(d.secondary,"attack"),true)
    check(game.duel.visible,"交战")
    if not game.duel.visible:
        quit(1)
        return
    game.duel.set_process(false)
    game.duel.elapsed = game.duel.beats[0].contact
    game.hud.view.recent = RECENT
    await shot("duel")
    token = d.generation
    var skip := button(d.secondary,"@skip")
    d.secondary_touch(finger(skip,true),token)
    d.configure()
    d.configure(LOWER)
    d.secondary_touch(finger(skip,false),token)
    check(game.duel.visible and d._contacts.is_empty(),"拔插不跳过")
    game.instant = true
    tap(button(d.secondary,"@skip"),true)
    check(not game.duel.visible,"新触点跳过")
    game.instant = false
    game.enemy_phase()
    game.hud.view.recent = RECENT
    d._compose()
    check(game.team == 1 and game.mode == "busy","敌方阶段")
    var rush := button(d.secondary,"@rush")
    d.secondary_touch(finger(rush,true),d.generation)
    check(game.rushing and game.duel.boost,"下屏按住加速")
    d.secondary_touch(finger(rush,false),d.generation)
    check(not game.rushing and not game.duel.boost,"松手停止")
    d.secondary_touch(finger(rush,true),d.generation)
    var cancel := finger(rush,false)
    cancel.canceled = true
    d.secondary_touch(cancel,d.generation)
    check(not game.rushing and d._contacts.is_empty(),"系统取消加速")
    d.secondary_touch(finger(rush,true),d.generation)
    d.configure()
    check(not game.rushing and not game.duel.boost and d.primary.buttons.has("@rush"),"断连释放")
    d.configure(LOWER)
    pad(JOY_BUTTON_RIGHT_SHOULDER,true)
    check(game.rushing,"手柄接管")
    d._connection(0,false)
    check(not game.rushing and d._held.is_empty(),"手柄断开")
    game.hud.view.recent = RECENT
    await shot("enemy")
    game.instant = true
    for i in 150:
        if game.duel.visible:
            game.duel.skip()
        if game.team == 0:
            break
        await process_frame
    check(game.turn == 2 and game.team == 0,"恢复我方")
    await shot("idle")
    d.configure()
    d.set_layout(false,true)
    var bridge := Bridge.new()
    start.add_child(bridge)
    bridge._display = d
    bridge._dispatch(PackedInt32Array([7]))
    var old := d.generation
    bridge._dispatch(PackedInt32Array([7,old,0,1,350,280]))
    check(d.secondary.role == "map" and d._contacts.is_empty(),"首触交换不选格")
    bridge._dispatch(PackedInt32Array([7,old,0,2,350,280]))
    check(d._contacts.is_empty(),"旧帧不能再次按下")
    bridge._dispatch(PackedInt32Array([0]))
    check(d.layout == "single" and d.primary.role == "all","桥接拔出")
    print("M16_MOBILE errors=",errors)
    quit(int(errors > 0))
