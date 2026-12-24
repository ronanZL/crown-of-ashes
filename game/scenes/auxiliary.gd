extends Node

# Windows 扩展桌面使用独立原生窗口，只展示同一战局的下屏纹理。
var display: Node
var window: Window
var options: Dictionary
var check_at := 0
var monitor := -1
var pointer := false
var token := -1
var closed := false

func configure(controller: Node, settings: Dictionary) -> void:
    display = controller
    options = settings
    closed = false
    check_at = 0
    _process(0)

func _process(_delta: float) -> void:
    if not display or Time.get_ticks_msec()<check_at:
        return
    check_at = Time.get_ticks_msec()+750
    var target := -1
    if options.dual and not options.simulation and not closed and DisplayServer.get_screen_count()>1:
        target = 1 if get_window().current_screen==0 else 0
    if target==monitor:
        return
    monitor = target
    if window:
        window.hide()
        window.queue_free()
        window = null
        pointer = false
    if monitor<0:
        display.configure({})
        return
    display.configure({"external":Vector2i(1280,720),"secondary_touch":true})
    window = Window.new()
    window.visible = false
    window.force_native = true
    window.set_flag(Window.FLAG_NO_FOCUS,true)
    window.title = "灰烬王冠  ·  副屏"
    window.initial_position = Window.WINDOW_INITIAL_POSITION_ABSOLUTE
    var bounds := DisplayServer.screen_get_usable_rect(monitor)
    var width := mini(bounds.size.x-64,roundi((bounds.size.y-72)*16.0/9.0))
    window.size = Vector2i(width,roundi(width*9.0/16.0))
    window.position = bounds.get_center()-window.size/2
    window.unresizable = true
    add_child(window)
    var target_screen := TextureRect.new()
    target_screen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    target_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    target_screen.texture = display.output.get_texture()
    window.add_child(target_screen)
    window.close_requested.connect(func() -> void:
        closed = true
        check_at = 0)
    window.window_input.connect(forward)
    window.show()
    get_window().grab_focus()


func forward(event: InputEvent) -> void:
    if not options.touch or not window:
        return
    var translated: InputEvent
    if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
        pointer = event.pressed
        if pointer:
            token = display.generation
        var press := InputEventScreenTouch.new()
        press.pressed = pointer
        translated = press
    elif event is InputEventMouseMotion and pointer:
        translated = InputEventScreenDrag.new()
    else:
        return
    translated.index = 416
    translated.position = event.position*Vector2(1280,720)/Vector2(window.size)
    display.secondary_touch(translated,token)
