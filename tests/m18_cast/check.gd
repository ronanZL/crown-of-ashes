extends SceneTree

const Scene = preload("res://scenes/start.tscn")
const Match = preload("res://campaign/match.gd")
const Faces = preload("res://assets/portraits/atlas.gd")
const Story = preload("res://direction/story.gd")
const Chapters = preload("res://content/chapters.gd")
const Surface = preload("res://mobile/surface.gd")
var failures := 0


func _initialize() -> void:
    run.call_deferred()


func check(ok: bool, label: String) -> void:
    if not ok:
        failures += 1
        push_error(label)


func click(b: Button) -> void:
    for down in [true,false]:
        var ev := InputEventMouseButton.new()
        ev.position = b.get_rect().get_center()
        ev.button_index = MOUSE_BUTTON_LEFT
        ev.pressed = down
        root.push_input(ev,true)


func shot(tag: String) -> void:
    if DisplayServer.get_name()!="headless":
        await RenderingServer.frame_post_draw
        var path := "user://m18-"+tag+".png"
        check(root.get_texture().get_image().save_png(path)==OK,path)
        print(ProjectSettings.globalize_path(path))


func run() -> void:
    var main := Scene.instantiate()
    root.add_child(main)
    await process_frame
    var game: Match = main.session
    var h := game.hud
    var duel := game.duel
    var rng := game.rng.state
    var initial := game.board.transform
    var cells := {}
    for i in range(1,Faces.COUNT+1):
        for mood: String in Faces.EXPRESSIONS:
            var tex := Faces.display(i,mood,false) as AtlasTexture
            check(tex==Faces.display(i,mood,false) and tex.filter_clip,"缓存")
            check(Rect2(Vector2.ZERO,tex.atlas.get_size()).encloses(tex.region),"分格范围")
            cells[str(i)+str(tex.region)] = true
    check(cells.size()==306 and Faces.display(6)!=Faces.portrait(6) and Faces.display(35)==null and Faces.display(0)==null,"独立分格和回退")
    var first: Dictionary = Chapters.chapter(0)
    check(Story.emotion(first.intro[1],true,0)=="resolve" and Story.emotion(first.intro[1],true,1)=="shock" and Story.emotion(first.intro[1],true,-1)=="tense","宣誓转折")
    check(Story.emotion(first.outro[1],false,1)=="shock" and Story.emotion(first.outro[1],false,2)=="grief","听者反应")
    await create_timer(0.24).timeout
    await shot("title")
    click(h.buttons.folio)
    await process_frame
    check(h.folio.opened,"画廊")
    var panel := Surface.new()
    panel.game = game
    panel.place(Surface.FULL,"panel")
    panel.compose()
    for key: String in h.active:
        check(panel.target(panel.buttons[key].get_center())==key,"下屏 "+key)
    panel.free()
    for hero in range(1,6):
        check(h.folio.hero==hero,"切换人物")
        await shot("hero%d"%hero)
        for j in 8:
            click(h.buttons.folio_mood)
            check(h.folio.expression==(j+1)%8,"切换神态")
        for j in h.folio.SCENES.size():
            click(h.buttons.folio_play)
            duel.set_process(false)
            check(duel.visible and duel.demo and duel.units[0].id==hero,"试演")
            var last = duel.beats.back()
            if j==0:
                check(last.follow and last.tier>0,"追击暴击")
                duel.elapsed = lerpf(last.start,last.cue,0.52)
                duel.queue_redraw()
                await shot("crit%d"%hero)
            if j==2:
                check(last.chain_mode=="double" and last.cue-last.start<0.3,"连暴收束")
            if j==3:
                check(last.chain_mode=="riposte" and not last.follow,"防守后再攻")
            if j==4:
                check(last.chain_mode=="miss" and last.follow,"挥空后衔接")
            if j==6:
                check(last.follow and last.tier==0 and duel.beats[0].tier>0,"暴击接普攻")
            if j in [0,1,5]:
                duel.elapsed = lerpf(last.cue,last.contact,0.61)
                duel.queue_redraw()
                await shot("pose%d-%d"%[hero,j])
            if j%2==0:
                duel.skip()
            else:
                duel._process(60)
            check(not duel.visible and h.folio.opened,"结束恢复")
            click(h.buttons.folio_scene)
        click(h.buttons.folio_next)
    check(game.rng.state==rng and game.army.is_empty() and initial==game.board.transform,"战役隔离")
    for down in [true,false]:
        var pad := InputEventJoypadButton.new()
        pad.button_index = JOY_BUTTON_B
        pad.pressed = down
        root.push_input(pad,true)
    check(not h.folio.opened,"手柄退出")
    var v: Dictionary = h.view.duplicate(true)
    v.merge({"mode":"dialogue","chapter":0,"title":first.title,"page":"2 / 10","opening":true,"speech":first.intro[1]},true)
    h.refresh(v)
    await create_timer(0.24).timeout
    h.speech_start = h.pulse-1.05
    h.queue_redraw()
    await shot("story")
    v = v.duplicate(true)
    v.merge({"opening":false,"page":"2 / 3","speech":first.outro[1]},true)
    h.refresh(v)
    check(h.speech_start==h.pulse,"翻页重置情绪计时")
    h.speech_start = h.pulse-1.15
    await shot("news")
    print("M18_CAST failures=",failures)
    quit(int(failures>0))
