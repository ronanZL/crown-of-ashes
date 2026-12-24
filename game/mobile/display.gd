extends Node

const Surface = preload("res://mobile/surface.gd")
signal layout_changed(layout_name: String, token: int)

const MOVE_THRESHOLD := 12.0
const HOLD_MS := 480

var overlay: Control
var game: Node
var scene := SubViewport.new()
var output := SubViewport.new()
var primary := Surface.new()
var secondary := Surface.new()
var nav: Node
var generation := 0
var layout := "single"
var swapped := false
var force_single := true
var stack := false
var allow_touch := true
var detail := 1
var _span := 0.0
var bindings: Dictionary = {}
var _options: Dictionary = {}
var _snapshot_size := Vector2.ZERO
var _contacts: Dictionary = {}
var _held: Dictionary = {}
var _origin := Vector2.ZERO
var _gesture := ""
var _dragged := false
var _started := 0
var _face: Surface
var _stamp := ""
var _focused := true
var _resumed := true
var _last_back := -1000


func _viewport(view: SubViewport, pixels: Vector2i) -> void:
    view.size = pixels
    view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
    view.handle_input_locally = true
    add_child(view)


# 主场景完成 setup 和 Navigation 后，由同级节点调用一次。
func attach(session: Node) -> void:
    if game != null:
        return
    game = session
    for child: Node in game.get_children():
        if child.has_method("navigate"):
            nav = child
    _viewport(scene,Vector2i(1280,720))
    game.reparent(scene,false)
    for surface: Surface in [primary,secondary]:
        surface.game = game
        surface.source = scene.get_texture()
    add_child(primary)
    _viewport(output,Vector2i(1280,720))
    output.add_child(secondary)
    get_viewport().size_changed.connect(_layout)
    Input.joy_connection_changed.connect(_connection)
    _layout()


func secondary_texture() -> Texture2D:
    return output.get_texture() if layout == "external" else null


func configure(options: Dictionary = {}) -> void:
    _options = options.duplicate()
    _snapshot_size = get_viewport().get_visible_rect().size if is_inside_tree() else Vector2.ZERO
    _layout()


func preferences(dual: bool, swap: bool, touch_enabled: bool, simulation: bool, level: int) -> void:
    var changed := [not force_single,swapped,allow_touch,stack] != [dual,swap,touch_enabled,simulation]
    force_single = not dual
    swapped = swap
    allow_touch = touch_enabled
    stack = simulation
    detail = clampi(level,0,2)
    if changed:
        _layout()


func set_layout(single: bool, swap: bool = false, stacked: bool = false) -> void:
    preferences(not single,swap,allow_touch,stacked,detail)


func _touchable(face: Surface) -> bool:
    if face == secondary:
        return allow_touch and _options.get("secondary_touch",true)
    return _options.get("primary_touch",true)


# 在下一份硬件快照到达前，沿用配置时的安全边距与折痕比例。
func _screen_rect(rect: Rect2, size: Vector2) -> Rect2:
    var base := _snapshot_size
    if base.x <= 0 or base.y <= 0 or base == size:
        return rect
    if (base.x > base.y) != (size.x > size.y):
        rect = Rect2(Vector2(base.y-rect.end.y,rect.position.x),Vector2(rect.size.y,rect.size.x))
        base = Vector2(base.y,base.x)
    return Rect2(rect.position*size/base,rect.size*size/base)


func _layout() -> void:
    if game == null:
        return
    interrupt()
    generation += 1
    var bounds := get_viewport().get_visible_rect()
    var safe := _screen_rect(_options.safe,bounds.size) if _options.has("safe") else bounds
    if OS.has_feature("android") and not _options.has("safe"):
        safe = get_viewport().get_screen_transform().affine_inverse()*Rect2(DisplayServer.get_display_safe_area())
    safe = safe.intersection(bounds)
    if not safe.has_area():
        safe = bounds
    var hinge := _screen_rect(_options.get("hinge",Rect2()),bounds.size)
    if stack:
        hinge = Rect2(safe.position.x,safe.get_center().y-10,safe.size.x,20)
    var pixels: Vector2i = _options.get("external",Vector2i.ZERO)
    var other := Rect2()
    layout = "single"
    var external := not stack and not force_single and pixels.x >= 2 and pixels.y >= 2
    if (stack or not force_single) and not external and hinge.intersects(safe):
        var horizontal := hinge.size.x >= hinge.size.y
        var axis := 1 if horizontal else 0
        other = safe
        var end := safe.end
        safe.size[axis] = maxf(0,hinge.position[axis]-safe.position[axis])
        other.position[axis] = hinge.end[axis]
        other.size[axis] = maxf(0,end[axis]-other.position[axis])
        if safe.has_area() and other.has_area():
            layout = "fold"
        elif other.has_area():
            safe = other
        elif not safe.has_area():
            safe = bounds
    if external:
        layout = "external"
        output.size = pixels
        var full := Rect2(Vector2.ZERO,Vector2(pixels))
        other = full.intersection(_options.get("external_safe",full))
        if not other.has_area():
            layout = "single"
    output.render_target_update_mode = SubViewport.UPDATE_ALWAYS if layout == "external" else SubViewport.UPDATE_DISABLED
    var host: Node = output if layout == "external" else self
    if secondary.get_parent() != host:
        secondary.reparent(host,false)
    var both := layout != "single" and _touchable(primary) and _touchable(secondary)
    primary.place(safe,("panel" if swapped else "map") if both else "all")
    var lower := "map" if swapped and both else "panel"
    if not _touchable(primary):
        lower = "all"
    secondary.place(other if layout != "single" else Rect2(),lower)
    if "dual_active" in game.hud and game.hud.dual_active != both:
        game.hud.dual_active = both
        game.refresh()
    _compose()
    layout_changed.emit(layout,generation)


