extends Control

signal closed()
signal changed()

const Bindings = preload("res://remap/bindings.gd")
const Caps = preload("res://remap/caps.gd")
const PRESET := 17
const GOLD := Color("f2c678")
const BLUE := Color("7edfff")
const PAPER := Color("fff1d3")
const DESIGN := Vector2(1140, 648)
const SWITCH := 18
const RESET := 19
const EXIT := 20

var bindings := Bindings.new()
var controller := false
var selected := 0
var area := Rect2()
var _font := SystemFont.new()
var _closing_key := Vector3i(-1, -1, -1)
var _forwarding := false
var _mode := ""
var _notice := ""
var _candidate := -1
var _stick := false
var _invalid := false
var _axis := Vector2.ZERO


func _ready() -> void:
    hide()
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    z_index = 100
    mouse_filter = MOUSE_FILTER_IGNORE
    _font.font_names = PackedStringArray(["Microsoft YaHei", "SimHei", "Noto Sans CJK SC"])
    Input.joy_connection_changed.connect(_connection)
    get_window().focus_exited.connect(interrupt)


func configure(path: String = Bindings.DEFAULT_PATH) -> Error:
    var err := bindings.load_file(path)
    _invalid = err != OK
    return err


# host 为根视口逻辑坐标下可触控的安全区。空矩形使用整个视口。
func open(host: Rect2 = Rect2()) -> void:
    area = host
    selected = 0
    interrupt()
    _notice = "设置读取失败，已使用默认值" if _invalid else ""
    show()
    queue_redraw()


func interrupt() -> void:
    _stick = false
    _axis = Vector2.ZERO
    _mode = ""
    _notice = ""
    queue_redraw()


func _connection(_id: int, connected: bool) -> void:
    if not connected:
        interrupt()


func back() -> void:
    if not visible:
        return
    if _mode != "":
        interrupt()
    else:
        hide()
        closed.emit()


func _save(reset: bool) -> void:
    var keys := Bindings.KEYS.duplicate() if reset else bindings.keys.duplicate()
    var pad := Bindings.PAD.duplicate() if reset else bindings.pad.duplicate()
    if not reset:
        var list: Array = pad if controller else keys
        var conflict := list.find(_candidate)
        if conflict >= 0:
            list[conflict] = list[selected]
        list[selected] = _candidate
    interrupt()
    var layout := Bindings.XBOX if reset else bindings.preset
    if bindings.commit(keys, pad, layout) != OK:
        _notice = "保存失败，已保留原设置"
        return
    _invalid = false
    _notice = "已还原键盘和手柄" if reset else "已更新按键"
    changed.emit()


func _choose(index: int) -> void:
    if _mode != "":
        if index == EXIT:
            back()
        elif index == RESET and _mode != "capture":
            _save(_mode == "reset")
        return
    _notice = ""
    selected = index
    match index:
        SWITCH: controller = not controller
        PRESET:
            var layout := Bindings.NINTENDO if bindings.preset == Bindings.XBOX else Bindings.XBOX
            if bindings.set_preset(layout) == OK:
                _invalid = false
                _notice = "已切换预设，保留自定义键帽分配"
                changed.emit()
            else:
                _notice = "保存失败，已保留原设置"
        RESET: _mode = "reset"
        EXIT: back()
        _: _mode = "capture"
    queue_redraw()


func _capture(code: int) -> void:
    if not bindings.valid(controller, code):
        _notice = "该键保留，请换一个按键"
    else:
        _candidate = code
        var conflict := bindings.values(controller).find(code)
        if conflict == selected:
            interrupt()
            _notice = "按键未更改"
        elif conflict < 0:
            _save(false)
        else:
            _mode = "swap"
            var labels: Array = Bindings.PAD_LABELS if controller else Bindings.LABELS
            _notice = "已用于「%s」，与「%s」交换按键？" % [labels[conflict], labels[selected]]
    queue_redraw()


