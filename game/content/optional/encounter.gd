extends RefCounted

const Maps = preload("res://content/optional/maps.gd")
const Trial = preload("res://core/contracts/trial.gd")
const CHOICES := {
    "revenge":[["separate","先护送平民，再突击军械库","可招阿尔文，保留和解可能"],
        ["raid","不分军民，强攻营地","信望下降，失去共存机会"]],
    "raid":[["confirm_raid","确认无差别袭击","民众信望 −15，永久关闭共存"],["cancel","回去保护平民","重新选择"]],
    "tomb":[["seal","守住石碑，解除封印","唤醒露弥娜"],["loot","拆取龙石","查看不可逆后果"]],
    "loot":[["confirm_loot","确认洗劫龙墓","永久失去露弥娜，取得稀有材料"],["cancel","保留石碑","重新选择"]],
    "last":[["rescue","收剑，赶去民居救人","放弃最后的决斗"],["fight","执意完成决斗","本次试炼失败，可再挑战"]],
    "research":[["limit","封存危险实验，保留救人手稿","邀请莫尔迦娜加入"],
        ["turn_over","向教会交出全部成果","查看不可逆后果"],["pursue","追讨医师","查看不可逆后果"]],
    "turn_over":[["confirm_turn","确认完整上交","永久失去莫尔迦娜"],["cancel","保留手稿","重新选择"]],
    "pursue":[["confirm_hunt","确认讨伐莫尔迦娜","医师转敌，永久失去招募机会"],["cancel","暂缓讨伐","重新选择"]],
    "snow":[["lead","由主将出面劝说","邀请巴尔德加入"]],
}
const PARENT := {"raid":"revenge","loot":"tomb","turn_over":"research","pursue":"research"}
const LIMIT := {107:6,108:8,113:6,114:5,115:8,116:7}
var index: int
var army: Array
var flags: Dictionary
var s: Dictionary
var sites: Dictionary
var make: Callable
var lead: Dictionary


func reply(message: String = "") -> Dictionary:
    var choices := []
    if s.pending != "":
        for row: Array in CHOICES[s.pending]:
            choices.append({"id":row[0],"text":row[1],"impact":row[2]})
        if s.pending == "revenge" and flags.get("reputation",40) >= 50:
            choices.append({"id":"divert","text":"劝他放下火把，改袭军械库","impact":"击败纵火队长，保留和解与招募"})
        if s.pending == "snow":
            for id: int in [21,25]:
                var u := living(id)
                if not u.is_empty():
                    choices.append({"id":"mentor%d" % id,"text":"由%s与老师相认" % u.name,"impact":"以旧日师生之谊说服巴尔德"})
    return {"result":s.result,"message":message,"choices":choices}


func prompt(key: String, message: String) -> Dictionary:
    s.pending = key
    return reply(message)


func living(id: int) -> Dictionary:
    for u: Dictionary in army:
        if u.id == id and u.hp > 0:
            return u
    return {}


func occupied(cell: Vector2i, team: int = -1) -> bool:
    for u: Dictionary in army:
        if u.hp > 0 and u.pos == cell and (team == -1 or u.team == team):
            return true
    return false


func landing(center: Vector2i) -> Vector2i:
    var field: Array = Maps.MAPS[index].rows
    for radius in range(1,36):
        for y in 15:
            for x in 20:
                var p := Vector2i(x,y)
                if absi(center.x-x)+absi(center.y-y) == radius and field[y][x] not in ["r","#"] and not occupied(p):
                    return p
    return Vector2i(-1,-1)


func finish(win: bool, message: String, recruit: int = 0) -> Dictionary:
    if win and recruit > 0:
        var suffix := "%02d" % recruit
        var blocked: bool = s.known.has(str(recruit)) or flags.get("joined_"+suffix,false) or flags.get("dead_"+suffix,false) or flags.get("refused_"+suffix,false)
        if not blocked and not army.any(func(u: Dictionary) -> bool: return u.id == recruit):
            var pos := landing(lead.pos)
            var u: Dictionary = make.call(recruit,pos) if make.is_valid() else {}
            if u.get("id") != recruit or pos.x < 0:
                return reply("未能安排入队位置，请重试。")
            u.pos = pos
            u.acted = true
            army.append(u)
            flags["joined_"+suffix] = true
            message += " %s加入军团。" % u.name
    if s.has("original"):
        for u: Dictionary in army:
            if u.id == s.lead:
                u.merge(s.original,true)
        s.erase("original")
    s.pending = ""
    s.result = "victory" if win else "defeat"
    if win:
        if index < 110:
            flags["optional_done_%d" % index] = true
        elif s.once:
            flags["optional_extra_%d" % index] = true
        for site: String in s.clues:
            if s.get(site,false):
                flags[s.clues[site]] = true
        for key: String in s.get("awards",{}):
            flags[key] = s.awards[key]
    return reply(message)


