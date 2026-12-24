extends "march_play.gd"

const Council = preload("council_play.gd")
const Finale = preload("finale_play.gd")


var trial_seed := SEED
var flank := "A"


# 第三章粮车全毁后必须由皇女送信。全歼后 AI 只会原地待机，改走粮仓，
# 保留原来的回合上限、路径判定和实际送达事件。
func move(index: int, cell: Vector2i, target := Match.NONE) -> void:
    if failed:
        return
    if game.campaign.chapter==3 and game.campaign.flags.get("cart_hp",3)==0 and target==Match.NONE:
        var u: Dictionary = game.army[index]
        if u.id==21 and cell==u.pos and not game.army.any(func(other: Dictionary) -> bool:
                return other.team==1 and other.hp>0):
            cell = step(u,Border.DEPOT)
            print("粮车损毁，皇女送信 T",game.turn," ",cell)
    super.move(index,cell,target)


# 浮动命令可能盖住合法落点或攻击目标。仅在格心被按钮挡住时用手柄指向同一格，
# 避免误按“指定途经点”等命令。仍由棋盘的选择、移动和攻击预览判定合法性。
func tap(cell: Vector2i) -> void:
    if failed:
        return
    var prior := game.mode
    var actor: int = game.selected.get("id",-1)
    var center := game.board.to_global(Vector2(cell)*32 + Vector2(16,16))
    var blocked := false
    if prior in ["selected","moved"]:
        for key: String in game.hud.active:
            var control: Button = game.hud.buttons[key]
            if control.is_visible_in_tree() and control.get_global_rect().has_point(center):
                print("HUD 遮挡 ",key," 第",game.campaign.chapter,"章 T",game.turn," 手柄选格 ",cell)
                blocked = true
                break
    if blocked:
        point_with_pad(cell)
    else:
        super.tap(cell)
    if prior=="idle":
        check(game.mode=="selected" and game.selected.get("pos")==cell,"选择位置 "+str(cell))
    elif game.mode=="preview":
        check(game.selected.get("id")==actor and game.target.get("pos")==cell,"攻击目标 "+str(cell))
    elif prior in ["selected","moved"]:
        check(game.mode=="moved" and game.selected.get("id")==actor and game.selected.get("pos")==cell,
            "移动落点 "+str(cell))


func point_with_pad(cell: Vector2i) -> void:
    var cursor: Vector2i = game.selected.pos
    # 切换输入设备时导航从当前单位定位，刚移动完可能先聚焦命令面板。
    for i in game.rows.size()+game.rows[0].length()+2:
        if cursor==cell:
            break
        if cursor.x!=cell.x:
            pad(JOY_BUTTON_DPAD_RIGHT if cursor.x<cell.x else JOY_BUTTON_DPAD_LEFT)
        else:
            pad(JOY_BUTTON_DPAD_DOWN if cursor.y<cell.y else JOY_BUTTON_DPAD_UP)
        if game.hud.focused!="":
            pad(JOY_BUTTON_B)
        cursor = game.hover_cell
    check(cursor==cell and game.hud.focused=="","手柄未指向 "+str(cell))
    if not failed:
        pad(JOY_BUTTON_A)


