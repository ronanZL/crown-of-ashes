extends "frontier.gd"

const Fields := preload("res://content/finale/fields.gd")
const SEED := 47
const ROUTES := ["A","B","C","S"]
const ANSWERS := {"command":"keep","friends":"spare","surrender":"exile","release":"renounce","rebuild":"share"}
const CHECKPOINT := {"A":"ice_bridge","B":"friends_decision","C":"prison_open","S":"tower_gate"}
const ENDINGS := {
    "A":["emperor_defeated","crown_taken","child_sacrifice_abolished","magic_tax"],
    "B":["hq_taken","history_rewritten","political_repression"],
    "C":["pope_defeated","contract_broken","towers_shutdown","local_autonomy"],
    "S":["royal_release","balance_rebuilt","disaster_shared"],
}
var route: String


func run() -> void:
    for branch: String in ROUTES:
        route = branch
        boot()
        await process_frame
        setup_company()
        for ch in range(17,20):
            await play_chapter(ch)
            if failed:
                finish_suite("FINALE_PLAY_OK")
                return
    finish_suite("FINALE_PLAY_OK")


func setup_company() -> void:
    var campaign := game.campaign
    campaign.chapter = 16
    campaign.seed_value = SEED
    game.rng.seed = SEED
    campaign.flags = {"route":route}
    if route == "B":
        campaign.flags.merge({"rebels":[3],"remedied":[3]})
    var party := []
    var ids := range(1,9 if route == "S" else 17)
    if route == "B":
        ids.append(18)
    for id: int in ids:
        var unit := campaign.make_unit(id,Vector2i.ZERO)
        while unit.level < 27:
            unit.level += 1
            Match.Run.Growth._grow(unit,SEED,{})
        party.append(unit)
        campaign.flags["joined_%02d" % id] = true
    campaign.settle(party)
    game.enter_camp()


func play_chapter(ch: int) -> void:
    var key := str(ch)+route
    camp("world")
    camp("depart")
    camp("go")
    check(game.mode == "dialogue" and game.campaign.chapter == ch and game.campaign.flags.route == route,"出征 "+key)
    button("skip_lines")
    if failed:
        return
    check(game.mode == "idle" and not game.army.is_empty() and game.army[0].id == 1,"领队 "+key)
    if route == "B":
        check(find_unit(18) == -1,"莉赛特不得加入霸权军")
    if key == "19B":
        check(find_unit(2) == -1 and on_team(3,0),"放行后艾琳娜归队，罗兰撤离")
    var paths := {1:Fields.SITES[key].duplicate()}
    if key == "18S":
        var zones := [0,0,0]
        var helpers := 0
        for unit: Dictionary in game.army:
            if unit.team == 0:
                zones[unit.tower_zone] += 1
                helpers += int(unit.get("temporary",false))
        check(zones == [4,4,4] and helpers == 4,"八人军团分区补员")
        paths = {1:paths[1].slice(0,2),2:paths[1].slice(2,5),3:paths[1].slice(5)}
    elif key == "18B":
        check(on_team(2,1) and on_team(3,1),"旧友守关")
        # 喊话后打开北退路，跳过南指挥旗。
        paths[1].remove_at(2)
    var replayed := false
    for i in 25:
        if failed or game.mode != "idle":
            break
        var turn := game.turn
        # 读档和回溯会重建单位，后续操作只按编号重新定位。
        var order := []
        for u: Dictionary in game.army:
            if u.team == 0 and u.hp > 0 and not u.acted:
                order.append(u.id)
        for id: int in order:
            if failed or game.mode != "idle" or game.turn != turn:
                break
            var index := find_unit(id)
            if index < 0:
                continue
            var path: Array = paths.get(id,[])
            var plan := choose_move(game.army[index],path)
            var prior := {}
            if ch == 18 and not replayed and id == 1:
                prior = game.snapshot()
            execute_move(index,plan)
            if not prior.is_empty() and game.campaign.flags.get(CHECKPOINT[route],false):
                check(not prior.flags.get(CHECKPOINT[route],false),"检查点必须由本次行动触发")
                await reload_and_replay(prior,plan)
                replayed = true
            if path.size() > 1 and game.campaign.flags.get(path.front()[3],false):
                path.pop_front()
        if game.mode == "idle" and game.turn == turn:
            button("end_turn")
            button("confirm")
    check(game.mode == "dialogue" and not game.campaign.opening,"通关 %s %s" % [key,paths])
    if failed:
        return
    if ch == 18:
        check(replayed,"缺少读档回溯 "+key)
    var fallen := []
    for u: Dictionary in game.army:
        if u.team == 0 and u.hp <= 0:
            fallen.append(u.id)
    print(key," T",game.turn," 倒下 ",fallen," ",game.message)
    button("skip_lines")
    check(game.mode == "victory" and game.campaign.flags.get("result_%d" % ch) == "victory","胜利 "+key)
    if ch < 19:
        check(not game.campaign.flags.get("finale_complete",false),"提前结局 "+key)
        button("progress")
        check(game.mode == "camp","返回据点 "+key)
    else:
        verify_ending()
        button("progress")
        check(game.mode=="ending" and game.ending.visible,"战后回顾 "+route)
        if failed:
            print(game.message,game.campaign.book.last_error)
            return
        check(game.ending.legacy.points==3,"每一战役只奖励一次")
        game.ending.operate("back")
        button("load")
        button("archive")
        check(game.mode=="ending" and game.ending.legacy.points==3,"周目重开不重复奖励")
        if route=="S":
            for op: String in ["cycle","ok","down","ok","down","ok","down","ok"]:
                game.ending.operate(op)
            check(game.mode=="dialogue" and game.campaign.chapter==0,"继承开局")
            var archive := game.campaign.book.read_archive()
            check(archive.legacy.points==0 and archive.company.camp.gold==2000 and archive.company.camp.xp_percent==125,"扣费与开局一起写入")
            boot()
            await process_frame
            button("load")
            button("archive")
            check(game.campaign.chapter==0 and game.campaign.company.camp.gold==2000,"继承开局重启")


