extends RefCounted

const Losses := preload("res://content/council/losses.gd")
const Hearings := preload("res://content/council/hearings.gd")

# 命令、受影响的人、可验证的补救、直接执行时的去向。
const ORDERS := {
    "execute_guards":["处决投降近卫",[3],"disarm","defector"],
    "hunt_father":["追杀罗兰",[3],"disarm","defector"],
    "reprisal":["报复帝国平民",[21,22,30],"evacuate","temporary"],
    "massacre":["屠戮降城",[21,22,30],"","rebel"],
    "sacrifice":["恢复献祭",[10,19,20,13],"cancel","temporary"],
    "draft_children":["强征儿童",[10,19,20,13],"cancel","temporary"],
    "enclosure":["圈占猎场",[5],"rights","temporary"],
    "confiscate":["没收救灾物资",[16],"repay","temporary"],
    "purge":["清洗议会",[23],"public_hearing","temporary"],
    "lethal_purge":["清洗议会致死",[23],"","permanent"],
    "break_trial":["撕毁审判承诺，强留元帅",[24],"","rebel"],
    "dismiss_marshal":["撤销元帅军职，保留追责",[25],"","permanent"],
}
const REMEDIES := {
    "disarm":"改令缴械拘押","evacuate":"保护疏散","cancel":"取消征召或献祭",
    "rights":"归还猎场路权","repay":"归还或补偿物资","public_hearing":"接受公开听证",
}
const STAGES := {"protest":"提出异议","refuse":"拒绝出战","temporary":"暂时离队",
    "defector":"护送平民离队，可能转敌","permanent":"永久决裂","rebel":"永久决裂并转敌"}


static func settle(index: int, army: Array, members: Dictionary, camp: Dictionary,
        flags: Dictionary, context: Dictionary = {}) -> Dictionary:
    return Losses.settle(index,army,members,camp,flags,context)


static func can_deploy(id: int, flags: Dictionary, selected: Array = []) -> bool:
    return Losses.fieldable(id,flags,selected)


static func prepare(index: int, army: Array, flags: Dictionary) -> void:
    Losses.prepare(index,army,flags)


# loan 是主控提供的同档敌军模板。仅迁移培养与外观，不复制原来的库存或正式支援。
static func enemy_copy(id: int, loan: Dictionary, camp: Dictionary) -> Dictionary:
    var record: Dictionary = camp.get("departures",{}).get(id,{})
    if record.get("kind") not in ["defector","rebel"] or loan.get("team") != 1 or loan.get("id",0) < 101:
        return {}
    var copy := loan.duplicate(true)
    var frozen: Dictionary = record.unit.duplicate(true)
    for key: String in ["name","role","sprite","level","rank","max_hp","str","mag","skl","spd","luck",
            "def","res","con","mov","mounted","flying","arts","proficiency"]:
        if frozen.has(key):
            copy[key] = frozen[key]
    copy.hp = copy.max_hp
    copy.battle = {"former_member":id,"temporary_gear":true}
    return copy


static func _now(camp: Dictionary) -> int:
    return int(camp.get("battle_count",0))


static func _reunion(cleared: int, record: Dictionary, camp: Dictionary, context: Dictionary) -> bool:
    if cleared >= 19 or record.kind not in ["temporary","defector","missing"]:
        return false
    var rescue: Dictionary = context.get("rescue18",{}).get(record.unit.id,{})
    if cleared == 18 and rescue.get("talk",false) and (rescue.get("flag",false) or rescue.get("exit",false)) and rescue.get("released",false):
        return true
    return _now(camp) <= record.until


static func _options(cleared: int, members: Dictionary, camp: Dictionary, flags: Dictionary, context: Dictionary) -> Array:
    var list := Hearings.actions(cleared,members,flags,context)
    var disputes: Dictionary = camp.get("disputes",{})
    var records: Dictionary = camp.get("departures",{})
    for id: int in disputes:
        var d: Dictionary = disputes[id]
        var person: Dictionary = members.get(id,records.get(id,{}).get("unit",{}))
        if person.is_empty() or flags.get("dead_%02d" % id,false):
            continue
        if records.has(id) and not _reunion(cleared,records[id],camp,context):
            continue
        var level := Losses.rank(context,id)
        if level >= 2 and not d.get("talked",false):
            var impact := "听取异议，仍需实际补救。"
            if level >= 3:
                impact = "亲友代劝，补救期限延至下一次整备。"
            if level >= 4:
                impact += "「我记得我们的约定，也记得他们的名字。」"
            list.append(Hearings.option("talk:%d" % id,"听取%s的意见" % person.name,impact))
        var alternative: String = ORDERS[d.order][2]
        if alternative != "" and not records.get(id,{}).get("remedied",false):
            var proof: Array = context.get("remedies",[])
            list.append(Hearings.option("remedy:%d" % id,"%s · %s" % [person.name,REMEDIES[alternative]],
                "核对已执行的替代命令，离队者仍须面谈。","" if alternative in proof else "须先落实补救。"))
    for id: int in records:
        var record: Dictionary = records[id]
        if flags.get("dead_%02d" % id,false) or not _reunion(cleared,record,camp,context):
            continue
        if record.kind == "missing" and not record.remedied:
            var found: Array = context.get("found",[])
            list.append(Hearings.option("locate:%d" % id,"寻回"+record.unit.name,"核实幸存消息，保留原有培养。",
                "" if id in found else "等待搜救队传回确切消息。"))
        elif record.remedied:
            list.append(Hearings.option("return:%d" % id,"接回"+record.unit.name,"恢复原面板，不补等级，不重发入队物资。"))
    for id: int in camp.get("memorial",{}):
        var entry: Dictionary = camp.memorial[id]
        if not entry.mourned:
            list.append(Hearings.option("mourn:%d" % id,"悼念"+entry.name,"免费追忆，记录到后日谈。"))
    for item: Dictionary in list:
        if item.id == "reprisal":
            var impact := preview_order("reprisal",members,camp,flags,true)
            item.impact += impact.message
    return list


