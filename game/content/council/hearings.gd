extends RefCounted

const Losses := preload("res://content/council/losses.gd")


static func available(id: int, members: Dictionary, flags: Dictionary) -> bool:
    if members.has(id):
        return false
    for prefix: String in ["joined_","dead_","refused_","left_","missing_"]:
        if flags.get(prefix+"%02d" % id,false):
            return false
    return true


static func option(key: String, text: String, impact: String, reason: String = "", confirm: bool = false) -> Dictionary:
    return {"id":key,"text":text,"impact":impact,"reason":reason,"confirm":confirm}


static func _trust(flags: Dictionary) -> int:
    if flags.has("reputation"):
        return flags.reputation
    var value := 45 + 5 * int(flags.get("refugees_saved",0) == 3)
    for key: String in ["civilian_saved","prisoners_saved","village_saved","kingdom_support"]:
        value += 5 * int(flags.get(key,false))
    return value - 15 * int(flags.get("forced_levy",false))


static func _princess(flags: Dictionary) -> String:
    if flags.get("massacre",false):
        return "屠城已使皇女决裂。"
    if not flags.get("village_saved",false):
        return "峡谷未停战救村。"
    if not flags.get("veronica_talk",false):
        return "缺少封境关的关键谈话。"
    if flags.get("veronica_score",0) < 5:
        return "北境民众仍不信任军团。"
    if flags.get("marshal_fate") == "execute" and not (flags.get("captives_housed",false) and flags.get("no_reprisals",false)):
        return "处决后须安置战俘，并承诺不株连。"
    return ""


static func _marshal_window(cleared: int, flags: Dictionary, context: Dictionary) -> bool:
    if cleared < 13 or cleared > 16 or flags.has("route"):
        return false
    return cleared <= 14 or maxi(Losses.rank(context,24),Losses.rank(context,25)) >= 2


static func _missing(flags: Dictionary, context: Dictionary, both: bool) -> Array:
    var gaps := []
    var tasks: Array = context.get("tasks",[])
    var fate: String = flags.get("marshal_fate","")
    if not flags.get("village_saved",false):
        gaps.append("峡谷停战救村")
    if not flags.get("aid_order",false):
        gaps.append("援助批示")
    if not flags.get("captives_housed",false):
        gaps.append("安置俘虏")
    if not flags.get("capital_inquiry",false):
        gaps.append("王都责任调查")
    if fate == "exchange" and not flags.get("marshal_contact",false):
        gaps.append("与边境使团会面")
    if 25 not in tasks:
        gaps.append("仇人的剑")
    if both:
        if fate != "trial":
            gaps.append("拘押公审")
        if flags.get("revenge_choice") not in ["distinguish","redirect"] or flags.get("civilian_reprisals",false):
            gaps.append("区分军民且未实施报复")
        if not flags.get("archive_safe",false) or not flags.get("witnesses_safe",false):
            gaps.append("护证人与档案")
        if flags.get("publication") != "public":
            gaps.append("公开关键事实")
        if 24 not in tasks or (25 in tasks and tasks.find(24) > tasks.find(25)):
            gaps.append("先完成「没有墓碑的人」")
        if _trust(flags) < 65:
            gaps.append("民众信望至少六十五")
    return gaps


static func _alvin(list: Array, cleared: int, members: Dictionary, flags: Dictionary) -> void:
    if cleared < 11 or cleared > 14 or not available(24,members,flags) or members.has(25) or flags.get("joined_25",false):
        return
    var state: String = flags.get("revenge_choice","")
    if not state.is_empty() and not (state == "ignore" and cleared >= 13):
        return
    list.append(option("distinguish","灰烬中的幸存者 · 辨认军服","只追击持械军士。阿尔文加入，保留和解机会。"))
    list.append(option("redirect","劝阻复仇军","让阿尔文带队护送难民，转而追查下令者。",
        "民众信望不足五十。" if _trust(flags) < 50 else ""))
    list.append(option("reprisal","支持无差别袭击","阿尔文加入，信望下降十五，永久关闭与元帅共存。", "",true))
    list.append(option("suppress","镇压复仇军","阿尔文转敌，本周目不再应征。","",true))
    if cleared < 13 and state == "":
        list.append(option("ignore","让复仇军自行离开","王都收复后再会。"))


