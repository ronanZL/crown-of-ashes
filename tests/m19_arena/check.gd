extends SceneTree

const Scene = preload("res://scenes/start.tscn")
const Match = preload("res://campaign/match.gd")
const Display = preload("res://mobile/display.gd")
const Puppet = preload("res://battle/duel/puppet.gd")
var failures := 0
var game: Match


func _initialize() -> void:
    run.call_deferred()


func check(ok: bool, label: String) -> void:
    if not ok:
        failures += 1
        push_error(label)


func press(event: InputEvent) -> void:
    for down in [true,false]:
        event.set("pressed",down)
        root.push_input(event,true)


func key(code: Key) -> void:
    var event := InputEventKey.new()
    event.keycode = code
    press(event)


func pad(code: JoyButton) -> void:
    var event := InputEventJoypadButton.new()
    event.button_index = code
    press(event)


func click(action: String) -> void:
    var event := InputEventMouseButton.new()
    event.button_index = MOUSE_BUTTON_LEFT
    event.position = game.hud.buttons[action].get_rect().get_center()
    press(event)


func touch(display: Display, action: String) -> void:
    var face := display.secondary
    if not face.buttons.has(action):
        check(false,"副屏缺少 "+action)
        return
    var point: Vector2 = face.transform*face.buttons[action].get_center()
    for down in [true,false]:
        var event := InputEventScreenTouch.new()
        event.position = point
        event.pressed = down
        display.secondary_touch(event,display.generation)


func verify(id: int, title: String, weapon: String) -> void:
    var unit := game.arena.fighter()
    check(unit.id==id and unit.name==title and unit.weapon==weapon,title+" 本人佩剑")
    check(unit.kind=="sword" and Puppet.mount_id(unit)<0,title+" 步战")
    check("arena_sword" in game.hud.active and game.hud.active.size()==22,"换人键")
    check("arena_model" not in game.hud.active,"版本键互斥")
    check(title in game.hud.buttons.arena_actor.text,"演员提示")


func playing(id: int) -> void:
    var duel := game.duel
    check(duel.visible and duel.units[0].id==id and Puppet.mount_id(duel.units[0])<0,"播放演员")
    check(duel.sample_height==game.arena.Prince.EDGE,"新版档位")
    check(duel.speed==0.5 and duel.records.size()==2 and duel.records[1].crit,"慢放与片段")


func run() -> void:
    var main := Scene.instantiate()
    root.add_child(main)
    await process_frame
    game = main.session
    var rng := game.rng.state
    var hud := game.hud
    var arena := game.arena
    click("gallery")
    await create_timer(0.25).timeout
    click("arena_speed")
    click("arena_mount")
    verify(1,"艾德里安","晨誓")
    click("arena_play")
    playing(1)
    game.duel.skip()
    key(KEY_LEFT)
    key(KEY_DOWN)
    key(KEY_DOWN)
    key(KEY_DOWN)
    key(KEY_ENTER)
    verify(2,"罗兰","守誓者")
    pad(JOY_BUTTON_DPAD_DOWN)
    pad(JOY_BUTTON_A)
    playing(2)
    game.duel.skip()
    pad(JOY_BUTTON_DPAD_UP)
    pad(JOY_BUTTON_A)
    verify(11,"凯尔","铁剑")
    key(KEY_DOWN)
    key(KEY_ENTER)
    playing(11)
    game.duel.skip()
    click("arena_sword")
    click("arena_actor")
    click("arena_model")
    check(arena.model==1 and arena.actor==1,"王子旧版")
    click("arena_play")
    check(game.duel.prince.density==160,"旧版播放")
    game.duel.skip()
    for i in 8: click("arena_actor")
    check(arena.actor==9 and arena.model==0,"常规罗兰不继承旧版")
    click("arena_mount")
    check(Puppet.mount_id(arena.fighter())>=0,"允许骑乘")
    click("demo_bow")
    check(game.duel.units[0].kind=="bow","武器即播")
    game.duel.skip()
    var display := Display.new()
    main.add_child(display)
    display.attach(game)
    display.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
    display.configure({"external":Vector2i(1280,720)})
    display.preferences(true,false,true,false,1)
    touch(display,"arena_sword")
    verify(11,"凯尔","铁剑")
    for action: String in hud.active:
        var face := display.secondary
        check(face.target(face.buttons[action].get_center())==action,action+" 触控")
        var rect: Rect2 = hud.buttons[action].get_rect()
        for other: String in hud.active:
            if other!=action:
                check(not rect.intersects(hud.buttons[other].get_rect()),action+" 主屏重叠")
    if DisplayServer.get_name()!="headless":
        await process_frame
        await RenderingServer.frame_post_draw
        check(root.get_texture().get_image().save_png("user://m19-menu.png")==OK,"主屏截图")
        check(display.secondary_texture().get_image().save_png("user://m19-panel.png")==OK,"副屏截图")
    touch(display,"arena_play")
    playing(11)
    touch(display,"@skip")
    touch(display,"arena_sword")
    verify(1,"艾德里安","晨誓")
    check(arena.model==1,"保留王子旧版")
    touch(display,"arena_sword")
    verify(2,"罗兰","守誓者")
    touch(display,"arena_play")
    playing(2)
    touch(display,"@skip")
    touch(display,"back")
    check(not hud.gallery and not game.duel.visible and game.rng.state==rng,"退出与随机流")
    print("M19_ARENA failures=",failures)
    quit(int(failures>0))
