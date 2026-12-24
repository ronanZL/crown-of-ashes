extends "frontier.gd"

const Ops = preload("res://content/council/operations.gd")
const SEED := 47
const TARGETS := {
    11:{1:[Vector2i(5,7),Vector2i(17,7)],2:[Vector2i(5,4),Vector2i(11,4)],3:[Vector2i(11,10)]},
    12:{1:[Vector2i(9,7),Vector2i(17,7)],2:[Vector2i(5,4),Vector2i(11,4)],3:[Vector2i(5,10),Vector2i(11,10)]},
    13:{1:[Vector2i(10,7),Vector2i(16,7)],18:[Vector2i(5,4)],2:[Vector2i(2,3)],
        9:[Vector2i(13,4)],4:[Vector2i(13,10)]},
    14:{1:[Vector2i(5,7),Vector2i(11,7),Vector2i(17,7)],2:[Vector2i(5,3),Vector2i(7,4),Vector2i(12,3)],
        3:[Vector2i(5,11),Vector2i(7,10),Vector2i(13,11)]},
    15:{41:[Vector2i(10,7),Vector2i(16,7),Vector2i(18,7)],
        43:[Vector2i(5,3),Vector2i(10,3),Vector2i(15,3)],
        44:[Vector2i(5,11),Vector2i(10,11),Vector2i(15,11)]},
}
const PICKS := {"canyon":"truce","levy":"levy","prisoners":"pledge","marshal":"trial",
    "publish":"seal","autonomy":"local","mother":"memory","ancient":"share",
    "papers":"wait","towers":"wait","hunt":"wait","trade":"wait","magic":"seal_spell"}


func run() -> void:
    boot()
    await process_frame
    var campaign := game.campaign
    game.rng.seed = SEED
    campaign.seed_value = SEED
    campaign.chapter = 10
    # 保留第五章救囚和第八章选路必得的印信、资料和调查。第十章为历史视角。
    campaign.flags = {"route9":"A","prisoners_saved":true,"eighth_ruins":true,"tower_elm":true,
        "military_support":true,"elm_destroyed":true,"elm_survivors":["elm_school"],"result_10":"victory"}
    var party := []
    for id: int in [1,2,3,4,5,6,7,8,9,10,13,22,31,32]:
        var unit := campaign.make_unit(id,Vector2i.ZERO)
        while unit.level < 10:
            unit.level += 1
            Match.Run.Growth._grow(unit,SEED,{})
        party.append(unit)
    campaign.company.commit_party(9,party)
    campaign.settle([])
    game.enter_camp()
    for ch in range(11,17):
        camp("world")
        camp("depart")
        camp("go")
        if game.mode == "choice":
            button("answer_depart")
        check(game.mode == "dialogue" and campaign.chapter == ch,"出征 %d" % ch)
        button("skip_lines")
        if failed:
            break
        if ch == 16:
            await council()
        else:
            var before := protected_state() if ch == 15 else {}
            if ch == 11:
                rewind_truce()
            if ch == 15:
                for i in 8:
                    check(game.army[i].id == 41+i and game.army[i].temporary,"古代军团")
            play(ch)
            if ch == 15:
                check(before == protected_state(),"古代战损与当代隔离")
        if failed:
            break
    finish_suite("COUNCIL_PLAY_OK")


func step(u: Dictionary, goal: Vector2i) -> Vector2i:
    var stops: Array = game.board_script.reachable(u,game.army,game.rows)
    var dest: Vector2i = u.pos
    for cell: Vector2i in game.board_script.path_to(u,goal,game.army,game.rows):
        if cell in stops:
            dest = cell
    return dest