func find_unit(id: int) -> int:
    for i in game.army.size():
        if game.army[i].id == id:
            return i
    return -1


func on_team(id: int, team: int) -> bool:
    var index := find_unit(id)
    return index >= 0 and game.army[index].team == team


func choose_move(u: Dictionary, path: Array) -> Dictionary:
    var plan := Match.AI.choose(u,game.army,game.rows,game.board_script,game.combat)
    if path.is_empty():
        # 后队不追击，给领队留出通道。七塔另按各区队伍推进。
        var hold: bool = u.id > 6 and plan.victim.is_empty() and not u.has("tower_zone")
        if plan.dest in game.campaign.markers() or hold:
            return {"dest":u.pos,"target":Match.NONE}
    else:
        var goal := Fields.pos(path.front())
        var stops: Array = game.board_script.reachable(u,game.army,game.rows)
        var dest: Vector2i = u.pos
        for p: Vector2i in game.board_script.path_to(u,goal,game.army,game.rows):
            if p in stops:
                dest = p
        if dest != u.pos or dest == goal or plan.victim.is_empty():
            return {"dest":dest,"target":Match.NONE}
    return {"dest":plan.dest,"target":plan.victim.get("pos",Match.NONE)}


func execute_move(index: int, plan: Dictionary) -> void:
    move(index,plan.dest,plan.target)
    if game.mode == "choice":
        var prompt: String = game.campaign.flags.operation_pending
        check(ANSWERS.has(prompt),"意外选择 "+prompt)
        if not failed:
            button("answer_"+ANSWERS[prompt])


func reload_and_replay(prior: Dictionary, plan: Dictionary) -> void:
    var slot := "manual_0%d" % (ROUTES.find(route)+1)
    var after := game.snapshot()
    var terrain := game.rows.duplicate()
    var remaining := game.campaign.book.remaining
    check(game.mode == "idle" and game.campaign.book.can_undo(),"检查点应可回溯")
    verify_checkpoint(true)
    button("save")
    button(slot)
    button("menu")
    button("confirm")
    if failed:
        return
    boot()
    await process_frame
    button("load")
    button(slot)
    check(game.mode == "idle" and game.snapshot() == after and game.rows == terrain,"战中读档 "+route)
    button("undo")
    check(game.snapshot() == prior and game.campaign.book.remaining == remaining-1,"回溯 "+route)
    verify_checkpoint(false)
    execute_move(find_unit(1),plan)
    check(game.snapshot() == after and game.rows == terrain,"回溯重演 "+route)
    if not failed:
        print("18",route," T",game.turn," 存读回溯一致 ",CHECKPOINT[route])


func verify_checkpoint(open: bool) -> void:
    match route:
        "A":
            check(game.rows[7][12] == ("b" if open else "#"),"吊桥地形")
        "B":
            for id: int in [2,3]:
                check(find_unit(id) == -1 if open else on_team(id,1),"旧友放行与回溯 %d" % id)
        "C":
            check(game.rows[10][13] == ("=" if open else "#"),"圣门地形")
        "S":
            check(game.rows[7][9] == ("=" if open else "#"),"七塔中门")


func verify_ending() -> void:
    var flags := game.campaign.flags
    check(flags.get("ending") == route and flags.get("finale_complete",false),"终局 "+route)
    for ch in range(17,20):
        check(flags.get("result_%d" % ch) == "victory","跨章胜利记录 %d" % ch)
    for key: String in ENDINGS[route]:
        check(flags.get(key,false),"终局标记 "+key)
    if route == "B":
        check(flags.get("lisette_fate") == "exile" and not flags.get("dead_18",false),"莉赛特存活")
        check(flags.get("friends_returned") == [3] and flags.get("friends_escaped") == [2],"旧友去向")
    if route == "S":
        check(flags.get("towers_synced",false),"七塔同步")
        for id: int in game.campaign.company.members:
            check(id <= 34,"临时工兵不得写入军团")
