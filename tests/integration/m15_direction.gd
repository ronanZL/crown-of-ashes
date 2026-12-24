extends "campaign.gd"


func rush(down: bool) -> void:
    var press := InputEventJoypadButton.new()
    press.button_index = JOY_BUTTON_RIGHT_SHOULDER
    press.pressed = down
    root.push_input(press,true)


func run() -> void:
    boot()
    await process_frame
    button("campaign")
    game.instant = false
    var saved := game.snapshot()
    var initial := game.board.transform
    for i in game.campaign.lines.size():
        button("advance")
    check(game.director.visible and game.mode=="busy","播放序章")
    for i in 76:
        await process_frame
    await capture("m15-opening")
    pad(JOY_BUTTON_A)
    await process_frame
    await process_frame
    check(not game.director.visible and game.mode=="idle" and game.selected.is_empty(),"跳过无穿透")
    check(initial==game.board.transform and saved==game.snapshot(),"镜头和战斗数据复原")
    game.instant = true
    tap(game.army[1].pos)
    tap(Maps.CIVILIAN)
    game.instant = false
    button("wait")
    check(game.director.visible and game.director._kind=="event","地标救援特写")
    await process_frame
    pad(JOY_BUTTON_B)
    await process_frame
    await process_frame
    check(game.mode=="idle" and game.campaign.flags.civilian_saved,"救援正常入账")
    button("end_turn")
    button("confirm")
    check(game.director.visible and game.team==1,"敌军切换")
    rush(true)
    for i in 3:
        await process_frame
    check(game.rushing and game.duel.boost and not game.director.visible,"按住加速")
    rush(false)
    check(not game.rushing and not game.duel.boost,"松开还原")
    for frame in 900:
        if game.duel.visible:
            game.duel.skip()
        if game.celebration.visible:
            game.celebration.skip()
        if game.team==0 and game.director.visible:
            break
        await process_frame
    check(game.turn==2 and game.director.visible,"我方换相")
    for i in 20:
        await process_frame
    await capture("m15-phase")
    for i in 120:
        if game.mode=="idle":
            break
        await process_frame
    check(game.team==0 and game.mode=="idle" and not game.director.visible,"恢复输入")
    finish_suite("M15_DIRECTION_OK")
