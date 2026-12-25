extends SceneTree

const Scene = preload("res://scenes/start.tscn")
const Match = preload("res://campaign/match.gd")
const Display = preload("res://mobile/display.gd")
const Arena = preload("res://arena/selector.gd")
var failures := 0


func _initialize() -> void:
    run.call_deferred()


func check(ok: bool, context: String) -> void:
    if not ok:
        failures += 1
        push_error(context)


func verify_samples() -> void:
    var arena := Arena.new()
    var expected := [["普攻","普攻"],["暴击","普攻"],["暴击","暴击"],
        ["落空","普攻"],["普攻","反击","暴击"]]
    for id: int in [1,3,4,5,14,7,10,26,2]:
        arena.select("arena_actor")
        for weapon in 8:
            arena.weapon = weapon
            arena.select("arena_normal")
            for sequence: Array in expected:
                arena.select("arena_follow")
                var sample := arena.sample()
                var a: Dictionary = sample.a
                var b: Dictionary = sample.b
                check(a.id==id and a.kind==Arena.KINDS[weapon],"角色与武器")
                check(a.max_hp>=a.hp and b.max_hp>=b.hp,"生命上限")
                var actual := []
                for event: Dictionary in sample.events:
                    var counter: bool = event.source==b.id
                    var victim: Dictionary = a if counter else b
                    check(event.target==victim.id and event.source in [a.id,b.id],"攻守双方")
                    actual.append("反击" if counter else ("落空" if not event.hit else ("暴击" if event.crit else "普攻")))
                    check(event.hit==(event.damage>0),"命中与伤害")
                    victim.hp -= event.damage
                    check(victim.hp>0,"提前击倒")
                check(actual==sequence,str(actual))
            arena.select("arena_follow")
            check(arena.follow_index==0,"追击循环")
    arena.select("arena_actor")
    check(arena.actor==0,"恢复随武器")


func capture(tag: String) -> void:
    if DisplayServer.get_name()!="headless":
        await RenderingServer.frame_post_draw
        var path := "user://theatre-"+tag+".png"
        check(root.get_texture().get_image().save_png(path)==OK,path)
        print(ProjectSettings.globalize_path(path))


func run() -> void:
    verify_samples()
    var main := Scene.instantiate()
    root.add_child(main)
    await process_frame
    var game: Match = main.session
    var hud := game.hud
    var arena := game.arena
    hud.choose("gallery")
    await create_timer(0.25).timeout
    check(hud.active.size()==22 and "arena_model" in hud.active,"兼容旧键")
    for i in 9:
        hud.choose("arena_actor")
    check(arena.fighter().name=="罗兰","罗兰")
    for code: Key in [KEY_RIGHT,KEY_UP,KEY_UP,KEY_ENTER,KEY_ENTER]:
        for down in [true,false]:
            var key := InputEventKey.new()
            key.keycode = code
            key.pressed = down
            root.push_input(key,true)
    check(arena.follow_index==1,"键盘")
    for down in [true,false]:
        var pad := InputEventJoypadButton.new()
        pad.button_index = JOY_BUTTON_A
        pad.pressed = down
        root.push_input(pad,true)
    check(arena.follow_index==2,"手柄")
    for down in [true,false]:
        var mouse := InputEventMouseButton.new()
        mouse.position = hud.buttons.arena_follow.get_rect().get_center()
        mouse.button_index = MOUSE_BUTTON_LEFT
        mouse.pressed = down
        root.push_input(mouse,true)
    check(arena.follow_index==3,"鼠标")
    var display := Display.new()
    main.add_child(display)
    display.attach(game)
    display.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
    display.configure({"external":Vector2i(1280,720)})
    display.preferences(true,false,true,false,1)
    var face := display.secondary
    var point: Vector2 = face.transform*face.buttons.arena_follow.get_center()
    for down in [true,false]:
        var touch := InputEventScreenTouch.new()
        touch.position = point
        touch.pressed = down
        display.secondary_touch(touch,display.generation)
    check(arena.follow_index==4 and "5/5" in hud.buttons.arena_follow.text,"触屏")
    await process_frame
    await capture("menu")
    if DisplayServer.get_name()!="headless":
        check(display.secondary_texture().get_image().save_png("user://theatre-panel.png")==OK,"副屏")
    hud.choose("arena_play")
    var duel := game.duel
    duel.set_process(false)
    check(duel.visible and duel.records.size()==3 and duel.records.back().crit,"反击后暴击追击")
    duel.elapsed = duel.beats.back().contact+0.03
    duel._process(0)
    await capture("critical")
    duel._process(60)
    check(not duel.visible and arena.follow_index==4,"播放结束")
    print("M18_THEATRE failures=",failures)
    quit(int(failures>0))
