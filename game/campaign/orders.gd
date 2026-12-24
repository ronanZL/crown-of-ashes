extends RefCounted

const Gear = preload("res://camp/gear.gd")
const Movement = preload("res://core/contracts/movement.gd")
const Arts = preload("res://skills/arts.gd")


# 只在序章与第一章的首次发放时加入，读档、回溯与跨章保留实物。
static func provision(u: Dictionary, old: Dictionary = {}) -> void:
    if u.team != 0:
        return
    if old.has("kit_issued"):
        Gear.carry(old,u)
    elif not u.has("kit_issued"):
        Gear.prepare(u)
        var key := "bronze_" + str(u.kind)
        var stock := Gear.Catalog.items()
        if u.bag.size()<4 and stock.has(key):
            u.bag.append(Gear.build(key,stock[key]))
            u.bag.append({"supply":"potion"})
    u.kit_issued = true


static func slots(u: Dictionary) -> Array[int]:
    var result: Array[int] = [-1]
    for i in u.get("bag",[]).size():
        if u.bag[i].has("weapon"):
            result.append(i)
    return result


static func usable(u: Dictionary, i: int) -> String:
    if i < 0:
        return ""
    var w: Dictionary = u.bag[i]
    # 普攻不耗耐久，战技与杖指令在各自入口检查费用。
    return Gear.reason(u,w)


static func compare(u: Dictionary, i: int) -> Dictionary:
    if i<0:
        return u
    var candidate := u.duplicate(true)
    Gear.switch_weapon(candidate,i)
    return candidate


static func choose(game, attack: bool) -> void:
    var u: Dictionary = game.selected
    var prior: String = game.mode
    var list := []
    for i in slots(u):
        var w: Dictionary = u if i<0 else u.bag[i]
        var reason := usable(u,i)
        if reason!="":
            continue
        if attack and not has_target(game,i):
            continue
        var reach := str(w.min_range) if w.min_range==w.max_range else "%d–%d" % [w.min_range,w.max_range]
        var uses := "∞" if w.get("infinite",false) else str(w.get("durability",0))
        var line := "威力 %d   命中 %d   射程 %s   耐久 %s" % [w.mt,w.hit,reach,uses]
        list.append({"id":"w%d"%i,"text":w.weapon,"impact":line})
    if list.is_empty():
        game.message = "没有可以攻击的目标。"
        game.refresh()
        return
    # 当前装备在首位。只有正式换装或提交攻击才交换背包槽位。
    game.weapon_order = "strike" if attack else "weapons"
    var key: String = await game.ask("选择攻击武器" if attack else "更换武器",
        "选择目标，确认攻击时换装。" if attack else "换装不消耗行动。",list)
    game.weapon_order = ""
    game.mode = prior
    if key!="return":
        var i := key.substr(1).to_int()
        var reason := usable(u,i)
        if reason!="":
            game.message = reason
        elif attack:
            game.aiming = true
            game.pending_weapon = i
            game.art_id = ""
            game.update_range()
            game.aim_at(game.NONE)
            game.message = "选择攻击目标。"
        elif i>=0:
            game.record_action()
            Gear.switch_weapon(u,i)
            game.art_id = ""
            game.update_range()
            game.message = "已装备%s，可继续行动。" % u.weapon
            game.sound.cue("equip")
    game.refresh()


static func has_target(game, i: int) -> bool:
    var actor := compare(game.selected,i)
    var cells: Array = game.AI.range_cells(actor,game.rows)
    for enemy: Dictionary in game.army:
        if enemy.team!=actor.team and enemy.hp>0 and enemy.pos in cells and not game.predict(enemy,i,"").is_empty():
            return true
    return false


# 展示名称和实际切换共享同一组可攻击该目标的槽位。
static func alternatives(game, target: Dictionary) -> Array[int]:
    var valid: Array[int] = []
    for i in slots(game.selected):
        if i==game.pending_weapon:
            valid.append(i)
        elif usable(game.selected,i)=="" and target.pos in game.AI.range_cells(compare(game.selected,i),game.rows) and not game.predict(target,i).is_empty():
            valid.append(i)
    return valid


