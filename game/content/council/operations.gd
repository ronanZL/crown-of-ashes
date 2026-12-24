extends RefCounted

const Fields := preload("res://content/council/fields.gd")
const Scenes := preload("res://content/council/scenarios.gd")
const Mandates := preload("res://content/council/mandates.gd")
const Dialogs := preload("res://content/council/dialogs.gd")
const OUT := Vector2i(-1,-1)
const EXIT := Vector2i(2,3)
const DOOR := Vector2i(3,3)
const TOWERS := [Vector2i(5,3),Vector2i(5,11),Vector2i(10,3),Vector2i(10,11),
    Vector2i(15,3),Vector2i(15,11),Vector2i(10,7)]
# 站点名、操作、完成时隐藏的键。持续显示的交互省略第三项。
const SITES := {
    11:{
        Vector2i(5,7):["烽台","canyon","canyon_order"],Vector2i(5,4):["粮仓","levy","levy_decided"],
        Vector2i(11,4):["北村","village_north","village_north"],Vector2i(11,10):["南村","village_south","village_south"],
        Vector2i(17,7):["东哨","outpost"],
    },
    12:{
        Vector2i(5,4):["俘虏","prisoners","captives_housed"],Vector2i(5,10):["批示","aid_order","aid_order"],
        Vector2i(9,7):["皇女","talk","veronica_talk"],Vector2i(11,4):["赈灾簿","relief","north_evidence"],
        Vector2i(11,10):["伤兵","mercy","north_prisoners"],Vector2i(17,7):["帅帐","marshal"],
    },
    13:{
        Vector2i(5,4):["侧闸","gate","side_open"],EXIT:["出口","exit"],
        Vector2i(6,4):["北盘","north_winch","north_winch"],Vector2i(6,10):["南盘","south_winch","south_winch"],
        Vector2i(13,4):["证人","witness_north","witness_north"],Vector2i(13,10):["证人","witness_south","witness_south"],
        Vector2i(10,7):["档案","archive","archive_safe"],Vector2i(11,4):["署名","eighth_archive","eighth_archive"],
        Vector2i(11,10):["税册","tower_capital","tower_capital"],Vector2i(16,7):["大殿","publish"],
    },
    14:{
        Vector2i(7,4):["清泉","spring_north","spring_north"],Vector2i(7,10):["浊泉","spring_south","spring_south"],
        Vector2i(11,7):["水镜","mirror","transfer_verified"],Vector2i(17,7):["林心","mother"],
        Vector2i(5,3):["谷地","valley_ready","valley_ready"],Vector2i(5,11):["山脊","ridge_ready","ridge_ready"],
        Vector2i(5,7):["村议","autonomy","autonomy_decided"],Vector2i(12,3):["塔根","tower_forest","tower_forest"],
        Vector2i(13,11):["工坊","workshop","memory_core"],Vector2i(15,4):["禁术","magic","magic_decided"],
        Vector2i(15,10):["猎场","hunt","nord_support"],Vector2i(10,4):["渡口","trade","federation_support"],
        Vector2i(10,10):["卷宗","papers"],Vector2i(13,7):["调查","towers"],
    },
    15:{Vector2i(16,7):["石版","eighth_history","eighth_history"],Vector2i(18,7):["天衡","ancient"]},
    16:{
        Vector2i(5,7):["案台","routes"],Vector2i(5,4):["卷宗","papers"],Vector2i(5,10):["调查","towers"],
        Vector2i(10,4):["商路","trade","federation_support"],Vector2i(10,10):["猎场","hunt","nord_support"],
        Vector2i(10,7):["研究","research"],Vector2i(15,7):["议席","vote"],
        Vector2i(15,4):["印信","seals"],Vector2i(15,10):["证人","testimony"],
    },
}
const RECORDS := {
    "village_north":"北村的老人坐上了帝国的运粮车。",
    "village_south":"桥下的孩子们跟着白旗走出了火场。",
    "aid_order":"找到了帝国求援书。奥斯温亲笔批示封境，拒绝放粮。",
    "eighth_archive":"薪俸簿里有八份报酬。被剜去的姓名栏还剩半个指印。",
    "tower_capital":"圣塔启用的那年，王都丰收，边境的税粮却减了七成。",
    "spring_north":"清泉的刻度升了三寸。", "spring_south":"浊泉退了三寸，露出发黑的根。",
    "valley_ready":"谷地的渡船已按户编好次序。","ridge_ready":"山脊的粮窖已改作避难所。",
    "tower_forest":"树根沿着石管生长。管道尽头，圣塔正把灾害引向边地。",
    "eighth_history":"抄下了完整的魔力上限公式。石版上留有第八人的手印。",
}


