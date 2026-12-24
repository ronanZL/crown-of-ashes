extends RefCounted

const Maps = preload("res://content/optional/maps.gd")
const Encounter = preload("res://content/optional/encounter.gd")
const Trial = preload("res://core/contracts/trial.gd")
const HIDDEN := {103:26,104:27,105:28,106:29,107:30}
const CLUES := {
    103:{"山谷":"dragon_valley","白榆":"dragon_elm","古林":"dragon_forest","壁画":"dragon_clue"},
    104:{"传闻":"sword_rumor","茶馆":"tea_master"},
    105:{"墓地":"grave_clue","告示":"heresy_notice","难民":"hospital_testimony"},
    106:{"动力":"core_power","演算":"core_logic","记忆":"core_memory","手稿":"queen_translation"},
    107:{"老兵":"veteran_clue"}
}


static func _candidate(party: Array, flags: Dictionary, duel: bool) -> Dictionary:
    var fallback := {}
    for u: Dictionary in party:
        if u.team != 0 or u.hp <= 0 or u.id < 1 or u.id > 34 or flags.get("dead_%02d" % u.id,false):
            continue
        if duel:
            if u.kind == "sword" and u.get("proficiency",{}).get("sword",0) >= 250 and u.get("rank_caps",{}).get("sword",600) >= 250:
                return u
        elif u.id == 1:
            return u
        elif fallback.is_empty():
            fallback = u
    return fallback if not duel else {}


static func _joint(party: Array, flags: Dictionary) -> bool:
    if not flags.get("hearing_passed",false) or flags.get("coexistence_closed",false) or flags.get("joint_escort",false):
        return false
    for id: int in [24,25]:
        if flags.get("dead_%02d" % id,false) or not party.any(func(u: Dictionary) -> bool: return u.id==id and u.team==0 and u.hp>0):
            return false
    return true


static func _blocked(i: int, cleared: int, party: Array, flags: Dictionary) -> String:
    if cleared < Maps.MAPS[i].stage:
        return "第 %d 章后开放" % Maps.MAPS[i].stage
    if i < 110:
        if flags.get("optional_done_%d" % i,false) and not (i==108 and _joint(party,flags)):
            return "已完成"
        if cleared >= 16 or flags.get("council_voted",false):
            return "议会已表决"
        if HIDDEN.has(i):
            var id: int = HIDDEN[i]
            if flags.get("joined_%02d" % id,false) or party.any(func(u: Dictionary) -> bool: return u.id == id):
                return "已加入军团"
            if flags.get("dead_%02d" % id,false) or flags.get("refused_%02d" % id,false):
                return "招募机会已关闭"
        if i == 103 and flags.get("tomb_looted",false):
            return "龙墓已遭洗劫"
        if i == 105 and flags.get("research_surrendered",false):
            return "研究已全部上交"
        if i == 107 and flags.get("severe_massacre",false):
            return "屠杀平民后老将拒绝会面"
    if _candidate(party,flags,i==104).is_empty():
        return "需装备剑且剑术达到 A 的成员" if i==104 else "没有可出战成员"
    return ""


static func _extra(i: int, cleared: int, flags: Dictionary) -> bool:
    return Maps.EXTRA.has(i) and cleared in [14,15] and not flags.get("council_voted",false) and not flags.get("optional_extra_%d" % i,false)


static func offers(cleared: int, party: Array, flags: Dictionary) -> Array[Dictionary]:
    var result: Array[Dictionary] = []
    for i: int in Maps.ALL:
        var data: Dictionary = Maps.MAPS[i]
        var extra := _extra(i,cleared,flags)
        var desc: String = data.objective
        var missing: Array[String] = []
        for site: String in CLUES.get(i,{}):
            if not flags.get(CLUES[i][site],false):
                missing.append(site)
        if not missing.is_empty():
            desc += " 可补查：" + "、".join(missing) + "。"
        if i==108 and _joint(party,flags):
            desc += " 阿尔文和卡西乌斯均须生还。"
        if extra:
            desc += " 议会前一次性任务，不占悬赏次数。"
        result.append({"id":i,"name":Maps.EXTRA[i] if extra else ("南行药车" if i==108 and not _joint(party,flags) else data.name),"description":desc,
            "reason":_blocked(i,cleared,party,flags),"once":extra})
    return result


