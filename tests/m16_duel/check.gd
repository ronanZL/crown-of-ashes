extends SceneTree

const Duel = preload("res://battle/duel/duel.gd")
const Trial = preload("res://core/contracts/trial.gd")
const STOPS := {"sword":75,"lance":95,"axe":145,"bow":90,"fist":60,"magic":115,"staff":45,"dragon":175}

class Field extends Node2D:
    var actors := preload("res://assets/vanguard/actors.gd").new()
    var _view := {"rows":Trial.ROWS,"flags":{"spell_field":{"weather":"storm"}}}

var board := Field.new()
var duel := Duel.new()
var failed := false
var captures := 0
var signals_seen: Array[String] = []
var finished := 0


func _initialize() -> void:
    run.call_deferred()


func check(ok: bool, label: String) -> void:
    if not ok:
        failed = true
        push_error(label)


func shot(tag: String, at: float) -> void:
    duel._process((at-duel.elapsed)/duel.speed)
    await process_frame
    if DisplayServer.get_name() == "headless": return
    await RenderingServer.frame_post_draw
    var image := root.get_texture().get_image()
    check(image.save_png("user://m16-"+tag+".png")==OK,tag)
    captures += 1


func check_footwork() -> void:
    for distance: float in [6.0,24.0,61.0,89.6,126.0,208.0]:
        var last_front := Vector2(15,-8)
        var last_back := Vector2(-15,-8)
        for frame in 241:
            var p := frame/240.0
            var root_pos := Vector2(distance*p,0)
            var front := root_pos + Duel.Puppet.planted_foot(p,distance,15,true)
            var back := root_pos + Duel.Puppet.planted_foot(p,distance,15,false)
            var anchored := (is_equal_approx(front.y,-8) and front.is_equal_approx(last_front)) or (
                is_equal_approx(back.y,-8) and back.is_equal_approx(last_back))
            check(anchored,"support foot moved at %s/%s"%[frame,distance])
            last_front = front
            last_back = back
        check(last_front.is_equal_approx(Vector2(distance+15,-8)) and
            last_back.is_equal_approx(Vector2(distance-15,-8)),"settled stance")


func check_exchange(hero: Dictionary, enemy: Dictionary) -> void:
    var thrust := {"source":hero.id,"target":enemy.id,"hit":true,"crit":false,"damage":2}
    var chop := {"source":enemy.id,"target":hero.id,"hit":true,"crit":false,"damage":3}
    var army := [hero,enemy]
    var before := hash([army,thrust,chop])
    for sequence: Array in [[thrust,chop,thrust],[thrust,thrust],[chop],[thrust]]:
        signals_seen.clear()
        duel.play(board,hero,enemy,sequence,false)
        duel.set_process(false)
        check(duel.beats.size()==sequence.size(),"number of attacks")
        for i in sequence.size():
            var beat := duel.beats[i]
            var side := 0 if sequence[i].source==hero.id else 1
            check(beat.chained==(i+1<sequence.size()),"final recovery")
            check(beat.planted[1-side]==beat.feet[1-side],"defender stayed")
            check(beat.planted.x>=beat.feet.x and beat.planted.y<=beat.feet.y,"no retreat")
            if i>0:
                var prev := duel.beats[i-1]
                check(beat.start==prev.end and beat.feet==prev.planted,"continuous exchange")
                check(beat.follow==(sequence[i].source==sequence[i-1].source),"follow")
                check(beat.counter!=beat.follow,"counter")
                check(prev.end-prev.release<0.25,"brief linking pose")
            else:
                check(beat.distance>0,"approach")
            if beat.kind=="axe":
                var raised := beat.phase(lerpf(beat.cue,beat.contact,0.57))
                check(raised==beat.phase(lerpf(beat.cue,beat.contact,0.73)) and
                    raised<Duel.IMPACT and beat.advance(raised)==1,"axe planted and held high")
            var last := 0.0
            for frame in 101:
                var step := beat.advance(beat.phase(lerpf(beat.start,beat.end,frame/100.0)))
                check(step>=last,"backsliding")
                last = step
        duel._process(duel.ending+1)
        check(signals_seen.size()==sequence.size(),"one impact per event")
    check(hash([army,thrust,chop])==before,"read-only exchange")


