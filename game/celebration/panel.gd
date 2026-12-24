extends Control

const Faces = preload("res://assets/portraits/atlas.gd")
const Careers = preload("res://progression/careers.gd")
const Growth = preload("res://progression/growth.gd")
const LABELS := ["生命", "力量", "魔力", "技巧", "速度", "幸运", "防御", "魔防"]
const GOLD := Color("#ffd484")
const BRASS := Color("#98744c")
const PAPER := Color("#fff2d4")
const MUTED := Color("#a3b4c4")
const MINT := Color("#75f3cd")
const INK := Color("#101728")
const LINES := [
    "",
    "这一次，由我来决定剑锋的方向。",
    "收势要稳。再给殿下示范一遍吧。",
    "父亲，下一回可得骑快些了！",
    "嘿，趁热打铁！再来一锤！",
    "听，林子里连风的脚步都清清楚楚。",
    "桥还在我身后。请各位依次过河。",
    "这道题……我终于能做给你们看了！",
    "先记下读数。这回实验楼还好好的。",
    "盾我来扛。今晚给孩子们炖肉！",
    "愿我的手，能接住每一个孩子。",
    "嘘，听见锁簧松开的声音了么？",
    "离英雄还差几步？我跑过去！",
    "枪尖别颤。父亲教的，我都记得。",
    "这一拳，谁出多少钱我也不让。",
    "金羽，向上！云层之上看得更清。",
    "这笔投资，看来还能再加些筹码。",
    "跟上拍子，下一幕轮到我们了。",
    "我也有自己的声音。哥哥，听着。",
    "鹿角拂过雾气，林间又多了一条路。",
    "这副老骨头，还能替他们挡一阵。",
    "赤鳞，落低些。还有人没上来。",
    "破得开城门，也得守得住城里的人。",
    "谈判桌上，又多了一张底牌。",
    "我记得每一个名字。枪也记得。",
    "缰绳在我手里。后果也由我来担。",
    "你们的一天，竟能装下这么多事。",
    "茶还温着。收剑，坐吧。",
    "脉搏平稳。活着的人还需要我。",
    "记录已写入。这一次，我想自己保管。",
    "老狼识路。小伙子们，跟紧了。",
    "风向、地标、信袋。这次不会走错。",
    "这一招没学谁！是我自己琢磨的。",
    "记到账上。发饷那天我会来核对。",
    "学院不肯教的，影子全告诉我了。",
]

var _font := SystemFont.new()
var _before: Dictionary
var _after: Dictionary
var _kind: String
var _changed: Array[int] = []
var _new_weapons: String
var _gain: int
var _elapsed: float
var _fill_time: float
var _finish: float
var _still: bool
var _skipped: bool
var _serial: int = 0


func _init() -> void:
    hide()
    size = Vector2(1280, 720)
    texture_filter = TEXTURE_FILTER_NEAREST
    mouse_filter = MOUSE_FILTER_STOP
    process_mode = PROCESS_MODE_ALWAYS
    _font.font_names = PackedStringArray(["Microsoft YaHei", "微软雅黑", "Noto Sans CJK SC"])


func _ready() -> void:
    set_process_input(false)


func play(before: Dictionary, after: Dictionary, kind: String, fast: bool, reduced: bool) -> void:
    _serial += 1
    var ticket: int = _serial
    _before = before
    _after = after
    _kind = kind
    _still = reduced
    _skipped = false
    _changed.clear()
    for i: int in Growth.STATS.size():
        var key: String = Growth.STATS[i]
        if after[key] != before[key]:
            _changed.append(i)
    _new_weapons = _qualifications() if kind == "career" else ""
    _gain = 100 * (after.level - before.level) + after.xp - before.xp
    var minor: bool = kind == "xp" and after.level == before.level
    _fill_time = clampf(_gain * 0.009, 0.32, 1.4) if kind == "xp" else 0.32
    _finish = _fill_time + (0.0 if minor or kind == "skill" else _changed.size() * 0.13)
    _elapsed = _finish if reduced else 0.0
    var duration: float = _finish + (0.32 if minor else 1.85)
    show()
    set_process_input(true)
    queue_redraw()
    while not _skipped and _elapsed < duration:
        await get_tree().process_frame
        if ticket != _serial:
            return
        _elapsed += get_process_delta_time() * (3.0 if fast else 1.0)
        if not reduced:
            queue_redraw()
    # 保持输入遮罩至下一帧，吞掉同一触摸模拟出的鼠标事件。
    await get_tree().process_frame
    if ticket == _serial:
        set_process_input(false)
        _before = {}
        _after = {}
        hide()


