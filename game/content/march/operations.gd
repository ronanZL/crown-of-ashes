extends RefCounted

const Fields := preload("res://content/march/fields.gd")
const Scenes := preload("res://content/march/scenarios.gd")
const OUT := Vector2i(-1,-1)
const NORTH := Vector2i(5,4)
const SOUTH := Vector2i(5,10)
const RECORDS := ["gareth_order","gareth_list","gareth_pact"]
const DISTRICTS := ["elm_school","elm_forge","elm_clinic","elm_pier"]
# 每项依次为站点、地标、消失条件。空键表示持续显示。
const SITES := {
    "5":[
        [Vector2i(5,4),"钥匙","abbey_key_found"], [Vector2i(9,7),"铁锁","abbey_open"],
        [Vector2i(7,11),"账房","wages_found"], [Vector2i(7,3),"佣兵","joined_33"],
        [Vector2i(12,5),"凯尔","joined_11"], [Vector2i(14,7),"牢房","prisoners_saved"],
        [Vector2i(17,3),"运输令","royal_order"], [Vector2i(17,11),"东门",""],
        [Vector2i(13,10),"祭坛","tower_abbey"],
    ],
    "6":[
        [Vector2i(7,11),"托比","joined_12"], [Vector2i(14,3),"研究室","joined_34"],
        [Vector2i(12,7),"地窖","fort_children"], [Vector2i(17,7),"主厅",""],
    ],
    "7":[
        [Vector2i(14,3),"北院","north_children"], [Vector2i(14,11),"南院","south_children"],
        [Vector2i(11,7),"运输令","gareth_order"], [Vector2i(6,3),"名单","gareth_list"],
        [Vector2i(6,11),"密约","gareth_pact"], [Vector2i(1,7),"西门",""],
    ],
    "8":[
        [Vector2i(6,4),"灾碑","disaster_stone"], [Vector2i(13,10),"祭碑","tribute_stone"],
        [Vector2i(17,7),"名册","elm_register"], [Vector2i(2,7),"撤离",""],
        [Vector2i(11,7),"档库","records_copied"], [Vector2i(4,10),"竞技场","joined_14"],
        [Vector2i(13,3),"礼拜堂","joined_15"], [Vector2i(16,10),"地窟","dragon_elm"],
        [Vector2i(5,9),"营地","gareth_returned"], [Vector2i(3,4),"刻石","gareth_atonement"],
    ],
    "9A":[
        [Vector2i(8,4),"北盘","winch_north"], [Vector2i(8,10),"南盘","winch_south"],
        [Vector2i(4,7),"矿井","miners_safe"], [Vector2i(17,7),"内堡",""],
    ],
    "9B":[[Vector2i(4,7),"商会","joined_16"]],
    "10":[
        [Vector2i(4,3),"学舍","elm_school"], [Vector2i(9,10),"工坊","elm_forge"],
        [Vector2i(12,5),"诊所","elm_clinic"], [Vector2i(17,9),"东桥","elm_pier"],
        [Vector2i(2,7),"西门",""],
    ],
}


static func _key(index: int, flags: Dictionary) -> String:
    if index == 9:
        return "9B" if flags.get("route9") == "B" else "9A"
    return str(index)


static func chapter(index: int, party: Array, flags: Dictionary, make: Callable) -> Dictionary:
    if index < 5 or index > 10:
        return {}
    var key := _key(index, flags)
    var data := Scenes.narrative(key, flags)
    data.lead = Scenes.lead(index)
    data.army = Scenes.deploy(index, key, party, flags, make)
    data.rows = rows(index, flags)
    data.markers = markers(index, flags)
    return data


static func rows(index: int, flags: Dictionary) -> Array:
    var key := _key(index, flags)
    var terrain: Array = Fields.FIELDS.get(key, []).duplicate()
    var door := -1
    if index == 5 and flags.get("abbey_open", false):
        door = 10
    if key == "9A" and flags.get("winch_north", false) and flags.get("winch_south", false):
        door = 12
    if door >= 0:
        var row: String = terrain[7]
        terrain[7] = row.left(door) + "=" + row.substr(door+1)
    return terrain


