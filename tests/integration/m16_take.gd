extends "m13_take.gd"

# 使用真实关卡、原始出生位置和临时存档，普通速度录制。
func run() -> void:
    boot()
    await process_frame
    button("campaign")
    game.rng.seed = 47
    game.campaign.seed_value = 47
    game.sound.levels.music = 0
    game.sound.configure(game,"")
    game.instant = false
    await hold(64)
    button("advance")
    await hold(48)
    for i in range(1,game.campaign.lines.size()):
        button("advance")
    for frame in 320:
        await process_frame
        if game.mode=="idle":
            break
    check(game.mode=="idle","王宫开场")
    var foe: Dictionary = game.army[3]
    tap(foe.pos)
    await hold(24)
    tap(game.army[1].pos)
    await hold(15)
    pad(JOY_BUTTON_X)
    await hold(42)
    pad(JOY_BUTTON_DPAD_RIGHT)
    await hold(34)
    pad(JOY_BUTTON_B)
    game.hover(Vector2i(2,5))
    await hold(38)
    tap(Vector2i(2,5))
    await hold(38)
    check(game.mode=="moved","沿路进军")
    tap(foe.pos)
    check(game.mode=="preview","交锋预测")
    await hold(38)
    pad(JOY_BUTTON_X)
    check(game.forecast_detail,"详解")
    await hold(46)
    pad(JOY_BUTTON_RIGHT_SHOULDER)
    await hold(46)
    pad(JOY_BUTTON_A)
    for i in 720:
        await process_frame
        if game.mode=="idle" or failed:
            break
    check(game.mode=="idle" and game.army[1].acted,"交锋结束")
    await hold(30)
    button("journal")
    await hold(56)
    button("answer_return")
    await hold(28)
    game.sound.active = false
    for player: AudioStreamPlayer in game.sound.players.values():
        player.stop()
        player.stream = null
    await hold(12)
    finish_suite("M16_TAKE_OK")
