extends RefCounted

const Stories = preload("res://personal/stories.gd")
const Gear = preload("res://personal/relics.gd")
const Battle = preload("res://personal/commands.gd")
const Effects = preload("res://personal/effects.gd")

const REQUIRED := {
    20: {"orders": "运输令", "survivors": "幸存名单", "intervention": "有限干预记录", "elm": "白榆城调查"},
    24: {"capital": "王都责任调查"},
    25: {"capital": "王都责任调查", "aid": "援助批示", "prisoners": "安置俘虏", "spared": "留命"},
}
const VISITORS := [20, 24, 25]


static func _valid(u: Dictionary) -> bool:
    return Stories.ROWS.has(u.get("id")) and not u.get("temporary", false) and u.get("team", 0) == 0


static func _status(u: Dictionary, flags: Dictionary) -> String:
    for key: String in ["dead", "refused", "departed", "resting", "visitor"]:
        if flags.get("%s_%02d" % [key, u.id], false):
            return key
    return "member"


# 调用方传当代成员或显式 visitor_XX。历史片段禁止写入军团记录。
static func sync(u: Dictionary, camp: Dictionary, chapter: int, flags: Dictionary = {}) -> void:
    if not _valid(u) or flags.get("historical", false):
        return
    var key := "%02d" % u.id
    var book: Dictionary = camp.get_or_add("personal", {})
    var records: Dictionary = book.get_or_add("records", {})
    var row: Dictionary = records.get_or_add(key, {})
    var p: Dictionary = u.get_or_add("personal", {})
    var status := _status(u, flags)
    row.status = status
    if p.has("route") and p.route in Battle.ROUTES and u.id == 1:
        book.get_or_add("route", p.route)
    row.done = row.get("done", false) or p.get("done", false)
    row.get_or_add("started", row.done)
    row.get_or_add("choice", p.get("choice", ""))
    if status == "dead":
        if Gear.TABLE.has(u.id) and (p.get("claimed", false) or Gear.equipped(u)):
            book.get_or_add("memorial", {}).get_or_add(key, Gear.title(u.id))
        return
    if status != "member":
        return
    var story: Dictionary = Stories.ROWS[u.id]
    p.done = row.done
    p.choice = row.choice
    if p.done and story.awakening != "—" and u.id != 1:
        p.awakened = true
    if row.get("claimed", false):
        p.claimed = true
    if p.done and not p.get("rewarded", false):
        p.rewarded = true
        p.reward = story.reward
        p.unlocks = Array(story.reward.split("、"))
        if u.id == 4 and not row.get("rewarded", false):
            u.con = mini(25, u.con + 1)
    if u.id == 1:
        var route: String = flags.get("council_route", "")
        if chapter >= 16 and route in ["A", "B", "C", "S"]:
            book.get_or_add("route", route)
        if book.has("route"):
            p.route = book.route
            p.awakened = true
    Gear.sync(u, chapter, camp)
    row.rewarded = p.get("rewarded", false)
    row.claimed = p.get("claimed", false)


static func completed(camp: Dictionary, id: int) -> bool:
    return camp.get("personal", {}).get("records", {}).get("%02d" % id, {}).get("done", false)


static func _lock(u: Dictionary, camp: Dictionary, chapter: int, flags: Dictionary, row: Dictionary) -> String:
    var story: Dictionary = Stories.ROWS[u.id]
    if flags.get("historical", false) or camp.get("in_battle", false):
        return "仅限当代整备"
    match row.status:
        "dead": return "仅可追忆"
        "departed", "refused": return "已离队或拒绝加入"
        "resting": return "正在休养"
        "visitor":
            if u.id not in VISITORS:
                return "尚未加入军团"
    if row.done:
        return "已完成"
    if chapter < story.chapter:
        return "第 %d 章后开放" % story.chapter
    var required: Dictionary = REQUIRED.get(u.id, {})
    for fact: String in required:
        if not flags.get(fact, false):
            return "需完成" + required[fact]
    if u.id == 25 and flags.get("coexist", false):
        if not flags.get("public_trial", false) or not flags.get("published", false):
            return "需拘押公审并公开王都调查"
        if not completed(camp, 24):
            return "先完成「没有墓碑的人」"
    return ""


