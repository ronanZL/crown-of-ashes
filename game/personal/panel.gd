extends Control

const Prompts = preload("res://ui/prompts.gd")

signal closed()

const Q = preload("res://personal/quests.gd")
const Dialogue = preload("res://personal/dialogue.gd")
const Dusk = preload("res://ui/dusk.gd")
const GOLD := Color("f2c678")
const IVORY := Color("fff1d3")
const BLUE := Color("7edfff")
const MUTED := Color("b7c7da")
const DIM := Color("899cb5")
const EDGE := Color("876946")
const LINE := Color("304660")
const INK := Color("101b2b")
const RED := Color("ffae95")
const LEVELS := [5, 15, 25, 35]
const STATUS := {"dead": "追忆", "departed": "暂离", "resting": "休养", "refused": "未入队", "visitor": "访客"}
const KEYS := {KEY_UP: -1, KEY_LEFT: -1, KEY_W: -1, KEY_A: -1,
    KEY_DOWN: 1, KEY_RIGHT: 1, KEY_S: 1, KEY_D: 1, KEY_TAB: 1,
    KEY_ENTER: 2, KEY_KP_ENTER: 2, KEY_SPACE: 2, KEY_ESCAPE: 3}
const PAD := {JOY_BUTTON_DPAD_UP: -1, JOY_BUTTON_DPAD_LEFT: -1,
    JOY_BUTTON_DPAD_DOWN: 1, JOY_BUTTON_DPAD_RIGHT: 1, JOY_BUTTON_A: 2, JOY_BUTTON_B: 3}

var _unit: Dictionary
var _camp: Dictionary
var _facts: Dictionary
var _chapter: int
var _view: Dictionary
var _lines: Array
var _page := 0
var _pending := ""
var _message := ""
var _regular := SystemFont.new()
var _bold := SystemFont.new()
var _vista: Texture2D
var _stick := Vector2.ZERO
var _conditions := false
var _pressed := ""
var _reading := false
var buttons: Array[Dictionary] = []
var selected := 0


func _init() -> void:
    size = Vector2(1280, 720)
    mouse_filter = MOUSE_FILTER_STOP
    texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    _regular.font_names = PackedStringArray(["Microsoft YaHei", "微软雅黑"])
    _bold.font_names = _regular.font_names
    _bold.font_weight = 700
    hide()


func open(unit: Dictionary, camp: Dictionary, cleared: int, facts: Dictionary) -> void:
    _unit = unit
    _camp = camp
    _chapter = cleared
    _facts = facts
    _page = 0
    _reading = false
    _pending = ""
    _message = ""
    _pressed = ""
    _stick = Vector2.ZERO
    _conditions = false
    if not _vista:
        _vista = Dusk.new().render(false)
    show()
    _refresh()


func _add(id: String, label: String, rect: Rect2, reason: String = "") -> void:
    buttons.append({"id": id, "label": label, "rect": rect, "reason": reason})


func _refresh(prefer: String = "") -> void:
    _view = Q.panel(_unit, _camp, _chapter, _facts)
    buttons.clear()
    selected = 0
    if not _view.is_empty():
        _lines = Dialogue.lines(_unit.id, {"dead_02": _view.letter})
        var quest := Rect2(592, 375, 608, 46)
        if _view.done:
            _add("read", "重温对话" if not _reading else ("下一句" if _page == 0 else "回到纪事"), quest)
        for a: Dictionary in _view.actions:
            match a.id:
                "start", "memory": _add(a.id, "开始调查" if a.id == "start" else a.name, quest, a.reason)
                "finish0", "finish1":
                    if _page == 0:
                        if a.id == "finish0":
                            _add("next", "继续对话", quest, a.reason)
                    else:
                        _add(a.id, a.name, Rect2(592 if a.id == "finish0" else 902, 375, 298, 46), a.reason)
                _: _add(a.id, a.name, Rect2(978, 566, 222, 48), a.reason)
        _add("conditions", "查看条件", Rect2(1086, 165, 116, 38))
    _add("back", "返回", Rect2(1090, 44, 134, 46))
    if _conditions:
        buttons.clear()
        _add("dismiss", "返回任务", Rect2(440, 520, 400, 48))
    elif not _pending.is_empty():
        buttons.clear()
        _add("cancel", "返回重选", Rect2(358, 438, 268, 50))
        _add("confirm", "确认此选择", Rect2(654, 438, 268, 50))
    for i in buttons.size():
        if buttons[i].reason.is_empty() and (prefer.is_empty() or prefer == buttons[i].id):
            selected = i
            break
    queue_redraw()


