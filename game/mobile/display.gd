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
var force_single := false
var stack := false
var buttons_left := false
var details := false
var zoom := 1.0
var center := Surface.FIELD.get_center()
var bindings: Dictionary = {}
var _options: Dictionary = {}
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
var _last_cursor := Vector2i(-1,-1)
var _portrait := Rect2()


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
    _layout()


func set_layout(single: bool, swap: bool = false, stacked: bool = false) -> void:
    force_single = single
    stack = stacked
    swapped = swap
    _layout()


func _layout() -> void:
    if game == null:
        return
    interrupt()
    generation += 1
    var bounds := get_viewport().get_visible_rect()
    var safe: Rect2 = _options.get("safe",bounds)
    if OS.has_feature("android") and not _options.has("safe"):
        safe = get_viewport().get_screen_transform().affine_inverse()*Rect2(DisplayServer.get_display_safe_area())
    safe = safe.intersection(bounds)
    if not safe.has_area():
        safe = bounds
    var hinge: Rect2 = _options.get("hinge",Rect2())
    if stack and not hinge.has_area():
        hinge = Rect2(safe.position.x,safe.get_center().y-10,safe.size.x,20)
    var pixels: Vector2i = _options.get("external",Vector2i.ZERO)
    var other := Rect2()
    layout = "single"
    if hinge.intersects(safe):
        var horizontal := hinge.size.x >= hinge.size.y
        var axis := 1 if horizontal else 0
        other = safe
        var end := safe.end
        safe.size[axis] = maxf(0,hinge.position[axis]-safe.position[axis])
        other.position[axis] = hinge.end[axis]
        other.size[axis] = maxf(0,end[axis]-other.position[axis])
        if horizontal and safe.has_area() and other.has_area() and not force_single:
            layout = "fold"
        elif horizontal and force_single and other.has_area() and not _options.get("primary_touch",true):
            safe = other
        elif other.get_area() > safe.get_area() and _options.get("secondary_touch",true):
            safe = other
    if not force_single and pixels.x >= 2 and pixels.y >= 2:
        layout = "external"
        output.size = pixels
        var full := Rect2(Vector2.ZERO,Vector2(pixels))
        other = full.intersection(_options.get("external_safe",full))
        if not other.has_area():
            layout = "single"
    elif not force_single and not hinge.has_area() and safe.size.y > safe.size.x:
        layout = "portrait"
        _portrait = safe
        safe.size.y *= 0.5
        other = Rect2(safe.position+Vector2(0,safe.size.y),safe.size)
    output.render_target_update_mode = SubViewport.UPDATE_ALWAYS if layout == "external" else SubViewport.UPDATE_DISABLED
    var host: Node = output if layout == "external" else self
    if secondary.get_parent() != host:
        secondary.reparent(host,false)
    var first := "panel" if swapped else "map"
    var second := "map" if swapped else "panel"
    if layout == "single":
        first = "all"
        other = Rect2()
    primary.place(safe,first)
    secondary.place(other,second)
    primary.show_transport = false
    secondary.show_transport = false
    _compose()
    layout_changed.emit(layout,generation)


func _state() -> String:
    return str([game.mode,game.confirmation,game.turn,game.team,game.duel.visible,
        game.hud.settings,game.hud.gallery,game.hud.active,game.campaign.serial])


func _compose() -> void:
    var state := _state()
    if state != _stamp:
        _contacts.clear()
        details = false
        _stamp = state
    # 连续竖屏的手册整页展开，铰链和独立屏仍分别命中。
    if layout == "portrait":
        var expanded := Surface.field_choice(game)
        if expanded == secondary.visible:
            secondary.visible = not expanded
            primary.place(_portrait if expanded else Rect2(_portrait.position,secondary.available.size),primary.role)
    if nav and nav.active and nav.cursor != _last_cursor:
        _last_cursor = nav.cursor
        if zoom > 1 and _last_cursor.x >= 0:
            center = game.board.to_global(Vector2(_last_cursor)*32+Vector2(16,16))
    if layout in ["fold","external"]:
        var roles := ["panel","map"] if swapped else ["map","panel"]
        for i in 2:
            var face := primary if i == 0 else secondary
            var only_touch: bool = not _options.get("secondary_touch" if i == 0 else "primary_touch",true)
            face.role = "all" if only_touch and not game.duel.visible else roles[i]
            face.show_transport = only_touch
    primary.compose(zoom,center,details,buttons_left)
    if secondary.visible:
        secondary.compose(zoom,center,details,buttons_left)


func _process(_delta: float) -> void:
    if game == null:
        return
    _compose()
    if _contacts.size() == 1 and not _dragged and _gesture == "@map" and Time.get_ticks_msec()-_started >= HOLD_MS:
        _dragged = true
        _inspect(_face.original(_origin))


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
        NOTIFICATION_WM_GO_BACK_REQUEST:
            if overlay and overlay.visible:
                overlay.call("back")
            elif game and _focused and _resumed:
                _back()