func run() -> void:
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("--seed="):
            trial_seed = arg.trim_prefix("--seed=").to_int()
        if arg=="--harbor":
            flank = "B"
    route = flank
    var branch := "A"
    for id: String in ["B","C","S"]:
        if "--branch-"+id in OS.get_cmdline_user_args():
            if branch != "A":
                push_error("一次只指定一条议会路线")
                failed = true
                finish_suite("FULL_RUN_OK")
                return
            branch = id
    print("种子 ",trial_seed," 金港 B → 议会 " if flank=="B" else " 雪堡 A → 议会 ",branch)
    boot()
    await process_frame
    pad(JOY_BUTTON_A)
    # 新游戏会随机化种子，在首次行动前固定战斗与成长。
    game.rng.seed = trial_seed
    game.campaign.seed_value = trial_seed
    game.tactical = "--tactical" in OS.get_cmdline_user_args()
    button("skip_lines")
    move(1,Maps.CIVILIAN)
    move(0,Vector2i(7,6))
    move(2,Vector2i(7,7))
    # 战术模式下，南门追兵有时已在敌方回合被反击击倒。
    if game.at(Vector2i(7,8)).get("team",-1)==1:
        move(1,Vector2i(6,8),Vector2i(7,8))
    move(0,Maps.EXIT)
    button("skip_lines")
    record(0)
    button("progress")
    button("skip_lines")
    move(1,Maps.FORGE)
    move(0,Maps.HOME)
    move(2,Vector2i(9,10))
    for i in 16:
        if failed or game.mode != "idle":
            break
        var round_number := game.turn
        for index in [1,2,9,10,0]:
            if game.mode != "idle" or game.turn != round_number or failed:
                break
            if index >= game.army.size():
                continue
            var unit: Dictionary = game.army[index]
            if unit.hp <= 0 or unit.acted:
                continue
            if index != 0 and not game.campaign.flags.get("lia_recruited",false) and Maps.HUT in game.board_script.reachable(unit,game.army,game.rows):
                move(index,Maps.HUT)
                continue
            var plan := Match.AI.choose(unit,game.army,game.rows,game.board_script,game.combat)
            if index == 0 and plan.dest != Maps.HOME:
                move(index,Maps.HOME)
            else:
                move(index,plan.dest,plan.victim.get("pos",Match.NONE))
        if game.mode == "idle" and game.turn == round_number:
            button("end_turn")
            button("confirm")
    check(game.campaign.flags.get("lia_recruited",false),"招募莉娅")
    check(game.mode == "dialogue","守村成功")
    button("skip_lines")
    check(game.mode == "victory","第一章胜利")

    button("progress")
    record(1)
    for ch in range(2,20):
        if failed:
            break
        if ch <= 4:
            depart(ch)
            if ch == 2:
                move(0,Border.CROSSING)
                button("answer_rescue")
                move(1,Border.REFUGEES)
            battle(ch)
        elif ch <= 10:
            play_chapter(ch)
        else:
            camp("world")
            camp("depart")
            camp("go")
            if game.mode == "choice" and game.prompt == "最后会面":
                button("answer_depart")
            check(game.mode == "dialogue" and game.campaign.chapter == ch,"出征 %d" % ch)
            button("skip_lines")
            if ch == 16:
                route = branch
            if ch == 14 and "--rush14" in OS.get_cmdline_user_args():
                late(ch,true)
                if game.mode == "defeat":
                    print("第十四章突进 T",game.turn," ",game.message)
                    button("retry")
                    check(game.mode == "idle" and game.turn == 1,"战败重试")
            if game.mode != "camp":
                late(ch)
        record(ch)
    if not failed:
        var flags := game.campaign.flags
        check(flags.get("ending") == route and flags.get("finale_complete",false),"终局")
        if route == "B":
            check(flags.get("lisette_fate") == "exile","莉赛特流放")
        elif route == "S":
            check(flags.get("towers_synced",false),"七塔同步")
        for key: String in Finale.ENDINGS[route]:
            check(flags.get(key,false),"终局标记 "+key)
    finish_suite("FULL_RUN_OK")


func record(ch: int) -> void:
    if failed:
        return
    var c := game.campaign
    check(c.chapter == ch and c.seed_value == trial_seed,"章节与种子")
    check(game.mode == ("ending" if ch==19 else ("victory" if ch==0 else "camp")),"结算 %d" % ch)
    if ch == 19:
        check(game.ending.visible and game.ending.legacy.points==3,"结局回顾与通关积分")
    if ch >= 2:
        check(c.flags.get("result_%d" % ch) == "victory","胜利 %d" % ch)
    var levels := {}
    for id: int in c.company.members:
        levels[id] = c.company.members[id].level
    if ch == 0:
        for unit: Dictionary in game.army:
            if unit.team == 0:
                levels[unit.id] = unit.level
    var stock := c.company.camp
    print("结算 ",ch," T",game.turn," [金,矿,稀有] ",[stock.get("gold",0),stock.get("ore",0),stock.get("rare",0)]," 等级 ",levels)


