extends "campaign.gd"

const Border = Match.Run.Frontier
const Atlas = preload("res://assets/frontier/atlas.gd")


func camp(key: String) -> void:
    if failed:
        return
    var hub := game.hub
    check(game.mode == "camp" and not game.hud.visible,"camp modal "+key)
    for i in hub.rows.size():
        if hub.rows[i].key == key:
            for j in posmod(i-hub.selected,hub.rows.size()):
                pad(JOY_BUTTON_DPAD_DOWN)
            pad(JOY_BUTTON_A)
            return
    check(false,"missing camp option "+key)


func depart(ch: int) -> void:
    camp("depart")
    camp("go")
    if game.mode == "choice" and game.prompt == "最后会面":
        button("answer_depart")
    check(game.mode == "dialogue" and game.campaign.chapter == ch,"depart %d" % ch)
    check(Atlas.field(game.rows) != null and game.duel.backdrop == Atlas.backdrop(ch),"atlas")
    button("skip_lines")


func answer() -> void:
    while game.mode == "choice" and not failed:
        button("answer_"+game.choices[0].id)


func battle(ch: int) -> void:
    for i in 16:
        if game.mode != "idle" or failed:
            break
        var turn := game.turn
        for u: Dictionary in game.army.duplicate():
            if game.mode != "idle" or game.turn != turn or failed:
                break
            if u.team != 0 or u.hp <= 0 or u.acted:
                continue
            var plan := Match.AI.choose(u,game.army,game.rows,game.board_script,game.combat)
            if ch == 2 and u.id == 1:
                plan = {"dest":u.pos,"victim":{}}
            if ch == 4:
                var stops: Array = game.board_script.reachable(u,game.army,game.rows)
                if u.id == 1:
                    var safest := -1
                    for cell: Vector2i in stops:
                        var nearest := 100
                        for foe: Dictionary in game.army:
                            if foe.team == 1 and foe.hp > 0:
                                var delta: Vector2i = (foe.pos-cell).abs()
                                nearest = mini(nearest,delta.x+delta.y)
                        if nearest > safest:
                            safest = nearest
                            plan = {"dest":cell,"victim":{}}
                elif u.id == 2 and Border.CITADEL in stops:
                    plan = {"dest":Border.CITADEL,"victim":{}}
                elif plan.victim.is_empty():
                    plan.dest = u.pos
            move(game.army.find(u),plan.dest,plan.victim.get("pos",Match.NONE))
            answer()
        if game.turn == turn and game.mode == "idle":
            button("end_turn")
            button("confirm")
            answer()
    check(game.mode == "dialogue" and not game.campaign.opening,"clear chapter %d" % ch)
    if not failed:
        print("Chapter ",ch," T",game.turn," ",game.message)
    button("skip_lines")
    button("progress")


func run() -> void:
    await through_village()
    button("progress")
    camp("party")
    camp("unit")
    camp("skills")
    check(game.mode == "skills" and game.hud.view.options.size() == 36,"first 36")
    await capture("skills")
    button("equip_aim")
    check("aim" not in game.skill_unit.arts.equipped,"unequip")
    button("equip_aim")
    button("later")
    pad(JOY_BUTTON_B)
    pad(JOY_BUTTON_B)
    pad(JOY_BUTTON_B)
    camp("save")
    button("manual_02")
    var settled := game.campaign.company.snapshot()
    camp("menu")
    camp("quit")
    boot()
    await process_frame
    button("load")
    button("manual_02")
    check(game.mode == "camp" and settled == game.campaign.company.snapshot(),"camp restore")
    depart(2)
    await capture("bridge")
    var prior := game.snapshot()
    move(0,Border.CROSSING)
    check(game.mode == "choice","bridge choice")
    await capture("choice")
    pad(JOY_BUTTON_A)
    check(Atlas.field(game.rows) == Atlas.BROKEN,"burn bridge")
    check(game.rows[8][8]=="b" and game.rows[4][8]=="r","detour")
    button("save")
    button("manual_03")
    button("undo")
    check(game.snapshot()==prior and Atlas.field(game.rows)==Atlas.BRIDGE,"bridge rollback")
    move(0,Border.CROSSING)
    button("answer_rescue")
    check(not game.campaign.flags.get("bridge_cut",true),"rescue")
    move(1,Border.REFUGEES)
    check(game.campaign.flags.get("joined_07",false),"join mage")
    battle(2)
    if failed:
        finish_suite("FRONTIER_OK")
        return
    var members := game.campaign.company.members.duplicate(true)
    depart(3)
    check(game.army[0].id == 21 and game.army[0].temporary,"perspective")
    await capture("snow")
    battle(3)
    if failed:
        finish_suite("FRONTIER_OK")
        return
    for id: int in members:
        check(game.campaign.company.members[id]==members[id],"protect company %d" % id)
    check(game.campaign.company.members.has(31),"return")
    depart(4)
    await capture("keep")
    battle(4)
    check(game.turn == 8 and game.campaign.flags.get("round_4",0)==8,"8 rounds")
    camp("world")
    await capture("world")
    camp("shop")
    camp("buy")
    check(game.campaign.company.camp.inventory.get("potion",0)>0,"shop")
    finish_suite("FRONTIER_OK")
