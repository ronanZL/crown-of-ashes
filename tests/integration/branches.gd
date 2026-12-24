extends "frontier.gd"


func unit(id: int) -> Dictionary:
    for u: Dictionary in game.army:
        if u.id == id:
            return u
    return {}


func setup_exchange() -> void:
    game.begin_chapter(0)
    game.begin_chapter(1)
    game.begin_chapter(2)
    button("skip_lines")
    game.rng.seed = 47
    # 提前摆成三角阵，后续全部经过正式界面和战斗结算。
    unit(2).pos = Vector2i(12,4)
    unit(3).pos = Vector2i(13,3)
    var foe := unit(101)
    foe.pos = Vector2i(13,4)
    foe.hp = 65
    foe.max_hp = 65
    game.refresh()


func exchanges() -> void:
    var before := game.snapshot()
    tap(unit(2).pos)
    tap(unit(101).pos)
    check(game.mode == "preview" and game.preview.has("assist"),"assist")
    await capture("assist-forecast")
    button("assist")
    check(not game.preview.has("assist"),"support off")
    button("assist")
    check(game.snapshot() == before,"pure forecast")
    button("attack")
    check(unit(3).battle.assisted and unit(3).durability == before.army[3].durability-1,"support cost")
    var after := game.snapshot()
    button("undo")
    check(game.snapshot()==before,"support undo")
    move(2,unit(2).pos,unit(101).pos)
    check(game.snapshot()==after,"support replay")
    button("undo")
    tap(unit(3).pos)
    button("art")
    check(not game.art_id.is_empty(),"art choice")
    tap(unit(101).pos)
    check(game.mode=="preview" and not game.preview.has("assist"),"no support on arts")
    var price: int = game.preview.steps[0].art_fee.amount
    var balance: int = unit(3).durability
    button("attack")
    check(unit(3).durability==balance-price,"ability paid once")
    button("undo")
    check(game.snapshot()==before,"restore fee")
    game.begin_chapter(2)
    button("skip_lines")
    game.rng.seed = 47


func run() -> void:
    boot()
    await process_frame
    setup_exchange()
    await exchanges()
    move(0,Border.CROSSING)
    button("answer_cut")
    button("save")
    button("manual_04")
    var burned := game.snapshot()
    boot()
    await process_frame
    button("load")
    button("manual_04")
    check(game.snapshot()==burned and Atlas.field(game.rows)==Atlas.BROKEN,"reload detour")
    battle(2)
    if failed:
        finish_suite("BRANCHES_OK")
        return
    check(game.campaign.flags.refugees_saved in [1,2] and game.campaign.flags.refugee_steps == 16,"cut path")
    depart(3)
    button("end_turn")
    button("confirm")
    answer()
    await capture("snow-turn-two")
    battle(3)
    if failed:
        finish_suite("BRANCHES_OK")
        return
    check(not game.campaign.flags.get("joined_07",false),"missed Noel")
    camp("save")
    button("manual_05")
    camp("refuge")
    camp("join")
    check(game.campaign.company.members[7].level>=3 and not game.hub.ledger.eligible(7),"camp recruit")
    var stats: Dictionary = game.campaign.company.members[7].duplicate(true)
    boot()
    await process_frame
    button("load")
    button("manual_05")
    depart(4)
    check(game.mode=="choice","enlistment")
    button("answer_accept")
    for key: String in Match.Run.Growth.STATS:
        check(unit(7)[key]==stats[key],"same growth")
    # 让敌军一回合内能占旗，验证失败回溯和最后应征的重试。
    unit(101).pos = Border.CITADEL
    game.refresh()
    move(0,unit(1).pos)
    check(game.mode=="defeat","lost flag")
    button("undo")
    check(game.mode=="idle" and not game.campaign.flags.has("result_4"),"undo defeat")
    move(0,unit(1).pos)
    button("retry")
    check(game.mode=="choice" and unit(7).is_empty(),"chapter reset")
    button("answer_refuse")
    check(game.campaign.flags.get("refused_07",false) and unit(7).is_empty(),"refuse")
    finish_suite("BRANCHES_OK")