func late(ch: int, rush := false) -> void:
    if failed:
        return
    if ch == 16:
        if route == "S":
            prepare_s()
        var status := Council.Ops.eligibility(game.campaign.flags)
        print("议案资格 ",status)
        check(status[route].ready,"未满足议案条件 "+route)
        if route == "S":
            check(not status.S.eligible,"尚未主动提案")
        button("answer_"+route)
        check(Council.Ops.eligibility(game.campaign.flags)[route].eligible,"主动提案 "+route)
        button("answer_confirm")
        check(game.campaign.flags.get("route") == route and game.campaign.flags.get("route9") == flank,"路线确认")
    else:
        var paths: Dictionary = Council.TARGETS[ch].duplicate(true) if ch < 16 else {1:Finale.Fields.SITES[str(ch)+route].duplicate()}
        if ch == 13:
            # 让南侧幸存的莉娅接应证人。
            paths[5] = paths[4]
        if ch == 18 and route == "B":
            paths[1].remove_at(2)
        if ch == 18 and route == "S":
            paths = {1:paths[1].slice(0,2),2:paths[1].slice(2,5),3:paths[1].slice(5)}
        var picks: Dictionary = Council.PICKS if ch < 16 else Finale.ANSWERS
        for i in 25:
            if failed or game.mode != "idle":
                break
            var turn := game.turn
            for u: Dictionary in game.army.duplicate():
                if failed or game.mode != "idle" or turn != game.turn:
                    break
                if u.team != 0 or u.hp <= 0 or u.acted:
                    continue
                # 17B 下令后罗兰可能即时离队，跳过旧队列中的离队者。
                var index := game.army.find(u)
                if index < 0:
                    continue
                var path: Array = paths.get(u.id,[])
                # 队友也可护住档案，已达成则直接前往大殿。
                if ch == 13 and u.id == 1 and path.size() > 1 and game.campaign.flags.get("archive_safe",false):
                    path.pop_front()
                var plan := Match.AI.choose(u,game.army,game.rows,game.board_script,game.combat)
                if not path.is_empty():
                    var goal: Vector2i = path.front() if ch < 16 else Finale.Fields.pos(path.front())
                    var dest := step(u,goal)
                    if dest == goal or plan.victim.is_empty() or (ch > 16 and dest != u.pos):
                        plan = {"dest":dest,"victim":{}}
                    if ch < 16 and plan.dest == goal and path.size() > 1:
                        path.pop_front()
                elif ch<=15 and turn>=(4 if ch==11 else 12) and u.pos in paths.get(41 if ch==15 else 1,[]) and plan.victim.is_empty():
                    for free: Vector2i in game.board_script.reachable(u,game.army,game.rows):
                        if free not in paths.get(41 if ch==15 else 1,[]) and not game.campaign.markers().has(free):
                            plan = {"dest":free,"victim":{}}
                            break
                elif ch > 16:
                    # 罗兰可从断契点攻击，击败首领后让出该格。
                    var seal := Vector2i(17,7)
                    var duelist: bool = ch == 19 and route == "C" and u.id == 2
                    var hold: bool = u.id > 6 and plan.victim.is_empty() and not u.has("tower_zone")
                    var reserved: bool = plan.dest in game.campaign.markers()
                    var strike: bool = duelist and plan.dest == seal and not plan.victim.is_empty()
                    if duelist and u.pos == seal and plan.victim.is_empty():
                        plan = {"dest":step(u,Vector2i(18,8)),"victim":{}}
                    elif hold or (reserved and not strike):
                        plan = {"dest":u.pos,"victim":{}}
                # 若负责南村的骑士倒下，转派后队救人，仍须在第八声号角前完成。
                if ch==11 and u.id>=4 and turn>=4 and not game.campaign.flags.get("village_south",false):
                    if not game.army.any(func(actor): return actor.id==3 and actor.hp>0):
                        var south := Vector2i(11,10)
                        if south in game.board_script.reachable(u,game.army,game.rows):
                            plan = {"dest":south,"victim":{}}
                        elif u.id in [6,9] and plan.victim.is_empty():
                            plan.dest = step(u,south)
                # 护送结束后友军可能在中廊连成一排，挡住王子的全部合法落点。
                if ch==13 and turn>=12 and u.id!=1 and u.pos.y==7 and game.campaign.flags.get("archive_safe",false) and not game.army.any(func(other: Dictionary) -> bool: return other.team==1 and other.hp>0):
                    for side: Vector2i in game.board_script.reachable(u,game.army,game.rows):
                        if side.y!=7 and not game.campaign.markers().has(side):
                            plan = {"dest":side,"victim":{}}
                            print("听证中廊让路 T",turn," ",u.name," ",side)
                            break
                if ch==14 and u.id==1 and turn>3 and not rush and not game.campaign.flags.get("autonomy_decided",false) and Vector2i(5,7) in game.board_script.reachable(u,game.army,game.rows):
                    plan = {"dest":Vector2i(5,7),"victim":{}}
                if u.id == 1 and ((ch == 12 and turn <= 2) or (ch >= 14 and not rush and turn <= 3)):
                    plan = {"dest":u.pos,"victim":{}}
                # 圣门与断契点紧邻首领，先让罗兰接战。
                if route == "C" and ch >= 18 and u.id == 1 and turn in [9,10,11]:
                    plan = {"dest":u.pos,"victim":{}}
                move(index,plan.dest,plan.victim.get("pos",Match.NONE))
                if game.mode == "choice":
                    var key: String = game.campaign.flags.operation_pending
                    check(picks.has(key),"意外选择 "+key)
                    button("answer_"+picks.get(key,""))
                if ch > 16 and path.size() > 1 and game.campaign.flags.get(path.front()[3],false):
                    path.pop_front()
            if game.turn == turn and game.mode == "idle":
                button("end_turn")
                button("confirm")
        if rush and game.mode == "defeat":
            return
        check(game.mode == "dialogue" and not game.campaign.opening,"通关 %d %s" % [ch,paths])
    button("skip_lines")
    check(game.mode == "victory","胜利")
    button("progress")


