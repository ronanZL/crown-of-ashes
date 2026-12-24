extends "campaign.gd"


func shot(tag: String) -> void:
    if DisplayServer.get_name()=="headless":
        return
    for frame in 14:
        await process_frame
    await RenderingServer.frame_post_draw
    var path := ProjectSettings.globalize_path("res://../builds/battle/")
    DirAccess.make_dir_recursive_absolute(path)
    check(root.get_texture().get_image().save_png(path+tag+".png")==OK,"截图 "+tag)


func run() -> void:
    boot()
    await process_frame
    button("campaign")
    button("skip_lines")
    var h = game.hud
    var prince: Dictionary = game.army[0]
    var land := Vector2i(7,3)
    tap(prince.pos)
    tap(land)
    pad(JOY_BUTTON_DPAD_DOWN)
    check(h.active==["wait"] and h.focused=="wait","无目标时仅待机")
    pad(JOY_BUTTON_B)
    check(game.mode=="selected" and prince.pos==Vector2i(7,1),"一次 B 撤销移动")
    pad(JOY_BUTTON_B)
    game.army[3].pos = Vector2i(6,3)
    game.army[4].pos = Vector2i(8,3)
    game.ready_for_input("")
    var snapshot := game.snapshot()
    tap(prince.pos)
    tap(land)
    check(h.active==["strike","wait"],"移动后精简指令")
    var parent: Rect2 = h.floating.menu
    pad(JOY_BUTTON_A)
    check(game.mode=="choice" and h.focused=="answer_w-1" and h.active.size()==2,"默认当前装备")
    check(h.floating.weapon_box.position.x>=parent.end.x and h.floating.menu==parent,"右侧武器表")
    await shot("weapons")
    pad(JOY_BUTTON_DPAD_DOWN)
    pad(JOY_BUTTON_A)
    check(game.aiming and game.hover_cell==game.army[3].pos,"自动找到首个敌人")
    pad(JOY_BUTTON_DPAD_RIGHT)
    check(game.hover_cell==game.army[4].pos,"切换有效目标")
    await shot("target")
    pad(JOY_BUTTON_A)
    check(game.mode=="preview" and game.target.id==game.army[4].id,"预测对象与框选一致")
    check(h.buttons.weapon_prev.text.contains(prince.weapon) and h.buttons.weapon_next.text.contains(prince.weapon),"两把武器循环")
    await shot("forecast")
    pad(JOY_BUTTON_B)
    pad(JOY_BUTTON_B)
    pad(JOY_BUTTON_B)
    check(game.mode=="moved" and h.focused=="strike" and game.snapshot()==snapshot,"返回不提交")
    pad(JOY_BUTTON_A)
    pad(JOY_BUTTON_DPAD_DOWN)
    pad(JOY_BUTTON_A)
    pad(JOY_BUTTON_A)
    pad(JOY_BUTTON_A)
    check(prince.weapon=="青铜剑" and prince.acted,"攻击提交装备")
    prince.acted = false
    game.ready_for_input("")
    tap(prince.pos)
    button("strike")
    check(h.buttons[h.focused].text=="青铜剑","上次攻击武器排首位")
    pad(JOY_BUTTON_B)
    if DisplayServer.get_name()!="headless":
        var foe: Dictionary = game.army[4]
        game.duel.play(game.board,prince,foe,[{"source":prince.id,"target":foe.id,"damage":6,"hit":true,"crit":false}],false)
        game.duel.set_process(false)
        for state: String in ["ready","impact","recover"]:
            var beat = game.duel.beats[0]
            game.duel.elapsed = {"ready":beat.start,"impact":beat.contact,"recover":beat.release+0.6}[state]
            game.duel._process(0)
            await shot(state)
        game.duel.skip()
    finish_suite("BATTLE_INPUT_OK")