func _state() -> String:
    return str([game.mode,game.confirmation,game.turn,game.team,game.duel.visible,
        game.hud.view.get("forecast_detail",true),game.hud.settings,game.hud.gallery,game.hud.active,game.campaign.serial,game.hub.page,game.hub.first_row])


func _compose() -> void:
    var state := _state()
    if state != _stamp:
        if _gesture == "@rush" and not _contacts.is_empty():
            _rush(false)
        _contacts.clear()
        _stamp = state
    primary.compose()
    if secondary.visible:
        secondary.compose()


func _process(_delta: float) -> void:
    if game == null:
        return
    _compose()
    if _contacts.size() == 1 and not _dragged and _gesture == "@map" and Time.get_ticks_msec()-_started >= HOLD_MS:
        _dragged = true
        _inspect(_origin)


func _connection(_id: int, _connected: bool) -> void:
    interrupt()


func interrupt() -> void:
    _contacts.clear()
    _held.clear()
    if game == null:
        return
    if nav:
        nav.release()
    game.hub.release()
    if game.mode in ["personal","careers","bonds","ending"]:
        for axis: JoyAxis in [JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y]:
            var neutral := InputEventJoypadMotion.new()
            neutral.axis = axis
            scene.push_input(neutral,true)


func _notification(what: int) -> void:
    match what:
        NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT:
            _focused = false
            interrupt()
        NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_WM_WINDOW_FOCUS_IN:
            _focused = true
        NOTIFICATION_APPLICATION_PAUSED:
            _resumed = false
            interrupt()
        NOTIFICATION_APPLICATION_RESUMED:
            _resumed = true
            _layout()
        NOTIFICATION_WM_GO_BACK_REQUEST:
            if overlay and overlay.visible:
                overlay.call("back")
            elif game and _focused and _resumed:
                _back()


func _back() -> void:
    interrupt()
    var now := Time.get_ticks_msec()
    if now-_last_back > 180:
        _last_back = now
        _key(KEY_ESCAPE)
        _compose()


func _key(code: Key) -> void:
    for down: bool in [true,false]:
        var event := InputEventKey.new()
        event.keycode = code
        event.pressed = down
        scene.push_input(event,true)


func _input(event: InputEvent) -> void:
    if not game:
        return
    get_viewport().set_input_as_handled()
    if not _focused or not _resumed:
        return
    if event is InputEventScreenTouch or event is InputEventScreenDrag:
        touch(event)
        return
    if event is InputEventMouse:
        if event.device == InputEvent.DEVICE_ID_EMULATION:
            return
        if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
            var tap := InputEventScreenTouch.new()
            tap.position = event.position
            tap.pressed = event.pressed
            touch(tap,false,true)
        elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
            var drag := InputEventScreenDrag.new()
            drag.position = event.position
            touch(drag)
        elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
            _back()
        elif primary.page.has_point(primary.local_point(event.position)):
            var mouse := event.duplicate() as InputEventMouse
            mouse.position = primary.local_point(event.position)
            mouse.global_position = mouse.position
            if mouse is InputEventMouseMotion:
                mouse.relative /= primary.scale
            scene.push_input(mouse,true)
        return
    if event is InputEventJoypadButton or event is InputEventKey:
        var code: int = event.button_index if event is InputEventJoypadButton else event.keycode
        var id := str([event.get_class(),event.device,code])
        if event.pressed:
            if _held.has(id) or event.is_echo():
                return
            if _gesture == "@rush" and not _contacts.is_empty():
                _rush(false)
            _held[id] = true
            _contacts.clear()
        else:
            if not _held.erase(id):
                return
        if event is InputEventKey and code == KEY_ESCAPE:
            if event.pressed:
                _back()
            return
        if event is InputEventJoypadButton and bindings.has(code):
            var mapped := event.duplicate() as InputEventJoypadButton
            mapped.button_index = bindings[code]
            event = mapped
    elif event is InputEventJoypadMotion:
        if not _contacts.is_empty() and absf(event.axis_value) < 0.6:
            return
        if absf(event.axis_value) >= 0.6 and not _contacts.is_empty():
            interrupt()
    else:
        return
    scene.push_input(event,true)
    _compose()