static func chapter(index: int, party: Array, flags: Dictionary, make: Callable) -> Dictionary:
    if not Maps.MAPS.has(index):
        return {}
    var data: Dictionary = Maps.MAPS[index]
    var cleared: int = flags.get("optional_cleared",data.stage)
    if _blocked(index,cleared,party,flags) != "":
        return {}
    var lead := _candidate(party,flags,index==104)
    var army := []
    var total := 0
    var used := {}
    var priority := [lead]
    var joint := index == 108 and _joint(party,flags)
    if joint:
        for u: Dictionary in party:
            if u.id in [24,25]:
                priority.append(u)
    for u: Dictionary in priority+party:
        if u.id in used or u.team != 0 or u.hp <= 0 or u.id < 1 or u.id > 34 or flags.get("dead_%02d" % u.id,false):
            continue
        if u.id in [24,25] and used.has(49-u.id) and not joint and not flags.get("joint_escort",false):
            continue
        var ally := u.duplicate(true)
        ally.pos = Maps.DEPLOY[army.size()]
        ally.acted = false
        used[u.id] = true
        army.append(ally)
        total += ally.get("level",1)
        if index == 104 or army.size() == Maps.DEPLOY.size():
            break
    var level := clampi(floori(float(total)/army.size()),1,35)
    for j in data.foes.size():
        army.append(enemy(101+j,data.foes[j],level,data.boss if j==0 else "",(index+j)%4))
    var extra := _extra(index,cleared,flags)
    var state := {"index":index,"lead":lead.id,"level":level,"pending":"","round":0,"result":"",
        "cart":3,"defense":0,"step":0,"once":extra,"known":{},"joint":joint,"clues":CLUES.get(index,{}).duplicate()}
    for u: Dictionary in party:
        state.known[str(u.id)] = true
    for site: String in CLUES.get(index,{}):
        state[site] = flags.get(CLUES[index][site],false)
    state.rescues = maxi(0,flags.get("north_rescues",0))
    flags.optional_run = state
    var title: String = Maps.EXTRA[index] if extra else ("南行药车" if index==108 and not joint else data.name)
    var objective: String = data.objective
    if joint:
        objective += " 阿尔文和卡西乌斯均须生还。"
    return {"title":title,"location":data.location,"brief":data.brief,"objective":objective,
        "lead":lead.id,"rows":rows(index,flags),"markers":markers(index,flags),"army":army,
        "intro":[{"speaker":data.speaker,"text":data.intro},{"speaker":lead.name,"text":objective}],
        "outro":[{"speaker":data.speaker,"text":data.outro}]}


static func enemy(id: int, pos: Vector2i, level: int, boss: String, variant: int) -> Dictionary:
    var u: Dictionary = Trial.roster()[3+variant]
    var growth := floori(level/3.0)
    var hp: int = u.hp + level + (5 if boss != "" else 0)
    u.merge({"id":id,"name":boss if boss != "" else "游兵·"+str(u.role),"pos":pos,
        "level":level,"xp":0,"mag":0,"res":1+growth,"rank":"boss" if boss!="" else "normal",
        "hp":hp,"max_hp":hp,"str":u.str+growth,"skl":u.skl+growth,"spd":u.spd+growth,
        "def":u.def+growth,"flying":false,"durability":25,"max_durability":25},true)
    return u


static func rows(index: int, _flags: Dictionary) -> Array:
    return Maps.MAPS[index].rows.duplicate() if Maps.MAPS.has(index) else []


static func markers(index: int, flags: Dictionary) -> Dictionary:
    if not Maps.MAPS.has(index):
        return {}
    var sites: Dictionary = Maps.MAPS[index].sites
    var s: Dictionary = flags.get("optional_run",{})
    if s.get("index") != index:
        s = {}
    var result := {}
    for name: String in sites:
        if (index==104 and name=="茶馆" and s.get("step",0)==0) or not s.get(name,false):
            result[sites[name]] = name
    if index == 108:
        result[Vector2i(s.get("cart",3),7)] = "粮车"
    if index == 106 and s.get("active",false) and s.defense < 2:
        result[Vector2i(16,7)] = "援军"
    return result


static func enemy_goal(index: int, u: Dictionary, flags: Dictionary, _turn: int) -> Vector2i:
    var s: Dictionary = flags.get("optional_run",{})
    var target := ""
    match index:
        101: target = "民居" if not s.get("route","") else ""
        102: target = "证人"
        103: target = "龙心" if u.id % 2 == 0 else "石碑"
        105: target = "病房" if not s.get("hunt",false) else ""
        106: target = "中枢"
        107:
            var camps := ["北营","南营","东营"]
            target = camps[u.id%3]
            if s.get(target,false):
                target = "西口"
        108: return Vector2i(s.get("cart",3),7)
        111: target = "林屋"
        112: target = "北障" if u.id % 2 else "南障"
        113: target = "东台"
        114: target = "渡船"
        115: target = "旗台"
        116: target = "地窖"
    return Vector2i(-1,-1) if target=="" else Maps.MAPS[index].sites[target]


static func event(index: int, phase: String, actor: Dictionary, army: Array, flags: Dictionary,
        turn: int, make: Callable, answer: String = "") -> Dictionary:
    var state: Dictionary = flags.get("optional_run",{})
    if state.get("index") != index or not Maps.MAPS.has(index):
        return {"result":"","message":"","choices":[]}
    return Encounter.new().resolve(index,phase,actor,army,flags,turn,make,answer)
