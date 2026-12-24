extends "campaign.gd"


func run() -> void:
    boot()
    await process_frame
    var prefs := folder.path_join("options.cfg")
    game.sound.levels.master = 0
    game.sound.configure(game,prefs)
    button("settings")
    button("auto_next")
    button("tactical")
    check(game.auto_next and game.tactical,"开启战术与自动定位")
    mute()
    await process_frame
    boot()
    await process_frame
    game.sound.configure(game,prefs)
    check(game.auto_next and game.tactical,"两项偏好持久化")
    button("campaign")
    button("skip_lines")
    game.rng.seed = 47
    var before := game.snapshot()
    var prince: Dictionary = game.army[0]
    var a := Vector2i(6,1)
    var b := Vector2i(7,3)
    tap(prince.pos)
    button("route")
    tap(a)
    game.hover(b)
    check(game.plan.anchor==a and a in game.path and game.path.size()==5,"绕行途经点")
    check(not Vector2i(7,6) in game.moves,"绕行后移动力有限")
    await capture("m15-route")
    tap(b)
    check(game.mode=="moved" and prince.pos==b and a in game.plan.walked,"实际途经点")
    pad(JOY_BUTTON_B)
    check(game.snapshot()==before and prince.pos==Vector2i(7,1),"撤销无损")
    button("route")
    pad(JOY_BUTTON_B)
    check(game.mode=="selected" and not game.plan.picking,"取消途经点仍然选中")
    pad(JOY_BUTTON_B)
    var enemy: Dictionary = game.army[3]
    tap(enemy.pos)
    tap(game.army[4].pos)
    check(game.pins.size()==2 and game.snapshot()==before,"独立敌军多选")
    check(not game.hud.view.heat.is_empty() and not game.hud.view.pinned_moves.is_empty(),"锁定威胁")
    await capture("m15-pins")
    tap(game.army[4].pos)
    check(game.pins==[enemy.id],"解除单人锁定")
    button("unpin")
    check(game.pins.is_empty(),"清除锁定")
    enemy.pos = Vector2i(7,4)
    game.ready_for_input("")
    tap(prince.pos)
    game.hover(b)
    check(game.hud.view.risk.count>0,"落点威胁")
    await capture("m15-risk")
    game.hover(prince.pos)
    pad(JOY_BUTTON_DPAD_DOWN)
    pad(JOY_BUTTON_DPAD_DOWN)
    pad(JOY_BUTTON_A)
    check(game.mode=="moved" and game.hud.focused=="strike","落脚自动聚焦攻击")
    pad(JOY_BUTTON_A)
    pad(JOY_BUTTON_DPAD_DOWN)
    pad(JOY_BUTTON_A)
    check(game.hover_cell==enemy.pos and game.pending_weapon==0,"唯一目标自动定位")
    pad(JOY_BUTTON_A)
    check(game.mode=="preview" and not "menu" in game.hud.active,"预测无菜单")
    pad(JOY_BUTTON_RIGHT_SHOULDER)
    check(not game.previous_preview.is_empty(),"切换武器差量")
    await capture("m15-forecast")
    pad(JOY_BUTTON_A)
    check(game.mode=="idle" and game.at(game.hover_cell).get("team",-1)==0 and not game.at(game.hover_cell).get("acted",true),"自动定位下一位")
    mute()
    for i in 12:
        OS.delay_msec(35)
        await process_frame
    finish_suite("M15_ORDERS_OK")


func mute() -> void:
    game.sound.active = false
    for player: AudioStreamPlayer in game.sound.players.values():
        player.stop()
        player.stream = null