# 允许队友提前开锁，第五章不强制王子回溯。
func fight(ch: int, lead: int) -> void:
    if ch==9 and flank=="B":
        super.fight(ch,lead)
        return
    var path: Array = PATHS[ch].duplicate()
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
                var trapped := Match.AI.choose(u,game.army,game.rows,game.board_script,game.combat)
                if dest==u.pos and dest!=path.front() and turn>6 and game.at(path.front()).get("team",-1)==1:
                    move(index,trapped.dest,trapped.victim.get("pos",Match.NONE))
                else:
                    move(index,dest)
                if path.size() > 1 and dest == path.front():
                    path.pop_front()
            else:
                var plan := Match.AI.choose(u,game.army,game.rows,game.board_script,game.combat)
                if turn>=6 and u.pos in path and plan.victim.is_empty():
                    for free: Vector2i in game.board_script.reachable(u,game.army,game.rows):
                        if free not in path and not game.campaign.markers().has(free):
                            plan = {"dest":free,"victim":{}}
                            break
                move(index,plan.dest,plan.victim.get("pos",Match.NONE))
            decide()
        if game.turn == turn and game.mode == "idle":
            button("end_turn")
            button("confirm")
            decide()
    check(game.mode == "dialogue" and not game.campaign.opening,"通关 %d %s" % [ch,path])
    button("skip_lines")
    button("progress")


func visit(cell: Vector2i) -> void:
    for i in 6:
        if failed:
            return
        check(game.mode == "idle","议会移动 "+str(cell))
        var dest := step(game.army[0],cell)
        move(0,dest)
        if cell == dest:
            return
    check(false,"议会无法到达 "+str(cell))


func prepare_s() -> void:
    print("会前 ",Council.Ops.checklist(game.campaign.flags))
    button("answer_wait")
    visit(Vector2i(5,7))
    button("answer_S")
    print("缺项 ",game.campaign.report)
    visit(Vector2i(5,4))
    button("answer_wait" if game.campaign.flags.get("eighth_archive",false) else "answer_eighth_archive")
    visit(Vector2i(10,4))
    if game.mode == "choice":
        button("answer_charter")
    else:
        check("联邦保商路" in Council.Ops.checklist(game.campaign.flags).seals.done,"已有联邦支持")
    visit(Vector2i(10,10))
    button("answer_wait")
    visit(Vector2i(5,10))
    button("answer_wait" if game.campaign.flags.get("tower_abbey",false) else "answer_tower_abbey")
    var state := Council.Ops.checklist(game.campaign.flags)
    print("补查后 ",state)
    check(state.research_open and state.seals.met,"补查后开放研究并取得印信")
    visit(Vector2i(10,10))
    button("answer_wait")
    visit(Vector2i(10,7))
    button("answer_cap")
    button("answer_engineers")
    visit(Vector2i(15,7))