static func eligibility(flags: Dictionary) -> Dictionary:
    return Mandates.eligibility(flags)


static func checklist(flags: Dictionary) -> Dictionary:
    return Mandates.checklist(flags)


static func chapter(index: int, party: Array, flags: Dictionary, make: Callable) -> Dictionary:
    if index < 11 or index > 16:
        return {}
    var army := Scenes.deploy(index,party,flags,make)
    if index == 16:
        flags.council_open = true
    var data := Scenes.story(index,flags)
    data.army = army
    data.rows = rows(index,flags)
    data.markers = markers(index,flags)
    return data


static func rows(index: int, flags: Dictionary) -> Array:
    var field: Array = Fields.FIELDS.get(index,[]).duplicate()
    if index == 11 and flags.get("canyon_order") == "truce":
        field[7] = field[7].replace("rr","bb")
    elif index == 13 and flags.get("side_open",false) and not flags.get("collapsed",false):
        field[3] = "#..=" + field[3].substr(4)
    elif index == 14 and flags.get("spring_north",false) and flags.get("spring_south",false):
        field[7] = field[7].replace("r","b")
    return field


static func _guard(flags: Dictionary) -> bool:
    return flags.get("roland_guard",false) and not flags.get("dead_02",false) and not flags.has("roland_rescue")


static func markers(index: int, flags: Dictionary) -> Dictionary:
    var result := {}
    var sites: Dictionary = SITES.get(index,{})
    for pos: Vector2i in sites:
        var entry: Array = sites[pos]
        if entry.size() > 2 and flags.get(entry[2],false):
            continue
        if index == 13 and entry[1] in ["gate","exit","north_winch","south_winch"] and not _guard(flags):
            continue
        if index == 11 and entry[1] in ["village_north","village_south"] and flags.get("canyon_order") == "pursue":
            continue
        if index == 12 and entry[1] == "mercy" and flags.has("north_prisoners"):
            continue
        result[pos] = entry[0]
    if index == 15:
        for i in TOWERS.size():
            result[TOWERS[i]] = "已亮" if flags.get("beacon_%d" % i,false) else "塔%d" % (i+1)
    return result


static func enemy_goal(index: int, u: Dictionary, flags: Dictionary, _turn: int) -> Vector2i:
    if u.get("team",1) != 1:
        return OUT
    match index:
        11:
            if u.id <= 106 and flags.get("canyon_order") != "pursue":
                return Vector2i(11,4) if u.id % 2 else Vector2i(11,10)
        12:
            if u.id == 112:
                return Vector2i(17,7)
        13:
            if not flags.get("archive_safe",false):
                return Vector2i(10,7)
        14:
            if u.id >= 109:
                return Vector2i(11,7)
        15:
            if u.id == 112:
                return Vector2i(18,7)
    return OUT


static func _reply(message: String = "", result: String = "") -> Dictionary:
    return {"message":message,"result":result,"choices":[]}


static func _find(army: Array, id: int) -> Dictionary:
    for u: Dictionary in army:
        if u.id == id and u.hp > 0:
            return u
    return {}


static func _reputation(flags: Dictionary, amount: int) -> void:
    var old := 45 + 5 * int(flags.get("civilian_saved",false)) + 5 * int(flags.get("refugees_saved",0) == 3)
    old += 5 * int(flags.get("prisoners_saved",false))
    flags.reputation = clampi(int(flags.get("reputation",old)) + amount,0,100)


static func _veronica(flags: Dictionary, points: int) -> void:
    flags.veronica_score = int(flags.get("veronica_score",0)) + points


