extends Node

const Display = preload("res://mobile/display.gd")
const SIZE := Vector2i(1280,720)
const FRAME_MS := 66
const POINTER_BASE := 65536

var _display: Display
var _native: Object
var _api: Object
var _activity: Object
var _base: Dictionary
var _session := 0
var _enabled := false
var _touchable := false
var _before_touch := -1
var _after_touch := -1
var _next_frame := 0
var _paused := false


func attach(display: Display, options: Dictionary = {}) -> bool:
    if not OS.has_feature("android") or not ProjectSettings.get_setting("coa/presentation",false):
        return false
    if _native != null or not Engine.has_singleton("AndroidRuntime"):
        return false
    var runtime: Object = Engine.get_singleton("AndroidRuntime")
    var activity: Object = runtime.getActivity()
    var api: Object = JavaClassWrapper.wrap("org.crownofashes.mobile.SecondScreen")
    if activity == null or api == null:
        return false
    _api = api
    _activity = activity
    _display = display
    _base = options.duplicate()
    RenderingServer.frame_post_draw.connect(_present)
    return true


func _connect_screen(serial: int) -> void:
    if serial == _session:
        return
    _session = serial
    _touchable = false
    _before_touch = -1
    _next_frame = 0
    if not is_instance_valid(_display):
        return
    var options := _base.duplicate()
    if serial != 0:
        options["external"] = SIZE
        options["secondary_touch"] = false
    _display.configure(options)


func _dispatch(packet: PackedInt32Array) -> void:
    if packet.is_empty() or (packet.size()-1)%5 != 0:
        return
    _connect_screen(packet[0])
    if not _session or not _display.allow_touch:
        return
    for offset in range(1,packet.size(),5):
        var token := packet[offset]
        var action := packet[offset+1]
        var point := Vector2(packet[offset+3],packet[offset+4])
        # 首次按下证明副屏可触控。旧帧只允许续接触摸，不能再次按下。
        if action != 0 and token == _before_touch and _display.generation == _after_touch:
            token = _after_touch
        elif token != _display.generation:
            continue
        if action == 3:
            _display.interrupt()
            continue
        if not _touchable:
            if action != 0 or not Rect2(Vector2.ZERO,Vector2(SIZE)).has_point(point):
                continue
            _touchable = true
            _before_touch = token
            var options := _base.duplicate()
            options.merge({"external":SIZE,"secondary_touch":true},true)
            _display.configure(options)
            _after_touch = _display.generation
            # 交换时首触后副屏已从面板变成地图，不能用旧画面的坐标选格。
            if _display.swapped:
                continue
            token = _after_touch
        var index := POINTER_BASE + packet[offset+2]
        if action == 2:
            var drag := InputEventScreenDrag.new()
            drag.index = index
            drag.position = point
            _display.secondary_touch(drag,token)
        elif action == 0 or action == 1:
            var tap := InputEventScreenTouch.new()
            tap.index = index
            tap.position = point
            tap.pressed = action == 0
            _display.secondary_touch(tap,token)


func _process(_delta: float) -> void:
    var enabled := not _paused and is_instance_valid(_display) and not _display.force_single and not _display.stack
    if enabled and _native == null and _api != null:
        _native = _api.open(_activity)
    if _native == null:
        return
    if enabled != _enabled:
        _enabled = enabled
        _native.active(enabled)
        _connect_screen(0)
    if enabled:
        _dispatch(_native.drain())


func _present() -> void:
    if not _enabled or not _session or not is_instance_valid(_display):
        return
    var now := Time.get_ticks_msec()
    if now < _next_frame:
        return
    _next_frame = now + FRAME_MS
    var texture := _display.secondary_texture()
    if texture == null or texture.get_size() != Vector2(SIZE):
        return
    var image := texture.get_image()
    if image == null or image.is_empty():
        return
    if image.get_format() != Image.FORMAT_RGBA8:
        image.convert(Image.FORMAT_RGBA8)
    _native.submit(_session,_display.generation,image.get_data())


func _notification(what: int) -> void:
    if what == NOTIFICATION_APPLICATION_PAUSED:
        _paused = true
        if _native != null and _enabled:
            _enabled = false
            _native.active(false)
            _connect_screen(0)
    elif what == NOTIFICATION_APPLICATION_RESUMED:
        _paused = false


func _exit_tree() -> void:
    if _native != null:
        RenderingServer.frame_post_draw.disconnect(_present)
        _native.active(false)
        _native = null
        _connect_screen(0)