func record(key: String, value: Variant = true) -> void:
    var awards: Dictionary = s.get_or_add("awards",{})
    awards[key] = value


func all_sites(keys: Array) -> bool:
    for key: String in keys:
        if not s.get(key,false):
            return false
    return true


func resolve(i: int, phase: String, actor: Dictionary, units: Array, decisions: Dictionary,
        turn: int, factory: Callable, answer: String) -> Dictionary:
    index = i
    army = units
    flags = decisions
    make = factory
    s = flags.optional_run
    sites = Maps.MAPS[index].sites
    if s.result != "":
        return reply()
    lead = living(s.lead)
    if lead.is_empty():
        return finish(false,"主将倒下，军团撤退。")
    if s.joint and (living(24).is_empty() or living(25).is_empty()):
        return finish(false,"护送的两位领队必须共同抵达。")
    if index == 111 and s.has("carrier") and living(s.carrier).is_empty():
        return finish(false,"携带谷种的队员倒下了。")
    var protect: Array = {102:["证人"],103:["龙心","石碑"],105:["病房"],107:["西口"],115:["旗台"]}.get(i,[])
    if i == 106 and s.get("active",false):
        protect.append("中枢")
    for site: String in protect:
        if occupied(sites[site],1):
            return finish(false,site+"失守。")
    if i == 108 and occupied(Vector2i(s.cart,7),1):
        return finish(false,"敌军截获粮车。")
    if s.pending != "":
        if phase != "choice":
            return reply("请作出决定。")
        return choose(answer)
    if phase == "choice":
        return reply()
    if phase == "enter":
        return reply(Maps.MAPS[index].objective)
    if phase == "round":
        if turn <= s.round:
            return reply()
        s.round = turn
        var result := round_end(turn)
        if s.result == "" and s.pending == "" and turn >= LIMIT.get(i,99999):
            return finish(false,"未能在期限内完成目标。")
        return result
    if phase != "action":
        return reply()
    var location_key := ""
    if not actor.is_empty() and actor.hp > 0 and actor.team == 0:
        for name: String in sites:
            if actor.pos == sites[name]:
                location_key = name
                break
    if i > 110:
        return challenge(location_key,actor)
    return side(location_key)


func choose(answer: String) -> Dictionary:
    var options: Array = reply().choices
    if not options.any(func(o: Dictionary) -> bool: return o.id == answer):
        return reply("请选择当前可用的行动。")
    if answer == "cancel":
        return prompt(PARENT[s.pending],"请重新决定。")
    if answer in PARENT:
        return prompt(answer,"这项决定将关闭其他路线。")
    match answer:
        "separate","divert","confirm_raid":
            s.pending = ""
            s.route = answer
            record("revenge_spared",answer!="confirm_raid")
            if answer=="divert":
                record("revenge_diverted")
            if answer == "confirm_raid":
                record("coexistence_closed")
                record("reputation",maxi(0,flags.get("reputation",40)-15))
            var result := side("")
            if result.result == "":
                result.message = "击败纵火队长。"
            return result
        "seal":
            record("dragon_unsealed")
            return finish(true,"石碑还在，沉睡的龙睁开了眼。",26)
        "confirm_loot":
            record("tomb_looted")
            record("refused_26")
            return finish(true,"龙石碎裂，军团带走了稀有材料。")
        "fight":
            return finish(false,"剑锋未落，民居已经起火。可重新试炼。")
        "rescue":
            s.pending = ""
            s.save = true
            return reply("请到民居结束行动，带村民脱险。")
        "limit":
            record("research_safe")
            return finish(true,"手稿留给医护人员，危险实验被封存。",28)
        "confirm_turn":
            record("refused_28")
            record("research_surrendered")
            return finish(true,"教会封存了所有研究。")
        "confirm_hunt":
            var pos := landing(sites["诊室"])
            var foe: Dictionary = make.call(28,pos) if make.is_valid() else {}
            if foe.get("id") != 28:
                return reply("无法开始讨伐。")
            foe.merge({"id":128,"team":1,"acted":true,"pos":pos,"rank":"boss"},true)
            army.append(foe)
            s.hunt = true
            s.pending = ""
            record("refused_28")
            return reply("莫尔迦娜转为敌军。击败她，继续保护病房。")
        "lead","mentor21","mentor25":
            record("baldur_speaker",s.lead if answer=="lead" else int(answer.trim_prefix("mentor")))
            return finish(true,"巴尔德把军旗交给最后离开雪线的孩子。",30)
    return reply()