func _cancel() -> void:
    if _conditions:
        _conditions = false
        _refresh("conditions")
    elif not _pending.is_empty():
        var restore := _pending
        _pending = ""
        _refresh(restore)
    elif _reading or (_page > 0 and not _view.get("done", false)):
        _page = 0
        _reading = false
        _refresh()
    else:
        closed.emit()


func _choose(index: int) -> void:
    if not is_visible_in_tree() or index < 0 or index >= buttons.size():
        return
    var button := buttons[index]
    var id: String = button.id
    if not button.reason.is_empty():
        _message = button.reason
        queue_redraw()
        return
    _message = ""
    match id:
        "back": closed.emit()
        "cancel", "dismiss": _cancel()
        "conditions":
            _conditions = true
            _refresh()
        "next":
            _page = 1
            _refresh()
        "read":
            if not _reading:
                _reading = true
                _page = 0
            elif _page == 0:
                _page = 1
            else:
                _reading = false
            _refresh()
        "finish0", "finish1":
            _pending = id
            _refresh()
        _:
            if id == "confirm":
                id = _pending
                _pending = ""
            var result := Q.execute(_unit, _camp, _chapter, _facts, id)
            _message = result.message
            _page = 0
            _reading = false
            var prefer := ""
            if result.ok and id in ["claim", "equip", "remove"]:
                prefer = "remove" if id == "equip" else "equip"
            _refresh(prefer)


func _hit(pos: Vector2) -> int:
    for i in buttons.size():
        if buttons[i].rect.has_point(pos):
            return i
    return -1


func _input(event: InputEvent) -> void:
    if not is_visible_in_tree() or buttons.is_empty():
        return
    var op := 0
    if event is InputEventMouse:
        var index := _hit(make_input_local(event).position)
        if index >= 0 and buttons[index].reason.is_empty() and selected != index:
            selected = index
            queue_redraw()
        get_viewport().set_input_as_handled()
        if event is InputEventMouseButton:
            if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
                _cancel()
            elif event.button_index == MOUSE_BUTTON_LEFT:
                var id: String = buttons[index].id if index >= 0 else ""
                if event.pressed:
                    _pressed = id
                elif _pressed == id and index >= 0:
                    _pressed = ""
                    _choose(index)
                else:
                    _pressed = ""
        return
    if event is InputEventKey:
        if event.alt_pressed or event.ctrl_pressed or event.meta_pressed:
            return
        op = KEYS.get(event.keycode, 0)
        if event.shift_pressed and event.keycode == KEY_TAB:
            op = -1
        if event.echo and op > 1:
            return
    elif event is InputEventJoypadButton:
        op = PAD.get(event.button_index, 0)
    elif event is InputEventJoypadMotion and event.axis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
        var held := _stick.length() >= 0.6
        _stick[event.axis] = event.axis_value
        if held or _stick.length() < 0.6:
            return
        op = 1 if event.axis_value > 0 else -1
    if op == 0:
        return
    get_viewport().set_input_as_handled()
    if not event is InputEventJoypadMotion and not event.pressed:
        return
    if op == 3:
        _cancel()
    elif op == 2:
        _choose(selected)
    else:
        for i in buttons.size():
            selected = posmod(selected + op, buttons.size())
            if buttons[selected].reason.is_empty():
                break
        queue_redraw()


