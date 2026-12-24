extends SceneTree

const Growth = preload("res://progression/growth.gd")
const Trial = preload("res://core/contracts/trial.gd")
var checks: int = 0
var failures: int = 0


func _init() -> void:
    _tables()
    _prepare()
    _experience()
    _replay()
    _caps()
    _carry()
    print("growth: %d checks, %d failures" % [checks, failures])
    quit(int(failures > 0))


func _check(ok: bool, label: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error(label)


func _unit(id: int = 1) -> Dictionary:
    var u: Dictionary = {"id": id, "team": 0}
    Growth.prepare([u])
    return u


func _rows(file: String, first: String) -> Array:
    var path: String = ProjectSettings.globalize_path("res://").path_join("../docs/" + file)
    var rows: Array = []
    for line: String in FileAccess.get_file_as_string(path).split("\n"):
        if line.begins_with("| " + first + " |"):
            rows.append(line.split(" | "))
    return rows


func _tables() -> void:
    var trial: Array = Trial.roster()
    var names := ["艾德里安", "罗兰", "艾琳娜", "布鲁诺", "莉娅"]
    var roles := ["王族剑士", "圣骑士", "骑士", "战士", "猎人"]
    for id in range(1, 6):
        var stats: Array = _rows("stats.md", "%02d" % id)
        var roster: Array = _rows("roster.md", "%02d" % id)
        var role: Array = _rows("stats.md", roles[id - 1])
        _check(stats.size() == 2 and roster.size() == 1 and role.size() == 1, "表行 %d" % id)
        if stats.size() != 2 or roster.size() != 1 or role.size() != 1:
            continue
        var u: Dictionary = _unit(id)
        _check(roster[0][1] == names[id - 1] and roster[0][4] == roles[id - 1], "名册")
        _check(stats[0][1] == roster[0][1] and stats[1][1] == roster[0][1], "跨表姓名")
        var fields: Array = ["level"] + Growth.STATS + ["con", "mov"]
        for i in fields.size():
            _check(u[fields[i]] == int(stats[0][i + 2]), "初值 %d %s" % [id, fields[i]])
        for i in Growth.STATS.size():
            var rate: int = int(stats[1][i + 2]) + int(role[0][i + 1])
            _check(Growth.RATES[id][i] == rate, "成长 %d %s" % [id, Growth.STATS[i]])
        if id <= 3:
            var actual: Dictionary = trial[id - 1]
            _check(actual.name == roster[0][1] and actual.role == roster[0][4], "试炼名册")
            for key: String in fields:
                if actual.has(key):
                    _check(actual[key] == u[key], "试炼初值 " + key)


func _prepare() -> void:
    var army: Array = Trial.roster()
    _check(Growth.prepare(army) == 6, "三人均级向下取整")
    _check(army[3].rank == "normal" and army[3].xp == 0 and army[3].level == 1, "敌军默认值")
    army[0].merge({"hp": 1, "mag": 7, "res": 9, "xp": 98, "level": 3}, true)
    army[1].hp = 0
    var saved: Array = army.duplicate(true)
    _check(Growth.prepare(army) == 2 and army == saved, "跳过撤退者且不重写已有值")
    _check(Growth.prepare([]) == 0 and Growth.prepare([army[3]]) == 0, "无人可出战")
    var many: Array = []
    for level in [8, 3, 7, 4, 10, 2, 9, 6, 1, 5]:
        many.append({"team": 0, "id": 1, "level": level})
    _check(Growth.prepare(many) == 6 and many[0].level == 8, "最高八人，不重排")


func _experience() -> void:
    var u: Dictionary = _unit()
    u.level = 12
    var foe: Dictionary = {"team": 1, "level": 15}
    _check(Growth.award(u, foe, 7, true, 17, 1).gain == 52, "Q274")
    var saved: Dictionary = u.duplicate(true)
    for damage in [-1, 0]:
        _check(Growth.award(u, foe, damage, true, 17, 1).gain == 0 and u == saved, "无效伤害")
    _check(Growth.award(foe, u, 1, true, 17, 1).gain == 0 and foe.size() == 2, "敌军不成长")
    _check(Growth.award(u, _unit(2), 1, true, 17, 1).gain == 0 and u == saved, "同阵营")
    var gains := [3, 9, 9, 18, 18, 24, 24, 30, 36, 36, 45, 45, 52, 52, 60]
    var diffs := [-8, -7, -5, -4, -3, -2, -1, 0, 1, 2, 3, 4, 5, 7, 8]
    for i in diffs.size():
        foe.level = 12 + diffs[i]
        _check(Growth.award(u.duplicate(), foe, 1, true, 0, 1).gain == gains[i], "等级差")
    foe.level = 12
    foe.rank = "elite"
    for lag in [4, 5, 9, 10, 14, 15]:
        var expected: int = 40 + 10 * floori(lag / 5.0)
        _check(Growth.award(u.duplicate(), foe, 1, true, 12 + lag, 1).gain == expected, "追赶")
    _check(Growth.award(u, foe, 99, false, 0, 1).gain == 10, "有效伤害只计一次")


func _replay() -> void:
    var foe := {"team": 1, "level": 40, "rank": "boss"}
    var before: Dictionary = foe.duplicate()
    for id in range(1, 6):
        var u: Dictionary = _unit(id)
        u.xp = 90
        u.hp -= 3
        var snapshot: Dictionary = u.duplicate(true)
        seed(901)
        var expected: int = randi()
        seed(901)
        var result: Dictionary = Growth.award(u, foe, 1, true, 40, 123)
        _check(randi() == expected, "不消耗全局随机流")
        _check(result.gain == 175 and result.levels == 2 and u.xp == 65, "倍率封顶与连升")
        _check(u.hp == u.max_hp - 3 and u.level == snapshot.level + 2, "升级保留伤势")
        for key: String in Growth.PERSONAL:
            if key not in ["level", "xp"]:
                _check(u[key] - snapshot[key] == result.changes.get(key, 0), "变化累计 " + key)
        Growth.award(_unit(6 - id), foe, 2, true, 40, 123)
        var replay: Dictionary = snapshot.duplicate(true)
        _check(Growth.award(replay, foe, 1, true, 40, 123) == result and replay == u, "回溯重放")
        var split: Dictionary = snapshot.duplicate(true)
        Growth.award(split, foe, 1, false, 40, 123)
        Growth.award(split, foe, 1, true, 40, 123)
        for key: String in Growth.STATS:
            _check(split[key] == u[key], "分次升级一致 " + key)
    _check(foe == before, "对手只读")
    var variants: Array = []
    for value in 16:
        var other: Dictionary = _unit()
        var changes: Dictionary = Growth.award(other, foe, 1, true, 40, value).changes
        if not variants.has(changes):
            variants.append(changes)
    _check(variants.size() > 1, "不同战役种子可改变升级结果")


func _caps() -> void:
    var foe := {"team": 1, "level": 40, "rank": "boss"}
    var u: Dictionary = _unit(4)
    u.level = 39
    u.xp = 99
    for i in Growth.STATS.size():
        u[Growth.STATS[i]] = Growth.CAPS[4][i]
    u.mag = 0
    var full: Dictionary = u.duplicate()
    var result: Dictionary = Growth.award(full, foe, 1, true, 40, 1)
    _check(result == {"gain": 1, "levels": 1, "changes": {}}, "满属性和零概率不补点")
    _check(full.level == 40 and full.xp == 0, "满级截断")
    var saved: Dictionary = full.duplicate()
    _check(Growth.award(full, foe, 1, true, 40, 1).gain == 0 and full == saved, "满级不再成长")
    u.res = 37
    for value in 32:
        var copy: Dictionary = u.duplicate()
        result = Growth.award(copy, foe, 1, true, 40, value)
        _check(result.changes == {"res": 1} and copy.res == 38, "仅剩低概率魔防时空升保底")


func _carry() -> void:
    var previous: Array = Trial.roster()
    Growth.prepare(previous)
    previous[0].merge({"max_hp": 24, "hp": 0, "level": 4, "xp": 27, "acted": true,
        "str": 9, "mag": 5, "res": 6, "weapon": "旧剑"}, true)
    previous[3].hp = 0
    previous.reverse()
    var fresh: Array = Trial.roster()
    fresh[0].pos = Vector2i(10, 10)
    fresh[0].flags = {"list": [1]}
    fresh.append(_unit(5))
    var old_copy: Array = previous.duplicate(true)
    var new_copy: Array = fresh.duplicate(true)
    var army: Array = Growth.carry(previous, fresh)
    var u: Dictionary = army[0]
    _check(u.hp == 24 and u.max_hp == 24 and u.xp == 27 and u.level == 4, "撤退后复出")
    _check(u.str == 9 and u.mag == 5 and u.res == 6, "继承个人属性")
    _check(u.pos == fresh[0].pos and not u.acted and u.weapon == "晨誓", "使用新章部署")
    _check(army[3] == fresh[3] and army[-1] == fresh[-1], "敌人与新队员")
    u.flags.list.append(2)
    army[3].hp = 0
    _check(previous == old_copy and fresh == new_copy, "输入与嵌套数据独立")
    fresh[0].hp = 0
    _check(Growth.carry(previous, fresh)[0].hp == 0, "尊重新章禁用状态")
