extends SceneTree

const Scene = preload("res://scenes/start.tscn")
const Match = preload("res://campaign/match.gd")
const Rhythm = preload("res://battle/duel/rhythm.gd")
var game: Match
var failed := false


func _initialize() -> void:
    run.call_deferred()


func check(ok: bool, label: String) -> void:
    if not ok:
        failed = true
        push_error(label)


func capture(tag: String, at: float) -> void:
    var duel := game.duel
    duel.elapsed = at
    duel._process(0)
    if DisplayServer.get_name() != "headless":
        await RenderingServer.frame_post_draw
        var frame := root.get_texture().get_image()
        check(frame.save_png("user://trial-" + tag + ".png") == OK,tag)


func key(code: Key) -> void:
    for down in [true,false]:
        var e := InputEventKey.new()
        e.keycode = code
        e.pressed = down
        root.push_input(e,true)


func run() -> void:
    var main := Scene.instantiate()
    root.add_child(main)
    game = main.session
    await process_frame
    var initial := game.board.transform
    var rng := game.rng.state
    key(KEY_DOWN)
    key(KEY_DOWN)
    key(KEY_DOWN)
    key(KEY_DOWN)
    key(KEY_ENTER)
    var duel := game.duel
    for kind in ["sword","lance","axe","bow","fist"]:
        key(KEY_ENTER)
        check(duel.visible and duel.demo and duel.beats.size() == 2,"gallery")
        if failed:
            quit(1)
            return
        duel.set_process(false)
        var regular := duel.beats[0]
        var critical := duel.beats[1]
        check(regular.kind == kind and regular.start == duel.FACEOFF and regular.cue == regular.start+regular.entry and critical.start == regular.end,kind)
        if regular.formation_clip!="" and regular.entry>0:
            var rider = duel.company[duel.units[0].id]
            check(rider.riding and rider.data.CLIPS.has("start") and regular.distance>0,"mounted launch after faceoff")
        elif regular.entry>0:
            check(regular.stepping and regular.step_clip(regular.start)=="approach","approach after faceoff")
        var reveal := critical.cue-critical.start-critical.entry
        check(reveal>=0.50 and reveal<=0.59 and critical.phase(critical.cue)==0,"portrait before windup")
        check(critical.release - critical.contact > regular.release - regular.contact,"critical freeze")
        for beat: Rhythm in duel.beats:
            check(beat.phase(beat.contact) == beat.phase(beat.release),"pose is held")
            check(beat.phase(beat.contact - 0.05) < Rhythm.IMPACT and beat.phase(beat.release + 0.05) > Rhythm.IMPACT,"pose resumes")
        var miss := Rhythm.new(kind,{"hit":false,"crit":false},0)
        check(miss.release == miss.contact and miss.cue == 0,"no hit stop on dodge")
        await capture(kind,regular.contact + 0.02)
        await capture(kind + "-after",regular.release + 0.13)
        await capture(kind + "-cue",lerpf(critical.start,critical.cue,0.5))
        await capture(kind + "-critical",critical.contact + 0.04)
        key(KEY_TAB)
        check(not duel.visible and game.mode == "menu" and game.rng.state == rng and game.army.is_empty(),"isolated")
        key(KEY_DOWN)
    key(KEY_ESCAPE)
    key(KEY_DOWN)
    key(KEY_DOWN)
    key(KEY_ENTER)
    check(game.mode == "idle","back to trial")
    game.instant = true
    game.army[2].crit = 100
    game.army[2].hit = 200
    game.press(Vector2i(3,3))
    game.press(Vector2i(5,3))
    game.press(Vector2i(6,3))
    game.instant = false
    game.action("attack")
    duel.set_process(false)
    check(duel.records.size() == 1 and duel.records[0].crit,"lethal crit")
    await capture("transition",0.36)
    check(game.board.transform != initial, "board camera follows")
    await capture("real-cue",duel.ENTER + 0.40)
    key(KEY_TAB)
    check(game.board.transform == initial and game.hidden_ids.is_empty() and game.hud.modulate.a == 1.0,"skip restores camera")
    check(game.army[3].hp == 0 and game.army[2].acted,"skip during cue applies once")
    # 跳过协攻时只能扣一次血，反击仍指向主攻人，不能误伤援手。
    game.start()
    game.mode = "busy"
    var leader: Dictionary = game.army[2]
    var foe: Dictionary = game.army[3]
    var helper: Dictionary = game.army[1]
    leader.pos = Vector2i(5,3)
    helper.pos = Vector2i(6,4)
    var strikes := [
        {"source":leader.id,"target":foe.id,"hit":true,"damage":6,"crit":false},
        {"source":helper.id,"target":foe.id,"hit":true,"damage":5,"crit":false,"assist":true},
        {"source":foe.id,"target":leader.id,"hit":true,"damage":4,"crit":false},
    ]
    game.present_exchange(leader,foe,strikes)
    duel.set_process(false)
    check(duel.beats[1].kind == helper.kind and duel.actors[helper.id].name == "罗兰","援手身份及武器")
    await capture("assist",duel.beats[1].contact)
    key(KEY_TAB)
    check(leader.hp == 14 and helper.hp == helper.max_hp and foe.hp == 7,"协攻、反击各一次")
    helper.kind = "magic"
    game.present_exchange(helper,foe,[{"source":2,"target":101,"hit":true,"damage":3,"crit":false}])
    duel.set_process(false)
    await capture("spell",duel.beats[0].contact*0.86 + duel.ENTER*0.14)
    key(KEY_TAB)
    check(foe.hp == 4 and not duel.visible,"法术结算")
    if not failed:
        print("IMPACT_OK")
    quit(int(failed))