func _text(value: String, x: int, y: int, width: int, px: int = 18, color: Color = IVORY,
        strong: bool = false, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> void:
    var face := _bold if strong else _regular
    while px > 13 and face.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > width:
        px -= 1
    draw_string(face, Vector2(x, y), value, align, width, px, color)


func _paragraph(value: String, x: int, top: int, width: int, color: Color, px: int = 18) -> void:
    draw_multiline_string(_regular, Vector2(x, top), value, HORIZONTAL_ALIGNMENT_LEFT, width, px, 2, color)


func _diamond(x: int, y: int, r: int, color: Color) -> void:
    draw_colored_polygon(PackedVector2Array([Vector2(x-r, y), Vector2(x, y-r), Vector2(x+r, y), Vector2(x, y+r)]), color)


func _box(rect: Rect2) -> void:
    draw_rect(rect, Color("111f33"))
    draw_rect(rect, EDGE, false)
    for x: int in [int(rect.position.x), int(rect.end.x)]:
        _diamond(x, int(rect.position.y), 3, GOLD)


func _draw() -> void:
    draw_rect(Rect2(0, 0, 1280, 720), Color("091322"))
    if not _vista:
        return
    draw_texture_rect_region(_vista, Rect2(0, 0, 1280, 128), Rect2(0, 97, 640, 64))
    for i in 128:
        draw_rect(Rect2(i*10, 0, 10, 128), Color(0.03, 0.07, 0.14, clampf(1.1 - i*0.011, 0.14, 1)))
    draw_line(Vector2(0, 128), Vector2(1280, 128), GOLD, 2)
    _text("军团纪事    /    个人成长", 54, 40, 360, 17, GOLD, true)
    if _view.is_empty():
        _text("当前视角无法查阅个人纪事", 60, 220, 900, 25)
    else:
        _text(_view.name, 52, 96, 220, 38, IVORY, true)
        _text("%s    Lv.%d" % [_unit.get("role", ""), _unit.get("level", 1)], 290, 91, 300, 21, IVORY)
        _growth()
        _story()
        _equipment()
    _text(_message, 690, 688, 540, 16, GOLD, false, HORIZONTAL_ALIGNMENT_RIGHT)
    if _conditions:
        _requirements()
    elif not _pending.is_empty():
        _warning()
    var pairs := [["accept", "确认"], ["back", "返回" if _pending.is_empty() else "取消"]]
    if not _pending.is_empty():
        pairs.append_array([["left", "左选项"], ["right", "右选项"]])
    elif not _conditions and buttons.size() > 1:
        pairs.append_array([["up", "上一项"], ["down", "下一项"]])
    Prompts.footer(self, _regular, pairs, Vector2(360, 682), 630.0)
    for i in buttons.size():
        var b := buttons[i]
        var rect: Rect2 = b.rect
        var lit: bool = selected == i and b.reason.is_empty()
        draw_rect(rect, GOLD if lit else (Color("1d3550") if b.reason.is_empty() else Color("172639")))
        draw_rect(rect, IVORY if lit else (EDGE if b.reason.is_empty() else LINE), false)
        if lit:
            _diamond(int(rect.position.x) + 14, int(rect.get_center().y), 4, INK)
        _text(b.label, int(rect.position.x) + 16, int(rect.get_center().y) + 7, int(rect.size.x) - 32, 18,
            INK if lit else (IVORY if b.reason.is_empty() else DIM), true, HORIZONTAL_ALIGNMENT_CENTER)


func _growth() -> void:
    _box(Rect2(48, 154, 484, 490))
    _text("专属特技", 76, 192, 150, 17, GOLD)
    _text(_view.skill, 76, 236, 330, 29, IVORY, true)
    _text("阶段  %d / 4" % _view.stage, 356, 233, 143, 17, BLUE, false, HORIZONTAL_ALIGNMENT_RIGHT)
    draw_line(Vector2(92, 277), Vector2(92, 478), LINE, 2)
    for i in 4:
        var y := 278 + i * 65
        var enabled: bool = _view.stage > i
        _diamond(92, y, 10, GOLD if enabled else LINE)
        _diamond(92, y, 5, INK)
        if enabled:
            _diamond(92, y, 3, GOLD)
        _text("Lv.%d" % LEVELS[i], 114, y+5, 60, 16, GOLD if enabled else DIM, true)
        _paragraph(_view.stages[i], 182, y+6, 324, IVORY if enabled else MUTED, 16)
    draw_line(Vector2(76, 526), Vector2(504, 526), LINE)
    var label := "已觉醒" if _view.awakened else "完成个人任务后觉醒"
    var effect: String = _view.awakening
    if _unit.id == 1:
        label = "第 16 章议会后觉醒"
        if _view.route in Q.Battle.ROUTES:
            var route: Array = Q.Battle.ROUTES[_view.route]
            label = "已觉醒  ·  " + route[0]
            effect = route[1]
    if effect == "—":
        label = "等级成长"
        effect = "此特技随等级自动提升，不占用普通特技槽。"
    _text(label, 76, 561, 420, 19, GOLD if _view.awakened else BLUE, true)
    _paragraph(effect, 76, 594, 432, IVORY, 17)


func _story() -> void:
    _box(Rect2(562, 154, 666, 292))
    var status := "已完成" if _view.done else ("进行中" if _view.started else "待调查")
    var reason := ""
    for a: Dictionary in _view.actions:
        if a.id in ["start", "finish0", "memory"]:
            reason = a.reason
    if not reason.is_empty():
        status = "未开放"
    _text("个人任务   /   第 %d 章后" % _view.chapter, 592, 190, 370, 16, GOLD)
    _text(STATUS.get(_view.status, status), 900, 190, 166, 17, BLUE, true, HORIZONTAL_ALIGNMENT_RIGHT)
    _text(_view.quest, 590, 231, 612, 27, IVORY, true)
    var speaker := "线索"
    var line: String = _view.scene
    if _view.done and not _reading:
        speaker = "纪事"
        line = _view.choice + "。"
        var choice: int = _view.choices.find(_view.choice)
        if choice >= 0:
            line += _lines[choice + 2]
    elif _view.started or _reading:
        speaker = _view.name if _page == 0 else "记录官"
        line = _lines[_page]
    if _view.status == "dead" and not _view.done:
        speaker = "追忆"
        line = "整理遗留资料，只收入公共档案。无法领取个人奖励或觉醒。"
    _text(speaker, 592, 271, 110, 17, BLUE, true)
    _paragraph(line, 710, 271, 490, IVORY, 18)
    var detail := "奖励    " + str(_view.reward)
    if not reason.is_empty():
        detail = reason + "    ·    " + detail
    elif _view.status == "visitor":
        detail += "    ·    正式加入后领取"
    elif _view.status == "dead" and not _view.done:
        detail = "可将资料归入纪念墙"
    _text(detail, 592, 349, 608, 17, GOLD if reason.is_empty() else RED)


func _equipment() -> void:
    _box(Rect2(562, 466, 666, 178))
    _text("专属装备", 592, 502, 165, 17, GOLD)
    if not _view.has("item"):
        var gear := "没有绑定的专属装备" if _view.gear == "—" else "封存    " + str(_view.gear)
        _text(gear, 592, 550, 590, 22, IVORY, true)
        _text("当前武器    " + str(_unit.get("weapon", "无")), 592, 599, 595, 17, MUTED)
        return
    var w: Dictionary = _view.item
    var state: String = {"active": "已装备", "stored": "保管中", "bag": "行囊", "spares": "仓库",
        "reserve": "转职保管"}.get(_view.location, "待领取")
    _text("%s    /    成长 %d / 3" % [state, _view.tier], 916, 502, 283, 16, BLUE, false, HORIZONTAL_ALIGNMENT_RIGHT)
    _text(_view.gear, 591, 545, 326, 24, IVORY, true)
    _text("威力 %d    命中 %d    重量 %d    耐久 %d/%d" % [
        w.mt, w.hit, w.wt, w.durability, w.max_durability], 592, 581, 370, 17, IVORY)
    var action: Dictionary = _view.actions.back()
    var hint: String = action.reason
    if hint.is_empty():
        hint = "仅限本人使用，不可出售"
        if action.id == "remove":
            hint = "换为 " + _view.replacement
        elif action.id == "equip":
            hint = "替换 " + str(Q.Gear.slot(_unit).get("weapon", "当前武器"))
    _text(hint, 592, 613, 370, 16, MUTED)


func _warning() -> void:
    draw_rect(Rect2(0, 0, 1280, 720), Color(0.01, 0.03, 0.08, 0.82))
    _box(Rect2(320, 180, 640, 348))
    var index := 0 if _pending == "finish0" else 1
    _text("确认抉择", 358, 233, 560, 27, GOLD, true)
    _text("选择    " + _view.choices[index], 358, 286, 560, 21, IVORY, true)
    _text("放弃    " + _view.choices[1-index], 358, 326, 560, 19, MUTED)
    _text("两项互斥，确定后本周目不能改选。两项奖励相同。", 358, 378, 570, 18, RED)
    var note: String = "奖励    " + _view.reward
    if _unit.id in [22, 23]:
        note = "多里安与伊莎贝尔不能同时入队。此选择不会更改第九章分路。"
    elif _unit.id in [24, 25]:
        note = "阿尔文与卡西乌斯通常互斥。完成任务仍须通过公审与和解判定。"
    elif _unit.id == 1:
        note = "此选择不决定议会路线。第十六章表决后只能获得一项军令。"
    _text(note, 358, 411, 570, 16, MUTED)


func _requirements() -> void:
    draw_rect(Rect2(0, 0, 1280, 720), Color(0.01, 0.03, 0.08, 0.82))
    _box(Rect2(300, 94, 680, 510))
    _text("任务条件    /    " + _view.quest, 340, 146, 610, 25, GOLD, true)
    var checks := [["完成第 %d 章" % _view.chapter, _chapter >= _view.chapter],
        ["当代整备，角色可参与调查", not _camp.get("in_battle", false) and (
            _view.status == "member" or (_view.status == "visitor" and _unit.id in Q.VISITORS))]]
    var required: Dictionary = Q.REQUIRED.get(_unit.id, {})
    for key: String in required:
        checks.append([required[key], _facts.get(key, false)])
    if _unit.id == 25 and _facts.get("coexist", false):
        checks.append(["拘押公审并公开王都调查", _facts.get("published", false) and _facts.get("public_trial", false)])
        checks.append(["完成「没有墓碑的人」", Q.completed(_camp, 24)])
    for i in checks.size():
        var y := 193 + i * 34
        _text("已满足" if checks[i][1] else "未满足", 340, y, 90, 17, BLUE if checks[i][1] else RED)
        _text(checks[i][0], 447, y, 480, 18, IVORY)
    var note := "调查后可从两项互斥方案中选择一项。"
    if _view.status == "dead":
        note = "故去者仅可追忆。资料归档，不再发放个人奖励。"
    elif _unit.id == 1:
        note = "第 16 章议会决定唯一军令。个人任务的抉择不改变路线。"
    elif _unit.id in [22, 23]:
        note = "第 9 章分路互斥。多里安与伊莎贝尔不能同时加入军团。"
    elif _unit.id in [24, 25]:
        note = "阿尔文与卡西乌斯通常互斥。个人任务只满足部分和解条件。"
    elif _view.done:
        note = "任务已结案，可在纪事中重温对话。"
    _text(note, 340, 486, 606, 17, GOLD)
