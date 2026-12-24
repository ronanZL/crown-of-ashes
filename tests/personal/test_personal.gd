extends SceneTree

const Q = preload("res://personal/quests.gd")
const R = preload("res://progression/roster.gd")
const Growth = preload("res://progression/growth.gd")
const B = Q.Battle
const E = Q.Effects
const FULL := {"orders": true, "survivors": true, "intervention": true, "elm": true,
    "capital": true, "aid": true, "prisoners": true, "spared": true, "council_route": "S"}
var checks := 0
var failures := 0


func _init() -> void:
    _tables()
    _stories()
    _sync()
    _routes()
    _stars()
    _passives()
    print("personal: %d checks, %d failures" % [checks, failures])
    quit(int(failures > 0))


func check(ok: bool, label: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        if failures < 15:
            push_error(label)


func unit(id: int, x: int = 0, y: int = 0) -> Dictionary:
    var u := R.make(id, Vector2i(x, y))
    u.level = 35
    return u


func finish(u: Dictionary, camp: Dictionary, flags: Dictionary = FULL) -> void:
    check(Q.execute(u, camp, 16, flags, "start").ok, u.name + "开始")
    check(Q.execute(u, camp, 16, flags, "finish1").ok, u.name + "结案")


func _tables() -> void:
    for file: String in ["personal", "personal-skills"]:
        var path := ProjectSettings.globalize_path("res://").path_join("../docs/" + file + ".md")
        var count := 0
        for line: String in FileAccess.get_file_as_string(path).split("\n"):
            if not line.begins_with("| ") or not line.substr(2, 2).is_valid_int():
                continue
            var cells := line.strip_edges().trim_prefix("| ").trim_suffix(" |").split(" | ")
            var row: Dictionary = Q.Stories.ROWS[int(cells[0])]
            count += 1
            var expected: Array = [row.name, row.quest, row.reward, row.awakening, row.gear] if file == "personal" else (
                [row.name, row.skill] + row.stages)
            check(expected == Array(cells.slice(1)), row.name + file)
        check(count == 34, file)
    var equipped := 0
    var awakened := 0
    for id in range(1, 35):
        var u := unit(id)
        var camp := {}
        var original := u.duplicate(true)
        var first := Q.panel(u, camp, 0)
        check(not first.actions[0].reason.is_empty(), "章节锁")
        check(not Q.execute(u, camp, 0, {}, "start").ok and camp.is_empty() and u == original, "只读失败")
        finish(u, camp)
        var completed: Dictionary = u.duplicate(true)
        Q.sync(u, camp, 16, FULL)
        check(u == completed and not Q.execute(u, camp, 16, FULL, "finish1").ok, "结案幂等")
        check(u.personal.reward == first.reward and Q.completed(camp, id), u.name + "奖励")
        awakened += int(u.personal.get("awakened", false))
        for level in [1, 4, 5, 14, 15, 24, 25, 34, 35, 40]:
            u.level = level
            var foe := unit(6, 1)
            foe.team = 1
            var copy := u.duplicate(true)
            var mods := E.modifiers(u, foe, [u, foe], {"active": true, "element": "fire", "advanced": true})
            check(u == copy and mods.has("attack") and E.stage(u) == int(level >= 5) +
                int(level >= 15) + int(level >= 25) + int(level >= 35), "等级与预览")
        if first.gear == "—":
            check(not Q.Gear.TABLE.has(id), "无专武")
            continue
        equipped += 1
        if id > 3:
            check(Q.execute(u, camp, 16, FULL, "claim").ok, u.name + "领取")
            check(Q.execute(u, camp, 16, FULL, "equip").ok, u.name + "装备")
        var slot := Q.Gear.slot(u)
        check(Q.Gear.equipped(u) and Q.Gear.owner(slot.weapon) == id and not slot.sellable
            and not slot.enchantable and u.personal.tier == 3, u.name + "绑定")
        check(not Q.execute(u, camp, 16, FULL, "claim").ok, "禁止重复领取")
        if id in [14, 16, 20]:
            check(Q.Gear.art(u).reason.is_empty() and not Q.Gear.art(u).follow, "专属战技可用")
        slot.durability = 3
        if id in [14, 16, 20]:
            check(not Q.Gear.art(u).reason.is_empty(), "专属战技检查耐久")
        if id > 3:
            check(Q.execute(u, camp, 16, FULL, "remove").ok and not Q.Gear.equipped(u), "切换普通装备")
            check(Q.execute(u, camp, 16, FULL, "equip").ok and Q.Gear.slot(u).durability == 3, "不刷新耐久")
        var next: Dictionary = Growth.carry([u], [unit(id)])[0]
        Q.restore_slot(u, next)
        Q.sync(next, camp, 17)
        check(Q.Gear.equipped(next) and Q.Gear.slot(next).durability == 3, "跨关装备")
    check(equipped == 12 and awakened == 12, "十二件与十二人")


func _stories() -> void:
    var camp := {}
    var marshal := unit(25)
    var flags := FULL.duplicate()
    flags.merge({"visitor_25": true, "public_trial": true, "published": true, "coexist": true})
    check(not Q.execute(marshal, camp, 13, flags, "start").ok, "和解顺序")
    finish(unit(24), camp)
    finish(marshal, camp, flags)
    check(not marshal.personal.has("awakened") and Q.completed(camp, 25), "访客不发个人奖励")
    var recruit := unit(25)
    Q.sync(recruit, camp, 14)
    check(recruit.personal.awakened, "正式加入补发一次")
    var father := unit(2)
    check(Q.execute(father, camp, 13, {"dead_02": true}, "memory").ok, "公共追忆")
    check(not father.personal.has("awakened") and camp.personal.memorial["02"] == "守誓者", "遗物封存")
    check(Q.panel(unit(3), camp, 13, {"dead_02": true}).scene.contains("遗信"), "遗信版")
    var son := unit(4)
    var con: int = son.con
    finish(son, camp)
    Q.sync(son, camp, 16)
    check(son.con == con + 1, "体格一次")
    var visitor := unit(20)
    check(not Q.execute(visitor, camp, 8, {"visitor_20": true}, "start").ok, "证据不足")
    var old := unit(21)
    Q.sync(old, camp, 3, {"historical": true})
    check(not old.has("personal"), "历史隔离")


func _routes() -> void:
    for route: String in ["A", "B", "C", "S"]:
        var a := unit(1)
        a.level = 1
        var camp := {}
        Q.sync(a, camp, 15, {"council_route": route})
        check(B.command(a, 1).is_empty(), "表决前")
        Q.sync(a, camp, 16, {"council_route": route})
        Q.sync(a, camp, 16, {"council_route": "B"})
        var army := [a, unit(2, 1), unit(3, 2), unit(4, 3), unit(5, 4)]
        B.begin(army, "test")
        B.phase(army, 0, 1)
        a.hp = 8
        a.battle.cleansable = {"poison": 2}
        army[1].acted = true
        var before := army.duplicate(true)
        if route == "S":
            for ids: Array in [[1], [1, 1], [1, 5], [1, 2, 3, 4, 5]]:
                check(not B.use(army, 1, ids).ok and army == before, "共鸣非法选择")
        check(B.use(army, 1, [1, 2, 3, 4]).ok and not a.acted and a.durability == 25, "免费指令")
        B.begin(army, "test")
        check(not B.use(army, 1, [1, 2]).ok, "不能刷新")
        var mods := E.modifiers(a, {}, army)
        match route:
            "A":
                check(a.hp == 11 and mods.def == 3 and mods.res == 3 and not B.read(army[4]).has("command_a"), "军令")
            "B": check(mods.attack == 5 and mods.hit == 10 and mods.def == -3, "命令")
            "C":
                check(mods.free_path and a.battle.cleansable.is_empty() and not B.read(army[1]).has("command_c"), "自由")
                B.end_action(a)
                check(not E.modifiers(a, {}, army).free_path, "再行动不重复")
            "S":
                army[1].pos = Vector2i(9, 7)
                check(B.split(a, army, 40) == {"damage": 28, "shares": {2: 4, 3: 4, 4: 4}}, "释放时位置")
                army[1].hp = 2
                check(B.split(a, army, 44) == {"damage": 35, "shares": {2: 1, 3: 4, 4: 4}}, "余数退回")
        B.phase(army, 1, 2)
        check(not B.read(a).has("command_b") and B.read(a).has("links") == (route == "S"), "敌阶段")
        B.phase(army, 0, 3)
        check(not B.read(a).has("links") and not B.read(a).has("command_a") and not B.use(army, 1).ok, "下轮")
        var replay: Array = bytes_to_var(var_to_bytes(before))
        check(B.use(replay, 1, [1, 2, 3, 4]).ok, "回溯前快照")
        B.begin(army, "next")
        check(B.command(a, 1).reason.is_empty(), "下场重置")


func _stars() -> void:
    var knight := unit(2)
    var ally := unit(5, 1)
    ally.hp = 1
    finish(knight, {})
    var army := [knight, ally]
    check(B.guard(ally, army) == 2 and B.guard(ally, army, true) == 2 and B.guard(ally, army) == 5, "唯一代承")
    check(B.lethal(knight, army, 60, {"guarded": true}, true).damage == knight.hp - 1, "代承留命")
    check(B.lethal(knight, army, 60, {"guarded": true}).damage == 60, "不重复保命")
    var daughter := unit(3)
    finish(daughter, {})
    check(B.lethal(ally, [ally, daughter], 10, {"elena_support": "B"}).damage == 10, "支援不足")
    check(B.lethal(ally, [ally, daughter], 10, {"elena_support": "A"}, true).damage == 0, "相邻保护")
    for id in [10, 13, 16, 18, 19, 20, 21, 25, 26]:
        var u := unit(id)
        finish(u, {})
        u.level = 1
        var target := unit(4, 1)
        var foe := unit(9, 1, 1)
        foe.team = 1
        var boss := unit(6, 0, 1)
        boss.team = 1
        boss.rank = "boss"
        var squad := [u, target, foe, boss]
        B.begin(squad, "special")
        target.battle.cleansable = {"poison": 1}
        if id == 21:
            check(not B.use(squad, id).ok, "须先攻击")
            E.event("attack", u, foe, squad)
        var ctx := {"swap_legal": true, "terrain_legal": true, "cell": Vector2i.ONE}
        check(B.use(squad, id, [4], ctx).ok and not B.use(squad, id, [4], ctx).ok, "觉醒次数")
        match id:
            10: check(target.battle.cleansable.is_empty(), "净化")
            13: check(u.pos == Vector2i.RIGHT and target.pos == Vector2i.ZERO and u.acted, "换位")
            16: check(B.read(u).remote, "仓库")
            18: check(not B.prevent_status(target, false, true) and B.prevent_status(target, true, true)
                and not B.prevent_status(target, true), "免疫")
            19:
                for i in 3:
                    B.phase(squad, 0, i)
                check(not B.read(u).has("terrain"), "地形到期")
            20: check(E.modifiers(u, foe, squad).def == 4, "守势")
            21: check(B.read(u).post_move == 2, "折返")
            25: check(E.modifiers(foe, u, squad).no_counter and not E.modifiers(boss, u, squad).no_counter, "威慑排除首领")
            26: check(E.modifiers(u, foe, squad).breath, "龙化延长")


func _passives() -> void:
    var a := unit(1)
    var b := unit(30, 1)
    b.hp = 1
    var c := unit(12, 2)
    var army := [a, b, c]
    var m := E.modifiers(c, {}, army)
    check(m.attack == 2 and m.def == 2 and m.hit == 10, "同类光环取高")
    check(E.modifiers(a, {}, [a]).hit == 0, "主角不加自身")
    var mage := unit(7)
    for spell: String in ["甲", "甲", "乙", "丙"]:
        E.event("cast", mage, {}, [], {"advanced": true, "spell": spell})
    check(B.read(mage).free_spells == ["甲", "乙"], "高级法术两种")
    var fire := unit(8)
    var ctx := {"ordinary": true, "element": "fire", "spell": "火球"}
    check(E.event("kill", fire, {}, [], ctx).has("refund_spell") and E.event("kill", fire, {}, [], ctx).is_empty(), "火法返还")
    var thief := unit(11)
    check(B.lethal(thief, [thief], 50, {"roll": 0}, true).source == 11, "幸运保命")
    var armor := unit(9)
    for i in 3:
        E.event("defend", armor, {}, [])
    check(E.modifiers(armor, {}, [], {"enemy_phase": true}).res == 3, "受击战斗")
    var dancer := unit(17)
    E.event("inspire", dancer, c, army)
    check(E.modifiers(c, {}, []).mov == 1, "鼓舞首动")
    B.end_action(c)
    E.event("inspire", dancer, c, army)
    check(E.modifiers(c, {}, []).mov == 0, "第二次鼓舞")
    var dragon := unit(26)
    B.begin([dragon], "dragon")
    E.event("transform", dragon, {}, [])
    check(E.modifiers(dragon, {}, []).def == 9, "龙形双防")
    var necro := unit(28)
    for i in 5:
        var dead := {"id": 101 + i, "team": 1, "hp": 0, "pos": Vector2i.ONE}
        E.event("death", necro, dead, [])
        E.event("death", necro, dead, [])
    check(B.read(necro).souls == 5, "灵魂")
    check(E.event("summon", necro, {}, [], {"count": 2, "legal": true, "elite": true}).is_empty(), "召唤上限")
    check(E.event("summon", necro, {}, [], {"count": 1, "legal": true, "elite": true}).summon.turns == 3
        and B.read(necro).souls == 0, "精锐亡灵")
    var sword := unit(32)
    check(E.modifiers(sword, {}, [], {"faster": true}).follow_gap == 3 and not E.modifiers(
        sword, {}, [], {"active_art": true}).has("follow_gap"), "主动技禁追")
    var dark := unit(34)
    dark.hp = 1
    check(E.event("hit", dark, {}, [], {"element": "dark", "active": true, "damage": 20}).drained == 3, "吸血")


func _sync() -> void:
    var camp := {}
    var old: Dictionary = preload("res://core/contracts/trial.gd").roster()[0]
    Growth.prepare([old])
    var members := {1: old}
    check(Q.sync_party(members, camp, 3).is_empty(), "早期锁定")
    check(Q.sync_party(members, camp, 4).size() == 1 and Q.sync_party(members, camp, 4).is_empty(), "开放一次")
    check(old.personal.tier == 1 and old.mt == 8, "晨誓成长")
    check(Q.sync_party(members, camp, 16, FULL).size() == 1 and Q.sync_party(members, camp, 16, FULL).is_empty(),
        "议会只触发一次")
    var state: Dictionary = bytes_to_var(var_to_bytes({"camp": camp, "members": members}))
    check(Q.sync_party(state.members, state.camp, 16, FULL).is_empty() and state.members[1] == old, "序列化幂等")
    var bag := []
    var blade := {}
    var starter := unit(32)
    for key: String in Q.Gear.FIELDS:
        if starter.has(key):
            blade[key] = starter[key]
    bag.append(blade)
    old.durability = 7
    check(Q.Gear.store_with_replacement(old, bag, 0) and bag.is_empty() and old.weapon == "青铜剑", "换下晨誓")
    check(Q.execute(old, camp, 16, FULL, "equip").ok and old.durability == 7, "重新装备")
    var elena := unit(3)
    Q.sync(elena, camp, 6)
    elena.durability = 4
    var careers = preload("res://progression/careers.gd")
    camp.certificates = {"转业之证": 3}
    check(careers.change(elena, camp, 8, "剑士").ok, "转职")
    Q.sync(elena, camp, 8)
    check(elena.loan and not elena.has("personal_owner") and not Q.execute(elena, camp, 8, {}, "claim").ok, "转职保管")
    check(careers.change(elena, camp, 8, "骑士").ok, "转回")
    Q.sync(elena, camp, 8)
    check(elena.personal_owner == 3 and elena.durability == 4 and elena.career.reserve.is_empty(), "转回不复制")
    var lion := unit(20)
    var flags := FULL.duplicate()
    flags.visitor_20 = true
    finish(lion, camp, flags)
    check(Q.milestones(camp).gareth and not Q.execute(lion, camp, 16, flags, "claim").ok, "访客禁领")
    check(Q.execute(lion, camp, 16, FULL, "claim").ok and not Q.execute(unit(20), camp, 16, FULL, "claim").ok,
        "共用领取记录")
    check(Q.Gear.item(14, 3).mt == 11 and Q.Gear.item(20, 3).wt == 14 and Q.Gear.item(16, 3).hit == 90, "专武样例")
    var mage := unit(19)
    var other := unit(9, 2)
    other.hp = 3
    B.phase([mage, other], 0, 1, [19])
    B.phase([mage, other], 0, 1, [19])
    check(other.hp == 8, "阶段幂等")
    var prince := unit(1)
    Q.sync(prince, camp, 16, FULL)
    B.phase([prince, other], 1, 2)
    check(not B.use([prince, other], 1, [1, 9]).ok, "敌阶段禁止")