static func markers(index: int, flags: Dictionary) -> Dictionary:
    var key := _key(index, flags)
    var labels := {}
    for site: Array in SITES.get(key, []):
        var condition: String = site[2]
        if condition.begins_with("joined_") and not Scenes.allowed(int(condition.right(2)), flags):
            continue
        if condition == "gareth_returned" and flags.get("gareth_fate") != "release":
            continue
        if condition == "gareth_atonement" and (flags.get("dead_20", false) or not flags.has("gareth_fate")):
            continue
        if not flags.get(condition, false):
            labels[site[0]] = site[1]
    if key == "9B":
        for pos: Vector2i in [NORTH,SOUTH]:
            var ship := _ship(pos)
            var hp := int(flags.get(ship, 2))
            labels[pos] = "沉船" if hp == 0 else ("待航" if flags.get(ship+"_ready", false) else "船缆") + str(hp)
    return labels


static func _ship(pos: Vector2i) -> String:
    return "ship_north" if pos == NORTH else "ship_south"


static func enemy_goal(index: int, u: Dictionary, flags: Dictionary, _turn: int) -> Vector2i:
    if u.get("team", 1) != 1:
        return OUT
    if _key(index, flags) == "9B":
        var pos := NORTH if u.id % 2 else SOUTH
        if flags.get(_ship(pos), 2) <= 0:
            pos = SOUTH if pos == NORTH else NORTH
        return pos if flags.get(_ship(pos), 2) > 0 else OUT
    if u.id == 110:
        match index:
            5: return Vector2i(14,7)
            6,9: return Vector2i(17,7)
            7: return Vector2i(1,7)
            8: return Vector2i(17,7)
            10: return Vector2i(2,7)
    return OUT


static func _alive(army: Array, id: int) -> bool:
    for unit: Dictionary in army:
        if unit.id == id:
            return unit.hp > 0
    return false


static func _join(index: int, id: int, origin: Vector2i, army: Array, flags: Dictionary, make: Callable) -> String:
    if not Scenes.allowed(id, flags):
        return ""
    if (id == 22 and flags.get("joined_23", false)) or (id == 23 and flags.get("joined_22", false)):
        return ""
    var occupied := {}
    for unit: Dictionary in army:
        if unit.id == id:
            return ""
        if unit.hp > 0:
            occupied[unit.pos] = true
    var terrain := rows(index, flags)
    var queue: Array[Vector2i] = [origin]
    var seen := {origin:true}
    while not queue.is_empty():
        var pos: Vector2i = queue.pop_front()
        if not occupied.has(pos):
            var ally: Dictionary = make.call(id, pos)
            ally.acted = id != 13
            army.append(ally)
            flags["joined_%02d" % id] = true
            return ally.name + "加入。"
        for d: Vector2i in [Vector2i.UP,Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT]:
            var p := pos + d
            if not seen.has(p) and Rect2i(0,0,20,15).has_point(p) and terrain[p.y][p.x] not in ["r","#"]:
                seen[p] = true
                queue.append(p)
    return ""


static func _reply(message: String = "", result: String = "") -> Dictionary:
    return {"message":message, "result":result, "choices":[]}


static func _record(flags: Dictionary, key: String, message: String) -> Dictionary:
    flags[key] = true
    return _reply(message)


static func _all(flags: Dictionary, keys: Array) -> bool:
    for key: String in keys:
        if not flags.get(key, false):
            return false
    return true