func _move(step: int) -> void:
    if _mode != "":
        return
    var count := bindings.values(controller).size()
    if controller and step == 3 and selected in [9, 10, 11]:
        selected = PRESET
    elif controller and step == -3 and selected >= SWITCH:
        selected = PRESET
    elif controller and selected == PRESET and abs(step) == 3:
        selected = RESET if step > 0 else 10
    else:
        selected = posmod(selected + step, EXIT + 1)
    while selected >= count and selected < SWITCH and not (controller and selected == PRESET):
        selected = posmod(selected + step, EXIT + 1)
    queue_redraw()


func _button(pad: bool, code: int) -> void:
    var slot := bindings.values(pad).find(code)
    if _mode == "capture" and pad == controller:
        _capture(code)
        return
    match slot:
        0, 12: _move(-3)
        1, 13: _move(3)
        2, 14: _move(-1)
        3, 15: _move(1)
        4, 16: _choose(RESET if _mode != "" else selected)
        5: back()
        8: _choose(SWITCH)


func _route(event: InputEvent, pad: bool, code: int) -> void:
    controller = pad
    var target := bindings.canonical(pad, code)
    if target == code:
        return
    if target >= 0:
        # 重投到同一视口，沿用营地、战斗、移动端原有的按下和释放处理。
        var copy := event.duplicate() as InputEvent
        if copy is InputEventKey:
            copy.keycode = target as Key
        elif copy is InputEventJoypadButton:
            copy.button_index = target as JoyButton
        _forwarding = true
        get_viewport().push_input(copy, true)
        _forwarding = false
    get_viewport().set_input_as_handled()


func _input(event: InputEvent) -> void:
    if _forwarding:
        return
    if visible:
        get_viewport().set_input_as_handled()
    if event is InputEventKey or event is InputEventJoypadButton:
        var pad := event is InputEventJoypadButton
        var code: int = event.button_index if pad else event.keycode
        var identity := Vector3i(int(pad), event.device, code)
        if identity == _closing_key:
            if not event.is_echo():
                _closing_key = Vector3i(-1, -1, -1)
            if not event.pressed or event.is_echo():
                get_viewport().set_input_as_handled()
                return
        if not visible:
            _route(event, pad, code)
        elif event.pressed and not event.is_echo():
            if event is InputEventKey and (event.ctrl_pressed or event.alt_pressed or event.meta_pressed):
                return
            _button(pad, code)
            if not visible:
                _closing_key = identity
    elif event is InputEventJoypadMotion and event.axis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
        _axis[event.axis] = event.axis_value
        if not visible:
            if absf(event.axis_value) > 0.6:
                controller = true
        elif _axis.length() < 0.4:
            _stick = false
        elif not _stick and absf(event.axis_value) >= 0.6:
            _stick = true
            _move(signi(roundi(event.axis_value)) * (3 if event.axis == JOY_AXIS_LEFT_Y else 1))
    elif visible and event is InputEventScreenTouch and event.pressed:
        _tap(event.position)
    elif visible and event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION and event.pressed:
        if event.button_index == MOUSE_BUTTON_LEFT:
            _tap(event.position)
        elif event.button_index == MOUSE_BUTTON_RIGHT:
            back()


func _transform() -> Transform2D:
    var box := area if area.has_area() else get_viewport_rect()
    var ratio := minf(box.size.x / DESIGN.x, box.size.y / DESIGN.y)
    return Transform2D(0, Vector2.ONE * ratio, 0, box.get_center() - DESIGN * ratio * 0.5)


func _box(index: int) -> Rect2:
    if index == PRESET:
        return Rect2(24, 366, 1092, 82)
    return Rect2(24 + 368 * (index % 3), 82 + 67 * floori(index / 3.0) + (66 if index >= SWITCH else 0), 356, 60)


func _tap(point: Vector2) -> void:
    var local := _transform().affine_inverse() * point
    for index in EXIT + 1:
        if _mode!="" and (index!=RESET or _mode=="capture"):
            continue
        if _box(index).has_point(local) and (index < bindings.values(controller).size() or index >= SWITCH or (controller and index == PRESET)):
            _choose(index)
            return