static func _marshal(flags: Dictionary, fate: String) -> Dictionary:
    flags.marshal_fate = fate
    if fate == "execute":
        flags.dead_25 = true
    var eligible: bool = flags.get("veronica_score",0) >= 5 and flags.get("village_saved",false) \
        and flags.get("veronica_talk",false) and not flags.get("massacre",false)
    if fate == "execute":
        eligible = eligible and flags.get("captives_housed",false) and flags.get("no_reprisals",false)
    flags.veronica_ready = eligible and not flags.get("dead_21",false) and not flags.get("refused_21",false)
    var words: Dictionary = {"trial":"元帅在押，等候公开审判。","exchange":"元帅撤军，约定在王都收复后再见。",
        "investigate":"元帅以受监督的协查人身份同行。","execute":"元帅伏诛，黑旗降下。"}
    return _reply(words[fate] + ("皇女愿到营中会谈。" if flags.veronica_ready else ""),"victory")


static func _loss(army: Array, flags: Dictionary) -> void:
    flags.dead_02 = true
    flags.roland_sacrifice = true
    var roland := _find(army,2)
    if not roland.is_empty():
        roland.hp = 0


static func _answer(key: String, answer: String, army: Array, flags: Dictionary) -> Dictionary:
    var prompt := Dialogs.ask(flags,key)
    var valid := false
    for option: Dictionary in prompt.choices:
        if option.id == answer:
            valid = true
    if not valid:
        return prompt
    flags.erase("operation_pending")
    if answer == "wait":
        return _reply("仍可到地标继续。")
    match key:
        "canyon":
            flags.canyon_order = answer
            if answer == "truce":
                # 撤走帝国军，不触发击杀或掉落。双方仍沿用蓝、红两队协议。
                for i in range(army.size()-1,-1,-1):
                    if army[i].id >= 107 and army[i].id <= 112:
                        army.remove_at(i)
                return _reply("帝国后卫撤出，中桥已通。去南北两村救人。")
            return _reply("中桥封闭。走上下两桥追击，击败帝国后卫长。")
        "levy":
            flags.levy_decided = true
            if answer == "levy":
                flags.forced_levy = true
                _reputation(flags,-15)
                for u: Dictionary in army:
                    if u.team == 0 and u.hp > 0:
                        u.hp = mini(u.hp+8,u.max_hp)
                return _reply("征粮救治全军。村民搬空了粮仓，信望大幅下降。")
            return _reply("粮袋留在村里。村长在仓门上挂回了锁。")
        "prisoners":
            flags.captives_housed = true
            flags.no_reprisals = answer == "pledge"
            return _reply("俘虏已经安置。")
        "marshal":
            if answer == "execute":
                return Dialogs.ask(flags,"execution")
            return _marshal(flags,answer)
        "execution":
            if answer == "back":
                return Dialogs.ask(flags,"marshal")
            return _marshal(flags,"execute")
        "roland_early":
            return Dialogs.ask(flags,"roland_confirm")
        "roland_confirm","collapse":
            if answer == "back":
                return _reply("继续营救罗兰。")
            if answer == "retry":
                return _reply("救援中断。可回溯到第八轮结束前。","defeat")
            _loss(army,flags)
            if key == "roland_confirm":
                return Dialogs.ask(flags,"publish")
            return _reply("罗兰将最后一份档案递出侧廊。钟声停了，他没有出来。")
        "publish":
            flags.publication = answer
            flags.capital_inquiry = true
            if answer == "seal":
                flags.council_threat = true
            return _reply({"public":"三道军令全文公布，证人当庭作证。","limited":"名单公开，案卷暂由书记官保管。",
                "seal":"王令封卷。议员在卫兵注视下离席。"}[answer],"victory")
        "magic":
            flags.magic_decided = true
            if answer == "authorize":
                flags.forbidden_magic = true
                for foe: Dictionary in army:
                    if foe.team == 1:
                        foe.str = maxi(0,foe.str-3)
                return _reply("禁术生效。守卫的力量下降了。")
            return _reply("术式已封存。")
        "autonomy":
            flags.autonomy_decided = true
            flags.local_autonomy = answer == "local"
            return _reply("钥匙交给各村。" if flags.local_autonomy else "钥匙收归王室。")
        "mother":
            flags.queen_found = true
            return _reply("伊蕾娜把第八道影子的拓片放到你手上。","victory")
        "ancient":
            flags.ancient_vote = true
            if not flags.get("eighth_history",false):
                return Dialogs.ask(flags,"recall")
            return _reply("共担方案遭到否决。第八人的名字被凿去。","victory")
        "recall":
            if answer == "copy":
                flags.eighth_history = true
            return _reply("共担方案遭到否决。第八人的名字被凿去。","victory")
        "papers","towers":
            flags[answer] = true
            for item: Dictionary in prompt.choices:
                if item.id == answer:
                    return _reply(item.impact + "。已归档。")
        "routes":
            return _reply(Mandates.summary(flags,answer))
        "trade","hunt":
            flags["federation_support" if key == "trade" else "nord_support"] = true
            return _reply("联邦签署护航公约。" if key == "trade" else "诺德送来盖印的猎场公约。")
        "plan":
            flags.shared_plan = true
            return Dialogs.ask(flags,"executor")
        "executor":
            flags.shared_executor = answer
            return _reply("七塔改造方案和执行人均已落实。请在议会上主动提出共担。")
        "vote":
            if answer == "S":
                flags.sharing_proposed = true
            return Dialogs.ask(flags,"ratify_" + answer)
    if key.begins_with("ratify_"):
        var route := key.right(1)
        if answer == "back" or not eligibility(flags)[route].eligible:
            flags.erase("sharing_proposed")
            return Dialogs.ask(flags,"vote")
        flags.route = route
        if route == "B":
            flags.rebellion = true
            flags.emergency_retained = answer == "retain"
            flags.rebel_leader = 18 if flags.get("joined_18",false) and not flags.get("dead_18",false) else 0
            if flags.rebel_leader == 18:
                flags.left_18 = true
            if flags.emergency_retained and flags.get("joined_02",false) and not flags.get("dead_02",false):
                flags.left_02 = true
                flags.roland_departure = "retire" if Mandates.can_retire(flags) else "rebel"
        return _reply("议会通过《%s》。%s" % [Mandates.ROUTES[route],Mandates.warning(flags,route)],"victory")
    return _reply()


