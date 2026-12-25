extends SceneTree

const Scene = preload("res://scenes/start.tscn")
const Match = preload("res://campaign/match.gd")
const Rhythm = preload("res://battle/duel/rhythm.gd")
const IDS := [1,2,11,3,4,5,14,7,10,26]
var failures := 0
var frame := 0
var folder: String


func _initialize() -> void:
    call_deferred("run")


func expect(ok: bool, title: String) -> void:
    if not ok:
        push_error(title)
        failures += 1


func shot(label: String) -> void:
    await RenderingServer.frame_post_draw
    expect(root.get_texture().get_image().save_png(folder+"/"+label+".png")==OK,label)


func run() -> void:
    folder = ProjectSettings.globalize_path("user://m19c")
    DirAccess.make_dir_recursive_absolute(folder)
    var picture := DisplayServer.get_name()!="headless"
    var movie := picture and "--reel" in OS.get_cmdline_user_args()
    var main := Scene.instantiate()
    root.add_child(main)
    await process_frame
    var game: Match = main.session
    var hud := game.hud
    var duel := game.duel
    var rng := game.rng.state
    hud.choose("gallery")
    await create_timer(0.35).timeout
    hud.choose("arena_mount")
    var timings := {}
    var clips := 0
    for i in IDS.size():
        var id: int = IDS[i]
        if i in [1,2,3]:
            hud.choose("arena_sword")
        var kind: String = game.arena.KINDS[maxi(0,i-2)]
        var prep: Array[float] = []
        for scene in ["pair","follow","defeat"]:
            hud.choose("arena_"+scene)
            hud.choose("demo_"+kind)
            var sample := game.arena.sample()
            var expected := hash(sample.events)
            expect(duel.visible and duel.prince.hero==id and duel.prince.modern(),str(id)+" 图集")
            var first: Rhythm = duel.beats[0]
            var tempo := Rhythm.Style.tempo(id)
            expect(is_equal_approx(first.contact-first.cue,Rhythm.PROFILES[kind][0]*tempo.x),kind+" 起手")
            expect(first.phase(first.contact)==first.phase(first.release),kind+" 卡肉")
            if scene=="pair":
                prep.append(first.contact-first.cue)
                var other: Rhythm = duel.beats[1]
                expect(other.cut=="second" and first.linked and other.start==first.end,kind+" 暴击追击")
                prep.append(other.contact-other.cue)
            elif scene=="follow":
                prep.append(duel.beats[1].contact-duel.beats[1].cue)
            else:
                expect(duel.victory=="cool" and duel.victory_duration>=1.16,kind+" 胜姿")
            if movie and (scene=="pair" or (scene=="defeat" and i<3)):
                while duel.visible:
                    await shot("%05d"%frame)
                    frame += 1
                    await process_frame
            else:
                duel.skip()
            expect(hash(duel.records)==expected and game.rng.state==rng,kind+" 试演不改战局")
            clips += 1
        timings[id] = prep
        print("ACTOR ",id," ",prep)
        if picture and i<3:
            await process_frame
            await shot("menu%d"%id)
        var sample := game.arena.sample()
        var before := hash(sample)
        duel.play(game.board,sample.a,sample.b,sample.events,false,false)
        var beat: Rhythm = duel.beats[0]
        expect(is_equal_approx(beat.contact-beat.cue,prep[0]),kind+" 战役节奏")
        duel.skip()
        expect(before==hash(sample),kind+" 战役只读")
    for i in 3:
        expect(timings[11][i]<timings[1][i] and timings[1][i]<timings[2][i],"三剑士出招节奏")
    if failures==0: print("M19C_OK ",clips," reel=",frame)
    quit(int(failures>0))