static func actions(cleared: int, members: Dictionary, camp: Dictionary, flags: Dictionary,
        context: Dictionary = {}) -> Array:
    return _options(cleared,members,camp,flags,context)


static func _result(ok: bool, message: String, confirm: bool = false) -> Dictionary:
    return {"ok":ok,"message":message,"confirm":confirm}


static func execute(key: String, cleared: int, members: Dictionary, camp: Dictionary, flags: Dictionary,
        make: Callable, context: Dictionary = {}, confirm: bool = false) -> Dictionary:
    var item := {}
    for row: Dictionary in _options(cleared,members,camp,flags,context):
        if key == row.id:
            item = row
            break
    if item.is_empty():
        return _result(false,"当前无法执行这项操作。")
    if item.reason != "":
        return _result(false,item.reason)
    if item.confirm and not confirm:
        return _result(false,item.impact,true)
    if not key.contains(":"):
        var line := Hearings.apply(key,cleared,members,camp,flags,make)
        if line.is_empty():
            return _result(false,"未取得有效角色资料。")
        if key == "reprisal":
            # 代价已由复仇军事件收取，政治异议不重复扣信望。
            _commit_order("reprisal",members,camp,flags,true)
        return _result(true,line)
    var id := int(key.get_slice(":",1))
    var records: Dictionary = camp.get("departures",{})
    match key.get_slice(":",0):
        "mourn":
            camp.memorial[id].mourned = true
            flags["mourned_%02d" % id] = true
            return _result(true,camp.memorial[id].message)
        "talk":
            camp.disputes[id].talked = true
            if Losses.rank(context,id) >= 3:
                if records.has(id):
                    records[id].until += 1
                else:
                    camp.disputes[id].grace = _now(camp)+1
            return _result(true,item.impact)
        "locate":
            records[id].remedied = true
            # 面谈后才从失联名单移除，避免在此期间绕过公审。
            return _result(true,"已确认幸存，可面谈归队。")
        "remedy":
            if records.has(id):
                records[id].remedied = true
            else:
                flags.erase("refuse_duty_%02d" % id)
                camp.disputes.erase(id)
            return _result(true,"补救已核实。")
        "return":
            Losses.reinstate(id,members,camp,flags)
            return _result(true,members[id].name+"归队。")
    return _result(false,"当前无法执行这项操作。")


# executed=false 是下达争议命令，首次异议，再次拒战。真正实施时才触发底线后果。
static func preview_order(order: String, members: Dictionary, camp: Dictionary, flags: Dictionary,
        executed: bool = false) -> Dictionary:
    var changes := {}
    var message := ""
    if not ORDERS.has(order):
        return {"changes":changes,"message":"未知命令。"}
    var details: Array = ORDERS[order]
    for id: int in details[1]:
        if not members.has(id) or flags.get("dead_%02d" % id,false) or flags.get("left_%02d" % id,false):
            continue
        var previous: Dictionary = camp.get("disputes",{}).get(id,{})
        var stage: String = details[3]
        if not executed:
            stage = "protest" if previous.get("order") != order else "refuse"
            if previous.get("grace",-1) >= _now(camp):
                stage = "protest"
        changes[id] = stage
        message += "%s将%s。" % [members[id].name,STAGES[stage]]
    if details[2] != "":
        message += "可改为%s。" % REMEDIES[details[2]]
    return {"changes":changes,"message":message}


static func _commit_order(order: String, members: Dictionary, camp: Dictionary, flags: Dictionary, executed: bool) -> void:
    var changes: Dictionary = preview_order(order,members,camp,flags,executed).changes
    var disputes: Dictionary = camp.get_or_add("disputes",{})
    for id: int in changes:
        var previous: Dictionary = disputes.get(id,{})
        var state: Dictionary = previous if previous.get("order") == order else {}
        state.order = order
        state.stage = changes[id]
        disputes[id] = state
        if state.stage == "refuse":
            flags["refuse_duty_%02d" % id] = true
        elif state.stage != "protest":
            Losses.depart(id,state.stage,ORDERS[order][0],members,camp,flags)
    if executed:
        flags["order_"+order] = true
        if order in ["break_trial","dismiss_marshal"]:
            flags.coexist = false
            flags.joint_escort = false
            if order == "dismiss_marshal":
                flags.marshal_supervised = false
        if order == "massacre":
            flags.massacre = true
            flags.veronica_ready = false
        if order in ["massacre","reprisal"]:
            flags.civilian_reprisals = true


static func issue(order: String, token: String, members: Dictionary, camp: Dictionary, flags: Dictionary,
        executed: bool = false, confirm: bool = false) -> Dictionary:
    if token.is_empty() or not ORDERS.has(order) or camp.get("orders",{}).has(token):
        return _result(false,"命令无效或已结算。")
    if order == "break_trial" and not flags.get("coexist",false):
        return _result(false,"当前没有双人公审安排。")
    if order == "dismiss_marshal" and not members.has(25):
        return _result(false,"元帅并未任职。")
    var preview := preview_order(order,members,camp,flags,executed)
    if not confirm:
        return _result(false,preview.message,true)
    _commit_order(order,members,camp,flags,executed)
    if executed and order in ["reprisal","massacre"]:
        flags.reputation = maxi(0,Hearings._trust(flags)-15)
    camp.get_or_add("orders",{})[token] = order
    return _result(true,preview.message)
