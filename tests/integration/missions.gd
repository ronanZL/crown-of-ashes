extends "frontier.gd"

const SNOW := 107
const FORT := 115
const SLOT := "manual_01"


func run() -> void:
    boot()
    await process_frame
    # 固定十一章结束整备，保留主线初始快照供撤退和演练复原。
    var campaign := game.campaign
    campaign.seed_value = 47
    game.rng.seed = 47
    campaign.chapter = 11
    for id: int in [1,2,3,4,5,6,7,8]:
        game.army.append(campaign.make_unit(id,Vector2i.ZERO))
    campaign.initial = game.snapshot()
    campaign.settle(game.army)
    game.enter_camp()
    retreat()
    if not failed:
        await recruit()
    for n in 3:
        if failed:
            break
        bounty(n)
        if n == 1 and not failed:
            await reload_slot(true)
    finish_suite("MISSIONS_OK")


func launch(id: int, rate: int) -> void:
    camp("missions")
    if id == FORT:
        button("answer_next")
    button("answer_map%d" % id)
    button("answer_begin")
    check(game.mode == "dialogue" and game.campaign.chapter == id,"出发 %d" % id)
    button("skip_lines")
    check(game.mode == "idle" and game.campaign.mission.get("rate") == rate,"经验倍率 %d" % rate)


func end_round() -> void:
    button("end_turn")
    button("confirm")


func retreat() -> void:
    var before := game.snapshot()
    launch(SNOW,100)
    if failed:
        return
    var start := game.snapshot()
    for attempt in 2:
        for i in 6:
            if failed or game.mode != "idle":
                break
            end_round()
        check(game.mode == "defeat","未撤离难民应战败")
        if attempt == 0:
            button("retry")
            check(game.mode == "idle" and game.snapshot() == start,"重试复原")
    button("withdraw")
    check(game.mode == "camp" and game.snapshot() == before,"败退复原")


func reload_slot(in_camp: bool) -> void:
    var saved := game.snapshot()
    var mode := game.mode
    if in_camp:
        camp("save")
    else:
        button("save")
    button(SLOT)
    if in_camp:
        button("confirm")
    check(game.mode == mode,"手动保存 " + mode)
    if failed:
        return
    boot()
    await process_frame
    button("load")
    button(SLOT)
    check(game.mode == mode and game.snapshot() == saved,"存读复原 " + mode)


func recruit() -> void:
    launch(SNOW,100)
    if failed:
        return
    var before := game.snapshot()
    move(0,Vector2i(4,6))
    check(game.campaign.flags.optional_run.get("老兵",false),"拜访老兵")
    await reload_slot(false)
    button("undo")
    check(game.snapshot() == before,"读档后回溯老兵事件")
    move(0,Vector2i(4,6))
    fight(true)
    check(game.mode == "choice" and game.turn == 6,"雪山劝说")
    button("answer_lead")
    settle_win()
    if failed:
        return
    var flags := game.campaign.flags
    check(flags.get("optional_done_107",false) and flags.get("joined_30",false)
        and flags.get("veteran_clue",false) and flags.get("baldur_speaker") == 1
        and flags.get("north_rescues",0) >= 2,"雪山旗标")
    check(game.campaign.company.members.has(30),"巴尔德入队")
    camp("missions")
    button("answer_map107")
    check(game.choices.size() == 1 and game.choices[0].impact == "已完成","已完成任务不可重领")
    button("answer_return")
    button("answer_return")


func fight(snow: bool) -> void:
    for i in 8:
        if failed or game.mode != "idle":
            break
        var turn := game.turn
        for u: Dictionary in game.army.duplicate():
            if failed or game.mode != "idle" or game.turn != turn:
                break
            if u.team != 0 or u.hp <= 0 or u.acted:
                continue
            var index := game.army.find(u)
            # 首轮分救南北两营，次轮主将回西口安排撤离。
            if snow and turn == 1 and index in [6,7]:
                move(index,Vector2i(7,4 if index == 6 else 10))
            elif snow and turn == 2 and index == 0:
                move(index,Vector2i(3,7))
            else:
                var plan := Match.AI.choose(u,game.army,game.rows,game.board_script,game.combat)
                move(index,plan.dest,plan.victim.get("pos",Match.NONE))
        if game.mode == "idle" and game.turn == turn:
            end_round()


func settle_win() -> void:
    check(game.mode == "dialogue" and not game.campaign.opening,"胜利对白")
    button("skip_lines")
    check(game.mode == "victory","胜利结算")
    button("progress")
    check(game.mode == "camp" and game.campaign.chapter == 11 and game.campaign.mission.is_empty()
        and not game.campaign.flags.has("optional_run") and not game.campaign.flags.has("optional_cleared"),"任务返回")


func total_xp() -> int:
    var total := 0
    for u: Dictionary in game.army:
        if u.team == 0:
            total += u.level*100 + u.xp
    return total


func bounty(n: int) -> void:
    var before := game.snapshot()
    launch(FORT,100-50*n)
    if failed:
        return
    var xp := total_xp()
    fight(false)
    var gain := total_xp()-xp
    check(gain == 0 if n == 2 else gain > 0,"挑战经验 %d" % gain)
    print("废堡第 %d 场 T%d，经验 +%d" % [n+1,game.turn,gain])
    settle_win()
    if failed:
        return
    var ledger := game.campaign.company.camp
    check(ledger.bounties == mini(2,n+1),"悬赏次数")
    if n == 2:
        check(game.snapshot() == before,"演练复原")
    else:
        check(ledger.gold == before.company.camp.gold + (300 if n == 0 else 150)
            and ledger.ore == before.company.camp.ore + 2,"悬赏结算 %d" % (n+1))