func skip() -> void:
    _skipped = true


func _input(event: InputEvent) -> void:
    if not visible:
        return
    get_viewport().set_input_as_handled()
    if event is InputEventKey or event is InputEventJoypadButton or event is InputEventMouseButton or event is InputEventScreenTouch:
        if event.is_pressed() and not event.is_echo():
            skip()


func _qualifications() -> String:
    var old: Dictionary = Careers.details(_before).weapons
    var current: Dictionary = Careers.details(_after).weapons
    var names := PackedStringArray()
    for key: String in current:
        if not old.has(key):
            names.append("%s %s" % [Careers.Weapons.KINDS.find_key(key), current[key].rank])
    return "、".join(names) if names.size() else "无"


func _xp_total() -> int:
    return _before.xp + floori(_gain * minf(_elapsed / _fill_time, 1.0))


func _box(x: int, y: int, w: int, h: int, color: Color) -> void:
    draw_rect(Rect2(x, y, w, h), color)


func _text(x: int, y: int, width: int, value: String, px: int, color: Color, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER) -> void:
    while px > 14 and _font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > width:
        px -= 1
    draw_string(_font, Vector2(x, y), value, align, width, px, color)


func _star(x: int, y: int, r: int, color: Color) -> void:
    _box(x - r, y - 1, r * 2, 2, color)
    _box(x - 1, y - r, 2, r * 2, color)
    _box(x - 2, y - 2, 4, 4, PAPER)


func _draw() -> void:
    if _after.is_empty():
        return
    _box(0, 0, 1280, 720, Color("#080c1bc9"))
    _box(122, 96, 1048, 548, Color("#060817"))
    _box(116, 86, 1048, 548, BRASS)
    _box(119, 89, 1042, 542, INK)
    draw_rect(Rect2(126, 96, 1028, 528), Color("#554633"), false, 2)
    _portrait()
    var complete: bool = _elapsed >= _finish
    var up: bool = _after.level > _before.level
    var special: bool = _kind == "xp" and up and _changed.size() >= 5 and complete
    var title: String = "等级提升" if up and _elapsed >= _fill_time else "获得经验"
    if _kind == "career":
        title = "转职完成"
    elif _kind == "skill":
        title = "技能习得"
    _text(526, 166, 536, title, 36, GOLD)
    for side: int in [-1, 1]:
        _box(493 if side < 0 else 910, 148, 185, 2, BRASS)
        _star(794 + side * 116, 149, 10, GOLD)
        if special:
            for i: int in 5:
                _star(794 + side * (143 + i * 32), 149, 6 + i, GOLD)
    match _kind:
        "xp": _experience()
        "career": _career()
        "skill": _skill()
    if _kind != "skill":
        _stats()
    _box(484, 518, 620, 2, BRASS)
    if complete:
        _text(486, 574, 616, "「%s」" % LINES[_after.id], 23, PAPER)
    for x: int in [126, 1154]:
        for y: int in [96, 624]:
            _star(x, y, 13, GOLD)
    _text(750, 680, 412, "按键或轻触跳过  ▸", 19, PAPER, HORIZONTAL_ALIGNMENT_RIGHT)


func _portrait() -> void:
    # 以四像素为单位画暮色、残月和两层山脊。
    for i: int in 22:
        _box(144, 114 + i * 16, 308, 16, Color("#182342").lerp(Color("#d37056"), i / 21.0))
    for i: int in 25:
        var half: int = roundi(sqrt(144 - (i - 12) ** 2)) * 4
        _box(224 - half, 150 + i * 4, half * 2, 4, GOLD)
    for i: int in 77:
        var h: int = 4 * (19 + absi(i % 36 - 18) + absi(i % 9 - 4))
        _box(144 + i * 4, 466 - h, 4, h, Color("#533952"))
        h = 4 * (9 + absi((i + 7) % 28 - 14))
        _box(144 + i * 4, 466 - h, 4, h, Color("#24253e"))
    for i: int in 23:
        var rise: int = 0 if _still else int(_elapsed * 24)
        _star(154 + (i * 107) % 288, 448 - (i * 73 + rise) % 320, 2 + i % 5, GOLD)
    var empty: bool = _kind == "xp" and _changed.is_empty()
    var face: Texture2D = Faces.portrait(_after.id, "smile" if _elapsed >= _finish and not empty else "resolve")
    draw_texture_rect(face, Rect2(154, 130, 288, 336), false)
    _box(144, 466, 308, 140, Color("#242e43"))
    _box(144, 466, 308, 3, GOLD)
    _text(146, 525, 304, _after.name, 32, PAPER)
    _text(146, 571, 304, _after.role, 21, GOLD)