static func _capital(action: String, actor: Dictionary, army: Array, flags: Dictionary) -> Dictionary:
    var roland := _find(army,2)
    match action:
        "gate":
            flags.side_open = true
            return _reply("侧门打开。让罗兰进入西北出口。")
        "exit":
            if not flags.get("side_open",false):
                return _reply("先打开侧门。")
            if actor.id == 2 or actor.get("carrying",-1) == 2:
                flags.roland_rescue = "gate"
                return _reply("罗兰已通过侧门，脱离塌陷区。")
            return _reply("这是罗兰的撤离点。")
        "witness_north","witness_south":
            flags[action] = true
            if flags.get("witness_north",false) and flags.get("witness_south",false):
                flags.witnesses_safe = true
                return _reply("两名证人已经撤出。可派两名不同的同伴各操作一座绞盘。")
            return _reply("第一名证人撤出。" + Scenes.testimony(flags))
        "archive":
            flags.archive_safe = true
            flags.calculation_core = true
            return _reply("开门、进军和弑君的三份记录已经封存。夹层里有一枚演算核心。")
        "north_winch","south_winch":
            if not flags.get("witnesses_safe",false):
                return _reply("先把两位证人送走。")
            var other := "south_winch" if action == "north_winch" else "north_winch"
            if flags.get(other,0) == actor.id:
                return _reply("另一座绞盘必须由不同的人操作。")
            flags[action] = actor.id
            if flags.has(other):
                flags.roland_rescue = "winches"
                return _reply("两道锁链已经绷紧，守军会在收队时接应罗兰。")
            return _reply("一座绞盘已经锁定。")
        "publish":
            if actor.id != 1 or not flags.get("witnesses_safe",false) or not flags.get("archive_safe",false):
                return _reply("两名证人和档案都安全后，由王子主持听证。")
            if _guard(flags) and not roland.is_empty():
                return Dialogs.ask(flags,"roland_early")
            return Dialogs.ask(flags,"publish")
    return _reply()


# 出口被友军占用时按距出口的地形距离选择空位，塌陷前将侧廊内余人引回主厅一侧。
static func _landing(army: Array, start: Vector2i, terrain: Array) -> Vector2i:
    var taken := {}
    for u: Dictionary in army:
        if u.hp > 0:
            taken[u.pos] = true
    var queue: Array[Vector2i] = [start]
    var seen := {start:true}
    while not queue.is_empty():
        var pos: Vector2i = queue.pop_front()
        if not taken.has(pos):
            return pos
        for direction: Vector2i in [Vector2i.UP,Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT]:
            var p := pos + direction
            if not seen.has(p) and Rect2i(0,0,20,15).has_point(p) and terrain[p.y][p.x] != "#":
                seen[p] = true
                queue.append(p)
    return OUT


