extends SceneTree

const Duel = preload("res://battle/duel/duel.gd")
const Arena = preload("res://arena/selector.gd")
const Rhythm = preload("res://battle/duel/rhythm.gd")
var duel := Duel.new()
var arena := Arena.new()
var board := Node2D.new()
var failed := false
var frame := 0

func _initialize() -> void:
    call_deferred("run")


func expect(ok: bool, label: String) -> void:
    if not ok:
        failed = true
        push_error(label)


func run() -> void:
    root.add_child(board)
    root.add_child(duel)
    var picture := DisplayServer.get_name()!="headless"
    var movie := picture and "--reel" in OS.get_cmdline_user_args()
    DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://travel"))
    arena.mount = 1
    for route in [[4,"critical",0],[4,"pair",0],[4,"follow",2],[4,"follow",3],
            [4,"follow",4],[4,"defeat",1],[1,"counter",0],[2,"normal",0],
            [11,"normal",0],[3,"counter",0],[14,"pair",0]]:
        var id: int = route[0]
        arena.actor = Arena.HEROES.find(id)+1
        arena.weapon = Arena.HEROES.find(id) if id not in [2,11] else 0
        arena.scene = Arena.SCENE_KEYS.find(route[1])
        arena.follow_index = route[2]
        arena.finish_index = route[2]
        var sample := arena.sample()
        duel.play(board,sample.a,sample.b,sample.events,false,true)
        duel.set_process(false)
        var previous: Rhythm
        for beat in duel.beats:
            if previous!=null:
                var x := previous.exit_x if previous.stepping else previous.planted.x
                expect(is_equal_approx(x,beat.feet.x),"衔接站位")
            previous = beat
            if beat.cut=="": continue
            expect(beat.stepping and duel.prince.step_bank!=null,"步法图集 "+str(id))
            expect(is_equal_approx(beat.foot_x(beat.start),beat.feet.x),"起步")
            expect(is_equal_approx(beat.foot_x(beat.contact),beat.planted.x),"命中")
            expect(is_equal_approx(beat.foot_x(beat.release),beat.planted.x),"定格")
            expect(is_equal_approx(beat.foot_x(beat.end),beat.exit_x),"退出")
            expect(is_zero_approx(beat.tracking(beat.end)),"镜头复位")
            if route[1]=="defeat":
                expect(beat.exit_clip=="" and beat.exit_x==beat.planted.x,"留位")
            elif beat.kind!="fist":
                expect(beat.exit_x<beat.planted.x and beat.exit_clip!="","撤步")
            if beat.overrun>0:
                expect(beat.foot_x(beat.recovery)>beat.planted.x,"挥空")
            if beat.leap:
                var delta := beat.planted.x-beat.takeoff
                var apex := lerpf(beat.cue,beat.contact,0.58)
                var x := beat.foot_x(apex)
                var tip := duel.prince.tip_at(beat.cut,0.6,duel.ACTOR_SCALE)
                expect(absf(beat.foot_x(beat.contact)+tip.x-beat.feet.y+22)<0.1,"斧刃接触")
                expect(beat.landing>beat.release and beat.landing<beat.recovery,"落地")
                expect(delta>65 and x>beat.takeoff+20 and x<beat.planted.x-20,"空中前进")
                if beat.cut=="critical": expect(delta>135 and delta<205,"第一跳")
                if beat.cut=="finish": expect(delta<110,"短跳")
                print(beat.cut," travel=",delta," landing=",beat.landing-beat.release)
                if picture and route[1]=="critical":
                    for moment in [beat.cue,apex,beat.contact,beat.landing+0.05,beat.recovery+0.12,beat.end]:
                        await snap(moment,"pose%d"%roundi(moment*100))
        if movie:
            for i in ceili((duel.ending+0.25)*60):
                await snap(i/60.0,"%05d"%frame)
                frame += 1
        duel.skip()
    if not failed: print("M19C1_TRAVEL_OK reel=",frame)
    quit(int(failed))


func snap(time: float, key: String) -> void:
    duel.elapsed = time
    duel.queue_redraw()
    await RenderingServer.frame_post_draw
    expect(root.get_texture().get_image().save_png("user://travel/"+key+".png")==OK,key)
    await process_frame
