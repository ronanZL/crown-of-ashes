extends RefCounted

const Rules = preload("res://content/council/consequences.gd")
const Bonds = preload("res://skills/bonds.gd")
const Quests = preload("res://personal/quests.gd")
const Gear = preload("res://camp/gear.gd")
const Ledger = preload("res://camp/ledger.gd")
const FAMILY := {1:[18],18:[1,13],2:[3],3:[2],13:[18,20],20:[13]}
const STATUS := {"temporary":"away","missing":"lost","defector":"enemy","rebel":"broken",
    "permanent":"broken","dead":"dead"}


# 只接受真实任务记录。旧档同时完成但无顺序时，不追认共存资格。
static func _tasks(camp: Dictionary) -> Array:
    var order: Array = []
    for id: int in camp.get("council_tasks",[]):
        if Quests.completed(camp,id) and id not in order:
            order.append(id)
    for id: int in [25,24]:
        if Quests.completed(camp,id) and id not in order:
            order.append(id)
    return order


static func _context(run: RefCounted) -> Dictionary:
    var camp: Dictionary = run.company.camp
    var flags: Dictionary = run.flags
    var relations: Dictionary = camp.get("relationships",{})
    var ranks := {}
    var bonds := {}
    var pairs := Bonds.INITIAL.duplicate()
    for key: String in relations.get("pairs",{}):
        pairs[key] = relations.pairs[key].rank
    for key: String in pairs:
        var a := int(key.get_slice("-",0))
        var b := int(key.get_slice("-",1))
        var level: int = pairs[key]
        if level <= 0:
            continue
        for id: int in [a,b]:
            var other := a+b-id
            bonds.get_or_add(id,{})[other] = Bonds.RANK[level]
            if run.company.members.has(other) and Rules.can_deploy(other,flags):
                if level > Bonds.RANK.find(ranks.get(id,"")):
                    ranks[id] = Bonds.RANK[level]
    var joined := {}
    for key: String in relations.get("joined",{}):
        joined[int(key)] = relations.joined[key]
    var remedies: Array = flags.get("remedies",[]).duplicate()
    if camp.get("evacuation_pending",false) and flags.get("optional_done_107",false) and flags.get("north_rescues",0) >= 2:
        remedies.append("evacuate")
    return {"tasks":_tasks(camp),"ranks":ranks,"bonds":bonds,"family":FAMILY,"joined_at":joined,
        "location":run.data.get("location","第%d章" % run.chapter),
        "escort_complete":flags.get("escort_complete",false),"remedies":remedies,
        "missing":flags.get("missing",[]),"found":flags.get("found",[]),"rescue18":flags.get("rescue18",{})}


static func _stock(camp: Dictionary, key: String) -> void:
    if key != "":
        var inventory: Dictionary = camp.get_or_add("inventory",{})
        inventory[key] = inventory.get(key,0)+1


# 借用军械库的拆卸规则，费用由军团承担，不动玩家金币。
static func _detach(camp: Dictionary, weapon: Dictionary) -> void:
    if weapon.get("rune","") == "" or not weapon.get("detachable",true):
        return
    var ledger := Ledger.new()
    ledger.cleared = 10
    ledger.members = {1:weapon}
    ledger.camp = {"gold":150,"order":[1],"inventory":camp.get_or_add("inventory",{})}
    ledger.rune(1,"")


static func _store(camp: Dictionary, u: Dictionary, weapon: Dictionary) -> bool:
    _detach(camp,weapon)
    if weapon.get("bound",0) != 0 or weapon.get("personal_owner",0) != 0 or weapon.get("unique",false):
        return false
    if weapon.weapon == "" or Quests.Gear.owner(weapon.weapon) != 0 or not weapon.has("item_key"):
        return false
    var ledger := Ledger.new()
    ledger.camp = camp
    ledger.store_weapon(u,weapon)
    return true


static func _unload(camp: Dictionary, u: Dictionary) -> void:
    # Losses 已回收坐骑与行囊，仍须清掉坐骑加成及平铺装备。
    Gear.prepare(u)
    Gear.strip(u)
    for slot: String in ["armor","accessory"]:
        _stock(camp,u[slot])
        u[slot] = ""
    camp.get_or_add("spares",[])
    var weapon := Gear.current(u)
    if _store(camp,u,weapon):
        Gear.wield(u,Gear.build("",["",0,0,u.kind,0,1,0,0,0,0,1,1]))
    else:
        Gear.wield(u,weapon)
    var reserve: Array = u.get("career",{}).get("reserve",[])
    for item: Dictionary in reserve.duplicate():
        if _store(camp,u,item):
            reserve.erase(item)
    var personal: Dictionary = u.get("personal",{})
    if personal.has("spare") and _store(camp,u,personal.spare):
        personal.erase("spare")


