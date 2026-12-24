extends RefCounted

const Careers = preload("res://progression/careers.gd")
const Desk = preload("res://camp/career_desk.gd")
const Arts = preload("res://skills/arts.gd")
const Goods = preload("res://camp/catalog.gd")
const Skills = preload("res://skills/catalog.gd")
const Bonds = preload("res://skills/bonds.gd")
const Stories = preload("res://personal/stories.gd")
const State = preload("res://personal/state.gd")
const Relics = preload("res://personal/relics.gd")
const STATS := ["生命", "力量", "魔力", "技巧", "速度", "幸运", "防御", "魔防"]
const MODS := {"atk":"攻击","def":"防御","res":"魔防","hit":"命中","avoid":"回避",
    "crit":"暴击","dodge":"必杀回避","heal":"治疗","mastery":"精通"}
# 只摘取名册中可在入队时公开的背景，避免直接显示招募条件和后续分支。
const PUBLIC := {
    1:"蓝发王储，信任父王", 2:"王国近卫和剑术老师", 3:"罗兰之女，王子的青梅竹马",
    4:"边境铁匠之子，为妹妹保卫村庄", 5:"诺德猎人，反对圈占猎场",
    6:"没落贵族，坚守断桥掩护难民", 7:"五次实践落榜的理论天才",
    8:"联邦研究员，为赔偿实验楼损失受雇", 9:"怕幽灵、爱做饭的巨盾兵，牵挂孤儿院",
    10:"追查失踪孩子的圣女候补", 11:"偷圣物时发现秘密运输路线",
    12:"加雷斯救出的少年，梦想成为英雄", 13:"已故副官之女，加雷斯养女",
    14:"拒打假赛的联邦前冠军", 15:"奉命追捕塞西莉亚后决定调查",
    16:"联邦商会继承人，投资复国", 17:"流浪剧团成员", 18:"王妹", 19:"雾民，受王后照顾",
    21:"帝国皇女", 22:"拒毁降城的帝国攻城将军", 23:"与王后通信的联邦议员",
    24:"亲人死于王都陷落，领导复仇军", 25:"元帅", 26:"沉睡后故人皆逝，学习理解人类寿命",
    27:"茶馆剑圣", 28:"被逐医师", 29:"零号记录幸存者", 30:"皇帝与卡西乌斯的老师，拒屠城隐居",
    31:"庆典送信迷航，自责误国", 32:"模仿佣兵练剑的少年", 33:"前副团长，要求按时发军饷",
    34:"因暗魔法被教会学院驱逐"
}

var unit: Dictionary
var career: Dictionary
var member: bool
var pages: Array = [[], [], [], [], []]


func _init(u: Dictionary, allies: Array, camp: Dictionary, reasons: Array) -> void:
    unit = u
    var profile: Dictionary = Careers.Roster.Data.MEMBERS.get(u.get("id"), {})
    member = u.get("team") == 0 and not u.get("temporary", false) and profile.has("name") and profile.name == u.get("name")
    if member and u.has("role") and u.has("level"):
        career = Careers.details(u)
    _equipment()
    _skills(reasons)
    if member:
        _support(allies, camp)
        _record(profile, camp)


func _add(page: int, title: String, detail: String, warn: bool = false) -> void:
    if detail != "":
        pages[page].append([title, detail, warn])


func _weapon(slot: String, w: Dictionary) -> void:
    if not w.has("weapon") or w.weapon == "":
        return
    var info: Array[String] = [w.weapon]
    if w.has("durability"):
        info.append("耐久 %s / %s" % [w.durability, w.get("max_durability", "—")])
    if w.has("min_range"):
        info.append("射程 %s–%s" % [w.min_range, w.get("max_range", w.min_range)])
    _add(1, slot, "　".join(info))
    if not w.has("mt"):
        return
    var armor: int = unit.get("gear_bonus", {}).get("wt", 0)
    var held := is_same(unit, w)
    var weight: int = w.get("wt", 0) - (armor if held else 0)
    _add(1, "武器数值", "威力 %s　命中 %s　暴击 %s　重量 %s" % [
        w.mt, w.get("hit","—"), w.get("crit","—"), weight if w.has("wt") else "—"])
    if not unit.has_all(["spd","con","wt"]) or not w.has("wt"):
        return
    var total := weight + armor
    var penalty := maxi(0, total - unit.con)
    if held:
        _add(1, "总重 %d" % total, "武器 %d　装备 %+d　体格 %d　超重 %d" % [weight,armor,unit.con,penalty])
        _add(1, "基础攻速 %d" % _speed(total), "速度 %d − 超重 %d　通常领先 4 点可追击" % [unit.spd,penalty])
    elif slot == "备用" and unit.has_all(["mt","hit"]) and w.has("hit"):
        _add(1, "较主武器", "威力 %+d　命中 %+d　暴击 %+d　总重 %+d　攻速 %+d" % [
            w.mt-unit.mt, w.hit-unit.hit, w.get("crit",0)-unit.get("crit",0),
            total-unit.wt, _speed(total)-_speed(unit.wt)])
        if member and w.has_all(["kind","required"]):
            var probe := unit.duplicate(true)
            if not probe.has("proficiency"):
                Desk.Gear.qualify(probe)
            _add(1, "换装限制", Desk.Gear.reason(probe,w), true)


