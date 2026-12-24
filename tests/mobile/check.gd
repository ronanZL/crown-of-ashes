extends SceneTree

const Display = preload("res://mobile/display.gd")
const Start = preload("res://scenes/start.tscn")
const Surface = preload("res://mobile/surface.gd")
const FOLD := {"safe":Rect2(12,8,1256,704),"hinge":Rect2(0,348,1280,24)}
const EXT := {"external":Vector2i(1280,720)}
var d: Display
var game: Node
var errors := 0


func _initialize() -> void:
    run.call_deferred()


func check(ok: bool, label: String) -> void:
    if not ok:
        errors += 1
        push_error("FAIL "+label)


func finger(point: Vector2, down: bool, id: int = 0) -> InputEventScreenTouch:
    var e := InputEventScreenTouch.new()
    e.index = id
    e.position = point
    e.pressed = down
    return e


func tap(p: Vector2, external: bool = false) -> void:
    for down: bool in [true,false]:
        if external:
            d.secondary_touch(finger(p,down),d.generation)
        else:
            root.push_input(finger(p,down),true)


func drag(p: Vector2, id: int = 0) -> void:
    var e := InputEventScreenDrag.new()
    e.index = id
    e.position = p
    root.push_input(e,true)


func pad(code: JoyButton, down: bool) -> void:
    var e := InputEventJoypadButton.new()
    e.button_index = code
    e.pressed = down
    root.push_input(e,true)


func cell(x: int, y: int, face: Surface = d.primary) -> Vector2:
    var pos: Vector2 = game.board.to_global(Vector2(x,y)*32+Vector2(16,16))
    return face.transform*pos


func button(face: Surface, key: String) -> Vector2:
    if not face.buttons.has(key):
        check(false,key)
        return Vector2.ZERO
    return face.transform*face.buttons[key].get_center()


func capture(label: String) -> void:
    if DisplayServer.get_name() == "headless":
        return
    await process_frame
    await process_frame
    await RenderingServer.frame_post_draw
    var texture: Texture2D = d.secondary_texture() if label.begins_with("external") else root.get_texture()
    var shot := texture.get_image()
    check(shot.get_size()==Vector2i(1280,720),"resolution")
    check(shot.save_png(OS.get_environment("TEMP").path_join("coa_mobile_"+label+".png")) == OK,"png")


