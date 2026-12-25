extends SceneTree

const Scene = preload("res://scenes/start.tscn")
const Match = preload("res://campaign/match.gd")
var failed := false


func _initialize() -> void:
    run.call_deferred()


func check(ok: bool, note: String) -> void:
    if not ok:
        failed = true
        push_error(note)


func shot(tag: String) -> void:
    if DisplayServer.get_name()=="headless": return
    await RenderingServer.frame_post_draw
    check(root.get_texture().get_image().save_png("user://c18-"+tag+".png")==OK,tag)


func run() -> void:
    var scene := Scene.instantiate()
    root.add_child(scene)
    await process_frame
    var game: Match = scene.session
    var duel := game.duel
    var hud := game.hud
    var saved := game.rng.state
    hud.choose("gallery")
    hud.choose("arena_defeat")
    await create_timer(0.35).timeout
    await shot("menu")
    var contact := 0.0
    var events := 0
    for density: int in [160,192,0,128]:
        game.arena.model = game.arena.HEIGHTS.find(density)
        hud.choose("arena_play")
        duel.set_process(false)
        check(duel.prince.density==density,"图集档位")
        var beat := duel.beats[0]
        check(is_equal_approx(beat.start,0.45) and beat.advance(beat.phase(0.44))==0,"开场对峙")
        if density==160:
            contact = beat.contact
            events = hash(duel.records)
        check(contact==beat.contact and hash(duel.records)==events,"新旧判定")
        if density:
            var data: GDScript = duel.Prince.DATA[density]
            check(data.FRAMES.size()==563 and data.CLIPS.size()==14,"全片段")
            for cell: Array in data.FRAMES:
                var page: Texture2D = duel.prince.pages[cell[6]]
                check(cell[0]+cell[2]<=page.get_width() and cell[1]+cell[3]<=page.get_height(),"图集边界")
        for time: float in [0.22,beat.contact,duel.victory_start+duel.victory_duration*0.91]:
            duel.elapsed = time
            duel.queue_redraw()
            await shot(str(density)+("-idle" if time<beat.contact else ("-hit" if time==beat.contact else "-end")))
        duel.skip()
        hud.choose("arena_model")
    for key: String in ["arena_follow","arena_counter","arena_critical","arena_block","arena_dodge"]:
        hud.choose(key)
        hud.choose("arena_play")
        check(duel.visible,key)
        while duel.visible: await process_frame
    hud.choose("arena_mount")
    hud.choose("arena_mount")
    check("arena_model" not in hud.active,"骑乘隐藏")
    hud.choose("arena_play")
    check(duel.prince.density==0,"骑乘回退")
    duel.skip()
    hud.choose("back")
    check(saved==game.rng.state,"演武不改随机流")
    game.arena.mount = 1
    var sample := game.arena.sample()
    duel.play(game.board,sample.a,sample.b,sample.events,false,false)
    check(is_equal_approx(duel.beats[0].start,duel.ENTER+0.45),"实战转场后对峙")
    duel.skip()
    var cached := duel.prince.standard
    duel.prince.prepare(0)
    duel.prince.prepare(duel.Prince.EDGE)
    check(cached!=null and cached==duel.prince.pages[0],"复用默认档")
    for damage in [-1,0,3,100]:
        var reply := game.arena.strike(sample.b,sample.a,maxi(0,damage),false,damage>=0)
        duel.play(game.board,sample.a,sample.b,[reply],false,true)
        var beat := duel.beats[0]
        duel.elapsed = beat.release+0.12
        duel.queue_redraw()
        await shot("react%d"%damage)
        duel.skip()
    if not failed: print("M18C_OK")
    quit(int(failed))