func secondary_touch(event: InputEvent, token: int) -> void:
    if overlay and overlay.visible:
        return
    if layout == "external" and token == generation and _touchable(secondary):
        touch(event,true)


func touch(event: InputEvent, external: bool = false, mouse_input := false) -> void:
    if not _focused or not _resumed or not (event is InputEventScreenTouch or event is InputEventScreenDrag):
        return
    _compose()
    var pos: Vector2 = event.position
    var id: int = event.index
    if event is InputEventScreenTouch and event.canceled:
        if _contacts.has(id):
            interrupt()
        return
    if event is InputEventScreenTouch and event.pressed:
        var face := primary
        if external or (secondary.visible and layout == "fold" and secondary.region.has_point(pos)):
            face = secondary
        if not face.region.has_point(pos):
            return
        if layout != "single" and not _touchable(face):
            return
        if not _contacts.is_empty() and face != _face:
            return
        _face = face
        var point := face.local_point(pos)
        if _contacts.has(id):
            return
        if _contacts.is_empty():
            _origin = point
            _gesture = face.target(point)
            _dragged = false
            _started = Time.get_ticks_msec()
            _held.clear()
            if nav:
                nav.release()
                nav.active = false
                nav.panel = false
                nav.state = ""
                game.hud.focus_action("")
                game.hud.controls = "" if mouse_input else "touch"
                game.hud.queue_redraw()
            game.hub.release()
        else:
            _dragged = true
            if _contacts.size() >= 2 or _gesture != "@map" or face.target(point) != "@map":
                return
            _span = point.distance_to(_contacts.values()[0])
        _contacts[id] = point
        if _gesture == "@rush":
            _rush(true)
        return
    if not _contacts.has(id) or external != (_face == secondary and layout == "external"):
        return
    var p := _face.local_point(pos)
    if _gesture == "@rush":
        if event is InputEventScreenTouch or _face.target(p) != "@rush":
            _contacts.clear()
            _rush(false)
        return
    var old: Vector2 = _contacts[id]
    _contacts[id] = p
    if event is InputEventScreenDrag:
        if p.distance_to(_origin) > _threshold():
            _dragged = true
        if _gesture == "@map" and _dragged and _face.map_box.has_point(p):
            if _contacts.size() == 2:
                var ids := _contacts.keys()
                var other: Vector2 = _contacts[ids[1] if ids[0] == id else ids[0]]
                var span := p.distance_to(other)
                if absf(span-_span) >= maxf(18,_span*0.23):
                    game.zoom_map(1 if span > _span else -1,other)
                    _span = span
            elif game.zoom > 0:
                game.pan_to(game.board.position+p-old)
                game.refresh()
            _compose()
        return
    _contacts.erase(id)
    if _dragged or p.distance_to(_origin) > _threshold() or _face.target(p) != _gesture:
        return
    if _gesture == "@map" and Time.get_ticks_msec()-_started >= HOLD_MS:
        _inspect(p)
    else:
        _activate(_gesture,p)
    _compose()


func _rush(down: bool) -> void:
    var event := InputEventKey.new()
    event.keycode = KEY_SPACE
    event.pressed = down
    scene.push_input(event,true)


func _threshold() -> float:
    # 小窗口和上下分区中，允许指尖在抬起前轻微偏移。
    return clampf(MOVE_THRESHOLD/_face.scale.x,MOVE_THRESHOLD,26.0)


func _inspect(pos: Vector2) -> void:
    var local: Vector2 = game.board.to_local(pos)
    var cell := Vector2i((local/32.0).floor())
    if cell.x >= 0 and cell.y >= 0 and cell.y < game.rows.size() and cell.x < game.rows[0].length():
        game.hover(cell)


func _activate(key: String, p: Vector2) -> void:
    match key:
        "@back": _key(KEY_ESCAPE)
        "@left": _key(KEY_LEFT)
        "@right": _key(KEY_RIGHT)
        "@prev": _key(KEY_Q)
        "@next": _key(KEY_SPACE)
        "@up": _key(KEY_UP)
        "@down": _key(KEY_DOWN)
        "@accept": _key(KEY_ENTER)
        "@reset": game.zoom_map(-game.zoom,Surface.FULL.get_center())
        "@speed": game.duel.speed = 1.65 if game.duel.speed < 1.5 else 1.0
        "@skip": game.duel.skip()
        "@map","@page":
            var source: String = game.hud.controls
            var move := InputEventMouseMotion.new()
            move.position = p
            move.global_position = p
            scene.push_input(move,true)
            for down: bool in [true,false]:
                var mouse := InputEventMouseButton.new()
                mouse.position = p
                mouse.global_position = p
                mouse.button_index = MOUSE_BUTTON_LEFT
                mouse.pressed = down
                scene.push_input(mouse,true)
            game.hud.controls = source
        _:
            if key.begins_with("@row") and game.mode == "camp":
                var index := key.trim_prefix("@row").to_int()
                if index < game.hub.rows.size():
                    game.hub.selected = index
                    _key(KEY_ENTER)
            elif key in game.hud.active:
                game.hud.choose(key)