static func _ask(flags: Dictionary, key: String) -> Dictionary:
    flags.operation_pending = key
    var message := ""
    var options: Array = []
    match key:
        "unlock":
            message = "钥匙齿口对上了铁锁。开门后，东廊的狱卒也能冲进来。"
            options = [["open","转动钥匙","消耗剧情钥匙，打开地牢"],["wait","暂缓开门","锁仍在，保留钥匙"]]
        "abbey_exit":
            message = "运输令已到手。现在带孩子们走吗？"
            options = [["leave","护送离院","结束调查，未见的佣兵和盗贼留待补招"],["wait","继续调查","可找凯尔、玛蒂尔达和祭坛"]]
        "judgment":
            message = "加雷斯解下佩剑。「孩子在后面。我的人都放下武器了。」"
            options = [["hear","听取证词","保留证词与受审机会"],["hold","拘押候审","留待白榆城核证"],
                ["release","私下放走","白榆城须去营地追回"],["execute","处决将军","永久失去加雷斯，须再次确认"],
                ["wait","先搜查废堡","暂不结案，可救托比和寻找西格"]]
        "execution":
            message = "将军已缴械。处决后他将永久死亡，仍可回看当夜证词。"
            options = [["confirm","确认处决","加雷斯永久死亡，关闭复职"],["back","撤回命令","重新决定处置方式"]]
        "west_gate":
            message = "绞盘就在手边。西门一开，当夜的记忆就到此为止。"
            options = [["open","打开西门","漏查的运输令、名单和密约可在白榆档库补查"],["wait","再查一遍","继续在王都取证"]]
        "atonement":
            message = "加雷斯在石碑下刻上自己的名字。「把我做过的事也记上。要我怎样偿还？」"
            options = [["trial","接受公开审判","保留监督复职资格"],["pay","向幸存者赔偿","以私人财产偿付"],["duty","承担危险任务","承诺护送下一批撤离者"]]
        "route":
            message = "两封求援信只能送出一封。未查的地窟和档库、竞技场与礼拜堂可先回访。"
            options = [["A","北上雪堡","争取多里安，关闭伊莎贝尔入队，芙蕾雅延后"],
                ["B","南下金港","争取伊莎贝尔和芙蕾雅，关闭多里安入队"],["wait","返回废墟","暂不选路"]]
            if flags.get("joined_22", false):
                options.remove_at(1)
            elif flags.get("joined_23", false):
                options.remove_at(0)
        "route_A","route_B":
            var north := key == "route_A"
            message = "确认北上？本周目伊莎贝尔无法入队。" if north else "确认南下？本周目多里安无法入队。"
            if flags.get("gareth_fate") == "release" and not flags.get("gareth_returned",false):
                message += "尚未追回加雷斯。"
            if flags.has("gareth_fate") and not flags.get("dead_20",false) and not flags.has("gareth_atonement"):
                message += "未完成刻石，暂不能复职。"
            options = [["confirm","派出信使","锁定路线，结束本章"],["back","重选路线","仍可留在白榆城"]]
        "snow":
            message = "多里安交出内堡军旗。现在接收要塞吗？"
            var impact := "矿工已安全撤离" if flags.get("miners_safe",false) else "未疏散的矿工无法获救"
            options = [["take","接收要塞",impact],["wait","稍后接收","留在雪堡"]]
        "evacuate":
            message = "西门还有最后一辆马车。已救 %d 处，撤走后无法折返。" % _saved(flags).size()
            options = [["leave","带幸存者出城","城毁不可逆，未救的人将留在城中"],["wait","返回城内","须在第六轮末前回到西门"]]
    var result := _reply(message)
    for entry: Array in options:
        result.choices.append({"id":entry[0], "text":entry[1], "impact":entry[2]})
    return result


static func _saved(flags: Dictionary) -> Array:
    var saved := []
    for district: String in DISTRICTS:
        if flags.get(district, false):
            saved.append(district)
    return saved


