extends SceneTree

const Scene = preload("res://scenes/start.tscn")
const Match = preload("res://campaign/match.gd")
var game: Match
var frame := 0
var failed := false

func _initialize() -> void:
    call_deferred("run")

func check(ok: bool,note: String) -> void:
    if not ok:
        push_error(note)
        failed = true

func run() -> void:
    var main := Scene.instantiate()
    root.add_child(main)
    await process_frame
    game = main.session
    var lab := game.lab
    var duel := game.duel
    var args := OS.get_cmdline_user_args()
    var movie := "--reel" in args
    var window := DisplayServer.get_name()!="headless"
    var rng := game.rng.state
    game.hud.choose("gallery")
    await create_timer(0.35).timeout
    lab.hero = 1
    lab.riding = true
    lab.enemy = 1
    lab.action = 2
    game.hud.choose("study_motion")
    check(game.mode=="lab" and lab.visible and duel.visible,"入口")
    if window: DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://study"))
    var cases := [[1,1,2,false],[1,1,4,false],[0,0,5,false],[2,2,2,false],[3,3,3,false],
        [1,4,5,true],[2,5,7,true],[0,2,6,true],[1,1,7,false],[3,3,1,false],[0,0,4,true],[0,6,2,true],[1,7,5,true],[2,8,6,true],[3,9,3,true]]
    if "--proto" in args: cases.resize(2)
    for i in cases.size():
        var row: Array = cases[i]
        lab.hero = row[0]
        lab.riding = i!=7
        lab.enemy = row[1]
        lab.action = row[2]
        lab.reversed = row[3]
        lab.rank_index = i%4
        if i>0: lab._choose("play")
        duel.lab_paused = true
        var a: Dictionary = duel.units[0]
        var b: Dictionary = duel.units[1]
        var before := duel.records.duplicate(true)
        var beat := duel.beats[0]
        check(duel.company.has(b.id) and (not lab.riding or duel.company.has(a.id)),"缺图 "+str(i))
        if failed:
            quit(1)
            return
        check(duel.company[b.id].riding==(lab.enemy>=6),"敌方骑乘")
        check(duel.company[b.id].grade==lab.rank_index,"军阶")
        if lab.riding:
            check(duel.company[a.id].riding and duel.company[a.id].pages.size()<=2,"骑手")
        if lab.action==4: check(beat.guard_point!=Vector2.ZERO,"招架")
        if i==0:
            check(beat.distance>250 and beat.withdraw<0 and beat.entry>0,"骑枪冲击")
            duel.elapsed=0
            lab._choose("next")
            check(is_equal_approx(duel.elapsed,1.0/60),"单帧")
            lab._choose("prev")
            check(duel.elapsed==0,"回看")
        for moment: float in [0.0,beat.start+beat.entry*0.5,beat.cue,beat.contact-0.10,beat.contact,beat.release+0.09,beat.recovery,duel.ending]:
            duel.elapsed = moment
            duel.queue_redraw()
            await process_frame
        if window:
            if i==0:
                await shot(beat.contact,"panel")
                lab._choose("hide")
            await shot(beat.contact,"hit"+str(i))
            await shot(beat.release+0.14,"stop"+str(i))
            if movie and i<9:
                for j in ceili(60*(duel.ending+0.16)):
                    await shot(j/60.0,"%05d"%frame,true)
                    frame += 1
        check(duel.records==before and game.rng.state==rng,"演示污染战役")
    lab.close()
    check(not duel.visible and not duel.lab_hidden and not duel.lab_paused and game.mode=="menu" and game.hud.gallery,"退出")
    check(duel.company.is_empty(),"释放图集")
    if not failed: print("M19E_OK ",cases.size()," reel=",frame)
    quit(int(failed))

func shot(at: float, name: String, jpg := false) -> void:
    game.duel.elapsed = at
    game.duel.queue_redraw()
    await RenderingServer.frame_post_draw
    var image := root.get_texture().get_image()
    var path := "user://study/"+name
    check((image.save_jpg(path+".jpg",0.97) if jpg else image.save_png(path+".png"))==OK,name)
    await process_frame
