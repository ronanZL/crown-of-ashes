extends RefCounted

const Duos = preload("res://skills/duos.gd")
const Bonds = preload("res://skills/bonds.gd")


static func choose(session: Node) -> void:
    var prior: String = session.mode
    var a: Dictionary = session.selected
    if prior not in ["selected","moved"] or a.is_empty() or not session.campaign.contemporary():
        return
    var camp: Dictionary = session.campaign.company.camp
    var actors := {}
    for u: Dictionary in session.army:
        actors[u.id] = u
    var options := Duos.options(a,session.army,camp).filter(session.legal_duo)
    var pairs := []
    for item: Dictionary in options:
        var b: Dictionary = actors[item.partner]
        pairs.append({"id":item.id,"text":item.name+" · "+b.name,"reason":item.reason,
            "impact":item.description if item.reason == "" else item.reason})
    var hint := "伙伴须在三格内，每对每战一次。"
    if pairs.is_empty():
        hint = "本场没有可配对的伙伴。"
    while true:
        var key := await _pick(session,a.name+"　/　双人战技",hint,pairs)
        if key == "return":
            session.mode = prior
            session.message = "选择目标或待机。"
            session.refresh()
            return
        for item: Dictionary in options:
            if item.id != key or item.reason != "":
                continue
            var b: Dictionary = actors[item.partner]
            var d := await _target(session,item,a,b,camp,actors)
            if not d.is_empty() and Duos.reason(a,b,d,session.rows,session.army,camp) == "":
                await _execute(session,item,a,b,d,camp,actors)
                return


static func _pick(session: Node,title: String,hint: String,entries: Array) -> String:
    # 每页最多 9 行，保证行距大于正式 HUD 的按钮高度。
    var page := 0
    while true:
        var choices := entries.slice(page*7,page*7+7)
        if entries.size() > 7:
            choices.append({"id":"more","text":"下一页","impact":"第 %d / %d 页" % [
                page+1,ceili(entries.size()/7.0)]})
        choices.append({"id":"return","text":"返回","impact":"不消耗行动"})
        var answer: String = await session.ask(title,hint,choices)
        if answer != "more":
            return answer
        page = (page+1) % ceili(entries.size()/7.0)
    return "return"


static func _target(session: Node,item: Dictionary,a: Dictionary,b: Dictionary,
        camp: Dictionary,actors: Dictionary) -> Dictionary:
    var targets := []
    var hint: String = item.cost
    if not item.self:
        for enemy: Dictionary in session.army:
            if enemy.team == a.team or enemy.hp <= 0:
                continue
            var reason := Duos.reason(a,b,enemy,session.rows,session.army,camp)
            if reason != "":
                if reason in ["超出伙伴武器射程","只能在草地或道路生长森林"]:
                    hint = reason
                continue
            targets.append({"id":str(enemy.id),"text":enemy.name+" "+str(enemy.pos),
                "impact":"生命 %d / %d　距离 %d 格" % [enemy.hp,enemy.max_hp,Duos.Catalog.dist(a,enemy)]})
        if targets.is_empty() and hint == item.cost:
            hint = "射程内没有合适的敌人。"
    while true:
        var d := a
        if not item.self:
            var answer := await _pick(session,item.name+"　/　选择目标",
                hint if targets.is_empty() else item.cost,targets)
            if answer == "return":
                return {}
            d = actors[int(answer)]
        # 未确认的移动只写入预测副本，与 Match.forecast 保持一致。
        var copy: Array = session.army.duplicate(true)
        var units := {}
        for u: Dictionary in copy:
            units[u.id] = u
        units[a.id].battle.moved = session.moved
        var view := Duos.preview(units[a.id],units[b.id],units[d.id],session.rows,copy,camp)
        if view.is_empty():
            await _pick(session,item.name,"当前无法发动。",[])
            return {}
        if await _confirm(session,item,d,view,actors):
            return d
        if item.self:
            return {}
    return {}


