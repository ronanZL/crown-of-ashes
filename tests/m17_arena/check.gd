extends SceneTree

const Match = preload("res://campaign/match.gd")
const Scene = preload("res://scenes/start.tscn")
const Display = preload("res://mobile/display.gd")
const Surface = preload("res://mobile/surface.gd")
const Puppet = preload("res://battle/duel/puppet.gd")
var failures := 0


func _initialize() -> void:
    run.call_deferred()


func check(ok: bool, context: String) -> void:
    if not ok:
        failures += 1
        push_error(context)


func pad(code: JoyButton) -> void:
    for down in [true,false]:
        var event := InputEventJoypadButton.new()
        event.button_index = code
        event.pressed = down
        root.push_input(event,true)


func click(button: Button) -> void:
    for down in [true,false]:
        var event := InputEventMouseButton.new()
        event.position = button.get_rect().get_center()
        event.button_index = MOUSE_BUTTON_LEFT
        event.pressed = down
        root.push_input(event,true)


func capture(tag: String) -> void:
    if DisplayServer.get_name()!="headless":
        await RenderingServer.frame_post_draw
        var path := "user://arena-"+tag+".png"
        check(root.get_texture().get_image().save_png(path)==OK,path)
        print(ProjectSettings.globalize_path(path))


func touch(display: Display, key: String) -> void:
    var face := display.secondary
    if not face.buttons.has(key):
        check(false,"触摸按钮缺失 "+key)
        return
    var point: Vector2 = face.transform*face.buttons[key].get_center()
    for down in [true,false]:
        var event := InputEventScreenTouch.new()
        event.position = point
        event.pressed = down
        display.secondary_touch(event,display.generation)


func run() -> void:
    var main := Scene.instantiate()
    root.add_child(main)
    await process_frame
    var game: Match = main.session
    var hud := game.hud
    var arena := game.arena
    var duel := game.duel
    var initial := game.board.transform
    var rng := game.rng.state
    var speed := game.fast
    if "preview_speed" in duel:
        duel.set("preview_speed",0.75)
    var previous: Variant = duel.get("preview_speed")
    click(hud.buttons.gallery)
    await create_timer(0.25).timeout
    check(hud.gallery and hud.active.size()==22 and "arena_model" in hud.active,"入口")
    var panel := Surface.new()
    panel.game = game
    panel.place(Surface.FULL,"panel")
    panel.compose()
    for key: String in hud.active:
        var rect: Rect2 = hud.buttons[key].get_rect()
        check(Surface.FULL.encloses(rect) and rect.size.y>=48,key)
        check(panel.target(panel.buttons[key].get_center())==key,"下屏 "+key)
        for other: String in hud.active:
            if key!=other:
                check(not rect.intersects(hud.buttons[other].get_rect()),key+" / "+other)
    panel.free()
    pad(JOY_BUTTON_DPAD_RIGHT)
    pad(JOY_BUTTON_DPAD_DOWN)
    pad(JOY_BUTTON_A)
    check(arena.scene==1,"手柄选择普攻")
    await capture("menu")
    click(hud.buttons.arena_actor)
    click(hud.buttons.arena_mount)
    click(hud.buttons.arena_speed)
    check(arena.actor==1 and arena.mount==1 and arena.slow,"鼠标配置")
    click(hud.buttons.arena_play)
    check(duel.visible and duel.speed==0.5,"慢动作")
    duel.skip()
    check(duel.get("preview_speed")==previous,"跳过恢复")
    arena.actor = 0
    for i in 8:
        arena.mount = i%5
        for key: String in arena.SCENE_KEYS:
            hud.choose("arena_"+key)
            hud.choose("demo_"+arena.KINDS[i])
            duel.set_process(false)
            var a: Dictionary = duel.units[0]
            var b: Dictionary = duel.units[1]
            check(a.id==arena.HEROES[i] and a.kind==arena.KINDS[i],key)
            if arena.mount!=0:
                check((Puppet.mount_id(a)>=0)==(arena.mount>1),"骑乘")
            var e: Dictionary = duel.records[0]
            match key:
                "pair": check(duel.records.size()==2 and duel.records[1].crit,key)
                "normal": check(not e.crit and e.hit and e.damage>0,key)
                "critical": check(e.crit,key)
                "dodge": check(not e.hit,key)
                "block": check(e.hit and e.damage==0,key)
                "counter": check(duel.beats[1].counter,key)
                "follow": check(duel.beats[1].follow,key)
                "defeat": check(e.damage==b.hp,key)
            duel.elapsed = duel.beats.back().contact+0.03
            duel._process(0)
            if key=="counter" and i==3:
                await capture("counter")
            if DisplayServer.get_name()!="headless":
                await RenderingServer.frame_post_draw
            duel._process(60)
            check(not duel.visible and duel.get("preview_speed")==previous,"自然结束恢复")
    check(game.fast==speed and game.rng.state==rng and game.army.is_empty() and game.board.transform==initial,"隔离")
    pad(JOY_BUTTON_B)
    check(not hud.gallery,"返回")
    var display := Display.new()
    main.add_child(display)
    display.attach(game)
    display.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
    display.configure({"external":Vector2i(1280,720)})
    display.preferences(true,false,true,false,1)
    touch(display,"gallery")
    touch(display,"arena_block")
    touch(display,"arena_speed")
    check(arena.scene==4 and not arena.slow,"副屏配置")
    if DisplayServer.get_name()!="headless":
        await process_frame
        await RenderingServer.frame_post_draw
        check(display.secondary_texture().get_image().save_png("user://arena-panel.png")==OK,"下屏截图")
    touch(display,"demo_staff")
    check(duel.visible and duel.speed==1.0 and duel.records[0].damage==0,"副屏播放")
    touch(display,"@skip")
    touch(display,"back")
    check(not duel.visible and not hud.gallery,"副屏跳过与返回")
    print("M17_ARENA failures=",failures)
    quit(int(failures>0))
