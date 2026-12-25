extends "campaign.gd"


func run() -> void:
    boot()
    await process_frame
    button("campaign")
    button("skip_lines")
    var prince: Dictionary = game.army[0]
    var foe: Dictionary = game.army[3]
    foe.pos = Vector2i(7,2)
    prince.xp = 99
    game.rng.seed = 47
    game.campaign.seed_value = 47
    game.ready_for_input("")
    var original := game.snapshot()
    tap(prince.pos)
    tap(foe.pos)
    game.instant = false
    button("attack")
    var saw_line := false
    var saw_level := false
    for frame in 650:
        await process_frame
        if game.duel.visible and game.duel.speech_time>0.4 and not saw_line:
            saw_line = true
            await capture("m15-line")
        if game.celebration.visible and game.celebration._elapsed>=game.celebration._finish+game.celebration.GUARD and not saw_level:
            saw_level = true
            await capture("m15-level")
            pad(JOY_BUTTON_A)
        if game.mode=="idle":
            break
    check(saw_line and saw_level and prince.level==2,"首战、升级及手柄确认")
    check(game.mode=="idle" and prince.acted and game.selected.is_empty(),"没有点击穿透")
    var result := game.snapshot()
    button("undo")
    check(game.snapshot()==original,"撤销交战和升级")
    game.instant = true
    move(0,prince.pos,foe.pos)
    check(game.snapshot()==result,"无演出重演与完整交锋的结果及随机流一致")
    var rival := {"name":"旧友","id":123,"former_ally":true}
    check(game.duel.encounter.take(18,prince,rival).size()==2,"旧友问答")
    check(game.duel.encounter.take(18,prince,rival).is_empty(),"旧友问答不重复")
    finish_suite("M15_STORY_OK")
