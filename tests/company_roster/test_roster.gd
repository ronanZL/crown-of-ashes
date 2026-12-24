extends SceneTree

const Roster = preload("res://progression/roster.gd")
const Growth = preload("res://progression/growth.gd")
const Trial = preload("res://core/contracts/trial.gd")
const Chapters = preload("res://content/chapters.gd")
const BOSS := {"team": 1, "level": 40, "rank": "boss"}
var checks := 0
var failures := 0


func _init() -> void:
    for id in [-1, 0, 35, 41, 101]:
        _check(Roster.make(id, Vector2i.ZERO).is_empty() and Roster.profile(id).is_empty(), "越界")
    var stats := _read("stats")
    var names := _read("roster")
    for id in range(1, 35):
        var key := "%02d" % id
        _verify(id, names[key][0], stats[key][0], stats[key][1], stats)
        _level(id)
    _legacy()
    _special()
    _carry()
    print("company_roster: %d checks, %d failures" % [checks, failures])
    quit(int(failures > 0))


func _check(ok: bool, label: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error(label)


func _read(doc: String) -> Dictionary:
    var path := ProjectSettings.globalize_path("res://").path_join("../docs/%s.md" % doc)
    var rows := {}
    for line: String in FileAccess.get_file_as_string(path).split("\n"):
        if line.begins_with("| "):
            var row := line.strip_edges().trim_prefix("| ").trim_suffix(" |").split(" | ")
            rows.get_or_add(row[0], []).append(row)
    return rows


func _verify(id: int, meta: PackedStringArray, base: PackedStringArray,
        personal: PackedStringArray, stats: Dictionary) -> void:
    var p := Roster.profile(id)
    var u := Roster.make(id, Vector2i(9, 3))
    var label: String = meta[1]
    _check([p.name, p.identity, p.join, p.role, p.proficiency, p.paths, p.bio] ==
        Array(meta.slice(1)), label + "档案")
    _check(u.id == id and u.name == label and u.role == meta[4] and base[1] == label
        and personal[1] == label and u.pos == Vector2i(9, 3), label + "跨表")
    _check(u.hp == u.max_hp and not u.acted and u.team == 0 and u.xp == 0
        and u.rank == "normal" and u.durability is int and u.max_durability is int
        and u.durability == u.max_durability and u.durability > 0, label + "初始状态")
    if id >= 6:
        _check(u.sprite == "hero_%02d" % id, label + "精灵")
    _check(u.flying == (id in [15, 21, 25, 31]) and not (u.flying and u.mounted), label + "飞行")
    _check(u.kind in ["sword", "lance", "axe", "bow", "fist", "magic", "dragon"]
        and u.magic == (u.kind == "magic") and u.mt > 0 and u.min_range <= u.max_range, label + "武器")
    if "杖" in meta[5]:
        _check(u.staff.kind == "staff" and u.magic and u.max_range == 2, label + "备用魔弹")
        u.staff.durability = 0
        _check(Roster.make(id, u.pos).staff.durability > 0, label + "独立耐久")
    var fields := ["level", "max_hp", "str", "mag", "skl", "spd", "luck", "def", "res", "con", "mov"]
    for i in fields.size():
        _check(u[fields[i]] == int(base[i + 2]), label + fields[i])
    var short := ["HP", "力", "魔", "技", "速", "运", "防", "抗"]
    for i in 8:
        var cap: int = 80 if i == 0 else 40
        for token: String in base[-1].split(" "):
            if token.begins_with(short[i]):
                cap += int(token.trim_prefix(short[i]))
        _check(Growth.CAPS[id][i] == cap, label + "上限" + short[i])
        var rate := int(personal[i + 2])
        _check(p.personal[i] == rate, label + "个人" + short[i])
        if stats.has(u.role):
            rate += int(stats[u.role][0][i + 1])
        if id == 12 and i in [0, 1, 3, 4]:
            rate += 5
        _check(Growth.RATES[id][i] == rate, label + "综合" + short[i])
    _check(p.reference_total == int(personal[-1]), label + "综合参考")
    p.personal.clear()
    _check(Roster.profile(id).personal.size() == 8, label + "档案独立")


func _legacy() -> void:
    var units := Trial.roster().slice(0, 3)
    for site: Vector2i in [Chapters.Maps.FORGE, Chapters.Maps.HUT]:
        var army: Array = Chapters.chapter(1).army
        army[0].pos = site
        units.append(Chapters.after_action(1, army[0], army, {}).recruit)
    for old: Dictionary in units:
        var unit := Roster.make(old.id, old.pos)
        for key: String in old:
            if key != "acted":
                _check(unit[key] == old[key], old.name + key)
        Growth.prepare([old])
        _check(old.durability == unit.durability and old.level == unit.level, "旧档补全")


func _level(id: int) -> void:
    var u := Roster.make(id, Vector2i.ZERO)
    u.xp = 99
    var copy := u.duplicate(true)
    var result := Growth.award(u, BOSS, 1, true, 40, 153)
    _check(result.levels > 0 and Growth.award(copy, BOSS, 1, true, 40, 153) == result
        and u == copy, u.name + "重放")
    u.level = 39
    u.xp = 99
    for i in 8:
        u[Growth.STATS[i]] = Growth.CAPS[id][i]
    _check(Growth.award(u, BOSS, 1, true, 40, 13).changes.is_empty()
        and u.level == 40 and u.xp == 0, u.name + "封顶")
    _check(Growth.award(u, BOSS, 1, true, 40, 13).gain == 0, u.name + "满级")


func _special() -> void:
    for level in [5, 14, 15, 24, 25, 34, 35]:
        _check(Roster.rates_for(12, level, "战士") == [90, 65, 0, 60, 60,
            40 + 5 * int(level >= 25), 45 + 5 * int(level >= 15),
            15 + 5 * int(level >= 35)], "托比等级门槛")
    _check(Roster.rates_for(12, 15, "勇士") == [90, 70, 0, 65, 65, 40, 50, 15], "高阶职业")
    var eve := Roster.make(29, Vector2i.ZERO)
    var initial := eve.duplicate(true)
    for level in range(2, 41):
        eve.xp = 90
        Growth.award(eve, {"team": 1, "level": level - 1}, 1, false, 0, level)
        _check(eve.core_slots == 1 + int(level >= 5) + int(level >= 15) +
            int(level >= 25) + int(level >= 35), "核心槽")
        for i in 8:
            var k: String = Growth.STATS[i]
            var points: int = [70, 40, 40, 45, 35, 0, 50, 30][i] * (level - 1)
            _check(eve[k] == initial[k] + floori(points / 100.0)
                and eve.growth_points[i] == points % 100, "伊芙固定成长" + k)
    var legacy := {"id": 29, "team": 0, "level": 16, "max_hp": 37, "hp": 8}
    var resumed: Dictionary = Growth.carry([legacy], [initial])[0]
    _check(resumed.core_slots == 3 and resumed.growth_points == [50, 0, 0, 75, 25, 0, 50, 50]
        and resumed.max_hp == 37 and not legacy.has("growth_points"), "旧档恢复累加器")
    resumed.xp = 90
    Growth.award(resumed, {"team": 1, "level": 16}, 1, false, 0, 999)
    _check(resumed.max_hp == 38 and resumed.growth_points[0] == 20, "跨章继续累计")
    var high := Roster.make(27, Vector2i.ZERO)
    for i in 8:
        high[Growth.STATS[i]] = Growth.CAPS[27][i]
    high.res -= 1
    high.xp = 99
    _check(Growth.award(high, BOSS, 1, false, 0, 123).changes == {"res": 1}, "剑圣空升保底")


func _carry() -> void:
    var old := Roster.make(31, Vector2i.ZERO)
    old.merge({"level": 12, "xp": 55, "durability": 0, "max_durability": 30,
        "forge": 2, "mt": 9, "hp": 0, "acted": true, "battle": {"actions": 2, "buff": 5},
        "arts": {"presets": [["a"]]}, "personal_progress": {"stage": 2}}, true)
    var fresh := Roster.make(31, Vector2i.ONE)
    fresh.rank = "elite"
    var u: Dictionary = Growth.carry([old], [fresh])[0]
    _check(u.pos == fresh.pos and u.rank == "elite" and u.hp == u.max_hp
        and u.level == 12 and u.xp == 55 and u.personal_progress.stage == 2, "新章与永久进度")
    _check(u.durability == 0 and u.max_durability == 30 and u.mt == 9 and u.forge == 2, "锻造")
    u.arts.presets[0].append("b")
    _check(old.arts.presets == [["a"]] and not fresh.has("arts"), "预设独立")
    var clone: Dictionary = Growth.carry([old], [old])[0]
    _check(not clone.acted and not clone.has("battle") and clone.hp == 0, "清空行动并尊重禁用")
    for id in [21, 41, 99, 101]:
        var guest := {"id": id, "team": 0, "hp": 10, "temporary": id == 21}
        _check(Growth.prepare([guest]) == 0 and Growth.award(guest, BOSS, 1, true, 40, 1).gain == 0,
            "临时角色")
