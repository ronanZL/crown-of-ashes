extends RefCounted

# Match 负责 ask 的输入与演出，菜单只持有本次调用的数据。
const G = preload("res://spells/grimoire.gd")
const PAGE_SIZE := 6
const TILES := {".":"草地","=":"道路","f":"森林","b":"桥面","r":"河流","#":"石墙"}
const STATUS := {"broken":"破甲","slow":"迟缓","blind":"目盲","curse":"诅咒","brand":"猎印",
    "weak":"虚弱","poison":"中毒","silence":"沉默","burning":"燃烧"}


static func _option(id: String,text: String,impact: String) -> Dictionary:
    return {"id":id,"text":text,"impact":impact}


static func _back() -> Dictionary:
    return _option("return","返回","不消耗资源")


static func _restore(session: Object,mode: String,message: String) -> void:
    session.mode = mode
    session.message = message
    session.refresh()


# 一页六条，留出上一页、下一页及返回。上层重开列表时记住页码。
static func _pick(session: Object,title: String,body: String,items: Array,cursor: Dictionary) -> int:
    var pages := maxi(1,ceili(float(items.size())/PAGE_SIZE))
    var page := clampi(cursor.get("page",0),0,pages-1)
    while true:
        cursor.page = page
        var start := page*PAGE_SIZE
        var end := mini(items.size(),start+PAGE_SIZE)
        var options := items.slice(start,end)
        if page>0:
            options.append(_option("prev","上一页",""))
        if page+1<pages:
            options.append(_option("next","下一页",""))
        options.append(_back())
        var heading := title+("　%d / %d" % [page+1,pages] if pages>1 else "")
        var answer: String = await session.ask(heading,body,options)
        if answer=="prev" and page>0:
            page -= 1
        elif answer=="next" and page+1<pages:
            page += 1
        else:
            for i in range(start,end):
                if answer==items[i].id:
                    return i
            return -1
    return -1


static func _spells(actions: Array) -> Array:
    var result := []
    for action: Dictionary in actions:
        var text: String = ("◆ " if action.selected else "")+action.name
        var impact: String = action.reason
        if impact=="":
            var uses := "无限" if action.uses<0 else "%d 次" % action.uses
            if action.school=="staff":
                uses = "耐久 %d" % action.uses
            var effect := "攻击" if action.effect=="attack" else "地图"
            impact = "%s　射程 %d–%d　%s" % [effect,action.range.x,action.range.y,uses]
            if action.id in G.Book.AREA:
                impact += "　范围半伤"
            elif action.id in G.Book.STRATEGIC:
                impact += "　限主动"
            if action.id=="abyss":
                impact += "　生命 -5"
        result.append(_option(action.id,text,impact))
    return result


static func _point(cell: Vector2i) -> String:
    return "%d 列 %d 行" % [cell.x+1,cell.y+1]


static func _cells(session: Object,cells: Array[Vector2i],field: Dictionary) -> Array:
    var rows := G.terrain(session.rows,field)
    var options := []
    for p: Vector2i in cells:
        var actor := G.Field.at(p,session.army)
        var tile: String = TILES.get(rows[p.y][p.x],"地块")
        var text: String = _point(p)
        var impact := "%s　距施法者 %d 格" % [tile,G.Field.distance(session.selected.pos,p)]
        if not actor.is_empty():
            text = actor.name
            impact = "%s　生命 %d/%d" % [_point(p),actor.hp,actor.max_hp]
        options.append(_option("cell_%d_%d" % [p.x,p.y],text,impact))
    return options


static func _summary(session: Object,plan: Dictionary) -> String:
    var details := PackedStringArray()
    var target := G.Field.at(plan.target,session.army)
    if plan.has("tile"):
        details.append("%s → %s" % [TILES[plan.tile.from],TILES[plan.tile.to]])
    if plan.effect in ["swap","warp","recall"]:
        details.append(("交换至 " if plan.effect=="swap" else "移至 ")+_point(plan.dest))
    if plan.heal>0:
        details.append("生命 %d → %d" % [target.hp,target.hp+plan.heal])
    if plan.ward>0:
        details.append("双防 +%d" % maxi(plan.ward,target.get("battle",{}).get("ward",0)))
    if not plan.clean.is_empty():
        var names := PackedStringArray()
        for key: String in plan.clean:
            names.append(STATUS.get(key,"异常"))
        details.append("解除"+"、".join(names))
    var extra := 0
    for amount: int in plan.extra.values():
        extra += amount
    if extra>0:
        details.append("额外恢复 %d" % extra)
    return "　".join(details)


static func _confirm(session: Object,action: Dictionary,plan: Dictionary) -> bool:
    var target := G.Field.at(plan.target,session.army)
    var title: String = action.name+"　/　"+str(target.get("name",_point(plan.target)))
    var resource := "杖耐久" if plan.staff else "法术次数"
    var fee := "%s %d → %d　结束行动" % [resource,action.uses,action.uses-1]
    var answer: String = await session.ask(title,_summary(session,plan),[
        _option("confirm","确认施放",fee),_back()])
    return answer=="confirm"


