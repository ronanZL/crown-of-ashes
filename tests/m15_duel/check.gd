extends SceneTree

const Duel = preload("res://battle/duel/duel.gd")
const Chapters = preload("res://content/chapters.gd")
const Combat = preload("res://core/combat/combat.gd")
const Stance = preload("res://battle/duel/stance.gd")
var duel := Duel.new()
var board := Node2D.new()
var failed := false
var completed := 0
var captures := 0
var poses := {}


func _initialize() -> void:
    run.call_deferred()


func check(ok: bool, label: String) -> void:
    if not ok:
        failed = true
        push_error(label)


func shot(tag: String, time: float) -> void:
    duel._process((time-duel.elapsed)/duel.speed)
    await process_frame
    if DisplayServer.get_name() == "headless": return
    await RenderingServer.frame_post_draw
    var image := root.get_texture().get_image()
    check(image.save_png("user://m15-"+tag+".png") == OK,tag)
    if tag.begins_with("pose") and not tag.contains("-"):
        poses[hash(image.get_region(Rect2i(80,126,525,475)).get_data())] = true
    captures += 1


func sample(a: Dictionary, b: Dictionary, tag: String, critical: bool) -> void:
    var event := {"source":a.id,"target":b.id,"hit":true,"damage":6,"crit":critical}
    var before := hash([a,b,event])
    duel.play(board,a,b,[event],false)
    duel.set_process(false)
    var beat := duel.beats[0]
    await shot(tag,lerpf(beat.cue,beat.contact,0.55 if critical else 0.0))
    if tag.begins_with("pose"):
        await shot(tag+"-load",lerpf(beat.cue,beat.contact,0.53))
    await shot(tag+"-hit",beat.contact+0.01)
    duel.skip()
    check(hash([a,b,event]) == before,tag+" changed inputs")


func run() -> void:
    root.add_child(board)
    root.add_child(duel)
    board.position = Vector2(35,97)
    board.scale = Vector2.ONE*1.25
    var original := board.transform
    duel.finished.connect(func() -> void: completed += 1)
    duel.set_stage(1)
    var chapter := Chapters.chapter(1)
    var army: Array = chapter.army
    var prince: Dictionary = army[0]
    var boss: Dictionary = army.back()
    var rng := RandomNumberGenerator.new()
    rng.seed = 15
    prince.pos = boss.pos+Vector2i.LEFT
    var events := Combat.resolve(prince,boss,chapter.rows,rng)
    check(events.size() >= 2 and events[1].source == boss.id,"counter")
    var before := hash([army,events])
    for fast in [false,true]:
        duel.reduced = fast
        duel.play(board,prince,boss,events,fast,false,army)
        duel.set_process(false)
        var beat := duel.beats[0]
        check(is_equal_approx(beat.phase(beat.contact),0.47),"contact")
        await shot("counter-"+str(fast),beat.end-0.05)
        duel.skip()
        duel.skip()
        check(board.transform == original and not duel.visible and not duel.is_processing(),"skip")
        check(hash([army,events]) == before,"combat changed")
    check(completed == 2,"finish once")
    duel.reduced = false
    for i in 3:
        var hero: Dictionary = army[i]
        check(Stance.new(hero).relic,"personal weapon")
        await sample(hero,boss,"hero%d"%i,true)
    await sample(boss,prince,"boss",true)
    var actor := prince.duplicate(true)
    actor.personal = {"awakened":true}
    check(Stance.new(actor).awake,"awakening")
    await sample(actor,boss,"awake",true)
    actor.weapon = "铁剑"
    check(not Stance.new(actor).relic,"unequipped")
    actor.personal = {}
    actor.id = 4
    var angles := {}
    for role: String in ["王族剑士","剑士","剑圣","重装骑士","枪兵","魔法师"]:
        actor.role = role
        actor.mounted = role == "重装骑士"
        actor.kind = "lance" if role in ["重装骑士","枪兵"] else ("magic" if role == "魔法师" else "sword")
        angles[Stance.new(actor).angle] = true
        await sample(actor,boss,"pose%d"%angles.size(),false)
    check(angles.size() == 6,"role change")
    actor.hp = 2
    await sample(actor,boss,"tired",false)
    if captures > 0: check(poses.size() == 6,"distinct pose crops")
    var cut := [{"source":boss.id,"target":prince.id,"damage":12,"hit":true,"crit":true}]
    duel.play(board,boss,prince,cut,true)
    duel.set_process(false)
    await shot("cut",duel.beats[0].cue-0.48)
    var prior := completed
    duel.skip()
    check(completed == prior+1 and board.transform == original,"skip critical cue")
    var display := []
    for damage in [-1,0,2,10,14]:
        display.append({"source":prince.id,"target":boss.id,"damage":maxi(0,damage),
            "hit":damage >= 0,"crit":damage == 14})
    duel.play(board,prince,boss,display,false,true)
    duel.set_process(false)
    check(duel.demo and duel.beats[0].start == duel.FACEOFF,"showcase")
    for i in display.size():
        var beat := duel.beats[i]
        await shot("reaction%d"%i,lerpf(beat.release,beat.end,0.68 if i == 4 else 0.2))
    duel._process(duel.ending+1)
    check(not duel.visible and board.transform == original,"showcase exit")
    if not failed: print("M15_DUEL_OK captures=",captures," user=",OS.get_user_data_dir())
    quit(int(failed))
