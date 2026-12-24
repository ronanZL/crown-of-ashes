extends "frontier.gd"

const SEED := 47
const PATHS := {
    5:[Vector2i(5,4),Vector2i(9,7),Vector2i(14,7),Vector2i(17,3),Vector2i(17,11)],
    6:[Vector2i(12,7),Vector2i(17,7)],
    7:[Vector2i(14,3),Vector2i(14,11),Vector2i(1,7)],
    8:[Vector2i(6,4),Vector2i(17,7),Vector2i(13,10),Vector2i(2,7)],
    9:[Vector2i(8,4),Vector2i(8,10),Vector2i(17,7)],
    10:[Vector2i(4,3),Vector2i(2,7)],
}
const ANSWERS := {
    "unlock":"open", "abbey_exit":"leave", "execution":"confirm", "west_gate":"open",
    "route_A":"confirm", "route_B":"confirm", "snow":"take", "evacuate":"leave",
}
var route: String


func run() -> void:
    for branch: String in ["A","B"]:
        route = branch
        boot()
        await process_frame
        var campaign := game.campaign
        campaign.seed_value = SEED
        game.rng.seed = SEED
        # 只预置第四章结算，后续一律从行路图出征。
        campaign.chapter = 4
        var party := []
        for id: int in [1,2,3,4,5,6,7,8,9,31,32]:
            party.append(campaign.make_unit(id,Vector2i.ZERO))
        campaign.settle(party)
        game.enter_camp()
        for ch in range(5,11):
            play_chapter(ch)
            if ch == 8 and not failed:
                await reload_camp()
            if failed:
                finish_suite("MARCH_PLAY_OK")
                return
    finish_suite("MARCH_PLAY_OK")


func reload_camp() -> void:
    var slot := "manual_01" if route == "A" else "manual_02"
    var before := game.snapshot()
    camp("save")
    button(slot)
    camp("menu")
    camp("quit")
    boot()
    await process_frame
    button("load")
    button(slot)
    check(game.mode == "camp" and game.snapshot() == before,"据点存读 " + route)


func protected_state() -> Dictionary:
    var company := game.campaign.company
    var state := {"members":company.members}
    for key: String in ["gold","ore","rare","inventory","spares"]:
        state[key] = company.camp[key]
    return state.duplicate(true)


func play_chapter(ch: int) -> void:
    var history := ch in [7,10]
    var before := protected_state() if history else {}
    camp("world")
    camp("depart")
    camp("go")
    if game.mode=="choice" and game.prompt=="最后会面":
        button("answer_depart")
    check(game.mode == "dialogue" and game.campaign.chapter == ch,"出征 %d" % ch)
    button("skip_lines")
    if failed:
        return
    var lead := 20 if ch == 7 else (41 if ch == 10 else 1)
    check(game.army[0].id == lead,"领队")
    if history:
        for unit: Dictionary in game.army:
            if unit.team == 0:
                check(unit.get("temporary",false) and (unit.id == lead or unit.id >= 42),"临时出战")
    fight(ch,lead)
    if failed:
        return
    verify_result(ch)
    if history:
        # 第八章出征前由当代补给发放王权之证，历史军团不得带回其他物资。
        if ch == 7:
            check(not before.inventory.has("royal") and game.campaign.company.camp.royal_issued,"王室补给")
            before.inventory.royal = 1
        check(before == protected_state(),"历史视角隔离")


