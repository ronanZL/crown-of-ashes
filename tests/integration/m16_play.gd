extends "frontier.gd"


func run() -> void:
    boot()
    await process_frame
    button("campaign")
    for frame in 15:
        await process_frame
    await capture("m16-story")
    button("advance")
    button("reading_back")
    check(game.reader.review==0 and game.campaign.line==1,"只回看")
    button("reading_resume")
    button("reading_auto")
    check(game.reader.review==-1 and game.reader.auto,"自动")
    button("reading_auto")
    button("skip_lines")
    game.rng.seed = 47
    game.campaign.seed_value = 47
    var prior := game.snapshot()
    var left := game.campaign.book.remaining
    tap(game.army[1].pos)
    game.hover(Vector2i(2,5))
    for frame in 22:
        await process_frame
    await capture("m16-route")
    tap(Vector2i(2,5))
    tap(game.army[3].pos)
    check(game.mode=="preview","预测")
    await capture("m16-forecast")
    pad(JOY_BUTTON_X)
    check(game.forecast_detail,"切换详情")
    await capture("m16-detail")
    button("attack")
    check(game.mode=="idle" and game.journal.rows.size()>0,"战报")
    move(0,game.army[0].pos)
    check(game.journal.sequence==2,"连续行动")
    var after := game.snapshot()
    button("save")
    button("manual_02")
    boot()
    await process_frame
    button("load")
    button("manual_02")
    check(game.snapshot()==after and game.journal.sequence==2,"存读战报")
    button("journal")
    for frame in 15:
        await process_frame
    await capture("m16-journal")
    button("answer_0")
    button("answer_undo")
    button("answer_yes")
    check(game.snapshot()==prior and game.campaign.book.remaining==left-2,"跨两次行动回溯")
    if failed:
        finish_suite("")
        return
    game.begin_chapter(1)
    game.campaign.settle(game.army)
    game.enter_camp()
    pad(JOY_BUTTON_Y)
    check(game.hub.page=="grounds","像素营地")
    await capture("m16-camp")
    pad(JOY_BUTTON_Y)
    camp("deploy_preview")
    check(game.mode=="deployment" and game.deployment.visible,"战前部署")
    if failed:
        finish_suite("")
        return
    var layout = game.deployment.layout
    await capture("m16-deploy")
    var free := []
    for i in layout.order.size():
        if layout.order[i] not in layout.locked:
            free.append(i)
    check(free.size()>=2 and layout.exchange(free[0],free[1]),"交换自由位 "+layout.reason)
    var wanted := {}
    for i in layout.order.size():
        wanted[layout.order[i]] = layout.cells[i]
    game.deployment._action(3)
    check(game.mode=="camp" and not game.deployment.visible,"保存部署")
    camp("save")
    button("manual_03")
    boot()
    await process_frame
    button("load")
    button("manual_03")
    depart(2)
    for i in 3:
        for u: Dictionary in game.army:
            if wanted.has(u.id):
                check(u.pos==wanted[u.id],"部署出击/重试/读档 "+u.name)
        if i==0:
            game.mode = "defeat"
            game.refresh()
            button("retry")
        elif i==1:
            button("save")
            button("manual_04")
            boot()
            await process_frame
            button("load")
            button("manual_04")
    finish_suite("M16_PLAY_OK")