static func _trial(list: Array, cleared: int, members: Dictionary, flags: Dictionary, context: Dictionary) -> void:
    if not available(25,members,flags) or flags.get("marshal_closed",false):
        return
    var fate: String = flags.get("marshal_fate","")
    if fate not in ["trial","exchange","investigate"]:
        return
    if flags.get("missing_24",false):
        list.append(option("pending","军旗下的决裂","核实复仇军下落。","阿尔文失联，须先确认他的下落。"))
        return
    if cleared == 12:
        list.append(option("visitor","查阅元帅身份","仅可参与取证及个人任务，不可编队、交换装备或建立正式支援。"))
        return
    if cleared == 16 and flags.get("route") == "B":
        var military_gaps := _missing(flags,context,false)
        var opposition := "信望下降五，军团公开反对。"
        if members.has(24):
            opposition += "阿尔文永久离队。"
        list.append(option("military","霸权军令 · 军用征调",opposition,
            "尚缺"+"、".join(military_gaps) if not military_gaps.is_empty() else "",true))
        return
    if not _marshal_window(cleared,flags,context):
        return
    if fate == "exchange" and not flags.get("marshal_contact",false):
        list.append(option("contact","会见边境使团","依撤军协议重新接触元帅，只开放单独任命。"))
    if not flags.get("aid_order",false) and flags.get("archive_safe",false):
        list.append(option("copy_aid","调阅封境令副本","由书记官在保全的王都档案中核对援助批示。"))
    if not flags.get("capital_inquiry",false) and flags.get("archive_safe",false):
        list.append(option("inquiry","重审三份军令","凭公共档案核对开门、进军与弑君的责任，不改公开范围。"))
    if not flags.get("captives_housed",false):
        list.append(option("house","落实俘虏安置","拨出军营空屋安置战俘，不追认此前的承诺。"))
    var conflict := members.has(24)
    var gaps := _missing(flags,context,conflict)
    var solo := _missing(flags,context,false)
    var reason := "尚缺" + "、".join(gaps) if not gaps.is_empty() else ""
    if conflict and not reason.is_empty():
        reason = "军旗下的决裂。" + reason
    var heard: bool = flags.get("marshal_joint_heard" if conflict else "marshal_heard",false)
    if not heard:
        list.append(option("hearing","军团听证","卡西乌斯承认弑君责任，记录在案，不予赦免。",reason))
    if not heard and reason == "":
        reason = "请先举行军团听证。"
    list.append(option("appoint","批准监督服役","信望下降五，军团记录反对意见。"+("两人同营，完成共同护送前不能同队。" if conflict else "元帅仍须接受监督。"),reason,true))
    if conflict and not gaps.is_empty():
        list.append(option("hold","军旗下的决裂 · 保留阿尔文","结束任命，维持拘押或停止协查。","",true))
        list.append(option("release","释放元帅","保留阿尔文，永久放弃元帅任命。","",true))
        var alone_reason := "尚缺"+"、".join(solo) if not solo.is_empty() else ""
        list.append(option("replace","执意任命元帅","阿尔文永久离队，信望下降五。",alone_reason,true))
        list.append(option("coerce","强压反对者","阿尔文率部反叛，元帅入队，信望下降五。",alone_reason,true))
        if not flags.get("marshal_delayed",false):
            list.append(option("delay","延后任命","保留补证机会。通常至十四章后，支援达到 B 可延至表决前。"))


static func actions(cleared: int, members: Dictionary, flags: Dictionary, context: Dictionary) -> Array:
    var list := []
    if cleared >= 12 and cleared <= 16 and not flags.has("route") and available(21,members,flags):
        list.append(option("princess","邀请薇洛妮卡","由皇女率领北境救援队加入。",_princess(flags)))
    _alvin(list,cleared,members,flags)
    _trial(list,cleared,members,flags,context)
    if flags.get("coexist",false) and members.has(24) and members.has(25) and not flags.get("joint_escort",false):
        list.append(option("escort","共同护送 · 复命","由同营停战转入克制共战。不会自动授予终段协同。",
            "" if context.get("escort_complete",false) else "须先共同护送难民抵达安全区。"))
    return list


static func apply(key: String, cleared: int, members: Dictionary, camp: Dictionary, flags: Dictionary, make: Callable) -> String:
    var id := 0
    match key:
        "visitor":
            return "元帅仍受监督，未获得正式编制。"
        "princess":
            id = 21
        "distinguish","redirect","reprisal":
            id = 24
        "suppress","ignore":
            flags.revenge_choice = key
            if key == "suppress":
                flags.hostile_24 = true
                flags.refused_24 = true
                return "复仇军转入敌对。"
            return "阿尔文带队离开，约定在王都再见。"
        "contact":
            flags.marshal_contact = true
            return "使团同意让元帅回营作证。"
        "copy_aid":
            flags.aid_order = true
            return "比对御印，封境令副本属实。"
        "inquiry":
            flags.capital_inquiry = true
            return "三份军令已由书记官核验。"
        "house":
            flags.captives_housed = true
            return "军医接收了战俘名册。"
        "hearing":
            flags.marshal_heard = true
            flags.marshal_joint_heard = members.has(24)
            return "卡西乌斯在证词上签字。「那一剑是我刺出的。没有人替我承担。」"
        "hold","release":
            flags.marshal_closed = true
            flags.marshal_disposition = key
            return "军团保留阿尔文，结束元帅任命程序。"
        "delay":
            flags.marshal_delayed = true
            return "听证延期。缺失的证据仍需补齐。"
        "appoint","replace","coerce","military":
            id = 25
        "escort":
            flags.joint_escort = true
            return "二人完成共同护送，允许编入同一支队伍。"
    if id == 0 or not make.is_valid():
        return ""
    var recruit: Dictionary = make.call(id,Vector2i.ZERO)
    if recruit.is_empty() or recruit.get("id") != id or recruit.get("team") != 0:
        return ""
    if id == 24:
        flags.revenge_choice = key
        if key == "reprisal":
            flags.civilian_reprisals = true
            flags.reputation = maxi(0,_trust(flags)-15)
    if id == 25:
        if key in ["replace","coerce","military"]:
            Losses.depart(24,"rebel" if key == "coerce" else "permanent","军旗下的决裂",members,camp,flags)
        flags.military_appointment = key == "military"
        flags.coexist = members.has(24)
        flags.marshal_supervised = true
        flags.marshal_opposition = true
        flags.reputation = maxi(0,_trust(flags)-5)
    members[id] = recruit
    flags["joined_%02d" % id] = true
    camp.get_or_add("joined_at",{})[id] = cleared
    var order: Array = camp.get_or_add("order",members.keys())
    if id not in order:
        order.append(id)
    return recruit.name + "加入军团。"