static func _handoff(run: RefCounted, previous: Array, offset: int) -> void:
    var camp: Dictionary = run.company.camp
    var records: Dictionary = camp.get("departures",{})
    for id: int in records:
        if id in previous:
            continue
        var record: Dictionary = records[id]
        var u: Dictionary = record.unit
        _unload(camp,u)
        Bonds.prepare(camp,{id:u},run.chapter)
        Bonds.set_state(camp,id,STATUS[record.kind])
        run.flags["joined_%02d" % id] = true
        if record.kind == "missing":
            run.flags.get("missing",[]).erase(id)
        if record.kind != "dead":
            run.flags["departed_%02d" % id] = true
        Quests.sync(u,camp,run.chapter,run.facts())
        camp.get("deployed",[]).erase(id)
    var items: Array = camp.get("returned_items",[])
    for i in range(items.size()-1,offset-1,-1):
        var item: Dictionary = items[i]
        if item.get("loan",false) or item.get("item_key","") in ["loan","career_loan"]:
            pass
        elif item.has("supply"):
            _stock(camp,item.supply)
        elif item.has("weapon"):
            var owner: int = item.get("bound",0)
            if owner == 0:
                owner = item.get("personal_owner",Quests.Gear.owner(item.weapon))
            _detach(camp,item)
            if records.has(owner):
                records[owner].unit.bag.append(item)
            else:
                item.owner = owner
                camp.spares.append(item)
        else:
            continue
        items.remove_at(i)


# 个人面板完成任务、支线胜利回营后也可调用。支线 108 自己写 joint_escort。
static func sync(run: RefCounted) -> void:
    var camp: Dictionary = run.company.camp
    var members: Dictionary = run.company.members
    var flags: Dictionary = run.flags
    camp.council_tasks = _tasks(camp)
    Bonds.prepare(camp,members,run.chapter)
    for id: int in members:
        var key := "resting_%02d" % id
        if flags.get("absent_%02d" % id,false):
            flags[key] = true
            Bonds.set_state(camp,id,"rest")
        elif flags.get(key,false):
            flags.erase(key)
            Bonds.set_state(camp,id,"here")
    var joint: bool = flags.get("coexist",false) and members.has(24) and members.has(25)
    if members.has(25) and flags.get("marshal_supervised",false):
        Bonds.milestone(camp,"truce")
    if joint:
        flags.hearing_passed = Rules.can_deploy(24,flags) and Rules.can_deploy(25,flags)
        if flags.get("joint_escort",false):
            Bonds.milestone(camp,"reconciled")
    elif flags.get("hearing_passed",false):
        flags.hearing_passed = false
    if flags.get("capital_inquiry",false):
        Bonds.milestone(camp,"investigation")
    if flags.get("marshal_fate") == "trial" and flags.get("marshal_heard",false):
        Bonds.milestone(camp,"trial")
    if Quests.completed(camp,25):
        Bonds.milestone(camp,"enemy_sword")


static func settle(run: RefCounted, army: Array) -> Dictionary:
    var camp: Dictionary = run.company.camp
    var members: Dictionary = run.company.members
    var context := _context(run)
    context.training = run.chapter > 19 or not run.mission.is_empty()
    # Ledger.settled 是军饷章号。只给战损规则一个独立的按章索引。
    var view := camp.duplicate()
    view.settled = camp.get("council_settled",{})
    var previous: Array = camp.get("departures",{}).keys()
    var offset: int = camp.get("returned_items",[]).size()
    var deployed: Array = []
    var roster := members.duplicate()
    for id: int in previous:
        roster.erase(id)
    for u: Dictionary in army:
        if u.team != 0 or u.get("temporary",false):
            continue
        deployed.append(u)
        # commit_party 去掉了 battle，仅补回本场实际扣值。
        if roster.has(u.id) and u.get("battle",{}).has("injury_cost"):
            roster[u.id] = roster[u.id].duplicate()
            roster[u.id].battle = {"injury_cost":u.battle.injury_cost}
    var result := Rules.settle(run.chapter,deployed,roster,view,run.flags,context)
    if not result.applied:
        return result
    for u: Dictionary in roster.values():
        u.erase("battle")
    members.assign(roster)
    camp.council_settled = view.settled
    view.erase("settled")
    camp.merge(view,true)
    _handoff(run,previous,offset)
    sync(run)
    var labels := {"dead":"阵亡","left":"离队","missing":"失联","wounded":"负伤","ready":"复出","retreated":"撤退"}
    for key: String in labels:
        for id: int in result[key]:
            var unit: Dictionary = members.get(id,camp.get("departures",{}).get(id,{}).get("unit",{}))
            camp.get_or_add("journal",[]).append("%s　%s" % [labels[key],unit.name])
    return result


