extends "../integration/missions.gd"

const Ops = preload("res://content/optional/operations.gd")
const Growth = preload("res://progression/growth.gd")
const ROUTES := {
    101:["民居"], 102:["西门","军令","弑君","审判席"],
    103:["壁画","山谷","白榆","古林","石碑"], 104:["传闻","茶馆","村井","民居"],
    105:["墓地","告示","难民","手稿","诊室"], 106:["动力","演算","记忆","手稿","机组","中枢"],
    107:["老兵","西口"], 111:["种仓","林屋"], 112:["南障","北障"],
    113:["西台","东台"], 114:["渡船"], 116:["西卷","东卷","地窖"]
}
const PICKS := {101:"separate",103:"seal",104:"rescue",105:"limit",107:"lead"}
var wins := 0


func run() -> void:
    for id: int in Ops.Maps.ALL:
        failed = false
        boot()
        await process_frame
        var c := game.campaign
        c.seed_value = 47
        game.rng.seed = 47
        c.chapter = 14
        for n in range(1,9):
            var u := c.make_unit(n,Vector2i.ZERO)
            # 渡船五轮限时，额外培养骑兵以便主将登船前清场。
            if id==114 and n in [2,3,6]:
                Growth.objective(u,1000,u.level,47,100)
            if n == 1:
                Growth.objective(u,1900,1,47,100)
                Match.Run.Careers.train(u,"sword",250)
            game.army.append(u)
        c.initial = game.snapshot()
        c.settle(game.army)
        game.enter_camp()
        print("MAP ",id)
        if id == 107:
            retreat()
        play_map(id)
        if not failed:
            wins += 1
    failed = wins != 14
    print("wins ",wins)
    finish_suite("M16_routes_OK")


func play_map(id: int) -> void:
    camp("missions")
    if id >= 108:
        button("answer_next")
    button("answer_map%d"%id)
    button("answer_begin")
    check(game.mode=="dialogue" and game.campaign.chapter==id,"进入")
    button("skip_lines")
    if failed:
        return
    var before := game.snapshot()
    move(0,game.army[0].pos)
    button("undo")
    check(game.snapshot()==before,"回溯")
    var route: Array = ROUTES.get(id,[]).duplicate()
    for round_index in 30:
        if failed or game.mode!="idle":
            break
        var turn := game.turn
        var order := game.army.duplicate()
        if id==114 and turn==5:
            order.append(order.pop_front())
        for u: Dictionary in order:
            if failed or game.mode!="idle" or turn!=game.turn:
                break
            if u.team!=0 or u.acted or u.hp<=0:
                continue
            var i := game.army.find(u)
            var state: Dictionary = game.campaign.flags.optional_run
            if id==105:
                while not route.is_empty() and state.get(route.front(),false):
                    route.pop_front()
            if id==113 and i==1 and state.step<2:
                advance(i,Vector2i(10,3))
            elif id==114 and i==1 and not state.get("北闸",false):
                advance(i,Vector2i(9,3))
            elif id==107 and turn==1 and i in [6,7]:
                move(i,Vector2i(7,4 if i==6 else 10))
            elif i==0 and id==108:
                advance(i,Vector2i(state.cart,7))
            elif i==0 and not route.is_empty() and not (id==104 and state.step in [1,2]):
                var goal: Vector2i = Ops.Maps.MAPS[id].sites[route.front()]
                advance(i,goal)
                if u.pos==goal and (id!=113 or state.step==1 or game.mode=="dialogue"):
                    route.pop_front()
            else:
                auto_move(i)
            if game.mode=="choice":
                button("answer_"+PICKS.get(id,""))
        if game.mode=="idle" and turn==game.turn:
            end_round()
        if game.mode=="choice":
            button("answer_"+PICKS.get(id,""))
    check(game.mode=="dialogue" and not game.campaign.opening,"胜利 "+str(route))
    button("skip_lines")
    check(game.mode=="victory","胜利结算")
    print("T",game.turn)
    button("progress")
    var c := game.campaign
    check(game.mode=="camp" and c.chapter==14 and c.mission.is_empty() and not c.flags.has("optional_run"),"返回")
    if id<110:
        check(c.flags.get("optional_done_%d"%id,false),"完成标志")
    elif id in Ops.Maps.EXTRA:
        check(c.flags.get("optional_extra_%d"%id,false),"限时任务结算")
    else:
        check(c.company.camp.bounties==1,"悬赏结算")
    var recruit_id: int = Ops.HIDDEN.get(id,24 if id==101 else 0)
    if recruit_id:
        check(c.company.members.has(recruit_id) and c.flags.get("joined_%d"%recruit_id,false),"招募")


func advance(i: int, goal: Vector2i) -> void:
    var u: Dictionary = game.army[i]
    var path: Array = game.board_script.path_to(u,goal,game.army,game.rows)
    var cells: Array = game.board_script.reachable(u,game.army,game.rows)
    path.reverse()
    for cell: Vector2i in path:
        if cell in cells and (cell!=u.pos or goal==cell):
            move(i,cell)
            return
    auto_move(i)


func auto_move(i: int) -> void:
    var plan := Match.AI.choose(game.army[i],game.army,game.rows,game.board_script,game.combat)
    move(i,plan.dest,plan.victim.get("pos",Match.NONE))