func _experience() -> void:
    var total: int = _xp_total()
    var level: int = _before.level + floori(total / 100.0)
    var xp: int = total % 100
    var label: String = "等级  %02d" % level
    if level > _before.level:
        label = "等级  %02d → %02d" % [_before.level, level]
    _text(484, 216, 220, label, 23, PAPER, HORIZONTAL_ALIGNMENT_LEFT)
    _text(699, 216, 190, "经验  +%d" % _gain, 22, MINT)
    var full: bool = level == Growth.MAX_LEVEL
    _text(898, 216, 206, "已满级" if full else "%d / 100" % xp, 21, PAPER, HORIZONTAL_ALIGNMENT_RIGHT)
    _box(484, 231, 620, 16, Color("#334358"))
    var fill: int = 620 if full else roundi(xp * 6.2)
    _box(484, 231, fill, 16, Color("#319f95"))
    _box(484, 231, fill, 5, MINT)
    for i: int in range(1, 20):
        _box(484 + i * 31, 231, 2, 16, INK)
    if not _still and _elapsed < _fill_time:
        _star(484 + fill, 239, 10, GOLD)
    if _elapsed >= _finish and level > _before.level:
        var result: String = "%d 项成长" % _changed.size()
        if _changed.is_empty():
            result = "本次升级没有属性增长"
        elif _changed.size() >= 5:
            result = "势如破竹   ·   " + result
        if _after.get("level_history", []).size() > _before.get("level_history", []).size():
            result += "　·　档案「履历」可逐级回溯"
        _text(484, 500, 620, result, 21, GOLD)


func _career() -> void:
    _text(484, 219, 620, "%s    →    %s" % [_before.role, _after.role], 27, PAPER)
    _text(484, 254, 620, "移动  %d → %d      武器  %s → %s" % [_before.mov, _after.mov, _before.weapon, _after.weapon], 19, MUTED)
    _text(484, 500, 620, "新增武器资格     " + _new_weapons, 21, GOLD)


func _stats() -> void:
    for i: int in Growth.STATS.size():
        var key: String = Growth.STATS[i]
        var order: int = _changed.find(i)
        var age: float = _elapsed - _fill_time - order * 0.13
        var active: bool = order >= 0 and age >= 0
        var x: int = 484 + (i >> 2) * 318
        var y: int = 269 + (i % 4) * 49
        var delta: int = _after[key] - _before[key] if active else 0
        var accent: Color = MINT if delta > 0 else Color("#ff9980")
        _box(x, y, 302, 42, Color("#1d3942") if active else Color("#1c2639"))
        _box(x, y, 4, 42, accent if active else Color("#38455e"))
        _text(x + 12, y + 29, 58, LABELS[i], 20, PAPER)
        _text(x + 75, y + 29, 46, str(_before[key]), 21, MUTED)
        _text(x + 126, y + 29, 30, "→", 19, BRASS)
        _text(x + 161, y + 29, 50, str(_before[key] + delta), 22, PAPER)
        if active:
            _text(x + 221, y + 29, 65, "%+d" % delta, 22, accent)
            if not _still and age < 0.26:
                _star(x + 284, y + 19 - int(age * 90), 9, GOLD)


func _skill() -> void:
    # 展开的书页和悬于书脊的星芒。
    var open: bool = _elapsed >= _fill_time
    for side: int in [-1, 1]:
        for i: int in 18:
            var x: int = 794 + side * (i * 5 + 3) - 2
            var y: int = 310 - mini(i, 8) * 3 + maxi(i - 12, 0) * 2
            _box(x, y, 5, 77, BRASS)
            _box(x, y, 5, 66, GOLD if open else MUTED)
            _box(x, y, 5, 5, PAPER)
            if i > 3 and i < 15:
                for j: int in 3:
                    _box(x, y + 20 + j * 12, 5, 4, BRASS)
        if open:
            for i: int in 4:
                _star(794 + side * (48 + i * 33), 235 + i * 34, 6 + i, GOLD)
    _star(794, 246, 29 if open else 9, GOLD)
    if open:
        _text(484, 462, 620, _after.learned_name, 38, MINT)