static func _answer(answer: String, army: Array, flags: Dictionary, make: Callable) -> Dictionary:
    var key: String = flags.operation_pending
    var prompt := _ask(flags, key)
    var valid := false
    for option: Dictionary in prompt.choices:
        if answer == option.id:
            valid = true
    if not valid:
        return prompt
    flags.erase("operation_pending")
    if answer == "wait":
        return _reply("暂缓决定。再次到此处结束行动即可继续。")
    match key:
        "unlock":
            flags.abbey_key = false
            return _record(flags, "abbey_open", "铁门开了。向东找牢房，北边的书桌上压着一张运输令。")
        "abbey_exit":
            return _reply("孩子们列队走出修道院。", "victory")
        "judgment":
            if answer == "execute":
                return _ask(flags, "execution")
            flags.gareth_fate = answer
            if answer == "hear":
                flags.gareth_testimony = true
                return _reply("「他们只答应接人。第二支骑队进城时，绞盘已经断了。」证词存档，将军候审。", "victory")
            if answer == "release":
                return _reply("加雷斯连夜离开，最后有人在白榆城难民营见过他。", "victory")
            return _reply("加雷斯被收押，等待核对证词。", "victory")
        "execution":
            if answer == "back":
                return _ask(flags, "judgment")
            flags.gareth_fate = "execute"
            flags.dead_20 = true
            return _reply("加雷斯伏诛。书记官封存了他的遗物。", "victory")
        "west_gate":
            flags.west_gate_open = true
            return _reply("西门洞开。孩子们穿过门洞，帝国骑兵从他们身后涌入。", "victory")
        "atonement":
            flags.gareth_atonement = answer
            return _reply("「刻下自己的名字」已完成。将军同意承担责任，尚未复职。")
        "route":
            return _ask(flags, "route_" + answer)
        "route_A","route_B":
            if answer == "back":
                return _ask(flags, "route")
            flags.route9 = key.right(1)
            flags.tower_elm = true
            flags.eighth_ruins = true
            flags.gareth_investigated = true
            return _reply("信使已北上，军团向雪堡进发。" if flags.route9 == "A" else "信使已南下，军团向金港进发。", "victory")
        "snow":
            flags.military_support = true
            flags.siege_workshop = true
            flags.march_reward = {"ore":5, "heavy_weapon":"钢斧"}
            var joined := _join(9, 22, Vector2i(17,7), army, flags, make)
            return _reply(joined + "军方开放攻城工坊，拨给钢斧一柄和矿石五块。", "victory")
        "evacuate":
            flags.elm_survivors = _saved(flags)
            flags.elm_destroyed = true
            flags.gareth_review = _all(flags,RECORDS) and flags.get("gareth_investigated",false) \
                and flags.get("gareth_atonement", "") != "" and Scenes.allowed(20,flags) \
                and (flags.get("gareth_fate") in ["hold","hear"] or flags.get("gareth_returned",false))
            # 这些会面属于下一次当代整备，不把正式队员放入历史战斗。
            flags.march_visitors = []
            for id: int in [16,17]:
                if Scenes.allowed(id,flags):
                    flags.march_visitors.append(id)
            if flags.gareth_review:
                flags.march_visitors.append(20)
            return _reply("救出 %d 处居民。白榆城沉没，幸存者的证词留到了今天。" % flags.elm_survivors.size(), "victory")
    return _reply()


