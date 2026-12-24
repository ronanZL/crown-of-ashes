extends SceneTree

const Careers = preload("res://progression/careers.gd")
const Roster = preload("res://progression/roster.gd")
const Growth = preload("res://progression/growth.gd")
const Trial = preload("res://core/contracts/trial.gd")
var checks := 0
var failures := 0


func _init() -> void:
    _all()
    _eligibility()
    _training()
    _return_trip()
    _migration()
    print("careers: %d checks, %d failures" % [checks, failures])
    quit(int(failures > 0))


func _check(ok: bool, label: String) -> void:
    checks += 1
    if not ok:
        if failures < 10:
            push_error(label)
        failures += 1


func _unit(id: int) -> Dictionary:
    var u := Roster.make(id, Vector2i.ZERO)
    u.level = maxi(10, u.level)
    return u


func _camp() -> Dictionary:
    return {"certificates": {"晋升之证": 4, "转业之证": 30, "王权之证": 1,
        "失落的契约": 1, "龙血结晶": 1}, "toby_fist": true}


func _all() -> void:
    var families := {}
    var visited := {}
    var camp := _camp()
    for id in range(1, 35):
        var u := Roster.make(id, Vector2i.ZERO)
        var before := u.duplicate(true)
        Careers.prepare(u)
        var initial := u.duplicate(true)
        Careers.prepare(u)
        _check(u == initial and u.proficiency.size() == 9, u.name + "初始化")
        for key: String in before:
            _check(before[key] == u[key], u.name + key)
        var info := Careers.details(u)
        families[info.family] = true
        _check(not Careers.rank(u, u.kind).is_empty(), u.name + "初始武器")
        _check(info.rates == Growth.RATES[id], u.name + "成长")
        _check(info.caps.slice(0, 8) == Growth.CAPS[id], u.name + "上限")
        var text: String = Roster.profile(id).proficiency.replace("格斗", "拳")
        for i in text.length() - 1:
            if text[i] in Careers.Weapons.KINDS and text[i + 1] in Careers.Weapons.GRADES:
                var kind: String = Careers.Weapons.KINDS[text[i]]
                _check(Careers.rank(u, kind) == text[i + 1], u.name + "熟练" + kind)
        u.level = maxi(u.level, 10)
        var queue := [u]
        var seen := {u.role: true}
        while not queue.is_empty():
            var source: Dictionary = queue.pop_front()
            visited[source.role] = true
            var saved := source.duplicate(true)
            var choices := Careers.options(source, camp, 8)
            var terminal: bool = source.role in ["主教", "龙族战士", "魔导人偶"] and id in [18, 26, 29]
            _check(source == saved and choices.is_empty() == terminal, u.name + "预览")
            for item: Dictionary in choices:
                var target := source.duplicate(true)
                var bag := camp.duplicate(true)
                var answer := Careers.change(target, bag, 8, item.id)
                _check(answer.ok == item.reason.is_empty(), u.name + item.id + "锁定")
                if not answer.ok:
                    _check(target == source and bag == camp, "失败无副作用")
                    continue
                _check(item.preview == Careers.details(target), u.name + item.id + "预览一致")
                _check(bag.certificates[item.certificate] == camp.certificates[item.certificate] - 1,
                    u.name + item.id + "用证")
                _check(not Careers.rank(target, target.kind).is_empty(), u.name + item.id + "武器可用")
                _check(target.hp <= source.hp and target.level == source.level, u.name + "不回血")
                if not seen.has(item.id):
                    seen[item.id] = true
                    queue.append(target)
    _check(families.size() == 5, "五系")
    for root: String in Careers.Data.BRANCHES:
        _check(visited.has(root), "基础 " + root)
        for target: String in Careers.Data.BRANCHES[root]:
            _check(visited.has(target), "晋升 " + target)


func _denied(u: Dictionary, camp: Dictionary, chapter: int, role: String) -> void:
    var before := u.duplicate(true)
    var bag := camp.duplicate(true)
    var result := Careers.change(u, camp, chapter, role)
    _check(not result.ok and not result.message.is_empty() and u == before and camp == bag, "拒绝" + role)


func _eligibility() -> void:
    var camp := _camp()
    var u := _unit(3)
    _denied(u, camp, 7, "圣骑士")
    _denied(u, {}, 8, "圣骑士")
    _denied(u, camp, 8, "狮鹫骑士")
    _denied(_unit(6), camp, 8, "飞马骑士")
    _denied(_unit(6), camp, 8, "破誓者")
    _denied(_unit(29), camp, 8, "勇者")
    _denied(_unit(2), camp, 8, "骑士")
    _denied({"id": 41, "team": 0}, camp, 8, "勇者")
    u.level = 9
    _denied(u, camp, 8, "圣骑士")
    _check(Careers.change(u, camp, 8, "飞马骑士").ok and u.flying and not u.mounted, "低级横转")
    camp.in_battle = true
    _denied(u, camp, 8, "骑士")
    camp.in_battle = false
    var common := {"certificates": {"晋升之证": 1, "转业之证": 2}}
    _denied(_unit(1), common, 8, "誓约领主")
    _denied(_unit(1), common, 8, "破誓者")
    _denied(_unit(26), common, 8, "龙族战士")
    _denied(_unit(12), common, 8, "格斗士")
    var prince := _unit(1)
    _check(Careers.change(prince, camp, 8, "誓约领主").ok, "王权之证")
    _denied(prince, common, 8, "破誓者")
    _check(Careers.change(prince, camp, 8, "破誓者").ok and camp.certificates["失落的契约"] == 0,
        "契约路线")
    _check(Careers.change(prince, camp, 8, "自由统帅").ok
        and Careers.change(prince, camp, 8, "破誓者").ok, "资格永久保留")


