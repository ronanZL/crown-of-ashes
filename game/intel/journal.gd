extends RefCounted

# 每个序号对应一次行动前的快照。反击与同一敌军阶段的事件共用行动序号。
var sequence := 0
var rows: Array = []


func reset(saved: Dictionary = {}) -> void:
    sequence = saved.get("sequence",0)
    rows = saved.get("rows",[]).duplicate(true)


func save() -> Dictionary:
    return {"sequence":sequence,"rows":rows.duplicate(true)}


func entry(game, cell: Vector2i, detail: String) -> void:
    if game.campaign.chapter < 0 or detail.is_empty():
        return
    rows.append({"n":sequence,"turn":game.turn,"side":game.team,"cell":cell,"text":detail})
    while rows.size()>128:
        rows.pop_front()


func strike(game, source: Dictionary, victim: Dictionary, event: Dictionary) -> void:
    var result := "闪避"
    if event.hit:
        result = ("暴击 " if event.crit else "命中 ") + str(event.damage)
        if event.damage==0:
            result = "格挡"
    var action := "协攻" if event.get("assist",false) else ("反击" if source.team!=game.team else "进攻")
    entry(game,victim.pos,"%s %s → %s　%s　%s" % [
        source.name, action, victim.name, result, "倒下" if victim.hp<=0 else "余 %d"%victim.hp])


func review(game) -> void:
    if rows.is_empty():
        return
    var prior: String = game.mode
    var notice: String = game.message
    var page := 0
    var pages := ceili(rows.size()/6.0)
    while true:
        var options := []
        for i in range(rows.size()-1-page*6,maxi(-1,rows.size()-1-page*6-6),-1):
            var r: Dictionary = rows[i]
            options.append({"id":str(i),"text":"第 %d 回合　%s　#%d"%[r.turn,"我方" if r.side==0 else "敌方",i+1],"impact":r.text})
        if pages>1:
            options.append({"id":"next","text":"下一页","impact":"第 %d / %d 页"%[page+1,pages]})
        options.append({"id":"return","text":"返回","impact":"保留当前战局"})
        var selected: String = await game.ask("战场记录　/　最近在前",notice if prior=="defeat" else game.campaign.data.get("objective",""),options)
        if selected=="return":
            break
        if selected=="next":
            page = (page+1)%pages
            continue
        var pick: Dictionary = rows[int(selected)]
        var steps: int = sequence - pick.n + 1
        var book = game.campaign.book
        var actions := []
        if pick.cell!=game.NONE:
            actions.append({"id":"locate","text":"定位到战场","impact":"查看事发位置，不消耗回溯"})
        if pick.n>0 and book.can_rewind(steps):
            actions.append({"id":"undo","text":"回到行动前","impact":"将消耗 %d 次，剩余 %d 次"%[steps,book.remaining]})
        actions.append({"id":"return","text":"返回记录","impact":""})
        var op: String = await game.ask("第 %d 回合　/　行动 %d"%[pick.turn,pick.n],pick.text,actions)
        if op=="undo":
            var confirm: String = await game.ask("确认回溯","消耗 %d 次回溯，放弃此行动及之后的进度。"%steps,[
                {"id":"return","text":"取消","impact":"保留当前战局"},
                {"id":"yes","text":"确认回溯","impact":pick.text}])
            if confirm=="yes" and book.can_rewind(steps):
                var snapshot: Dictionary = {}
                for i in steps:
                    snapshot = book.undo()
                await game.restore(snapshot,"已回到第 %d 回合的行动前。"%snapshot.turn)
                return
        elif op=="locate":
            game.mode = "idle" if prior=="idle" else "busy"
            game.hover_cell = pick.cell
            game.message = pick.text
            game.focus_cell(pick.cell)
            game.refresh()
            game.respond(pick.cell,"accept")
            if prior=="idle":
                return
            await game.delay(1.6)
    game.mode = prior
    game.message = notice
    game.refresh()
