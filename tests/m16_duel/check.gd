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
        check(is_equal_approx(1000*(beat.release-beat.contact),float(STOPS[kind])),kind)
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
    if not failed: print("M16_DUEL_OK captures=",captures," user=",OS.get_user_data_dir())
    quit(int(failed))
