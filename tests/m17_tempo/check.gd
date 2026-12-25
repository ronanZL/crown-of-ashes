extends SceneTree

const Rhythm = preload("res://battle/duel/rhythm.gd")
const Trial = preload("res://core/contracts/trial.gd")
const Cutin = preload("res://battle/duel/cutin.gd")

class Preview extends "res://battle/duel/duel.gd":
    func critical_cue(beat: Rhythm, attacker: int, u: Dictionary) -> void:
        Cutin.draw(self,beat,attacker,u)

class Board extends Node2D:
    var actors := preload("res://assets/vanguard/actors.gd").new()
    var _view := {"rows":Trial.ROWS,"flags":{}}

var duel := Preview.new()
var board := Board.new()
var failed := false


func _initialize() -> void:
    run.call_deferred()


func check(ok: bool, label: String) -> void:
    if not ok:
        push_error(label)
        failed = true


func timing(kind: String) -> void:
    var hit := {"source":1,"target":101,"crit":false,"hit":true,"damage":4}
    var first := Rhythm.new(kind,hit,0,1,{},true)
    var next := Rhythm.new(kind,hit,first.end,1,hit,false,first.planted)
    var reverse := {"source":101,"target":1,"crit":false,"hit":true,"damage":3}
    var counter := Rhythm.new(kind,reverse,first.end,1,hit,false,first.planted,1)
    check(next.follow and counter.counter and next.feet==counter.feet,kind+" continuity")
    check(next.contact<counter.contact and counter.contact-counter.cue<first.contact,kind+" prep")
    check(first.end-first.release<0.25 and first.impulse(1.0)==0,kind+" settle")
    if kind=="fist":
        check(first.impulse(0.54)==1 and first.impulse(0.84)==0,"short punch")
    if kind=="axe":
        check(first.impulse(0.54)<0.8 and first.impulse(0.67)==1,"heavy swing")
    if kind=="bow":
        check(first.impulse(0.53)>first.impulse(0.59),"shaft rebound")
    for crit in [false,true]:
        hit.crit = crit
        hit.hit = true
        hit.finishing = false
        var normal := Rhythm.new(kind,hit,1,3)
        hit.finishing = true
        var before := hash(hit)
        var finish := Rhythm.new(kind,hit,1,3)
        check(before==hash(hit) and normal.contact==finish.contact,kind+" read only")
        check(is_equal_approx(finish.release-normal.release,0.065 if crit else 0.10),kind+" finish")
        check(finish.release-finish.contact<0.38,kind+" freeze cap")
        hit.hit = false
        var miss := Rhythm.new(kind,hit,1,3)
        check(miss.cue==miss.start and miss.release==miss.contact and miss.tier==0,kind+" miss")
        for beat: Rhythm in [finish,normal,miss,next,counter]:
            var last := 0.0
            for i in 301:
                var t := beat.phase(lerpf(beat.start,beat.end,i/300.0))
                check(t>=last and t<=1.0,kind+" phase")
                last = t
            check(beat.phase(beat.contact)==Rhythm.IMPACT and beat.phase(beat.release)==Rhythm.IMPACT,kind+" hold")
            if kind=="bow":
                check(beat.phase(beat.contact-0.12)>Rhythm.BOW_LOOSE,kind+" flight")


func shot(tag: String, at: float) -> void:
    duel._process((at-duel.elapsed)/duel.speed)
    await process_frame
    if DisplayServer.get_name()=="headless":
        return
    await RenderingServer.frame_post_draw
    var image := root.get_texture().get_image()
    check(image.save_png("user://tempo-"+tag+".png")==OK,tag)


func run() -> void:
    for kind: String in Rhythm.PROFILES:
        timing(kind)
    root.add_child(board)
    root.add_child(duel)
    var army := Trial.roster()
    for i in [0,1,2,3,5,8]:
        var u: Dictionary = army[i]
        var other: Dictionary = army[3 if i<3 else 0]
        var hit := {"source":u.id,"target":other.id,"crit":true,"hit":true,"damage":4}
        duel.reduced = i in [2,5]
        duel.play(board,u,other,[hit],false,true)
        duel.set_process(false)
        var beat := duel.beats[0]
        await shot(str(i),lerpf(beat.start,beat.cue,0.5))
        if duel.reduced and DisplayServer.get_name()!="headless":
            var panel := Rect2i(0,198,1280,320)
            var still := root.get_texture().get_image().get_region(panel)
            await shot(str(i)+"-still",lerpf(beat.start,beat.cue,0.73))
            check(still.get_data()==root.get_texture().get_image().get_region(panel).get_data(),"reduced")
        await shot(str(i)+"-hit",beat.contact+0.02)
        duel.skip()
    var hero: Dictionary = army[0]
    for kind: String in ["axe","bow","fist"]:
        hero.kind = kind
        var miss := {"source":1,"target":101,"crit":false,"hit":false,"damage":0}
        var finish := {"source":1,"target":101,"crit":false,"hit":true,"damage":18,"finishing":true}
        duel.reduced = false
        duel.play(board,hero,army[3],[miss,finish],false,true)
        duel.set_process(false)
        await shot(kind+"-miss",duel.beats[0].contact)
        await shot(kind+"-finish",duel.beats[1].release-0.04)
        await shot(kind+"-recoil",duel.beats[1].release+0.075)
        duel.skip()
    if not failed:
        print("M17_TEMPO_OK ",OS.get_user_data_dir())
    quit(int(failed))