func play(ch: int) -> void:
    var paths: Dictionary = TARGETS[ch].duplicate(true)
    # 目标格可达时优先执行任务，其余人使用正式战术选择攻击。
    for i in 16:
        if failed or game.mode != "idle":
            break
        var turn := game.turn
        for u: Dictionary in game.army.duplicate():
            if failed or game.mode != "idle" or turn != game.turn:
                break
            if u.team != 0 or u.hp <= 0 or u.acted:
                continue
            var path: Array = paths.get(u.id,[])
            var plan := Match.AI.choose(u,game.army,game.rows,game.board_script,game.combat)
            if not path.is_empty():
                var dest := step(u,path.front())
                if dest == path.front() or plan.victim.is_empty():
                    plan = {"dest":dest,"victim":{}}
                if plan.dest == path.front() and path.size() > 1:
                    path.pop_front()
            # 王子先由前排掩护两轮，避开封境关中央的集火。
            if ch == 12 and u.id == 1 and turn <= 2:
                plan = {"dest":u.pos,"victim":{}}
            # 战术选择可能让友军挡住任务格，主动给王子让路。
            if ch in [12,13] and u.id != 1 and plan.dest == TARGETS[ch][1][0]:
                for p: Vector2i in game.board_script.reachable(u,game.army,game.rows):
                    if p != TARGETS[ch][1][0]:
                        plan = {"dest":p,"victim":{}}
                        break
            # 赫克托护送北侧证人时提前一格停下，把署名留到议会补查。
            if ch == 13 and u.id == 9 and plan.dest == Vector2i(11,4):
                plan = {"dest":Vector2i(10,4),"victim":{}}
            move(game.army.find(u),plan.dest,plan.victim.get("pos",Match.NONE))
            if game.mode == "choice":
                var key: String = game.campaign.flags.operation_pending
                check(PICKS.has(key),"意外选择 "+key)
                button("answer_"+PICKS.get(key,""))
        if game.turn == turn and game.mode == "idle":
            button("end_turn")
            button("confirm")
    check(game.mode == "dialogue" and not game.campaign.opening,"通关 %d %s" % [ch,paths])
    if failed:
        return
    var fallen := []
    for u: Dictionary in game.army:
        if u.team == 0 and u.hp <= 0:
            fallen.append(u.id)
    print(ch," T",game.turn," 倒下 ",fallen)
    var flags := game.campaign.flags
    check(flags.get("result_%d" % ch) == "victory","胜利标志")
    match ch:
        11:
            check(flags.get("forced_levy",false) and flags.get("village_saved",false) and flags.get("empire_support",false),"强征与停战救村")
        12:
            check(flags.get("marshal_fate") == "trial" and flags.get("veronica_ready",false) and flags.get("no_reprisals",false),"公审与皇女资格")
        13:
            check(flags.get("roland_rescue") == "gate" and flags.get("kingdom_support",false) and flags.get("publication") == "seal","侧门撤离、护证封卷")
            check(flags.get("calculation_core",false) and not flags.has("eighth_archive") and not flags.has("tower_capital"),"保档案，留署名与税册待查")
        14:
            check(Ops.checklist(flags).reform.met and flags.get("tower_forest",false) and flags.get("memory_core",false),"双泉、自治与工坊")
        15:
            for i in 7:
                check(flags.get("beacon_%d" % i,false),"点亮塔基 %d" % i)
            check(flags.get("ancient_vote",false) and flags.get("eighth_history",false) and not flags.has("sharing_proposed"),"古代提案和石版")
    button("skip_lines")
    check(game.mode == "victory","结算")
    button("progress")
    check(game.mode == "camp","返回营地")


func protected_state() -> Dictionary:
    var company := game.campaign.company
    var state := {"members":company.members}
    for key: String in ["gold","ore","rare","inventory","spares"]:
        state[key] = company.camp[key]
    return state.duplicate(true)


func rewind_truce() -> void:
    for i in 8:
        if game.mode != "idle" or failed:
            break
        button("end_turn")
        button("confirm")
    check(game.mode == "defeat" and game.campaign.flags.get("result_11") == "defeat","消极作战失败")
    print("11 T",game.turn," ",game.message)
    button("retry")
    check(game.mode == "idle" and game.turn == 1 and not game.campaign.flags.has("result_11"),"战败重试")
    var before := game.snapshot()
    move(0,Vector2i(5,7))
    choose("canyon","truce")
    check(game.army.size() == before.army.size()-6 and game.rows[7].substr(8,2) == "bb","停战撤军架桥")
    button("undo")
    check(game.snapshot() == before and game.rows[7].substr(8,2) == "rr","回溯撤军和地形")


func choose(key: String, id: String) -> void:
    check(game.mode == "choice" and game.campaign.flags.get("operation_pending") == key,"选择 "+key)
    button("answer_"+id)


func visit(dest: Vector2i) -> void:
    for i in 6:
        if failed:
            return
        check(game.mode == "idle","议事厅移动")
        var cell := step(game.army[0],dest)
        move(0,cell)
        if cell == dest:
            return
    check(false,"无法到达 "+str(dest))