func _text(pos: Vector2, value: String, color: Color, width: float, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> void:
    var px := 25
    while px > 13 and _font.get_string_size(value, align, -1, px).x > width:
        px -= 1
    draw_string(_font, pos, value, align, width, px, color)


func _draw() -> void:
    draw_rect(get_viewport_rect(), Color("080f1be8"))
    draw_set_transform_matrix(_transform())
    var frame := Rect2(Vector2.ZERO, DESIGN)
    draw_rect(frame, Color("101b2b"))
    draw_rect(frame.grow(-2), GOLD, false, 2)
    _text(Vector2(30, 51), "按键设置  /  " + ("手柄" if controller else "键盘"), GOLD, 480)
    var hint := "%s 改键　%s 切换设备　%s 返回" % [
        bindings.hint("accept", controller), bindings.hint("panel", controller), bindings.hint("back", controller)]
    if _mode == "capture":
        hint = "等待输入　·　按原键退出"
    elif _mode != "":
        hint = "%s 确认　%s 取消" % [bindings.hint("accept", controller), bindings.hint("back", controller)]
    _text(Vector2(330, 51), hint, PAPER, 772, HORIZONTAL_ALIGNMENT_RIGHT)
    var tip := _notice
    if _mode == "capture" and tip == "":
        tip = "请按新的%s按键，按原键或鼠标右键退出" % ("手柄" if controller else "键盘")
    elif _mode == "reset":
        tip = "还原键盘与手柄默认按键，并切换到 Xbox 预设？"
    elif tip == "":
        tip = "选择预设可切换键帽与方位　·　左摇杆固定移动" if controller else "改键后自动生效，重复按键可交换"
    draw_line(Vector2(24, 484), Vector2(1116, 484), Color("45576b"), 1)
    _text(Vector2(28, 521), tip, BLUE if _mode == "" else GOLD, 1080)
    var footer := ["切换到键盘" if controller else "切换到手柄", "还原默认", "返回"]
    if _mode != "":
        footer = ["", "" if _mode == "capture" else "确认", ""]
    for i in EXIT + 1:
        if i >= SWITCH:
            if footer[i - SWITCH] == "":
                continue
        elif i >= bindings.values(controller).size() and not (controller and i == PRESET):
            continue
        var rect := _box(i)
        var base := Color("1e3045") if i < SWITCH else Color("283548")
        if i == PRESET:
            base = Color("233e55")
        draw_rect(rect, Color("33475c") if i == selected else base)
        if i == selected:
            draw_rect(rect, GOLD, false, 2)
            draw_rect(Rect2(rect.position, Vector2(6, rect.size.y)), GOLD)
        if i == PRESET:
            var xbox := bindings.preset == Bindings.XBOX
            var name_text := "Xbox" if xbox else "Nintendo"
            _text(Vector2(45, 416), "手柄预设    " + name_text, GOLD, 310)
            var letters := ["A", "B", "X", "Y"] if xbox else ["B", "A", "Y", "X"]
            for j in 4:
                var x := 398 + 102 * j
                _text(Vector2(x, 416), ["下", "右", "左", "上"][j], PAPER, 38)
                Caps.draw(self, _font, Vector2(x + 50, 407), letters[j], 40)
            _text(Vector2(815, 416), "切换到 " + ("Nintendo" if xbox else "Xbox") + "  ›", BLUE, 274, HORIZONTAL_ALIGNMENT_RIGHT)
            continue
        var pos := rect.position + Vector2(16, 40)
        if i >= SWITCH:
            _text(pos, footer[i - SWITCH], GOLD, 324, HORIZONTAL_ALIGNMENT_CENTER)
        else:
            var labels: Array = Bindings.PAD_LABELS if controller else Bindings.LABELS
            _text(pos, labels[i], PAPER, 154)
            var key := bindings.label(controller, i)
            if controller:
                var span := Caps.width(key, 42)
                Caps.draw(self, _font, rect.end - Vector2(16 + span * 0.5, 30), key, 42)
            else:
                Caps.draw_key(self, _font, rect.end - Vector2(16, 30), key, 40, 170)