static func _abbey(pos: Vector2i, id: int, army: Array, flags: Dictionary, make: Callable) -> Dictionary:
    if pos.x > 10 and not flags.get("abbey_open",false):
        return _reply("地下通道还锁着。请先打开中央铁锁。")
    match pos:
        Vector2i(5,4):
            flags.abbey_key = true
            return _record(flags,"abbey_key_found","取下地牢钥匙。到中央铁锁处结束行动即可开锁。")
        Vector2i(9,7):
            if flags.get("abbey_key",false):
                return _ask(flags,"unlock")
            return _reply("铁锁纹丝不动。去北廊拿钥匙，或击倒掌钥人。")
        Vector2i(7,11):
            return _record(flags,"wages_found","找到了扣押的军饷。带去北廊，谁都可以替佣兵结清旧约。")
        Vector2i(7,3):
            if id != 1 and not flags.get("wages_found",false):
                return _reply("玛蒂尔达要和王子谈判，也可带回账房的欠饷。")
            flags.wages_paid = id != 1
            var reason := "王子签下按期付薪的承诺。" if id == 1 else "账房的欠饷如数归还，旧约解除。"
            return _reply(reason + _join(5,33,pos,army,flags,make))
        Vector2i(12,5):
            if id != 1 and not flags.get("prisoners_saved",false):
                return _reply("凯尔要见王子。先救出孩子也能取得他的信任。")
            return _reply(_join(5,11,pos,army,flags,make) + "「墙后头还有条运人的暗道。我带路。」")
        Vector2i(14,7):
            var base := 45 + 5 * int(flags.get("civilian_saved",false)) + 5 * int(flags.get("refugees_saved",0) == 3)
            flags.reputation = mini(100,int(flags.get("reputation",base))+5)
            return _record(flags,"prisoners_saved","牢门打开，孩子们沿暗道离开。民众信望上升。")
        Vector2i(17,3):
            return _record(flags,"royal_order","王室运输令上盖着圣辉印，目的地写着北方废堡。")
        Vector2i(13,10):
            flags.church_proof = true
            return _record(flags,"tower_abbey","祭坛下的告解簿记有圣塔运送日期。教会签押可作证据。")
        Vector2i(17,11):
            if id == 1 and _all(flags,["abbey_open","prisoners_saved","royal_order"]):
                return _ask(flags,"abbey_exit")
            return _reply("开门、救囚并取运输令后，由王子带队从这里离开。")
    return _reply()


static func _fort(pos: Vector2i, id: int, army: Array, flags: Dictionary, make: Callable) -> Dictionary:
    match pos:
        Vector2i(7,11):
            return _reply(_join(6,12,pos,army,flags,make) + "托比抓起一把斧子。「我这回也能救别人了！」")
        Vector2i(14,3):
            if id not in [1,7]:
                return _reply("西格不肯交出研究。请诺埃尔来辨认，或由王子保证保护资料。")
            flags.research_safe = true
            var promise := "诺埃尔认出了逆向术式。" if id == 7 else "王子命人封存研究资料。"
            return _reply(promise + _join(6,34,pos,army,flags,make))
        Vector2i(12,7):
            return _record(flags,"fort_children","地窖里有十七个孩子。每张床头都放着一块刻名的小木牌。")
        Vector2i(17,7):
            if id != 1 or not flags.get("fort_children",false) or _alive(army,110):
                return _reply("救出地窖的孩子并击倒督战官后，请王子亲自来主厅。")
            return _ask(flags,"judgment")
    return _reply()


static func _palace(pos: Vector2i, id: int, army: Array, flags: Dictionary) -> Dictionary:
    match pos:
        Vector2i(14,3):
            return _record(flags,"north_children","北院的孩子们把鞋子提在手里，悄悄跟上了卫队。")
        Vector2i(14,11):
            return _record(flags,"south_children","南院最后一个孩子紧抓着副官的旧枪。加雷斯认出了菲奥娜。")
        Vector2i(11,7):
            return _record(flags,"gareth_order","运输令副联上写着将军亲自押送的日期。他曾不止一次来过这里。")
        Vector2i(6,3):
            return _record(flags,"gareth_list","点名册边缘有一排小手印。幸存名单已经抄下。")
        Vector2i(6,11):
            return _record(flags,"gareth_pact","密约只允一支小队接人，明令不得攻入内城。")
        Vector2i(1,7):
            if id != 20 or not _all(flags,["north_children","south_children"]):
                return _reply("南北院都救出后，由加雷斯开门。")
            if _alive(army,109) or _alive(army,110):
                return _reply("两名近卫长还在控制绞盘，必须先击倒他们。")
            return _ask(flags,"west_gate")
    return _reply()