func run() -> void:
    root.add_child(board)
    root.add_child(duel)
    board.transform = Transform2D(0,Vector2.ONE*1.4,0,Vector2(108,64))
    board.draw.connect(func() -> void: duel.art.draw_field(board,Trial.ROWS))
    var original := board.transform
    var army := Trial.roster()
    var hero: Dictionary = army[0]
    var enemy: Dictionary = army[3]
    hero.pos = Vector2i(1,4)
    enemy.pos = Vector2i(7,3)
    duel.impact.connect(func(kind: String,_crit: bool) -> void: signals_seen.append(kind))
    duel.finished.connect(func() -> void: finished += 1)
    check(Duel.Puppet.Stance.new(hero).tier()==2,"personal tier")
    check(Duel.Puppet.Stance.new(enemy).tier()==1,"regular tier")
    check(Duel.Puppet.Stance.new(army.back()).tier()==3,"boss tier")
    duel.set_stage(3)
    for kind: String in STOPS:
        hero.kind = kind
        var hit := {"source":1,"target":101,"hit":true,"crit":false,"damage":3}
        duel.play(board,hero,enemy,[hit],false)
        duel.set_process(false)
        var beat := duel.beats[0]
        var expected_ms := 90.0 if kind=="sword" else float(STOPS[kind])
        check(is_equal_approx(1000*(beat.release-beat.contact),expected_ms),kind)
        if kind=="sword":
            check(beat.cut=="strike","王子单手挥砍")
            var legacy := Duel.Rhythm.new(kind,hit,0.0)
            check(is_equal_approx(1000*(legacy.release-legacy.contact),float(STOPS[kind])),"普通剑旧停顿")
        check(beat.phase(beat.release)==beat.phase(beat.contact),kind+" freeze")
        check(duel.foreground.terrain==["f","b"] and duel.foreground.weather=="storm","map")
        if kind=="sword":
            await shot("cell",0.13)
            await shot("entry",0.4)
        await shot(kind+"-load",lerpf(beat.cue,beat.contact,0.48))
        await shot(kind+"-swing",lerpf(beat.cue,beat.contact,0.82))
        await shot(kind+"-hit",beat.contact+0.01)
        await shot(kind+"-return",lerpf(beat.release,beat.end,0.66))
        duel.skip()
        check(board.transform==original,kind+" reset")
    check(signals_seen==STOPS.keys(),"one cue per hit")
    board._view.flags.clear()
    hero.kind = "sword"
    hero.durability = 2
    signals_seen.clear()
    var events := []
    for tier in [1,2,3]:
        events.append({"source":1,"target":101,"hit":true,"crit":true,"damage":6,"crit_tier":tier})
    events[0].guard_id = 104
    events[0].prevented = 3
    events[0].cost = {"key":"durability","amount":1}
    events[1].art_fee = {"key":"durability","amount":1}
    events[1].payer = 1
    var before := hash([army,events])
    duel.play(board,hero,enemy,events,false,false,army)
    duel.set_process(false)
    check(duel.foreground.weather=="snow","snow")
    for i in 3:
        var beat := duel.beats[i]
        check(beat.tier==i+1 and beat.exhausted==(i==1),"tier and durability")
        await shot("tier%d"%beat.tier,lerpf(beat.start,beat.cue,0.5))
        await shot("reaction%d"%beat.tier,lerpf(beat.release,beat.end,0.58 if i==2 else 0.15))
    await shot("exit",duel.ending+0.48)
    duel._process(1)
    check(signals_seen==["glint","sword","glint","sword","glint","sword"],"critical cues")
    check(hash([army,events])==before and finished==9,"read only")
    duel.reduced = true
    var covered := {"source":101,"target":2,"covered":1,"hit":true,"crit":false,"damage":4}
    var rescue := {"weapon_broken":true,"source":101,"target":1,"save_id":3,"hit":true,"crit":false,"damage":19}
    duel.play(board,enemy,hero,[covered,rescue],true,false,army)
    duel.set_process(false)
    check(duel.beats[1].exhausted,"explicit damage")
    for i in 2:
        await shot("protect%d"%i,duel.beats[i].release+0.11)
    duel.skip()
    duel.skip()
    check(board.transform==original and finished==10,"skip once")
    check_footwork()
    check_exchange(hero,enemy)
    if not failed: print("M16_DUEL_OK captures=",captures," user=",OS.get_user_data_dir())
    quit(int(failed))
