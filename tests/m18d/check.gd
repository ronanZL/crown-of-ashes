extends SceneTree

const Scene = preload("res://scenes/start.tscn")
const Match = preload("res://campaign/match.gd")
const Prince = preload("res://battle/duel/prince.gd")
const EXPECT := [["strike"],["strike","second"],["strike","follow"],["critical","draw"],
    ["critical","finish"],["strike","miss"],["strike","","riposte"]]
var failures := 0


func _initialize() -> void:
    run.call_deferred()


func check(ok: bool, label: String) -> void:
    if not ok:
        push_error(label)
        failures += 1


func shot(tag: String) -> void:
    if DisplayServer.get_name()=="headless": return
    await RenderingServer.frame_post_draw
    check(root.get_texture().get_image().save_png("user://d18-"+tag+".png")==OK,tag)


func run() -> void:
    var main := Scene.instantiate()
    root.add_child(main)
    await process_frame
    var game: Match = main.session
    var hud := game.hud
    var duel := game.duel
    var rng := game.rng.state
    hud.choose("gallery")
    await create_timer(0.35).timeout
    check("斜砍" in hud.buttons.demo_sword.text,"新剑招")
    await shot("menu")
    for i in EXPECT.size():
        hud.choose("arena_normal" if i==0 else ("arena_pair" if i==1 else "arena_follow"))
        var original := hash(game.arena.sample().events)
        hud.choose("arena_play")
        duel.set_process(false)
        check(duel.prince.modern() and duel.beats.size()==EXPECT[i].size(),"组合 %d"%i)
        for j in duel.beats.size():
            var beat := duel.beats[j]
            check(beat.cut==EXPECT[i][j],"片段 %d / %d"%[i,j])
            check(beat.linked==(j==0 and i in [1,2,3,4,5]),"连续")
            if beat.cut=="": continue
            if beat.thrust():
                check(is_equal_approx(beat.contact-beat.cue,0.6),"蓄力时长")
                check(beat.release-beat.contact>=0.17,"突刺定帧")
            check(beat.phase(beat.contact)==beat.phase(beat.release),"命中定格")
            for p: float in [0.60,1.0]:
                duel.elapsed = lerpf(beat.cue,beat.contact,p)
                duel.queue_redraw()
                if i==0 or j>0: await shot("%s-%d"%[beat.cut,roundi(p*100)])
        duel.skip()
        check(hash(duel.records)==original and game.rng.state==rng,"只读事件")
    hud.choose("arena_model")
    hud.choose("arena_normal")
    hud.choose("arena_play")
    check(duel.prince.density==160 and duel.beats[0].cut=="","旧版")
    duel.skip()
    hud.choose("arena_model")
    hud.choose("arena_speed")
    for key in ["arena_normal","arena_critical"]:
        hud.choose(key)
        hud.choose("arena_play")
        duel.set_process(false)
        check(duel.prince.density==Prince.SILHOUETTE and duel.speed==0.5,"剪影慢放")
        duel.elapsed = duel.beats[0].contact
        duel.queue_redraw()
        await shot("sil-"+key)
        duel.skip()
    check(duel.sample_height==Prince.EDGE,"试演复位")
    for cell: Array in Prince.Edge.FRAMES:
        var page: Texture2D = duel.prince.pages[cell[6]]
        check(cell[0]+cell[2]<=page.get_width() and cell[1]+cell[3]<=page.get_height(),"边界")
    var sample := game.arena.sample()
    duel.play(game.board,sample.a,sample.b,sample.events,false,false)
    check(duel.prince.density==Prince.EDGE and duel.beats[0].cut=="critical","战役")
    duel.skip()
    if failures==0: print("M18D_OK 7 routes ",Prince.Edge.FRAMES.size()," frames")
    quit(int(failures>0))