static func _ruins(pos: Vector2i, id: int, army: Array, flags: Dictionary, make: Callable) -> Dictionary:
    match pos:
        Vector2i(6,4):
            return _record(flags,"disaster_stone","灾碑记载停祭第四十七日，全城陷落。碑背刻着三万余名死者。")
        Vector2i(13,10):
            return _record(flags,"tribute_stone","祭碑上的孩子按年排列，从白榆城覆灭后的第一年开始。")
        Vector2i(17,7):
            flags.church_proof = true
            return _record(flags,"elm_register","两份死者名册夹着教会回执，一行被刮去的字提到第八位建造者。")
        Vector2i(11,7):
            for key: String in RECORDS:
                flags[key] = true
            return _record(flags,"records_copied","核对运输令、幸存名单和有限干预密约，三份副本已齐。")
        Vector2i(4,10):
            return _reply(_join(8,14,pos,army,flags,make) + "雷欧扔掉约定输赢的木签。「带我去打一场真的。」")
        Vector2i(13,3):
            if id != 10 and not (id == 1 and flags.get("church_proof",false)):
                return _reply("请塞西莉亚来劝说，或让王子出示教会证据。东边名册里有回执。")
            var line := "塞西莉亚读出失踪孩子的名字。" if id == 10 else "王子展示了教会的签押。"
            return _reply(line + _join(8,15,pos,army,flags,make))
        Vector2i(16,10):
            flags.power_core = true
            return _record(flags,"dragon_elm","地窟里找到龙石碎片和动力核心。石壁上的龙群正飞往一座幽谷。")
        Vector2i(5,9):
            return _record(flags,"gareth_returned","加雷斯交回佩剑，愿意回营受审。")
        Vector2i(3,4):
            if flags.get("gareth_fate") == "release" and not flags.get("gareth_returned",false):
                return _reply("先去难民营找回加雷斯。")
            if not _all(flags,RECORDS) or not _all(flags,["disaster_stone","tribute_stone","elm_register"]):
                return _reply("查双碑和名册，收齐三份证据。档库可补查缺件。")
            return _ask(flags,"atonement")
        Vector2i(2,7):
            if id != 1 or not _all(flags,["disaster_stone","tribute_stone","elm_register"]):
                return _reply("调查灾碑、祭碑和名册后，让王子回到西岸。")
            return _ask(flags,"route")
    return _reply()


static func _snow(pos: Vector2i, id: int, army: Array, flags: Dictionary) -> Dictionary:
    if pos == Vector2i(4,7):
        return _record(flags,"miners_safe","矿工从通风井爬出，向守军举起白布。")
    if pos == Vector2i(17,7):
        if id != 1 or _alive(army,110) or not _all(flags,["winch_north","winch_south"]):
            return _reply("夺取两座绞盘，击败雪堡守将后，王子才能接管内堡。")
        return _ask(flags,"snow")
    flags["winch_north" if pos.y == 4 else "winch_south"] = true
    return _reply("雪堡闸门升起！" if _all(flags,["winch_north","winch_south"]) else "链条绷紧了。还差另一座绞盘。")


static func _harbor(pos: Vector2i, army: Array, flags: Dictionary, make: Callable) -> Dictionary:
    if pos == Vector2i(4,7):
        return _reply(_join(9,16,pos,army,flags,make) + "芙蕾雅押上自己的船契，为这趟航行担保。")
    var ship := _ship(pos)
    if flags.get(ship,2) <= 0:
        return _reply("只剩断桅露在水面。")
    return _record(flags,ship+"_ready","船缆已解，守到第六轮末。")


