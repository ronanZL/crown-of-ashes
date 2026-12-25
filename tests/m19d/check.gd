extends SceneTree

const Scene = preload("res://scenes/start.tscn")
const Match = preload("res://campaign/match.gd")
const Rhythm = preload("res://battle/duel/rhythm.gd")
const Reactions = preload("res://battle/duel/reactions.gd")
const Prince = preload("res://battle/duel/prince.gd")
const IDS := [1,2,11,3,4,5,14,7,10,26]
const SHOW := [5,3,7,1,8,6,2,4,9,1]
var failed := false
var frame := 0
var game: Match


func _initialize() -> void:
    call_deferred("run")


func check(ok: bool, msg: String) -> void:
    if not ok:
        failed = true
        push_error(msg)


func run() -> void:
    var root_scene := Scene.instantiate()
    root.add_child(root_scene)
    await process_frame
    game = root_scene.session
    var duel := game.duel
    var arena := game.arena
    var hud := game.hud
    hud.choose("gallery")
    await create_timer(0.35).timeout
    hud.choose("arena_mount")
    var picture := DisplayServer.get_name()!="headless"
    var movie := picture and "--reel" in OS.get_cmdline_user_args()
    if picture: DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://defense"))
    var seen := {}
    var rng := game.rng.state
    var count := 0
    for i in IDS.size():
        var id: int = IDS[i]
        arena.actor = arena.HEROES.find(id)+1
        arena.weapon = arena.HEROES.find(id) if id not in [2,11] else 0
        hud.choose("arena_normal")
        for k in 10:
            hud.choose("arena_counter")
            if k==0: continue
            hud.choose("arena_play")
            var sample := arena.sample()
            check(duel.visible and duel.prince.hero==id and duel.records==sample.events,"主场景播放 "+str(id))
            if not duel.visible or duel.beats.is_empty():
                quit(1)
                return
            duel.set_process(false)
            var beat: Rhythm = duel.beats[0]
            var event: Dictionary = sample.events[0]
            var down: bool = event.damage>=sample.a.hp
            var label := "%d-%d"%[id,k]
            check(beat.responding and event.target==id and duel.prince.response_id==id,label+" 防守者")
            if not beat.responding:
                quit(1)
                return
            var bank := duel.prince.response_bank
            check(bank.FRAMES.size()==210,label+" 片段总数")
            var state := Reactions.sample(event,sample.a,beat,Rhythm.IMPACT,down,false)
            check(state.reaction==["","light","heavy","armor","shield","parry","duck","lean","step","fall"][k],label+" 对应反应 "+state.reaction)
            check(beat.answering==(k<=2),label+" 反击预备")
            check((beat.guard_point!=Vector2.ZERO)==(k in [4,5]),label+" 拦截点")
            if k in [4,5]:
                check(beat.guard_point.x>=30 and beat.guard_point.y< -110,label+" 身前拦截")
            seen[state.reaction] = true
            check(state.reaction in Prince.RESPONSES,label+" 反应")
            check(beat.phase(beat.contact)==beat.phase(beat.release),label+" 接触定帧")
            var at := beat.contact
            if state.pose in ["hurt","defeat"]:
                at = lerpf(beat.release,beat.recovery,0.58 if down else 0.14)
            if beat.answering:
                check(not down and duel.beats[1].start==beat.end and beat.end>beat.recovery,label+" 回稳反击")
                seen.ready = true
                duel.elapsed = (beat.recovery+beat.end)*0.5
                duel.queue_redraw()
                await process_frame
            if picture and k==SHOW[i]:
                print("SHOT ",label," ",state.reaction)
                await capture(at,label)
                if movie:
                    for j in ceili(60*(duel.ending+0.20)):
                        await capture(j/60.0,"%05d"%frame,true)
                        frame += 1
            else:
                duel.elapsed = at
                duel.queue_redraw()
                await process_frame
            duel.skip()
            check(game.rng.state==rng and duel.records==sample.events and not duel.visible,label+" 只读退出")
            count += 1
        duel.reduced = true
        var copied := arena.sample()
        duel.play(game.board,copied.a,copied.b,copied.events,true)
        check(not duel.beats[0].responding and duel.speed>1,"减动兼容")
        duel.skip()
        duel.reduced = false
    for key in Prince.RESPONSES:
        check(seen.has(key),"未覆盖 "+key)
    if not failed: print("M19D_OK ",count," ",seen.keys()," reel=",frame)
    quit(int(failed))


func capture(time: float, label: String, recording := false) -> void:
    game.duel.elapsed = time
    game.duel.queue_redraw()
    await RenderingServer.frame_post_draw
    var image := root.get_texture().get_image()
    var path := "user://defense/"+label
    check((image.save_jpg(path+".jpg",0.97) if recording else image.save_png(path+".png"))==OK,label)
    await process_frame