func run() -> void:
    root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
    root.size = Vector2i(1280,720)
    quit_on_go_back = false
    Input.emulate_mouse_from_touch = false
    var start := Start.instantiate()
    root.add_child(start)
    game = start.session
    await process_frame
    d = start.display
    if d == null:
        d = Display.new()
        start.add_child(d)
        d.attach(game)
    d.configure(EXT)
    check(d.layout == "single" and d.primary.page == Surface.FULL,"default off")
    d.configure()
    d.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
    game.instant = true
    game.rng.seed = 301
    await process_frame
    d.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
    tap(d.primary.transform*game.hud.buttons.start.get_global_rect().get_center())
    check(game.mode == "idle","start")
    if game.mode != "idle":
        quit(1)
        return
    pad(JOY_BUTTON_DPAD_RIGHT,true)
    check(d.nav.held == "right","pad")
    d.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
    check(d.nav.held == "","focus release")
    tap(cell(3,3))
    check(game.mode == "idle","focus blocked")
    d.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
    pad(JOY_BUTTON_START,true)
    pad(JOY_BUTTON_START,true)
    check(d.nav.panel,"pad repeat")
    pad(JOY_BUTTON_START,false)
    d._connection(0,false)
    var motion := InputEventJoypadMotion.new()
    motion.axis = JOY_AXIS_LEFT_X
    motion.axis_value = 0.25
    root.push_input(motion,true)
    check(d.nav.held == "","stick drift")
    motion.axis_value = 0.85
    root.push_input(motion,true)
    check(d.nav.held == "right","stick threshold")
    d._connection(0,false)
    check(d.nav.held == "","disconnect")
    d.bindings[JOY_BUTTON_Y] = JOY_BUTTON_START
    pad(JOY_BUTTON_Y,true)
    pad(JOY_BUTTON_Y,false)
    check(not d.nav.panel,"remap")
    d.bindings.clear()
    var pos := cell(3,3)
    d.touch(finger(pos,true))
    drag(pos+Vector2(40,0))
    d.touch(finger(pos,false))
    check(game.mode == "idle","drag")
    check(not d.nav.active and game.hud.controls == "touch","touch takeover")
    d.touch(finger(pos,true))
    d.touch(finger(pos+Vector2(60,0),true,1))
    drag(pos+Vector2(120,0),1)
    d.touch(finger(pos,false))
    d.touch(finger(pos,false,1))
    check(game.zoom > 0 and game.mode == "idle","pinch")
    var before_pan: Vector2 = game.board.position
    d.touch(finger(Vector2(450,350),true))
    drag(Vector2(398,300))
    d.touch(finger(Vector2(398,300),false))
    check(game.board.position != before_pan and game.mode == "idle","pan")
    tap(button(d.primary,"@reset"))
    check(game.zoom == 0,"reset")
    d.touch(finger(cell(3,3),true))
    d._started -= 500
    d.touch(finger(cell(3,3),false))
    check(game.hover_cell == Vector2i(3,3) and game.mode == "idle","inspect")
    tap(cell(3,3))
    check(game.mode == "selected","select")
    d.set_layout(false)
    d.configure(FOLD)
    check(d.primary.region.end.y <= 348 and d.secondary.region.position.y >= 372,"hinge")
    tap(Vector2(640,360))
    tap(cell(5,3))
    check(game.mode == "moved","move")
    check(not d.secondary.buttons.has("end_turn"),"个人指令不混入全队结束")
    d._key(KEY_E)
    check(game.confirmation == "end_turn","confirm")
    d.configure(EXT)
    check(game.mode == "moved" and d.secondary_texture()!=null,"external")
    check(game.confirmation == "end_turn","pending")
    tap(d.primary.transform*game.hud.buttons.dismiss.get_global_rect().get_center())
    check(game.confirmation == "" and game.mode == "moved","dismiss")
    tap(cell(6,3))
    check(game.mode == "preview","preview")
    await capture("external_preview")
    var token := d.generation
    var attack := button(d.secondary,"attack")
    d.secondary_touch(finger(attack,true),token)
    d.configure()
    d.secondary_touch(finger(attack,false),token)
    check(game.mode == "preview" and d.secondary_texture()==null,"stale")
    await capture("single")
    d.configure(FOLD)
    await capture("fold")
    d.set_layout(false,true)
    check(d.primary.buttons.has("attack") and d.secondary.map_box.has_area(),"swap")
    d.set_layout(true)
    check(d.primary.page == Surface.FULL and not d.secondary.visible,"manual single")
    d.configure({"external":Vector2i(1280,720),"primary_touch":false})
    d.set_layout(false)
    check(d.secondary.page == Surface.FULL and d.secondary.map_box.has_area(),"one touch")
    d.configure(EXT)
    game.instant = false
    game.rng.seed = 301
    var victim: Dictionary = game.target
    var before: int = victim.hp
    tap(button(d.secondary,"attack"),true)
    check(game.duel.visible,"duel")
    if game.duel.visible:
        tap(button(d.secondary,"@speed"),true)
        check(game.duel.speed > 1.5,"speed")
        game.duel.elapsed = game.duel.beats[0].contact+0.08
        await capture("external_duel")
        check(game.duel.beats.size() >= 2,"counter")
        if game.duel.beats.size() >= 2:
            game.duel.elapsed = game.duel.beats[1].contact
        var remaining := before
        for e: Dictionary in game.duel.records:
            if e.target == victim.id:
                remaining -= e.damage
        d.configure(FOLD)
        check(game.duel.visible and victim.hp == before,"no early commit")
        await capture("duel")
        d.configure()
        game.instant = true
        tap(button(d.primary,"@skip"))
        check(not game.duel.visible,"skip")
        check(victim.hp == maxi(0,remaining),"commit once")
    game.mode = "defeat"
    game.refresh()
    d.configure(EXT)
    var retry := button(d.secondary,"retry")
    tap(retry,true)
    check(game.mode == "idle" and game.turn == 1,"retry")
    d.configure()
    root.size = Vector2i(440,720)
    await process_frame
    await process_frame
    check(d.layout == "single" and not d.secondary.visible,"portrait single")
    tap(cell(3,3))
    check(game.mode == "selected","portrait")
    root.size = Vector2i(1280,720)
    await process_frame
    await process_frame
    check(d.layout == "single" and game.mode == "selected","landscape restore")
    d.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
    check(game.mode == "idle","back")
    print("MOBILE errors=",errors)
    quit(int(errors>0))