static func _confirm(session: Node,item: Dictionary,d: Dictionary,view: Dictionary,actors: Dictionary) -> bool:
    var index := 0
    var steps: Array = view.steps
    while true:
        var e: Dictionary = steps[index]
        var unit: Dictionary = actors[e.target]
        var line := "%s　生命 %d → %d" % [unit.name,unit.hp,view.remaining[e.target]]
        if not e.get("effect",false):
            var side := "assist" if e.get("linked",false) else "attacker" if e.target == d.id else "defender"
            var rate := "溅射"
            if e.target == d.id or actors[e.source].team == d.team:
                rate = "命中%d%% 暴击%d%%" % [e.get("hit_rate",view[side].hit),e.get("crit_rate",view[side].crit)]
            line = "%s → %s  伤害%d  %s  余血%d" % [
                actors[e.source].name,unit.name,e.damage,rate,view.remaining[e.target]]
        var choices := [{"id":"confirm","text":"确认发动","impact":item.cost}]
        if steps.size() > 1:
            choices.append({"id":"next","text":"下一条预测","impact":"按全部命中、无暴击计算最终生命"})
        choices.append({"id":"return","text":"返回","impact":item.description})
        var title := "%s　/　%s　/　全中无暴击预测 %d / %d" % [item.name,d.name,index+1,steps.size()]
        var answer: String = await session.ask(title,line,choices)
        if answer != "next":
            return answer == "confirm"
        index = (index+1) % steps.size()
    return false


static func _execute(session: Node,item: Dictionary,a: Dictionary,b: Dictionary,d: Dictionary,
        camp: Dictionary,actors: Dictionary) -> void:
    session.record_action()
    session.mode = "busy"
    session.moves = []
    session.attacks = []
    session.path = []
    session.hover_cell = session.NONE
    a.battle.moved = session.moved
    var events := Duos.resolve(a,b,d,session.rows,session.army,camp,session.rng)
    var main := []
    var splash := []
    var affected := 0
    var healed := 0
    for e: Dictionary in events:
        if e.get("effect",false):
            affected += 1
            healed += e.get("heal",0)
            continue
        if e.target != d.id and actors[e.target].team != a.team:
            splash.append(e)
        else:
            main.append(e)
    session.message = "%s 与 %s 发动「%s」　%s" % [a.name,b.name,item.name,item.description]
    session.refresh()
    var staged: bool = session.cinematic and not session.instant and not main.is_empty()
    if staged:
        # 演出识别协攻标记，仅对演出副本转换，结算保留联击语义。
        var display := main.duplicate(true)
        for e: Dictionary in display:
            if e.get("linked",false):
                e.assist = true
        session.hidden_ids = [a.id,b.id,d.id]
        session.refresh()
        await session.duel.play(session.board,a,d,display,session.fast,false,session.army)
        session.hidden_ids = []
    for e: Dictionary in main + splash:
        var victim: Dictionary = actors[e.target]
        victim.hp = maxi(0,victim.hp-e.damage)
        if staged and e in main:
            continue
        var result := ("暴击 " if e.crit else "") + "−%d" % e.damage if e.hit else "闪避"
        session.message = "%s → %s　%s" % [actors[e.source].name,victim.name,result]
        session.refresh()
        var seconds := 0.28 if session.fast else 0.72
        session.board.call("play_strike",e,0.0 if session.instant else seconds)
        await session.delay(seconds)
    Duos.commit(session.army,events,session.rows)
    for e: Dictionary in events:
        if e.has("terrain"):
            session.campaign.flags.get_or_add("pair_forests",[]).append([e.terrain.x,e.terrain.y])
    Bonds.record(camp,events,session.turn)
    for e: Dictionary in main:
        if e.get("linked",false):
            session.campaign.grant(b,d,main)
            break
    if not main.is_empty():
        session.campaign.grant(a,d,main)
    for e: Dictionary in splash:
        session.campaign.grant(a,actors[e.target],[e])
    if affected > 0:
        var summary := "森林已生长" if item.id == "1-19" else "%d 人受到影响" % affected
        if healed > 0:
            summary += "，共恢复 %d 生命" % healed
        session.message = "「%s」%s　%s" % [item.name,summary,item.description]
    session.refresh()
    if affected > 0:
        await session.delay(0.4 if session.fast else 1.1)
    await session.finish_unit()
