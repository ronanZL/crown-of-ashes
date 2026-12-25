extends "campaign.gd"

const Crossing = preload("res://battle/duel/crossing.gd")
var sequence := 0
var shots := 0
var film := false
var contacts: Array[String] = []


func shot(tag: String) -> void:
    if DisplayServer.get_name()=="headless":
        return
    await RenderingServer.frame_post_draw
    var frame := root.get_texture().get_image()
    if film:
        check(frame.save_jpg("user://film/%05d.jpg"%sequence,0.97)==OK,"录像帧")
        sequence += 1
    if tag!="":
        check(frame.save_png("user://m17-"+tag+".png")==OK,"留样")
        shots += 1


func stroke(a: Dictionary, b: Dictionary, damage: int, crit := false) -> Dictionary:
    return {"source":a.id, "target":b.id, "damage":maxi(0,damage), "crit":crit, "hit":damage>=0}


func input_check() -> void:
    game.start()
    game.mode = "busy"
    var a: Dictionary = game.army[0]
    var b: Dictionary = game.army[3]
    a.pos = Vector2i(5,3)
    var events := [stroke(a,b,5),stroke(b,a,3),stroke(a,b,6,true)]
    var duel := game.duel
    contacts.clear()
    game.present_exchange(a,b,events)
    var press := InputEventJoypadButton.new()
    press.button_index = JOY_BUTTON_A
    press.pressed = true
    root.push_input(press,true)
    for i in 23:
        await process_frame
    check(duel.visible and duel.boost,"长按加速")
    press.pressed = false
    root.push_input(press,true)
    await process_frame
    check(duel.visible and not duel.boost,"松开恢复")
    for i in 240:
        if not contacts.is_empty(): break
        await process_frame
    check(contacts==["sword"] and b.hp==18,"命中反馈不重复扣血")
    pad(JOY_BUTTON_START)
    check(not duel.visible and a.hp==17 and b.hp==7 and game.hidden_ids.is_empty(),"中途跳过结算一次")
    duel.skip()
    check(a.hp==17 and b.hp==7,"重复跳过不影响战局")


func exchange(label: String, a: Dictionary, b: Dictionary, events: Array) -> void:
    game.mode = "busy"
    game.refresh()
    var duel := game.duel
    var original: Transform2D = game.board.transform
    var playing: bool = game.board.is_processing()
    var rng := game.rng.state
    var expected := {a.id:a.hp, b.id:b.hp}
    var expected_hits: Array[String] = []
    for ev: Dictionary in events:
        expected[ev.target] = maxi(0,expected[ev.target]-ev.damage)
        if ev.hit:
            expected_hits.append(a.kind if ev.source==a.id else b.kind)
    contacts.clear()
    var before := hash([a,b,events])
    game.present_exchange(a,b,events)
    duel.set_process(false)
    check(duel.visible and duel.beats.size()==events.size(),"真实交战入口")
    check(not game.board.is_processing(),"镜头独占")
    var times := {0.15:"map",0.36:"cross",0.445:"stage",duel.ending+0.34:"exit"}
    for i in duel.beats.size():
        var beat := duel.beats[i]
        if beat.tier>0:
            times[lerpf(beat.start,beat.cue,0.45)] = "cue%d"%i
        times[lerpf(beat.cue,beat.contact,0.66)] = "load%d"%i
        times[beat.contact+0.01] = "hit%d"%i
        times[lerpf(beat.release,beat.end,0.37)] = "react%d"%i
    var samples := times.keys()
    samples.sort()
    if film:
        samples.clear()
        for i in ceili((duel.ending+duel.EXIT)*60.0):
            samples.append(i/60.0)
    for at: float in samples:
        duel._process((at-duel.elapsed)/duel.speed)
        check(hash([a,b,events])==before and game.rng.state==rng,"演出不改战局")
        if duel.reduced:
            check(game.board.transform==original,"减动不推近棋盘")
        elif at>=duel.ENTER and at<=duel.ending:
            var center := (Vector2(a.pos)+Vector2(b.pos)+Vector2.ONE)*16
            check(duel.to_local(game.board.to_global(center)).distance_to(Crossing.CENTER)<0.1,"镜头中心")
        await shot(label+"-"+times[at] if times.has(at) else "")
    duel._process(1.0)
    duel.skip()
    check(game.board.transform==original and game.board.is_processing()==playing,"镜头与跟随还原")
    check(not duel.visible and game.hidden_ids.is_empty(),"离场显示")
    check(a.hp==expected[a.id] and b.hp==expected[b.id] and contacts==expected_hits,"扣血与反馈次数")
    if film:
        for i in 18:
            await shot("")


func run() -> void:
    boot()
    await process_frame
    film = "--film" in OS.get_cmdline_user_args() and DisplayServer.get_name()!="headless"
    if film:
        DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://film"))
    game.instant = false
    game.cinematic = true
    game.fast = false
    game.duel.impact.connect(func(kind: String,_critical: bool) -> void:
        if kind!="glint": contacts.append(kind))
    if not film:
        await input_check()
    for offset in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
        check(Crossing.bearing(Vector2i.ONE,Vector2i.ONE+offset*2)==offset,"地图朝向")
    game.start()
    var prince: Dictionary = game.army[0]
    var axe: Dictionary = game.army[3]
    prince.pos = Vector2i(5,3)
    await exchange("crossing",prince,axe,[stroke(prince,axe,5),stroke(axe,prince,6),stroke(prince,axe,13,true)])
    game.start()
    var knight: Dictionary = game.army[2]
    var archer: Dictionary = game.army[5]
    knight.pos = Vector2i(10,4)
    game.zoom_map(1,Vector2(790,220))
    game.board.camera_follow(Vector2(12,5))
    await exchange("volley",archer,knight,[stroke(archer,knight,-1),stroke(archer,knight,9,true)])
    game.start()
    knight = game.army[2]
    knight.pos = Vector2i(5,3)
    axe = game.army[3]
    game.zoom_map(2,Vector2(450,190))
    await exchange("guard",axe,knight,[stroke(axe,knight,0),stroke(knight,axe,9)])
    game.start()
    game.duel.reduced = true
    game.fast = true
    game.army[2].pos = Vector2i(5,3)
    if not film:
        await exchange("still",game.army[3],game.army[2],[stroke(game.army[3],game.army[2],8,true)])
    print("M17 samples ",shots," frames ",sequence)
    finish_suite("M17_EXCHANGE_OK")