static func _action(index: int, actor: Dictionary, army: Array, flags: Dictionary) -> Dictionary:
    if actor.get("team") != 0 or actor.hp <= 0:
        return _reply()
    var pos: Vector2i = actor.pos
    if index == 13 and _guard(flags) and actor.id == 3 and flags.get("roland_promise",false) \
            and flags.get("father_daughter_rank","") in ["A","A★","S"]:
        var father := _find(army,2)
        if not father.is_empty() and Vector2i(father.pos-pos).length_squared() == 1:
            flags.roland_rescue = "promise"
            flags.side_open = true
            father.pos = _landing(army,EXIT,rows(13,flags))
            return _reply("艾琳娜喊出约定的暗号。罗兰沿近路撤到出口。")
    if index == 15 and pos in TOWERS:
        flags["beacon_%d" % TOWERS.find(pos)] = true
        return _reply("塔基亮起。刻痕里流出了一线白光。")
    if not markers(index,flags).has(pos):
        return _reply()
    var action: String = SITES[index][pos][1]
    if action in ["village_north","village_south"] and flags.get("canyon_order") != "truce":
        return _reply("去西岸烽台下达停战命令，双方才能进村救人。")
    if RECORDS.has(action):
        flags[action] = true
        return _reply(RECORDS[action])
    match action:
        "outpost":
            if actor.id != 1 or not flags.has("canyon_order"):
                return _reply("先在西岸烽台下令，再由王子到东哨。")
            if flags.canyon_order == "truce":
                if not flags.get("village_north",false) or not flags.get("village_south",false):
                    return _reply("两村都安全后才能离开。")
                flags.village_saved = true
                flags.empire_support = true
                _veronica(flags,2)
                _reputation(flags,5)
                return _reply("两村撤离完毕，帝国出具停战文书。民众信望上升。","victory")
            if not _find(army,112).is_empty():
                return _reply("帝国后卫长挡住了追击道路。")
            return _reply("后卫溃散。元帅撤到封境关，村民未能等来援军。","victory")
        "mercy","relief","talk":
            var key: String = {"mercy":"north_prisoners","relief":"north_evidence","talk":"veronica_talk"}[action]
            flags[key] = true
            _veronica(flags,1)
            return _reply({"mercy":"幸存的降兵分到了药品。","relief":"查获北境饥荒的赈济账。","talk":"薇洛妮卡放下枪。「我们都得再看一眼父亲签过的命令。」"}[action])
        "marshal":
            if actor.id != 1 or not flags.get("aid_order",false) or not _find(army,112).is_empty():
                return _reply("找到封境批示，击败元帅，再请王子入帐。")
            return Dialogs.ask(flags,"marshal")
        "mirror":
            if not flags.get("spring_north",false) or not flags.get("spring_south",false):
                return _reply("先比较清泉和浊泉的读数。")
            flags.transfer_verified = true
            return _reply("水镜中两边的刻度恰好抵消。圣塔把王都的灾害转到了边境。")
        "workshop":
            flags.memory_core = true
            flags.dragon_forest = true
            flags.queen_translation = true
            return _reply("找到记忆核心、龙石碎片和伊蕾娜的译稿。")
        "mother":
            if actor.id != 1 or not flags.get("transfer_verified",false):
                return _reply("验证双泉的灾害转移后，由王子面见伊蕾娜。")
            return Dialogs.ask(flags,"mother")
        "ancient":
            if actor.id != 41:
                return _reply("请绘图师提交方案。")
            for i in TOWERS.size():
                if not flags.get("beacon_%d" % i,false):
                    return _reply("尚有塔基未点亮。")
            return Dialogs.ask(flags,"ancient")
        "research":
            var state := checklist(flags)
            if not state.research_open:
                return _reply("公共研究台还需资料和圣塔调查各三份。现有资料 %d，调查 %d。" % [state.papers.count,state.towers.count])
            if not state.plan:
                return Dialogs.ask(flags,"plan")
            return Dialogs.ask(flags,"executor")
        "seals":
            var seals: Dictionary = checklist(flags).seals
            var done := "、".join(seals.done) if seals.count > 0 else "暂无"
            var missing := "、".join(seals.remaining) if seals.count < 5 else "无"
            return _reply("已有 %d 份支持。已签署 %s。尚缺 %s。" % [seals.count,done,missing])
        "testimony":
            return _reply(Scenes.testimony(flags))
    if index == 13:
        return _capital(action,actor,army,flags)
    if Dialogs.PROMPTS.has(action) or action == "vote":
        return Dialogs.ask(flags,action)
    return _reply()