func _training() -> void:
    var u := _unit(3)
    var camp := _camp()
    var thresholds := [0, 30, 80, 150, 250, 400, 600]
    var previous := 0
    for i in thresholds.size():
        Careers.train(u, "sword", thresholds[i] - previous)
        previous = thresholds[i]
        _check(Careers.rank(u, "sword") == ["E", "D", "C", "B", "A", "A", "A"][i], "基础上限")
    _check(Careers.details(u).mastery == "大师", "职业大师")
    Careers.train(u, "lance", 700)
    var copy := u.duplicate(true)
    Careers.train(u, "bow", 10)
    Careers.train(u, "sword", -1)
    _check(copy == u, "不合格训练")
    _check(Careers.change(u, camp, 8, "圣骑士").ok and Careers.rank(u, "sword") == "SS"
        and Careers.rank(u, "lance") == "S" and u.proficiency.lance == 600, "唯一 SS")
    _check(Careers.details(u).mastery == "未入门" and u.mastery["骑士"] == 150, "职业独立")
    var next: Dictionary = Growth.carry([u], [Roster.make(3, Vector2i.ONE)])[0]
    _check(Careers.rank(next, "sword") == "SS" and Careers.rank(next, "lance") == "S"
        and next.mastery == u.mastery and next.proficiency == u.proficiency, "跨关专精")
    var mage := _unit(7)
    Careers.train(mage, "magic", 30)
    _check(Careers.change(mage, camp, 8, "暗术师").ok, "转暗")
    Careers.train(mage, "magic", 80)
    _check(Careers.change(mage, camp, 8, "神官").ok, "转光")
    Careers.train(mage, "magic", 150)
    Careers.train(mage, "staff", 5)
    _check(mage.proficiency.reason == 30 and mage.proficiency.dark == 80
        and mage.proficiency.light == 150 and mage.proficiency.staff == 5, "法术分系")


func _return_trip() -> void:
    var u := _unit(4)
    u.hp = 7
    u.xp = 99
    u.arts = {"presets": [["甲"]]}
    u.durability = 3
    u.forge = 2
    u.def = Growth.CAPS[4][6]
    var camp := _camp()
    _check(Careers.change(u, camp, 8, "重甲兵").ok and u.armored and u.loan
        and u.career.overflow.def == 3 and u.def == 40, "保留上限溢出")
    u.durability = 4
    var next: Dictionary = Growth.carry([u], [Roster.make(4, Vector2i.ONE)])[0]
    _check(next.career == u.career and next.role == "重甲兵" and next.kind == "lance"
        and next.durability == 4 and next.pos == Vector2i.ONE, "跨关保留")
    _check(Careers.change(next, camp, 8, "战士").ok and next.durability == 3 and next.forge == 2
        and next.def == 40 and next.career.overflow.is_empty(), "恢复装备与属性")
    _check(Careers.change(next, camp, 8, "重甲兵").ok and next.durability == 4, "无免费修理")
    _check(Careers.change(u, camp, 8, "将军").ok and u.career.overflow.def == 5, "晋升")
    _check(u.max_hp == 30 and u.skl == 7, "首次晋升奖励")
    var first := u.duplicate(true)
    for i in 4:
        _check(Careers.change(u, camp, 8, "勇士").ok and Careers.change(u, camp, 8, "将军").ok,
            "反复横转")
        _check(Careers.details(u) == Careers.details(first) and u.hp == 7 and u.xp == 99
            and u.arts == first.arts and u.level == 10, "不重复获益")
    _denied(u, camp, 8, "战士")
    var capped := _unit(4)
    _check(Careers.change(capped, camp, 8, "佣兵").ok and capped.hp == 24
        and Careers.change(capped, camp, 8, "战士").ok and capped.hp == 24
        and capped.max_hp == 25, "降血上限截断后不回血")
    var foe := {"team": 1, "level": 10}
    _check(Growth.award(u, foe, 1, false, 10, 11).levels == 1 and u.career.overflow.def == 5,
        "晋升后成长")


func _migration() -> void:
    var old: Dictionary = Trial.roster()[2]
    old.proficiency = {"sword": 178}
    old.mastery = {"骑士": 44}
    old.hp = 1
    Growth.prepare([old])
    _check(old.hp == 1 and old.mastery["骑士"] == 44 and Careers.rank(old, "sword") == "B"
        and Careers.rank(old, "lance") == "D", "旧档补全")
    var loaded: Dictionary = bytes_to_var(var_to_bytes(old))
    Careers.prepare(loaded)
    _check(loaded == old, "纯值往返")
    var eve := {"id": 29, "team": 0, "level": 16, "max_hp": 37}
    Careers.prepare(eve)
    Growth.prepare([eve])
    _check(eve.core_slots == 3 and eve.growth_points[0] == 50, "职业页先读旧档")
    var mage := {"id": 7, "team": 0, "proficiency": {"magic": 95}, "mastery": {"魔法师": "熟练"}}
    Careers.prepare(mage)
    _check(mage.proficiency.reason == 95 and Careers.rank(mage, "magic") == "C"
        and Careers.details(mage).mastery == "熟练", "旧档法术与职业熟练")
    var guest := {"id": 21, "temporary": true, "team": 0}
    Careers.prepare(guest)
    _check(not guest.has("career") and Careers.options(guest, _camp(), 8).is_empty(), "临时角色")
