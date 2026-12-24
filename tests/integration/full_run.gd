extends "march_play.gd"

const Council = preload("council_play.gd")
const Finale = preload("finale_play.gd")


func run() -> void:
    route = "A"
    boot()
    await process_frame
    pad(JOY_BUTTON_A)
    # 新游戏会随机化种子，在首次行动前固定战斗与成长。
    game.rng.seed = SEED
    game.campaign.seed_value = SEED
    button("skip_lines")
    move(1,Maps.CIVILIAN)
    move(0,Vector2i(7,6))
    move(2,Vector2i(7,7))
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
        for key: String in Finale.ENDINGS[route]:
            check(flags.get(key,false),"终局标记 "+key)
    finish_suite("FULL_RUN_OK")


func record(ch: int) -> void:
    if failed:
        return
    var c := game.campaign
    check(c.chapter == ch and c.seed_value == SEED,"章节与种子")
    check(game.mode == ("victory" if ch == 0 else "camp"),"结算 %d" % ch)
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
        button("answer_A")
        button("answer_confirm")
    else:
        var paths: Dictionary = Council.TARGETS[ch].duplicate(true) if ch < 16 else {1:Finale.Fields.SITES[str(ch)+route].duplicate()}
        if ch == 13:
            # 让南侧幸存的莉娅接应证人。
            paths[5] = paths[4]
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
                elif ch > 16 and (plan.dest in game.campaign.markers() or (u.id > 6 and plan.victim.is_empty())):
                    plan = {"dest":u.pos,"victim":{}}
                if u.id == 1 and ((ch == 12 and turn <= 2) or (ch >= 14 and not rush and turn <= 3)):
                    plan = {"dest":u.pos,"victim":{}}
                move(game.army.find(u),plan.dest,plan.victim.get("pos",Match.NONE))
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
                move(index,dest)
                if path.size() > 1 and dest == path.front():
                    path.pop_front()
            else:
                var plan := Match.AI.choose(u,game.army,game.rows,game.board_script,game.combat)
                move(index,plan.dest,plan.victim.get("pos",Match.NONE))
            decide()
        if game.turn == turn and game.mode == "idle":
            button("end_turn")
            button("confirm")
            decide()
    check(game.mode == "dialogue" and not game.campaign.opening,"通关 %d %s" % [ch,path])
    button("skip_lines")
    button("progress")