# 返回空串表示逐级退回法术列表。成功后由 finish_unit 接管模式。
static func _map(session: Object,action: Dictionary,field: Dictionary) -> String:
    var u: Dictionary = session.selected
    var id: String = action.id
    var target_page := {}
    var relocate: bool = action.effect in ["warp","recall"]
    while true:
        var targets := G.targets(u,id,session.rows,session.army,field)
        if targets.is_empty():
            return "没有符合条件的目标。"
        var index := await _pick(session,action.name+"　/　选择目标",G.Book.EFFECT[action.effect],
            _cells(session,targets,field),target_page)
        if index<0:
            return ""
        var p := targets[index]
        var destination_page := {}
        while true:
            var dest := G.NONE
            if relocate:
                var cells := G.targets(u,id,session.rows,session.army,field,p)
                if cells.is_empty():
                    return "没有可用落点。"
                var prompt := "从左上角第 1 列第 1 行起算，选择空地。"
                var landing := await _pick(session,action.name+"　/　选择落点",prompt,
                    _cells(session,cells,field),destination_page)
                if landing<0:
                    break
                dest = cells[landing]
            var plan := G.preview_map(u,id,p,session.rows,session.army,field,dest)
            if not plan.ok:
                return plan.message
            var target_id: int = G.Field.at(p,session.army).get("id",-1)
            if not await _confirm(session,action,plan):
                if relocate:
                    continue
                break
            # 等待确认后重新校验，避免旧目标或已失效的指令写入回溯记录。
            var current := G.preview_map(u,id,p,session.rows,session.army,field,dest)
            if not is_same(u,session.selected) or current!=plan or G.Field.at(p,session.army).get("id",-1)!=target_id:
                return "目标或施法条件已变化，请重新选择。"
            var uses: int = G.Book.staff(u).durability if plan.staff else u.battle.grimoire.uses[id]
            if uses!=action.uses:
                return "剩余次数已变化，请重新确认。"
            session.mode = "busy"
            session.record_action()
            var result := G.cast(u,id,p,session.rows,session.army,field,dest)
            if not result.ok:
                return result.message
            if not field.is_empty():
                session.campaign.flags.spell_field = field
            session.campaign.report = result.message
            if session.campaign is Object and session.campaign.has_method("grant_objective"):
                var healed: int = result.get("heal",0)
                session.campaign.report += session.campaign.grant_objective(u,clampi(healed,10,20) if healed>0 else 15)
            session.message = result.message
            session.update_terrain()
            session.refresh()
            await session.finish_unit()
            return "done"
    return ""


static func choose(session: Object) -> void:
    var prior: String = session.mode
    var u: Dictionary = session.selected
    if prior not in ["selected","moved"] or u.is_empty():
        return
    var original: String = session.message
    var field: Dictionary = session.campaign.flags.get("spell_field",{})
    var cursor := {}
    var hint := "攻击法术切换后回到战场，地图法术需确认目标。"
    while true:
        var actions := G.actions(u)
        if session.has_method("legal_spell"):
            actions = actions.filter(session.legal_spell)
        if actions.is_empty():
            _restore(session,prior,"当前职业没有可用的法术或杖指令。")
            return
        var index := await _pick(session,u.name+"　/　法术与杖",hint,_spells(actions),cursor)
        if index<0:
            _restore(session,prior,original)
            return
        var action: Dictionary = actions[index]
        if action.reason!="":
            hint = action.name+"　·　"+action.reason
            continue
        if action.effect=="attack":
            var why := G.select(u,action.id)
            if why!="":
                hint = why
                continue
            session.mode = prior
            session.art_id = ""
            session.update_range()
            _restore(session,prior,"已选"+str(action.name)+"，请在战场选择敌人。")
            return
        hint = await _map(session,action,field)
        if hint=="done":
            return
        if hint=="":
            hint = "选择法术或杖指令。"


static func study(session: Object) -> void:
    var prior: String = session.mode
    var u: Dictionary = session.skill_unit
    if u.is_empty():
        return
    var original: String = session.message
    var camp: Dictionary = session.campaign.company.camp
    var chapter: int = session.campaign.chapter+1
    var hint := "消耗训练书或支付学费，习得后永久保留。"
    while true:
        var courses := G.courses(u,camp,chapter)
        var options := []
        for course: Dictionary in courses:
            var impact: String = course.reason
            if impact=="":
                impact = "%d 金或训练书一册　持有 %d" % [course.fee,course.stock]
            options.append(_option(course.id,course.name,impact))
        var i := await _pick(session,u.name+"　/　选修法术",hint,options,{})
        if i<0:
            _restore(session,prior,original)
            return
        var row: Dictionary = courses[i]
        if row.reason!="":
            hint = row.name+"　·　"+row.reason
            continue
        var spell: Array = G.Book.TABLE[row.id]
        var summary := "射程 %d–%d　每战 %d 次　" % [spell[5],spell[6],spell[4]]
        if spell[7]=="attack":
            summary += "威力 %d　命中 %d" % [spell[8],spell[9]]
        else:
            summary += G.Book.EFFECT[spell[7]]
        var book_name: String = G.Book.Gear.Catalog.STOCK[row.book][0]
        var payment: String = await session.ask(row.name+"　/　确认学习",summary,[
            _option("gold","支付 %d 金" % row.fee,"持有 %d 金" % camp.get("gold",0)),
            _option("book","使用"+book_name,"消耗一册　持有 %d" % row.stock),_back()])
        if payment not in ["gold","book"]:
            continue
        if G.study(u,camp,chapter,row.id,payment=="book"):
            _restore(session,prior,"已习得"+str(row.name)+"。")
            return
        hint = "学习失败，请检查金币、训练书与职业资格。"