static func _tide(army: Array, flags: Dictionary, turn: int, make: Callable) -> Dictionary:
    var afloat := 0
    var ready := 0
    var message := ""
    for pos: Vector2i in [NORTH,SOUTH]:
        var ship := _ship(pos)
        var hp := int(flags.get(ship,2))
        if hp <= 0:
            continue
        for u: Dictionary in army:
            if u.hp > 0 and u.team == 1 and u.pos == pos:
                hp -= 1
                flags[ship] = hp
                message += ("北船" if pos == NORTH else "南船") + ("沉没！" if hp == 0 else "遇袭！")
                break
        if hp > 0:
            afloat += 1
            ready += int(flags.get(ship+"_ready",false))
    if afloat == 0:
        return _reply("两船尽沉，金港被封锁。","defeat")
    if turn < 6:
        return _reply(message + "已解缆 %d 船，距涨潮还有 %d 轮。" % [ready,6-turn])
    if ready == 0:
        return _reply("潮钟响过，商船未能解缆出港。","defeat")
    flags.ships_saved = ready
    flags.federation_support = true
    flags.intelligence_office = true
    flags.march_reward = {"gold":ready*400,"magic_material":ready*2}
    var ally := _join(9,23,Vector2i(4,7),army,flags,make)
    return _reply(message + "%d 船出港，联邦签署通行状，情报所开放。" % ready + ally,"victory")


static func _old_city(pos: Vector2i, id: int, flags: Dictionary) -> Dictionary:
    if pos == Vector2i(2,7):
        if id == 41 and not _saved(flags).is_empty():
            return _ask(flags,"evacuate")
        return _reply("至少救出一处居民，再请奥斯温带队撤离。")
    for site: Array in SITES["10"]:
        if site[0] == pos:
            return _record(flags,site[2],site[1] + "的幸存者已登车。")
    return _reply()


static func _action(index: int, actor: Dictionary, army: Array, flags: Dictionary, make: Callable) -> Dictionary:
    if index == 5 and not flags.get("abbey_key_found",false) and not _alive(army,101):
        flags.abbey_key = true
        flags.abbey_key_found = true
    if actor.get("team") != 0 or actor.hp <= 0 or not markers(index,flags).has(actor.pos):
        return _reply()
    var pos: Vector2i = actor.pos
    match _key(index,flags):
        "5": return _abbey(pos,actor.id,army,flags,make)
        "6": return _fort(pos,actor.id,army,flags,make)
        "7": return _palace(pos,actor.id,army,flags)
        "8": return _ruins(pos,actor.id,army,flags,make)
        "9A": return _snow(pos,actor.id,army,flags)
        "9B": return _harbor(pos,army,flags,make)
        "10": return _old_city(pos,actor.id,flags)
    return _reply()


static func event(index: int, phase: String, actor: Dictionary, army: Array, flags: Dictionary,
        turn: int, make: Callable, answer: String = "") -> Dictionary:
    if index < 5 or index > 10:
        return _reply()
    var terminal := "result_%d" % index
    if flags.has(terminal):
        return _reply("",flags[terminal])
    var result := _reply()
    var round_key := "round_%d" % index
    if not _alive(army,Scenes.lead(index)):
        result = _reply("领队倒下，行动失败。","defeat")
    elif flags.has("operation_pending"):
        if phase != "choice":
            return _ask(flags,flags.operation_pending)
        result = _answer(answer,army,flags,make)
    elif phase == "enter" and index == 8 and Scenes.allowed(13,flags):
        var joined := _join(8,13,Vector2i(3,9),army,flags,make)
        if not joined.is_empty():
            result = _reply(joined + "「西门那晚，我就在南院。请把我也写进证词。」")
    elif phase == "action":
        var had_key: bool = flags.get("abbey_key_found",false)
        result = _action(index,actor,army,flags,make)
        if index == 5 and not had_key and flags.get("abbey_key_found",false) and not _alive(army,101):
            result.message = "掌钥人掉落地牢钥匙。" + result.message
    elif phase == "round" and turn > flags.get(round_key,0):
        flags[round_key] = turn
        if _key(index,flags) == "9B":
            result = _tide(army,flags,turn,make)
        elif index == 10:
            if turn >= 6:
                result = _reply("城墙在第六声钟响时崩塌，撤离失败。","defeat")
            else:
                result = _reply("已救 %d 处，距城毁还有 %d 轮。奥斯温须到西门。" % [_saved(flags).size(),6-turn])
    if result.result != "":
        flags[terminal] = result.result
    return result