func side(site: String) -> Dictionary:
    match index:
        101:
            if not s.has("route"):
                if site in ["民居","军械库"]:
                    return prompt("revenge","阿尔文举起火把，等待你的号令。")
            elif living(101).is_empty():
                return finish(true,"纵火队长已倒下。",24)
            else:
                return reply("击败纵火队长。" if site!="" else "")
        102:
            if site in ["西门","军令","弑君"]:
                s[site] = true
                return reply("已取回%s记录，三份集齐后前往审判席。" % site)
            if site == "审判席":
                if not all_sites(["西门","军令","弑君"]):
                    return reply("尚未集齐三份记录。")
                record("capital_investigated")
                record("capital_published")
                return finish(true,"开门、进军与弑君的责任链已公开。")
        103:
            if site in ["壁画","山谷","白榆","古林"]:
                s[site] = true
                return reply("已核实"+site+"的刻痕。")
            if site == "石碑":
                if not all_sites(["壁画","山谷","白榆","古林"]) or not living(101).is_empty():
                    return reply("需壁画、三片龙石与盗掘首领的败讯。")
                return prompt("tomb","碑文已复原。军团要如何处理龙墓？")
        104:
            return duel(site)
        105:
            if s.get("hunt",false):
                if living(128).is_empty():
                    record("dead_28")
                    return finish(true,"医师战死，病房幸存者撤离。")
            elif site in ["墓地","告示","难民","手稿"]:
                s[site] = true
                return reply("已调查"+site+"，查齐四处后前往诊室。")
            elif site == "诊室":
                if not all_sites(["墓地","告示","难民","手稿"]):
                    return reply("还需调查三条线索并保存手稿。")
                return prompt("research","医师说，亡者不能复生，但病房里还有活人。")
        106:
            if site in ["动力","演算","记忆","手稿","机组"]:
                s[site] = true
                return reply("已完成"+site+"的检修与核对。")
            if site == "中枢" and not s.get("active",false):
                if not all_sites(["动力","演算","记忆","手稿","机组"]):
                    return reply("需三枚核心、王后译稿和修复后的机组。")
                s.active = true
                return reply("保护中枢三轮。东侧增援将在第二轮守卫结束时抵达。")
        107:
            if site == "老兵":
                s[site] = true
                return reply("老兵指向西口，先把难民送出山。")
            if site in ["北营","南营","东营"] and not s.get(site,false):
                s[site] = true
                s.rescues += 1
                s.local_rescue = true
                return reply("已接应一批难民。到西口结束行动安排撤离。")
            if site == "西口" and s.get("local_rescue",false):
                s.evacuated = true
                return reply("难民已撤出，继续坚守至第六轮。")
    return reply()


func trial_foe(number: int) -> void:
    var foe: Dictionary = Trial.roster()[6]
    var pos := landing(lead.pos)
    var level: int = s.level
    var hp := 12+floori(level*0.65)
    foe.merge({"id":100+number,"name":"出剑试手" if number == 1 else "破剑试手",
        "pos":pos,"acted":true,"level":level,"xp":0,"mag":0,"res":2,"rank":"normal",
        "hp":hp,"max_hp":hp,"def":3,"str":4+floori(level/5.0),"flying":false,
        "durability":25,"max_durability":25},true)
    army.append(foe)
    s.step = number


func duel(site: String) -> Dictionary:
    if s.step == 0:
        if site == "传闻":
            s[site] = true
            return reply("村民说，茶馆里有一位从不佩剑的剑圣。")
        if site == "茶馆":
            if not s.get("传闻",false):
                return reply("先到村口听听传闻。")
            s["茶馆"] = true
            trial_foe(1)
            return reply("出剑试炼开始。独自击败试剑人。")
    elif s.step == 1 and living(101).is_empty():
        s.original = {}
        for key: String in ["weapon","mt","hit","crit","wt","min_range","max_range","durability","max_durability","bag","forge","rune"]:
            if lead.has(key):
                s.original[key] = lead[key]
        lead.merge({"weapon":"试炼木剑","mt":2,"hit":100,"crit":0,"wt":2+int(lead.get("gear_bonus",{}).get("wt",0)),
            "min_range":1,"max_range":1,"durability":30,"max_durability":30,"bag":[],"forge":0,"rune":""},true)
        trial_foe(2)
        return reply("破剑试炼开始。只能用木剑，原武器与行囊由老人保管。")
    elif s.step == 2 and living(102).is_empty():
        lead.merge(s.original,true)
        s.erase("original")
        s.step = 3
        return reply("剑已归还。请前往村井完成最后一试。")
    elif s.step == 3:
        if site == "村井" and not s.get("save",false):
            return prompt("last","村里传来呼救声。玄岚拔出了剑。")
        if site == "民居" and s.get("save",false):
            record("sword_training")
            return finish(true,"剑圣说，第三试考的是收剑。",27)
    return reply()