static func _round(index: int, turn: int, army: Array, flags: Dictionary) -> Dictionary:
    if index == 11:
        if turn >= 8:
            return _reply("第八声号角响过，峡谷通道已被封死。","defeat")
        # 三方交火是轮末环境伤害，不给玩家击杀或经验。停战后立即停止。
        if flags.get("canyon_order") != "truce":
            var rebel := {}
            var imperial := {}
            var nearest := 1000
            for a: Dictionary in army:
                if a.hp <= 0 or a.id < 101 or a.id > 106:
                    continue
                for b: Dictionary in army:
                    if b.hp <= 0 or b.id < 107 or b.id > 112:
                        continue
                    var distance := Vector2i(a.pos-b.pos).length_squared()
                    if distance < nearest:
                        nearest = distance
                        rebel = a
                        imperial = b
            if not rebel.is_empty():
                rebel.hp = maxi(1,rebel.hp-4)
                imperial.hp = maxi(1,imperial.hp-4)
                return _reply("复仇军与帝国后卫交火，双方前锋各损失至多四点生命。距封峡还有 %d 轮。" % (8-turn))
        return _reply("距封峡还有 %d 轮。" % (8-turn))
    if index == 13:
        var fire := ""
        if not flags.get("archive_safe",false):
            var burning := army.any(func(u: Dictionary) -> bool:
                return u.team == 1 and u.hp > 0 and u.pos == Vector2i(10,7))
            flags.archive_fire = int(flags.get("archive_fire",0))+1 if burning else 0
            if flags.archive_fire >= 3:
                return _reply("敌军守住火堆三轮，最后一份案卷也化成了灰。","defeat")
            if burning:
                fire = "档案起火！须在 %d 轮内赶走焚卷者。" % (3-flags.archive_fire)
        if turn == 4 and _guard(flags):
            return _reply(fire+"第五轮将开始！第八轮末侧廊塌陷。开侧门让罗兰到西北出口，或撤完证人用双盘。")
        if turn == 8:
            flags.collapsed = true
            var terrain := rows(13,flags)
            for u: Dictionary in army:
                if u.hp > 0 and u.pos.x <= DOOR.x and u.pos.y <= DOOR.y:
                    u.pos = _landing(army,DOOR+Vector2i.RIGHT,terrain)
            if _guard(flags) and not _find(army,2).is_empty():
                return Dialogs.ask(flags,"collapse")
            return _reply(fire+"侧廊塌陷。侧门已经封死。")
        return _reply(fire)
    return _reply()


static func event(index: int, phase: String, actor: Dictionary, army: Array, flags: Dictionary,
        turn: int, _make: Callable, answer: String = "") -> Dictionary:
    if index < 11 or index > 16:
        return _reply()
    var terminal := "result_%d" % index
    if flags.has(terminal):
        return _reply("",flags[terminal])
    var result := _reply()
    var round_key := "round_%d" % index
    if _find(army,41 if index == 15 else 1).is_empty():
        result = _reply("领队倒下，行动失败。","defeat")
    elif flags.has("operation_pending"):
        var key: String = flags.operation_pending
        result = _answer(key,answer,army,flags) if phase == "choice" else Dialogs.ask(flags,key)
    elif phase == "enter" and index == 16 and not flags.get("vote_opened",false):
        flags.vote_opened = true
        result = Dialogs.ask(flags,"vote")
    elif phase == "action":
        result = _action(index,actor,army,flags)
        if index == 13 and flags.get("witnesses_safe",false) and flags.get("archive_safe",false) and not flags.get("kingdom_support",false):
            flags.kingdom_support = true
            _reputation(flags,5)
            result.message += " 王国代表签署支持书，信望上升。"
    elif phase == "round" and turn > flags.get(round_key,0):
        flags[round_key] = turn
        result = _round(index,turn,army,flags)
    if result.result != "":
        flags[terminal] = result.result
    return result