func _speed(total: int) -> int:
    return maxi(0,unit.spd-maxi(0,total-unit.con))


func _equipment() -> void:
    _weapon("主武器", unit)
    _weapon("法杖", unit.get("staff", {}))
    var slots := {"armor":"防具", "accessory":"饰品", "mount":"坐骑", "rune":"符文"}
    for slot: String in slots:
        var key: String = unit.get(slot, "")
        var item: Array = Goods.WEAR.get(key, Goods.MOUNTS.get(key, Goods.STOCK.get(key, [])))
        if not item.is_empty():
            _add(1, slots[slot], item[0] + "　" + Goods.summary(key, item.slice(0,3)))
    for item: Dictionary in unit.get("bag", []):
        var key: String = item.get("supply", "")
        if key in Goods.STOCK:
            _add(1, "行囊", Goods.STOCK[key][0] + "　" + Goods.summary(key, Goods.STOCK[key]))
        else:
            _weapon("备用", item)
    for key: String in career.get("weapons", {}):
        var w: Dictionary = career.weapons[key]
        var school: String = Careers.Weapons.KINDS.find_key(key)
        _add(1, "熟练度 · " + school, "%s　累计 %d　职业上限 %s" % [w.rank, w.points, w.cap])


func _skills(reasons: Array) -> void:
    var stage := State.stage(unit) if member else 0
    if stage > 0:
        var story: Dictionary = Stories.ROWS[unit.id]
        _add(2, "个人技", "%s　•　第 %d 阶" % [story.skill, stage])
        for i: int in stage:
            _add(2, "等级 %d" % [5,15,25,35][i], story.stages[i])
    var chapter: int = unit.get("battle", {}).get("chapter", -1)
    if member and unit.has("weapon"):
        var art := Relics.art(unit)
        if not art.is_empty():
            _add(2, "专武战技", "%s　射程 %d–%d　攻击 %+d　命中 %+d　%d 击　耐久 −%d" % [
                art.name,art.min_range,art.max_range,art.attack,art.hit,art.hits,art.durability])
    for key: String in unit.get("arts", {}).get("equipped", []):
        var entry := Skills.entry(key)
        if not entry.is_empty() and Skills.unlocked(key, chapter):
            var active := entry.size() == 5
            var detail: String = entry[1]
            if entry.size() >= 4 and entry[3] != "":
                detail = "需%s　%s" % [Arts.KINDS.get(entry[3],"指定武器"),detail]
            if active and unit.has("kind"):
                detail += "　" + Arts._price(Arts._cost(unit,entry[4]))
            _add(2, ("战技 · " if active else "被动 · ") + entry[0], detail)
    for reason: Variant in reasons:
        if reason is String:
            _add(2, "无法使用", reason, true)
        elif reason is Dictionary and reason.get("reason","") != "":
            _add(2, "无法使用", reason.get("text", reason.get("name","")) + "　" + reason.reason, true)


func _support(allies: Array, camp: Dictionary) -> void:
    var battle: Dictionary = unit.get("battle", {})
    if not unit.has_all(["pos","hp"]) or (not battle.has("bonds") and battle.get("chapter", -1) < 2):
        return
    var peers: Array = []
    for other: Dictionary in allies:
        if other.has_all(["pos","id","hp","name"]) and other.id != unit.id and not other.get("temporary", false):
            peers.append(other)
    var notes: Array[String] = []
    var aura := Bonds.aura(unit, peers, notes)
    var bonuses: Array[String] = []
    for key: String in aura:
        if aura[key] and MODS.has(key):
            bonuses.append("%s +%d" % [MODS[key], aura[key]])
    _add(3, "生效中", "　".join(notes))
    _add(3, "合计加成", "　".join(bonuses))
    if battle.get("chapter",-1) >= 2 and unit.has("arts"):
        var tactics := Bonds.tactics(unit)
        _add(3, "协同策略", "援攻%s　援防%s　剩余协同 %d 次" % [
            "开启" if tactics.assist else "关闭", Bonds.POLICIES.get(tactics.guard,"—"), tactics.remaining])
    var plan := Bonds.defense(unit, peers)
    if plan.has("cover"):
        _add(3, "掩护", plan.cover.name)
    for other: Dictionary in peers:
        var rank := Bonds.rank_of(unit, other)
        var pair: Dictionary = camp.get("relationships", {}).get("pairs", {}).get(Bonds.key(unit.id, other.id), {})
        if not rank and not pair.get("points", 0):
            continue
        var detail := "%s%s　相距 %d 格" % ["默契 " if rank < 0 else "支援 ", Bonds.RANK[absi(rank)], State.distance(unit, other)]
        if pair.has("points"):
            detail += "　羁绊 %d" % pair.points
        if Bonds.priority(unit, other.id):
            detail += "　优先协同"
        for guard: Dictionary in plan.guards:
            if guard.id == other.id:
                detail += "　可援防"
        _add(3, other.name, detail)