static func panel(unit: Dictionary, state: Dictionary, chapter: int, flags: Dictionary = {}) -> Dictionary:
    if not _valid(unit) or flags.get("historical", false):
        return {}
    var u := unit.duplicate(true)
    var camp := state.duplicate(true)
    sync(u, camp, chapter, flags)
    var row: Dictionary = camp.personal.records["%02d" % u.id]
    var view: Dictionary = Stories.ROWS[u.id].duplicate(true)
    view.merge(row.duplicate(true), true)
    view.id = u.id
    view.stage = Effects.stage(u)
    view.awakened = u.personal.get("awakened", false)
    view.route = u.personal.get("route", "")
    view.actions = []
    view.letter = row.get("letter", flags.get("dead_02", false))
    if u.id == 3 and view.letter:
        view.scene = "沿着父亲遗信中的巡逻路线，走到最后一班岗"
        view.choices = ["把遗信寄回故乡", "以近卫之名接过最后一班岗"]
    var reason := _lock(u, camp, chapter, flags, row)
    if row.status == "dead" and not row.done:
        view.actions.append({"id": "memory", "name": "追忆并整理公共资料",
            "reason": "已追忆" if row.get("memory", false) else reason_if_battle(camp)})
    elif not row.done:
        if not row.started:
            view.actions.append({"id": "start", "name": view.scene, "reason": reason})
        else:
            for index in 2:
                view.actions.append({"id": "finish%d" % index, "name": view.choices[index], "reason": reason})
    if row.status == "member" and Gear.TABLE.has(u.id):
        view.equipped = Gear.equipped(u)
        view.tier = u.personal.get("tier", 0)
        view.item = Gear.item(u.id, view.tier)
        var found := Gear.locate(u, camp)
        var held: Dictionary = found[0].w if not found.is_empty() else {}
        view.location = found[0].where if not found.is_empty() else ""
        var swap := Gear.replacement(u)
        view.replacement = u.personal.get("spare", {}).get("weapon", "")
        if view.replacement.is_empty() and swap >= 0:
            view.replacement = u.bag[swap].weapon
        for key: String in ["durability", "max_durability"]:
            if held.has(key):
                view.item[key] = held[key]
        if u.id == 1:
            view.seals = ["未竟之愿", "王室血脉", "破碎誓言"].slice(0, view.tier)
        var action := "remove" if view.equipped else ("equip" if not found.is_empty() else "claim")
        var lock := reason_if_battle(camp)
        view.actions.append({"id": action, "name": {"claim": "领取", "equip": "装备", "remove": "卸下"}[action]
            + Gear.title(u.id), "reason": Gear.reason(u, action, camp) if lock.is_empty() else lock})
    return view


static func reason_if_battle(camp: Dictionary) -> String:
    return "战斗中无法整备" if camp.get("in_battle", false) else ""


static func execute(u: Dictionary, camp: Dictionary, chapter: int, flags: Dictionary, action: String) -> Dictionary:
    var view := panel(u, camp, chapter, flags)
    for item: Dictionary in view.get("actions", []):
        if item.id != action:
            continue
        if not item.reason.is_empty():
            return {"ok": false, "message": item.reason}
        sync(u, camp, chapter, flags)
        var row: Dictionary = camp.personal.records["%02d" % u.id]
        var message: String = item.name
        match action:
            "start": row.started = true
            "memory":
                row.memory = true
                camp.personal.get_or_add("archives", {})[u.id] = view.quest
            "finish0", "finish1":
                row.choice = item.name
                if u.id == 3:
                    row.letter = view.letter
                row.done = true
                row.reward = view.reward
                if u.id in [1, 19]:
                    camp.personal.get_or_add("archives", {})[u.id] = view.reward
                if u.id == 16:
                    camp.personal.shop = true
                if u.id == 4:
                    camp.personal.advanced_forge = true
                sync(u, camp, chapter, flags)
                message += "　" + ("入队后领取个人奖励" if row.status == "visitor" else view.reward)
            _:
                Gear.perform(u, action, chapter, camp)
                row.claimed = u.personal.get("claimed", false)
        return {"ok": true, "message": message}
    return {"ok": false, "message": "当前无法执行此项操作"}


# Growth.carry 之后、sync 之前，用同一名成员的旧槽恢复已装备的专武，避免新章模板覆盖。
static func restore_slot(old: Dictionary, fresh: Dictionary) -> void:
    if is_same(old, fresh) or not _valid(old) or old.id != fresh.get("id") or not Gear.TABLE.has(old.id):
        return
    if not Gear.equipped(old) and not Gear.equipped(fresh):
        return
    var before := Gear.slot(old).duplicate(true)
    var after := Gear.slot(fresh)
    for key: String in Gear.FIELDS:
        after.erase(key)
        if before.has(key):
            after[key] = before[key]
    if after.has("wt"):
        after.wt += after.get("gear_bonus", {}).get("wt", 0) - before.get("gear_bonus", {}).get("wt", 0)


# 当代整备、证据更新和表决后调用。只返回首次变为可执行的事项，面板可随时重查。
static func sync_party(members: Dictionary, camp: Dictionary, chapter: int, flags: Dictionary = {}) -> Array:
    var events := []
    if flags.get("historical", false) or camp.get("in_battle", false):
        return events
    var ids := members.keys()
    ids.sort()
    for id: int in ids:
        var u: Dictionary = members[id]
        if not _valid(u):
            continue
        var was_awake: bool = u.get("personal", {}).get("awakened", false)
        sync(u, camp, chapter, flags)
        var row: Dictionary = camp.personal.records["%02d" % id]
        if not was_awake and u.personal.get("awakened", false):
            events.append({"id": id, "type": "awaken", "text": Stories.ROWS[id].skill + " ★"})
        if not row.done and not row.get("announced", false) and _lock(u, camp, chapter, flags, row).is_empty():
            row.announced = true
            events.append({"id": id, "type": "available", "text": Stories.ROWS[id].quest})
    return events


# 仅报告个人任务对其他事件的贡献，不代替审判、信望、存活或关卡判定。
static func milestones(camp: Dictionary) -> Dictionary:
    return {"gareth": completed(camp, 20), "roland": completed(camp, 2),
        "alvin": completed(camp, 24), "cassius": completed(camp, 25),
        "history": completed(camp, 1), "ancient": completed(camp, 19)}