static func facts(run: RefCounted) -> Dictionary:
    var facts: Dictionary = run.facts()
    facts.capital = facts.get("capital_inquiry",false)
    facts.aid = facts.get("aid_order",false)
    facts.prisoners = facts.get("captives_housed",false)
    facts.spared = facts.get("marshal_fate") in ["trial","exchange","investigate"]
    facts.public_trial = facts.get("marshal_fate") == "trial"
    facts.published = facts.get("publication") == "public"
    for id: int in [24,25]:
        if not run.company.members.has(id):
            facts["visitor_%02d" % id] = true
    return facts


static func _quest_unit(run: RefCounted, id: int) -> Dictionary:
    if run.company.members.has(id):
        return run.company.members[id]
    return run.make_unit(id,Vector2i.ZERO)


static func _quests(run: RefCounted, list: Array) -> void:
    if run.chapter < 13 or run.chapter > 16:
        return
    var evidence := facts(run)
    for id: int in [24,25]:
        if Quests.completed(run.company.camp,id):
            continue
        if not run.company.members.has(id):
            if not Rules.Hearings.available(id,run.company.members,evidence):
                continue
            if id == 24:
                if not list.any(func(row: Dictionary) -> bool: return row.id == "distinguish"):
                    continue
            elif not evidence.spared or evidence.get("marshal_closed",false):
                continue
            elif evidence.marshal_fate == "exchange" and not evidence.get("marshal_contact",false):
                continue
        var view := Quests.panel(_quest_unit(run,id),run.company.camp,run.chapter,evidence)
        for action: Dictionary in view.get("actions",[]):
            if action.id not in ["start","finish0","finish1"]:
                continue
            var warning: bool = id == 25 and action.id != "start" and not Quests.completed(run.company.camp,24)
            var impact: String = view.quest + "　" + view.reward
            if warning:
                impact += "。先完成此任务将永久失去两人共存机会。"
            list.append(Rules.Hearings.option("quest:%d:%s" % [id,action.id],
                view.name+" · "+action.name,impact,action.reason,warning))


static func offers(run: RefCounted) -> Array:
    var members: Dictionary = run.company.members
    var camp: Dictionary = run.company.camp
    var list := Rules.actions(run.chapter,members,camp,run.flags,_context(run))
    for row: Dictionary in list:
        if row.id == "reprisal" and not run.flags.get("optional_done_107",false):
            row.impact += "可在离队期限内完成「雪线下的灯」保护疏散，再面谈归队。"
        if row.id == "escort" and row.reason != "":
            row.reason = "请在议会表决前完成支线「共同护送」，两人均须生还。"
    _quests(run,list)
    if run.flags.get("coexist",false) and members.has(24) and members.has(25):
        for order: String in ["break_trial","dismiss_marshal"]:
            var preview := Rules.preview_order(order,members,camp,run.flags,true)
            list.append(Rules.Hearings.option("order:"+order,Rules.ORDERS[order][0],
                preview.message+"共同护送与共战资格一并取消。","",true))
    return list


static func execute(run: RefCounted, id: String, confirm: bool) -> Dictionary:
    var camp: Dictionary = run.company.camp
    var members: Dictionary = run.company.members
    var option := {}
    for row: Dictionary in offers(run):
        if row.id == id:
            option = row
            break
    if option.is_empty() or option.reason != "":
        return {"ok":false,"message":option.get("reason","当前无法执行这项操作。"),"confirm":false}
    if option.confirm and not confirm:
        return {"ok":false,"message":option.impact,"confirm":true}
    var previous: Array = camp.get("departures",{}).keys()
    var offset: int = camp.get("returned_items",[]).size()
    var who := int(id.get_slice(":",1))
    var result: Dictionary
    if id.begins_with("quest:"):
        camp.council_tasks = _tasks(camp)
        result = Quests.execute(_quest_unit(run,who),camp,run.chapter,facts(run),id.get_slice(":",2))
        result.confirm = false
    elif id.begins_with("order:"):
        result = Rules.issue(id.get_slice(":",1),id,members,camp,run.flags,true,confirm)
    else:
        result = Rules.execute(id,run.chapter,members,camp,run.flags,run.make_unit,_context(run),confirm)
    if not result.ok:
        return result
    _handoff(run,previous,offset)
    if id == "reprisal":
        camp.evacuation_pending = not run.flags.get("optional_done_107",false)
    if id.begins_with("return:"):
        run.flags.erase("departed_%02d" % who)
        run.flags.get("found",[]).erase(who)
        Bonds.set_state(camp,who,"here")
    elif id.begins_with("mourn:"):
        var entry: Dictionary = camp.memorial[who]
        var tribute := Bonds.mourn(camp,entry.speaker,who)
        if not tribute.is_empty():
            entry.message = tribute
            result.message = tribute
    sync(run)
    for member: int in [21,24,25,who]:
        if members.has(member):
            Quests.sync(members[member],camp,run.chapter,facts(run))
    camp.get_or_add("journal",[]).append(result.message)
    return result
