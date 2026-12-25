extends SceneTree

const Scene = preload("res://scenes/start.tscn")
const Match = preload("res://campaign/match.gd")
const Prince = preload("res://battle/duel/prince.gd")
const Rhythm = preload("res://battle/duel/rhythm.gd")
const IDS := [1,3,4,5,14,7,10,26]
const Arena = preload("res://arena/selector.gd")
const CUTS := [["strike","second"],["strike","follow"],["critical","draw"],
    ["critical","finish"],["strike","miss"],["strike","","riposte"]]
const CLOSE := ["cool","critical","boss","tired","somber"]
var fails := 0
var picture := false
var folder := ""
var frame := 0


func _initialize() -> void:
    call_deferred("run")


func check(ok: bool, msg: String) -> void:
    if not ok:
        push_error(msg)
        fails += 1


func capture(key: String) -> void:
    await RenderingServer.frame_post_draw
    var image := root.get_texture().get_image()
    check(image.save_png(folder+"/"+key+".png")==OK,key)


func run() -> void:
    picture = DisplayServer.get_name()!="headless"
    var movie := picture and "--reel" in OS.get_cmdline_user_args()
    folder = ProjectSettings.globalize_path("user://m19b")
    DirAccess.make_dir_recursive_absolute(folder)
    var main := Scene.instantiate()
    root.add_child(main)
    await process_frame
    var game: Match = main.session
    var duel := game.duel
    var hud := game.hud
    var rng := game.rng.state
    hud.choose("gallery")
    await create_timer(0.35).timeout
    hud.choose("arena_mount")
    var count := 0
    for i in IDS.size():
        var kind: String = Arena.KINDS[i]
        if OS.get_cmdline_user_args().has("--only") and not OS.get_cmdline_user_args().has(kind): continue
        hud.choose("arena_pair")
        hud.choose("demo_"+kind)
        var u := game.arena.fighter()
        check(u.id==IDS[i] and u.kind==kind,kind+" 演员")
        if not duel.prince.modern() or duel.prince.hero!=u.id:
            push_error(kind+" 图集缺失或错误回退")
            quit(1)
            return
        var art := duel.prince
        print(kind," ",u.name," pages=",art.pages.size())
        check(art.data.CLIPS==Prince.Edge.CLIPS and art.data.FRAMES.size()==757,kind+" 动作库")
        for key: String in art.data.CLIPS:
            var span: Array = art.data.CLIPS[key]
            var tip := art.tip_at(key,0.6,duel.ACTOR_SCALE)
            check(tip.is_finite() and span[1]>1,key)
        for key: String in ["follow","second","miss","draw","finish"]:
            var crit := key in ["draw","finish"]
            var end := int(art.data.CLIPS["critical" if crit else "strike"][0])+(47 if crit else 39)
            var start := int(art.data.CLIPS[key][0])
            check(art.data.FRAMES[start]==art.data.FRAMES[end],kind+" 接帧 "+key)
            check(art.data.TRACE[start]==art.data.TRACE[end],kind+" 轨迹 "+key)
        for k in 11:
            if k>0:
                hud.choose("arena_follow" if k<6 else "arena_defeat")
                hud.choose("arena_play")
            var initial := hash(game.arena.sample().events)
            check(duel.visible and duel.players.has(u.id),kind+" 播放入口")
            if k<6:
                var actual := []
                for beat in duel.beats:
                    actual.append(beat.cut)
                    if beat.cut=="" or kind=="sword": continue
                    if kind in ["lance","axe","fist"]:
                        var reach := art.tip_at(beat.cut,0.6,duel.ACTOR_SCALE)
                        check(absf(beat.planted.y-beat.planted.x-reach.x-22)<5,kind+" 触点 "+beat.cut)
                    check(is_equal_approx(beat.phase(beat.contact),Rhythm.IMPACT),kind+" 停顿")
                check(actual==CUTS[k],kind+" 追击顺序")
            else:
                check(duel.victory==CLOSE[k-6],kind+" 收势")
            if movie and k==0:
                while duel.visible:
                    await capture("%05d"%frame)
                    frame += 1
                    await process_frame
            elif picture and k in [0,6]:
                duel.set_process(false)
                var beat: Rhythm = duel.beats[0]
                var samples := [beat.cue-0.1,beat.contact] if k==0 else [duel.victory_start+duel.victory_duration*0.95]
                if k==0:
                    var second: Rhythm = duel.beats[1]
                    samples.append(lerpf(second.cue,second.contact,0.6))
                    samples.append(second.contact)
                    if kind=="bow":
                        var loose := beat.contact-minf(0.16,(beat.contact-beat.cue)*0.3)
                        samples.append(loose-0.018)
                        samples.append(loose+0.018)
                for j in samples.size():
                    duel.elapsed = samples[j]
                    duel.queue_redraw()
                    await process_frame
                    await capture("%s-%d-%d"%[kind,k,j])
            duel.skip()
            check(hash(duel.records)==initial and game.rng.state==rng,kind+" 试演污染战局")
            count += 1
        var sample := game.arena.sample()
        duel.play(game.board,sample.a,sample.b,sample.events,false,false)
        check(duel.players.has(u.id),kind+" 实战入口")
        duel.skip()
        u.mounted = true
        # 演武场可显式覆盖职业默认坐骑，战役不带此标记。
        u.erase("on_foot")
        art.select_actor(u,Prince.EDGE)
        check(not art.modern(),kind+" 骑乘回退")
    if fails==0: print("M19B_OK cases=",count," reel=",frame)
    quit(int(fails>0))
