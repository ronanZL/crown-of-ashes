extends RefCounted

# 每项对应旧界面接收的逻辑键。副键独立保存，交换不会丢失确认或返回。
const KEYS := [KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_ENTER, KEY_ESCAPE,
    KEY_Q, KEY_SPACE, KEY_TAB, KEY_X, KEY_T, KEY_E,
    KEY_W, KEY_S, KEY_A, KEY_D, KEY_KP_ENTER]
const PAD := [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT,
    JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_LEFT_SHOULDER,
    JOY_BUTTON_RIGHT_SHOULDER, JOY_BUTTON_START, JOY_BUTTON_X, JOY_BUTTON_Y,
    JOY_BUTTON_BACK]
const XBOX := "xbox"
const NINTENDO := "nintendo"
const PAD_ACTIONS := ["up", "down", "left", "right", "accept", "back", "prev", "next",
    "panel", "inspect", "threat", "overview"]
const PAD_LABELS := ["上", "下", "左", "右", "确认", "返回", "上一人", "下一人",
    "战场菜单", "详情", "威胁", "全览"]
# Godot 南、东、西、北对应任天堂 B、A、Y、X。
const FLIP := [JOY_BUTTON_B, JOY_BUTTON_A, JOY_BUTTON_Y, JOY_BUTTON_X]
const LABELS := ["上", "下", "左", "右", "确认", "返回", "上一人", "下一人", "战场菜单",
    "待机", "威胁", "结束回合", "上 · 副键", "下 · 副键", "左 · 副键", "右 · 副键", "确认 · 副键"]
const ACTIONS := ["up", "down", "left", "right", "accept", "back", "prev", "next",
    "panel", "wait", "threat", "end_turn"]
const BUTTONS := ["A","B","X","Y","Select","指南","START","LS","RS","LB","RB",
    "十字上","十字下","十字左","十字右","辅助","背键 1","背键 2","背键 3","背键 4","触控板"]
const DEFAULT_PATH := "user://controls-v1.json"

var preset := XBOX
var path := ""
var keys := KEYS.duplicate()
var pad := PAD.duplicate()


func values(controller: bool) -> Array:
    return pad if controller else keys


func hint(action: String, controller: bool) -> String:
    var actions: Array = PAD_ACTIONS if controller else ACTIONS
    var index := actions.find(action)
    if index < 0 or index >= values(controller).size():
        return ""
    return label(controller, index)


func label(controller: bool, index: int) -> String:
    var code: int = values(controller)[index]
    if controller:
        if preset == NINTENDO:
            if code < FLIP.size():
                code = FLIP[code]
            elif code == JOY_BUTTON_LEFT_SHOULDER:
                return "L"
            elif code == JOY_BUTTON_RIGHT_SHOULDER:
                return "R"
            elif code == JOY_BUTTON_START:
                return "+"
            elif code == JOY_BUTTON_BACK:
                return "−"
        return BUTTONS[code] if code < BUTTONS.size() else "按键 %d" % code
    return OS.get_keycode_string(code)


func valid(controller: bool, code: int) -> bool:
    if controller:
        return code >= 0 and code < JOY_BUTTON_MAX
    return code > 0 and code < KEY_UNKNOWN and code not in [
        KEY_SHIFT, KEY_CTRL, KEY_ALT, KEY_META, KEY_PAGEUP, KEY_PAGEDOWN] and OS.get_keycode_string(code) != ""


func _decode(data: Variant, controller: bool) -> Array:
    var result := []
    if not data is Array or data.size() != values(controller).size():
        return []
    for item: Variant in data:
        if typeof(item) not in [TYPE_FLOAT, TYPE_INT] or item < 0 or item >= KEY_UNKNOWN:
            return []
        var code := int(item)
        if code != item or code in result or not valid(controller, code):
            return []
        result.append(code)
    return result


func load_file(file: String = DEFAULT_PATH) -> Error:
    preset = XBOX
    path = file
    keys = KEYS.duplicate()
    pad = PAD.duplicate()
    if file == "" or not FileAccess.file_exists(file):
        return OK
    var source := FileAccess.open(file, FileAccess.READ)
    if source == null:
        return FileAccess.get_open_error()
    var data: Variant = JSON.parse_string(source.get_as_text())
    if not data is Dictionary:
        return ERR_INVALID_DATA
    var keyboard := _decode(data.get("keys"), false)
    var layout: Variant = data.get("preset", XBOX)
    if layout not in [XBOX, NINTENDO]:
        return ERR_INVALID_DATA
    var raw: Variant = data.get("pad")
    if raw is Array and raw.size() == PAD.size() - 1 and not data.has("preset"):
        # 旧版 Select 可自由绑定。优先补回被它替换的空闲键。
        for button: int in [JOY_BUTTON_BACK] + PAD:
            if not raw.has(float(button)):
                raw.append(button)
                break
    var controller := _decode(raw, true)
    if keyboard.is_empty() or controller.is_empty():
        return ERR_INVALID_DATA
    preset = layout
    keys = keyboard
    pad = controller
    return OK


func set_preset(layout: String) -> Error:
    if layout not in [XBOX, NINTENDO]:
        return ERR_INVALID_PARAMETER
    var mapped := pad.duplicate()
    if layout != preset:
        # 转换物理位置，保留自定义键帽和肩键，不产生重复。
        for i in mapped.size():
            if mapped[i] < FLIP.size():
                mapped[i] = FLIP[mapped[i]]
    return commit(keys, mapped, layout)


func commit(keyboard: Array, controller: Array, layout: String = preset) -> Error:
    if layout not in [XBOX, NINTENDO]:
        return ERR_INVALID_PARAMETER
    if _decode(keyboard, false).is_empty() or _decode(controller, true).is_empty():
        return ERR_INVALID_DATA
    if path != "":
        var tmp := path + ".tmp"
        var target := FileAccess.open(tmp, FileAccess.WRITE)
        if target == null:
            return FileAccess.get_open_error()
        var written := target.store_string(JSON.stringify({"keys":keyboard, "pad":controller, "preset":layout}))
        target.flush()
        var err := target.get_error()
        target.close()
        if not written or err != OK:
            return ERR_FILE_CANT_WRITE
        err = DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(path))
        if err != OK:
            return err
    preset = layout
    keys = keyboard.duplicate()
    pad = controller.duplicate()
    return OK


# 返回 -1 表示旧键已解绑。其余未使用的快捷键原样透传。
func canonical(controller: bool, code: int) -> int:
    var defaults: Array = PAD if controller else KEYS
    var slot := values(controller).find(code)
    if slot >= 0:
        return defaults[slot]
    return -1 if code in defaults else code