func _record(profile: Dictionary, camp: Dictionary) -> void:
    var intro: String = PUBLIC.get(unit.id, "")
    if intro in profile.bio:
        _add(4, "人物小传", intro)
    var joined: int = camp.get("relationships", {}).get("joined", {}).get(str(unit.id), unit.get("joined_chapter", -1))
    if joined >= 0 and joined < 100:
        _add(4, "入队", "序章" if joined == 0 else "第 %d 章" % joined)
    var row: Dictionary = camp.get("personal", {}).get("records", {}).get("%02d" % unit.id, {})
    var personal: Dictionary = unit.get("personal", {})
    var done: bool = row.get("done", personal.get("done", false))
    if done or row.get("started", false):
        _add(4, "个人任务", Stories.ROWS[unit.id].quest + ("　已完成" if done else "　进行中"))
        if done:
            _add(4, "抉择", row.get("choice", personal.get("choice", "")))
            _add(4, "所得", personal.get("reward", ""))
    if career.is_empty():
        return
    _add(4, "职业履历", "初始 %s　•　现任 %s　%s（%d 点）" % [profile.role, unit.role, career.mastery, career.mastery_points])
    _add(4, "等级记录", "初始 %d　•　当前 %d" % [profile.base[0], unit.level])
    var history: Array = unit.get("level_history", [])
    if not history.is_empty():
        var latest: Dictionary = history.back()
        _add(4, "升级记录", "共 %d 次　最近升至 %d 级　%s" % [history.size(),latest.level,latest.role])
    var changes: Array[String] = []
    for i: int in STATS.size():
        var key: String = Careers.ATTRIBUTES[i]
        if unit.has(key):
            var delta: int = unit[key] - unit.get("gear_bonus", {}).get(key, 0) - profile.base[i+1]
            if delta:
                changes.append("%s %+d" % [STATS[i], delta])
    _add(4, "较初始值", "　".join(changes) + "（扣除装备，含转职等变化）" if changes else "扣除装备后无变化")
    for role: String in unit.get("mastery", {}):
        if role != unit.role and unit.mastery[role]:
            _add(4, "历任职业", "%s　精通点数 %d" % [role, unit.mastery[role]])


func chapter_record(initial: Array) -> void:
    if not member or not unit.has_all(["level","xp"]):
        return
    for start: Dictionary in initial:
        if start.get("id") != unit.id or start.get("team") != unit.team or not start.has_all(["level","xp"]):
            continue
        _add(4, "本章进度", "等级 %d　经验 %d　→　等级 %d　经验 %d" % [
            start.level,start.xp,unit.level,unit.xp])
        return


func history_rows() -> Array:
    var rows := []
    var history: Array = unit.get("level_history", [])
    for i: int in range(history.size()-1,-1,-1):
        var step: Dictionary = history[i]
        var gains := PackedStringArray()
        for j: int in STATS.size():
            var key: String = Careers.ATTRIBUTES[j]
            if step.changes.has(key):
                var old: int = step.before[j]
                gains.append("%s %d→%d" % [STATS[j],old,old+step.changes[key]])
        rows.append(["等级 %d → %d" % [step.level-1,step.level],
            step.role + "　" + ("　".join(gains) if gains.size() else "本级无属性增长"),false])
    if rows.is_empty():
        rows.append(["逐级记录","暂无记录，旧档从下次升级开始记录。",false])
    return rows


func routes(camp: Dictionary) -> Array:
    var rows := []
    var context := {"inventory":camp.get("inventory",{}), "toby_fist":camp.get("toby_fist",false)}
    var chapter: int = unit.get("battle",{}).get("chapter",0)
    if not camp.has("inventory") and camp.has("certificates"):
        for cert: String in Desk.ITEMS:
            context.inventory[Desk.ITEMS[cert]] = camp.certificates.get(cert,0)
    for option: Dictionary in Desk.options(unit,context,chapter):
        var changes := PackedStringArray()
        for i: int in Careers.ATTRIBUTES.size():
            var diff: int = option.preview.attributes[i] - career.attributes[i]
            if diff:
                changes.append("%s%+d" % [Careers.LABELS[i],diff])
        rows.append([option.name,"%s ×1（持有 %d）　%s" % [option.certificate,option.count,
            option.reason if option.reason else "整备时可转职"],false])
        var action := "晋升 · 等级 10" if not career.advanced and option.preview.advanced else "同阶横转"
        rows.append([action,option.preview.weapon + "　" + (" ".join(changes) if changes.size() else "属性不变"),false])
        if option.returned.size():
            rows.append(["退回仓库","、".join(option.returned),true])
    return rows