static func neighbor(game, step: int) -> int:
    var valid: Array[int] = game.weapon_slots
    return valid[posmod(valid.find(game.pending_weapon)+step,valid.size())]


static func cycle(game, step: int) -> void:
    if game.weapon_slots.size()<2:
        return
    var i := neighbor(game,step)
    var result: Dictionary = game.predict(game.target,i)
    if result.is_empty():
        return
    game.pending_weapon = i
    game.previous_preview = game.preview
    game.preview = result
    game.can_assist = result.has("assist") or not game.assist
    game.sound.cue("equip")
    game.refresh()


static func path_info(view: Dictionary) -> String:
    var u: Dictionary = view.selected
    var route: Array = view.path
    if u.is_empty() or route.size()<2:
        return ""
    var cost := 0
    for i in range(1,route.size()):
        var cell: Vector2i = route[i]
        cost += maxi(1,Movement.cost(u,view.rows[cell.y][cell.x]))
    var end: Vector2i = route.back()
    var line := "消耗 %d　剩余 %d" % [cost,maxi(0,mini(u.mov,u.get("battle",{}).get("move_limit",u.mov))-cost)]
    if not view.get("projected_targets",[]).is_empty():
        line += "　射程内 %d 敌" % view.projected_targets.size()
    if end in view.danger:
        line += "　敌军射程内"
    return line


static func inspect_unit(game, subject: Dictionary = {}) -> void:
    var u: Dictionary = subject if not subject.is_empty() else game.selected
    var prior: String = game.mode
    var list := [
        {"id":"stats","text":"战斗属性","impact":"力 %d　魔 %d　技 %d　速 %d　幸 %d" % [u.str,u.get("mag",0),u.skl,u.spd,u.luck]},
        {"id":"guard","text":"防御与移动","impact":"防 %d　抗 %d　体格 %d　移动 %d" % [u.def,u.get("res",0),u.get("con",0),u.mov]},
        {"id":"weapon","text":u.weapon,"impact":"威力 %d　命中 %d　重量 %d　射程 %d–%d" % [u.mt,u.hit,u.wt,u.min_range,u.max_range]},
        {"id":"arts","text":"已装特技","impact":skill_names(u,game.campaign.skill_chapter()) if u.has("arts") and u.team==0 else ""},
        {"id":"return","text":"返回战场","impact":"保留本次选人和移动"}]
    var descriptions := {"stats":"力量与魔力影响伤害，技巧影响命中，速度影响追击。",
        "guard":"物理攻击看防御，魔法攻击看魔抗。过重的武器影响攻速。",
        "weapon":"换装不耗行动。攻击预测可比较伤害、命中、暴击与反击。",
        "arts":"第一章后在整备中配置。第二章起可切换主动战技，被动自动生效。"}
    if game.campaign.skill_chapter()<2 or u.team!=0 or not u.has("arts"):
        list.remove_at(3)
    var note := "%s　生命 %d / %d" % [u.role,u.hp,u.max_hp]
    if u.has("durability"):
        note += "　耐久 %d / %d" % [u.durability,u.max_durability]
    if u.team==0 and game.campaign.skill_chapter()>=2 and u.has("arts"):
        var disabled := PackedStringArray()
        var reasons: Array = game.ContextOrders.unavailable(game) if is_same(u,game.selected) else game.Run.Magic.art_actions(u.duplicate(true))
        for entry: Dictionary in reasons:
            if entry.reason!="":
                disabled.append(entry.get("name",entry.get("text","技能"))+" · "+entry.reason)
        if not disabled.is_empty():
            descriptions.arts = "　".join(disabled)
    while true:
        var answer: String = await game.ask(u.name+"   /   角色详情",note,list)
        if answer=="return":
            break
        note = descriptions[answer]
    game.mode = prior
    game.refresh()


static func skill_names(u: Dictionary, chapter: int) -> String:
    if chapter<2:
        return ""
    var names := PackedStringArray()
    for opt: Dictionary in Arts.options(u.duplicate(true),chapter):
        if opt.equipped:
            names.append(("◆" if opt.active else "◇")+opt.name)
    return "　".join(names) if not names.is_empty() else "未装备"
