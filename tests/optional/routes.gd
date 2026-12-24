extends SceneTree

const Ops = preload("res://content/optional/operations.gd")
const Maps = preload("res://content/optional/maps.gd")
const Trial = preload("res://core/contracts/trial.gd")
const Board = preload("res://battle/map/board.gd")
const Combat = preload("res://core/combat/combat.gd")
var index: int
var flags: Dictionary
var party: Array
var army: Array
var leader: Dictionary
var sites: Dictionary
var output: Dictionary
var checks := 0
var failures := 0
var rng := RandomNumberGenerator.new()


func test(ok: bool, label: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("%d %s" % [index,label])


func make(id: int, pos: Vector2i) -> Dictionary:
    var u: Dictionary = Trial.roster()[1]
    u.merge({"id":id,"name":"成员%d" % id,"pos":pos,"proficiency":{"sword":250},"mag":2,"res":8,
        "level":18,"xp":0,"rank":"normal","flying":false,"max_durability":25,"durability":23,
        "bag":[{"supply":"potion"}],"forge":0,"rune":""},true)
    return u


func send(phase: String, actor: Dictionary = {}, turn: int = 1, answer: String = "") -> void:
    output = Ops.event(index,phase,actor,army,flags,turn,make,answer)
    test(output.has_all(["choices","result","message"]) and output.choices.size() <= 5,"event shape")
    for option: Dictionary in output.choices:
        test(option.has_all(["id","text","impact"]),"option schema")


func start(id: int, extra: Dictionary = {}, ids: Array = [1,2,3]) -> void:
    index = id
    flags = {"optional_cleared":14}
    flags.merge(extra,true)
    party = []
    for n: int in ids:
        party.append(make(n,Vector2i.ZERO))
    var copy := party.duplicate(true)
    var info := Ops.chapter(id,party,flags,make)
    test(info.has_all(["title","rows","objective","army","markers","intro","outro","brief","location","lead"]),"chapter schema")
    test(info.brief.length()<=16 and copy==party,"short brief and isolated party")
    army = info.army
    leader = army[0]
    sites = Maps.MAPS[id].sites
    send("enter")
    test(output.result=="" and leader.id==info.lead,"opening")


func inspect_map() -> void:
    var rows := Ops.rows(index,flags)
    test(rows.size()==15,"height")
    var ids := {}
    var occupied := {}
    for line: String in rows:
        test(line.length()==20 and line.strip_edges()==line,"width")
        test(line.remove_chars(".frb=#")=="","symbols")
    for u: Dictionary in army:
        test(not ids.has(u.id) and not occupied.has(u.pos),"unique")
        ids[u.id] = true
        occupied[u.pos] = true
        test(rows[u.pos.y][u.pos.x] not in ["#","r"],"spawn")
        if u.team==1:
            var goal := Ops.enemy_goal(index,u,flags,1)
            test(goal==Vector2i(-1,-1) or not Board.path_to(u,goal,[u],rows).is_empty(),"enemy route")
    for pos: Vector2i in Ops.markers(index,flags):
        test(not Board.path_to(leader,pos,[leader],rows).is_empty(),"landmark reachable %s" % pos)
    rows.clear()
    test(Ops.rows(index,flags).size()==15,"row copy")


func unit(id: int) -> Dictionary:
    for u: Dictionary in army:
        if u.id == id:
            return u
    return {}


func visit(site: String, id: int = 0) -> void:
    var actor := leader if id==0 else unit(id)
    actor.pos = sites[site]
    send("action",actor)


func choose(answer: String) -> void:
    var before: Array = output.choices.duplicate(true)
    test(before.any(func(o: Dictionary) -> bool: return o.id==answer),"answer available "+answer)
    flags = bytes_to_var(var_to_bytes(flags))
    send("enter")
    test(before==output.choices,"pending restored")
    send("choice",{},1,"bogus")
    test(before==output.choices,"invalid choice ignored")
    send("choice",{},1,answer)


func defeat_foe(id: int) -> void:
    var foe := unit(id)
    foe.hp = 0
    send("action",leader)


func rounds(limit: int) -> void:
    for i in range(1,limit+1):
        send("round",{},i)


func victory() -> void:
    test(output.result=="victory","win "+str(output))
    var copy := flags.duplicate(true)
    var count := army.size()
    send("round",{},20)
    send("choice",{},20,"seal")
    test(army.size()==count and flags==copy,"idempotent finish")
    if index in Ops.HIDDEN:
        var id: int = Ops.HIDDEN[index]
        test(flags.get("joined_%02d" % id,false) and unit(id).team==0,"hidden recruit")
        for u: Dictionary in army:
            test(u.id==id or u.hp<=0 or u.pos!=unit(id).pos,"landing")
    if index<110:
        test(Ops.chapter(index,party,flags,make).is_empty(),"one shot")
    elif index in Maps.EXTRA:
        test(flags.get("optional_extra_%d" % index,false),"extra complete")
        var again := Ops.chapter(index,party,flags,make)
        test(not flags.optional_run.once and again.title==Maps.MAPS[index].name,"challenge restored")
    print("victory ",index)


func duel() -> void:
    visit("传闻")
    visit("茶馆")
    test(army.size()==2 and leader.id==1,"one on one")
    for id in [101,102]:
        var foe := unit(id)
        for i in 6:
            var hits := Combat.resolve(leader,foe,Ops.rows(index,flags),rng)
            for hit: Dictionary in hits:
                var target := unit(hit.target)
                target.hp -= hit.damage
            send("action",leader)
            if foe.hp<=0:
                break
        test(foe.hp<=0,"duel resolved by Combat")
        if id==101:
            test(leader.weapon=="试炼木剑" and leader.bag.is_empty(),"wooden sword")
        else:
            test(leader.weapon=="守誓者" and leader.bag.size()==1 and leader.durability==23,"restored")
    visit("村井")


func win_map() -> void:
    match index:
        101:
            visit("民居")
            choose("separate")
            defeat_foe(101)
            test(flags.revenge_spared and flags.joined_24,"mercy")
        102:
            visit("审判席")
            test(output.result=="","need evidence")
            for name: String in ["西门","军令","弑君","审判席"]:
                visit(name)
            test(flags.capital_published,"published")
        103:
            visit("石碑")
            test(output.choices.is_empty(),"need clues")
            for name: String in ["壁画","山谷","白榆","古林"]:
                visit(name)
            defeat_foe(101)
            visit("石碑")
            choose("loot")
            choose("cancel")
            choose("seal")
        104:
            duel()
            choose("rescue")
            visit("民居")
            test(flags.sword_training,"sword training")
        105:
            for name: String in ["墓地","告示","难民","手稿","诊室"]:
                visit(name)
            choose("limit")
        106:
            for name: String in ["动力","演算","记忆","手稿","机组","中枢"]:
                visit(name)
            rounds(2)
            var size := army.size()
            send("round",{},2)
            test(output.result=="" and army.size()==size and unit(109).acted,"guard and duplicate")
            send("round",{},3)
        107:
            visit("北营",2)
            visit("南营",3)
            visit("老兵")
            visit("西口")
            rounds(5)
            test(output.choices.is_empty() and output.result=="","hold six")
            send("round",{},6)
            choose("lead")
        108:
            defeat_foe(102)
            for turn in range(1,8):
                leader.pos = Vector2i(flags.optional_run.cart,7)
                send("round",{},turn)
                var x: int = flags.optional_run.cart
                send("round",{},turn)
                test(flags.optional_run.cart==x,"cart reentry")
        111:
            visit("种仓")
            visit("林屋",2)
            test(output.result=="","carrier")
            unit(2).pos = Vector2i(2,6)
            visit("林屋")
        112:
            visit("南障")
            defeat_foe(101)
            test(output.result=="","both bridges required")
            visit("北障")
        113:
            visit("东台")
            test(flags.optional_run.step==0,"order")
            for name: String in ["西台","北台","东台"]:
                visit(name)
        114:
            visit("渡船")
            test(output.result=="","gate")
            visit("北闸")
            visit("渡船")
        115:
            defeat_foe(101)
            rounds(3)
            test(output.result=="","hold four")
            send("round",{},4)
        116:
            visit("西卷")
            visit("东卷")
            visit("地窖")
    victory()


func prerequisites() -> void:
    var p := [make(1,Vector2i.ZERO)]
    var clean := {}
    var list := Ops.offers(14,p,clean)
    test(list.size()==14 and clean.is_empty(),"pure offers")
    for offer: Dictionary in list:
        index = offer.id
        test(offer.has_all(["id","name","description","reason"]) and offer.reason=="","ready")
        test(offer.once == (index in Maps.EXTRA),"special window")
        var stage: int = Maps.MAPS[index].stage
        test(Ops.chapter(index,p,{"optional_cleared":stage-1},make).is_empty(),"too early")
        test(Ops.chapter(index,p,{"optional_cleared":16},make).is_empty()==(index<110),"council cutoff")
        test(Ops.chapter(index,p,{"council_voted":true},make).is_empty()==(index<110),"vote")
        if index in Ops.HIDDEN:
            var recruit: int = Ops.HIDDEN[index]
            var other := p+[make(recruit,Vector2i.ZERO)]
            test(Ops.chapter(index,other,{},make).is_empty(),"existing member")
            for prefix: String in ["joined_","dead_","refused_"]:
                var locked := {}
                locked[prefix+str(recruit)] = true
                test(Ops.chapter(index,p,locked,make).is_empty(),prefix)
    test(Ops.chapter(103,p,{"tomb_looted":true},make).is_empty(),"looted")
    test(Ops.chapter(105,p,{"research_surrendered":true},make).is_empty(),"surrendered")
    test(Ops.chapter(107,p,{"severe_massacre":true},make).is_empty(),"massacre")
    p[0].proficiency.sword = 249
    test(Ops.chapter(104,p,{},make).is_empty(),"requires A")
    p.append(make(2,Vector2i.ZERO))
    test(Ops.chapter(104,p,{},make).lead==2,"best available sword")
    test(Ops.chapter(109,p,{},make).is_empty(),"unknown")


func failures_and_retries() -> void:
    for id: int in [102,103,105,106,107,108,115]:
        start(id)
        if id==106:
            for name: String in ["动力","演算","记忆","手稿","机组","中枢"]:
                visit(name)
        var goal := Ops.enemy_goal(id,unit(101),flags,1)
        if id == 107:
            goal = sites["西口"]
        unit(101).pos = goal
        send("action",unit(101))
        test(output.result=="defeat","landmark lost")
        test(not flags.has("optional_done_%d" % id),"failure no award")
        test(not Ops.chapter(id,party,flags,make).is_empty(),"retry")
    for id: int in [107,108,113,114,115,116]:
        start(id)
        rounds(9)
        test(output.result=="defeat","timeout")
    start(111)
    visit("种仓",2)
    unit(2).hp = 0
    send("action",unit(2))
    test(output.result=="defeat","carrier died")
    start(112)
    visit("南障")
    visit("北障")
    leader.hp = 0
    defeat_foe(101)
    test(output.result=="defeat","failure takes precedence")
    start(104)
    duel()
    choose("fight")
    test(output.result=="defeat" and not flags.has("joined_27"),"failed third trial")
    for stage in [1,2]:
        start(104)
        visit("传闻")
        visit("茶馆")
        if stage==2:
            defeat_foe(101)
        leader.hp = 0
        send("action",leader)
        test(output.result=="defeat" and leader.weapon=="守誓者","retry with equipment")
        test(not Ops.chapter(104,party,flags,make).is_empty(),"first trials retry")


func alternate() -> void:
    start(101)
    visit("军械库")
    choose("raid")
    choose("confirm_raid")
    test(not flags.has("coexistence_closed"),"no consequence before victory")
    defeat_foe(101)
    test(flags.coexistence_closed and flags.reputation==25 and flags.joined_24,"raid")
    start(101,{"reputation":50})
    visit("民居")
    choose("divert")
    defeat_foe(101)
    test(flags.revenge_diverted and flags.revenge_spared,"alternate target")
    start(103,{"dragon_valley":true,"dragon_elm":true,"dragon_forest":true,"dragon_clue":true})
    test(Ops.markers(103,flags).size()==2,"prior clues")
    defeat_foe(101)
    visit("石碑")
    choose("loot")
    choose("confirm_loot")
    test(flags.tomb_looted and flags.refused_26 and not flags.has("joined_26"),"irreversible loot")
    for action: String in ["turn_over","pursue"]:
        start(105,{"grave_clue":true,"heresy_notice":true,"hospital_testimony":true})
        visit("手稿")
        visit("诊室")
        choose(action)
        if action=="turn_over":
            choose("confirm_turn")
            test(flags.research_surrendered and flags.refused_28,"research lost")
        else:
            choose("confirm_hunt")
            test(unit(128).team==1 and not flags.has("joined_28"),"hostile physician")
            defeat_foe(128)
            test(flags.dead_28 and flags.refused_28,"hostile result")
    start(106,{"core_power":true,"core_logic":true,"core_memory":true,"queen_translation":true})
    visit("中枢")
    test(not flags.optional_run.get("active",false),"machine required")
    visit("机组")
    visit("中枢")
    rounds(3)
    test(flags.memory_restored and flags.joined_29,"cores restored")
    for id: int in [21,25]:
        start(107,{"north_rescues":1,"veteran_clue":true},[1,id])
        visit("北营")
        visit("西口")
        rounds(6)
        choose("mentor%d" % id)
        test(flags.baldur_speaker==id and flags.joined_30,"mentor")
    start(107,{"north_rescues":2,"veteran_clue":true})
    visit("西口")
    rounds(6)
    test(output.result=="defeat","must evacuate a local group")
    start(108,{"hearing_passed":true,"optional_done_108":true},[1,2,3,4,5,6,7,8,24,25])
    test(not unit(24).is_empty() and not unit(25).is_empty(),"escort special deployment")
    win_map()
    test(flags.joint_escort,"joint")


# 对限时目标另做逐轮实走。敌人保持初始位置，作为不可穿越的障碍。
func advance(id: int, site: String) -> void:
    var u := unit(id)
    var dest: Vector2i = sites[site]
    if u.pos == dest:
        send("action",u)
        return
    var field := Ops.rows(index,flags)
    var path := Board.path_to(u,dest,army,field)
    var cells := Board.reachable(u,army,field)
    path.reverse()
    for cell: Vector2i in path:
        if cell in cells and cell != u.pos:
            u.pos = cell
            send("action",u)
            return
    test(false,"no valid step to "+site)


func timed_routes() -> void:
    for id: int in [107,111,113,114,116]:
        start(id)
        for turn in range(1,9):
            match id:
                107:
                    if turn == 1:
                        advance(1,"老兵")
                        advance(2,"北营")
                        advance(3,"南营")
                    elif turn == 2:
                        advance(1,"西口")
                111:
                    advance(1,"林屋" if flags.optional_run.has("carrier") else "种仓")
                113:
                    advance(1,["西台","北台","东台"][flags.optional_run.step])
                114:
                    if not flags.optional_run.get("北闸",false):
                        advance(2,"北闸")
                    advance(1,"渡船")
                116:
                    if not flags.optional_run.get("西卷",false):
                        advance(2,"西卷")
                    advance(1,"地窖" if flags.optional_run.get("东卷",false) else "东卷")
            if output.result=="":
                send("round",{},turn)
            if not output.choices.is_empty():
                choose("lead")
            if output.result!="":
                print("movement ",index," round ",turn," ",output.result)
                break
        test(output.result=="victory","movement budget")


func _initialize() -> void:
    rng.seed = 2917
    var layouts := {}
    for i: int in Maps.ALL:
        start(i)
        inspect_map()
        layouts[str(Ops.rows(i,flags))] = true
        win_map()
        start(i)
        leader.hp = 0
        send("action",leader)
        test(output.result=="defeat","lead death")
    test(layouts.size()==14,"unique layouts")
    prerequisites()
    failures_and_retries()
    alternate()
    timed_routes()
    print("optional routes ",checks," checks, failures ",failures)
    quit(int(failures>0))