func challenge(site: String, actor: Dictionary) -> Dictionary:
    match index:
        111:
            if site == "种仓" and not s.has("carrier"):
                s.carrier = actor.id
                s[site] = true
                return reply(actor.name+"带上了谷种，前往林屋。")
            if site == "林屋":
                if actor.id == s.get("carrier",-1):
                    return finish(true,"谷种送达。")
                return reply("须由携带谷种的人送达。")
        112:
            if site in ["北障","南障"]:
                s[site] = true
            if all_sites(["北障","南障"]) and living(101).is_empty():
                return finish(true,"匪首落败，两座桥都已畅通。")
            if site != "":
                return reply("已清理"+site+"。")
        113:
            var order := ["西台","北台","东台"]
            if site == order[s.step]:
                s[site] = true
                s.step += 1
                if s.step == 3:
                    return finish(true,"三座烽火已经相连。")
            if site != "":
                return reply("下一座烽台："+str(order[s.step]))
        114:
            if site == "北闸":
                s[site] = true
                return reply("船闸已开，主将可登船。")
            if site == "渡船":
                if actor.id == s.lead and s.get("北闸",false):
                    return finish(true,"主将已登船。")
                return reply("先开闸，再由主将登船。")
        115:
            if s.round >= 4 and living(101).is_empty():
                return finish(true,"敌将败退，军旗仍在。")
        116:
            if site in ["西卷","东卷"]:
                s[site] = true
                return reply("已抢救"+site+"。")
            if site == "地窖":
                if all_sites(["西卷","东卷"]):
                    return finish(true,"档案保住了。")
                return reply("需集齐东西两卷。")
    return reply()


func round_end(turn: int) -> Dictionary:
    match index:
        106:
            if s.get("active",false):
                s.defense += 1
                if s.defense == 2 or s.get("delayed",false):
                    s.delayed = false
                    var entrance := Vector2i(16,7)
                    if occupied(entrance):
                        entrance = landing(entrance)
                    if entrance.distance_to(Vector2i(16,7)) <= 2:
                        var foe: Dictionary = Trial.roster()[3]
                        foe.merge({"id":109,"name":"拆解队后卫","pos":entrance,"acted":true,
                            "level":s.level,"xp":0,"mag":0,"res":3,"rank":"normal","flying":false,
                            "durability":25,"max_durability":25},true)
                        army.append(foe)
                        if s.defense < 3:
                            return reply("拆解队后卫已抵达东侧，再守一轮！")
                    elif s.defense == 2:
                        s.delayed = true
                        return reply("东侧入口被封，敌人延后一轮尝试进入。")
                    else:
                        record("workshop_wave_blocked")
                if s.defense >= 3:
                    record("memory_restored")
                    return finish(true,"零号找回了记忆。",29)
                return reply("中枢守卫 %d / 3" % s.defense)
        107:
            for site: String in ["北营","南营","东营"]:
                if not s.get(site,false) and occupied(sites[site],1):
                    s[site] = true
                    s.lost = s.get("lost",0)+1
            if turn >= 6:
                if s.get("老兵",false) and s.get("evacuated",false) and s.rescues >= 2:
                    record("north_rescues",maxi(flags.get("north_rescues",0),s.rescues))
                    return prompt("snow","难民撤离了。谁去请巴尔德出山？")
                return finish(false,"未能访老兵、累计救出两批并在西口安排撤离。")
            return reply("山口防守 %d / 6，累计接应 %d 批。" % [turn,s.rescues])
        108:
            var escort := false
            var cart := Vector2i(s.cart,7)
            for u: Dictionary in army:
                if u.hp > 0 and u.team == 0 and cart.distance_squared_to(u.pos) <= 1:
                    escort = true
            if escort:
                for j in 2:
                    if occupied(Vector2i(s.cart+1,7),1):
                        return reply("道路被堵，清除车前的敌军。")
                    s.cart += 1
                    if s.cart == 17:
                        record("company_escorted")
                        if s.joint and not living(24).is_empty() and not living(25).is_empty():
                            record("joint_escort")
                        return finish(true,"药车抵达东站。")
                return reply("粮车向东前进两格。")
            return reply("没有护卫，粮车停在原地。")
        115:
            if turn >= 4 and living(101).is_empty():
                return finish(true,"军旗仍在，敌军撤走了。")
            return reply("守旗 %d / 4，仍须击败敌将。" % mini(turn,4))
    return reply()