func _back() -> void:
    _contacts.clear()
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
            touch(tap)
        elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
            var drag := InputEventScreenDrag.new()
            drag.position = event.position
            touch(drag)
        elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
            _back()
        return
    if event is InputEventJoypadButton or event is InputEventKey:
        var code: int = event.button_index if event is InputEventJoypadButton else event.keycode
        var id := str([event.get_class(),event.device,code])
        if event.pressed:
            if _held.has(id) or event.is_echo():
                return
            _held[id] = true
            _contacts.clear()
        else:
            _held.erase(id)
        if event is InputEventKey and code == KEY_ESCAPE:
            if event.pressed:
                _back()
            return
        if event is InputEventJoypadButton and bindings.has(code):
            var mapped := event.duplicate() as InputEventJoypadButton
            mapped.button_index = bindings[code]
            event = mapped
    elif event is InputEventJoypadMotion:
        if absf(event.axis_value) >= 0.6:
            _contacts.clear()
    else:
        return
    scene.push_input(event,true)
    _compose()


func secondary_touch(event: InputEvent, token: int) -> void:
    if overlay and overlay.visible:
        return
    if layout == "external" and token == generation:
        touch(event,true)


func touch(event: InputEvent, external: bool = false) -> void:
    if not _focused or not _resumed or not (event is InputEventScreenTouch or event is InputEventScreenDrag):
        return
    _compose()
    var pos: Vector2 = event.position
    var id: int = event.index
    if event is InputEventScreenTouch and event.pressed:
        var face := primary
        if external or (secondary.visible and layout in ["fold","portrait"] and secondary.region.has_point(pos)):
            face = secondary
        if not face.region.has_point(pos):
            return
        if layout in ["fold","external"] and not _options.get("primary_touch" if face == primary else "secondary_touch",true):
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
            if nav:
                nav.release()
                nav.active = false
                nav.panel = false
                nav.state = ""
                game.hud.focus_action("")
                game.hud.controls = ""
                game.hud.queue_redraw()
            game.hub.release()
        else:
            _dragged = true
            if _contacts.size() >= 2 or _gesture != "@map" or face.target(point) != "@map":
                return
        _contacts[id] = point
        return
    if not _contacts.has(id) or external != (_face == secondary and layout == "external"):
        return
    if event is InputEventScreenTouch and event.canceled:
        _contacts.clear()
        return
    var p := _face.local_point(pos)
    var old: Vector2 = _contacts[id]
    _contacts[id] = p
    if event is InputEventScreenDrag:
        if p.distance_to(_origin) > MOVE_THRESHOLD:
            _dragged = true
        if _gesture == "@map" and _dragged and _face.map_box.has_point(p):
            if _contacts.size() == 2:
                var ids := _contacts.keys()
                var other: Vector2 = _contacts[ids[1] if ids[0] == id else ids[0]]
                var anchor := _face.original(other)
                zoom = clampf(zoom*p.distance_to(other)/maxf(1,old.distance_to(other)),1,3)
                center = anchor-(other-_face.map_box.get_center())/_face.map_box.size*Surface.FIELD.size/zoom
            else:
                center = _face.crop.get_center()-(p-old)*_face.crop.size/_face.map_box.size
            _compose()
        return
    _contacts.erase(id)
    if _dragged or p.distance_to(_origin) > MOVE_THRESHOLD or _face.target(p) != _gesture:
        return
    if _gesture == "@map" and Time.get_ticks_msec()-_started >= HOLD_MS:
        _inspect(_face.original(p))
    else:
        _activate(_gesture,p)
    _compose()


func _inspect(pos: Vector2) -> void:
    details = false
    var local: Vector2 = game.board.to_local(pos)
    var cell := Vector2i((local/32.0).floor())
    if cell.x >= 0 and cell.y >= 0 and cell.y < game.rows.size() and cell.x < game.rows[0].length():
        game.hover(cell)


func _activate(key: String, p: Vector2) -> void:
    match key:
        "@back": _back()
        "@up": _key(KEY_UP)
        "@down": _key(KEY_DOWN)
        "@accept": _key(KEY_ENTER)
        "@next": _key(KEY_SPACE)
        "@reset":
            zoom = 1
            center = Surface.FIELD.get_center()
        "@side": buttons_left = not buttons_left
        "@details": details = not details
        "@speed": game.duel.speed = 1.65 if game.duel.speed < 1.5 else 1.0
        "@skip": game.duel.skip()
        "@map","@page":
            var pos := _face.original(p)
            if key == "@map" and details:
                _inspect(pos)
                return
            if key == "@page" and game.hud.visible:
                # 主菜单与存档页沿用 HUD 的位置，窄行间隙归最近的按钮。
                var nearest := ""
                var distance := INF
                for action: String in game.hud.active:
                    var rect: Rect2 = game.hud.buttons[action].get_rect()
                    var dy := absf(pos.y-rect.get_center().y)
                    if rect.grow_individual(0,4,0,4).has_point(pos) and dy < distance:
                        nearest = action
                        distance = dy
                if nearest != "":
                    game.hud.choose(nearest)
                return
            for down: bool in [true,false]:
                var mouse := InputEventMouseButton.new()
                mouse.position = pos
                mouse.global_position = pos
                mouse.button_index = MOUSE_BUTTON_LEFT
                mouse.pressed = down
                scene.push_input(mouse,true)
        _:
            if key in game.hud.active or (key == "handbook" and "strike" in game.hud.active):
                game.hud.choose(key)