func fight(ch: int, lead: int) -> void:
    var path: Array = PATHS[ch].duplicate()
    var harbor := ch == 9 and route == "B"
    var rewound := false
    if harbor:
        # 王子在商会招募后回撤，骑兵分守两船，其他人只在船边接战。
        path = [Vector2i(4,7),Vector2i(2,7)]
    for i in 40:
        if failed or game.mode != "idle":
            break
        var turn := game.turn
        for u: Dictionary in game.army.duplicate():
            if failed or game.mode != "idle" or game.turn != turn:
                break
            if u.team != 0 or u.hp <= 0 or u.acted:
                continue
            var index := game.army.find(u)
            if u.id == lead:
                var dest := step(u,path.front())
                if ch == 5 and dest == Vector2i(9,7) and not game.campaign.flags.get("abbey_open",false):
                    var prior := game.snapshot()
                    move(index,dest)
                    check(game.mode == "choice","开启铁锁")
                    decide()
                    check(game.rows[7][10] == "=","牢门打开")
                    button("undo")
                    rewound = true
                    check(game.snapshot() == prior and game.rows[7][10] == "#","回溯开锁")
                move(index,dest)
                if path.size() > 1 and dest == path.front():
                    path.pop_front()
            elif harbor and u.id in [2,3]:
                move(index,step(u,Vector2i(5,4) if u.id == 2 else Vector2i(5,10)))
            else:
                var plan := Match.AI.choose(u,game.army,game.rows,game.board_script,game.combat)
                if harbor and (plan.victim.is_empty() or plan.dest.x > 6):
                    move(index,u.pos)
                elif ch == 9 and not harbor and plan.dest in path:
                    # 雪堡的绞盘和城门留给王子，否则友军占位会使寻路失败。
                    var stop: Vector2i = u.pos
                    if stop in path:
                        for cell: Vector2i in game.board_script.reachable(u,game.army,game.rows):
                            if cell not in path:
                                stop = cell
                                break
                    move(index,stop)
                else:
                    move(index,plan.dest,plan.victim.get("pos",Match.NONE))
            decide()
        if game.turn == turn and game.mode == "idle":
            button("end_turn")
            button("confirm")
            decide()
    check(game.mode == "dialogue" and not game.campaign.opening,"通关 %d%s %s" % [ch,route,path])
    if failed:
        return
    if ch == 5:
        check(rewound,"未执行回溯")
    if ch == 9:
        var reward: Dictionary = game.campaign.flags.get("march_reward",{})
        if harbor:
            check(reward.get("gold") == 800 and reward.get("magic_material") == 4,"双船奖励")
        else:
            check(reward.get("ore") == 5 and reward.get("heavy_weapon") == "钢斧","雪堡奖励")
    var fallen := []
    for ally: Dictionary in game.army:
        if ally.team == 0 and ally.hp <= 0:
            fallen.append(ally.id)
    print(route," 第",ch,"章 T",game.turn," 倒下 ",fallen," ",game.message)
    check(game.campaign.flags.get("result_%d" % ch) == "victory","胜利标记")
    button("skip_lines")
    check(game.mode == "victory","结算")
    button("progress")
    check(game.mode == "camp","返回营地")


func verify_result(ch: int) -> void:
    var flags := game.campaign.flags
    var members := game.campaign.company.members
    match ch:
        5:
            check(flags.get("prisoners_saved",false) and flags.get("royal_order",false) and members.has(10),"修院救援")
        6:
            check(flags.get("fort_children",false) and flags.get("gareth_fate") == ("hear" if route == "A" else "execute"),"废堡裁决")
        7:
            check(flags.get("west_gate_open",false) and not members.has(20),"西门回忆")
            check(flags.get("dead_20",false) == (route == "B"),"保留当代生死")
        8:
            check(flags.get("route9") == route and members.has(13),"白榆城分歧")
        9:
            if route == "A":
                check(flags.get("winch_north",false) and flags.get("winch_south",false) and flags.get("military_support",false),"雪堡双盘")
            else:
                check(members.has(16),"商会招募")
                check(game.turn == 6 and flags.get("ships_saved") == 2 and flags.get("federation_support",false),"金港双船")
        10:
            check(game.turn <= 6 and flags.get("elm_destroyed",false) and "elm_school" in flags.get("elm_survivors",[]),"旧城撤离")
    if ch >= 9:
        check(flags.get("route9") == route,"路线延续")
        for id: int in [22,23]:
            var joined := (id == 22) == (route == "A")
            check(members.has(id) == joined and flags.get("joined_%d" % id,false) == joined,"路线招募互斥 %d" % id)


func step(u: Dictionary, goal: Vector2i) -> Vector2i:
    var stops: Array = game.board_script.reachable(u,game.army,game.rows)
    var dest: Vector2i = u.pos
    for cell: Vector2i in game.board_script.path_to(u,goal,game.army,game.rows):
        if cell in stops:
            dest = cell
    return dest


func decide() -> void:
    for i in 4:
        if failed or game.mode != "choice":
            return
        var key: String = game.campaign.flags.operation_pending
        var id: String = ANSWERS.get(key,"")
        if key == "judgment":
            id = "hear" if route == "A" else "execute"
        elif key == "route":
            id = route
        check(not id.is_empty(),"未预期的选择 " + key)
        button("answer_"+id)
    check(game.mode != "choice","选择未完成")