func votes(hidden: bool) -> void:
    var ids := []
    for option: Dictionary in game.choices:
        ids.append(option.id)
    check(ids == (["A","B","C","S","wait"] if hidden else ["A","B","C","wait"]),"表决选项 "+str(ids))
    var status := Ops.eligibility(game.campaign.flags)
    check(status.A.eligible and status.B.eligible and status.C.eligible and status.S.ready == hidden and not status.S.eligible,"议案资格")
    check(not game.campaign.flags.has("route"),"表决前未锁定")


func ratify(route: String, decision := "confirm") -> void:
    choose("vote",route)
    var flags := game.campaign.flags
    check(not flags.has("route") and Ops.eligibility(flags)[route].eligible,"待确认 "+route)
    choose("ratify_"+route,decision)
    check(game.mode == "dialogue" and not game.campaign.opening,"表决通过 "+route)
    check(flags.get("route") == route and flags.get("route9") == "A" and flags.get("result_16") == "victory","路线记录")
    if route == "B":
        if decision == "retain":
            check(flags.get("roland_departure") == "rebel","罗兰叛离")
        check(flags.get("rebellion",false) and flags.get("left_18",false) and flags.get("rebel_leader") == 18,"莉赛特离队")
        check(flags.get("emergency_retained") == (decision == "retain") and flags.get("left_02",false) == (decision == "retain"),"紧急军权")
    button("skip_lines")
    check(game.mode == "victory","议会结算")
    print("16 T",game.turn," ",route," ",decision)


func council() -> void:
    # 同一章首重试，确保每次表决均由场景重新取回可选议案。
    check(game.army.size() == 1 and game.army[0].id == 1,"王子独自参会")
    for ballot: Array in [["A","confirm"],["B","retain"],["B","confirm"],["C","confirm"]]:
        if failed:
            return
        votes(false)
        check(not game.campaign.flags.has("rebellion") and not game.campaign.flags.has("left_02"),"章首恢复")
        ratify(ballot[0],ballot[1])
        button("retry")
    votes(false)
    choose("vote","wait")
    var state := Ops.checklist(game.campaign.flags)
    check(state.power.count == 2 and state.reform.count == 4 and state.papers.count == 2 and state.towers.count == 2 and state.seals.count == 3,"会前证据")
    visit(Vector2i(5,7))
    choose("routes","S")
    report_width()
    check("王都副本" in game.campaign.report and "修道院" in game.campaign.report and "书面支持" not in game.campaign.report,"缺项提示")
    var before := game.snapshot()
    visit(Vector2i(5,4))
    choose("papers","eighth_archive")
    check(Ops.checklist(game.campaign.flags).papers.met,"补证")
    button("undo")
    check(game.snapshot() == before,"回溯补证")
    visit(Vector2i(5,4))
    choose("papers","eighth_archive")
    visit(Vector2i(10,4))
    choose("trade","charter")
    visit(Vector2i(15,4))
    report_width()
    check("教国救囚" in game.campaign.report and "联邦保商路" in game.campaign.report,"印信明细")
    visit(Vector2i(10,4))
    visit(Vector2i(10,7))
    check(game.mode == "idle" and not Ops.checklist(game.campaign.flags).research_open,"调查不足")
    visit(Vector2i(10,10))
    choose("hunt","wait")
    visit(Vector2i(5,10))
    choose("towers","tower_abbey")
    state = Ops.checklist(game.campaign.flags)
    check(state.research_open and state.seals.count == 4 and not Ops.eligibility(game.campaign.flags).S.ready,"研究开放")
    if failed:
        return
    var saved := game.snapshot()
    button("save")
    button("manual_01")
    button("menu")
    button("confirm")
    boot()
    await process_frame
    button("load")
    button("manual_01")
    check(game.mode == "idle" and game.snapshot() == saved,"议事厅补查存读")
    visit(Vector2i(10,10))
    choose("hunt","wait")
    visit(Vector2i(10,7))
    choose("plan","cap")
    check(not Ops.eligibility(game.campaign.flags).S.ready,"尚缺执行人")
    choose("executor","engineers")
    visit(Vector2i(10,10))
    choose("hunt","wait")
    visit(Vector2i(15,10))
    check("学舍" in game.campaign.report,"白榆幸存者证词")
    visit(Vector2i(15,7))
    votes(true)
    choose("vote","S")
    check(Ops.eligibility(game.campaign.flags).S.eligible,"主动提案")
    choose("ratify_S","back")
    votes(true)
    ratify("S")


func report_width() -> void:
    var width: float = game.hud.regular.get_string_size(game.campaign.report,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x
    print("议会报告 12px 字宽 ",width," ",game.campaign.report)
